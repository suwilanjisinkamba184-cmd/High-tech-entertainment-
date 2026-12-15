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

/** Validate the rights attestation, supported container MIME type and upload size before storage. */
internal fun validateFounderVideoUpload(
    rightsConfirmed: Boolean,
    mimeType: String,
    size: Long,
) {
    requireFounderVideoRightsConfirmed(rightsConfirmed)
    val normalizedMimeType = mimeType.substringBefore(';').trim().lowercase()
    require(
        normalizedMimeType in setOf(
            "video/mp4",
            "video/x-m4v",
            "video/quicktime",
            "video/webm",
        )
    ) {
        "Choose an MP4, M4V, MOV or WebM video."
    }
    require(size in 1L..(500L * 1024L * 1024L)) {
        "Video files must be between 1 byte and 500 MB."
    }
}
