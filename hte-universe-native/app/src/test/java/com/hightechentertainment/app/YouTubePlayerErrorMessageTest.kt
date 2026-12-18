package com.hightechentertainment.app

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class YouTubePlayerErrorMessageTest {
    @Test fun invalidVideoLinkHasActionableMessage() {
        assertTrue(youtubePlayerErrorMessage(2).contains("link is invalid"))
    }

    @Test fun unavailableVideoHasActionableMessage() {
        assertTrue(youtubePlayerErrorMessage(100).contains("unavailable or private"))
        assertTrue(youtubePlayerErrorMessage(100).contains("removed from the HTE video catalogue"))
    }

    @Test fun disabledEmbeddingExplainsOwnerRestriction() {
        val message101 = youtubePlayerErrorMessage(101)
        val message150 = youtubePlayerErrorMessage(150)
        assertTrue(message101.contains("disabled embedded playback"))
        assertTrue(message150.contains("disabled embedded playback"))
        assertTrue(message101.contains("removed from the HTE video catalogue"))
        assertTrue(message150.contains("removed from the HTE video catalogue"))
    }

    @Test fun missingPlayerIdentityDoesNotOfferExternalFallback() {
        val message = youtubePlayerErrorMessage(153)
        assertTrue(message.contains("Playback is unavailable in the app"))
        assertTrue(message.contains("retry later"))
        assertFalse(message.contains("open the video in YouTube"))
    }
}
