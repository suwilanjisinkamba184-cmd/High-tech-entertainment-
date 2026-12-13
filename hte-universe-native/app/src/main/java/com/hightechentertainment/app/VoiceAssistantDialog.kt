package com.hightechentertainment.app

import android.Manifest
import android.app.ActivityManager
import android.content.Context
import android.content.pm.PackageManager
import androidx.activity.compose.rememberLauncherForActivityResult
import androidx.activity.result.contract.ActivityResultContracts
import androidx.compose.foundation.background
import androidx.compose.foundation.layout.*
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.CircleShape
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.*
import androidx.compose.material3.*
import androidx.compose.runtime.*
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.platform.LocalContext
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.core.content.ContextCompat
import com.hightechentertainment.app.data.SupabaseClientProvider
import com.hightechentertainment.app.data.TrackDto
import com.hightechentertainment.app.data.VideoDto
import com.hightechentertainment.app.media.HtePlaybackController
import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.functions.functions
import io.ktor.client.statement.bodyAsText
import kotlinx.coroutines.launch
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

private val VoiceGold = com.hightechentertainment.app.ui.design.HteColors.Gold
private val VoicePanel = com.hightechentertainment.app.ui.design.HteColors.Panel
private val VoiceMuted = com.hightechentertainment.app.ui.design.HteColors.Muted
private val assistantJson = Json { ignoreUnknownKeys = true }

@Serializable
private data class HteAssistantResponse(
    val answer: String? = null,
    val error: String? = null,
    val sources: List<String> = emptyList()
)

