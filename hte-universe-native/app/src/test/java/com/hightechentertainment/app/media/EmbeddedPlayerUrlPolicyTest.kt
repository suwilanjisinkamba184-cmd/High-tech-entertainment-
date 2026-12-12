package com.hightechentertainment.app.media

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class EmbeddedPlayerUrlPolicyTest {
    @Test
    fun allowsYouTubePlayerAndAppHosts() {
        assertTrue(isAllowedEmbeddedPlayerUrl("https://www.youtube.com/embed/abc123"))
        assertTrue(isAllowedEmbeddedPlayerUrl("https://www.youtube-nocookie.com/embed/abc123"))
        assertTrue(isAllowedEmbeddedPlayerUrl("https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/"))
        assertTrue(isAllowedEmbeddedPlayerUrl("https://com.hightechentertainment.app/"))
        assertTrue(isAllowedEmbeddedPlayerUrl("https://open.spotify.com/embed/track/x"))
    }

    @Test
    fun blocksOtherSitesAndUnsafeSchemes() {
        assertFalse(isAllowedEmbeddedPlayerUrl("https://example.com/phish"))
        assertFalse(isAllowedEmbeddedPlayerUrl("https://youtube.com.evil.example/embed/x"))
        assertFalse(isAllowedEmbeddedPlayerUrl("http://www.youtube.com/embed/abc123"))
        assertFalse(isAllowedEmbeddedPlayerUrl("intent://example.com#Intent;end"))
        assertFalse(isAllowedEmbeddedPlayerUrl("https://user:pw@www.youtube.com/embed/x"))
        assertFalse(isAllowedEmbeddedPlayerUrl("javascript:alert(1)"))
        assertFalse(isAllowedEmbeddedPlayerUrl("not a url"))
    }
}
