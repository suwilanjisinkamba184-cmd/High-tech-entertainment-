package com.hightechentertainment.app

import android.os.Bundle
import androidx.activity.ComponentActivity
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

/** Hosts the existing Compose member centre for the embedded Flutter account surface. */
class HteMemberCenterActivity : ComponentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        SupabaseClientProvider.initialize(applicationContext)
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
                        onVideoSubmitted = { finish() },
                    )
                }
            }
        }
    }
}
