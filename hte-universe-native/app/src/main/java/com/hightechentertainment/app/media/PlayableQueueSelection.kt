package com.hightechentertainment.app.media

/** Maps the caller's original selected index into a filtered playable queue. */
internal fun resolvePlayableQueueStartIndex(
    playableOriginalIndices: List<Int>,
    requestedOriginalIndex: Int,
): Int = playableOriginalIndices.indexOf(requestedOriginalIndex)
