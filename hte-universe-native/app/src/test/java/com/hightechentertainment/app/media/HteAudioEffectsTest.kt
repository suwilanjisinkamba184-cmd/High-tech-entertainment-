package com.hightechentertainment.app.media

import org.junit.Assert.assertEquals
import org.junit.Test

class HteAudioEffectsTest {
    @Test
    fun interpolatesTheSavedCurveAtEachStandardBand() {
        val gains = listOf(-9, -7, -5, -3, -1, 1, 3, 5, 7, 9)

        HTE_EQUALIZER_FREQUENCIES_HZ.forEachIndexed { index, frequency ->
            assertEquals(gains[index].toFloat(), interpolateEqualizerGain(frequency, gains), 0.001f)
        }
    }

    @Test
    fun clampsFrequenciesOutsideTheSupportedCurve() {
        val gains = listOf(-9, -7, -5, -3, -1, 1, 3, 5, 7, 9)

        assertEquals(-9f, interpolateEqualizerGain(1f, gains), 0.001f)
        assertEquals(9f, interpolateEqualizerGain(24_000f, gains), 0.001f)
    }

    @Test
    fun rejectsCurvesWithTheWrongBandCount() {
        assertEquals(0f, interpolateEqualizerGain(1_000f, listOf(0, 1, 2)), 0.001f)
    }
}
