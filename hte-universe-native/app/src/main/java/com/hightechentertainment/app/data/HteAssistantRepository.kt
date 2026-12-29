package com.hightechentertainment.app.data

import io.github.jan.supabase.auth.auth
import io.github.jan.supabase.functions.functions
import io.ktor.client.statement.bodyAsText
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.decodeFromString
import kotlinx.serialization.json.Json
import kotlinx.serialization.json.buildJsonObject
import kotlinx.serialization.json.put

@Serializable
data class HteAssistantReply(
    val answer: String,
    val sources: List<String> = emptyList()
)

@Serializable
private data class HteAssistantError(
    val error: String? = null
)

/**
 * Authenticated client for the HTE-owned AI gateway.
 *
 * No model key, vector-store ID, or external provider credential is stored in the APK.
 * The Supabase session is attached by the existing Supabase client.
 */
class HteAssistantRepository {
    private val json = Json { ignoreUnknownKeys = true }

    suspend fun ask(message: String): HteAssistantReply {
        val normalized = message.trim()
        require(normalized.isNotEmpty()) { "Enter a message for HTE Assistant." }
        require(normalized.length <= 2_000) { "Keep your message under 2,000 characters." }

        val user = SupabaseClientProvider.client.auth.currentUserOrNull()
            ?: throw IllegalStateException("Sign in to use HTE Assistant.")

        val response = SupabaseClientProvider.client.functions.invoke(
            function = "hte-assistant",
            body = buildJsonObject { put("message", normalized) }
        )
        val raw = response.bodyAsText()
        if (response.status.value !in 200..299) {
            val error = runCatching { json.decodeFromString<HteAssistantError>(raw).error }.getOrNull()
            throw IllegalStateException(error ?: "HTE Assistant is temporarily unavailable. Please try again.")
        }

        val reply = runCatching { json.decodeFromString<HteAssistantReply>(raw) }
            .getOrElse {
                throw IllegalStateException("HTE Assistant returned an unreadable response.")
            }
        if (reply.answer.isBlank()) {
            throw IllegalStateException("HTE Assistant did not return an answer.")
        }
        // Touch the authenticated user to make the session requirement explicit and
        // avoid accidentally treating a public/anonymous function response as a chat.
        check(user.id.isNotBlank()) { "Your HTE sign-in session is invalid. Sign in again." }
        return reply
    }
}
