package com.hightechentertainment.app

import android.content.Context
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import org.apache.commons.compress.archivers.tar.TarArchiveInputStream
import org.apache.commons.compress.compressors.bzip2.BZip2CompressorInputStream
import java.io.BufferedInputStream
import java.io.File
import java.io.FileOutputStream
import java.net.HttpURLConnection
import java.net.URL
import java.security.MessageDigest

/** Downloads optional offline models from official sherpa-onnx releases and verifies their hashes. */
internal class HteVoiceModelManager(context: Context) {
    private val root = File(context.applicationContext.filesDir, "hte-voice-models")
    val asrDirectory: File get() = File(root, "sherpa-onnx-streaming-zipformer-en-20M-2023-02-17")
    val kokoroDirectory: File
        get() = listOf(File(root, "kokoro-en-v0_19"), File(root, "kokoro-int8-en-v0_19"))
            .firstOrNull { File(it, "model.int8.onnx").isFile }
            ?: File(root, "kokoro-en-v0_19")
    val piperDirectory: File get() = File(root, "vits-piper-en_GB-northern_english_male-medium")

    private fun isAsrReady(): Boolean =
        File(asrDirectory, "encoder-epoch-99-avg-1.int8.onnx").isFile &&
            File(asrDirectory, "decoder-epoch-99-avg-1.onnx").isFile &&
            File(asrDirectory, "joiner-epoch-99-avg-1.int8.onnx").isFile &&
            File(asrDirectory, "tokens.txt").isFile

    fun isReady(voiceId: String): Boolean {
        if (!isAsrReady()) return false
        return when (VoiceAssistantVoices.resolve(voiceId).engine) {
            VoiceAssistantEngine.KOKORO ->
                File(kokoroDirectory, "model.int8.onnx").isFile &&
                    File(kokoroDirectory, "voices.bin").isFile &&
                    File(kokoroDirectory, "tokens.txt").isFile &&
                    File(kokoroDirectory, "espeak-ng-data").isDirectory
            VoiceAssistantEngine.PIPER_LITE ->
                File(piperDirectory, "en_GB-northern_english_male-medium.onnx").isFile &&
                    File(piperDirectory, "tokens.txt").isFile &&
                    File(piperDirectory, "espeak-ng-data").isDirectory
        }
    }

