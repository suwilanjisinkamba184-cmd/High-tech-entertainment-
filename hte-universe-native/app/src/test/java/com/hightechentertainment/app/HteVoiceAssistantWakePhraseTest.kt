package com.hightechentertainment.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test

class HteVoiceAssistantWakePhraseTest {
    @Test fun detectsTheRequestedHeyHteWakePhrase() {
        assertTrue(HteVoiceAssistantEngine.containsWakePhrase("Hey HTE"))
        assertTrue(HteVoiceAssistantEngine.containsWakePhrase("hey h t e"))
    }

    @Test fun acceptsTheExpandedHighTechWakePhrase() {
        assertTrue(HteVoiceAssistantEngine.containsWakePhrase("Hey High Tech Entertainment"))
    }

    @Test fun doesNotWakeForAnUnrelatedMentionOfHte() {
        assertFalse(HteVoiceAssistantEngine.containsWakePhrase("I use HTE Universe every day"))
    }

    @Test fun removesWakePhraseBeforeRoutingTheCommand() {
        assertEquals("pause music", HteVoiceAssistantEngine.removeWakePhrase("Hey HTE, pause music"))
    }

    @Test fun lowMemoryPresetUsesTheLightweightPiperEngine() {
        val voice = VoiceAssistantVoices.resolve(VoiceAssistantVoices.LOW_MEMORY_DEFAULT_ID)
        assertEquals(VoiceAssistantEngine.PIPER_LITE, voice.engine)
        assertEquals(0, voice.speakerId)
    }

    @Test fun kokoroMalePresetsUseThePublishedSpeakerIds() {
        assertEquals(9, VoiceAssistantVoices.resolve("bm_george").speakerId)
        assertEquals(10, VoiceAssistantVoices.resolve("bm_lewis").speakerId)
        assertEquals(6, VoiceAssistantVoices.resolve("am_michael").speakerId)
    }
}
