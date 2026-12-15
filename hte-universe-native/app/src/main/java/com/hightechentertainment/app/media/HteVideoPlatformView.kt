package com.hightechentertainment.app.media

import android.content.Context
import android.graphics.Color
import android.view.View
import android.widget.FrameLayout
import android.widget.TextView
import androidx.media3.common.MediaItem
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.ui.AspectRatioFrameLayout
import androidx.media3.ui.PlayerView
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.WeakHashMap

/** Inline Media3 video surface owned by the Flutter video route. */
@UnstableApi
internal class HteVideoPlatformView(
    context: Context,
    creationParams: Map<*, *>,
    messenger: BinaryMessenger,
) : PlatformView {
    private val root = FrameLayout(context).apply { setBackgroundColor(Color.BLACK) }
    private var player: ExoPlayer? = null
    private var playerView: PlayerView? = null
    private val mediaId = creationParams["mediaId"] as? String ?: ""
    private val events = MethodChannel(messenger, "hte.universe/video-events")

    init {
        val sourceUrl = creationParams["sourceUrl"] as? String
        val mediaId = creationParams["mediaId"] as? String ?: ""
        if (sourceUrl.isNullOrBlank() || !isDirectVideoPlaybackUrl(sourceUrl)) {
            showMessage(context, "This video is not an approved playable HTE video.")
            // Fail closed: tell Flutter to remove an invalid or unapproved item
            // from every visible catalogue surface.
            events.invokeMethod("unavailable", mediaId)
        } else {
            val exoPlayer = ExoPlayer.Builder(context).build()
            player = exoPlayer
            val view = PlayerView(context).apply {
                useController = true
                controllerAutoShow = true
                controllerShowTimeoutMs = 3_000
                resizeMode = AspectRatioFrameLayout.RESIZE_MODE_FIT
                setShowBuffering(PlayerView.SHOW_BUFFERING_WHEN_PLAYING)
                player = exoPlayer
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                )
            }
            playerView = view
            root.addView(view)
            val errorOverlay = TextView(context).apply {
                setTextColor(Color.WHITE)
                textSize = 13f
                text = "This video is currently unavailable."
                gravity = android.view.Gravity.CENTER
                setBackgroundColor(0xCC050607.toInt())
                visibility = View.GONE
                layoutParams = FrameLayout.LayoutParams(
                    FrameLayout.LayoutParams.MATCH_PARENT,
                    FrameLayout.LayoutParams.MATCH_PARENT,
                )
            }
            root.addView(errorOverlay)
            exoPlayer.addListener(object : Player.Listener {
                override fun onPlayerError(error: PlaybackException) {
                    errorOverlay.visibility = View.VISIBLE
                    events.invokeMethod("unavailable", mediaId)
                }
            })
            exoPlayer.setMediaItem(
                MediaItem.Builder().setUri(sourceUrl).setMediaId(mediaId).build(),
            )
            exoPlayer.prepare()
            exoPlayer.playWhenReady = true
        }
    }

    private fun showMessage(context: Context, message: String) {
        root.addView(TextView(context).apply {
            setTextColor(Color.WHITE)
            textSize = 13f
            text = message
            gravity = android.view.Gravity.CENTER
            setPadding(24, 24, 24, 24)
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.MATCH_PARENT,
                FrameLayout.LayoutParams.MATCH_PARENT,
            )
        })
    }

    override fun getView(): View = root

    /** Pause when the host Activity stops; playback resumes only after user input. */
    fun pausePlayback() {
        player?.pause()
    }

    override fun dispose() {
        playerView?.player = null
        playerView = null
        player?.release()
        player = null
    }
}

@UnstableApi
internal class HteVideoPlatformViewFactory(
    private val context: Context,
    private val messenger: BinaryMessenger,
) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    private val activeViews = WeakHashMap<HteVideoPlatformView, Unit>()

    fun pauseActivePlayers() {
        activeViews.keys.toList().forEach(HteVideoPlatformView::pausePlayback)
    }

    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val params = args as? Map<*, *> ?: emptyMap<Any, Any>()
        return HteVideoPlatformView(this.context, params, messenger).also {
            activeViews[it] = Unit
        }
    }
}
