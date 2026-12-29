package com.hightechentertainment.app

import android.Manifest
import android.app.Activity
import android.app.ActivityManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

/** Flutter channel adapter for the existing on-device Sherpa-ONNX and Kokoro/Piper engine. */
internal class HteFlutterVoiceBridge(
    private val activity: Activity,
    flutterEngine: FlutterEngine,
) {
    private val appContext = activity.applicationContext
    private val voiceEngine = HteVoiceAssistantEngine(appContext)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var permissionResult: MethodChannel.Result? = null

    private val methodChannel = MethodChannel(
        flutterEngine.dartExecutor.binaryMessenger,
        METHOD_CHANNEL,
    )
    private val eventChannel = EventChannel(
        flutterEngine.dartExecutor.binaryMessenger,
        EVENT_CHANNEL,
    )

    init {
        methodChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "getVoiceOptions" -> result.success(voiceOptions())
                "modelsReady" -> {
                    val voiceId = call.argument<String>("voiceId") ?: VoiceAssistantVoices.DEFAULT_ID
                    result.success(voiceEngine.modelsReady(voiceId))
                }
                "saveVoice" -> {
                    val voiceId = call.argument<String>("voiceId")
                    val voice = voiceId?.let(VoiceAssistantVoices::find)
                    if (voice == null) {
                        result.error("invalid_voice", "Choose a supported HTE voice.", null)
                    } else {
                        AppSettingsStore(appContext).voiceAssistantVoiceId = voice.id
                        result.success(true)
                    }
                }
                "requestMicrophonePermission" -> requestMicrophonePermission(result)
                "installModels" -> installModels(call, result)
                "startListening" -> startListening(call, result)
                "speak" -> speak(call, result)
                "stopSpeaking" -> stopSpeaking(result)
                "stopListening" -> stopListening(result)
                else -> result.notImplemented()
            }
        }
        eventChannel.setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
    }

    private fun voiceOptions(): Map<String, Any> {
        val activityManager = appContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val lowRam = activityManager.isLowRamDevice
        val settings = AppSettingsStore(appContext)
        val saved = VoiceAssistantVoices.find(settings.voiceAssistantVoiceId)
        val recommended = if (lowRam) {
            VoiceAssistantVoices.LOW_MEMORY_DEFAULT_ID
        } else {
            VoiceAssistantVoices.DEFAULT_ID
        }
        return mapOf(
            "recommendedVoiceId" to recommended,
            "selectedVoiceId" to (if (lowRam) recommended else saved?.id ?: recommended),
            "lowRamDevice" to lowRam,
            "voices" to VoiceAssistantVoices.all.map { voice ->
                mapOf(
                    "id" to voice.id,
                    "label" to voice.label,
                    "description" to voice.description,
                    "lowMemory" to (voice.engine == VoiceAssistantEngine.PIPER_LITE),
                )
            },
        )
    }

    private fun requestMicrophonePermission(result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(appContext, Manifest.permission.RECORD_AUDIO) ==
            PackageManager.PERMISSION_GRANTED
        ) {
            result.success(true)
            return
        }
        if (permissionResult != null) {
            result.error("permission_request_pending", "A microphone permission request is already open.", null)
            return
        }
        permissionResult = result
        ActivityCompat.requestPermissions(
            activity,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            MICROPHONE_PERMISSION_REQUEST,
        )
    }

    fun onRequestPermissionsResult(
        requestCode: Int,
        grantResults: IntArray,
    ): Boolean {
        if (requestCode != MICROPHONE_PERMISSION_REQUEST) return false
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        permissionResult?.success(granted)
        permissionResult = null
        if (!granted) emit("error", "Microphone permission is required to use HTE AI Voice Assistant.")
        return true
    }

    private fun installModels(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val voiceId = call.argument<String>("voiceId") ?: VoiceAssistantVoices.DEFAULT_ID
        if (VoiceAssistantVoices.find(voiceId) == null) {
            result.error("invalid_voice", "Choose a supported HTE voice.", null)
            return
        }
        scope.launch {
            try {
                voiceEngine.installModels(voiceId) { message -> emit("progress", message) }
                result.success(true)
                emit("status", "Offline HTE voice models are ready.")
            } catch (error: Exception) {
                result.error(
                    "voice_model_install_failed",
                    error.message ?: "Offline voice models could not be installed.",
                    null,
                )
            }
        }
    }

    private fun startListening(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        if (ContextCompat.checkSelfPermission(appContext, Manifest.permission.RECORD_AUDIO) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            result.error("microphone_permission_required", "Grant microphone permission before starting HTE AI.", null)
            return
        }
        val voiceId = call.argument<String>("voiceId") ?: VoiceAssistantVoices.DEFAULT_ID
        scope.launch {
            try {
                voiceEngine.start(
                    voiceId = voiceId,
                    onWake = { emit("wake", "HTE AI is awake.") },
                    onCommand = { command -> emit("command", command) },
                    onStatus = { status -> emit("status", status) },
                    onError = { message -> emit("error", message) },
                )
                result.success(true)
                emit("status", "Listening locally — say Hey HTE.")
            } catch (error: Exception) {
                result.error(
                    "voice_start_failed",
                    error.message ?: "HTE AI could not start.",
                    null,
                )
            }
        }
    }

    private fun speak(call: io.flutter.plugin.common.MethodCall, result: MethodChannel.Result) {
        val text = call.argument<String>("text").orEmpty()
        if (text.isBlank()) {
            result.error("empty_speech", "There is no response to speak.", null)
            return
        }
        scope.launch {
            try {
                voiceEngine.speak(text)
                result.success(true)
            } catch (error: Exception) {
                result.error("voice_output_failed", error.message ?: "Local speech output failed.", null)
            }
        }
    }

    private fun stopSpeaking(result: MethodChannel.Result) {
        scope.launch(Dispatchers.IO) {
            voiceEngine.stopSpeaking()
            withContext(Dispatchers.Main.immediate) { result.success(true) }
        }
    }

    private fun stopListening(result: MethodChannel.Result?) {
        scope.launch(Dispatchers.IO) {
            voiceEngine.stop()
            withContext(Dispatchers.Main.immediate) {
                result?.success(true)
                emit("status", "HTE AI is on standby.")
            }
        }
    }

    private fun emit(type: String, message: String) {
        mainHandler.post {
            eventSink?.success(mapOf("type" to type, "message" to message))
        }
    }

    fun onHostPaused() {
        stopListening(null)
    }

    fun dispose() {
        methodChannel.setMethodCallHandler(null)
        eventChannel.setStreamHandler(null)
        permissionResult?.success(false)
        permissionResult = null
        eventSink = null
        CoroutineScope(SupervisorJob() + Dispatchers.IO).launch { voiceEngine.stop() }
        scope.cancel()
    }

    private companion object {
        const val METHOD_CHANNEL = "hte.universe/voice"
        const val EVENT_CHANNEL = "hte.universe/voice-events"
        const val MICROPHONE_PERMISSION_REQUEST = 8472
    }
}
