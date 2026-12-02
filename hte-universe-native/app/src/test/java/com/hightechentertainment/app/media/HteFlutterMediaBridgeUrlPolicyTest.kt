package com.hightechentertainment.app.media

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class HteFlutterMediaBridgeUrlPolicyTest {
    @Test
    fun acceptsDirectSecureHostedVideoFiles() {
        assertTrue(isDirectVideoPlaybackUrl("https://cdn.hightech.example/videos/clip.mp4"))
        assertTrue(isDirectVideoPlaybackUrl("https://cdn.hightech.example/videos/clip.webm?token=abc"))
    }

    @Test
    fun rejectsProviderPagesAndNonVideoFiles() {
        assertFalse(isDirectVideoPlaybackUrl("https://www.youtube.com/watch?v=abcdefghijk"))
        assertFalse(isDirectVideoPlaybackUrl("https://open.spotify.com/track/example"))
        assertFalse(isDirectVideoPlaybackUrl("https://cdn.hightech.example/videos/watch.html"))
        assertFalse(isDirectVideoPlaybackUrl("http://cdn.hightech.example/videos/clip.mp4"))
    }
}
