package com.hightechentertainment.app

import android.app.Activity
import android.content.Intent
import android.os.Bundle
import androidx.activity.ComponentActivity
import androidx.activity.OnBackPressedCallback
import androidx.activity.compose.setContent
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.material3.Surface
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalContext
import androidx.core.view.WindowCompat
import com.hightechentertainment.app.data.SupabaseClientProvider
import com.hightechentertainment.app.ui.design.HteColors
import com.hightechentertainment.app.ui.design.HteTheme
import io.github.jan.supabase.auth.auth

/** Hosts the existing Compose member centre for the embedded Flutter account surface. */
class HteMemberCenterActivity : ComponentActivity() {
    private var initialSessionPresent = false
    private var finishingWithSession = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        SupabaseClientProvider.initialize(applicationContext)
        initialSessionPresent = intent.getBooleanExtra(EXTRA_INITIAL_SESSION_PRESENT, false)
        onBackPressedDispatcher.addCallback(this, object : OnBackPressedCallback(true) {
            override fun handleOnBackPressed() = finishWithSession()
        })
        WindowCompat.setDecorFitsSystemWindows(window, false)
        setContent {
            val context = LocalContext.current
            val settingsRevision = remember { mutableStateOf(0) }
            val settings = remember(context, settingsRevision.value) { AppSettingsStore(context) }
            HteTheme(reduceMotion = settings.reduceMotion) {
                Surface(Modifier.fillMaxSize(), color = HteColors.Obsidian) {
                    MemberCenter(
                        configured = BuildConfig.SUPABASE_URL.isNotBlank() &&
                            BuildConfig.SUPABASE_PUBLISHABLE_KEY.isNotBlank(),
                        onSettingsChanged = { settingsRevision.value++ },
                        onVideoSubmitted = { finishWithSession() },
                    )
                }
            }
        }
    }

    override fun finish() = finishWithSession()

    private fun finishWithSession() {
        if (finishingWithSession) return
        finishingWithSession = true
        val auth = SupabaseClientProvider.client.auth
        val session = auth.currentSessionOrNull()
        auth.stopAutoRefreshForCurrentSession()
        val result = Intent()
        if (session != null) {
            result.putExtra(EXTRA_ACCESS_TOKEN, session.accessToken)
            result.putExtra(EXTRA_REFRESH_TOKEN, session.refreshToken)
        } else if (initialSessionPresent) {
            result.putExtra(EXTRA_SIGNED_OUT, true)
        }
        setResult(Activity.RESULT_OK, result)
        super.finish()
    }

    companion object {
        const val EXTRA_INITIAL_SESSION_PRESENT = "hte.member.initialSessionPresent"
        const val EXTRA_SIGNED_OUT = "hte.member.signedOut"
        const val EXTRA_ACCESS_TOKEN = "hte.member.accessToken"
        const val EXTRA_REFRESH_TOKEN = "hte.member.refreshToken"
    }
}
