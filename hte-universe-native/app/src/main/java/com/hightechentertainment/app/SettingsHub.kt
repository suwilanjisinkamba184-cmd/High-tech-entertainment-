package com.hightechentertainment.app

import android.Manifest
import android.app.ActivityManager
import android.content.pm.PackageManager
import android.content.Intent
import android.widget.Toast
import android.net.ConnectivityManager
import androidx.core.net.toUri
import android.os.Build
import android.provider.Settings as AndroidSettings
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.hightechentertainment.app.media.HteAudioEffects
import com.hightechentertainment.app.media.HtePlaybackService
import com.hightechentertainment.app.media.HteSonicNative
import com.hightechentertainment.app.media.OfflineDownloadManager
import com.hightechentertainment.app.update.HteDownloadProgress
import com.hightechentertainment.app.update.HteUpdateInfo
import com.hightechentertainment.app.update.HteUpdateManager
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.Job
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File
import java.util.Locale
import java.net.SocketTimeoutException
import java.net.UnknownHostException
import javax.net.ssl.SSLException

private val SettingsGold = com.hightechentertainment.app.ui.design.HteColors.Gold
private val SettingsSilver = com.hightechentertainment.app.ui.design.HteColors.Silver
private val SettingsMuted = com.hightechentertainment.app.ui.design.HteColors.Muted
private val SettingsPanel = com.hightechentertainment.app.ui.design.HteColors.Panel
private val SettingsBackground = com.hightechentertainment.app.ui.design.HteColors.Obsidian

