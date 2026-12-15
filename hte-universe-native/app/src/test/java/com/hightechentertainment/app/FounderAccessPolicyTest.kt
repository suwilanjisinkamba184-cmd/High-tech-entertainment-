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
}
