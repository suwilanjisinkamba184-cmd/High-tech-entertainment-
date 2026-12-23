# HTE Universe — Release Acceptance Matrix (updated 23 December 2026)

This matrix replaces the stale 7 December download-flow description. It separates source/CI evidence from checks that require a physical Android device or an approved backend fixture. A passing CI run is not physical-device acceptance.

## Protected invariants

- Application ID remains `com.hightechentertainment.app`; production version currently defined in this branch is 4.3.1 (versionCode 55).
- Existing release signing configuration and certificate identity must remain unchanged.
- Preserve the existing Supabase project identity, schema, RLS policies, credentials, secrets and user data.
- Flutter is the only user-facing Android UI. Kotlin remains for Android platform services and Media3 surfaces; do not restore Compose screens.
- Keep the approved HTE logo artwork unchanged. The current Flutter shell references `assets/brand/hte-universe-official-logo.webp`.
- Approved motto: **Music. Beats. Production. Beyond.**
- Media3 handles HTE-owned audio and HTE-hosted video. YouTube uses its official embedded IFrame player; do not extract provider audio or bypass provider restrictions.
- HTE Sonic remains opt-in and disabled by default until physical-device performance acceptance passes.
- Do not merge, publish, change signing identity or modify production data without the owner's approval.

## Latest verified automated evidence

PR #239 head: `9b0ab019afa91d471e85bc5fa87126048fa4454e`.

- Android/Flutter workflow run `50912839856`: passed on API 34, 35 and 36, including Flutter analysis/tests, Android unit/instrumentation tests and lint.
- HTE Sonic native DSP tests: passed in Debug and Release configurations.
- CodeQL run `50912839820`: Android/Kotlin and JavaScript/TypeScript analyses both passed.
- Website validation and Supabase migration/security checks passed on the same PR head.
- Signed candidate artifact: `hte-universe-4.3.1-build55-signed-production-candidate` (artifact ID `17489973405`). APK SHA-256: `210b81183e4b19c30073d37e12e48093ae7f75115e8b96fa628450fc8750754f`.
- The candidate has not been accepted on a physical device or published. The debug build uses the separate `.dev` applicationId suffix and cannot verify an in-place production upgrade.

## Current app-managed offline download behavior

The current catalogue path no longer sends app-managed downloads to a browser page. Flutter requests a short-lived URL from the HTE `hte-download-delivery` Edge Function, which checks publication, direct-source type, download permission and ownership/licensing flags before staging a temporary object. Flutter then enqueues that URL directly into Android DownloadManager. The app stores the stable media ID, not the temporary signed URL. Library supports progress, retry using a freshly authorised URL, removal and completed offline audio playback by DownloadManager ID. Video downloads remain disabled.

### Safe download acceptance fixture

The live project currently contains 938 tracks, 934 published tracks and **zero download-eligible published tracks**. Current published rows have no download permission, no confirmed `owned_or_licensed` rights flag and no `ready` branding status. This is intentionally fail-closed; do not loosen the Edge Function or change track flags to make the test pass.

Before running the Library acceptance gate, the owner must approve a dedicated HTE-owned test recording and its branded copy. Prepare it only in an approved test environment, or in production after explicit owner approval, through the normal owner-controlled workflow. The resulting test track must be published and direct-source, with `download_allowed = true`, `rights_status = 'owned_or_licensed'`, `download_branding_status = 'ready'`, and a valid `branded_audio_url` in the approved HTE audio bucket. Do not use an artist's track without documented rights, a YouTube/Spotify URL, or an unbranded third-party file.

With that fixture, verify:
- Download starts from the HTE catalogue and appears in the app's Library queue.
- Progress and completion are visible; duplicate requests are handled safely.
- Force-stop/relaunch preserves the completed local record.
- Airplane mode still permits local playback.
- Retry requests a fresh authorised URL and does not reuse an expired signed URL.
- Remove deletes the local DownloadManager record and the Library refreshes.
- Video download remains unavailable.