@Composable
fun VoiceAssistantDialog(
    tracks: List<TrackDto>,
    favouriteTracks: List<TrackDto>,
    videos: List<VideoDto>,
    onPlayFavourites: (List<TrackDto>) -> Unit,
    onPlayTrack: (TrackDto) -> Unit,
    onDownloadTrack: (TrackDto) -> Unit,
    onPlayVideo: (VideoDto) -> Unit,
    onDownloadVideo: (VideoDto) -> Unit,
    onNavigate: (String) -> Unit,
    onSearch: (String) -> Unit,
    onSearchVideos: (String) -> Unit,
    onDismiss: () -> Unit
) {
    val context = LocalContext.current
    val scope = rememberCoroutineScope()
    val engine = remember(context) { HteVoiceAssistantEngine(context) }
    val settingsStore = remember(context) { AppSettingsStore(context) }
    val activityManager = remember(context) { context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager }
    val recommendedVoiceId = if (activityManager.isLowRamDevice) VoiceAssistantVoices.LOW_MEMORY_DEFAULT_ID else VoiceAssistantVoices.DEFAULT_ID
    val savedVoice = VoiceAssistantVoices.find(settingsStore.voiceAssistantVoiceId)
    val initialVoiceId = if (activityManager.isLowRamDevice) {
        VoiceAssistantVoices.LOW_MEMORY_DEFAULT_ID
    } else savedVoice?.id ?: recommendedVoiceId
    var selectedVoiceId by remember(settingsStore, recommendedVoiceId) { mutableStateOf(initialVoiceId) }
    val selectedVoice = VoiceAssistantVoices.resolve(selectedVoiceId)
    val voiceModelsReady = engine.modelsReady(selectedVoiceId)
    var voiceMenuExpanded by remember { mutableStateOf(false) }
    var listening by remember { mutableStateOf(false) }
    var connecting by remember { mutableStateOf(false) }
    var downloading by remember { mutableStateOf(false) }
    var minimized by remember { mutableStateOf(false) }
    var status by remember { mutableStateOf(if (voiceModelsReady) "Offline voice models ready" else "Voice models not installed") }
    var progressText by remember { mutableStateOf("") }
    var transcript by remember { mutableStateOf("") }
    var response by remember { mutableStateOf("") }
    var errorMessage by remember { mutableStateOf<String?>(null) }

    LaunchedEffect(selectedVoiceId, voiceModelsReady) {
        if (!listening && !downloading) {
            status = if (voiceModelsReady) "Offline voice models ready" else "Voice models not installed"
        }
    }

    val currentTracks by rememberUpdatedState(tracks)
    val currentFavourites by rememberUpdatedState(favouriteTracks)
    val currentVideos by rememberUpdatedState(videos)
    val currentOnPlayFavourites by rememberUpdatedState(onPlayFavourites)
    val currentOnPlayTrack by rememberUpdatedState(onPlayTrack)
    val currentOnDownloadTrack by rememberUpdatedState(onDownloadTrack)
    val currentOnPlayVideo by rememberUpdatedState(onPlayVideo)
    val currentOnDownloadVideo by rememberUpdatedState(onDownloadVideo)
    val currentOnNavigate by rememberUpdatedState(onNavigate)
    val currentOnSearch by rememberUpdatedState(onSearch)
    val currentOnSearchVideos by rememberUpdatedState(onSearchVideos)

    suspend fun beginSession() {
        connecting = true
        errorMessage = null
        try {
            engine.start(
                voiceId = selectedVoiceId,
                onWake = {
                    scope.launch {
                        status = "HTE AI is awake — listening"
                    }
                },
                onCommand = { spoken ->
                    scope.launch {
                        transcript = spoken
                        status = "Processing your request"
                        errorMessage = null
                        val answer = try {
                            routeHteVoiceCommand(
                                spoken, currentTracks, currentFavourites, currentVideos,
                                currentOnPlayFavourites, currentOnPlayTrack, currentOnDownloadTrack,
                                currentOnPlayVideo, currentOnDownloadVideo, currentOnNavigate,
                                currentOnSearch, currentOnSearchVideos
                            )
                        } catch (error: Exception) {
                            "HTE AI could not complete that request: " + (error.message ?: "Please try again.")
                        }
                        response = answer
                        status = "Listening locally — say Hey HTE"
                        try {
                            engine.speak(answer)
                        } catch (error: Exception) {
                            errorMessage = error.message ?: "Local voice output is unavailable."
                            status = "Voice output unavailable"
                            engine.stop()
                            listening = false
                        }
                    }
                },
                onStatus = { value -> scope.launch { status = value } },
                onError = { value ->
                    scope.launch {
                        engine.stop()
                        errorMessage = value
                        status = "Voice assistant error"
                        listening = false
                    }
                }
            )
            listening = true
            status = "Listening locally — say Hey HTE"
            engine.speak("HTE AI is ready. Say Hey HTE, then tell me what you need.")
        } catch (error: Exception) {
            engine.stop()
            errorMessage = error.message ?: "HTE AI could not start."
            status = "Standby"
            listening = false
        } finally {
            connecting = false
        }
    }

    val microphonePermission = rememberLauncherForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        if (granted) scope.launch { beginSession() }
        else errorMessage = "Microphone permission is required to use HTE AI Voice Assistant."
    }

    fun startListening() {
        when {
            listening || connecting -> Unit
            !voiceModelsReady -> errorMessage = "Download the offline HTE voice models before starting the assistant."
            ContextCompat.checkSelfPermission(context, Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED ->
                scope.launch { beginSession() }
            else -> microphonePermission.launch(Manifest.permission.RECORD_AUDIO)
        }
    }

    DisposableEffect(engine) {
        onDispose { engine.stop() }
    }

    BoxWithConstraints(
        Modifier.fillMaxSize().padding(horizontal = 10.dp, vertical = 8.dp),
        contentAlignment = Alignment.BottomCenter
    ) {
        if (minimized) {
            Surface(
                Modifier.align(Alignment.BottomEnd).padding(bottom = if (maxWidth < 720.dp) 84.dp else 16.dp)
                    .fillMaxWidth().widthIn(max = 320.dp),
                color = VoicePanel, shape = RoundedCornerShape(22.dp), shadowElevation = 18.dp
            ) {
                Row(Modifier.fillMaxWidth().padding(horizontal = 10.dp, vertical = 7.dp), verticalAlignment = Alignment.CenterVertically) {
                    Icon(Icons.Outlined.GraphicEq, null, tint = VoiceGold, modifier = Modifier.size(25.dp))
                    Spacer(Modifier.width(9.dp))
                    Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(2.dp)) {
                        Text("HTE AI", color = Color.White, fontSize = 12.sp, fontWeight = FontWeight.Bold)
                        Text(if (listening) "On-device listening" else "HTE AI · standby", color = VoiceMuted, fontSize = 9.sp)
                    }
                    IconButton(onClick = { minimized = false }) { Icon(Icons.Outlined.ExpandLess, "Expand HTE AI Voice Assistant", tint = VoiceGold) }
                    IconButton(onClick = { engine.stop(); listening = false; onDismiss() }) { Icon(Icons.Outlined.Close, "Close HTE AI Voice Assistant", tint = VoiceMuted) }
                }
            }
        } else {
            Surface(
                Modifier.align(Alignment.BottomCenter).padding(bottom = if (maxWidth < 720.dp) 84.dp else 16.dp)
                    .widthIn(max = 440.dp).fillMaxWidth(.97f).heightIn(max = maxHeight * .62f),
                color = com.hightechentertainment.app.ui.design.HteColors.Obsidian,
                shape = RoundedCornerShape(22.dp), shadowElevation = 20.dp
            ) {
                Column(
                    Modifier.fillMaxSize().verticalScroll(rememberScrollState()).padding(horizontal = 15.dp, vertical = 11.dp),
                    horizontalAlignment = Alignment.CenterHorizontally,
                    verticalArrangement = Arrangement.spacedBy(9.dp)
                ) {
                    Box(Modifier.width(32.dp).height(4.dp).clip(RoundedCornerShape(50)).background(VoiceMuted.copy(alpha = .5f)))
                    Row(Modifier.fillMaxWidth(), verticalAlignment = Alignment.CenterVertically) {
                        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(3.dp)) {
                            Text("HTE UNIVERSE / OFFLINE VOICE", color = VoiceGold, fontSize = 9.sp, letterSpacing = 1.5.sp, fontWeight = FontWeight.Bold)
                            Text("HTE AI Voice Assistant", color = Color.White, fontSize = 20.sp, fontWeight = FontWeight.Bold)
                            Text("Your private, on-device voice companion", color = VoiceMuted, fontSize = 11.sp)
                        }
                        IconButton(onClick = { minimized = true }) { Icon(Icons.Outlined.ExpandMore, "Minimize HTE AI Voice Assistant", tint = Color.White) }
                        IconButton(onClick = { engine.stop(); listening = false; onDismiss() }) { Icon(Icons.Outlined.Close, "End HTE AI Voice Assistant", tint = Color.White) }
                    }
                    Card(modifier = Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFF11161C)), shape = RoundedCornerShape(17.dp)) {
                        Row(Modifier.fillMaxWidth().padding(10.dp), verticalAlignment = Alignment.CenterVertically) {
                            Icon(Icons.Outlined.Shield, null, tint = VoiceGold, modifier = Modifier.size(23.dp))
                            Spacer(Modifier.width(10.dp))
                            Column(Modifier.weight(1f)) {
                                Text("ON-DEVICE SPEECH", color = VoiceGold, fontSize = 9.sp, letterSpacing = 1.3.sp, fontWeight = FontWeight.Bold)
                                Text("Wake phrase detection and speech recognition run locally. The selected Kokoro or lightweight Piper voice also runs locally. Spoken knowledge questions are sent to the approved HTE Assistant service.", color = VoiceMuted, fontSize = 10.sp)
                            }
                            Text(if (listening) "LIVE" else "STANDBY", color = if (listening) Color(0xFF8BCB9B) else VoiceMuted, fontSize = 9.sp, fontWeight = FontWeight.Bold)
                        }
                    }
                    Box(
                        Modifier.fillMaxWidth().height(82.dp).background(
                            Brush.radialGradient(listOf(Color(0xFF3C3220), Color(0xFF18212A), Color(0xFF08090B))),
                            RoundedCornerShape(22.dp)
                        ),
                        contentAlignment = Alignment.Center
                    ) {
                        Box(Modifier.size(76.dp).clip(CircleShape).background(VoiceGold.copy(alpha = .07f)), contentAlignment = Alignment.Center) {
                            Box(Modifier.size(56.dp).clip(CircleShape).background(VoiceGold.copy(alpha = .13f)), contentAlignment = Alignment.Center) {
                                Icon(Icons.Outlined.GraphicEq, null, tint = VoiceGold, modifier = Modifier.size(27.dp))
                            }
                        }
                        Text("HTE AI / LOCAL AUDIO CORE", color = VoiceMuted, fontSize = 8.sp, letterSpacing = 1.8.sp, modifier = Modifier.align(Alignment.BottomCenter).padding(10.dp))
                    }
                    Text(status, color = VoiceGold, fontSize = 12.sp, fontWeight = FontWeight.SemiBold)
                    Text("Start listening, then say “Hey HTE” followed by your request. The microphone stops when you end the session or close this panel.", color = VoiceMuted, fontSize = 11.sp, textAlign = TextAlign.Center)

                    Column(Modifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(5.dp)) {
                        Text("ASSISTANT VOICE", color = VoiceGold, fontSize = 9.sp, letterSpacing = 1.4.sp, fontWeight = FontWeight.Bold)
                        Box {
                            OutlinedButton(onClick = { voiceMenuExpanded = true }, enabled = !listening && !connecting && !downloading, modifier = Modifier.fillMaxWidth()) {
                                Column(Modifier.weight(1f), horizontalAlignment = Alignment.Start) {
                                    Text(VoiceAssistantVoices.resolve(selectedVoiceId).label, color = Color.White, fontSize = 12.sp)
                                    Text(VoiceAssistantVoices.resolve(selectedVoiceId).description, color = VoiceMuted, fontSize = 10.sp)
                                }
                                Icon(Icons.Outlined.ExpandMore, contentDescription = "Choose assistant voice", tint = VoiceGold)
                            }
                            DropdownMenu(expanded = voiceMenuExpanded, onDismissRequest = { voiceMenuExpanded = false }) {
                                VoiceAssistantVoices.all.forEach { choice ->
                                    DropdownMenuItem(
                                        enabled = !activityManager.isLowRamDevice || choice.engine == VoiceAssistantEngine.PIPER_LITE,
                                        text = { Column { Text(choice.label, fontWeight = FontWeight.SemiBold); Text(choice.description, color = VoiceMuted, fontSize = 10.sp) } },
                                        onClick = { selectedVoiceId = choice.id; settingsStore.voiceAssistantVoiceId = choice.id; voiceMenuExpanded = false }
                                    )
                                }
                            }
                        }
                        Text(if (selectedVoice.engine == VoiceAssistantEngine.KOKORO) "Kokoro int8 · about 103 MB · higher-quality English synthesis." else "Piper lightweight · about 21 MB · recommended for Android Go and low-memory phones.", color = VoiceMuted, fontSize = 9.sp)
                    }

                    if (!voiceModelsReady) {
                        Card(modifier = Modifier.fillMaxWidth(), colors = CardDefaults.cardColors(containerColor = Color(0xFF151B22)), shape = RoundedCornerShape(15.dp)) {
                            Column(Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                                Text("OFFLINE VOICE MODELS", color = VoiceGold, fontSize = 9.sp, letterSpacing = 1.3.sp, fontWeight = FontWeight.Bold)
                                Text("Install the English speech-recognition pack and the selected offline male voice once. The model is stored on this device for offline use.", color = VoiceMuted, fontSize = 10.sp)
                                if (progressText.isNotBlank()) Text(progressText, color = Color.White, fontSize = 10.sp)
                                if (downloading) LinearProgressIndicator(Modifier.fillMaxWidth(), color = VoiceGold)
                                Button(
                                    onClick = {
                                        scope.launch {
                                            downloading = true
                                            errorMessage = null
                                            try {
                                                engine.installModels(selectedVoiceId) { value -> scope.launch { progressText = value } }
                                                status = "Offline voice models ready"
                                            } catch (error: Exception) {
                                                errorMessage = error.message ?: "The offline voice models could not be installed."
                                            } finally {
                                                downloading = false
                                            }
                                        }
                                    },
                                    enabled = !downloading && !listening,
                                    modifier = Modifier.fillMaxWidth(),
                                    colors = ButtonDefaults.buttonColors(containerColor = VoiceGold, contentColor = Color.Black),
                                    shape = RoundedCornerShape(13.dp)
                                ) {
                                    Icon(Icons.Outlined.Download, null); Spacer(Modifier.width(7.dp))
                                    Text(if (downloading) "Installing models…" else "Download offline voice models")
                                }
                            }
                        }
                    }

                    if (transcript.isNotBlank()) {
                        Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF151B22)), shape = RoundedCornerShape(15.dp), modifier = Modifier.fillMaxWidth()) {
                            Column(Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text("YOU / VOICE INPUT", color = VoiceMuted, fontSize = 9.sp, letterSpacing = 1.3.sp, fontWeight = FontWeight.Bold)
                                Text(transcript, color = Color.White, fontSize = 13.sp)
                            }
                        }
                    }
                    if (response.isNotBlank()) {
                        Card(colors = CardDefaults.cardColors(containerColor = Color(0xFF211D16)), shape = RoundedCornerShape(15.dp), modifier = Modifier.fillMaxWidth()) {
                            Column(Modifier.fillMaxWidth().padding(12.dp), verticalArrangement = Arrangement.spacedBy(4.dp)) {
                                Text("HTE AI / RESPONSE", color = VoiceGold, fontSize = 9.sp, letterSpacing = 1.3.sp, fontWeight = FontWeight.Bold)
                                Text(response, color = Color.White, fontSize = 13.sp)
                            }
                        }
                    }
                    errorMessage?.let { Text(it, color = Color(0xFFFFA8A8), fontSize = 11.sp, textAlign = TextAlign.Center) }
                    if (connecting) LinearProgressIndicator(Modifier.fillMaxWidth(), color = VoiceGold)
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(10.dp)) {
                        if (!listening) {
                            Button(
                                onClick = { startListening() },
                                enabled = !connecting && !downloading && voiceModelsReady,
                                modifier = Modifier.weight(1f).height(44.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = VoiceGold, contentColor = Color.Black),
                                shape = RoundedCornerShape(14.dp)
                            ) {
                                Icon(Icons.Outlined.Mic, null); Spacer(Modifier.width(7.dp))
                                Text(if (connecting) "Starting…" else "Start listening")
                            }
                        } else {
                            Button(
                                onClick = { engine.stop(); listening = false; status = "HTE AI is on standby" },
                                modifier = Modifier.weight(1f).height(44.dp),
                                colors = ButtonDefaults.buttonColors(containerColor = Color(0xFF8E3434), contentColor = Color.White),
                                shape = RoundedCornerShape(14.dp)
                            ) {
                                Icon(Icons.Outlined.Stop, null); Spacer(Modifier.width(7.dp)); Text("Stop listening")
                            }
                        }
                    }
                    Text("QUICK LAUNCH", color = VoiceGold, fontSize = 9.sp, letterSpacing = 1.4.sp, fontWeight = FontWeight.Bold, modifier = Modifier.fillMaxWidth())
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(onClick = { currentOnSearch("Zambian"); minimized = true }, modifier = Modifier.weight(1f), shape = RoundedCornerShape(12.dp)) {
                            Icon(Icons.Outlined.Search, null); Spacer(Modifier.width(4.dp)); Text("Zambian music", fontSize = 10.sp)
                        }
                        OutlinedButton(onClick = { currentOnNavigate("DISCOVER"); minimized = true }, modifier = Modifier.weight(1f), shape = RoundedCornerShape(12.dp)) {
                            Icon(Icons.Outlined.Explore, null); Spacer(Modifier.width(4.dp)); Text("Discover", fontSize = 10.sp)
                        }
                    }
                    Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.spacedBy(8.dp)) {
                        OutlinedButton(onClick = { currentOnNavigate("LIBRARY"); minimized = true }, modifier = Modifier.weight(1f), shape = RoundedCornerShape(12.dp)) {
                            Icon(Icons.Outlined.LibraryMusic, null); Spacer(Modifier.width(4.dp)); Text("My library", fontSize = 10.sp)
                        }
                        OutlinedButton(onClick = { currentOnNavigate("HOME"); minimized = true }, modifier = Modifier.weight(1f), shape = RoundedCornerShape(12.dp)) {
                            Icon(Icons.Outlined.Home, null); Spacer(Modifier.width(4.dp)); Text("Home", fontSize = 10.sp)
                        }
                    }
                }
            }
        }
    }
}

