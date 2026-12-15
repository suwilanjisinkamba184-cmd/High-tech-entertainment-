# HTE Universe — UI and Video Engine Deep Audit

> **Historical audit baseline.** The findings below describe the source before the corrective work on PR #239. The current source state is superseded by section 11 and the [master audit](HTE-UNIVERSE-MASTER-AUDIT-AND-RECOVERY-PLAN.md). Do not restore native Jetpack Compose UI or external YouTube/browser playback fallbacks.


**Audit date:** 14 December 2026  
**Integration destination:** PR #239  
**Audited commit before corrective commits:** `2e027613b415eaae93720bdf566d9a8008aa33c2`  
**Production main:** unchanged by this audit and corrective commits.

## Executive finding

The recurring issues are architectural, not isolated playback glitches. The repository currently contains two Android launch surfaces, while Flutter is only partially integrated. The Flutter YouTube adapter explicitly converts a YouTube video into a watch-page URL and invokes the native external-URL handler. The native bridge then launches Android `ACTION_VIEW`. The native video activity accepts only direct HTE-hosted media URLs, so it cannot serve as a YouTube player. There is no YouTube IFrame Player embedded in the Flutter application.

This explains both symptoms: the app leaves HTE Universe for YouTube, and attempting to route a YouTube watch URL through the native Media3 video path would be rejected as an invalid direct video URL.

## 1. Confirmed duplicate UI root cause

### Evidence

- `hte-universe-native/app/src/main/AndroidManifest.xml` declares `.MainActivity` with the `MAIN/LAUNCHER` intent filter.
- The same manifest separately declares `.HteFlutterActivity`.
- `MainActivity.kt` is a full Jetpack Compose application and renders `HteUniverseApp()` / `UniverseShell()`.
- `HteFlutterActivity.kt` hosts Flutter but its class comment explicitly describes Compose as the safe fallback shell until Flutter parity is verified.
- `hte-universe-flutter/lib/src/hte_shell.dart` currently exposes only Home, Discover, Videos, Library and Account. It is not yet the complete feature/navigation parity replacement for the existing Compose application.

### Why previous repairs did not remove the duplicate

The integration work added Flutter hosting and media/auth bridges but retained the Compose launcher and fallback. Therefore both interface implementations remain buildable and the OS still starts Compose through the declared launcher activity. This is a product architecture conflict, not a styling defect.

### Required correction

1. Complete Flutter route parity for account/profile, settings, Founder Studio, assistant, downloads, library, catalogue and all existing supported actions.
2. Move auth callback/deep-link ownership to the Flutter launcher without breaking existing OAuth callback URLs.
3. Change the launcher intent filter to `.HteFlutterActivity` only after parity and navigation tests pass.
4. Remove the launcher intent filter from `.MainActivity`; retain only non-UI native services or remove the Activity when no longer referenced.
5. Remove Compose screens from user-facing routes and remove native Activity handoffs for normal product navigation.
6. Preserve Kotlin for platform services, Media3, permission handling, downloads, secure storage and Flutter platform-view adapters.

**Do not flip the launcher prematurely.** Doing so before Flutter has the missing settings/Founder Studio/assistant routes would hide existing functionality and create another regression.

## 2. Confirmed YouTube playback root cause

### Evidence

- `hte-universe-flutter/lib/src/media/android_media_ports.dart` previously detected a YouTube ID and invoked `openExternalUrl` with `https://www.youtube.com/watch?v=...`.
- `hte-universe-flutter/lib/src/hte_shell.dart` calls this adapter when the user selects a video.
- `HteFlutterMediaBridge.kt` handles `openExternalUrl` by launching an Android `Intent.ACTION_VIEW`.
- The same bridge's `openVideo` path validates the source with `isDirectVideoPlaybackUrl` and starts `HteVideoPlayerActivity`.
- `HteVideoPlayerActivity.kt` is an ExoPlayer surface for direct HTE media, not a YouTube IFrame player.
- Flutter's `pubspec.yaml` has no WebView/YouTube IFrame player dependency, and its video port contract currently only exposes open/close/retry.

### Failure chain

1. Flutter receives a published video record.
2. It extracts the YouTube ID and rebuilds a watch-page URL.
3. The adapter sends that URL to `openExternalUrl`.
4. Android launches the YouTube app/browser.
5. The HTE in-app Media3 video player is bypassed completely.

A YouTube watch URL is not a direct MP4/WebM stream and must not be passed to Media3 as if it were one.

### Required correction

