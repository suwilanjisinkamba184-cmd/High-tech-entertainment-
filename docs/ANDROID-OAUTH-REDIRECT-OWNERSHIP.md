# HTE Universe Android OAuth redirect ownership

The native Compose application and the embedded Flutter surface use separate Supabase client instances and must not share a PKCE callback URI.

| Client | Redirect URI | Android activity |
|---|---|---|
| Native Compose | `com.hightechentertainment.app://auth-callback` | `.MainActivity` |
| Embedded Flutter | `com.hightechentertainment.app://flutter-auth-callback` | `.HteFlutterActivity` |

Both redirect URLs must be present in the existing Supabase project's Auth redirect URL allow-list before the corresponding Google OAuth flow is tested. This code change does not alter the production Supabase project or its settings. The Flutter activity uses `singleTask` launch mode so a warm OAuth return is delivered to the existing activity through `onNewIntent` rather than creating a second Flutter engine/session instance.

Do not move the native callback filter to the Flutter activity, and do not forward a Flutter PKCE callback to the native Kotlin Supabase client. Each SDK must receive only the callback for the sign-in flow it initiated.

Acceptance checks:
- Native Compose Google sign-in returns to `.MainActivity` and restores the native session.
- Flutter Google sign-in returns to `.HteFlutterActivity` and restores the Flutter session.
- Cold-start and warm-start callback handling both work.
- No OAuth code, access token, refresh token, or PKCE verifier is written to logs.
