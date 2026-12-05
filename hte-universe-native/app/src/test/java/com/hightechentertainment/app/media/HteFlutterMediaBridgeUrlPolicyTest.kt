package com.hightechentertainment.app.media

import org.junit.Assert.assertFalse
import org.junit.Assert.assertTrue
import org.junit.Test

class HteFlutterMediaBridgeUrlPolicyTest {
    @Test
    fun acceptsDirectSecureHostedVideoFiles() {
        assertTrue(isDirectVideoPlaybackUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/videos/clip.mp4"))
        assertTrue(isDirectVideoPlaybackUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-video/videos/clip.webm?token=abc"))
    }

    @Test
    fun offlineAudioRequiresSignedTemporaryBucketAndToken() {
        assertTrue(isDirectDownloadAudioUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret"))
        assertFalse(isDirectDownloadAudioUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/downloads/abc.mp3"))
        assertFalse(isDirectDownloadAudioUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/sign/hte-download-temp/requests/abc.mp3"))
        assertFalse(isDirectDownloadAudioUrl("https://attacker.example/storage/v1/object/sign/hte-download-temp/requests/abc.mp3?token=secret"))
    }

    @Test
    fun rejectsWrongStorageBucketsForPlayback() {
        assertFalse(isDirectVideoPlaybackUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-audio/videos/clip.mp4"))
    }

    @Test
    fun rejectsProviderPagesAndNonVideoFiles() {
        assertFalse(isDirectVideoPlaybackUrl("https://www.youtube.com/watch?v=abcdefghijk"))
        assertFalse(isDirectVideoPlaybackUrl("https://open.spotify.com/track/example"))
        assertFalse(isDirectVideoPlaybackUrl("https://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/watch.html"))
        assertFalse(isDirectVideoPlaybackUrl("http://wqrxacjbsldbnoekbkbf.supabase.co/storage/v1/object/public/hte-video/clip.mp4"))
        assertFalse(isDirectVideoPlaybackUrl("https://attacker.example/videos/clip.mp4"))
        assertFalse(isDirectVideoPlaybackUrl("https://wqrxacjbsldbnoekbkbf.supabase.co:8443/videos/clip.mp4"))
    }
}
