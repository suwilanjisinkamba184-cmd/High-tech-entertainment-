package com.hightechentertainment.app.media

import android.os.Bundle
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.activity.ComponentActivity
import androidx.media3.common.MediaItem
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.PlayerView
import java.lang.ref.WeakReference

/** Full-screen Android video playback surface for Flutter's video feature. */
@UnstableApi
class HteVideoPlayerActivity : ComponentActivity() {
    private var player: ExoPlayer? = null
    private var playerView: PlayerView? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        val sourceUrl = intent.getStringExtra(EXTRA_SOURCE_URL)
            ?.takeIf(::isDirectVideoPlaybackUrl)
            ?: run {
                finish()
                return
            }
        val exoPlayer = ExoPlayer.Builder(this).build()
        player = exoPlayer
        val videoView = PlayerView(this).apply {
            useController = true
            controllerAutoShow = true
            player = exoPlayer
            layoutParams = ViewGroup.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.MATCH_PARENT,
            )
        }
        playerView = videoView
        setContentView(FrameLayout(this).apply {
            setBackgroundColor(android.graphics.Color.BLACK)
            addView(videoView)
        })
        activeActivity = WeakReference(this)
        exoPlayer.setMediaItem(
            MediaItem.Builder()
                .setUri(sourceUrl)
                .setMediaId(intent.getStringExtra(EXTRA_MEDIA_ID).orEmpty())
                .build(),
        )
        exoPlayer.prepare()
        exoPlayer.playWhenReady = true
    }

    override fun onStop() {
        player?.pause()
        super.onStop()
    }

    override fun onDestroy() {
        playerView?.player = null
        playerView = null
        player?.release()
        player = null
        if (activeActivity?.get() === this) activeActivity = null
        super.onDestroy()
    }

    companion object {
        const val EXTRA_SOURCE_URL = "hte.video.source_url"
        const val EXTRA_MEDIA_ID = "hte.video.media_id"

        @Volatile private var activeActivity: WeakReference<HteVideoPlayerActivity>? = null

        fun closeActive() {
            val activity = activeActivity?.get() ?: return
            activity.runOnUiThread {
                if (!activity.isFinishing && !activity.isDestroyed) activity.finish()
            }
        }
    }
}
