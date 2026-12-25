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

/** Extract a deletable object path only from this project's HTTPS public Storage URL. */
internal fun trustedFounderStoragePath(
    rawUrl: String?,
    supabaseUrl: String,
    bucketId: String,
): String? {
    if (rawUrl.isNullOrBlank() || bucketId.isBlank()) return null
    return runCatching {
        val url = java.net.URI(rawUrl)
        val project = java.net.URI(supabaseUrl)
        val effectivePort = if (url.port == -1) 443 else url.port
        val projectPort = if (project.port == -1) 443 else project.port
        if (!url.scheme.equals("https", ignoreCase = true) ||
            !project.scheme.equals("https", ignoreCase = true) ||
            !url.host.equals(project.host, ignoreCase = true) ||
            effectivePort != projectPort || url.rawUserInfo != null ||
            url.rawQuery != null || url.rawFragment != null
        ) return null
        val prefix = "/storage/v1/object/public/$bucketId/"
        val rawPath = url.rawPath ?: return null
        if (!rawPath.startsWith(prefix)) return null
        val encodedObjectPath = rawPath.removePrefix(prefix)
        if (encodedObjectPath.isBlank()) return null
        // URLDecoder treats '+' as a space, but '+' is valid in a Storage object name.
        val decodedPath = java.net.URLDecoder.decode(
            encodedObjectPath.replace("+", "%2B"),
            java.nio.charset.StandardCharsets.UTF_8.name(),
        )
        val segments = decodedPath.split('/')
        if (segments.any { it.isBlank() || it == "." || it == ".." || it.contains(92.toChar()) || it.contains('\u0000') }) return null
        decodedPath
    }.getOrNull()
}
