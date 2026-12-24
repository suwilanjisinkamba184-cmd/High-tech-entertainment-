package com.hightechentertainment.app.media

import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.Player
import androidx.media3.common.util.UnstableApi
import androidx.media3.session.MediaController
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.TimeUnit

/**
 * Narrow, typed boundary between Flutter presentation and the existing Android Media3 engine.
 * Flutter never owns ExoPlayer; the MediaSessionService remains the single playback authority.
 */
@UnstableApi
class HteFlutterMediaBridge(
    context: Context,
    engine: FlutterEngine,
) {
    private val appContext = context.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())
    private val mainExecutor = Executor { command -> mainHandler.post(command) }
    private val downloads = OfflineDownloadManager(appContext)
    private val playbackRequestGate = PlaybackRequestGate()
    private var mediaController: MediaController? = null
    private var connection: com.google.common.util.concurrent.ListenableFuture<MediaController>? = null
    // Connection completion can race Flutter-engine teardown.
    @Volatile
    private var disposed = false
    private var eventSink: EventChannel.EventSink? = null
    private val playbackTicker = object : Runnable {
        override fun run() {
            if (eventSink == null || mediaController?.isPlaying != true) return
            publishSnapshot()
            mainHandler.postDelayed(this, PLAYBACK_UPDATE_INTERVAL_MS)
        }
    }

    /** Keep position updates alive only while a listener is attached and audio is playing. */
    private fun updatePlaybackTicker() {
        mainHandler.removeCallbacks(playbackTicker)
        if (eventSink != null && mediaController?.isPlaying == true) {
            mainHandler.postDelayed(playbackTicker, PLAYBACK_UPDATE_INTERVAL_MS)
        }
    }
    private var downloadSink: EventChannel.EventSink? = null
    private val downloadScheduler = Executors.newSingleThreadScheduledExecutor()
    private var downloadRefresh: ScheduledFuture<*>? = null
    private val playerListener = object : Player.Listener {
        override fun onEvents(player: Player, events: Player.Events) {
            publishSnapshot()
            updatePlaybackTicker()
        }
    }

    init {
        MethodChannel(engine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler(::handleMethodCall)
        EventChannel(engine.dartExecutor.binaryMessenger, DOWNLOAD_EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    downloadSink = events
                    downloadRefresh?.cancel(false)
                    downloadRefresh = downloadScheduler.scheduleAtFixedRate(
                        ::publishDownloads,
                        0L,
                        1L,
                        TimeUnit.SECONDS,
                    )
                }

                override fun onCancel(arguments: Any?) {
                    downloadSink = null
                    downloadRefresh?.cancel(false)
                    downloadRefresh = null
                }
            })
        EventChannel(engine.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    publishSnapshot()
                    updatePlaybackTicker()
                }

                override fun onCancel(arguments: Any?) {
                    eventSink = null
                    mainHandler.removeCallbacks(playbackTicker)
                }
            })
        connection = HtePlaybackController.connect(
            appContext,
            onConnected = { controller ->
                if (disposed) return@connect
                mediaController = controller
                controller.addListener(playerListener)
                publishSnapshot()
                updatePlaybackTicker()
            },
            onError = {
                if (!disposed) publishSnapshot(errorCode = "player_unavailable")
            },
        )
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getSnapshot" -> result.success(snapshot())
            "setQueue" -> setQueue(call, result)
            "play" -> withPlayer(result) { it.play(); true }
            "pause" -> withPlayer(result) { it.pause(); true }
            "seek" -> withPlayer(result) { player ->
                val position = call.argument<Number>("positionMs")?.toLong()
                    ?: return@withPlayer false
                player.seekTo(position)
                true
            }
            "skipNext" -> withPlayer(result) { player ->
                if (!player.hasNextMediaItem()) false else {
                    player.seekToNextMediaItem()
                    true
                }
            }
            "skipPrevious" -> withPlayer(result) { player ->
                if (player.currentMediaItem == null) false else {
                    player.seekToPreviousMediaItem()
                    true
                }
            }
            "setShuffle" -> withPlayer(result) { player ->
                player.shuffleModeEnabled = call.argument<Boolean>("enabled") ?: false
                true
            }
            "setRepeatMode" -> withPlayer(result) { player ->
                player.repeatMode = when (call.argument<String>("mode")) {
                    "all" -> Player.REPEAT_MODE_ALL
                    "one" -> Player.REPEAT_MODE_ONE
                    else -> Player.REPEAT_MODE_OFF
                }
                true
            }
            "openExternalUrl" -> openExternalUrl(call, result)
            "openTrackDownloadPage" -> openTrackDownloadPage(call, result)
            "openVideo", "closeVideo" -> result.error(
                "flutter_embedded_video_required",
                "Video playback must be hosted by the Flutter video route.",
                null,
            )
            "enqueueDownload" -> enqueueDownload(call, result)
            "listDownloads" -> listDownloads(result)
            "playOfflineDownload" -> playOfflineDownload(call, result)
            "openDownloadedVideo" -> openDownloadedVideo(call, result)
            "removeDownload" -> {
                val id = call.argument<Number>("id")?.toLong()
                if (id == null) result.error("invalid_argument", "A download ID is required.", null)
                else runCatching { downloads.remove(id) }
                    .onSuccess { result.success(true) }
                    .onFailure { result.error("download_remove_failed", "The download could not be removed.", null) }
            }
            else -> result.notImplemented()
        }
    }

    /**
     * DownloadManager queries can touch the system downloads provider. Keep that
     * work off the platform thread and deliver the MethodChannel reply on main.
     */
    private fun listDownloads(result: MethodChannel.Result) {
        try {
            downloadScheduler.execute {
                val records = runCatching {
                    downloads.getDownloads().map { record ->
                        mapOf(
                            "id" to record.id,
                            "title" to record.title,
                            "mediaType" to record.mediaType,
                            "status" to record.status,
                            "localUri" to record.localUri,
                            "downloadedBytes" to record.downloadedBytes,
                            "totalBytes" to record.totalBytes,
                            "sourceUrl" to record.sourceUrl,
                            "mediaId" to record.mediaId,
                        )
                    }
                }
                mainExecutor.execute {
                    records
                        .onSuccess(result::success)
                        .onFailure {
                            result.error(
                                "downloads_unavailable",
                                "Downloads are temporarily unavailable. Please try again.",
                                null,
                            )
                        }
                }
            }
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            result.error(
                "downloads_unavailable",
                "Downloads are temporarily unavailable. Please try again.",
                null,
            )
        }
    }

    /** Play a completed app-owned audio download, including legacy records without mediaId. */
    private fun playOfflineDownload(call: MethodCall, result: MethodChannel.Result) {
        val downloadId = call.argument<Number>("downloadId")?.toLong()
        if (downloadId == null) {
            result.error("invalid_download_id", "A valid offline download ID is required.", null)
            return
        }
        try {
            downloadScheduler.execute {
                val record = runCatching {
                    resolveCompletedOfflineAudioDownload(downloads.getDownloads(), downloadId)
                }.getOrNull()
                val localUri = record?.localUri?.let { resolvePlayableAudioUri(null, it) }
                mainExecutor.execute {
                    if (record == null || localUri == null) {
                        result.error(
                            "offline_download_unavailable",
                            "This completed audio download is no longer available on this device.",
                            null,
                        )
                        return@execute
                    }
                    withPlayer(result) { player ->
                        val metadata = MediaMetadata.Builder()
                            .setTitle(record.title)
                            .setArtist("High-Tech Entertainment")
                            .build()
                        val item = MediaItem.Builder()
                            .setMediaId("hte-offline-download-$downloadId")
                            .setUri(localUri)
                            .setMediaMetadata(metadata)
                            .build()
                        player.setMediaItem(item)
                        player.prepare()
                        player.play()
                        true
                    }
                }
            }
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            result.error(
                "downloads_unavailable",
                "Offline playback is temporarily unavailable. Please try again.",
                null,
            )
        }
    }

    /** Open a completed HTE video download with an installed media viewer. */
    private fun openDownloadedVideo(call: MethodCall, result: MethodChannel.Result) {
        val downloadId = call.argument<Number>("downloadId")?.toLong()
        if (downloadId == null) {
            result.error("invalid_download_id", "A valid video download ID is required.", null)
            return
        }
        try {
            downloadScheduler.execute {
                val record = runCatching {
                    downloads.getDownloads().firstOrNull {
                        it.id == downloadId &&
                            it.status == "Downloaded" &&
                            it.mediaType.equals("video", ignoreCase = true)
                    }
                }.getOrNull()
                val rawUri = record?.localUri?.takeIf(String::isNotBlank)
                    ?.let(android.net.Uri::parse)
                val localUri = runCatching {
                    when (rawUri?.scheme?.lowercase()) {
                        "content" -> rawUri
                        "file" -> rawUri.path?.let { java.io.File(it) }?.takeIf { it.isFile }?.let {
                            androidx.core.content.FileProvider.getUriForFile(
                                appContext,
                                "${appContext.packageName}.fileprovider",
                                it,
                            )
                        }
                        else -> null
                    }
                }.getOrNull()
                mainExecutor.execute {
                    if (localUri == null) {
                        result.error(
                            "offline_video_unavailable",
                            "This completed video download is no longer available on this device.",
                            null,
                        )
                        return@execute
                    }
                    runCatching {
                        appContext.startActivity(
                            Intent(Intent.ACTION_VIEW).setDataAndType(localUri, "video/*")
                                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_GRANT_READ_URI_PERMISSION),
                        )
                    }.onSuccess { result.success(true) }
                        .onFailure {
                            result.error(
                                "offline_video_open_failed",
                                "No compatible video player is available on this device.",
                                null,
                            )
                        }
                }
            }
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            result.error(
                "downloads_unavailable",
                "Offline video is temporarily unavailable. Please try again.",
                null,
            )
        }
    }

    private fun setQueue(call: MethodCall, result: MethodChannel.Result) {
        val requestGeneration = playbackRequestGate.begin()
        val items = call.argument<List<Map<String, Any?>>>("items")
        if (items.isNullOrEmpty()) {
            result.error("invalid_argument", "The playback queue is empty.", null)
            return
        }
        val requestedStartIndex = call.argument<Number>("startIndex")?.toInt() ?: 0
        try {
            downloadScheduler.execute {
                // DownloadManager queries can touch the system downloads provider.
                // Resolve offline copies off the platform thread before building Media3 items.
                val downloadRecords = runCatching { downloads.getDownloads() }.getOrDefault(emptyList())
                val playableItems = items.mapIndexedNotNull { originalIndex, item ->
                    val id = item["id"] as? String
                    val sourceUrl = item["sourceUrl"] as? String
                    if (id.isNullOrBlank()) return@mapIndexedNotNull null
                    val downloadedLocalUri = resolveDownloadedLocalUri(downloadRecords, sourceUrl, id)
                    val playbackUri = resolvePlayableAudioUri(sourceUrl, downloadedLocalUri)
                        ?: return@mapIndexedNotNull null
                    val metadata = MediaMetadata.Builder()
                        .setTitle(item["title"] as? String ?: "Unknown title")
                        .setArtist(item["artist"] as? String ?: "High-Tech Entertainment")
                        .apply {
                            (item["artworkUrl"] as? String)?.takeIf { it.startsWith("https://") }?.let {
                                setArtworkUri(android.net.Uri.parse(it))
                            }
                        }
                        .build()
                    originalIndex to MediaItem.Builder()
                        .setMediaId(id)
                        .setUri(playbackUri)
                        .setMediaMetadata(metadata)
                        .build()
                }
                mainExecutor.execute mainThread@{
                    if (!playbackRequestGate.isCurrent(requestGeneration)) {
                        result.error("playback_request_superseded", "The playback request was superseded by a newer video or external-player handoff.", null)
                        return@mainThread
                    }
                    if (requestedStartIndex !in items.indices) {
                        result.error("invalid_start_index", "The selected queue item is no longer available.", null)
                        return@mainThread
                    }
                    val startIndex = resolvePlayableQueueStartIndex(
                        playableItems.map { it.first },
                        requestedStartIndex,
                    )
                    if (startIndex < 0) {
                        result.error("invalid_media", "The selected track could not be played. Choose another track.", null)
                        return@mainThread
                    }
                    val mediaItems = playableItems.map { it.second }
                    withPlayer(result) { player ->
                        player.setMediaItems(mediaItems, startIndex, 0L)
                        player.prepare()
                        player.play()
                        true
                    }
                }
            }
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            result.error("downloads_unavailable", "The offline library is temporarily unavailable. Please try again.", null)
        }
    }

    private fun openTrackDownloadPage(call: MethodCall, result: MethodChannel.Result) {
        val trackId = call.argument<String>("trackId")?.trim().orEmpty()
        if (!trackId.matches(Regex("^[0-9a-fA-F-]{36}$"))) {
            result.error("invalid_track_id", "A valid HTE track ID is required.", null)
            return
        }
        // The destination is a fixed first-party HTE page. It performs rights checks
        // and requests the short-lived signed object through the trusted download gateway.
        val url = temporaryAudioDownloadPage(trackId)
        mediaController?.pause()
        runCatching {
            appContext.startActivity(
                Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }.onSuccess { result.success(true) }
            .onFailure { result.error("download_page_unavailable", "The secure HTE download page could not be opened.", null) }
    }

    private fun openExternalUrl(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("url")
        if (!isApprovedExternalMediaUrl(url.orEmpty())) {
            result.error("invalid_url", "Only secure HTTPS links can be opened.", null)
            return
        }
        // Invalidate queue resolution that may still be running in the background.
        playbackRequestGate.begin()
        // Pause HTE playback before handing audio to an approved third-party music service.
        mediaController?.pause()
        runCatching {
            appContext.startActivity(
                Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }.onSuccess { result.success(true) }
            .onFailure { result.error("external_open_failed", "The official media link could not be opened.", null) }
    }

    private fun enqueueDownload(call: MethodCall, result: MethodChannel.Result) {
        val url = call.argument<String>("sourceUrl")
        val title = call.argument<String>("title") ?: "HTE media"
        val mediaType = call.argument<String>("mediaType") ?: "audio"
        val isVideo = mediaType.equals("video", ignoreCase = true)
        val allowed = if (isVideo) {
            isApprovedHteVideoDownloadUrl(url)
        } else {
            url != null && isDirectDownloadAudioUrl(url)
        }
        if (!allowed || url == null) {
            result.error(
                "invalid_media_url",
                if (isVideo) "Only explicit HTE-hosted video files can be saved."
                else "Only short-lived, server-authorised HTE audio downloads can be saved.",
                null,
            )
            return
        }
        runCatching { downloads.enqueue(url, title, mediaType, mediaId = call.argument<String>("mediaId")) }
            .onSuccess { result.success(it) }
            .onFailure { result.error("download_failed", "The media download could not be started.", null) }
    }

    private inline fun withPlayer(result: MethodChannel.Result, action: (MediaController) -> Boolean) {
        val player = mediaController
        if (player == null) {
            result.error("player_not_ready", "The HTE audio player is starting. Try again shortly.", null)
            return
        }
        runCatching { action(player) }
            .onSuccess { value -> result.success(value) }
            .onFailure { result.error("playback_failed", "The requested playback action failed.", null) }
    }

    private fun snapshot(errorCode: String? = null): Map<String, Any?> {
        val player = mediaController
        val item = player?.currentMediaItem
        return mapOf(
            "currentItem" to item?.let {
                mapOf(
                    "id" to it.mediaId,
                    "title" to (it.mediaMetadata.title?.toString() ?: ""),
                    "artist" to (it.mediaMetadata.artist?.toString() ?: ""),
                    "sourceUrl" to (it.localConfiguration?.uri?.toString() ?: ""),
                    "artworkUrl" to it.mediaMetadata.artworkUri?.toString(),
                )
            },
            "isPlaying" to (player?.isPlaying ?: false),
            "isBuffering" to (player?.playbackState == Player.STATE_BUFFERING),
            "positionMs" to (player?.currentPosition ?: 0L),
            "durationMs" to (player?.duration?.takeIf { it >= 0L } ?: 0L),
            "shuffleEnabled" to (player?.shuffleModeEnabled ?: false),
            "repeatMode" to when (player?.repeatMode) {
                Player.REPEAT_MODE_ALL -> "all"
                Player.REPEAT_MODE_ONE -> "one"
                else -> "off"
            },
            "currentQueueIndex" to (player?.currentMediaItemIndex ?: -1),
            "queue" to (player?.let { controller ->
                (0 until controller.mediaItemCount).map { index ->
                    val queued = controller.getMediaItemAt(index)
                    mapOf(
                        "id" to queued.mediaId,
                        "title" to (queued.mediaMetadata.title?.toString() ?: ""),
                        "artist" to (queued.mediaMetadata.artist?.toString() ?: ""),
                        "sourceUrl" to (queued.localConfiguration?.uri?.toString() ?: ""),
                        "artworkUrl" to queued.mediaMetadata.artworkUri?.toString(),
                    )
                }
            } ?: emptyList<Map<String, Any?>>()),
            "errorCode" to errorCode,
        )
    }

    private fun publishSnapshot(errorCode: String? = null) {
        // MediaController getters are thread-confined to its application looper.
        // Build the snapshot on main as well as delivering the EventChannel event there.
        mainExecutor.execute { eventSink?.success(snapshot(errorCode)) }
    }

    private fun publishDownloads() {
        val records = runCatching { downloads.getDownloads() }.getOrDefault(emptyList())
        val payload = records.map { record ->
            mapOf(
                "id" to record.id,
                "title" to record.title,
                "mediaType" to record.mediaType,
                "status" to record.status,
                "downloadedBytes" to record.downloadedBytes,
                "totalBytes" to record.totalBytes,
                "sourceUrl" to record.sourceUrl,
                "mediaId" to record.mediaId,
            )
        }
        mainExecutor.execute { downloadSink?.success(payload) }
    }

    fun dispose() {
        disposed = true
        mediaController?.removeListener(playerListener)
        mediaController = null
        connection?.let(HtePlaybackController::release)
        connection = null
        eventSink = null
        mainHandler.removeCallbacks(playbackTicker)
        downloadSink = null
        downloadRefresh?.cancel(true)
        downloadRefresh = null
        downloadScheduler.shutdownNow()
    }

    companion object {
        const val METHOD_CHANNEL = "hte.universe/media"
        const val EVENT_CHANNEL = "hte.universe/playback"
        const val DOWNLOAD_EVENT_CHANNEL = "hte.universe/downloads"
        private const val PLAYBACK_UPDATE_INTERVAL_MS = 500L
    }
}


private const val HTE_STORAGE_HOST = "wqrxacjbsldbnoekbkbf.supabase.co"

private val externalMediaHosts = setOf(
    "youtube.com", "youtube-nocookie.com", "youtu.be",
    "spotify.com", "spotify.link", "soundcloud.com",
    "audiomack.com", "boomplay.com",
)

internal fun isApprovedExternalMediaUrl(url: String): Boolean {
    val uri = runCatching { java.net.URI(url) }.getOrNull() ?: return false
    if (!uri.scheme.equals("https", ignoreCase = true) || uri.host.isNullOrBlank() || uri.rawUserInfo != null || (uri.port != -1 && uri.port != 443)) return false
    val host = uri.host.lowercase().removePrefix("www.")
    return externalMediaHosts.any { host == it || host.endsWith(".$it") }
}

private fun isDirectMediaUrl(url: String, extensions: Set<String>): Boolean {
    // Keep this policy JVM-testable: android.net.Uri is a framework stub in
    // local unit tests and returns null unless an Android runtime is present.
    val uri = runCatching { java.net.URI(url) }.getOrNull() ?: return false
    if (!uri.scheme.equals("https", ignoreCase = true) ||
        uri.host.isNullOrBlank() ||
        uri.rawUserInfo != null
    ) return false
    val host = uri.host.lowercase()
    if (host != HTE_STORAGE_HOST || (uri.port != -1 && uri.port != 443)) return false
    // Use the URI path, not the query string, for extension validation.
    val pathExtension = uri.path
        ?.substringAfterLast('/', "")
        ?.substringAfterLast('.', "")
        ?.lowercase()
        ?: return false
    return pathExtension in extensions
}

private fun isHteStorageObjectUrl(url: String, allowedBuckets: Set<String>): Boolean {
    val uri = runCatching { java.net.URI(url) }.getOrNull() ?: return false
    if (!uri.scheme.equals("https", ignoreCase = true) ||
        uri.host?.lowercase() != HTE_STORAGE_HOST ||
        uri.rawUserInfo != null ||
        (uri.port != -1 && uri.port != 443)
    ) return false
    val segments = uri.path.split('/').filter(String::isNotEmpty)
    if (segments.size < 6 || segments.take(3) != listOf("storage", "v1", "object")) return false
    val access = segments[3]
    if (access !in setOf("public", "sign", "authenticated")) return false
    return segments[4] in allowedBuckets
}

private fun isDirectAudioPlaybackUrl(url: String): Boolean =
    isHteStorageObjectUrl(url, setOf("hte-audio")) &&
        isDirectMediaUrl(url, setOf("mp3", "m4a", "aac", "wav", "flac", "ogg", "opus", "webm", "m3u8"))

/** Prefer a completed DownloadManager copy; otherwise allow only HTE-hosted audio URLs. */
internal fun resolvePlayableAudioUri(sourceUrl: String?, downloadedLocalUri: String?): String? {
    val localUri = runCatching { java.net.URI(downloadedLocalUri.orEmpty()) }.getOrNull()
    if (localUri != null &&
        localUri.scheme?.lowercase() in setOf("content", "file") &&
        !localUri.path.isNullOrBlank() &&
        localUri.rawUserInfo == null
    ) {
        return localUri.toString()
    }
    return sourceUrl?.takeIf(::isDirectAudioPlaybackUrl)
}

internal fun isDirectDownloadAudioUrl(url: String): Boolean {
    if (!isDirectMediaUrl(url, setOf("mp3", "m4a", "aac", "wav", "ogg", "webm", "flac"))) return false
    val uri = runCatching { java.net.URI(url) }.getOrNull() ?: return false
    val segments = uri.path.split('/').filter(String::isNotEmpty)
    if (segments.size < 7 ||
        segments.take(5) != listOf("storage", "v1", "object", "sign", "hte-download-temp") ||
        segments[5] != "requests"
    ) return false
    return uri.rawQuery.orEmpty().split('&').any { parameter ->
        parameter.startsWith("token=") && parameter.substringAfter('=').isNotBlank()
    }
}

internal fun isDirectVideoPlaybackUrl(url: String): Boolean =
    isHteStorageObjectUrl(url, setOf("hte-video", "hte-videos")) &&
        isDirectMediaUrl(url, setOf("mp4", "m4v", "mov", "webm", "m3u8", "mpd"))
