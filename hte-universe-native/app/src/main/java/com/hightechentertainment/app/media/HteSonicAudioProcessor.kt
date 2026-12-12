package com.hightechentertainment.app.media

import androidx.media3.common.C
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.BaseAudioProcessor
import java.nio.ByteBuffer
import java.nio.ByteOrder

internal fun supportsSonicAudioFormat(
    encoding: Int,
    channelCount: Int,
    nativeAvailable: Boolean,
): Boolean =
    encoding == C.ENCODING_PCM_16BIT && channelCount in 1..2 && nativeAvailable

/**
 * Media3 PCM16 processor backed by the HTE Sonic C++ engine.
 * Non-PCM16 formats are rejected so Media3 can choose its normal compatible path.
 */
@androidx.annotation.OptIn(androidx.media3.common.util.UnstableApi::class)
internal class HteSonicAudioProcessor(
    private val equalizerDb: IntArray,
    private val equalizerEnabled: Boolean,
    private val bassDb: Float,
    private val stereoWidth: Float,
    private val compressorAmount: Float,
) : BaseAudioProcessor() {
    private var nativeHandle = 0L
    private var configured = false
    var processingFailed: Boolean = false
        private set

    override fun onConfigure(inputAudioFormat: AudioProcessor.AudioFormat): AudioProcessor.AudioFormat {
        if (!supportsSonicAudioFormat(
                inputAudioFormat.encoding,
                inputAudioFormat.channelCount,
                HteSonicNative.isAvailable,
            )
        ) {
            // Let Media3's normal audio path handle formats Sonic does not support.
            configured = false
            return AudioProcessor.AudioFormat.NOT_SET
        }
        configured = true
        return inputAudioFormat
    }

    override fun onFlush(streamMetadata: AudioProcessor.StreamMetadata) {
        releaseEngine()
        processingFailed = false
        if (configured) {
            nativeHandle = runCatching {
                HteSonicNative.nativeCreate(
                    inputAudioFormat.sampleRate,
                    inputAudioFormat.channelCount,
                    equalizerDb,
                    equalizerEnabled,
                    bassDb,
                    stereoWidth,
                    compressorAmount,
                )
            }.getOrDefault(0L)
            if (nativeHandle == 0L) processingFailed = true
        }
    }

    override fun queueInput(inputBuffer: ByteBuffer) {
        val bytes = inputBuffer.remaining()
        if (bytes == 0) return
        val output = replaceOutputBuffer(bytes).order(ByteOrder.nativeOrder())
        val processed = nativeHandle != 0L && !processingFailed &&
            HteSonicNative.nativeProcess(
                nativeHandle,
                inputBuffer,
                inputBuffer.position(),
                output,
                bytes,
            )
        if (processed) {
            inputBuffer.position(inputBuffer.limit())
            output.position(bytes)
        } else {
            processingFailed = true
            releaseEngine()
            output.put(inputBuffer)
        }
        output.flip()
    }

    override fun onReset() {
        configured = false
        releaseEngine()
    }

    private fun releaseEngine() {
        if (nativeHandle != 0L) {
            HteSonicNative.nativeRelease(nativeHandle)
            nativeHandle = 0L
        }
    }
}
