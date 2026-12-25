# HTE Universe — Deep Application Audit
**Audit date:** 17 November 2026  
**Audited baseline:** `main` at `d0e6a457056ef128b977b2a30ac22d9052def3e2` (production build 48, version 4.1.2). The fixes are prepared for build code 49 while retaining marketing version 4.1.2.

## Executive summary

The native Android app is a Kotlin/Jetpack Compose application using Media3 for playback and Supabase Kotlin for authentication and data. Build 48's production workflow completed successfully: unit tests, debug/release lint, production signing, package/version/signer verification, certificate continuity, publication and public asset verification all passed.

A successful build does not establish real-device correctness. No physical-device test was performed during this audit. The current workflow runs JVM unit tests and lint; it does not run an Android emulator/device instrumentation suite.

## Recording-led UI and launch-screen corrections

The supplied 66-second screen recording clarified the splash defect: the clean animated H/T/E lettering and gold orbital ring are the intended composition. The later black-backed 1024px HTE logo PNG overlays and obscures that animation. The Android change therefore removes the PNG overlay and restores the original staggered H/T/E monogram reveal and ring choreography. It does not remove the ring, letters, stars, tagline, progress indicator, or 15-second intro.

The Home, Videos, and Library views also use purple-toned surfaces that conflict with the black/gold/silver HTE brand. Their surface and divider tokens, plus the shared Material theme surface/secondary/tertiary tokens, have been moved to neutral obsidian/charcoal, metallic gold, and silver. The Settings selected-chip accent is now HTE gold rather than lime. The audio player's default accent now uses HTE gold.

The video surface now displays the catalogue thumbnail while paused or buffering, with a dark readability overlay and centered playback affordance, rather than exposing an empty black canvas when a thumbnail is available. This improves the pre-frame/paused presentation; it does not prove that every stored video URL is playable.

The AndroidX system splash compatibility hand-off remains in place. Startup audio duration is calculated against the 15-second Compose intro with a safe normal-speed fallback. Physical-device verification is still required for timing, visual layering, and media decoding.

## Source fixes included in this audit branch

1. **Catalogue refresh concurrency:** startup, activity resume and periodic refresh triggers could overlap while mutating one shared loading state. The app now keeps one catalogue refresh active at a time.
2. **Video lifecycle:** the in-dialog ExoPlayer could continue playing after the Activity entered the background. The video player now pauses on `ON_STOP`; it remains separately owned from the background music service and is released when its dialog is disposed.
3. **Splash audio compatibility:** the optional 0.937x playback-rate adjustment was inside the same failure boundary as player creation. A device/codec rejecting that adjustment could suppress the entire splash sound. The adjustment is now best-effort, leaving normal-speed playback available.
4. **Voice-session privacy:** the current HTE AI voice path uses local microphone recognition and local speech synthesis. Factual HTE answers use the authenticated HTE knowledge gateway; no hosted voice-session token is part of the approved architecture.

## Verified architecture and controls

- Package: `com.hightechentertainment.app`; audited baseline version 4.1.2, build code 48. The audit patch increments only the Android build code to 49; the public version name remains 4.1.2.
- Production APK signer continuity and runtime certificate pin are checked in CI.
- Supabase client uses PKCE and an encrypted session manager; only the publishable key is embedded in the client.
- Music uses a dedicated Media3 `MediaSessionService`, with the required foreground-service and media-playback permissions declared.
- Video uses Media3 ExoPlayer and a PlayerView in the native Compose dialog, including seek, quality selection, fullscreen, retry and release handling.
- Public catalogue queries are subject to Supabase RLS. All inspected public/private tables reported RLS enabled.
- HTE AI voice capture and synthesis run locally; the authenticated `hte-assistant` Edge Function supplies only approved HTE knowledge responses and is protected by JWT verification.
- Storage buckets include private `ht storage` and public media/artwork buckets. Public buckets are intentional for public media delivery; private content must not be moved into them.
- Live catalogue counts at audit time: 5 artists (5 published), 4 tracks (4 published), 1 release (1 published), 2 videos (2 published). There are currently no draft artist rows in the database.

## Backend audit findings requiring follow-up

### High priority — Auth configuration
Supabase Security Advisor reports **Leaked Password Protection Disabled**. Enable this in Supabase Authentication password security settings. The connected Supabase management tools available for this audit did not expose an auth-configuration update operation, so this setting was not changed automatically.