@androidx.annotation.OptIn(markerClass = [androidx.media3.common.util.UnstableApi::class])
@Composable
fun HteSettingsScreen(
    onClose: () -> Unit,
    settingsStore: AppSettingsStore,
    downloadManager: OfflineDownloadManager,
    onSettingsChanged: () -> Unit = {},
    onVoiceAssistant: () -> Unit = {}
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val updater = remember(context) { HteUpdateManager(context) }
    var notifications by remember { mutableStateOf(settingsStore.notificationsEnabled) }
    var personalisedRecommendations by remember { mutableStateOf(settingsStore.personalisedRecommendations) }
    var autoplay by remember { mutableStateOf(settingsStore.autoplayNext) }
    var dataSaver by remember { mutableStateOf(settingsStore.dataSaver) }
    var backgroundPlayback by remember { mutableStateOf(settingsStore.backgroundPlayback) }
    var startupSound by remember { mutableStateOf(settingsStore.startupSoundEnabled) }
    var reduceMotion by remember { mutableStateOf(settingsStore.reduceMotion) }
    var eqEnabled by remember { mutableStateOf(settingsStore.equalizerEnabled) }
    var eqPreset by remember { mutableStateOf(settingsStore.equalizerPreset) }
    var eqBands by remember { mutableStateOf(settingsStore.equalizerBands()) }
    var sonicEnabled by remember { mutableStateOf(settingsStore.sonicEngineEnabled) }
    var sonicBassBoost by remember { mutableStateOf(settingsStore.sonicBassBoostDb) }
    var sonicStereoWidth by remember { mutableStateOf(settingsStore.sonicStereoWidth) }
    var sonicCompressor by remember { mutableStateOf(settingsStore.sonicCompressorAmount) }
    var showCustomEqualizer by remember { mutableStateOf(false) }
    var networkPolicy by remember { mutableStateOf(settingsStore.networkPolicy) }
    var updateNetworkPolicy by remember { mutableStateOf(settingsStore.updateNetworkPolicy) }
    var streamingQuality by remember { mutableStateOf(settingsStore.streamingQuality) }
    var videoQuality by remember { mutableStateOf(settingsStore.videoQuality) }
    var downloads by remember { mutableStateOf(emptyList<com.hightechentertainment.app.media.OfflineDownloadRecord>()) }
    var isLoadingDownloads by remember { mutableStateOf(true) }
    var downloadsError by remember { mutableStateOf<String?>(null) }
    var deletingDownloadId by remember { mutableStateOf<Long?>(null) }
    var deleteDownloadConfirmation by remember { mutableStateOf<com.hightechentertainment.app.media.OfflineDownloadRecord?>(null) }
    var showClearDownloads by remember { mutableStateOf(false) }
    var showClearData by remember { mutableStateOf(false) }
    var updateInfo by remember { mutableStateOf<HteUpdateInfo?>(null) }
    var updateError by remember { mutableStateOf<String?>(null) }
    var isChecking by remember { mutableStateOf(false) }
    var isDownloading by remember { mutableStateOf(false) }
    var downloadJob by remember { mutableStateOf<Job?>(null) }
    var progress by remember { mutableStateOf(HteDownloadProgress(updater.partialDownloadSize(), 0L)) }
    var downloadedApk by remember { mutableStateOf<File?>(null) }
    var statusMessage by remember { mutableStateOf<String?>(null) }
    val notificationPermissionLauncher = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        notifications = granted
        settingsStore.notificationsEnabled = granted
        onSettingsChanged()
    }
    LaunchedEffect(Unit) {
        if (notifications && Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            notifications = false
            settingsStore.notificationsEnabled = false
            onSettingsChanged()
        }
    }

    fun refreshDownloads() {
        scope.launch {
            isLoadingDownloads = true
            downloadsError = null
            try {
                downloads = withContext(Dispatchers.IO) { downloadManager.getDownloads() }
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (_: Exception) {
                downloadsError = "Downloaded files could not be loaded. Check your device storage and try again."
            } finally {
                isLoadingDownloads = false
            }
        }
    }
    fun checkForUpdates() {
        scope.launch {
            isChecking = true
            updateError = null
            try {
                updateInfo = updater.checkForUpdate(BuildConfig.VERSION_NAME)
                val cached = updater.cachedUpdate()
                downloadedApk = cached?.takeIf { updater.isInstallableUpdate(it) }
                if (cached != null && downloadedApk == null) updater.clearCachedUpdate()
                statusMessage = if (updateInfo?.updateAvailable == true) "A newer HTE Universe release is available." else "No newer public release is available for this build."
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Throwable) {
                updateError = friendlyUpdateError(error)
            } finally { isChecking = false }
        }
    }
    fun startUpdateDownload() {
        val info = updateInfo ?: return
        val url = info.downloadUrl ?: run { updateError = "This release does not include an APK installer."; return }
        val connectivity = context.getSystemService(ConnectivityManager::class.java)
        val selectedNetworkPolicy = updateNetworkPolicy
        val canDownload = {
            allowsUpdateDownload(selectedNetworkPolicy, connectivity?.isActiveNetworkMetered == true)
        }
        if (!canDownload()) {
            updateError = "Update downloads are set to Wi-Fi only. Connect to Wi-Fi or allow mobile data in Settings."
            return
        }
        downloadJob?.cancel()
        downloadJob = scope.launch {
            isDownloading = true
            updateError = null
            try {
                val file = updater.downloadUpdate(url, info.downloadSize, info.sha256, canDownload = canDownload) { value -> android.os.Handler(android.os.Looper.getMainLooper()).post { progress = value } }
                check(updater.isInstallableUpdate(file)) { "The downloaded APK is not a newer HTE Universe build for this app. It was rejected." }
                downloadedApk = file
                statusMessage = "Update downloaded and package identity verified. Android will verify the signing certificate during installation."
            } catch (_: CancellationException) {
                updateError = "Download paused. Your partial file is saved; tap Resume to continue."
            } catch (error: Throwable) {
                updateError = friendlyUpdateError(error) + " Your partial download is kept when safe; tap Resume to retry."
            } finally { isDownloading = false }
        }
    }

    LaunchedEffect(Unit) {
        refreshDownloads()
        checkForUpdates()
    }
    fun applyEqualizerIfCompatible(enabled: Boolean, bands: List<Int>) {
        if (!HtePlaybackService.isSonicEngineSelected) {
            HteAudioEffects.apply(HtePlaybackService.activeAudioSessionId, enabled, bands)
        }
    }
    DisposableEffect(eqEnabled, eqBands, HtePlaybackService.activeAudioSessionId, HtePlaybackService.isSonicEngineSelected) {
        val session = HtePlaybackService.activeAudioSessionId
        if (session > 0 && !HtePlaybackService.isSonicEngineSelected) {
            HteAudioEffects.apply(session, eqEnabled, eqBands)
        }
        onDispose { }
    }

    BoxWithConstraints(Modifier.fillMaxSize().background(SettingsBackground)) {
        val horizontalInset = when {
            maxWidth < 360.dp -> 12.dp
            maxWidth < 600.dp -> 16.dp
            else -> 24.dp
        }
        Column(Modifier.fillMaxSize().widthIn(max = 760.dp).align(Alignment.TopCenter)) {
        Row(Modifier.fillMaxWidth().padding(horizontal = horizontalInset, vertical = 16.dp), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f)) {
                Text("HTE CONTROL CENTRE", color = SettingsGold, fontSize = 10.sp, letterSpacing = 2.2.sp, fontWeight = FontWeight.Bold)
                Text("Settings", color = Color.White, fontSize = 28.sp, fontWeight = FontWeight.Bold)
                Text("Personalise your universe.", color = SettingsMuted, fontSize = 12.sp)
            }
            IconButton(onClick = onClose) { Icon(Icons.Outlined.Close, "Close settings", tint = SettingsSilver) }
        }
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = PaddingValues(start = horizontalInset, end = horizontalInset, bottom = 30.dp),
            verticalArrangement = Arrangement.spacedBy(12.dp)
        ) {
            item {
                SettingsHero()
            }
            item {
                SettingsCard {
                    SettingsActionRow(
                        "HTE Assistant",
                        "Ask about official HTE information, search the catalogue, play music and navigate HTE Universe.",
                        onVoiceAssistant
                    )
                }
            }
            item {
                SettingsSection("PLAYBACK & SOUND", "Tune the way HTE Universe sounds")
                SettingsCard {
                    SettingsSwitch("Background playback", "Keep music playing when you leave the app", backgroundPlayback) {
                        backgroundPlayback = it; settingsStore.backgroundPlayback = it; onSettingsChanged()
                    }
                    SettingsDivider()
                    SettingsSwitch("Autoplay next track", "Continue through the current queue", autoplay) {
                        autoplay = it; settingsStore.autoplayNext = it; onSettingsChanged()
                    }
                    SettingsDivider()
                    SettingsSwitch(
                        "Equalizer",
                        if (sonicEnabled || HtePlaybackService.isSonicEngineSelected) "Control the 10-band EQ inside HTE Sonic; changes apply when the playback service restarts."
                        else "Apply Android sound processing to HTE music playback.",
                        eqEnabled,
                    ) {
                        eqEnabled = it; settingsStore.equalizerEnabled = it
                        if (HtePlaybackService.isSonicEngineSelected) {
                            statusMessage = "Equalizer setting saved for HTE Sonic. Restart the playback service to apply it."
                        } else {
                            val applied = HteAudioEffects.apply(HtePlaybackService.activeAudioSessionId, it, eqBands)
                            if (it && !applied) statusMessage = "Start music playback to activate the equalizer on this device."
                        }
                    }
                    SettingsDivider()
                    SettingsSwitch(
                        "HTE Sonic Engine",
                        if (HteSonicNative.isAvailable) "Enable HTE's native C++ equalizer, bass, compressor and stereo processing."
                        else "Native DSP library is not available in this installation.",
                        sonicEnabled,
                        enabled = HteSonicNative.isAvailable,
                    ) { enabled ->
                        sonicEnabled = enabled
                        settingsStore.sonicEngineEnabled = enabled
                        statusMessage = if (enabled) {
                            "HTE Sonic Engine enabled in settings. Restart HTE Universe playback to activate the native processor."
                        } else {
                            "HTE Sonic Engine disabled in settings. Restart HTE Universe playback to return to Android audio effects."
                        }
                        onSettingsChanged()
                    }
                    Text(
                        when {
                            !HteSonicNative.isAvailable -> "ENGINE STATUS · Native DSP library unavailable; Android audio effects remain in use."
                            HtePlaybackService.isSonicEngineSelected -> "ENGINE STATUS · HTE Sonic Engine is selected for this Media3 session; supported decoded PCM streams are processed."
                            sonicEnabled -> "ENGINE STATUS · Enabled; restart playback service to activate native processing."
                            else -> "ENGINE STATUS · Disabled; Android Equalizer remains available."
                        },
                        color = SettingsMuted,
                        fontSize = 10.sp,
                    )
                    if (sonicEnabled && HteSonicNative.isAvailable) {
                        Text("HTE SONIC CONTROLS", color = SettingsGold, fontSize = 10.sp, letterSpacing = 1.5.sp, fontWeight = FontWeight.Bold)
                        Text("These values are saved immediately and applied when the Media3 playback service next starts.", color = SettingsMuted, fontSize = 10.sp)
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("Bass enhancement", color = SettingsSilver, fontSize = 12.sp, modifier = Modifier.weight(1f))
                                Text("${sonicBassBoost.toInt()} dB", color = SettingsGold, fontSize = 12.sp)
                            }
                            Slider(value = sonicBassBoost, onValueChange = {
                                sonicBassBoost = it
                                settingsStore.sonicBassBoostDb = it
                            }, valueRange = -6f..9f, colors = SliderDefaults.colors(thumbColor = SettingsGold, activeTrackColor = SettingsGold))
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("Stereo width", color = SettingsSilver, fontSize = 12.sp, modifier = Modifier.weight(1f))
                                Text("${(sonicStereoWidth * 100).toInt()}%", color = SettingsGold, fontSize = 12.sp)
                            }
                            Slider(value = sonicStereoWidth, onValueChange = {
                                sonicStereoWidth = it
                                settingsStore.sonicStereoWidth = it
                            }, valueRange = 0f..1.5f, colors = SliderDefaults.colors(thumbColor = SettingsGold, activeTrackColor = SettingsGold))
                        }
                        Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Text("Compressor", color = SettingsSilver, fontSize = 12.sp, modifier = Modifier.weight(1f))
                                Text("${(sonicCompressor * 100).toInt()}%", color = SettingsGold, fontSize = 12.sp)
                            }
                            Slider(value = sonicCompressor, onValueChange = {
                                sonicCompressor = it
                                settingsStore.sonicCompressorAmount = it
                            }, valueRange = 0f..1f, colors = SliderDefaults.colors(thumbColor = SettingsGold, activeTrackColor = SettingsGold))
                        }
                    }
                    Text("SOUND PROFILE", color = SettingsGold, fontSize = 10.sp, letterSpacing = 1.5.sp, fontWeight = FontWeight.Bold)
                    SettingsChips(listOf("FLAT", "BASS", "VOCAL", "STUDIO", "AFROBEAT", "DANCEHALL", "DRILL", "GOSPEL"), eqPreset) { preset ->
                        eqPreset = preset; settingsStore.equalizerPreset = preset
                        val values = when (preset) {
                            "BASS" -> listOf(8, 8, 7, 5, 3, 1, 0, -1, -2, -3)
                            "VOCAL" -> listOf(-4, -3, -1, 2, 5, 7, 7, 5, 3, 1)
                            "STUDIO" -> listOf(0, 1, 1, 0, 0, 0, 1, 1, 0, 0)
                            "AFROBEAT" -> listOf(5, 6, 5, 3, 1, 0, 1, 3, 4, 3)
                            "DANCEHALL" -> listOf(8, 7, 5, 2, 0, -1, 1, 3, 5, 4)
                            "DRILL" -> listOf(9, 8, 5, 1, -2, -3, 0, 3, 6, 7)
                            "GOSPEL" -> listOf(0, 1, 3, 5, 6, 6, 5, 3, 2, 1)
                            else -> List(10) { 0 }
                        }
                        eqBands = values; settingsStore.setEqualizerBands(values)
                        applyEqualizerIfCompatible(eqEnabled, values)
                    }
                    TextButton(
                        onClick = { showCustomEqualizer = !showCustomEqualizer },
                        modifier = Modifier.fillMaxWidth(),
                        contentPadding = PaddingValues(horizontal = 4.dp, vertical = 9.dp)
                    ) {
                        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                                Text(if (showCustomEqualizer) "Hide custom equalizer bands" else "Custom equalizer bands", color = SettingsSilver, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                                Text(if (showCustomEqualizer) "Close the advanced 10-band studio curve." else "Open advanced frequency controls; sound presets remain available.", color = SettingsMuted, fontSize = 11.sp)
                            }
                            Icon(
                                if (showCustomEqualizer) Icons.Outlined.ExpandLess else Icons.Outlined.ExpandMore,
                                contentDescription = if (showCustomEqualizer) "Collapse custom equalizer bands" else "Expand custom equalizer bands",
                                tint = SettingsGold
                            )
                        }
                    }
                    if (showCustomEqualizer) {
                        val bandLabels = listOf("31 Hz", "62 Hz", "125 Hz", "250 Hz", "500 Hz", "1 kHz", "2 kHz", "4 kHz", "8 kHz", "16 kHz")
                        bandLabels.forEachIndexed { index, label ->
                            Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
                                Row(verticalAlignment = Alignment.CenterVertically) {
                                    Text(label, color = SettingsSilver, fontSize = 12.sp, modifier = Modifier.weight(1f))
                                    Text(if (eqBands[index] > 0) "+${eqBands[index]} dB" else "${eqBands[index]} dB", color = SettingsGold, fontSize = 12.sp)
                                }
                                Slider(
                                    value = eqBands[index].toFloat(),
                                    onValueChange = { value ->
                                        val updated = eqBands.toMutableList().also { it[index] = value.toInt() }
                                        eqBands = updated; eqPreset = "CUSTOM"
                                        settingsStore.equalizerPreset = "CUSTOM"; settingsStore.setEqualizerBands(updated)
                                        applyEqualizerIfCompatible(eqEnabled, updated)
                                    },
                                    valueRange = -12f..12f,
                                    enabled = eqEnabled,
                                    colors = SliderDefaults.colors(thumbColor = SettingsGold, activeTrackColor = SettingsGold)
                                )
                            }
                        }
                        Text("10-band studio curve · HTE maps these controls to the actual equalizer bands supported by each phone. Some devices expose fewer hardware bands or disable system audio effects.", color = SettingsMuted, fontSize = 11.sp)
                    }
                    SettingsDivider()
                    SettingsChoice("Music streaming quality", streamingQuality, listOf("AUTO", "DATA SAVER", "NORMAL", "HIGH")) {
                        streamingQuality = it
                        settingsStore.streamingQuality = it
                        onSettingsChanged()
                    }
                    SettingsChoice("Preferred video quality (when variants are available)", videoQuality, listOf("AUTO", "LOW", "MEDIUM", "HIGH")) {
                        videoQuality = it
                        settingsStore.videoQuality = it
                        onSettingsChanged()
                    }
                }
            }
            item {
                SettingsSection("NETWORK & DOWNLOADS", "Control data use and offline files")
                SettingsCard {
                    Text("Media download network", color = Color.White, fontWeight = FontWeight.SemiBold)
                    SettingsChips(listOf("Wi-Fi only", "Wi-Fi + mobile"), if (networkPolicy == "WIFI_ONLY") "Wi-Fi only" else "Wi-Fi + mobile") {
                        networkPolicy = if (it == "Wi-Fi only") "WIFI_ONLY" else "WIFI_AND_MOBILE"
                        settingsStore.networkPolicy = networkPolicy
                        onSettingsChanged()
                    }
                    Text("Update download network", color = Color.White, fontWeight = FontWeight.SemiBold)
                    SettingsChips(listOf("Wi-Fi only", "Wi-Fi + mobile"), if (updateNetworkPolicy == "WIFI_ONLY") "Wi-Fi only" else "Wi-Fi + mobile") {
                        updateNetworkPolicy = if (it == "Wi-Fi only") "WIFI_ONLY" else "WIFI_AND_MOBILE"
                        settingsStore.updateNetworkPolicy = updateNetworkPolicy
                        onSettingsChanged()
                    }
                    SettingsDivider()
                    Column(verticalArrangement = Arrangement.spacedBy(4.dp)) {
                        Text("Audio download quality", color = Color.White, fontWeight = FontWeight.SemiBold)
                        Text(
                            "Downloads currently use the approved HTE master supplied by the catalogue. Quality choices will appear when alternate download variants are available.",
                            color = SettingsMuted, fontSize = 10.sp
                        )
                    }
                    SettingsSwitch("Data saver", "Restrict downloads over metered mobile connections", dataSaver) {
                        dataSaver = it; settingsStore.dataSaver = it; onSettingsChanged()
                    }
                    SettingsDivider()
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f)) {
                            Text("Downloaded files", color = Color.White, fontWeight = FontWeight.SemiBold)
                            Text(
                                when {
                                    isLoadingDownloads -> "Checking this device…"
                                    downloadsError != null -> "Could not refresh downloads"
                                    else -> "${downloads.size} saved or in-progress items"
                                },
                                color = SettingsMuted,
                                fontSize = 11.sp
                            )
                        }
                        TextButton(onClick = { refreshDownloads() }, enabled = !isLoadingDownloads) { Text("Refresh", color = SettingsGold) }
                    }
                    if (isLoadingDownloads) {
                        Row(verticalAlignment = Alignment.CenterVertically, horizontalArrangement = Arrangement.spacedBy(9.dp)) {
                            CircularProgressIndicator(Modifier.size(18.dp), color = SettingsGold, strokeWidth = 2.dp)
                            Text("Loading downloaded files…", color = SettingsMuted, fontSize = 11.sp)
                        }
                    } else if (downloadsError != null) {
                        Text(downloadsError.orEmpty(), color = SettingsMuted, fontSize = 11.sp)
                        TextButton(onClick = { refreshDownloads() }) { Text("Try again", color = SettingsGold) }
                    } else if (downloads.isNotEmpty()) {
                        downloads.take(8).forEach { record ->
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                Column(Modifier.weight(1f)) {
                                    Text(record.title, color = SettingsSilver, fontSize = 12.sp, maxLines = 1)
                                    Text("${record.mediaType.uppercase()} · ${record.status}", color = SettingsMuted, fontSize = 10.sp)
                                }
                                IconButton(
                                    onClick = { deleteDownloadConfirmation = record },
                                    enabled = deletingDownloadId != record.id
                                ) {
                                    if (deletingDownloadId == record.id) CircularProgressIndicator(Modifier.size(18.dp), color = SettingsGold, strokeWidth = 2.dp)
                                    else Icon(Icons.Outlined.DeleteOutline, "Delete ${record.title}", tint = SettingsGold)
                                }
                            }
                        }
                        if (downloads.size > 8) Text("Showing 8 of ${downloads.size} downloads. Manage the full library in Library.", color = SettingsMuted, fontSize = 10.sp)
                        TextButton(onClick = { showClearDownloads = true }, enabled = deletingDownloadId == null) { Text("Delete all downloaded files", color = Color(0xFFFF8A80)) }
                    } else {
                        Text("No downloaded files are registered on this device.", color = SettingsMuted, fontSize = 11.sp)
                    }
                }
            }
            item {
                SettingsSection("APP UPDATES", "Check, download and resume safely")
                SettingsCard {
                    Row(verticalAlignment = Alignment.CenterVertically) {
                        Icon(Icons.Outlined.SystemUpdate, null, tint = SettingsGold, modifier = Modifier.size(28.dp))
                        Spacer(Modifier.width(10.dp))
                        Column(Modifier.weight(1f)) {
                            Text("HTE Universe ${BuildConfig.VERSION_NAME}", color = Color.White, fontWeight = FontWeight.Bold)
                            Text("Installed version · build ${BuildConfig.VERSION_CODE}", color = SettingsMuted, fontSize = 10.sp)
                        }
                        if (updateInfo?.updateAvailable == true) Text("UPDATE AVAILABLE", color = SettingsGold, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                    }
                    Button(onClick = { checkForUpdates() }, enabled = !isChecking, modifier = Modifier.fillMaxWidth(), colors = ButtonDefaults.buttonColors(containerColor = SettingsGold, contentColor = SettingsBackground)) {
                        if (isChecking) CircularProgressIndicator(Modifier.size(16.dp), strokeWidth = 2.dp, color = SettingsBackground)
                        else Icon(Icons.Outlined.Refresh, null)
                        Spacer(Modifier.width(8.dp)); Text(if (isChecking) "Checking…" else "Check for updates")
                    }
                    updateInfo?.let { info ->
                        Text("Latest published version: ${info.latestVersion}", color = SettingsSilver, fontSize = 12.sp)
                        Text(if (info.updateAvailable) "A newer version is available." else "No newer public release is available.", color = if (info.updateAvailable) SettingsGold else Color(0xFF8BCB9B), fontSize = 11.sp)
                        if (info.releaseNotes.isNotBlank()) Text(info.releaseNotes.take(900), color = SettingsMuted, fontSize = 10.sp, maxLines = 8)
                        if (info.updateAvailable) {
                            val partialBytes = updater.partialDownloadSize()
                            if (isDownloading || partialBytes > 0L) {
                                LinearProgressIndicator(progress = { if (progress.total > 0) progress.fraction else 0f }, modifier = Modifier.fillMaxWidth(), color = SettingsGold)
                                Text(if (progress.total > 0) "${(progress.fraction * 100).toInt()}% · ${formatBytes(progress.downloaded)} / ${formatBytes(progress.total)}" else "Downloaded ${formatBytes(partialBytes)} · waiting for size information", color = SettingsMuted, fontSize = 10.sp)
                            }
                            Row(horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                                Button(onClick = { startUpdateDownload() }, enabled = !isDownloading && info.downloadUrl != null && downloadedApk == null, modifier = Modifier.weight(1f), colors = ButtonDefaults.buttonColors(containerColor = SettingsGold, contentColor = SettingsBackground)) {
                                    Text(if (partialBytes > 0L) "Resume download" else "Download update")
                                }
                                if (isDownloading) OutlinedButton(onClick = { downloadJob?.cancel() }, modifier = Modifier.weight(1f)) { Text("Pause") }
                            }
                        }
                    }
                    downloadedApk?.takeIf { updateInfo?.updateAvailable == true }?.let { file ->
                        Text("Update installer ready · ${formatBytes(file.length())}", color = Color(0xFF8BCB9B), fontSize = 11.sp)
                        Button(onClick = { runCatching { openUpdateInstaller(context, file) }.onFailure { updateError = friendlyUpdateError(it) } }, modifier = Modifier.fillMaxWidth(), colors = ButtonDefaults.buttonColors(containerColor = SettingsGold, contentColor = SettingsBackground)) {
                            Icon(Icons.Outlined.InstallMobile, null); Spacer(Modifier.width(8.dp)); Text("Install update")
                        }
                    }
                    updateError?.let { message ->
                        Text(message, color = Color(0xFFFF8A80), fontSize = 11.sp)
                        TextButton(onClick = {
                            runCatching {
                                context.startActivity(Intent(Intent.ACTION_VIEW, "https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/releases".toUri()))
                            }.onFailure {
                                statusMessage = "GitHub Releases could not be opened. Check your internet connection and try again."
                            }
                        }) {
                            Text("Open GitHub Releases", color = SettingsGold)
                        }
                    }
                    statusMessage?.let { Text(it, color = SettingsSilver, fontSize = 11.sp) }
                    Text("Downloads can be paused and resumed. Android will verify the app signature when you install an update.", color = SettingsMuted, fontSize = 10.sp)
                }
            }
            item {
                SettingsSection("PERSONALISATION & ACCESSIBILITY", "Make the app comfortable to use")
                SettingsCard {
                    SettingsSwitch("Personalised recommendations", "Use your favourites to surface similar genres on Home", personalisedRecommendations) {
                        personalisedRecommendations = it
                        settingsStore.personalisedRecommendations = it
                        onSettingsChanged()
                    }
                    SettingsDivider()
                    SettingsSwitch("Reduce motion", "Reduce decorative movement and transitions", reduceMotion) {
                        reduceMotion = it; settingsStore.reduceMotion = it; onSettingsChanged()
                    }
                    SettingsSwitch("Startup sound", "Play the HTE branded intro audio at launch", startupSound) {
                        startupSound = it; settingsStore.startupSoundEnabled = it
                    }
                    SettingsSwitch("Notifications", "Show account and booking updates", notifications) { enabled ->
                        if (enabled && Build.VERSION.SDK_INT >= 33 && ContextCompat.checkSelfPermission(context, Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            notificationPermissionLauncher.launch(Manifest.permission.POST_NOTIFICATIONS)
                        } else {
                            notifications = enabled; settingsStore.notificationsEnabled = enabled; onSettingsChanged()
                        }
                    }
                    Text("HTE Universe keeps its signature dark visual identity. More appearance controls can be added without compromising the brand.", color = SettingsMuted, fontSize = 10.sp)
                }
            }
            item {
                SettingsSection("STORAGE, PRIVACY & SUPPORT", "Manage local app data safely")
                SettingsCard {
                    Text("Temporary cache", color = Color.White, fontWeight = FontWeight.SemiBold)
                    Text("Clear temporary cached files without deleting your downloaded music or account.", color = SettingsMuted, fontSize = 11.sp)
                    OutlinedButton(onClick = {
                        val updatesDir = File(context.cacheDir, "updates")
                        context.cacheDir.listFiles()?.filter { it != updatesDir }?.forEach { it.deleteRecursively() }
                        statusMessage = "Temporary cache cleared."
                    }, modifier = Modifier.fillMaxWidth()) { Icon(Icons.Outlined.CleaningServices, null); Spacer(Modifier.width(8.dp)); Text("Clear temporary cache") }
                    SettingsDivider()
                    Text("Clear app data", color = Color.White, fontWeight = FontWeight.SemiBold)
                    Text("Resets local preferences and signs you out. Downloaded media may also be removed by Android.", color = SettingsMuted, fontSize = 11.sp)
                    OutlinedButton(onClick = { showClearData = true }, modifier = Modifier.fillMaxWidth(), colors = ButtonDefaults.outlinedButtonColors(contentColor = Color(0xFFFF8A80))) {
                        Icon(Icons.Outlined.DeleteForever, null); Spacer(Modifier.width(8.dp)); Text("Clear application data")
                    }
                    SettingsDivider()
                    SettingsActionRow("Run device diagnostics", "Check installation integrity, Supabase configuration, network, storage, startup audio and media decoder support.") {
                        runCatching {
                            context.startActivity(Intent(context, HteDiagnosticsActivity::class.java))
                        }.onFailure {
                            statusMessage = "Device diagnostics could not be opened. Please restart the app and try again."
                        }
                    }
                    SettingsDivider()
                    SettingsActionRow("Privacy Policy", "Read how HTE handles your account and device data.") {
                        openSettingsUrl(context, "https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/privacy-policy.html")
                    }
                    SettingsActionRow("Terms of Service", "Review the terms for using HTE Universe.") {
                        openSettingsUrl(context, "https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/terms-of-service.html")
                    }
                    SettingsActionRow("Contact Support", "Get help from High-Tech Entertainment.") {
                        openSupportEmail(context, "Support request — HTE Universe")
                    }
                    SettingsActionRow("Send Feedback", "Report a problem or suggest an improvement.") {
                        openSupportEmail(context, "HTE Universe app feedback")
                    }
                    SettingsDivider()
                    SettingsInfoRow("AI & voice assistant", "Use HTE AI voice control from Home, Account or Settings.")
                    SettingsInfoRow("Artist & Founder tools", "Publishing permissions are controlled by your verified account role.")
                    Text("HTE Universe · The Pride of Africa", color = SettingsGold, fontSize = 10.sp, letterSpacing = 1.2.sp)
                }
            }
        }
        }
    }

    deleteDownloadConfirmation?.let { record ->
        AlertDialog(
            onDismissRequest = { deleteDownloadConfirmation = null },
            title = { Text("Remove downloaded file?") },
            text = { Text("Remove ‘${record.title}’ from this device? This does not delete the online HTE catalogue item.") },
            confirmButton = {
                TextButton(onClick = {
                    deleteDownloadConfirmation = null
                    scope.launch {
                        deletingDownloadId = record.id
                        try {
                            withContext(Dispatchers.IO) { downloadManager.remove(record.id) }
                            statusMessage = "${record.title} was removed from this device."
                            refreshDownloads()
                        } catch (cancelled: CancellationException) {
                            throw cancelled
                        } catch (_: Exception) {
                            statusMessage = "Could not remove this download. Please retry."
                        } finally {
                            deletingDownloadId = null
                        }
                    }
                }) { Text("Remove", color = Color(0xFFFF8A80)) }
            },
            dismissButton = { TextButton(onClick = { deleteDownloadConfirmation = null }) { Text("Cancel") } }
        )
    }

    if (showClearDownloads) {
        AlertDialog(
            onDismissRequest = { showClearDownloads = false },
            title = { Text("Delete all downloads?") },
            text = { Text("This removes the downloaded audio and video files registered by HTE Universe from this device. It does not delete your online account or catalogue.") },
            confirmButton = {
                TextButton(onClick = {
                    scope.launch {
                        withContext(Dispatchers.IO) { downloadManager.clearAll() }
                        refreshDownloads()
                        showClearDownloads = false
                        statusMessage = "All HTE downloads were removed from this device."
                    }
                }) { Text("Delete downloads", color = Color(0xFFFF8A80)) }
            },
            dismissButton = { TextButton(onClick = { showClearDownloads = false }) { Text("Cancel") } }
        )
    }
    if (showClearData) {
        AlertDialog(
            onDismissRequest = { showClearData = false },
            title = { Text("Clear all application data?") },
            text = { Text("This is destructive. It resets HTE Universe local data and signs you out. You will need to sign in again. Continue?") },
            confirmButton = {
                TextButton(onClick = {
                    showClearData = false
                    val activityManager = context.getSystemService(ActivityManager::class.java)
                    val accepted = runCatching { activityManager.clearApplicationUserData() }.getOrDefault(false)
                    if (!accepted) statusMessage = "Android did not allow the app to clear its data. Use Android Settings > Apps > HTE Universe > Storage."
                }) { Text("Clear data", color = Color(0xFFFF8A80)) }
            },
            dismissButton = { TextButton(onClick = { showClearData = false }) { Text("Cancel") } }
        )
    }
}

