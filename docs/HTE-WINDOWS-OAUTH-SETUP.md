# HTE Universe desktop OAuth configuration

The Android Google OAuth callback remains
`com.hightechentertainment.app://auth-callback`.

Windows must not reuse that Android package callback. Configure a Windows
protocol callback explicitly at build time:

```powershell
flutter build windows --release --dart-define=HTE_WINDOWS_AUTH_REDIRECT_URI=hte-universe://auth-callback
```

Before enabling Windows Google sign-in, the desktop host must register the
`hte-universe` URI protocol and the exact callback must be added to the
existing Supabase project's allowed redirect URLs. The Google OAuth provider
must also allow the Supabase authentication callback already used by the
project.

This change intentionally does not modify Supabase settings or production
configuration. Until the Windows protocol registration and Supabase allowlist
are completed, Windows Google sign-in fails with a clear configuration error
instead of redirecting to an Android-only URI.

Do not place a Supabase service-role key in Flutter build arguments. The
publishable/anon client key is the only key permitted in the client.
