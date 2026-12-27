package com.hightechentertainment.app.notifications

import android.content.Context
import android.util.Log
import com.google.firebase.FirebaseApp
import com.google.firebase.messaging.FirebaseMessaging
import com.hightechentertainment.app.BuildConfig
import com.hightechentertainment.app.data.SupabaseClientProvider
import io.github.jan.supabase.auth.auth
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Registers the current Firebase device token against the active Supabase identity.
 * Firebase Admin credentials never enter the Android application.
 */
object FcmTokenRegistrar {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    fun register(context: Context) {
        if (BuildConfig.SUPABASE_URL.isBlank() || BuildConfig.SUPABASE_PUBLISHABLE_KEY.isBlank()) return
        if (FirebaseApp.getApps(context).isEmpty()) return
        SupabaseClientProvider.initialize(context)
        scope.launch {
            runCatching {
                val session = SupabaseClientProvider.client.auth.currentSessionOrNull() ?: return@launch
                FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                    if (task.isSuccessful) {
                        scope.launch {
                            runCatching {
                                post(session.accessToken, "register", task.result)
                            }.onFailure { Log.w(TAG, "FCM token registration deferred", it) }
                        }
                    }
                }
            }.onFailure { Log.w(TAG, "FCM registration unavailable", it) }
        }
    }

    suspend fun unregister() {
        val context = SupabaseClientProvider.applicationContextOrNull() ?: return
        if (FirebaseApp.getApps(context).isEmpty()) return
        withContext(Dispatchers.IO) {
            runCatching {
                val session = SupabaseClientProvider.client.auth.currentSessionOrNull() ?: return@withContext
                val token = suspendCancellableCoroutine<String> { continuation ->
                    FirebaseMessaging.getInstance().token.addOnCompleteListener { task ->
                        if (!continuation.isActive) return@addOnCompleteListener
                        if (task.isSuccessful) continuation.resume(task.result)
                        else continuation.resumeWithException(task.exception ?: IllegalStateException("FCM token unavailable"))
                    }
                }
                post(session.accessToken, "unregister", token)
            }.onFailure { Log.w(TAG, "FCM token revocation deferred", it) }
        }
    }

    private fun post(accessToken: String, action: String, token: String) {
        val endpoint = BuildConfig.SUPABASE_URL.trimEnd('/') + "/functions/v1/hte-firebase-push"
        val connection = (URL(endpoint).openConnection() as HttpURLConnection).apply {
            requestMethod = "POST"
            connectTimeout = 10000
            readTimeout = 15000
            doOutput = true
            setRequestProperty("Content-Type", "application/json")
            setRequestProperty("apikey", BuildConfig.SUPABASE_PUBLISHABLE_KEY)
            setRequestProperty("Authorization", "Bearer $accessToken")
        }
        try {
            val payload = JSONObject().put("action", action).put("token", token).toString()
            connection.outputStream.use { it.write(payload.toByteArray(Charsets.UTF_8)) }
            val status = connection.responseCode
            if (status !in 200..299) {
                val detail = connection.errorStream?.bufferedReader()?.use { it.readText() }.orEmpty()
                throw IllegalStateException("FCM registration returned HTTP $status: ${detail.take(160)}")
            }
        } finally {
            connection.disconnect()
        }
    }

    private const val TAG = "HTEFcmRegistration"
}
