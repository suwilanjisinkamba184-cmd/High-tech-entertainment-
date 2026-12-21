# HTE Universe — Release Acceptance Matrix (7 December 2026)

This matrix separates source/CI evidence from checks that require a physical Android device or an authenticated backend account. A passing CI run is not physical-device acceptance.

The compact-layout widget coverage includes 320×568 phones and 2× text scaling. The home hero uses text-scale-aware sizing and a wrapping eyebrow label. Eligible Flutter catalogue downloads hand off to the existing first-party HTE secure-delivery page; browser-delivered files remain separate from app-managed DownloadManager records. Native OfflineDownloadManager metadata was changed to retain stable media IDs rather than signed temporary URLs, while older metadata remains readable. Supabase project identity, schema, RLS policies, credentials and trusted delivery functions are not changed.

## Protected invariants

- Application ID remains `com.hightechentertainment.app`.
- Existing release signing configuration and certificate identity must remain unchanged.
- Supabase project identity, schema, RLS policies, credentials and secrets must not be changed for this work.
- Flutter is the only user-facing Android application UI. Compose screens, dependencies and launcher activities are removed. Kotlin remains for Android platform services and embedded Media3 surfaces.
- Physical-device acceptance and production-signed upgrade verification remain separate release gates; changing the launcher does not mark them passed.
- Media3 handles HTE-owned audio and HTE-hosted video. YouTube-backed Music and Videos use the official embedded YouTube IFrame player inside Flutter; provider pages are never extracted into raw audio. YouTube IFrame playback is not promised as background audio.
- HTE Sonic Engine remains opt-in and disabled by default until device acceptance passes.
- Keep the official HTE logo artwork; only safe-zone insetting is allowed, not a redraw.

## Prior automated evidence (historical PR head 920d37b)

The following GitHub Actions workflows passed on an earlier PR head. They are historical evidence only and do not validate the newer offline-library and secure-download changes. Re-run all required checks on the latest PR head before merge:

- Android/Flutter validation workflow, including API 34, API 35 and API 36 emulator instrumentation, Flutter analysis/tests/AAR generation, Android lint and unsigned R8 validation.
- HTE Sonic native C++ DSP tests.
- CodeQL security analysis.
- Website validation workflow. The PR includes limited website build/import configuration changes under website/ (Astro source alias and TypeScript path mapping). These must be validated as GitHub Pages build changes; no SEO content, sitemap policy, hosting provider or deployment destination is intended to change.

These are CI results, not proof of playback on a retail handset. The Android debug test APK is not signed with the production release key and must not be installed as an update over the existing production app. Do not publish build 55 or merge this draft as a production release.

## Current evidence and gaps

| Area | Source/CI evidence | Acceptance status |
|---|---|---|
| Responsive Flutter shell | Widget coverage includes compact 320×568, standard phone and wide layouts, plus 2× text scaling and scrolling. | Automated checks pass; physical layout and touch testing remain. |
| Expanded player | Uses viewport-aware artwork sizing and a vertical scroll view. | Source reviewed; compact-device interaction still required. |
| Flutter settings/profile parity | Flutter Account owns profile, settings, offline-download maintenance, signed-update checks/download/install, temporary cache actions and diagnostics. Preferences use the existing `AppSettingsStore`; Android permissions and secure package installation stay native. | Revalidate on this change and test persisted preferences, notification permission and update installation on a physical device. |
| Founder Studio | Flutter owner route exposes Overview, Music, Videos, Artists, Releases, Bookings, Inbox, Analytics, AI Ad Studio, Marketing and Download Branding. Flutter supports streamed draft uploads, metadata edits, confirmed deletion with managed-storage cleanup, publication controls, booking statuses, ad generation, campaign drafts and audio-ident uploads. Repository owner checks and Supabase RLS remain in force. | Fresh Android/Flutter CI and authenticated owner/non-owner account acceptance are required on this change; physical-device acceptance remains. |
| YouTube and HTE video | YouTube-backed Music entries and Videos open the official embedded YouTube IFrame player inside HTE Universe. HTE-hosted direct video uses the native Media3 surface. HTE audio pauses before opening the provider player/video. No YouTube audio extraction or provider downloads are permitted. | URL-policy and player-surface tests exist; installed-app, browser fallback, actual rendering and return flow need device verification. |
| Spotify | Canonical Spotify track URLs are validated and handed to Spotify/browser; Spotify pages are not passed to Media3 as raw audio. | Source and URL-policy coverage present; installed-app and browser-fallback paths need device verification. |
| Offline library | Flutter Library exposes app-managed Android DownloadManager records, progress, retry, removal and completed offline audio playback without requiring sign-in. For eligible tracks, Flutter requests a short-lived URL from the rights-checking HTE download Edge Function and enqueues it directly into DownloadManager; the app persists the stable media ID, not the signed URL. The normal catalogue path stays inside HTE Universe and progress appears in Library. Video downloads remain disabled. | Source and Flutter/native regression coverage added. Production audit on 21 Dec 2026 found 934 published tracks and **zero currently download-eligible tracks** (all published rows have downloads disabled/not branding-ready). Keep this fail-closed. Physical-device acceptance needs a founder-approved HTE-owned direct-audio fixture with completed branding, then verify progress, offline playback, retry, removal and process restart. |
| HTE Sonic Engine | C++ DSP unit tests and Android JNI instrumentation coverage are included. Host-side native DSP workflow passed; engine remains opt-in with native-unavailable fallback. | Host-side DSP tests passed; physical-device audio quality, latency, CPU, memory and battery acceptance remain. |
| Launcher icon | Adaptive icon references the existing logo and an inset foreground asset. | Asset wiring reviewed; OEM mask appearance not device-verified. |

