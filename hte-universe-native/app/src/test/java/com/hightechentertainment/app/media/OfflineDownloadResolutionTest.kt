package com.hightechentertainment.app.media

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class OfflineDownloadResolutionTest {
    @Test
    fun resolvesOnlyCompletedDownloadForExactSourceUrl() {
        val records = listOf(
            OfflineDownloadRecord(
                id = 1L, title = "Song", mediaType = "audio", status = "Downloaded",
                localUri = "content://downloads/my_downloads/1", sourceUrl = "https://cdn.example.com/song.mp3?token=old",
                mediaId = "track-1"
            ),
            OfflineDownloadRecord(
                id = 2L, title = "Video", mediaType = "video", status = "Downloading",
                localUri = null, sourceUrl = "https://cdn.example.com/video.mp4"
            ),
            OfflineDownloadRecord(
                id = 3L, title = "Other", mediaType = "video", status = "Downloaded",
                localUri = "content://downloads/my_downloads/3", sourceUrl = "https://cdn.example.com/other.mp4"
            )
        )

        assertEquals(
            "content://downloads/my_downloads/1",
            resolveDownloadedLocalUri(records, "https://cdn.example.com/song.mp3?token=old", "track-1")
        )
        assertNull(resolveDownloadedLocalUri(records, "https://cdn.example.com/video.mp4", "video-1"))
        assertNull(resolveDownloadedLocalUri(records, "https://cdn.example.com/missing.mp4"))
    }
    @Test
    fun resolvesCompletedDownloadByStableMediaIdWithoutPersistedSignedUrl() {
        val records = listOf(
            OfflineDownloadRecord(
                id = 4L, title = "Offline song", mediaType = "audio", status = "Downloaded",
                localUri = "content://downloads/my_downloads/4", sourceUrl = "", mediaId = "track-4",
            ),
        )

        assertEquals(
            "content://downloads/my_downloads/4",
            resolveDownloadedLocalUri(records, null, "track-4"),
        )
    }

    @Test
    fun resolvesCompletedDownloadByStableMediaIdWhenSignedUrlChanges() {
        val records = listOf(
            OfflineDownloadRecord(
                id = 1L, title = "Song", mediaType = "audio", status = "Downloaded",
                localUri = "content://downloads/my_downloads/1",
                sourceUrl = "https://cdn.example.com/song.mp3?token=old", mediaId = "track-1",
            ),
            OfflineDownloadRecord(
                id = 2L, title = "Video", mediaType = "video", status = "Downloaded",
                localUri = "content://downloads/my_downloads/2",
                sourceUrl = "https://cdn.example.com/video.mp4", mediaId = "track-2",
            ),
        )

        assertEquals(
            "content://downloads/my_downloads/1",
            resolveDownloadedLocalUri(records, "https://cdn.example.com/song.mp3?token=new", "track-1"),
        )
        assertNull(
            resolveDownloadedLocalUri(records, "https://cdn.example.com/song.mp3?token=new", "missing-track"),
        )
    }

}
