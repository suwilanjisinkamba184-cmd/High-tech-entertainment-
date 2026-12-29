package com.hightechentertainment.app.media

import androidx.test.ext.junit.runners.AndroidJUnit4
import java.nio.ByteBuffer
import java.nio.ByteOrder
import org.junit.Assert.assertNotEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

@RunWith(AndroidJUnit4::class)
class HteSonicNativeInstrumentedTest {
    @Test
    fun nativeLibraryProcessesDirectPcmAndKeepsSamplesBelowLimiterCeiling() {
        assertTrue("HTE Sonic native library must be packaged for this ABI", HteSonicNative.isAvailable)

        val handle = HteSonicNative.nativeCreate(
            sampleRate = 48_000,
            channelCount = 2,
            equalizerDb = IntArray(10),
            equalizerEnabled = true,
            bassDb = 0f,
            stereoWidth = 1f,
            compressorAmount = 0f,
        )
        assertNotEquals("Native DSP engine should initialise", 0L, handle)

        try {
            val input = ByteBuffer.allocateDirect(4096).order(ByteOrder.nativeOrder())
            val output = ByteBuffer.allocateDirect(4096).order(ByteOrder.nativeOrder())
            repeat(4096 / Short.SIZE_BYTES) {
                input.putShort(30_000)
            }
            input.flip()

            assertTrue(
                "Native DSP should accept aligned direct PCM16 buffers",
                HteSonicNative.nativeProcess(handle, input, 0, output, 4096),
            )
            output.position(0)
            repeat(4096 / Short.SIZE_BYTES) {
                val sample = output.short.toInt()
                assertTrue("Limiter output must remain below the configured ceiling", sample in -31_653..31_653)
            }
        } finally {
            HteSonicNative.nativeRelease(handle)
        }
    }
}
