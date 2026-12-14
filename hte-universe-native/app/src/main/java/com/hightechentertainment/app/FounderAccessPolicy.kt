package com.hightechentertainment.app

/** Fail-closed UI gate for owner-only Founder Studio surfaces. */
internal fun shouldShowFounderStudio(
    isSignedIn: Boolean,
    userId: String?,
    isLoadingRole: Boolean,
    role: String?
): Boolean = isSignedIn && !userId.isNullOrBlank() && !isLoadingRole &&
    role.equals("owner", ignoreCase = true)
