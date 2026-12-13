package com.hightechentertainment.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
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
}
