package com.hightechentertainment.app

import android.content.Intent
import android.os.Bundle
import android.util.Log
import android.widget.Toast
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import androidx.media3.common.util.UnstableApi
import com.hightechentertainment.app.data.SupabaseClientProvider
import com.hightechentertainment.app.media.HteFlutterMediaBridge
import com.hightechentertainment.app.media.HtePlaybackController
import com.hightechentertainment.app.security.HteSecurityFirewall
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Embedded Flutter surface hosted inside the existing signed Android application.
 * Compose remains the safe fallback shell until Flutter feature parity is verified.
 */
@UnstableApi
class HteFlutterActivity : FlutterActivity() {
    private var mediaBridge: HteFlutterMediaBridge? = null
    private var navigationChannel: MethodChannel? = null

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
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mediaBridge = HteFlutterMediaBridge(applicationContext, flutterEngine)
        navigationChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NAVIGATION_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "openMemberCenter" -> {
                        startActivity(Intent(this@HteFlutterActivity, HteMemberCenterActivity::class.java))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onStop() {
        if (!AppSettingsStore(this).backgroundPlayback) HtePlaybackController.pause()
        super.onStop()
    }

    override fun onDestroy() {
        navigationChannel?.setMethodCallHandler(null)
        navigationChannel = null
        mediaBridge?.dispose()
        mediaBridge = null
        super.onDestroy()
    }

    private companion object {
        const val NAVIGATION_CHANNEL = "hte.universe/navigation"
    }
}
