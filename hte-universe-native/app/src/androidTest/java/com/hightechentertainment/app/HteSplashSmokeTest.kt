package com.hightechentertainment.app

import android.content.ComponentName
import android.view.View
import android.view.ViewGroup
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import io.flutter.embedding.android.FlutterView
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/**
 * Verifies the real product entry point is Flutter, not the retired Compose shell.
 *
 * Native Android services remain available through HteFlutterActivity's platform
 * channels; this test deliberately does not depend on Compose semantics or rules.
 */
@RunWith(AndroidJUnit4::class)
class HteFlutterLauncherSmokeTest {

    @Test
    fun packageLauncherResolvesToFlutterActivity() {
        val scenario = ActivityScenario.launch(HteFlutterActivity::class.java)
        try {
            scenario.onActivity { activity ->
                val launchIntent = activity.packageManager.getLaunchIntentForPackage(activity.packageName)
                assertNotNull("The app must expose a launcher intent", launchIntent)
                assertEquals(
                    "The only product launcher must be HteFlutterActivity",
                    ComponentName(activity, HteFlutterActivity::class.java),
                    launchIntent?.component,
                )
            }
        } finally {
            scenario.close()
        }
    }

    @Test
    fun flutterActivityHostsFlutterViewWithoutComposeRule() {
        val scenario = ActivityScenario.launch(HteFlutterActivity::class.java)
        try {
            scenario.onActivity { activity ->
                assertTrue("Flutter launcher activity should remain active", !activity.isFinishing)
                assertTrue(
                    "The launcher content hierarchy must contain FlutterView",
                    containsFlutterView(activity.window.decorView),
                )
            }
        } finally {
            scenario.close()
        }
    }

    private fun containsFlutterView(view: View): Boolean {
        if (view is FlutterView) return true
        if (view !is ViewGroup) return false
        for (index in 0 until view.childCount) {
            if (containsFlutterView(view.getChildAt(index))) return true
        }
        return false
    }
}
