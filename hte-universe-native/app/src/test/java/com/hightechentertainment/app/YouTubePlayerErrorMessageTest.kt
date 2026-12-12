package com.hightechentertainment.app

import org.junit.Assert.assertTrue
import org.junit.Test

class YouTubePlayerErrorMessageTest {
    @Test fun invalidVideoLinkHasActionableMessage() {
        assertTrue(youtubePlayerErrorMessage(2).contains("link is invalid"))
    }

    @Test fun unavailableVideoHasActionableMessage() {
        assertTrue(youtubePlayerErrorMessage(100).contains("unavailable or private"))
    }

    @Test fun disabledEmbeddingExplainsOwnerRestriction() {
        assertTrue(youtubePlayerErrorMessage(101).contains("disabled playback"))
        assertTrue(youtubePlayerErrorMessage(150).contains("disabled playback"))
    }

    @Test fun missingPlayerIdentitySuggestsRetryAndFallback() {
        val message = youtubePlayerErrorMessage(153)
        assertTrue(message.contains("verify"))
        assertTrue(message.contains("open the video in YouTube"))
    }
}
