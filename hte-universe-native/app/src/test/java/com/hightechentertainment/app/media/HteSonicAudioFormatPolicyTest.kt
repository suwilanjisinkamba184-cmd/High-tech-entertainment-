package com.hightechentertainment.app.media

import androidx.media3.common.C
import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class HteSonicAudioFormatPolicyTest {
    @Test
    fun allowsOnlyAvailablePcm16MonoAndStereo() {
        assertTrue(supportsSonicAudioFormat(C.ENCODING_PCM_16BIT, 1, true))
        assertTrue(supportsSonicAudioFormat(C.ENCODING_PCM_16BIT, 2, true))
        assertFalse(supportsSonicAudioFormat(C.ENCODING_PCM_16BIT, 6, true))
        assertFalse(supportsSonicAudioFormat(C.ENCODING_PCM_16BIT, 8, true))
        assertFalse(supportsSonicAudioFormat(C.ENCODING_PCM_FLOAT, 2, true))
        assertFalse(supportsSonicAudioFormat(C.ENCODING_PCM_16BIT, 2, false))
    }
}
