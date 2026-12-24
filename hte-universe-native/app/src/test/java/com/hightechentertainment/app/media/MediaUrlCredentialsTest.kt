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
    fun videoDownloadRequiresExplicitHteStorageFile() {
        assertTrue(
            isApprovedHteVideoDownloadUrl(
                "https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/approved.mp4",
            ),
        )
        assertFalse(
            isApprovedHteVideoDownloadUrl(
                "https://www.youtube.com/watch?v=abcdefghijk",
            ),
        )
        assertFalse(
            isApprovedHteVideoDownloadUrl(
                "https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/live.m3u8",
            ),
        )
        assertFalse(
            isApprovedHteVideoDownloadUrl(
                "https://attacker.example/videos/approved.mp4",
            ),
        )
    }

    @Test
    fun onlySpotifyProviderLinksAreApprovedForExternalOpening() {
        assertTrue(isApprovedExternalMediaUrl("https://open.spotify.com/artist/4uLU6hMCjMI75M1A2tKUQC"))
        assertFalse(isApprovedExternalMediaUrl("https://www.youtube.com/@LJuniorZM"))
        assertFalse(isApprovedExternalMediaUrl("https://music.youtube.com/@LJuniorZM"))
        assertFalse(isApprovedExternalMediaUrl("https://youtube.com.evil/@LJuniorZM"))
        assertFalse(isApprovedExternalMediaUrl("http://www.youtube.com/@LJuniorZM"))
    }

    @Test
    fun stillAcceptsPlainHttpsMedia() {
        assertTrue(isPlayableInAppAudioUrl("https://cdn.example.com/audio/song.mp3"))
        assertTrue(isPlayableVideoUrl("https://cdn.example.com/video/clip.mp4"))
    }
}
