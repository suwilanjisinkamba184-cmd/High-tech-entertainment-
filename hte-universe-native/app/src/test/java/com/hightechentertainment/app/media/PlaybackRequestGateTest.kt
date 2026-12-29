package com.hightechentertainment.app.media

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class PlaybackRequestGateTest {
    @Test
    fun newerQueueOrExternalHandoffInvalidatesPendingResolution() {
        val gate = PlaybackRequestGate()
        val firstQueue = gate.begin()
        assertTrue(gate.isCurrent(firstQueue))

        val externalHandoff = gate.begin()
        assertFalse(gate.isCurrent(firstQueue))
        assertTrue(gate.isCurrent(externalHandoff))

        val laterQueue = gate.begin()
        assertFalse(gate.isCurrent(externalHandoff))
        assertTrue(gate.isCurrent(laterQueue))
    }
}
