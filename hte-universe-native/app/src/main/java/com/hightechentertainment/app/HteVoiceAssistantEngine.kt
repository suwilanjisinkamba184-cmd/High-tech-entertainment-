package com.hightechentertainment.app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.app.ActivityManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.util.Log
import com.k2fsa.sherpa.onnx.FeatureConfig
import com.k2fsa.sherpa.onnx.GenerationConfig
import com.k2fsa.sherpa.onnx.OfflineTts
import com.k2fsa.sherpa.onnx.OfflineTtsConfig
import com.k2fsa.sherpa.onnx.OfflineTtsKokoroModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsVitsModelConfig
import com.k2fsa.sherpa.onnx.OfflineTtsModelConfig
import com.k2fsa.sherpa.onnx.OnlineModelConfig
import com.k2fsa.sherpa.onnx.OnlineRecognizer
import com.k2fsa.sherpa.onnx.OnlineRecognizerConfig
import com.k2fsa.sherpa.onnx.OnlineTransducerModelConfig
import com.k2fsa.sherpa.onnx.EndpointConfig
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicReference
import kotlin.concurrent.thread

/**
 * Local voice I/O for HTE Universe.
 *
 * Microphone audio is decoded on-device. The microphone is active only while the
 * user has started the assistant panel. The app does not run a background listener.
 */
internal class HteVoiceAssistantEngine(context: Context) {
    private val appContext = context.applicationContext
    private val models = HteVoiceModelManager(appContext)
    private val running = AtomicBoolean(false)
    private val speaking = AtomicBoolean(false)
    private val resetRequested = AtomicBoolean(false)
    private val audioRecordRef = AtomicReference<AudioRecord?>(null)
    private val workerRef = AtomicReference<Thread?>(null)
    private val speechTrackRef = AtomicReference<AudioTrack?>(null)
    private val speechCompletion = AtomicReference<CountDownLatch?>(null)
    private val stopSpeechRequested = AtomicBoolean(false)
    private val lifecycleLock = Any()

    @Volatile private var recognizer: OnlineRecognizer? = null
    @Volatile private var tts: OfflineTts? = null
    @Volatile private var stream: com.k2fsa.sherpa.onnx.OnlineStream? = null
    @Volatile private var onWake: () -> Unit = {}
    @Volatile private var onCommand: (String) -> Unit = {}
    @Volatile private var onStatus: (String) -> Unit = {}
    @Volatile private var onError: (String) -> Unit = {}
    @Volatile private var selectedVoice: VoiceAssistantVoice = VoiceAssistantVoices.default

    fun modelsReady(voiceId: String): Boolean = models.isReady(voiceId)

    suspend fun installModels(voiceId: String, onProgress: (String) -> Unit) {
        models.install(voiceId, onProgress)
    }

    suspend fun start(
        voiceId: String,
        onWake: () -> Unit,
        onCommand: (String) -> Unit,
        onStatus: (String) -> Unit,
        onError: (String) -> Unit
    ) = withContext(Dispatchers.IO) {
        check(models.isReady(voiceId)) { "Download the selected offline HTE voice models before starting the assistant." }
        check(running.compareAndSet(false, true)) { "HTE AI is already listening." }
        this@HteVoiceAssistantEngine.onWake = onWake
        this@HteVoiceAssistantEngine.onCommand = onCommand
        this@HteVoiceAssistantEngine.onStatus = onStatus
        this@HteVoiceAssistantEngine.onError = onError
        selectedVoice = VoiceAssistantVoices.resolve(voiceId)

        try {
            val dir = models.asrDirectory
            val config = OnlineRecognizerConfig(
                featConfig = FeatureConfig(sampleRate = SAMPLE_RATE, featureDim = 80),
                modelConfig = OnlineModelConfig(
                    transducer = OnlineTransducerModelConfig(
                        encoder = File(dir, "encoder-epoch-99-avg-1.int8.onnx").absolutePath,
                        decoder = File(dir, "decoder-epoch-99-avg-1.onnx").absolutePath,
                        joiner = File(dir, "joiner-epoch-99-avg-1.int8.onnx").absolutePath
                    ),
                    tokens = File(dir, "tokens.txt").absolutePath,
                    numThreads = 1,
                    provider = "cpu",
                    modelType = "zipformer"
                ),
                endpointConfig = EndpointConfig(),
                enableEndpoint = true
            )
            recognizer = OnlineRecognizer(config = config)
            stream = recognizer!!.createStream()

            val minimumBuffer = AudioRecord.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            check(minimumBuffer > 0) { "This device does not support the required microphone audio format." }
            // The assistant only captures audio after the user explicitly starts it.
            // Check the revocable runtime permission immediately before opening the microphone.
            check(appContext.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED) {
                "Microphone permission is required to use HTE AI. Allow microphone access in app settings and try again."
            }
            val recorder = AudioRecord(
                MediaRecorder.AudioSource.VOICE_RECOGNITION,
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                maxOf(minimumBuffer * 2, SAMPLE_RATE)
            )
            check(recorder.state == AudioRecord.STATE_INITIALIZED) {
                recorder.release()
                "The microphone could not be initialized."
            }
            synchronized(lifecycleLock) {
                if (!running.get()) {
                    recorder.release()
                    throw IllegalStateException("HTE AI startup was cancelled.")
                }
                audioRecordRef.set(recorder)
                recorder.startRecording()
                onStatus("Listening locally — say Hey HTE")
                workerRef.set(thread(start = true, name = "HTE-Offline-ASR") { listenLoop(recorder) })
            }
        } catch (error: Exception) {
            running.set(false)
            releaseSpeechResources()
            throw error
        }
    }