    suspend fun install(voiceId: String, onProgress: (String) -> Unit) = withContext(Dispatchers.IO) {
        root.mkdirs()
        if (!isAsrReady()) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17.tar.bz2",
                File(root, "asr-model.tar.bz2"), root,
                "Downloading offline English speech recognition", onProgress,
                "9c559283e8498d3fe95913c79ca1cb454bb26281ac2b102b41306c7d752765d9"
            )
        }
        require(isAsrReady()) { "The offline speech-recognition model archive is incomplete." }

        when (VoiceAssistantVoices.resolve(voiceId).engine) {
            VoiceAssistantEngine.KOKORO -> installKokoro(onProgress)
            VoiceAssistantEngine.PIPER_LITE -> installPiper(onProgress)
        }
        require(isReady(voiceId)) { "The selected offline HTE voice models did not pass their file checks." }
        onProgress("Offline HTE voice models are ready")
    }

    private fun installKokoro(onProgress: (String) -> Unit) {
        if (!File(kokoroDirectory, "model.int8.onnx").isFile) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-int8-en-v0_19.tar.bz2",
                File(root, "kokoro-int8-model.tar.bz2"), root,
                "Downloading Kokoro int8 offline voice", onProgress,
                "c9f0dd393615805b0bab050c340834d5e684e732aec91c0e860cd30e982c08bd"
            )
        }
        require(
            File(kokoroDirectory, "model.int8.onnx").isFile &&
                File(kokoroDirectory, "voices.bin").isFile &&
                File(kokoroDirectory, "tokens.txt").isFile
        ) { "The Kokoro int8 voice model archive is incomplete." }
        if (!File(kokoroDirectory, "espeak-ng-data").isDirectory) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/espeak-ng-data.tar.bz2",
                File(root, "espeak-ng-data.tar.bz2"), kokoroDirectory,
                "Installing Kokoro pronunciation data", onProgress,
                "4135ccf82e1f40613491c0874d4945ae9e9c7840933d8e25a6f9e003d9ebf533"
            )
        }
    }

    private fun installPiper(onProgress: (String) -> Unit) {
        if (!File(piperDirectory, "en_GB-northern_english_male-medium.onnx").isFile) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/vits-piper-en_GB-northern_english_male-medium-int8.tar.bz2",
                File(root, "piper-male-int8-model.tar.bz2"), root,
                "Downloading lightweight British male voice", onProgress,
                "9b2afdc8f35426f6b2739f255e67841679a52b56d19ece874a1eae208cb88ad1"
            )
        }
        require(
            File(piperDirectory, "en_GB-northern_english_male-medium.onnx").isFile &&
                File(piperDirectory, "tokens.txt").isFile
        ) { "The lightweight British male voice archive is incomplete." }
        if (!File(piperDirectory, "espeak-ng-data").isDirectory) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/espeak-ng-data.tar.bz2",
                File(root, "espeak-ng-data-piper.tar.bz2"), piperDirectory,
                "Installing Piper pronunciation data", onProgress,
                "4135ccf82e1f40613491c0874d4945ae9e9c7840933d8e25a6f9e003d9ebf533"
            )
        }
    }

    private fun downloadAndExtract(
        url: String,
        archive: File,
        destination: File,
        label: String,
        onProgress: (String) -> Unit,
        expectedSha256: String
    ) {
        onProgress(label + "…")
        val connection = (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 20_000
            readTimeout = 60_000
            instanceFollowRedirects = true
            requestMethod = "GET"
        }
        val temporary = File(archive.parentFile, archive.name + ".part")
        try {
            connection.connect()
            check(connection.responseCode in 200..299) { label + " failed (HTTP " + connection.responseCode + ")." }
            val total = connection.contentLengthLong
            val digest = MessageDigest.getInstance("SHA-256")
            connection.inputStream.use { input ->
                FileOutputStream(temporary).use { output ->
                    val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                    var copied = 0L
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                        digest.update(buffer, 0, count)
                        copied += count
                        if (total > 0L) onProgress(label + "… " + (copied * 100L / total).coerceIn(0L, 100L) + "%")
                    }
                    output.fd.sync()
                }
            }
            check(temporary.length() > 0L) { label + " returned an empty file." }
            val actualSha256 = digest.digest().joinToString("") { "%02x".format(it) }
            check(actualSha256.equals(expectedSha256, ignoreCase = true)) {
                label + " failed its SHA-256 integrity check."
            }
            if (archive.exists()) archive.delete()
            check(temporary.renameTo(archive)) { "Could not prepare the downloaded voice model archive." }
            extractTarBz2(archive, destination)
            archive.delete()
        } catch (error: Exception) {
            temporary.delete()
            throw error
        } finally {
            connection.disconnect()
        }
    }

    private fun extractTarBz2(archive: File, destination: File) {
        destination.mkdirs()
        val canonicalRoot = destination.canonicalFile
        TarArchiveInputStream(BZip2CompressorInputStream(BufferedInputStream(archive.inputStream()))).use { tar ->
            while (true) {
                val entry = tar.nextTarEntry ?: break
                val name = entry.name.removePrefix("./")
                if (name.isBlank() || name.startsWith("/") || name.split('/').any { it == ".." }) {
                    throw IllegalStateException("Rejected an unsafe path in the offline voice model archive.")
                }
                val target = File(destination, name).canonicalFile
                require(target.path.startsWith(canonicalRoot.path + File.separator) || target == canonicalRoot) {
                    "Rejected a voice model archive path outside its install directory."
                }
                if (entry.isDirectory) {
                    target.mkdirs()
                } else if (entry.isFile) {
                    target.parentFile?.mkdirs()
                    FileOutputStream(target).use { output ->
                        val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                        while (true) {
                            val count = tar.read(buffer)
                            if (count < 0) break
                            output.write(buffer, 0, count)
                        }
                        output.fd.sync()
                    }
                }
            }
        }
    }
}