- Implement the official YouTube IFrame Player embedded inside a Flutter-owned video screen, using a maintained Flutter WebView/platform-view integration.
- Use the canonical video ID, not the watch-page URL, as the player input.
- Apply a strict navigation allowlist to the embedded player; block arbitrary page navigation, external intents and untrusted redirects.
- Keep HTE-hosted files on the embedded Media3 PlayerView/PlatformView path.
- Give both providers one Flutter controller contract: ready, playing, paused, buffering, current time, duration, error, retry, fullscreen and lifecycle.
- Distinguish provider errors such as unavailable, private, deleted, region-restricted, age-restricted, embedding-disabled and network failure.
- Never extract YouTube stream URLs, route YouTube playback through Media3, or fall back to an external YouTube/browser link.
- If the official embedded player reports that a video cannot be embedded or played, show a non-playable state and do not redirect.

## 3. Immediate no-redirect containment change

A corrective commit was added to PR #239:

- YouTube entries now fail closed in `HteAndroidVideoPlaybackPort` with `youtube_embedded_player_required`.
- The adapter no longer invokes `openExternalUrl` for YouTube videos.
- Flutter displays an in-app unavailable message rather than handing off to another application.
- A regression test asserts that a YouTube selection does not invoke any native method or external URL handoff.

This is containment, not completion of YouTube playback. The embedded IFrame player still needs to be implemented and tested.

## 4. Video visibility and founder approval

### Existing behavior and risk

- The Flutter catalogue repository filters video records with `is_published = true`.
- The public website catalogue also filters videos by `is_published = true`.
- The `submit-public-video` Edge Function verifies the caller's owner role and requires `rights_confirmed = true`, but it inserts the accepted record with `is_published = true` immediately.
- Therefore the current submission endpoint treats a founder-authorised submission as immediate publication; there is no separate pending moderation state in that flow.
- Other video ingestion/synchronisation paths must be audited to ensure they cannot publish content without the same owner approval gate.

### Required publication model

- Every incoming video must start as pending/unpublished.
- Only the verified founder/authorised admin action may transition it to published.
- Public catalogue queries and static SEO generation must use the same publication gate.
- Unpublished, pending, rejected, deleted, private or otherwise ineligible videos must not be returned to public clients or generated into public pages/sitemaps.
- The approval action must be server-authorised through Supabase role checks/RLS or a verified Edge Function; never trust a client-supplied `is_published` flag.
- Record who approved, when, and the moderation/rights attestation in an auditable way, using the existing schema where possible and an additive migration only if required.

## 5. Downloads and rights boundary

### Current behavior

- The Android bridge explicitly rejects every video download with `video_download_unavailable`.
- Flutter's video model has an optional `downloadUrl`, but no video-level rights/download eligibility fields.
- The shared video migration documents `download_url` as an optional HTE-hosted original file and leaves it NULL for YouTube-only records.
- The current audio download path has a server-side rights check and temporary delivery mechanism; there is no equivalent verified video delivery workflow.

### Required correction

- Implement a video-specific rights record/state: owner-or-licensed confirmation, download permission, approved original-file storage, and any required branded-export readiness.
- Only enable downloads for HTE-hosted originals (or another expressly authorised provider delivery mechanism) after the server verifies rights and founder/admin approval.
- Use a server-side Edge Function to recheck publication and rights at request time and return a short-lived URL. Never trust a public `download_url` supplied by the client.
- Do not download YouTube playback streams or scrape/extract media from the YouTube player. A conversation or informal agreement is not sufficient technical proof of a supported YouTube download API entitlement. If YouTube has issued a specific written/contractual download entitlement, encode that exact approved mechanism server-side after the entitlement and API terms are verified.
- Keep playback permission and download permission as separate controls. A video may be embeddable but not downloadable.

## 6. Website parity issues found

The public Astro video detail page currently includes an explicit "Open original on YouTube" action for YouTube videos and an external source link for unplayable videos. The website React catalogue player also offers "Open original video" / "Open video directly" links on some error states. This conflicts with the no-external-handoff product rule and should be removed from HTE-controlled playback experiences.

The public catalogue query already filters `is_published = true`; the static SEO page builder must apply the same founder-approved status and must not publish unavailable or unapproved records.

## 7. Why the problem keeps returning

1. UI migration was additive: Flutter was introduced without retiring Compose as the launcher.
2. Video playback was split by provider but the YouTube branch was implemented as an external handoff rather than an embedded player.
3. The native video Activity supports direct media only, while the Flutter video port has no embedded-player controller or state model.
4. Publication is represented by a broad boolean and some ingestion flows publish immediately; there is no consistent pending → founder-approved → public state transition.
5. Audio download rights were implemented, but the same server-authoritative model was not extended to video downloads.
6. Website and Android playback paths have different fallback behavior, allowing external links to reappear even when the app is being corrected.
7. Previous CI success validated build/workflow completion but did not prove YouTube IFrame playback, launcher ownership, founder moderation behavior or physical-device lifecycle behavior.

