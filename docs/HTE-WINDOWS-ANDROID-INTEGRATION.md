# HTE Universe — Windows and Android integration status

## Target platforms

The first cross-platform release target is **Android and Windows desktop**. Both clients use the shared Flutter application shell, Supabase account/catalogue layer, and common feature/domain models.

- Android package identity must remain `com.hightechentertainment.app`.
- Windows is a native Flutter desktop build, not a WebView wrapper.
- The existing Kotlin/Jetpack Compose Android application remains the production baseline while the Flutter Android host is validated.
- Existing Supabase project, schema, Storage buckets, Edge Functions, accounts, RLS policies, and published catalogue remain unchanged.
- Existing Android signing certificate and credentials must be preserved. Validation builds are debug-only and are not distributed.

## Build validation added

The `.github/workflows/hte-windows-android-validation.yml` workflow generates the platform runner in CI and performs:

| Platform | Validation |
|---|---|
| Android | Flutter analysis, widget tests, debug APK compilation |
| Windows | Flutter analysis, widget tests, Windows desktop release compilation |

The workflow deliberately does not sign APKs, upload build artifacts, create GitHub Releases, publish downloads, or deploy the website.

## Integration still required before either platform is called production-ready

A successful compile proves that the Flutter shell builds for the target; it does not prove the application is feature-complete.

1. **Android native media bridge:** connect the shared Flutter playback/download interfaces to the existing Kotlin Media3 playback service, MediaSession, DownloadManager/offline resolver, audio focus, notification controls, and lifecycle handling. Keep all privileged/native behavior in Kotlin.
2. **Windows media adapter:** implement and test Windows audio/video playback, queue, seek, media keys, window lifecycle, download progress, local file access, and offline playback using supported Windows APIs/plugins.
3. **Authentication:** validate email/password, Google OAuth redirect/callback, session restoration, expiry, sign-out, and error recovery independently on Android and Windows.
4. **Catalogue:** verify published-only tracks/videos/releases/artists, pagination, artwork fallback, retry and empty states against the existing Supabase project.
5. **Video providers:** use the official YouTube player/embed route and explicit external fallback; use official Spotify embed/app handoff rather than treating Spotify pages as media files.
6. **Member and Founder workflows:** validate account/profile, favourites, playlists, bookings, and server-authorized Founder Studio operations. UI visibility is not authorization; existing RLS/server checks remain authoritative.
7. **Acceptance:** automated tests plus manual Android-device and Windows-desktop checks for playback, focus/interruption, background/resume, fullscreen, keyboard/mouse, accessibility, poor networks, and process restart.

## Release gate

Do not replace the installed Android app or distribute a new APK until the Flutter Android host has been verified to retain the existing application ID and signing identity, and the required feature acceptance tests pass. Windows must likewise pass functional media/auth acceptance, not only compilation. No production Supabase migration or destructive data operation is part of this integration.

## Repository audit findings — 1 December 2026

The current PRs establish foundations and validation, but do not yet form one integrated application:

- PR #174's Flutter media ports are interface contracts only. No concrete Android or Windows audio/video/download adapter is included in that PR. The Flutter catalogue list tiles currently display track/video metadata but do not invoke playback.
- The native Android host in PR #173 still uses a Kotlin `ComponentActivity` with Jetpack Compose. Its Gradle module does not embed Flutter, and no Flutter-to-Kotlin platform-channel bridge is present. PR #173 and PR #174 remain separate branches.
- The Flutter package currently has no committed `windows/` runner directory. The validation workflow generates a temporary runner on CI; this proves only that the Flutter source can be compiled by a generated runner, not that a distributable Windows app is packaged.
- Flutter Google OAuth currently selects the Android `com.hightechentertainment.app://auth-callback` URI for every non-web platform. Windows needs its own registered protocol/callback and an approved Supabase redirect URL before OAuth can be accepted there.
- Flutter tests cover model parsing, URL policy, and basic phone/wide shell navigation. They do not exercise live Supabase login/session restoration, audio/video playback, fullscreen, downloads/offline behavior, AI voice, or Founder Studio.
- Native Android emulator tests demonstrate local WAV playback continuing after the Activity enters the background and local MP4 first-frame rendering. They do not demonstrate remote catalogue streaming, remote YouTube playback, fullscreen/rotation, completed download integrity/offline playback, live ElevenLabs conversation, or physical-device behavior.

These are implementation and acceptance gaps, not reasons to alter production data or signing. Keep the PR draft until each required platform feature has a concrete adapter and a passing automated or real integration test.