    private fun listenLoop(recorder: AudioRecord) {
        val activeRecognizer = recognizer ?: return
        val activeStream = stream ?: return
        val input = ShortArray(CHUNK_SAMPLES)
        var wakeArmed = false

        try {
            while (running.get()) {
                val count = recorder.read(input, 0, input.size)
                if (count <= 0 || speaking.get()) {
                    if (resetRequested.getAndSet(false)) activeRecognizer.reset(activeStream)
                    continue
                }
                if (resetRequested.getAndSet(false)) activeRecognizer.reset(activeStream)
                val samples = FloatArray(count) { input[it] / 32768.0f }
                activeStream.acceptWaveform(samples, SAMPLE_RATE)

                while (activeRecognizer.isReady(activeStream)) {
                    activeRecognizer.decode(activeStream)
                    val transcript = activeRecognizer.getResult(activeStream).text.trim()
                    if (!wakeArmed && containsWakePhrase(transcript)) {
                        wakeArmed = true
                        onStatus("HTE AI is awake — listening for your request")
                        onWake()
                    }

                    if (activeRecognizer.isEndpoint(activeStream)) {
                        val command = if (wakeArmed) removeWakePhrase(transcript).trim() else ""
                        if (wakeArmed && command.isNotBlank()) {
                            wakeArmed = false
                            onStatus("Processing your request")
                            onCommand(command)
                        } else if (wakeArmed) {
                            onStatus("I'm listening — tell me what you need")
                        }
                        activeRecognizer.reset(activeStream)
                    }
                }
            }
        } catch (error: Exception) {
            if (running.get()) {
                Log.e(TAG, "Offline voice capture failed", error)
                onError(error.message ?: "HTE AI could not read microphone audio.")
            }
        } finally {
            runCatching { recorder.stop() }
        }
    }

