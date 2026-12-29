package com.hightechentertainment.app.media

import org.junit.Assert.assertEquals
import org.junit.Test

class PlayableQueueSelectionTest {
    @Test
    fun mapsSelectedOriginalItemAfterEarlierItemsAreFiltered() {
        assertEquals(1, resolvePlayableQueueStartIndex(listOf(0, 2, 3), 2))
    }

    @Test
    fun rejectsSelectedItemWhenItWasFilteredOut() {
        assertEquals(-1, resolvePlayableQueueStartIndex(listOf(0, 2, 3), 1))
    }

    @Test
    fun rejectsOutOfRangeSelection() {
        assertEquals(-1, resolvePlayableQueueStartIndex(listOf(0, 2, 3), 8))
    }
}
