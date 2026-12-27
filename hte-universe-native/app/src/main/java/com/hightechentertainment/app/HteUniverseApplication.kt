package com.hightechentertainment.app

import android.app.Application
import android.app.Activity
import android.os.Bundle
import com.hightechentertainment.app.notifications.FcmTokenRegistrar

class HteUniverseApplication : Application() {
    override fun onCreate() {
        super.onCreate()
        HteCrashReporter.install(this)
        HteDeviceDiagnostics.firstInstallCheck(this)
        if (HteCrashReporter.pendingReport(this) != null) {
            HteDiagnosticsNotifier.showCrash(this)
        }
        registerActivityLifecycleCallbacks(object : ActivityLifecycleCallbacks {
            override fun onActivityResumed(activity: Activity) {
                FcmTokenRegistrar.register(applicationContext)
            }
            override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit
            override fun onActivityStarted(activity: Activity) = Unit
            override fun onActivityPaused(activity: Activity) = Unit
            override fun onActivityStopped(activity: Activity) = Unit
            override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit
            override fun onActivityDestroyed(activity: Activity) = Unit
        })
    }
}
