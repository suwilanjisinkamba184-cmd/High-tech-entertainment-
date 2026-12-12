package com.hightechentertainment.app

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.items
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.material.icons.Icons
import androidx.compose.material.icons.outlined.Close
import androidx.compose.material.icons.outlined.Send
import androidx.compose.material.icons.outlined.Shield
import androidx.compose.material3.Button
import androidx.compose.material3.ButtonDefaults
import androidx.compose.material3.CircularProgressIndicator
import androidx.compose.material3.Icon
import androidx.compose.material3.IconButton
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Surface
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateListOf
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import androidx.compose.ui.window.Dialog
import androidx.compose.ui.window.DialogProperties
import com.hightechentertainment.app.data.HteAssistantRepository
import com.hightechentertainment.app.data.TrackDto
import com.hightechentertainment.app.data.VideoDto
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.launch

private data class HteChatMessage(
    val id: Long,
    val text: String,
    val fromAssistant: Boolean,
    val sources: List<String> = emptyList()
)

@Composable
fun HteAssistantDialog(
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
    val gold = com.hightechentertainment.app.ui.design.HteColors.Gold
    val muted = com.hightechentertainment.app.ui.design.HteColors.Muted
    val repository = remember { HteAssistantRepository() }
    val scope = rememberCoroutineScope()
    val listState = rememberLazyListState()
    val messages = remember {
        mutableStateListOf(
            HteChatMessage(
                id = 0L,
                text = "Hello. I’m HTE Assistant. I can answer using approved HTE information and help control your HTE Universe catalogue. I won’t search unrelated websites or invent information.",
                fromAssistant = true
            )
        )
    }
    var draft by remember { mutableStateOf("") }
    var sending by remember { mutableStateOf(false) }
    var nextId by remember { mutableStateOf(1L) }

    fun addAssistantMessage(text: String, sources: List<String> = emptyList()) {
        messages.add(HteChatMessage(nextId++, text, fromAssistant = true, sources = sources))
    }

    fun handleLocalCommand(raw: String): String? {
        val command = raw.trim()
        val normalized = command.lowercase()
        when {
            normalized in setOf("play my favourites", "play favourites", "play my favorites", "play favorites") -> {
                if (favouriteTracks.isEmpty()) return "Your HTE favourites list is empty."
                onPlayFavourites(favouriteTracks)
                return "Playing your HTE favourites."
            }
            normalized in setOf("open home", "go home", "show home") -> {
                onNavigate("HOME")
                return "Opening Home."
            }
            normalized in setOf("open discover", "go to discover", "show discover") -> {
                onNavigate("DISCOVER")
                return "Opening Discover."
            }
            normalized in setOf("open videos", "show videos", "go to videos") -> {
                onNavigate("VIDEOS")
                return "Opening Videos."
            }
            normalized in setOf("open library", "show my library", "go to library") -> {
                onNavigate("LIBRARY")
                return "Opening your Library."
            }
            normalized in setOf("open account", "show account", "go to account") -> {
                onNavigate("ACCOUNT")
                return "Opening Account."
            }
            normalized.startsWith("search videos for ") || normalized.startsWith("find videos ") -> {
                val query = if (normalized.startsWith("search videos for ")) command.substring(18).trim() else command.substring(12).trim()
                if (query.isBlank()) return "Tell me which HTE videos to search for."
                onSearchVideos(query)
                onNavigate("VIDEOS")
                return "Searching HTE videos for “$query”."
            }
            normalized.startsWith("search ") || normalized.startsWith("find music ") || normalized.startsWith("find artist ") || normalized.startsWith("look for ") -> {
                val query = when {
                    normalized.startsWith("find music ") -> command.substring(11)
                    normalized.startsWith("find artist ") -> command.substring(12)
                    normalized.startsWith("look for ") -> command.substring(9)
                    else -> command.substring(7)
                }.trim()
                if (query.isBlank()) return "Tell me what to search for in HTE Universe."
                onSearch(query)
                onNavigate("DISCOVER")
                return "Searching the HTE catalogue for “$query”."
            }
            normalized.startsWith("play video ") || normalized.startsWith("watch ") -> {
                val query = if (normalized.startsWith("play video ")) command.substring(11).trim() else command.substring(6).trim()
                val video = videos.firstOrNull { it.title.equals(query, true) }
                    ?: videos.firstOrNull { it.title.contains(query, true) }
                if (video == null) return "I couldn't find “$query” in the currently loaded HTE video catalogue."
                onPlayVideo(video)
                return "Opening “${video.title}”."
            }
            normalized.startsWith("download video ") -> {
                val query = command.substring(15).trim()
                val video = videos.firstOrNull { it.title.equals(query, true) }
                    ?: videos.firstOrNull { it.title.contains(query, true) }
                if (video == null) return "I couldn't find “$query” in the currently loaded HTE video catalogue."
                onDownloadVideo(video)
                return "I sent “${video.title}” to the app's existing download and rights checks."
            }
            normalized.startsWith("download ") -> {
                val query = command.substring(9).trim()
                val track = findHteTrack(tracks, query)
                    ?: return "I couldn't find “$query” in the currently loaded HTE music catalogue."
                onDownloadTrack(track)
                return "I sent “${track.title}” to the app's existing download and rights checks."
            }
            normalized.startsWith("play ") -> {
                val query = command.substring(5).trim()
                val track = findHteTrack(tracks, query)
                    ?: return "I couldn't find “$query” in the currently loaded HTE music catalogue."
                onPlayTrack(track)
                return "Playing “${track.title}” by ${track.artist}."
            }
        }
        return null
    }

    fun sendMessage() {
        val question = draft.trim()
        if (question.isEmpty() || sending) return
        messages.add(HteChatMessage(nextId++, question, fromAssistant = false))
        draft = ""

        val localAction = handleLocalCommand(question)
        if (localAction != null) {
            addAssistantMessage(localAction)
            return
        }

        sending = true
        scope.launch {
            try {
                val reply = repository.ask(question)
                addAssistantMessage(reply.answer, reply.sources)
            } catch (cancelled: CancellationException) {
                throw cancelled
            } catch (error: Throwable) {
                addAssistantMessage(
                    error.message ?: "HTE Assistant is temporarily unavailable. Please try again."
                )
            } finally {
                sending = false
            }
        }
    }

    LaunchedEffect(messages.size, sending) {
        if (messages.isNotEmpty()) listState.animateScrollToItem(messages.lastIndex)
    }

    Dialog(
        onDismissRequest = onDismiss,
        properties = DialogProperties(usePlatformDefaultWidth = false)
    ) {
        Surface(
            modifier = Modifier.fillMaxSize().padding(10.dp),
            color = Color(0xFF08090B),
            shape = RoundedCornerShape(24.dp)
        ) {
            Column(
                modifier = Modifier.fillMaxSize().padding(16.dp),
                verticalArrangement = Arrangement.spacedBy(10.dp)
            ) {
                Row(verticalAlignment = Alignment.CenterVertically) {
                    Column(modifier = Modifier.weight(1f)) {
                        Text(
                            "HTE UNIVERSE / OFFICIAL ASSISTANT",
                            color = gold,
                            fontSize = 9.sp,
                            letterSpacing = 1.4.sp,
                            fontWeight = FontWeight.Bold
                        )
                        Text("HTE Assistant", color = Color.White, fontSize = 23.sp, fontWeight = FontWeight.Bold)
                    }
                    IconButton(onClick = onDismiss) {
                        Icon(Icons.Outlined.Close, contentDescription = "Close HTE Assistant", tint = Color.White)
                    }
                }

                Surface(color = Color(0xFF151A20), shape = RoundedCornerShape(14.dp)) {
                    Row(
                        modifier = Modifier.fillMaxWidth().padding(11.dp),
                        verticalAlignment = Alignment.CenterVertically
                    ) {
                        Icon(Icons.Outlined.Shield, contentDescription = null, tint = gold, modifier = Modifier.size(22.dp))
                        Spacer(Modifier.width(9.dp))
                        Text(
                            "HTE sources only • No general web search • App commands stay on-device",
                            color = muted,
                            fontSize = 10.sp
                        )
                    }
                }

                LazyColumn(
                    modifier = Modifier.weight(1f).fillMaxWidth(),
                    state = listState,
                    verticalArrangement = Arrangement.spacedBy(10.dp)
                ) {
                    items(messages, key = { it.id }) { message ->
                        Column(
                            modifier = Modifier.fillMaxWidth(),
                            horizontalAlignment = if (message.fromAssistant) Alignment.Start else Alignment.End
                        ) {
                            Surface(
                                color = if (message.fromAssistant) Color(0xFF171B21) else Color(0xFF302719),
                                shape = RoundedCornerShape(16.dp)
                            ) {
                                Column(Modifier.fillMaxWidth(.92f).padding(13.dp)) {
                                    Text(
                                        if (message.fromAssistant) "HTE ASSISTANT" else "YOU",
                                        color = if (message.fromAssistant) gold else Color(0xFFE5D7B8),
                                        fontSize = 8.sp,
                                        fontWeight = FontWeight.Bold,
                                        letterSpacing = 1.2.sp
                                    )
                                    Spacer(Modifier.height(5.dp))
                                    Text(message.text, color = Color.White, fontSize = 13.sp, lineHeight = 19.sp)
                                    if (message.sources.isNotEmpty()) {
                                        Spacer(Modifier.height(7.dp))
                                        Text(
                                            "HTE sources: " + message.sources.joinToString(", "),
                                            color = muted,
                                            fontSize = 9.sp
                                        )
                                    }
                                }
                            }
                        }
                    }
                    if (sending) {
                        item {
                            Row(verticalAlignment = Alignment.CenterVertically) {
                                CircularProgressIndicator(modifier = Modifier.size(16.dp), color = gold, strokeWidth = 2.dp)
                                Spacer(Modifier.width(8.dp))
                                Text("Checking approved HTE information…", color = muted, fontSize = 11.sp)
                            }
                        }
                    }
                }

                OutlinedTextField(
                    value = draft,
                    onValueChange = { if (it.length <= 2_000) draft = it },
                    modifier = Modifier.fillMaxWidth(),
                    enabled = !sending,
                    placeholder = { Text("Ask about HTE Universe or enter an app command…", color = muted) },
                    shape = RoundedCornerShape(16.dp),
                    maxLines = 4
                )
                Button(
                    onClick = ::sendMessage,
                    enabled = draft.isNotBlank() && !sending,
                    modifier = Modifier.fillMaxWidth().height(48.dp),
                    colors = ButtonDefaults.buttonColors(containerColor = gold, contentColor = Color.Black),
                    shape = RoundedCornerShape(14.dp)
                ) {
                    Icon(Icons.Outlined.Send, contentDescription = null)
                    Spacer(Modifier.width(8.dp))
                    Text("Send to HTE Assistant", fontWeight = FontWeight.Bold)
                }
                Text(
                    "Text chat UI is integrated. The live gateway still needs its server key and approved HTE knowledge base; voice features are a later milestone.",
                    color = muted,
                    fontSize = 9.sp,
                    textAlign = TextAlign.Center,
                    modifier = Modifier.fillMaxWidth()
                )
            }
        }
    }
}

private fun findHteTrack(tracks: List<TrackDto>, query: String): TrackDto? {
    val term = query.trim()
    if (term.isBlank()) return null
    return tracks.firstOrNull { it.title.equals(term, ignoreCase = true) }
        ?: tracks.firstOrNull {
            it.title.contains(term, ignoreCase = true) ||
                it.artist.contains(term, ignoreCase = true) ||
                it.genre.orEmpty().contains(term, ignoreCase = true)
        }
}