/** Extracts a command argument while matching the spoken command prefix without case sensitivity. */
private fun String.substringAfterIgnoreCase(delimiter: String): String {
    val index = indexOf(delimiter, ignoreCase = true)
    return if (index < 0) this else substring(index + delimiter.length)
}

private suspend fun routeHteVoiceCommand(
    rawCommand: String,
    tracks: List<TrackDto>,
    favourites: List<TrackDto>,
    videos: List<VideoDto>,
    onPlayFavourites: (List<TrackDto>) -> Unit,
    onPlayTrack: (TrackDto) -> Unit,
    onDownloadTrack: (TrackDto) -> Unit,
    onPlayVideo: (VideoDto) -> Unit,
    onDownloadVideo: (VideoDto) -> Unit,
    onNavigate: (String) -> Unit,
    onSearch: (String) -> Unit,
    onSearchVideos: (String) -> Unit
): String {
    val command = rawCommand.trim()
    val normalized = command.lowercase()
    fun trackFor(query: String): TrackDto? = findVoiceTrack(tracks, query)
    fun videoFor(query: String): VideoDto? = findVoiceVideo(videos, query)

    when {
        normalized in setOf("pause", "pause music") ->
            return if (HtePlaybackController.performAction("pause")) "Music paused." else "There is no active track to pause."
        normalized in setOf("stop", "stop music") ->
            return if (HtePlaybackController.performAction("stop")) "Music stopped." else "There is no active track to stop."
        normalized in setOf("resume", "resume music", "continue", "continue music") ->
            return if (HtePlaybackController.performAction("resume")) "Resuming your music." else "There is no paused track to resume."
        normalized in setOf("next", "next track", "skip") ->
            return if (HtePlaybackController.performAction("next")) "Moving to the next track." else "There is no next track in the current queue."
        normalized in setOf("previous", "previous track", "go back") ->
            return if (HtePlaybackController.performAction("previous")) "Returning to the previous track." else "There is no previous track in the current queue."
        normalized.contains("play favourites") || normalized.contains("play favorites") -> {
            if (favourites.isEmpty()) return "There are no saved favourites in your current library."
            onPlayFavourites(favourites)
            return "Playing your saved favourites."
        }
        normalized in setOf("play music", "start music", "play something") -> {
            val track = tracks.firstOrNull { !it.audioUrl.isNullOrBlank() || !it.sourceUrl.isNullOrBlank() }
                ?: return "There is no playable published track in the current HTE catalogue."
            onPlayTrack(track)
            return voicePlaybackConfirmation(track)
        }
        normalized.startsWith("open ") || normalized.startsWith("go to ") -> {
            val destination = when {
                normalized.endsWith("home") -> "HOME"
                normalized.endsWith("discover") -> "DISCOVER"
                normalized.endsWith("videos") -> "VIDEOS"
                normalized.endsWith("library") || normalized.endsWith("downloads") || normalized.endsWith("favourites") -> "LIBRARY"
                normalized.endsWith("account") || normalized.endsWith("profile") || normalized.endsWith("bookings") -> "ACCOUNT"
                else -> null
            }
            if (destination != null) {
                onNavigate(destination)
                return "Opening " + destination.lowercase() + "."
            }
        }
        normalized.startsWith("search videos ") || normalized.startsWith("search video ") || normalized.startsWith("find video ") -> {
            val query = when {
                normalized.startsWith("search videos ") -> command.substringAfterIgnoreCase("search videos").trim()
                normalized.startsWith("search video ") -> command.substringAfterIgnoreCase("search video").trim()
                else -> command.substringAfterIgnoreCase("find video").trim()
            }
            if (query.isBlank()) return "Tell me the video or artist you want to find."
            onNavigate("VIDEOS"); onSearchVideos(query)
            return "Searching HTE videos for " + query + "."
        }
        normalized.startsWith("search ") || normalized.startsWith("find music ") -> {
            val query = if (normalized.startsWith("search ")) command.substringAfterIgnoreCase("search").trim()
                else command.substringAfterIgnoreCase("find music").trim()
            if (query.isBlank()) return "Tell me the song, artist or genre you want to find."
            onSearch(query)
            return "Searching the HTE music catalogue for " + query + "."
        }
        normalized.startsWith("play video ") -> {
            val query = command.substringAfterIgnoreCase("play video").trim()
            val video = videoFor(query) ?: return "I could not find a published HTE video matching " + query + "."
            onPlayVideo(video)
            return "Opening " + video.title + " in the HTE video player."
        }
        normalized.startsWith("download video ") -> {
            val query = command.substringAfterIgnoreCase("download video").trim()
            val video = videoFor(query) ?: return "I could not find a published HTE video matching " + query + "."
            if (video.downloadUrl.isNullOrBlank()) return "An original downloadable video file is not available for that item."
            onDownloadVideo(video)
            return "Sent the original video download request for " + video.title + ". Check Library for its progress."
        }
        normalized.startsWith("download ") -> {
            val query = command.substringAfterIgnoreCase("download").trim()
            val track = trackFor(query) ?: return "I could not find a published HTE track matching " + query + "."
            if (!track.downloadAllowed || track.rightsStatus !in setOf("owned_or_licensed", "legacy_existing") ||
                track.sourcePlatform.lowercase() in setOf("spotify", "youtube", "external") || !track.sourceUrl.isNullOrBlank()
            ) return "That track is not eligible for an HTE-hosted download. Spotify and YouTube items stay on their original platforms."
            onDownloadTrack(track)
            return if (track.brandedAudioUrl.isNullOrBlank() || track.downloadBrandingStatus != "ready") {
                "Opened the HTE-branded download page for " + track.title + ". Complete the download in your browser; it is not saved to the in-app Library yet."
            } else {
                "Sent the approved HTE download for " + track.title + " to the in-app Download Manager. Check Library for progress."
            }
        }
        normalized.startsWith("play ") -> {
            val query = command.substringAfterIgnoreCase("play").trim()
            val track = trackFor(query) ?: return "I could not find a playable published HTE track matching " + query + "."
            onPlayTrack(track)
            return voicePlaybackConfirmation(track)
        }
    }

    SupabaseClientProvider.client.auth.currentUserOrNull()
        ?: return "Sign in to HTE Universe to ask the HTE knowledge assistant."
    val result = SupabaseClientProvider.client.functions.invoke(
        function = "hte-assistant",
        body = buildJsonObject { put("message", command) }
    )
    val payload = assistantJson.decodeFromString<HteAssistantResponse>(result.bodyAsText())
    return payload.answer?.takeIf { it.isNotBlank() }
        ?: payload.error?.takeIf { it.isNotBlank() }
        ?: "The approved HTE knowledge files do not contain an answer to that question."
}