Until an approved fixture exists, mark these end-to-end download checks **BLOCKED — NO ELIGIBLE FIXTURE**, not passed.

## Physical-device acceptance matrix

Run on Infinix Smart 10, Infinix Hot 60i and iQOO F5. Include the older Android Go handset only if it remains in the supported device set. Record exact model, Android version, ABI, build, date and operator.

### Responsive UI and navigation
- Check 320dp and 360dp widths, portrait/landscape, and 1.0×, 1.3× and 2.0× text scaling.
- Visit Home, Discover, Videos, Library, Account, settings/profile and every Founder Studio destination.
- Verify scroll boundaries, bottom actions, mini-player, expanded player, queue, back-stack and no horizontal overflow or clipped controls.

### Account, settings and Founder Studio
- Test sign-in, session restoration, sign-out, invalid/expired OAuth callbacks and force-stop/relaunch.
- Verify settings persist without resetting unrelated values; test notification permission and signed-update install flow.
- Test each Founder Studio module as owner and non-owner. Confirm backend owner checks and RLS deny unauthorised operations.

### Audio and video
- Test HTE audio playback, seek, queue, repeat/shuffle, background and lock-screen controls, audio focus, headset/Bluetooth routes and interruption recovery.
- Test YouTube IFrame playback from Music and Videos, restricted/private/embed-disabled states, Back/return flow and no external provider handoff.
- Test Spotify handoff with the app installed and unavailable; Spotify URLs must never enter the Media3 direct-audio queue.
- Test HTE-hosted video rendering, buffering, seek, orientation and coordination with audio playback.

### HTE Assistant and Sonic
- Verify model download/integrity, microphone permission, ASR/TTS quality, offline operation, error recovery, memory and battery on supported devices.
- Confirm “Hey HTE” is foreground-only and microphone capture stops when the app leaves the foreground. Background always-on listening is not promised.
- Compare Sonic OFF/ON using the same 10-minute sample, repeated three times after a cool start. Target no more than 20 ms added latency, 10 percentage points of one logical CPU core, 20 MB PSS and 5 percentage points battery over a controlled 30-minute interval. Keep Sonic disabled by default until supported device classes pass.

### Launcher icon
- Inspect home screen, app drawer, recent apps, Settings > Apps and notification surfaces.
- Check round, squircle and OEM masks; confirm the approved HTE mark is not clipped or redrawn.

## Safe production-package upgrade test

The release candidate uses `com.hightechentertainment.app`; debug uses `com.hightechentertainment.app.dev`. Never uninstall the existing production app or clear its data to perform an upgrade test. Use a spare target device with an existing production install and a backup/recovery path. Check the installed versionCode first: candidate build 55 can only upgrade a lower versionCode. If the installed build is already 55 or higher, stop and create a higher versionCode candidate before testing. Install the production-signed candidate in place, then verify sign-in/session restoration, existing Library records, offline playback, settings and launcher behavior. The `.dev` APK cannot validate this scenario.

## Backend security notes

Supabase project `wqrxacjbsldbnoekbkbf` is active and healthy. Current platform issues include Leaked Password Protection disabled. RLS is enabled with no policies on `public.music_submission_upload_intents` and `private.music_submission_rate_limits`; these are fail-closed and should remain inaccessible to ordinary client roles. Do not add permissive policies to clear the advisory. Enable leaked-password protection in Supabase Auth password-security settings before production sign-off.

## Completion scoring

Current evidence-weighted product completion estimate: **70%** across the 21 product areas in the completion register. Scoring: 14 substantially implemented areas at 75% each, 2 website/SEO areas with current CI validation at 85% each, and 5 partial areas at 50% each: `(14×0.75 + 2×0.85 + 5×0.50) ÷ 21 = 70%`.

- Current PR-head automated CI: **100% of the listed required checks passed**.
- Physical-device acceptance evidence recorded in this matrix: **0%**.
- Production release acceptance: **not complete**.

A gate is complete only when automated checks pass and the corresponding manual evidence is recorded. Do not publish a production APK or merge the draft solely on the strength of host CI.
