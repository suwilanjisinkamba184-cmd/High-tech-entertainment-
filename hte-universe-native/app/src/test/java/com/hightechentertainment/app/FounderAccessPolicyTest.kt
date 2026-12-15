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
            requireFounderVideoRightsConfirmed(false)
        }
        requireFounderVideoRightsConfirmed(true)
    }
}