private fun findVoiceTrack(tracks: List<TrackDto>, query: String): TrackDto? {
    val term = query.trim()
    if (term.isBlank()) return null
    return tracks.firstOrNull { it.title.equals(term, ignoreCase = true) }
        ?: tracks.firstOrNull { it.title.contains(term, ignoreCase = true) || it.artist.contains(term, ignoreCase = true) || it.genre.orEmpty().contains(term, ignoreCase = true) }
}

private fun voicePlaybackConfirmation(track: TrackDto): String = when (track.sourcePlatform.lowercase()) {
    "spotify" -> "Opened the official Spotify player for " + track.title + " by " + track.artist + ". Spotify controls playback access."
    "youtube" -> "Opened the official music link for " + track.title + " by " + track.artist + "."
    else -> "Sent " + track.title + " by " + track.artist + " to the HTE audio player."
}

private fun findVoiceVideo(videos: List<VideoDto>, query: String): VideoDto? {
    val term = query.trim()
    if (term.isBlank()) return null
    return videos.firstOrNull { it.title.equals(term, ignoreCase = true) }
        ?: videos.firstOrNull { it.title.contains(term, ignoreCase = true) || it.artist.orEmpty().contains(term, ignoreCase = true) || it.description.orEmpty().contains(term, ignoreCase = true) }
}
