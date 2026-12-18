package com.hightechentertainment.app

import android.Manifest
import android.content.Intent
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.os.Bundle
import android.os.Build
import android.content.pm.PackageManager
import android.util.Log
import android.widget.Toast
import androidx.core.content.ContextCompat
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.media3.common.util.UnstableApi
import com.hightechentertainment.app.data.SupabaseClientProvider
import com.hightechentertainment.app.media.HteFlutterMediaBridge
import com.hightechentertainment.app.media.HtePlaybackController
import com.hightechentertainment.app.media.HteVideoPlatformViewFactory
import com.hightechentertainment.app.security.HteSecurityFirewall
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.auth.handleDeeplinks
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Primary Android application surface. Flutter owns user-facing navigation;
 * this activity bridges only Android media, voice, startup and auth platform services.
 */
@UnstableApi
class HteFlutterActivity : FlutterActivity() {
    private var mediaBridge: HteFlutterMediaBridge? = null
    private var voiceBridge: HteFlutterVoiceBridge? = null
    private var videoPlatformViewFactory: HteVideoPlatformViewFactory? = null
    private var navigationChannel: MethodChannel? = null
    private var settingsChannel: MethodChannel? = null
    private var platformTools: HteFlutterPlatformTools? = null
    private var notificationPermissionResult: MethodChannel.Result? = null
    private var startupChannel: MethodChannel? = null
    private var startupPlayer: MediaPlayer? = null
    private var startupIntroActive = false
    private val authScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private var supabaseReady = false

