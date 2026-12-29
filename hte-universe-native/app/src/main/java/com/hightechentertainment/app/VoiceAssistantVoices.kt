package com.hightechentertainment.app

internal enum class VoiceAssistantEngine {
    KOKORO,
    PIPER_LITE
}

internal data class VoiceAssistantVoice(
    val id: String,
    val speakerId: Int,
    val label: String,
    val description: String,
    val engine: VoiceAssistantEngine
)

/** Speaker IDs match the official sherpa-onnx English Kokoro v0.19 model. */
internal object VoiceAssistantVoices {
    const val DEFAULT_ID = "bm_george"
    const val LOW_MEMORY_DEFAULT_ID = "north_male_lite"

    val all = listOf(
        VoiceAssistantVoice(DEFAULT_ID, 9, "George — Deep British Male", "Kokoro · British English · low and composed", VoiceAssistantEngine.KOKORO),
        VoiceAssistantVoice("bm_lewis", 10, "Lewis — Clear British Male", "Kokoro · British English · measured and clear", VoiceAssistantEngine.KOKORO),
        VoiceAssistantVoice("am_michael", 6, "Michael — American Male", "Kokoro · American English · warm and steady", VoiceAssistantEngine.KOKORO),
        VoiceAssistantVoice(LOW_MEMORY_DEFAULT_ID, 0, "North — Lightweight British Male", "Piper · Northern English · designed for low-memory phones", VoiceAssistantEngine.PIPER_LITE)
    )

    val default: VoiceAssistantVoice get() = all.first()
    fun find(id: String): VoiceAssistantVoice? = all.firstOrNull { it.id == id }
    fun resolve(id: String): VoiceAssistantVoice = find(id) ?: default
    fun resolveId(id: String): String = resolve(id).id
}
