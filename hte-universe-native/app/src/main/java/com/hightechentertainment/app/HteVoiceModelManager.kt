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

/** Resolves an untrusted TAR entry to a canonical path strictly inside the model directory. */
internal fun resolveSafeArchiveTarget(destination: File, archiveEntryName: String): File {
    val normalizedName = archiveEntryName.replace('\\', '/')
    if (normalizedName.isBlank() || normalizedName.startsWith('/') || normalizedName.contains(':') ||
        normalizedName.contains('\u0000') || normalizedName.split('/').any { it == ".." }) {
        throw IllegalStateException("Rejected an unsafe path in the offline voice model archive.")
    }
    val canonicalRoot = destination.canonicalFile
    val canonicalRootPath = canonicalRoot.canonicalPath + File.separator
    val canonicalTarget = File(canonicalRoot, normalizedName).canonicalFile
    val canonicalTargetPath = canonicalTarget.canonicalPath
    if (!canonicalTargetPath.startsWith(canonicalRootPath)) {
        throw IllegalStateException("Rejected a voice model archive path outside its install directory.")
    }
    return canonicalTarget
}

/** Downloads optional offline models from official sherpa-onnx releases and verifies their hashes. */
internal class HteVoiceModelManager(context: Context) {
    private val root = File(context.applicationContext.filesDir, "hte-voice-models")
    val asrDirectory: File get() = File(root, "sherpa-onnx-streaming-zipformer-en-20M-2023-02-17")
    val lexiconFile: File get() = File(root, "lexicon-en-us.txt")
    val englishTnFst: File get() = File(root, "english-tn/english_tn.fst")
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

    private fun sharedTtsAssetsReady(): Boolean = lexiconFile.isFile && englishTnFst.isFile

    fun isReady(voiceId: String): Boolean {
        if (!isAsrReady() || !sharedTtsAssetsReady()) return false
        return when (VoiceAssistantVoices.resolve(voiceId).engine) {
            VoiceAssistantEngine.KOKORO ->
                File(kokoroDirectory, "model.int8.onnx").isFile &&
                    File(kokoroDirectory, "voices.bin").isFile &&
                    File(kokoroDirectory, "tokens.txt").isFile
            VoiceAssistantEngine.PIPER_LITE ->
                File(piperDirectory, "en_GB-northern_english_male-medium.onnx").isFile &&
                    File(piperDirectory, "tokens.txt").isFile
        }
    }

    suspend fun install(voiceId: String, onProgress: (String) -> Unit) = withContext(Dispatchers.IO) {
        root.mkdirs()
        if (!isReady(voiceId)) {
            val requiredSpace = when (VoiceAssistantVoices.resolve(voiceId).engine) {
                VoiceAssistantEngine.KOKORO -> 450L * 1024L * 1024L
                VoiceAssistantEngine.PIPER_LITE -> 160L * 1024L * 1024L
            }
            require(root.usableSpace >= requiredSpace) {
                "Not enough free storage for the selected offline voice. Free more device storage and try again."
            }
        }
        if (!isAsrReady()) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/asr-models/sherpa-onnx-streaming-zipformer-en-20M-2023-02-17.tar.bz2",
                File(root, "asr-model.tar.bz2"), root,
                "Downloading offline English speech recognition", onProgress,
                "9c559283e8498d3fe95913c79ca1cb454bb26281ac2b102b41306c7d752765d9"
            )
        }
        require(isAsrReady()) { "The offline speech-recognition model archive is incomplete." }

        if (!lexiconFile.isFile) {
            downloadVerifiedFile(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/lexicon-en-us.txt",
                lexiconFile,
                "Downloading English pronunciation lexicon", onProgress,
                "8b67ae549a465eee78f92ecb74644ad90c3c58ce65f19c68baf85878a10ef73a"
            )
        }
        if (!englishTnFst.isFile) {
            downloadAndExtract(
                "https://github.com/k2-fsa/sherpa-onnx/releases/download/tts-models/english-tn.tar.bz2",
                File(root, "english-tn.tar.bz2"), root,
                "Installing English number and text normalization", onProgress,
                "d8155f6f4ce83840b740061691594beff9d2d6513e254c727022152457b8d3d0"
            )
        }
        require(sharedTtsAssetsReady()) { "The English pronunciation and text-normalization files are incomplete." }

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
    }

    private fun downloadAndExtract(
        url: String,
        archive: File,
        destination: File,
        label: String,
        onProgress: (String) -> Unit,
        expectedSha256: String
    ) {
        downloadVerifiedFile(url, archive, label, onProgress, expectedSha256)
        try {
            extractTarBz2(archive, destination)
        } finally {
            archive.delete()
        }
    }

    private fun downloadVerifiedFile(
        url: String,
        destination: File,
        label: String,
        onProgress: (String) -> Unit,
        expectedSha256: String
    ) {
        onProgress(label + "…")
        destination.parentFile?.mkdirs()
        val connection = (URL(url).openConnection() as HttpURLConnection).apply {
            connectTimeout = 20_000
            readTimeout = 60_000
            instanceFollowRedirects = true
            requestMethod = "GET"
        }
        val temporary = File(destination.parentFile, destination.name + ".part")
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
            val actualSha256 = digest.digest().joinToString("") { "%02x".format(it.toInt() and 0xff) }
            check(actualSha256.equals(expectedSha256, ignoreCase = true)) {
                label + " failed its SHA-256 integrity check."
            }
            if (destination.exists()) destination.delete()
            check(temporary.renameTo(destination)) { "Could not prepare the downloaded voice model file." }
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
        val canonicalRootPath = canonicalRoot.canonicalPath + File.separator
        TarArchiveInputStream(BZip2CompressorInputStream(BufferedInputStream(archive.inputStream()))).use { tar ->
            while (true) {
                val entry = tar.nextTarEntry ?: break
                if (entry.isSymbolicLink || entry.isLink) {
                    throw IllegalStateException("Rejected a link in the offline voice model archive.")
                }
                val target = resolveSafeArchiveTarget(canonicalRoot, entry.name)
                if (entry.isDirectory) {
                    if (!target.exists() && !target.mkdirs()) {
                        throw IllegalStateException("Could not create a voice model archive directory.")
                    }
                    val safeDirectoryPath = target.canonicalPath
                    if (!safeDirectoryPath.startsWith(canonicalRootPath)) {
                        throw IllegalStateException("Rejected a voice model archive directory outside its install directory.")
                    }
                } else if (entry.isFile) {
                    val parent = target.parentFile
                        ?: throw IllegalStateException("Rejected a voice model archive entry without a parent directory.")
                    if (!parent.exists() && !parent.mkdirs()) {
                        throw IllegalStateException("Could not create a voice model archive parent directory.")
                    }
                    // Resolve and check again after creating parents to catch pre-existing
                    // or raced symlinks before opening the destination file.
                    val safeTarget = resolveSafeArchiveTarget(canonicalRoot, entry.name)
                    val safeTargetPath = safeTarget.canonicalPath
                    if (!safeTargetPath.startsWith(canonicalRootPath)) {
                        throw IllegalStateException("Rejected a voice model archive file outside its install directory.")
                    }
                    FileOutputStream(safeTarget).use { output ->
                        val buffer = ByteArray(DEFAULT_BUFFER_SIZE)
                        while (true) {
                            val count = tar.read(buffer)
                            if (count < 0) break
                            output.write(buffer, 0, count)
                        }
                        output.fd.sync()
                    }
                } else {
                    throw IllegalStateException("Rejected an unsupported entry in the offline voice model archive.")
                }
            }
        }
    }
}
