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

/** Downloads optional offline speech models only after the user asks. */
internal class HteVoiceModelManager(context: Context) {
    private val root = File(context.applicationContext.filesDir, "hte-voice-models")
    val asrDirectory: File get() = File(root, "sherpa-onnx-streaming-zipformer-en-20M-2023-02-17")
    val kokoroDirectory: File get() = File(root, "kokoro-en-v0_19")

    fun isReady(): Boolean =
        File(asrDirectory, "encoder-epoch-99-avg-1.int8.onnx").isFile &&
            File(asrDirectory, "decoder-epoch-99-avg-1.onnx").isFile &&
            File(asrDirectory, "joiner-epoch-99-avg-1.int8.onnx").isFile &&
            File(asrDirectory, "tokens.txt").isFile &&
            File(kokoroDirectory, "model.onnx").isFile &&
            File(kokoroDirectory, "voices.bin").isFile &&
            File(kokoroDirectory, "tokens.txt").isFile &&
            File(kokoroDirectory, "espeak-ng-data").isDirectory

    suspend fun install(onProgress: (String) -> Unit) = withContext(Dispatchers.IO) {
        root.mkdirs()
        if (!File(asrDirectory, "encoder-epoch-99-avg-1.int8.onnx").isFile) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17.tar.bz2",
                File(root, "asr-model.tar.bz2"), root,
                "Downloading offline English speech recognition", onProgress
            )
        }
        require(
            File(asrDirectory, "encoder-epoch-99-avg-1.int8.onnx").isFile &&
                File(asrDirectory, "decoder-epoch-99-avg-1.onnx").isFile &&
                File(asrDirectory, "joiner-epoch-99-avg-1.int8.onnx").isFile &&
                File(asrDirectory, "tokens.txt").isFile
        ) { "The offline speech-recognition model archive is incomplete." }

        if (!File(kokoroDirectory, "model.onnx").isFile) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/kokoro-en-v0_19.tar.bz2",
                File(root, "kokoro-model.tar.bz2"), root,
                "Downloading Kokoro offline voice", onProgress
            )
        }
        require(
            File(kokoroDirectory, "model.onnx").isFile &&
                File(kokoroDirectory, "voices.bin").isFile &&
                File(kokoroDirectory, "tokens.txt").isFile
        ) { "The Kokoro voice model archive is incomplete." }

        if (!File(kokoroDirectory, "espeak-ng-data").isDirectory) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/espeak-ng-data.tar.bz2",
                File(root, "espeak-ng-data.tar.bz2"), kokoroDirectory,
                "Installing Kokoro pronunciation data", onProgress
            )
        }
        require(isReady()) { "The offline HTE voice models did not pass their file checks." }
        onProgress("Offline HTE voice models are ready")
    }

    private fun downloadAndExtract(
        url: String, archive: File, destination: File, label: String,
        onProgress: (String) -> Unit
    ) {
        onProgress("$label…")
        val connection = (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 20_000
            readTimeout = 60_000
            instanceFollowRedirects = true
            requestMethod = "GET"
        }
        try {
            connection.connect()
            check(connection.responseCode in 200..299) { "$label failed (HTTP ${connection.responseCode})." }
            val total = connection.contentLengthLong
            val temporary = File(archive.parentFile, archive.name + ".part")
            connection.inputStream.use { input ->
                FileOutputStream(temporary).use { output ->
                    val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                    var copied = 0L
                    while (true) {
                        val count = input.read(buffer)
                        if (count < 0) break
                        output.write(buffer, 0, count)
                        copied += count
                        if (total > 0L) onProgress("$label… ${(copied * 100L / total).coerceIn(0L, 100L)}%")
                    }
                    output.fd.sync()
                }
            }
            check(temporary.length() > 0L) { "$label returned an empty file." }
            if (archive.exists()) archive.delete()
            check(temporary.renameTo(archive)) { "Could not prepare the downloaded voice model archive." }
            extractTarBz2(archive, destination)
            archive.delete()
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
