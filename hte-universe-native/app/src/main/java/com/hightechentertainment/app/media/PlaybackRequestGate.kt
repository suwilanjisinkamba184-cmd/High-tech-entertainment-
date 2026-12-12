package com.hightechentertainment.app.media

import java.util.concurrent.atomic.AtomicLong

/** Invalidates asynchronous queue resolutions when a newer playback handoff begins. */
internal class PlaybackRequestGate {
    private val generation = AtomicLong(0)

    fun begin(): Long = generation.incrementAndGet()

    fun isCurrent(requestGeneration: Long): Boolean = generation.get() == requestGeneration
}