## Physical-device matrix

Run the same test set on the available target devices: Infinix Smart 10, Infinix Hot 60i and iQOO F5. Include the older Android Go handset only if it remains in the supported device set. Record exact model, Android version, app build, ABI, date and operator for each run.

### Compact UI and scrolling
- Check 320dp-wide and 360dp-wide viewports, portrait and landscape.
- Check system font/display scaling at 1.0×, 1.3× and 2.0×.
- Visit Home, Discover, Videos, Library, Account and every settings/profile/Founder Studio surface.
- Scroll each long page to its beginning and end; confirm no clipped controls, inaccessible bottom actions, horizontal overflow or content hidden behind mini-player/navigation/system bars.
- Expand Now Playing, scroll it, open/close the queue, and verify the mini-player remains reachable.

### Settings, profile and Founder Studio
- Verify profile details, sign-in state, sign-out and session restoration.
- Verify each settings value persists after force-stop/relaunch and does not reset unrelated settings.
- Verify notifications permission handling on Android 13+.
- Verify Founder Studio modules with an authorized role and confirm unauthorized accounts are denied by backend RLS. Never weaken RLS or use service-role credentials in the client.

### Provider playback
- YouTube: test a valid embeddable public video from both a Music track card and the Videos section. Verify the official IFrame loads inside HTE, controls work, Back returns to the catalogue, and unavailable/private/region-restricted or embedding-disabled videos show a safe unavailable state. Confirm no external app/browser handoff and do not expect background audio.
- Spotify: test a valid track link with Spotify installed and unavailable; verify app handoff/browser fallback and return to HTE. Confirm Spotify URLs never enter the Media3 direct-audio queue.
- HTE direct audio/video: verify Media3 playback, background controls, pause/resume, seek, queue navigation and interruption recovery.

### Offline library
- Download only catalogue items whose server-side rights/branding checks authorize delivery.
- Confirm progress and completion state, close/relaunch the app, enable airplane mode, and play the downloaded item from local storage.
- Verify cancel, remove, duplicate request, insufficient storage, interrupted download and retry behavior.
- Confirm no signed temporary download URL is persisted as a long-term local file reference.

### Sonic Engine performance
For each device, compare the same 10-minute audio sample and output route with Sonic OFF and ON. Repeat at least three times after a cool start. Record:
- Added audio pipeline latency (target: no more than 20 ms over the Media3 baseline).
- Median and peak app CPU use (target: no more than 10 percentage points of one logical core above baseline).
- App memory/PSS delta (target: no more than 20 MB above baseline).
- Battery delta over a controlled 30-minute playback interval (target: no more than 5 percentage points above baseline; note battery percentage granularity).
- Dropouts, underruns, crackles, clipping, channel imbalance, thermal throttling and playback interruptions.
- EQ bypass, mono/stereo input, sample-rate changes, Bluetooth/wired route changes, pause/resume and fallback when native processing is unavailable.
- Keep Sonic disabled by default until all supported device classes pass.

### Launcher icon
- Inspect launcher home screen, app drawer, recent-apps/task switcher, Settings > Apps and notification shade where the icon appears.
- Verify round, squircle and OEM-specific masks do not clip the HTE mark; check monochrome/themed icon where supported.
- Confirm the artwork remains the official HTE logo and the dark background is preserved.

## Completion rule

A gate is complete only when its automated tests pass and corresponding manual evidence is attached (screenshots/video for visual checks, logs/measurements for performance). Mark device-only checks as **NOT RUN** until evidence exists. Do not publish a production APK or switch the production launcher based solely on host CI.