@Composable
private fun SettingsHero() {
    Card(shape = RoundedCornerShape(22.dp), colors = CardDefaults.cardColors(containerColor = SettingsPanel)) {
        Box(Modifier.fillMaxWidth().background(androidx.compose.ui.graphics.Brush.linearGradient(listOf(Color(0xFF3A2E18), SettingsPanel, Color(0xFF0D1015)))).padding(18.dp)) {
            Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
                Text("PERSONAL CONTROL SYSTEM", color = SettingsGold, fontSize = 10.sp, letterSpacing = 2.sp, fontWeight = FontWeight.Bold)
                Text("Your sound. Your universe.", color = Color.White, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                Text("A unified control centre for playback, downloads, updates and your HTE experience.", color = SettingsSilver, fontSize = 12.sp)
            }
        }
    }
}

@Composable
private fun SettingsSection(title: String, subtitle: String) {
    Column(Modifier.padding(top = 8.dp, bottom = 2.dp)) {
        Text(title, color = SettingsGold, fontSize = 11.sp, letterSpacing = 1.7.sp, fontWeight = FontWeight.Bold)
        Text(subtitle, color = SettingsMuted, fontSize = 11.sp)
    }
}

@Composable
private fun SettingsCard(content: @Composable ColumnScope.() -> Unit) {
    Card(colors = CardDefaults.cardColors(containerColor = SettingsPanel), shape = RoundedCornerShape(18.dp)) {
        Column(Modifier.fillMaxWidth().padding(15.dp), verticalArrangement = Arrangement.spacedBy(10.dp), content = content)
    }
}