    suspend fun speak(text: String) = withContext(Dispatchers.Default) {
        val message = text.trim().take(MAX_SPOKEN_CHARACTERS)
        if (message.isBlank()) return@withContext
        val completion = CountDownLatch(1)
        speechCompletion.set(completion)
        stopSpeechRequested.set(false)
        speaking.set(true)
        try {
            val voice = tts ?: synchronized(this@HteVoiceAssistantEngine) {
                tts ?: createTts().also { tts = it }
            }
            val sampleRate = voice.sampleRate()
            val minimumBuffer = AudioTrack.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_FLOAT
            )
            check(minimumBuffer > 0) { "This device does not support local voice playback." }
            val track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build()
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setEncoding(AudioFormat.ENCODING_PCM_FLOAT)
                        .setSampleRate(sampleRate)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build()
                )
                .setBufferSizeInBytes(maxOf(minimumBuffer, sampleRate / 2 * 4))
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
            speechTrackRef.set(track)
            try {
                if (!stopSpeechRequested.get()) track.play()
                voice.generateWithConfigAndCallback(
                    text = message,
                    config = GenerationConfig(sid = selectedVoice.speakerId, speed = 1.0f),
                    callback = { audio ->
                        if (running.get() && speaking.get() && !stopSpeechRequested.get()) {
                            var offset = 0
                            while (offset < audio.size && running.get() && speaking.get() && !stopSpeechRequested.get()) {
                                val written = track.write(audio, offset, audio.size - offset, AudioTrack.WRITE_BLOCKING)
                                if (written <= 0) break
                                offset += written
                            }
                            if (offset == audio.size && speaking.get() && !stopSpeechRequested.get()) 1 else 0
                        } else 0
                    }
                )
            } finally {
                speechTrackRef.compareAndSet(track, null)
                runCatching { track.stop() }
                track.release()
            }
        } catch (error: OutOfMemoryError) {
            tts?.let { runCatching { it.release() } }
            tts = null
            throw IllegalStateException(
                "The selected voice exceeded the available memory. Choose the lightweight North voice in HTE AI settings.",
                error
            )
        } finally {
            speaking.set(false)
            resetRequested.set(true)
            speechCompletion.compareAndSet(completion, null)
            completion.countDown()
        }
    }

    private fun createTts(): OfflineTts {
        val dir = when (selectedVoice.engine) {
            VoiceAssistantEngine.KOKORO -> models.kokoroDirectory
            VoiceAssistantEngine.PIPER_LITE -> models.piperDirectory
        }
        if (selectedVoice.engine == VoiceAssistantEngine.KOKORO) {
            val activityManager = appContext.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val memoryInfo = ActivityManager.MemoryInfo()
            activityManager.getMemoryInfo(memoryInfo)
            check(!activityManager.isLowRamDevice && memoryInfo.availMem >= 900L * 1024L * 1024L) {
                "Kokoro needs more available memory on this phone. Select the lightweight North voice instead."
            }
        }
        val modelConfig = when (selectedVoice.engine) {
            VoiceAssistantEngine.KOKORO -> OfflineTtsModelConfig(
                kokoro = OfflineTtsKokoroModelConfig(
                    model = File(dir, "model.int8.onnx").absolutePath,
                    voices = File(dir, "voices.bin").absolutePath,
                    tokens = File(dir, "tokens.txt").absolutePath,
                    lexicon = models.lexiconFile.absolutePath
                ),
                numThreads = 1,
                provider = "cpu",
                debug = false
            )
            VoiceAssistantEngine.PIPER_LITE -> OfflineTtsModelConfig(
                vits = OfflineTtsVitsModelConfig(
                    model = File(dir, "en_GB-northern_english_male-medium.onnx").absolutePath,
                    tokens = File(dir, "tokens.txt").absolutePath,
                    lexicon = models.lexiconFile.absolutePath
                ),
                numThreads = 1,
                provider = "cpu",
                debug = false
            )
        }
        return OfflineTts(
            config = OfflineTtsConfig(model = modelConfig, ruleFsts = models.englishTnFst.absolutePath, maxNumSentences = 1)
        )
    }

    fun stopSpeaking() {
        stopSpeechRequested.set(true)
        speaking.set(false)
        speechTrackRef.get()?.let { track ->
            runCatching { track.pause() }
            runCatching { track.flush() }
            runCatching { track.stop() }
        }
    }

    fun stop() {
        stopSpeaking()
        val recorder = synchronized(lifecycleLock) {
            if (running.compareAndSet(true, false)) audioRecordRef.get() else null
        }
        runCatching { recorder?.stop() }
        val worker = workerRef.get()
        if (worker != null && worker !== Thread.currentThread()) {
            runCatching { worker.join(5_000) }
        }
        runCatching { speechCompletion.get()?.await(2, TimeUnit.SECONDS) }
        releaseSpeechResources()
        onStatus("HTE AI is on standby")
    }

    private fun releaseSpeechResources() {
        synchronized(lifecycleLock) {
            audioRecordRef.getAndSet(null)?.let { runCatching { it.release() } }
            stream?.let { runCatching { it.release() } }
            stream = null
            recognizer?.let { runCatching { it.release() } }
            recognizer = null
            tts?.let { runCatching { it.release() } }
            tts = null
            workerRef.set(null)
            speaking.set(false)
            stopSpeechRequested.set(true)
            resetRequested.set(false)
        }
    }

    companion object {
        private const val TAG = "HTEOfflineVoice"
        private const val SAMPLE_RATE = 16_000
        private const val CHUNK_SAMPLES = 800
        private const val MAX_SPOKEN_CHARACTERS = 1_200

        internal fun containsWakePhrase(text: String): Boolean =
            WAKE_PHRASE.containsMatchIn(normalizeSpeech(text))

        internal fun removeWakePhrase(text: String): String =
            WAKE_PHRASE.replaceFirst(normalizeSpeech(text), "").trim()

        private fun normalizeSpeech(value: String): String =
            value.lowercase()
                .replace(Regex("\\b(h\\s+)?t\\s+e\\b"), "hte")
                .replace(Regex("[^a-z0-9 ]"), " ")
                .replace(Regex("\\s+"), " ")
                .trim()

        private val WAKE_PHRASE = Regex(
            "\\bhey\\s+(?:hte|high tech(?: entertainment)?)\\b",
            RegexOption.IGNORE_CASE
        )
    }
}
