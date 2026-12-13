package com.hightechentertainment.app

/**
 * Local Kokoro voice presets. Speaker IDs are from sherpa-onnx's kokoro-en-v0_19 model.
 * The model currently offers British and American English voices, not a native Zambian voice.
 */
internal data class VoiceAssistantVoice(
    val id: String,
    val speakerId: Int,
    val label: String,
    val description: String
)

internal object VoiceAssistantVoices {
    const val DEFAULT_ID = "bm_george"

    val all = listOf(
        VoiceAssistantVoice(DEFAULT_ID, 9, "George — Deep British Male", "Male · British English · low and composed"),
        VoiceAssistantVoice("bm_lewis", 10, "Lewis — Clear British Male", "Male · British English · measured and clear"),
        VoiceAssistantVoice("am_michael", 6, "Michael — American Male", "Male · American English · warm and steady")
    )

    val default: VoiceAssistantVoice get() = all.first()
    fun find(id: String): VoiceAssistantVoice? = all.firstOrNull { it.id == id }
    fun resolve(id: String): VoiceAssistantVoice = find(id) ?: default
}