### Medium priority — Security-definer function search path
Most inspected security-definer functions in the private schema explicitly pin `search_path` to an empty string and schema-qualify their table references. `public.hte_contact_rate_limit()` was the exception: it pinned `search_path` to `public`. The repair branch now adds `20261121204500_hte_contact_rate_limit_search_path.sql`, which pins the trigger to an empty search path and keeps all application table references schema-qualified. This source migration is not yet applied to production.

### Medium priority — Policy overlap
Supabase Performance Advisor reports multiple permissive SELECT policies on `public.hte_download_branding_settings` for authenticated users. This is a policy-overlap/performance warning, not proof of unauthorized access. A semantics-preserving consolidation should retain: public reads of active settings, owner/admin reads of all settings, and owner/admin insert/update/delete. Do not remove the admin policy or broaden public visibility.

### Low priority — Unused indexes
The advisor reports 16 indexes with no observed usage. Do not drop these based only on the current counters: the database is relatively new and some indexes may support infrequent admin, reporting, or foreign-key workloads. Re-evaluate after representative production traffic and query-plan review.

### Migration-source reconciliation
The live project has a much longer migration history than the canonical `supabase/migrations/` directory currently contains (only two files are present there). Additional historical SQL is distributed across `database/changes/` and root-level SQL files. This makes the intended replay order and a clean-room rebuild harder to verify. Reconcile and document the complete migration history before applying further schema changes.

### Draft artist visibility
The Android repository intentionally requests artist rows without an `is_published` filter, but public visibility is governed by RLS. The current artist SELECT policy exposes published rows publicly and allows owner/admin roles to read drafts. The live database currently has zero draft artist rows. Do not weaken RLS just to make draft content public; if draft profiles must be public, define an explicit public-preview/visibility model and test it.

## Future work recommended

1. Add emulator-based instrumentation/smoke tests for launch, navigation, background music, audio focus, video pause/resume, fullscreen rotation, download completion and offline playback.
2. Add an Android 8/API 26 and current Android API device matrix, with a low-memory Go-device profile.
3. Add integration tests for PKCE callback handling, expired sessions, Google Credential Manager, owner-only Founder Studio, and RLS-backed catalogue reads.
4. Test real media formats used by the catalogue (MP3/AAC, MP4/H.264, HLS/DASH) against actual CDN headers, redirects, MIME types and signed URLs.
5. Add performance baselines for cold start, Compose recomposition, scrolling, memory and battery; use measurement before tuning.
6. Reconcile historical Supabase migrations and then fix the policy/search-path findings in a reviewed migration.
7. Enable leaked-password protection and periodically review Auth, Storage and Database advisors.

## Research references

- Android core app quality: https://developer.android.com/docs/quality-guidelines/core-app-quality
- Android 12+ splash-screen migration: https://developer.android.com/develop/ui/views/launch/splash-screen/migrate
- AndroidX SplashScreen API: https://developer.android.com/reference/androidx/core/splashscreen/SplashScreen
- AndroidX Core release notes (SplashScreen 1.2.0): https://developer.android.com/jetpack/androidx/releases/core
- Media3 background playback: https://developer.android.com/media/media3/session/background-playback
- Media3 ExoPlayer lifecycle: https://developer.android.com/media/media3/exoplayer/hello-world
- Compose performance guidance: https://developer.android.com/develop/ui/compose/performance
- Compose best practices: https://developer.android.com/develop/ui/compose/performance/bestpractices
- Supabase function search-path advisor: https://supabase.com/docs/guides/observability/advisors?queryGroups=lint&lint=0011_function_search_path_mutable
- Supabase PKCE flow: https://supabase.com/docs/guides/auth/sessions/pkce-flow
- Supabase Auth security: https://supabase.com/docs/guides/auth/password-security

## Verification status

- Build 48 production workflow: **passed**.
- Current audit branch: **source changes committed; awaiting PR CI; intended production artifact is 4.1.2 build 49**.
- Device-side playback, audio focus, notifications, Google sign-in, video rotation and offline tests: **not verified on physical hardware during this audit**.
- Supabase leaked-password protection: **action required in dashboard**.
- Database policy consolidation and search-path hardening: **not applied; pending migration-source reconciliation**.