## 8. Acceptance gates

### UI architecture
- Exactly one MAIN/LAUNCHER activity: `HteFlutterActivity`.
- No Compose screen is reachable through normal product navigation.
- Settings, account, Founder Studio, assistant, library, downloads and catalogue are reachable from Flutter.
- OAuth/deep links and notification routes land in Flutter.
- Android back, process recreation, rotation and low-memory behavior pass on API 34/35/36.

### YouTube and HTE video playback
- A known embeddable public YouTube test video plays inside HTE Universe.
- A video with embedding disabled displays a clear unavailable state and never launches YouTube/browser.
- Private/deleted/region/age restricted videos do not play and never redirect.
- HTE-hosted MP4/WebM plays inside the Flutter video screen using Media3.
- Switching videos, retry, buffering, fullscreen, lifecycle, audio focus and rotation pass.
- No app code path sends YouTube URLs to `openExternalUrl` or `HteVideoPlayerActivity`.

### Founder moderation
- New submissions remain pending/unpublished.
- Non-owner/non-authorised users cannot publish.
- Founder approval makes the video visible in app and website.
- Rejection/unpublishing immediately removes the item from public catalogue responses and generated SEO output.
- RLS/Edge Function tests prove public clients cannot bypass approval.

### Downloads
- YouTube playback entries never expose a download button unless a separately verified provider entitlement and approved delivery path exists.
- HTE-owned/licensed video with approved original storage and download rights can request a temporary URL.
- Missing, revoked or rejected rights block the download server-side.
- Signed URLs are not persisted in the app.
- Tests cover unauthorised user, unpublished video, YouTube-only source, missing rights, expired URL and valid HTE-hosted original.

## 9. Work order

1. Complete Flutter route parity and single-launcher migration.
2. Implement the embedded YouTube IFrame Player in Flutter and remove external handoffs.
3. Unify the HTE Media3 embedded video surface and provider-state controller.
4. Add founder moderation state and secure every ingestion path.
5. Add video rights-aware download delivery for eligible HTE originals.
6. Remove external playback fallbacks from the public website.
7. Run Flutter unit/widget tests, Android API 34/35/36 builds, Kotlin tests, security scans and Supabase policy/function tests.
8. Perform physical-device acceptance and same-package signed upgrade validation.

## 10. Protected invariants

- Keep application ID `com.hightechentertainment.app`.
- Preserve production signing identity and existing keystore.
- Preserve Supabase project, existing schema/RLS and secrets; use additive migrations only when necessary.
- Keep Media3 as the HTE-hosted audio/video engine.
- Use the official YouTube embedded player for YouTube content.
- Keep PR #239 as the single integration destination.
- Do not merge, deploy database changes or publish a release until all gates above pass.


---

## 11. Superseding current source state — 15 December 2026

The source findings above are historical and were captured before the current PR #239 corrections. The current integration branch now differs:

- `.HteFlutterActivity` is the sole Android `MAIN/LAUNCHER` activity.
- Legacy native Compose presentation files and Compose UI dependencies are absent. PR validation includes a guard that rejects restored Compose UI APIs, known legacy screens, Compose dependencies or a non-Flutter launcher.
- Flutter owns the user-facing shell and feature routes. Kotlin remains platform services and embedded Media3/voice bridges only.
- YouTube playback is an official IFrame Player embedded in a Flutter-owned WebView route. HTE-hosted video uses a Flutter route with an embedded Media3 PlatformView. No external YouTube/browser handoff is permitted.
- The founder-only `submit-public-video` Edge Function requires explicit rights confirmation and now rejects videos unless YouTube metadata confirms public privacy and `embeddable=true`.
- Provider errors in the Flutter IFrame route are handled in-app; videos that cannot be embedded or played are hidden from the current catalogue session.
- HTE-hosted Founder Studio video uploads require a rights attestation in Flutter and a second fail-closed native repository check before upload. Uploaded videos remain unpublished drafts until approval.
- The native Supabase OAuth callback now matches Flutter and the manifest: `com.hightechentertainment.app://flutter-auth-callback`.
- PR automation runs Flutter format/analyze/tests only. Android AAR/Gradle/emulator/lint and Android Java/Kotlin CodeQL are opt-in after explicit approval.
- Current source still requires successful Flutter validation, separately approved Android validation and physical-device acceptance. No merge, deployment or release is authorized by this historical audit.

**Permanent rule:** Never restore native Jetpack Compose UI. Implement all future user-facing screens and navigation in Flutter.
