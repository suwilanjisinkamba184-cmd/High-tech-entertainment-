package com.hightechentertainment.app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VoiceAssistantVoicesTest {
    @Test
    fun defaultVoiceIsAvailable() {
        assertNotNull(VoiceAssistantVoices.find(VoiceAssistantVoices.DEFAULT_ID))
        assertEquals(VoiceAssistantVoices.DEFAULT_ID, VoiceAssistantVoices.default.id)
    }

    @Test
    fun voiceChoicesHaveUniqueIdsAndIncludeLowMemoryFallback() {
        assertEquals(4, VoiceAssistantVoices.all.size)
        assertEquals(4, VoiceAssistantVoices.all.map { it.id }.distinct().size)
        assertTrue(VoiceAssistantVoices.all.all { it.label.isNotBlank() && it.description.isNotBlank() })
        assertEquals(VoiceAssistantEngine.PIPER_LITE, VoiceAssistantVoices.resolve(VoiceAssistantVoices.LOW_MEMORY_DEFAULT_ID).engine)
    }

    @Test
    fun preservesSupportedVoicePreset() {
        assertEquals(VoiceAssistantVoices.DEFAULT_ID, VoiceAssistantVoices.resolveId(VoiceAssistantVoices.DEFAULT_ID))
    }

    @Test
    fun repairsStaleStoredVoiceIdToCurrentDefault() {
        assertEquals(VoiceAssistantVoices.DEFAULT_ID, VoiceAssistantVoices.resolveId("deleted_or_old_voice_id"))
    }
}
