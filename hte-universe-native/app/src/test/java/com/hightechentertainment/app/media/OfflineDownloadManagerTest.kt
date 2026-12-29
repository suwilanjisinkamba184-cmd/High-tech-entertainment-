package com.hightechentertainment.app.media

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class OfflineDownloadManagerTest {
    @Test fun acceptsSecureHttpsMediaUrls() {
        assertTrue(isSecureMediaDownloadUrl("https://cdn.example.com/audio/track.mp3"))
        assertTrue(isSecureMediaDownloadUrl("HTTPS://cdn.example.com/video/clip.mp4"))
    }
    @Test fun resolvesCompletedLegacyAudioByDownloadId() {
        val legacy = OfflineDownloadRecord(
            id = 41L,
            title = "Legacy track",
            mediaType = "audio",
            status = "Downloaded",
            localUri = "file:///data/user/0/com.hightechentertainment.app/files/legacy.mp3",
            mediaId = null,
        )
        assertEquals(
            legacy,
            resolveCompletedOfflineAudioDownload(listOf(legacy), 41L),
        )
    }

    @Test fun rejectsIncompleteVideoOrUnsafeOfflineRecords() {
        val incomplete = OfflineDownloadRecord(
            id = 42L, title = "Pending", mediaType = "audio",
            status = "Downloading", localUri = "file:///data/user/0/track.mp3",
        )
        val video = OfflineDownloadRecord(
            id = 43L, title = "Video", mediaType = "video",
            status = "Downloaded", localUri = "file:///data/user/0/video.mp4",
        )
        val unsafe = OfflineDownloadRecord(
            id = 44L, title = "Unsafe", mediaType = "audio",
            status = "Downloaded", localUri = "https://example.com/track.mp3",
        )
        val records = listOf(incomplete, video, unsafe)
        assertNull(resolveCompletedOfflineAudioDownload(records, 42L))
        assertNull(resolveCompletedOfflineAudioDownload(records, 43L))
        assertNull(resolveCompletedOfflineAudioDownload(records, 44L))
    }

    @Test fun rejectsInsecureOrMalformedMediaUrls() {
        assertFalse(isSecureMediaDownloadUrl("http://cdn.example.com/audio/track.mp3"))
        assertFalse(isSecureMediaDownloadUrl("file:///sdcard/track.mp3"))
        assertFalse(isSecureMediaDownloadUrl("javascript:alert(1)"))
        assertFalse(isSecureMediaDownloadUrl("https://user:password@cdn.example.com/track.mp3"))
        assertFalse(isSecureMediaDownloadUrl("not a URL"))
    }
}
