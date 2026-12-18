package com.hightechentertainment.app

import com.hightechentertainment.app.data.SupabaseClientProvider
import org.junit.Assert.assertEquals
import org.junit.Test

class AuthRedirectUriTest {
    @Test
    fun flutterOAuthRedirectMatchesNativeSupabaseCallbackConfiguration() {
        assertEquals("com.hightechentertainment.app", SupabaseClientProvider.AUTH_CALLBACK_SCHEME)
        assertEquals("flutter-auth-callback", SupabaseClientProvider.AUTH_CALLBACK_HOST)
        assertEquals(
            "com.hightechentertainment.app://flutter-auth-callback",
            SupabaseClientProvider.AUTH_REDIRECT_URI,
        )
    }
}
