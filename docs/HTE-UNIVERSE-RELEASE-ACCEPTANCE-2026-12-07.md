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

## Latest verified automated evidence — refreshed 26 December 2026

Current PR #239 head: `7d85be0e9a50f60b21a55556e237a12425790a7b` (`integration/hte-universe-ui-recovery-2026-12-07`). The earlier commit and artifact details in the initial 23 December evidence snapshot are historical and must not be used as current release evidence.

- Android production-candidate workflow run `51983454633` completed successfully on 26 December 2026.
- Current head check-run summary: 19 total; 15 successful, 3 skipped, 1 neutral. Android validation API 34/35/36, Flutter format/analysis/tests, native Sonic DSP tests, Java/Kotlin and JavaScript/TypeScript CodeQL, website validation, Supabase migration/database tests, Edge Function type-check and HTE Assistant gateway validation passed.
- The `GitGuardian Security Checks` result is **neutral**, not a pass. Three skipped jobs are not successful execution evidence.
- The workflow artifact is `hte-universe-4.3.1-build55-signed-production-candidate.zip` (artifact ID `17927179916`, approximately 74.9 MB; expiry 2 January 2027). It is a ZIP bundle, not a directly installable APK. Its contents, APK signature and certificate continuity have not yet been independently verified. No current APK SHA-256 is approved for release.
- PR #239 remains open, draft and unmerged. No public release is published. Physical-device acceptance and same-package production upgrade acceptance remain NOT RUN.
- The current branch remains version 4.3.1 / versionCode 55. Do not assume this is a release-approved candidate until the archive is inspected and production signing continuity is proven.

## Current backend security verification — 26 December 2026

- Supabase project `wqrxacjbsldbnoekbkbf`: all eight platform services report healthy; 66 migrations are applied and 19 Edge Functions are deployed.
- Database SSL enforcement is currently disabled (`database: false`).
- Supabase Auth leaked-password protection is currently disabled (`password_hibp_enabled: false`); minimum password length is 6. TOTP MFA enrolment and verification are enabled.
- Seven deployed Edge Functions report `verify_jwt = false`. This setting is not, by itself, proof of an unauthenticated vulnerability; each handler's own authorization, webhook-secret and rate-limit checks must be reviewed before release.
- Do not change SSL, leaked-password protection, password policy, MFA or function JWT settings as part of this documentation update. Assess compatibility and obtain owner approval before changing production authentication or database connection policy.
- GitHub CodeQL checks passed on the current head, but the GitGuardian result is neutral and a fresh independent Copilot review could not be requested because the connected GitHub actor is not eligible for Copilot code review. Treat these as outstanding security-review limitations, not clean bills of health.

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
