package com.hightechentertainment.app

import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.PlaybackParams
import android.os.Bundle
import android.util.Log
import android.widget.Toast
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
 * Embedded Flutter surface hosted inside the existing signed Android application.
 * Compose remains the safe fallback shell until Flutter feature parity is verified.
 */
@UnstableApi
class HteFlutterActivity : FlutterActivity() {
    private var mediaBridge: HteFlutterMediaBridge? = null
    private var voiceBridge: HteFlutterVoiceBridge? = null
    private var navigationChannel: MethodChannel? = null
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
                // Flutter owns refresh while its engine is active. Compose resumes ownership on exit.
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
        flutterEngine.platformViewsController.registry.registerViewFactory(
            "hte.universe/video_player",
            HteVideoPlatformViewFactory(this, flutterEngine.dartExecutor.binaryMessenger),
        )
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
                    "openMemberCenter" -> authScope.launch {
                        if (!supabaseReady) {
                            result.error("supabase_unavailable", "Account services are not configured for this build.", null)
                            return@launch
                        }
                        try {
                            val auth = SupabaseClientProvider.client.auth
                            auth.stopAutoRefreshForCurrentSession()
                            val accessToken = call.argument<String>("accessToken")
                            val refreshToken = call.argument<String>("refreshToken")
                            if (!accessToken.isNullOrBlank() && !refreshToken.isNullOrBlank()) {
                                val existing = auth.currentSessionOrNull()
                                if (existing?.accessToken == accessToken && existing.refreshToken == refreshToken) {
                                    auth.startAutoRefreshForCurrentSession()
                                } else {
                                    auth.importAuthToken(
                                        accessToken,
                                        refreshToken,
                                        retrieveUser = true,
                                        autoRefresh = true,
                                    )
                                }
                            } else if (auth.currentSessionOrNull() != null) {
                                auth.startAutoRefreshForCurrentSession()
                            }
                            val intent = Intent(this@HteFlutterActivity, HteMemberCenterActivity::class.java)
                                .putExtra(
                                    HteMemberCenterActivity.EXTRA_INITIAL_SESSION_PRESENT,
                                    auth.currentSessionOrNull() != null,
                                )
                            startActivityForResult(intent, MEMBER_CENTER_REQUEST)
                            result.success(true)
                        } catch (_: Exception) {
                            if (supabaseReady) {
                                runCatching { SupabaseClientProvider.client.auth.stopAutoRefreshForCurrentSession() }
                            }
                            result.error("member_center_open_failed", "Couldn't prepare your account session. Please try again.", null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    @Suppress("DEPRECATION")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != MEMBER_CENTER_REQUEST) return
        val payload = mutableMapOf<String, Any?>()
        if (data?.getBooleanExtra(HteMemberCenterActivity.EXTRA_SIGNED_OUT, false) == true) {
            payload["signedOut"] = true
        } else {
            val accessToken = data?.getStringExtra(HteMemberCenterActivity.EXTRA_ACCESS_TOKEN)
            val refreshToken = data?.getStringExtra(HteMemberCenterActivity.EXTRA_REFRESH_TOKEN)
            if (!accessToken.isNullOrBlank() && !refreshToken.isNullOrBlank()) {
                payload["accessToken"] = accessToken
                payload["refreshToken"] = refreshToken
                payload["userId"] = SupabaseClientProvider.client.auth.currentUserOrNull()?.id
            }
        }
        navigationChannel?.invokeMethod("memberCenterSessionUpdated", payload)
    }

    @Deprecated("Deprecated in Android")
    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        voiceBridge?.onRequestPermissionsResult(requestCode, grantResults)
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
        navigationChannel?.setMethodCallHandler(null)
        navigationChannel = null
        mediaBridge?.dispose()
        mediaBridge = null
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
                setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                        .build(),
                )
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
        if (callback.scheme != "com.hightechentertainment.app" || callback.host != "auth-callback") return
        if (BuildConfig.SUPABASE_URL.isNotBlank() && BuildConfig.SUPABASE_PUBLISHABLE_KEY.isNotBlank()) {
            runCatching { SupabaseClientProvider.client.handleDeeplinks(intent) }
                .onFailure { error -> Log.e("HTEAuth", "Supabase app callback could not be processed", error) }
        }
    }

    private companion object {
        const val NAVIGATION_CHANNEL = "hte.universe/navigation"
        const val STARTUP_CHANNEL = "hte.universe/startup"
        const val MEMBER_CENTER_REQUEST = 8421
    }
}