    override fun onCreate(savedInstanceState: Bundle?) {
        installSplashScreen()
        super.onCreate(savedInstanceState)
        if (!BuildConfig.DEBUG && !HteSecurityFirewall.verifyAppIntegrity(this)) {
            Log.e("HTESecurity", "Production application signature verification failed.")
            Toast.makeText(this, "This HTE Universe installation could not be verified.", Toast.LENGTH_LONG).show()
            finish()
            return
        }
        SupabaseClientProvider.initialize(applicationContext)
        handleSupabaseIntent(intent)
        // Optional-backend builds must still be able to open the Flutter preview.
        // Mark Supabase ready only after configuration and client initialization succeed.
        supabaseReady = BuildConfig.SUPABASE_URL.isNotBlank() &&
            BuildConfig.SUPABASE_PUBLISHABLE_KEY.isNotBlank() &&
            runCatching {
                // Flutter owns session refresh for the lifetime of this app surface.
                SupabaseClientProvider.client.auth.stopAutoRefreshForCurrentSession()
            }.isSuccess
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        startupChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, STARTUP_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "startIntro" -> {
                        startStartupIntro()
                        result.success(true)
                    }
                    "stopIntro" -> {
                        stopStartupIntro()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        }
        mediaBridge = HteFlutterMediaBridge(applicationContext, flutterEngine)
        voiceBridge = HteFlutterVoiceBridge(this, flutterEngine)
        videoPlatformViewFactory = HteVideoPlatformViewFactory(
            this,
            flutterEngine.dartExecutor.binaryMessenger,
        )
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "hte.universe/video_player",
            videoPlatformViewFactory!!,
        )
        settingsChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SETTINGS_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                val store = AppSettingsStore(applicationContext)
                when (call.method) {
                    "getSettings" -> result.success(mapOf(
                        "notificationsEnabled" to store.notificationsEnabled,
                        "autoplayNext" to store.autoplayNext,
                        "dataSaver" to store.dataSaver,
                        "networkPolicy" to store.networkPolicy,
                        "updateNetworkPolicy" to store.updateNetworkPolicy,
                        "streamingQuality" to store.streamingQuality,
                        "downloadQuality" to store.downloadQuality,
                        "videoQuality" to store.videoQuality,
                        "backgroundPlayback" to store.backgroundPlayback,
                        "startupSoundEnabled" to store.startupSoundEnabled,
                        "reduceMotion" to store.reduceMotion,
                        "personalisedRecommendations" to store.personalisedRecommendations,
                        "sonicEngineEnabled" to store.sonicEngineEnabled,
                        "sonicBassBoostDb" to store.sonicBassBoostDb.toDouble(),
                        "sonicStereoWidth" to store.sonicStereoWidth.toDouble(),
                        "sonicCompressorAmount" to store.sonicCompressorAmount.toDouble(),
                        "equalizerEnabled" to store.equalizerEnabled,
                        "equalizerPreset" to store.equalizerPreset,
                        "equalizerBands" to store.equalizerBands(),
                    ))
                    "requestNotifications" -> {
                        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
                            ContextCompat.checkSelfPermission(this@HteFlutterActivity, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
                        ) {
                            store.notificationsEnabled = true
                            result.success(true)
                        } else if (notificationPermissionResult != null) {
                            result.error("permission_in_progress", "A notification permission request is already open.", null)
                        } else {
                            notificationPermissionResult = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), NOTIFICATIONS_REQUEST_CODE)
                        }
                    }
                    "setSetting" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<Any>("value")
                        try {
                            when (key) {
                                "notificationsEnabled" -> {
                                    val enabled = value as? Boolean ?: error("Invalid value")
                                    if (enabled) error("Request notification permission before enabling notifications.")
                                    store.notificationsEnabled = false
                                }
                                "autoplayNext" -> store.autoplayNext = value as? Boolean ?: error("Invalid value")
                                "dataSaver" -> store.dataSaver = value as? Boolean ?: error("Invalid value")
                                "networkPolicy" -> store.networkPolicy = (value as? String)?.takeIf { it in setOf("WIFI_ONLY", "WIFI_AND_MOBILE") } ?: error("Invalid value")
                                "updateNetworkPolicy" -> store.updateNetworkPolicy = (value as? String)?.takeIf { it in setOf("WIFI_ONLY", "WIFI_AND_MOBILE") } ?: error("Invalid value")
                                "streamingQuality" -> store.streamingQuality = (value as? String)?.takeIf { it in setOf("AUTO", "DATA SAVER", "NORMAL", "HIGH") } ?: error("Invalid value")
                                "downloadQuality" -> store.downloadQuality = (value as? String)?.takeIf { it in setOf("HIGH") } ?: error("Invalid value")
                                "videoQuality" -> store.videoQuality = (value as? String)?.takeIf { it in setOf("AUTO", "LOW", "MEDIUM", "HIGH") } ?: error("Invalid value")
                                "backgroundPlayback" -> store.backgroundPlayback = value as? Boolean ?: error("Invalid value")
                                "startupSoundEnabled" -> store.startupSoundEnabled = value as? Boolean ?: error("Invalid value")
                                "reduceMotion" -> store.reduceMotion = value as? Boolean ?: error("Invalid value")
                                "personalisedRecommendations" -> store.personalisedRecommendations = value as? Boolean ?: error("Invalid value")
                                "sonicEngineEnabled" -> store.sonicEngineEnabled = value as? Boolean ?: error("Invalid value")
                                "sonicBassBoostDb" -> store.sonicBassBoostDb = (value as? Number)?.toFloat() ?: error("Invalid value")
                                "sonicStereoWidth" -> store.sonicStereoWidth = (value as? Number)?.toFloat() ?: error("Invalid value")
                                "sonicCompressorAmount" -> store.sonicCompressorAmount = (value as? Number)?.toFloat() ?: error("Invalid value")
                                "equalizerEnabled" -> store.equalizerEnabled = value as? Boolean ?: error("Invalid value")
                                "equalizerPreset" -> store.equalizerPreset = (value as? String)?.takeIf { it in setOf("FLAT", "BASS", "VOCAL", "STUDIO", "AFROBEAT", "DANCEHALL", "DRILL", "GOSPEL", "CUSTOM") } ?: error("Invalid value")
                                "equalizerBands" -> {
                                    val bands = (value as? List<*>)?.map { (it as? Number)?.toInt() ?: error("Invalid value") } ?: error("Invalid value")
                                    store.setEqualizerBands(bands)
                                }
                                else -> error("Unknown setting")
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.error("invalid_setting", "This preference could not be saved.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
        platformTools = HteFlutterPlatformTools(this, flutterEngine)
        navigationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NAVIGATION_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "getNativeSession" -> authScope.launch {
                        if (!supabaseReady) {
                            result.error("supabase_unavailable", "Account services are not configured for this build.", null)
                            return@launch
                        }
                        try {
                            val auth = SupabaseClientProvider.client.auth
                            auth.loadFromStorage(autoRefresh = false)
                            auth.stopAutoRefreshForCurrentSession()
                            val session = auth.currentSessionOrNull()
                            result.success(session?.let {
                                mapOf("accessToken" to it.accessToken, "refreshToken" to it.refreshToken, "userId" to auth.currentUserOrNull()?.id)
                            })
                        } catch (_: Exception) {
                            result.error("auth_session_unavailable", "Couldn't load the saved account session.", null)
                        }
                    }
                    "syncAuthSession" -> authScope.launch {
                        if (!supabaseReady) {
                            result.error("supabase_unavailable", "Account services are not configured for this build.", null)
                            return@launch
                        }
                        try {
                            val auth = SupabaseClientProvider.client.auth
                            auth.stopAutoRefreshForCurrentSession()
                            if (call.argument<Boolean>("signedOut") == true) {
                                auth.clearSession()
                            } else {
                                val accessToken = call.argument<String>("accessToken")
                                val refreshToken = call.argument<String>("refreshToken")
                                if (accessToken.isNullOrBlank() || refreshToken.isNullOrBlank()) {
                                    result.error("invalid_auth_session", "The account session could not be synchronized.", null)
                                    return@launch
                                }
                                val existing = auth.currentSessionOrNull()
                                if (existing?.accessToken != accessToken || existing.refreshToken != refreshToken) {
                                    auth.importAuthToken(
                                        accessToken,
                                        refreshToken,
                                        retrieveUser = true,
                                        autoRefresh = false,
                                    )
                                }
                            }
                            result.success(true)
                        } catch (_: Exception) {
                            result.error("auth_session_sync_failed", "Account session synchronization failed. Please try again.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    @Deprecated("Deprecated in Android")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == NOTIFICATIONS_REQUEST_CODE) {
            val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
            AppSettingsStore(applicationContext).notificationsEnabled = granted
            notificationPermissionResult?.success(granted)
            notificationPermissionResult = null
        } else {
            voiceBridge?.onRequestPermissionsResult(requestCode, grantResults)
        }
    }

    @Deprecated("Android file picker result callback")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        platformTools?.onActivityResult(requestCode, resultCode, data)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleSupabaseIntent(intent)
    }

    override fun onResume() {
        super.onResume()
        if (startupIntroActive) runCatching { startupPlayer?.start() }
    }

    override fun onPause() {
        if (runCatching { startupPlayer?.isPlaying == true }.getOrDefault(false)) {
            runCatching { startupPlayer?.pause() }
        }
        super.onPause()
    }

    override fun onStop() {
        voiceBridge?.onHostPaused()
        // Embedded HTE video must not continue playing behind another app or
        // the lock screen. The user can resume it explicitly when returning.
        videoPlatformViewFactory?.pauseActivePlayers()
        if (runCatching { startupPlayer?.isPlaying == true }.getOrDefault(false)) {
            runCatching { startupPlayer?.pause() }
        }
        if (!AppSettingsStore(this).backgroundPlayback) HtePlaybackController.pause()
        super.onStop()
    }

    override fun onDestroy() {
        stopStartupIntro()
        startupChannel?.setMethodCallHandler(null)
        startupChannel = null
        settingsChannel?.setMethodCallHandler(null)
        settingsChannel = null
        navigationChannel?.setMethodCallHandler(null)
        navigationChannel = null
        platformTools?.dispose()
        platformTools = null
        mediaBridge?.dispose()
        mediaBridge = null
        videoPlatformViewFactory = null
        voiceBridge?.dispose()
        voiceBridge = null
        if (isFinishing && supabaseReady) {
            CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate).launch {
                runCatching {
                    val auth = SupabaseClientProvider.client.auth
                    if (auth.currentSessionOrNull() != null) auth.startAutoRefreshForCurrentSession()
                }
            }
        }
        authScope.cancel()
        super.onDestroy()
    }

    private fun startStartupIntro() {
        if (startupIntroActive) return
        startupIntroActive = true
        if (!runCatching { AppSettingsStore(this).startupSoundEnabled }.getOrDefault(true)) return
        startupPlayer = runCatching {
            MediaPlayer.create(this, R.raw.hte_universe_intro)?.apply {
                val syncSpeed = (duration.coerceAtLeast(1).toFloat() / 15_000f).coerceIn(0.5f, 2.0f)
                runCatching { playbackParams = PlaybackParams().setSpeed(syncSpeed).setPitch(1.0f) }
                setOnCompletionListener {
                    startupIntroActive = false
                    runCatching { it.release() }
                    if (startupPlayer === it) startupPlayer = null
                }
                start()
            }
        }.getOrNull()
    }

    private fun stopStartupIntro() {
        startupIntroActive = false
        startupPlayer?.let { player ->
            runCatching { if (player.isPlaying) player.stop() }
            runCatching { player.release() }
        }
        startupPlayer = null
    }

    private fun handleSupabaseIntent(intent: Intent?) {
        val callback = intent?.data ?: return
        if (callback.scheme != SupabaseClientProvider.AUTH_CALLBACK_SCHEME ||
            callback.host != SupabaseClientProvider.AUTH_CALLBACK_HOST
        ) return
        if (BuildConfig.SUPABASE_URL.isNotBlank() && BuildConfig.SUPABASE_PUBLISHABLE_KEY.isNotBlank()) {
            runCatching { SupabaseClientProvider.client.handleDeeplinks(intent) }
                .onFailure { error -> Log.e("HTEAuth", "Supabase app callback could not be processed", error) }
        }
    }

    private companion object {
        const val NAVIGATION_CHANNEL = "hte.universe/navigation"
        const val SETTINGS_CHANNEL = "hte.universe/settings"
        const val NOTIFICATIONS_REQUEST_CODE = 7521
        const val STARTUP_CHANNEL = "hte.universe/startup"
    }
}