@Composable
private fun SettingsSwitch(
    title: String,
    subtitle: String,
    checked: Boolean,
    enabled: Boolean = true,
    onChanged: (Boolean) -> Unit,
) {
    Row(verticalAlignment = Alignment.CenterVertically) {
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
            Text(title, color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 13.sp)
            Text(subtitle, color = SettingsMuted, fontSize = 11.sp)
        }
        Switch(checked = checked, onCheckedChange = onChanged, enabled = enabled, colors = SwitchDefaults.colors(checkedThumbColor = SettingsBackground, checkedTrackColor = SettingsGold))
    }
}

@Composable
private fun SettingsChoice(title: String, selected: String, options: List<String>, onSelect: (String) -> Unit) {
    Column(verticalArrangement = Arrangement.spacedBy(6.dp)) {
        Text(title, color = Color.White, fontWeight = FontWeight.SemiBold, fontSize = 12.sp)
        SettingsChips(options, selected, onSelect)
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
private fun SettingsChips(options: List<String>, selected: String, onSelect: (String) -> Unit) {
    FlowRow(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(7.dp),
        verticalArrangement = Arrangement.spacedBy(7.dp)
    ) {
        options.forEach { option ->
            val label = option.replace("_", " ").replace("WIFI", "Wi-Fi")
            FilterChip(
                selected = option == selected,
                onClick = { onSelect(option) },
                label = { Text(label, fontSize = 11.sp, maxLines = 1) },
                colors = FilterChipDefaults.filterChipColors(
                    selectedContainerColor = SettingsGold.copy(alpha = .16f),
                    selectedLabelColor = SettingsGold
                )
            )
        }
    }
}

@Composable
private fun SettingsActionRow(title: String, description: String, onClick: () -> Unit) {
    TextButton(onClick = onClick, modifier = Modifier.fillMaxWidth(), contentPadding = PaddingValues(horizontal = 4.dp, vertical = 9.dp)) {
        Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                Text(title, color = SettingsSilver, fontSize = 13.sp, fontWeight = FontWeight.SemiBold)
                Text(description, color = SettingsMuted, fontSize = 11.sp)
            }
            Icon(Icons.Outlined.ChevronRight, contentDescription = "Open $title", tint = SettingsGold)
        }
    }
}

