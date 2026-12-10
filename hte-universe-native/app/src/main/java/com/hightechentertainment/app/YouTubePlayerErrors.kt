package com.hightechentertainment.app

/** Maps documented YouTube IFrame Player API errors to actionable in-app guidance. */
internal fun youtubePlayerErrorMessage(code: Int): String = when (code) {
    2 -> "This YouTube video link is invalid. Check the link and try again."
    5 -> "YouTube's embedded HTML5 player could not play this video. Try opening it in YouTube."
    100 -> "This video is unavailable or private. Try opening it in YouTube."
    101, 150 -> "The video owner has disabled playback inside other apps. Open it in YouTube."
    153 -> "YouTube could not verify HTE Universe's player identity. Retry, or open the video in YouTube."
    else -> "YouTube could not play this video (error $code). Open it in YouTube."
}
