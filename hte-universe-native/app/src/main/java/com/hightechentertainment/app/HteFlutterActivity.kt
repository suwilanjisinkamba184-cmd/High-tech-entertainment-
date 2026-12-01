package com.hightechentertainment.app

import android.content.Intent
import android.os.Bundle
import android.util.Log
import android.widget.Toast
import androidx.core.splashscreen.SplashScreen.Companion.installSplashScreen
import com.hightechentertainment.app.data.SupabaseClientProvider
import com.hightechentertainment.app.media.HteFlutterMediaBridge
import com.hightechentertainment.app.media.HtePlaybackController
import com.hightechentertainment.app.security.HteSecurityFirewall
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.github.jan.supabase.auth.handleDeeplinks

/**
 * Embedded Flutter surface hosted inside the existing signed Android application.
 * Compose remains the safe fallback shell until Flutter feature parity is verified.
 */
class HteFlutterActivity : FlutterActivity() {
    private var mediaBridge: HteFlutterMediaBridge? = null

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
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        mediaBridge = HteFlutterMediaBridge(applicationContext, flutterEngine)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleSupabaseIntent(intent)
    }

    override fun onStop() {
        if (!AppSettingsStore(this).backgroundPlayback) HtePlaybackController.pause()
        super.onStop()
    }

    override fun onDestroy() {
        mediaBridge?.dispose()
        mediaBridge = null
        super.onDestroy()
    }

    private fun handleSupabaseIntent(intent: Intent) {
        val callback = intent.data ?: return
        if (callback.scheme != "com.hightechentertainment.app" || callback.host != "auth-callback") return
        if (BuildConfig.SUPABASE_URL.isNotBlank() && BuildConfig.SUPABASE_PUBLISHABLE_KEY.isNotBlank()) {
            runCatching { SupabaseClientProvider.client.handleDeeplinks(intent) }
                .onFailure { error ->
                    Log.e("HTEAuth", "Supabase app callback could not be processed", error)
                    Toast.makeText(this, "Sign-in could not be completed. Please try again.", Toast.LENGTH_LONG).show()
                }
        }
    }
}
