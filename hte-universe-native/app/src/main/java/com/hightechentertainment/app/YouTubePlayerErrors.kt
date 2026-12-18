package com.hightechentertainment.app

/** Maps documented YouTube IFrame Player API errors to actionable in-app guidance. */
internal fun youtubePlayerErrorMessage(code: Int): String = when (code) {
    2 -> "This YouTube video link is invalid. Check the link and try again."
    5 -> "The embedded player could not play this video on this device. It is unavailable in HTE Universe."
    100 -> "This video is unavailable or private. It has been removed from the HTE video catalogue."
    101, 150 -> "The video owner has disabled embedded playback. It has been removed from the HTE video catalogue."
    153 -> "YouTube could not verify HTE Universe's player identity. Playback is unavailable in the app; retry later."
    else -> "YouTube could not play this video inside HTE Universe (error $code)."
}
