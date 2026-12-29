package com.hightechentertainment.app.media

import android.content.Context
import androidx.annotation.OptIn
import androidx.media3.common.audio.AudioProcessor
import androidx.media3.common.audio.ToInt16PcmAudioProcessor
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.DefaultAudioSink

/** Injects the optional DSP into Media3's existing audio sink; it does not create another player. */
@OptIn(markerClass = [UnstableApi::class])
internal class HteSonicRenderersFactory(
    context: Context,
    private val sonicProcessor: AudioProcessor?,
) : DefaultRenderersFactory(context) {
    override fun buildAudioSink(
        context: Context,
        enableFloatOutput: Boolean,
        enableAudioOutputPlaybackParams: Boolean,
    ): AudioSink {
        val processor = sonicProcessor ?: return super.buildAudioSink(
            context,
            enableFloatOutput,
            enableAudioOutputPlaybackParams,
        ) ?: DefaultAudioSink.Builder(context).build()
        return DefaultAudioSink.Builder(context)
            .setEnableFloatOutput(false)
            .setEnableAudioOutputPlaybackParameters(enableAudioOutputPlaybackParams)
            .setAudioProcessors(arrayOf(ToInt16PcmAudioProcessor(), processor))
            .build()
    }
}
