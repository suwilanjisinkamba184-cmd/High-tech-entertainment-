package com.hightechentertainment.app

import android.content.Context
import android.content.SharedPreferences
import androidx.core.content.edit
import kotlin.math.roundToInt

/** True only when the current download policy and Data Saver both permit metered media downloads. */
internal fun allowsMeteredMediaDownloads(networkPolicy: String, dataSaverEnabled: Boolean): Boolean =
    networkPolicy == "WIFI_AND_MOBILE" && !dataSaverEnabled

/** Keeps Wi-Fi-only update downloads off metered connections, including network handoffs. */
internal fun allowsUpdateDownload(networkPolicy: String, isMeteredNetwork: Boolean): Boolean =
    networkPolicy != "WIFI_ONLY" || !isMeteredNetwork

/** Local, non-sensitive preferences. Secrets and authentication tokens never belong here. */
class AppSettingsStore(context: Context) {
    private val preferences = context.applicationContext.getSharedPreferences("hte_universe_preferences", Context.MODE_PRIVATE)

    var notificationsEnabled: Boolean
        get() = preferences.getBoolean("notifications_enabled", false)
        set(value) { preferences.edit { putBoolean("notifications_enabled", value) } }

    var autoplayNext: Boolean
        get() = preferences.getBoolean("autoplay_next", true)
        set(value) { preferences.edit { putBoolean("autoplay_next", value) } }

    var dataSaver: Boolean
        get() = preferences.getBoolean("data_saver", false)
        set(value) { preferences.edit { putBoolean("data_saver", value) } }

    var networkPolicy: String
        get() = preferences.getString("network_policy", "WIFI_AND_MOBILE") ?: "WIFI_AND_MOBILE"
        set(value) { preferences.edit { putString("network_policy", value) } }

    var updateNetworkPolicy: String
        get() = preferences.getString("update_network_policy", "WIFI_ONLY") ?: "WIFI_ONLY"
        set(value) { preferences.edit { putString("update_network_policy", value) } }

    var streamingQuality: String
        get() = preferences.getString("streaming_quality", "AUTO") ?: "AUTO"
        set(value) { preferences.edit { putString("streaming_quality", value) } }

    var downloadQuality: String
        get() = preferences.getString("download_quality", "HIGH") ?: "HIGH"
        set(value) { preferences.edit { putString("download_quality", value) } }

    var videoQuality: String
        get() = preferences.getString("video_quality", "AUTO") ?: "AUTO"
        set(value) { preferences.edit { putString("video_quality", value) } }

    val hasVoiceAssistantVoicePreference: Boolean
        get() = preferences.contains("voice_assistant_voice_id")

    var voiceAssistantVoiceId: String
        get() = preferences.getString("voice_assistant_voice_id", VoiceAssistantVoices.DEFAULT_ID) ?: VoiceAssistantVoices.DEFAULT_ID
        set(value) { preferences.edit { putString("voice_assistant_voice_id", value) } }

    var backgroundPlayback: Boolean
        get() = preferences.getBoolean("background_playback", true)
        set(value) { preferences.edit { putBoolean("background_playback", value) } }

    var startupSoundEnabled: Boolean
        get() = preferences.getBoolean("startup_sound_enabled", true)
        set(value) { preferences.edit { putBoolean("startup_sound_enabled", value) } }

    var reduceMotion: Boolean
        get() = preferences.getBoolean("reduce_motion", false)
        set(value) { preferences.edit { putBoolean("reduce_motion", value) } }

    /** Observe live changes so accessibility preferences take effect without restarting the app. */
    fun observeReduceMotion(onChanged: (Boolean) -> Unit): () -> Unit {
        val listener = SharedPreferences.OnSharedPreferenceChangeListener { _, key ->
            if (key == "reduce_motion") onChanged(reduceMotion)
        }
        preferences.registerOnSharedPreferenceChangeListener(listener)
        return { preferences.unregisterOnSharedPreferenceChangeListener(listener) }
    }

    var personalisedRecommendations: Boolean
        get() = preferences.getBoolean("personalised_recommendations", true)
        set(value) { preferences.edit { putBoolean("personalised_recommendations", value) } }

    /** Native DSP is opt-in until device acceptance and performance gates pass. */
    var sonicEngineEnabled: Boolean
        get() = preferences.getBoolean("sonic_engine_enabled", false)
        set(value) { preferences.edit { putBoolean("sonic_engine_enabled", value) } }

    var sonicBassBoostDb: Float
        get() = preferences.getFloat("sonic_bass_boost_db", 0f).coerceIn(-6f, 9f)
        set(value) { preferences.edit { putFloat("sonic_bass_boost_db", value.coerceIn(-6f, 9f)) } }

    var sonicStereoWidth: Float
        get() = preferences.getFloat("sonic_stereo_width", 1f).coerceIn(0f, 1.5f)
        set(value) { preferences.edit { putFloat("sonic_stereo_width", value.coerceIn(0f, 1.5f)) } }

    var sonicCompressorAmount: Float
        get() = preferences.getFloat("sonic_compressor_amount", 0f).coerceIn(0f, 1f)
        set(value) { preferences.edit { putFloat("sonic_compressor_amount", value.coerceIn(0f, 1f)) } }

    var equalizerEnabled: Boolean
        get() = preferences.getBoolean("equalizer_enabled", false)
        set(value) { preferences.edit { putBoolean("equalizer_enabled", value) } }

    var equalizerPreset: String
        get() = preferences.getString("equalizer_preset", "FLAT") ?: "FLAT"
        set(value) { preferences.edit { putString("equalizer_preset", value) } }

    fun equalizerBands(): List<Int> {
        val stored = preferences.getString("equalizer_bands", null)?.split(",")?.mapNotNull { it.toIntOrNull() }.orEmpty()
        val normalized = normalizeEqualizerBands(stored)
        if (stored != normalized) setEqualizerBands(normalized)
        return normalized
    }

    fun setEqualizerBands(values: List<Int>) {
        require(values.size == 10) { "The HTE equalizer requires ten standard bands." }
        preferences.edit { putString("equalizer_bands", values.map { it.coerceIn(-12, 12) }.joinToString(",")) }
    }

    fun clearPreferences() {
        preferences.edit { clear() }
    }
}

/** Migrates the previous five-control curve to the new ten-band format. */
internal fun normalizeEqualizerBands(values: List<Int>): List<Int> = when (values.size) {
    10 -> values.map { it.coerceIn(-12, 12) }
    5 -> List(10) { index ->
        val position = index * (values.lastIndex / 9f)
        val lower = position.toInt().coerceIn(0, values.lastIndex)
        val upper = (lower + 1).coerceAtMost(values.lastIndex)
        (values[lower] + (values[upper] - values[lower]) * (position - lower)).roundToInt().coerceIn(-12, 12)
    }
    else -> List(10) { 0 }
}
