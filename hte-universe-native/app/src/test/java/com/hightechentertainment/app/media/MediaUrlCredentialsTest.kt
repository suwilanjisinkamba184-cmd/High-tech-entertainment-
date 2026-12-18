package com.hightechentertainment.app.media

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class MediaUrlCredentialsTest {
    @Test
    fun rejectsEmbeddedCredentialsInPlayableUrls() {
        assertFalse(isPlayableInAppAudioUrl("https://user:pw@cdn.example.com/audio/song.mp3"))
        assertFalse(isPlayableVideoUrl("https://user:pw@cdn.example.com/video/clip.mp4"))
    }

    @Test
    fun stillAcceptsPlainHttpsMedia() {
        assertTrue(isPlayableInAppAudioUrl("https://cdn.example.com/audio/song.mp3"))
        assertTrue(isPlayableVideoUrl("https://cdn.example.com/video/clip.mp4"))
    }
}
