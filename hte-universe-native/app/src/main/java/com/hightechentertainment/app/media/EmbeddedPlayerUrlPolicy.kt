package com.hightechentertainment.app.media

import java.net.URI

private val ALLOWED_EMBED_HOSTS = listOf(
    "youtube.com",
    "youtube-nocookie.com",
    "ytimg.com",
    "googlevideo.com",
    "spotify.com",
    "suwilanjisinkamba184-cmd.github.io",
    "com.hightechentertainment.app",
)

/** Only HTTPS pages on known player or app hosts may load inside the embedded video WebView. */
internal fun isAllowedEmbeddedPlayerUrl(url: String): Boolean {
    val uri = runCatching { URI(url) }.getOrNull() ?: return false
    if (!uri.scheme.equals("https", ignoreCase = true)) return false
    if (uri.userInfo != null) return false
    val host = uri.host?.lowercase() ?: return false
    return ALLOWED_EMBED_HOSTS.any { allowed -> host == allowed || host.endsWith(".$allowed") }
}
