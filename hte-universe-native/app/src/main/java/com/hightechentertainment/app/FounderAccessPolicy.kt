package com.hightechentertainment.app

/** Fail-closed UI gate for owner-only Founder Studio surfaces. */
internal fun shouldShowFounderStudio(
    isSignedIn: Boolean,
    userId: String?,
    isLoadingRole: Boolean,
    role: String?
): Boolean = isSignedIn && !userId.isNullOrBlank() && !isLoadingRole &&
    role.equals("owner", ignoreCase = true)

/** Prevent a founder upload from bypassing the explicit video ownership/licensing attestation. */
internal fun requireFounderVideoRightsConfirmed(confirmed: Boolean) {
    require(confirmed) {
        "Confirm that you own this video or have permission to upload and distribute it."
    }
}
