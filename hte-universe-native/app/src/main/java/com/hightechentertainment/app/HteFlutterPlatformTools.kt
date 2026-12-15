package com.hightechentertainment.app

import android.app.Activity
import android.content.Intent
import android.net.ConnectivityManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.content.FileProvider
import androidx.media3.common.util.UnstableApi
import com.hightechentertainment.app.data.FounderArtistDto
import com.hightechentertainment.app.data.FounderReleaseDto
import com.hightechentertainment.app.data.FounderStudioRepository
import com.hightechentertainment.app.data.FounderTrackDto
import com.hightechentertainment.app.data.FounderVideoDto
import com.hightechentertainment.app.media.OfflineDownloadManager
import com.hightechentertainment.app.update.HteUpdateManager
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import java.io.File

/**
 * Flutter-facing Android adapters for streamed owner uploads, verified app updates,
 * diagnostics, and device-owned downloads. Content and publishing permissions remain
 * enforced by FounderStudioRepository and Supabase RLS.
 */
@UnstableApi
class HteFlutterPlatformTools(
    private val activity: HteFlutterActivity,
    engine: FlutterEngine,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val founderRepository = FounderStudioRepository()
    private val downloadManager = OfflineDownloadManager(activity.applicationContext)
    private val updateManager = HteUpdateManager(activity.applicationContext)
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val mainHandler = Handler(Looper.getMainLooper())
    private val platformChannel = MethodChannel(engine.dartExecutor.binaryMessenger, PLATFORM_CHANNEL)
    private val updateEvents = EventChannel(engine.dartExecutor.binaryMessenger, UPDATE_EVENTS_CHANNEL)
    private var updateSink: EventChannel.EventSink? = null
    private var pendingPicker: MethodChannel.Result? = null

    init {
        platformChannel.setMethodCallHandler(this)
        updateEvents.setStreamHandler(this)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        updateSink = events
    }

    override fun onCancel(arguments: Any?) {
        updateSink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "pickFounderFile" -> pickFounderFile(call, result)
            "uploadArtwork" -> runFounder(result, "Artwork could not be uploaded.") {
                val uri = requiredUri(call, "uri")
                val name = string(call, "name")
                val mime = string(call, "mimeType")
                val size = number(call, "size")
                activity.contentResolver.openInputStream(uri)?.use {
                    founderRepository.uploadArtwork(it, size, mime, name)
                } ?: error("Could not open the selected artwork.")
            }
            "uploadTrack" -> runFounder(result, "Track could not be uploaded.") {
                val uri = requiredUri(call, "uri")
                val mime = string(call, "mimeType")
                val size = number(call, "size")
                activity.contentResolver.openInputStream(uri)?.use {
                    founderRepository.uploadTrack(
                        title = string(call, "title"),
                        artist = string(call, "artist"),
                        genre = string(call, "genre"),
                        input = it,
                        size = size,
                        mimeType = mime,
                        coverUrl = optionalString(call, "coverUrl"),
                        rightsConfirmed = call.argument<Boolean>("rightsConfirmed") == true,
                    )
                } ?: error("Could not open the selected audio file.")
            }
            "uploadVideo" -> runFounder(result, "Video could not be uploaded.") {
                val uri = requiredUri(call, "uri")
                val mime = string(call, "mimeType")
                val size = number(call, "size")
                activity.contentResolver.openInputStream(uri)?.use {
                    founderRepository.uploadVideo(
                        title = string(call, "title"),
                        artist = string(call, "artist"),
                        description = string(call, "description"),
                        input = it,
                        size = size,
                        mimeType = mime,
                        thumbnailUrl = optionalString(call, "thumbnailUrl"),
                        rightsConfirmed = call.argument<Boolean>("rightsConfirmed") == true,
                    )
                } ?: error("Could not open the selected video file.")
            }
            "uploadDownloadBrandingJingle" -> runFounder(result, "Download ident could not be uploaded.") {
                val uri = requiredUri(call, "uri")
                val mime = string(call, "mimeType")
                val size = number(call, "size")
                val name = string(call, "name")
                activity.contentResolver.openInputStream(uri)?.use {
                    founderRepository.uploadDownloadBrandingJingle(it, size, mime, name).let {
                        mapOf("id" to it.id, "jingle_url" to it.jingleUrl, "is_active" to it.isActive)
                    }
                } ?: error("Could not open the selected audio file.")
            }
            "getDownloadBrandingSettings" -> runFounder(result, "Download branding settings could not be loaded.") {
                founderRepository.getDownloadBrandingSettings()?.let {
                    mapOf("id" to it.id, "jingle_url" to it.jingleUrl, "is_active" to it.isActive)
                }
            }
            "getAdVoices" -> runFounder(result, "Presenter voices could not be loaded.") {
                founderRepository.getAdVoices().map {
                    mapOf("voice_id" to it.voiceId, "name" to it.name, "category" to it.category)
                }
            }
            "generateAudioAd" -> runFounder(result, "The voice advertisement could not be generated.") {
                founderRepository.generateAudioAd(
                    string(call, "title"),
                    string(call, "script"),
                    string(call, "voiceId"),
                    optionalString(call, "modelId") ?: DEFAULT_AD_MODEL,
                )
            }
            "saveMarketingCampaignDraft" -> runFounder(result, "The campaign draft could not be saved.") {
                val channels = call.argument<List<String>>("channels").orEmpty()
                founderRepository.saveMarketingCampaignDraft(
                    string(call, "title"),
                    string(call, "message"),
                    optionalString(call, "campaignType") ?: "social",
                    channels,
                )
                true
            }
            "createArtist" -> runFounder(result, "The artist draft could not be saved.") {
                founderRepository.createArtist(string(call, "name"), string(call, "bio"), optionalString(call, "imageUrl"))
                true
            }
            "createRelease" -> runFounder(result, "The release draft could not be saved.") {
                founderRepository.createRelease(
                    string(call, "title"),
                    string(call, "releaseDate"),
                    string(call, "spotifyUrl"),
                    optionalString(call, "coverUrl"),
                )
                true
            }
            "editContent" -> editContent(call, result)
            "publishContent" -> publishContent(call, result)
            "deleteContent" -> deleteContent(call, result)
            "setBookingStatus" -> runFounder(result, "The booking status could not be updated.") {
                founderRepository.setBookingStatus(string(call, "id"), string(call, "status"))
                true
            }
            "setAudioAdPublished" -> runFounder(result, "Advertisement publication could not be updated.") {
                founderRepository.setAudioAdPublished(string(call, "id"), call.argument<Boolean>("published") == true)
                true
            }
            "deleteAudioAd" -> runFounder(result, "The advertisement could not be deleted.") {
                founderRepository.deleteAudioAd(string(call, "id"))
                true
            }
            "getDownloads" -> runDevice(result) {
                downloadManager.getDownloads().map { record ->
                    mapOf(
                        "id" to record.id,
                        "title" to record.title,
                        "mediaType" to record.mediaType,
                        "status" to record.status,
                        "localUri" to record.localUri,
                        "downloadedBytes" to record.downloadedBytes,
                        "totalBytes" to record.totalBytes,
                        "progressPercent" to record.progressPercent,
                        "mediaId" to record.mediaId,
                    )
                }
            }
            "removeDownload" -> runDevice(result) {
                downloadManager.remove((call.argument<Number>("id") ?: error("Missing download identifier.")).toLong())
                true
            }
            "clearDownloads" -> runDevice(result) {
                downloadManager.clearAll()
                true
            }
            "clearTemporaryCache" -> runDevice(result) {
                val updateDirectory = File(activity.cacheDir, "updates").canonicalFile
                activity.cacheDir.listFiles().orEmpty().forEach { item ->
                    if (item.canonicalFile != updateDirectory) item.deleteRecursively()
                }
                true
            }
            "openAppStorageSettings" -> runDevice(result) {
                activity.startActivity(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
                    data = Uri.parse("package:" + activity.packageName)
                })
                true
            }
            "runDiagnostics" -> runDevice(result) {
                activity.startActivity(Intent(activity, HteDiagnosticsActivity::class.java))
                true
            }
            "checkForUpdates" -> runDeviceSuspend(result) {
                updateInfoMap(updateManager.checkForUpdate(BuildConfig.VERSION_NAME))
            }
            "downloadUpdate" -> downloadUpdate(call, result)
            "installUpdate" -> runDevice(result) { installVerifiedUpdate() }
            "clearUpdateCache" -> runDevice(result) {
                updateManager.clearCachedUpdate()
                true
            }
            else -> result.notImplemented()
        }
    }

    private fun pickFounderFile(call: MethodCall, result: MethodChannel.Result) {
        if (pendingPicker != null) {
            result.error("picker_busy", "Finish the open file selection first.", null)
            return
        }
        val kind = optionalString(call, "kind") ?: "image"
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = when (kind) {
                "audio" -> "audio/*"
                "video" -> "video/*"
                else -> "image/*"
            }
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION)
        }
        pendingPicker = result
        try {
            activity.startActivityForResult(intent, FILE_PICKER_REQUEST_CODE)
        } catch (_: Exception) {
            pendingPicker = null
            result.error("picker_unavailable", "The Android file picker could not be opened.", null)
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != FILE_PICKER_REQUEST_CODE) return
        val result = pendingPicker
        pendingPicker = null
        if (result == null) return
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(null)
            return
        }
        if (data.flags and Intent.FLAG_GRANT_READ_URI_PERMISSION != 0) {
            runCatching {
                activity.contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION,
                )
            }
        }
        result.success(fileDetails(uri))
    }

    private fun fileDetails(uri: Uri): Map<String, Any?> {
        var name = uri.lastPathSegment?.substringAfterLast('/') ?: "Selected file"
        var size = -1L
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME, OpenableColumns.SIZE), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val nameColumn = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                val sizeColumn = cursor.getColumnIndex(OpenableColumns.SIZE)
                if (nameColumn >= 0) name = cursor.getString(nameColumn) ?: name
                if (sizeColumn >= 0 && !cursor.isNull(sizeColumn)) size = cursor.getLong(sizeColumn)
            }
        }
        if (size < 0L) {
            size = runCatching { activity.contentResolver.openAssetFileDescriptor(uri, "r")?.use { it.length } ?: -1L }.getOrDefault(-1L)
        }
        return mapOf(
            "uri" to uri.toString(),
            "name" to name,
            "mimeType" to (activity.contentResolver.getType(uri) ?: "application/octet-stream"),
            "size" to size,
        )
    }

    private fun editContent(call: MethodCall, result: MethodChannel.Result) {
        runFounder(result, "The content changes could not be saved.") {
            val id = string(call, "id")
            val title = string(call, "title")
            val first = string(call, "fieldOne")
            val second = string(call, "fieldTwo")
            when (string(call, "type")) {
                "track" -> founderRepository.updateTrack(id, title, first, second)
                "video" -> founderRepository.updateVideo(id, title, first, second)
                "artist" -> founderRepository.updateArtist(id, title, first)
                "release" -> founderRepository.updateRelease(id, title, first, second)
                else -> error("Unknown content type.")
            }
            true
        }
    }

    private fun publishContent(call: MethodCall, result: MethodChannel.Result) {
        runFounder(result, "Publication status could not be updated.") {
            val id = string(call, "id")
            val published = call.argument<Boolean>("published") == true
            when (string(call, "type")) {
                "track" -> founderRepository.setTrackPublished(id, published)
                "video" -> founderRepository.setVideoPublished(id, published)
                "artist" -> founderRepository.setArtistPublished(id, published)
                "release" -> founderRepository.setReleasePublished(id, published)
                "audio_ad" -> founderRepository.setAudioAdPublished(id, published)
                else -> error("Unknown content type.")
            }
            true
        }
    }

    private fun deleteContent(call: MethodCall, result: MethodChannel.Result) {
        runFounder(result, "The content could not be deleted.") {
            val record = call.argument<Map<String, Any?>>("record") ?: error("Missing content record.")
            val id = record["id"] as? String ?: error("Missing content identifier.")
            val title = (record["title"] ?: record["name"] ?: "") as? String ?: ""
            when (string(call, "type")) {
                "track" -> founderRepository.deleteTrack(
                    FounderTrackDto(
                        id = id,
                        title = title,
                        artist = record["artist"] as? String ?: "",
                        genre = record["genre"] as? String,
                        audioUrl = record["audio_url"] as? String,
                        coverUrl = record["cover_url"] as? String,
                        isPublished = record["is_published"] as? Boolean ?: false,
                        createdAt = record["created_at"] as? String,
                        rightsStatus = record["rights_status"] as? String ?: "review_required",
                        downloadAllowed = record["download_allowed"] as? Boolean ?: false,
                        downloadBrandingStatus = record["download_branding_status"] as? String ?: "not_applicable",
                    )
                )
                "video" -> founderRepository.deleteVideo(
                    FounderVideoDto(
                        id = id,
                        title = title,
                        description = record["description"] as? String,
                        artist = record["artist"] as? String,
                        videoUrl = record["video_url"] as? String ?: record["source_url"] as? String ?: "",
                        thumbnailUrl = record["thumbnail_url"] as? String,
                        isPublished = record["is_published"] as? Boolean ?: false,
                        createdAt = record["created_at"] as? String,
                    )
                )
                "artist" -> founderRepository.deleteArtist(
                    FounderArtistDto(id, title, record["slug"] as? String, record["bio"] as? String, record["image_url"] as? String,
                        record["is_published"] as? Boolean ?: false, record["created_at"] as? String)
                )
                "release" -> founderRepository.deleteRelease(
                    FounderReleaseDto(id, title, record["slug"] as? String, record["cover_url"] as? String,
                        record["release_date"] as? String, record["spotify_url"] as? String,
                        record["is_published"] as? Boolean ?: false, record["created_at"] as? String)
                )
                "audio_ad" -> founderRepository.deleteAudioAd(id)
                else -> error("Unknown content type.")
            }
            true
        }
    }

    private fun downloadUpdate(call: MethodCall, result: MethodChannel.Result) {
        scope.launch {
            try {
                val store = AppSettingsStore(activity.applicationContext)
                val connectivity = activity.getSystemService(Activity.CONNECTIVITY_SERVICE) as ConnectivityManager
                val policy = store.updateNetworkPolicy
                val file = updateManager.downloadUpdate(
                    url = string(call, "url"),
                    expectedSize = number(call, "size"),
                    expectedSha256 = optionalString(call, "sha256"),
                    canDownload = { policy != "WIFI_ONLY" || !connectivity.isActiveNetworkMetered },
                ) { progress ->
                    val event = mapOf("downloaded" to progress.downloaded, "total" to progress.total)
                    mainHandler.post { updateSink?.success(event) }
                }
                check(updateManager.isInstallableUpdate(file)) { "The downloaded APK is not a newer signed HTE Universe build and was rejected." }
                result.success(mapOf("ready" to true, "size" to file.length()))
            } catch (error: CancellationException) {
                throw error
            } catch (error: Throwable) {
                result.error("update_download_failed", error.toHteUserMessage("The update could not be downloaded."), null)
            }
        }
    }

    private fun installVerifiedUpdate(): Boolean {
        val file = updateManager.cachedUpdate() ?: error("No verified update installer is available.")
        check(updateManager.isInstallableUpdate(file)) { "The saved APK did not pass package and signing identity checks." }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !activity.packageManager.canRequestPackageInstalls()) {
            activity.startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES).apply {
                data = Uri.parse("package:" + activity.packageName)
            })
            return false
        }
        val uri = FileProvider.getUriForFile(activity, activity.packageName + ".fileprovider", file)
        activity.startActivity(Intent(Intent.ACTION_VIEW).apply {
            setDataAndType(uri, "application/vnd.android.package-archive")
            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        })
        return true
    }

    private fun updateInfoMap(info: com.hightechentertainment.app.update.HteUpdateInfo) = mapOf(
        "currentVersion" to info.currentVersion,
        "latestVersion" to info.latestVersion,
        "releaseNotes" to info.releaseNotes,
        "downloadUrl" to info.downloadUrl,
        "downloadSize" to info.downloadSize,
        "sha256" to info.sha256,
        "updateAvailable" to info.updateAvailable,
        "partialDownloadSize" to updateManager.partialDownloadSize(),
        "cachedUpdateSize" to updateManager.cachedUpdate()?.takeIf { updateManager.isInstallableUpdate(it) }?.length(),
    )

    private fun runFounder(result: MethodChannel.Result, fallback: String, action: suspend () -> Any?) {
        scope.launch {
            try {
                result.success(action())
            } catch (error: CancellationException) {
                throw error
            } catch (error: Throwable) {
                result.error("founder_action_failed", error.toHteUserMessage(fallback), null)
            }
        }
    }

    private fun runDevice(result: MethodChannel.Result, action: () -> Any?) {
        try {
            result.success(action())
        } catch (error: Throwable) {
            result.error("platform_action_failed", error.toHteUserMessage("The action could not be completed."), null)
        }
    }

    private fun runDeviceSuspend(result: MethodChannel.Result, action: suspend () -> Any?) {
        scope.launch {
            try {
                result.success(action())
            } catch (error: CancellationException) {
                throw error
            } catch (error: Throwable) {
                result.error("platform_action_failed", error.toHteUserMessage("The action could not be completed."), null)
            }
        }
    }

    private fun requiredUri(call: MethodCall, key: String): Uri =
        Uri.parse(string(call, key)).takeIf { it.scheme == "content" } ?: error("The selected file is unavailable.")

    private fun string(call: MethodCall, key: String): String =
        call.argument<String>(key)?.trim() ?: ""

    private fun optionalString(call: MethodCall, key: String): String? =
        call.argument<String>(key)?.trim()?.takeIf { it.isNotEmpty() }

    private fun number(call: MethodCall, key: String): Long =
        (call.argument<Number>(key)?.toLong() ?: 0L).takeIf { it > 0L } ?: error("The selected file has no readable size.")

    fun dispose() {
        pendingPicker?.error("activity_closed", "The app closed before the file was selected.", null)
        pendingPicker = null
        platformChannel.setMethodCallHandler(null)
        updateEvents.setStreamHandler(null)
        updateSink = null
        scope.cancel()
    }

    companion object {
        private const val PLATFORM_CHANNEL = "hte.universe/platform_tools"
        private const val UPDATE_EVENTS_CHANNEL = "hte.universe/update_progress"
        private const val FILE_PICKER_REQUEST_CODE = 8257
        private const val DEFAULT_AD_MODEL = "eleven_multilingual_v2"
    }
}
