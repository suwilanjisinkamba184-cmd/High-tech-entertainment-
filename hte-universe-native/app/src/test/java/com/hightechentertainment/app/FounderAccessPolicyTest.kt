package com.hightechentertainment.app

import org.junit.Assert.assertFalse
import org.junit.Assert.assertThrows
import org.junit.Assert.assertTrue
import org.junit.Test

class FounderAccessPolicyTest {
    @Test fun verifiedOwnerCanSeeFounderStudio() {
        assertTrue(shouldShowFounderStudio(true, "user-1", false, "owner"))
    }

    @Test fun ordinaryMemberCannotSeeFounderStudio() {
        assertFalse(shouldShowFounderStudio(true, "user-2", false, "member"))
    }

    @Test fun roleLookupLoadingFailsClosed() {
        assertFalse(shouldShowFounderStudio(true, "user-1", true, "owner"))
    }

    @Test fun signedOutUserCannotSeeFounderStudio() {
        assertFalse(shouldShowFounderStudio(false, null, false, "owner"))
    }

    @Test fun missingIdentityCannotSeeFounderStudio() {
        assertFalse(shouldShowFounderStudio(true, null, false, "owner"))
    }

    @Test fun roleLookupFailureCannotSeeFounderStudio() {
        assertFalse(shouldShowFounderStudio(true, "user-1", false, null))
    }

    @Test fun videoUploadRequiresRightsAttestation() {
        assertThrows(IllegalArgumentException::class.java) {
            validateFounderVideoUpload(false, "video/mp4", 1L)
        }
    }

    @Test fun videoUploadAcceptsSupportedContainers() {
        listOf("video/mp4", "video/x-m4v", "video/quicktime", "video/webm").forEach { mimeType ->
            validateFounderVideoUpload(true, mimeType, 1L)
        }
    }

    @Test fun videoUploadRejectsUnsupportedMimeTypes() {
        assertThrows(IllegalArgumentException::class.java) {
            validateFounderVideoUpload(true, "application/octet-stream", 1L)
        }
    }

    @Test fun videoUploadRejectsEmptyOrOversizedFiles() {
        assertThrows(IllegalArgumentException::class.java) {
            validateFounderVideoUpload(true, "video/mp4", 0L)
        }
        assertThrows(IllegalArgumentException::class.java) {
            validateFounderVideoUpload(true, "video/mp4", 500L * 1024L * 1024L + 1L)
        }
    }
    @Test fun storageDeletionAcceptsOnlySameProjectHttpsPublicObjects() {
        assertTrue(
            trustedFounderStoragePath(
                "https://project.supabase.co/storage/v1/object/public/hte-audio/tracks/song.mp3",
                "https://project.supabase.co",
                "hte-audio",
            ) == "tracks/song.mp3",
        )
    }

    @Test fun storageDeletionPreservesLiteralPlusCharacters() {
        assertTrue(
            trustedFounderStoragePath(
                "https://project.supabase.co/storage/v1/object/public/hte-audio/tracks/live+version.mp3",
                "https://project.supabase.co",
                "hte-audio",
            ) == "tracks/live+version.mp3",
        )
    }

    @Test fun storageDeletionRejectsForeignHostsAndBuckets() {
        assertFalse(
            trustedFounderStoragePath(
                "https://attacker.example/storage/v1/object/public/hte-audio/tracks/song.mp3",
                "https://project.supabase.co",
                "hte-audio",
            ) != null,
        )
        assertFalse(
            trustedFounderStoragePath(
                "https://project.supabase.co/storage/v1/object/public/hte-videos/video.mp4",
                "https://project.supabase.co",
                "hte-audio",
            ) != null,
        )
    }

    @Test fun storageDeletionRejectsTraversalAndEncodedSeparators() {
        listOf(
            "https://project.supabase.co/storage/v1/object/public/hte-audio/../private/secret",
            "https://project.supabase.co/storage/v1/object/public/hte-audio/%2e%2e/private/secret",
            "https://project.supabase.co/storage/v1/object/public/hte-audio/folder%2F..%2Fsecret",
        ).forEach { url ->
            assertFalse(trustedFounderStoragePath(url, "https://project.supabase.co", "hte-audio") != null)
        }
    }

    @Test fun storageDeletionRejectsCredentialsAndQueryStrings() {
        assertFalse(
            trustedFounderStoragePath(
                "https://user:pass@project.supabase.co/storage/v1/object/public/hte-audio/song.mp3",
                "https://project.supabase.co",
                "hte-audio",
            ) != null,
        )
        assertFalse(
            trustedFounderStoragePath(
                "https://project.supabase.co/storage/v1/object/public/hte-audio/song.mp3?token=secret",
                "https://project.supabase.co",
                "hte-audio",
            ) != null,
        )
    }

}