private fun openSettingsUrl(context: android.content.Context, url: String) {
    runCatching { context.startActivity(Intent(Intent.ACTION_VIEW, url.toUri())) }
        .onFailure { Toast.makeText(context, "Unable to open this page. Please try again later.", Toast.LENGTH_LONG).show() }
}

private fun openSupportEmail(context: android.content.Context, subject: String) {
    val emailIntent = Intent(Intent.ACTION_SENDTO, "mailto:suwilanjisinkamba184@gmail.com".toUri()).apply {
        putExtra(Intent.EXTRA_SUBJECT, subject)
        putExtra(Intent.EXTRA_TEXT, "HTE Universe version ${BuildConfig.VERSION_NAME} (build ${BuildConfig.VERSION_CODE})\n\nPlease describe your issue or feedback below:\n")
    }
    runCatching { context.startActivity(emailIntent) }
        .onFailure { Toast.makeText(context, "No email app is available. Contact suwilanjisinkamba184@gmail.com.", Toast.LENGTH_LONG).show() }
}

@Composable
private fun SettingsInfoRow(title: String, description: String) {
    Column(verticalArrangement = Arrangement.spacedBy(2.dp)) {
        Text(title, color = SettingsSilver, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
        Text(description, color = SettingsMuted, fontSize = 11.sp)
    }
}

@Composable
private fun SettingsDivider() { HorizontalDivider(color = Color.White.copy(alpha = .07f)) }

private fun formatBytes(value: Long): String {
    if (value < 1024) return "$value B"
    val kb = value / 1024.0
    if (kb < 1024) return String.format(Locale.ROOT, "%.1f KB", kb)
    return String.format(Locale.ROOT, "%.1f MB", kb / 1024.0)
}

private fun openUpdateInstaller(context: android.content.Context, file: File) {
    if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O &&
        !context.packageManager.canRequestPackageInstalls()) {
        val permissionIntent = Intent(AndroidSettings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, "package:${context.packageName}".toUri())
        permissionIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        context.startActivity(permissionIntent)
        return
    }
    val uri = FileProvider.getUriForFile(context, "${context.packageName}.fileprovider", file)
    val intent = Intent(Intent.ACTION_VIEW).apply {
        setDataAndType(uri, "application/vnd.android.package-archive")
        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
    }
    context.startActivity(intent)
}

private fun friendlyUpdateError(error: Throwable): String {
    val rootCause = generateSequence(error) { it.cause }.last()
    return when (rootCause) {
        is UnknownHostException -> "Can't reach GitHub right now. Check your internet connection or Private DNS, then retry. You can also open GitHub Releases below."
        is SocketTimeoutException -> "GitHub took too long to respond. Check your connection and retry."
        is SSLException -> "A secure connection to GitHub could not be established. Check your device date, time and network."
        else -> rootCause.toHteUserMessage("The update could not be completed. Please retry.")
    }
}

@Composable
fun SettingsHub(
    onClose: () -> Unit,
    settingsStore: AppSettingsStore,
    downloadManager: OfflineDownloadManager,
    onSettingsChanged: () -> Unit = {},
    onVoiceAssistant: () -> Unit = {}
) = HteSettingsScreen(onClose, settingsStore, downloadManager, onSettingsChanged, onVoiceAssistant)

