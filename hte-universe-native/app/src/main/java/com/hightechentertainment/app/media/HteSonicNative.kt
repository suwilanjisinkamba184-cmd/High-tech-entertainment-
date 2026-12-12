package com.hightechentertainment.app.media

import java.nio.ByteBuffer

/** Small JNI boundary. Audio buffers are direct, native-order PCM16 buffers owned by Media3. */
internal object HteSonicNative {
    val isAvailable: Boolean = runCatching {
        System.loadLibrary("hte_sonic")
        true
    }.getOrDefault(false)

    external fun nativeCreate(
        sampleRate: Int,
        channelCount: Int,
        equalizerDb: IntArray,
        equalizerEnabled: Boolean,
        bassDb: Float,
        stereoWidth: Float,
        compressorAmount: Float,
    ): Long

    external fun nativeProcess(
        handle: Long,
        input: ByteBuffer,
        inputPosition: Int,
        output: ByteBuffer,
        byteCount: Int,
    ): Boolean

    external fun nativeRelease(handle: Long)
}
