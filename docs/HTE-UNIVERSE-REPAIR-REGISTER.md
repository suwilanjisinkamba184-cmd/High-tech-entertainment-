# HTE Universe — Consolidated Repair Register

**Integration PR:** [#239 — HTE Universe single consolidated application and website integration](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/239)  
**Only integration branch:** `integration/hte-universe-ui-recovery-2026-12-07`  
**Production branch:** `main` — keep unchanged until all gates pass  
**Status:** Active correction phase — not release-ready  
**Last source/document review:** 15 December 2026

This is the single operational checklist for the HTE Universe recovery. All application corrections stay on PR #239. PR #289 remains deferred. The master audit contains detailed source findings; the website expansion plan is a separate phased scope and is not a claim that those future modules are already released.

## Non-negotiable invariants

- Flutter is the sole user-facing UI and navigation layer.
- **Never restore or recreate any native Jetpack Compose UI file, screen, Activity, navigation destination, dependency, plugin or fallback.** Kotlin is limited to platform services, Media3, embedded Android media surfaces and Flutter bridges.
- Preserve package ID `com.hightechentertainment.app`, the production signing identity, existing Supabase project/schema/RLS/secrets, GitHub Pages hosting, canonical URLs and sitemap policy.
- Keep SIMON AI caller separate from HTE app UI and calling behavior.
- Do not merge PR #239, deploy Supabase, publish an APK, change signing identity, or publish version 4.3.1/build 55 until every applicable gate passes.
- Android API 34/35/36 validation now runs automatically on the PR after Flutter formatting, analysis and tests pass. This is validation only: production signing, signed-candidate upload, APK publication, Supabase deployment and release remain disabled. Physical-device acceptance remains a separate gate.

## Verified current architecture

### Flutter-only UI / permanent Compose retirement

- Android manifest assigns `MAIN/LAUNCHER` and OAuth callback intents to `.HteFlutterActivity`.
- `HteFlutterActivity` extends FlutterActivity and bridges platform services.
- Legacy native presentation paths `MainActivity.kt`, `UniverseShell.kt`, `FounderStudioScreen.kt`, `SettingsHub.kt` and `VoiceAssistantDialog.kt` are absent from the current branch.
- Android app Gradle configuration contains no Jetpack Compose UI dependencies or Compose compiler/plugin configuration.
- `.github/scripts/verify-hte-flutter-only-ui.sh` is run in PR validation; it rejects restored legacy screen paths, Compose APIs/dependencies and any launcher other than `HteFlutterActivity`.
- Kotlin remains for Media3, voice, permissions, notifications, secure storage, downloads, startup, and Flutter method/event/platform-view bridges.
- Flutter primary tabs currently include Home, Discover, Videos, Library and Account. Settings, Member Centre, Founder Studio and HTE Assistant must remain Flutter routes and pass route/interaction acceptance.

### Current source workstreams and acceptance evidence

| Workstream | Current source state | Required evidence |
|---|---|---|
| Netflix-style catalogue | Flutter HTE theme, cinematic home/catalogue rails and app shell are present. | Review every route, posters/fallbacks, loading/empty/error states, responsive layout, text scaling, scrolling and navigation on target devices. |
| YouTube playback | Flutter-owned route uses official YouTube IFrame Player API. The founder submission Edge Function now rejects videos unless YouTube metadata confirms public privacy and `status.embeddable=true`. | Playable, private, deleted, embedding-disabled, region-restricted and network-error cases stay in-app. No external YouTube/browser fallback. |
| HTE-hosted video | Flutter route hosts AndroidView `hte.universe/video_player`; native PlatformView uses Media3 ExoPlayer/PlayerView. Both embedded HTE video and YouTube now pause when the app leaves the foreground. | Real HTE CDN playback, buffering, seeking, controls, fullscreen, rotation, pause-on-background and explicit-resume behavior, network loss and route disposal on devices. |
| Audio / offline library | Media3 remains playback authority; Flutter owns user-facing player UI. Rights-checked download delivery and fresh-URL retry exist in source. | Queue identity, audio focus, Bluetooth/headset, notifications, service recreation, download cancellation/deletion, offline playback and no persisted signed URLs. |
| Founder Studio | Flutter owner console contains Overview, Music, Videos, Artists, Releases, Bookings, Inbox, Analytics, AI Ad Studio, Marketing and Download branding sections; role check is source-present. Video uploads now require explicit rights attestation, supported MP4/M4V/MOV/WebM MIME type and 1-byte–500 MB size in Flutter and again in the native repository before storage upload. | Real owner/non-owner sessions; verify RLS and real CRUD, uploads, publish/delete, bookings, inbox, analytics, marketing and download-branding actions. |
| Settings / Member Centre / Account | Flutter-owned route sources are present. | Test discoverability, back stack, auth transitions, profile editing, membership rights, accessibility and state persistence. |
| HTE Assistant | Flutter assistant page connects to native Sherpa-ONNX ASR, Kokoro int8 TTS and Piper low-memory fallback; online answers use authenticated HTE-only gateway. | Model checksum/install/resume, microphone permission, ASR/TTS, voice selection, stop/interruption, low-memory behavior, privacy notice, HTE-only answer policy and offline/online distinction. |
| Auth | Flutter and native Supabase clients synchronize session state. OAuth redirect mismatch has been corrected in native client/intent handler; a regression test was added. | Test password and Google OAuth, callback routing, cross-account switching, refresh-token rotation, sign-out and session restore on device. Confirm the exact callback is allowlisted in existing Supabase Auth settings; do not change production settings here. |
| Security / backend | Existing Supabase identity and server-side role/rights checks are preserved. | Deno policy tests, Edge Function tests, RLS verification, CodeQL, secret scanning, URL policy and upload validation. No production migration/deployment. |
| Website / SEO | GitHub Pages/Astro changes are retained in PR #239. | Fresh Astro build, canonical/robots/sitemap, responsive/accessibility and SEO checks; deploy only after separate approval. |
| Signing / release | Package/version identity is configured for 4.3.1 build 55; release publishing flags remain disabled. | Compare signing certificate SHA-256 with production identity; verify same-package in-place upgrade on supported devices before any release. |

## Confirmed repairs in this correction phase

- Main Android workflow runs Flutter dependency resolution, Dart formatting, Flutter analysis and Flutter tests first; after those pass, it automatically runs the Android API 34/35/36 AAR/Gradle/unit/instrumentation/lint matrix on the PR. Production signing and publishing remain disabled.
- HTE Assistant Deno source-policy/gateway checks remain automatic; its Android compile job requires manual `run_android_build=true`.
- JavaScript/TypeScript CodeQL remains automatic; Android Java/Kotlin CodeQL requires manual `run_android_analysis=true`.
- HTE Sonic native DSP compilation/tests are now manual-only through `workflow_dispatch` with `run_native_dsp_tests=true`.
- Native Supabase OAuth callback scheme/host now matches Flutter and the manifest: `com.hightechentertainment.app://flutter-auth-callback`.
- Founder Studio HTE-hosted video upload now requires an explicit ownership/licensing attestation, supported MP4/M4V/MOV/WebM MIME type and 1-byte–500 MB size in Flutter and the native repository, with unit tests for the fail-closed policy. Unsupported files are rejected before thumbnail upload. No Supabase schema change was made.
- YouTube founder submissions are rejected unless the YouTube Data API confirms the video is public and embedding is enabled; the player still fails closed and hides provider errors from the current app catalogue session.
- Embedded HTE Media3 video pauses when the Android host Activity stops; the YouTube IFrame pauses through a Flutter app-lifecycle observer when the app leaves the foreground. Returning to the app requires explicit user resume. This source repair still requires Android and physical-device verification.
- Added `AuthRedirectUriTest.kt` to assert callback scheme, host and full URI.
- Corrected the AAR script comment that incorrectly described the Flutter Gradle Kotlin DSL plugin as 6.4.2. Do not independently pin or downgrade the SDK-supplied plugin version.
- CI applied canonical Dart formatting to 29 Flutter source/test files and the targeted `curly_braces_in_flow_control_structures` fix to nine Dart files. Latest Flutter-only run `49573890077` on PR head `3391e1801842d6d57f42c59e48ffbb9406d22901` passed: `flutter analyze` reported no issues and all 46 Flutter tests passed. The permanent Flutter-only UI guard also passed; Android validation was skipped. The native Founder Studio rights/MIME/size unit tests are added but remain unexecuted because Android/Kotlin compilation is intentionally gated.

## Previous CI evidence and limitations

- Automatic PR Android run `49566262232` passed Flutter validation on API 36 and installed Android SDK 37, then failed during Flutter module AAR generation while Gradle resolved Kotlin DSL plugin marker version 6.6.4. Native app Gradle compilation, unit tests, instrumentation, lint and APK packaging were not reached on that job. API 34/35 were still in progress at the last status check.
- The plugin version exists; the exact runner-side artifact repository/network resolution failure remains undiagnosed. Do not blindly downgrade Flutter or Gradle. Diagnose using full dependency-resolution logs during an explicitly approved Android validation run.
- Historical Flutter test failure was a stale test expecting the retired native video Activity handoff. It was corrected to expect a fail-closed Flutter embedded route; the final Flutter-only run now passes all 46 tests.
- Earlier website validation, temporary download delivery, Supabase security SQL, HTE Sonic native DSP checks and JS/TS CodeQL checks passed in their recorded runs. They do not prove current Android or physical-device readiness.
- No assistant claims of successful fresh Android build, physical-device playback, owner-account backend mutation, or production signing verification are made.

## Ordered gates

1. Complete the source audit and repair all confirmed defects. Keep native Compose UI files/dependencies permanently absent.
2. Synchronize this register, the master audit, HTE Assistant architecture and app-facing documentation.
3. Review Flutter route completeness, YouTube/Media3 embedded playback, Founder Studio real actions/RLS, auth/session lifecycle, assistant bridge, audio/download rights and accessibility.
4. Run Flutter format, analysis and the complete Flutter test suite. Android API 34/35/36 validation starts automatically only after this gate passes.
5. If a new issue appears, return to correction mode; update source and documents before repeating validation.
6. Complete Android AAR/Gradle compilation, unit tests, instrumentation and lint for API 34/35/36; fix every failure before release consideration.
7. Complete Android Java/Kotlin CodeQL, security/backend checks and physical-device acceptance.
8. Verify production signer continuity and same-package in-place upgrade.
9. Only then consider PR review/merge, deployment or APK publication. Each production action requires separate approval.

## Website and Founder Studio recovery update — 17 December 2026

- Replaced the public homepage, shared media navigation, service pages, music/video fallback artwork, account page, Founder Studio header/sidebar, app-download page and Music Spotlight logo references with the exact official asset already in the repository: `hte-universe-flutter/assets/brand/hte-universe-official-logo.webp`.
- Both website build scripts now copy that asset to `website/public/images/brand/hte-universe-official-logo.webp`; legacy JPG logo files are no longer copied into the published website output. GitHub Pages remains the only host.
- Added the public single/album music submission route and the private Founder Studio review queue. Uploads are free; the artist supplies release/track details, featured artists, artwork, producer/composer credits, label details and rights attestations. Files remain in private storage until founder approval.
- Submission safeguards include verified email, scoped signed upload URLs, strict file-size/type/signature checks, SHA-256 exact-audio duplicate rejection, exact track-title/credited-artist matches against published HTE tracks and videos, repeated release-metadata flags, a honeypot, minimum form-completion time, a three-release-per-account 24-hour limit and separate ten-upload-intent and ten-final-submission requests per trusted IP per 24 hours. IPs are hashed server-side; raw addresses are not stored. Automated flags are review signals, not proof of copyright infringement or ownership. Existing catalogue tracks are predominantly YouTube/Spotify references rather than HTE-hosted audio, so exact audio hashes cannot be backfilled for those external recordings.
- Founder review is restricted to the verified owner. Private submission RLS and storage read policies now exclude delegated admins; only the uploader and founder can access pending assets. Approval is the only path that copies files into the public catalogue.
- Rejected submissions can be appealed. Promotion is optional and costs K75; scheduling requires payment status and a recorded written royalty-sharing agreement with artist consent. No royalty percentages have been invented or hard-coded; the agreed split must follow the current published HTE terms and be recorded in the written agreement.
- The five music-submission Edge Functions are included in the post-merge deployment workflow, but they are not deployed to production yet. Migration `20261217223000_hte_private_music_submissions.sql` is also source-only and has not been applied to the live database. Do not expose the submission route publicly until the migration and functions are deployed and verified.
- Current production catalogue audit: 1,009 of 1,012 video records have artist IDs; none of the published videos are unlinked. All 937 tracks have artist IDs, and no published track is missing both an audio source and a source URL. Four published tracks lack cover artwork and use the site's fallback artwork.
- Current artist-link audit: 35 published artist rows, 23 with YouTube links and 19 with Spotify links. Verified Spotify links were added for Kupa Kontra and the Dope Boys Zambia profile (the latter shares the same official YouTube channel as the already-linked Dope Boys Bapele profile). Unverified links remain blank rather than being guessed; several rows represent collaborations rather than standalone artists.
- Added the four previously approved Founder Studio operational workspaces: unified member/guest Bookings & Enquiries with private notes and follow-up dates; Audience Intelligence using the existing aggregate RPC plus a bounded 1–90-day event series; read-only System Health checks; and an append-only Founder Activity Log. The Overview also gains an operations KPI panel.
- Added migration `20261217220000_founder_studio_operations.sql` for guest-booking workflow metadata, append-only audit events and the bounded audience-series RPC. It is source-only and has not been applied to production. Existing bookings/messages and audience events are read in place; no historical activity is fabricated.
- Audit events are now emitted for catalogue changes, track/video uploads and visibility/deletion, artist artwork, download-jingle settings, AI ad/campaign drafts, access changes, booking workflow changes and founder decisions on music submissions. The activity log records new actions after installation; it cannot reconstruct earlier actions.
- Buffer automation now schedules one artist-linked Facebook promotion daily at 18:30 CAT, alternating the two connected Pages and using only published HTE artist profiles plus allowlisted YouTube/Spotify/streaming domains. Weekly promo videos are generated on Mondays with the new official logo and saved with their caption as a 14-day review artifact; the workflow no longer publishes videos to YouTube. Manual dispatch defaults to dry-run.
- Founder-controlled publication is now enforced across the official HTE YouTube sync, approved artist-channel sync, Zambian discovery sync and Will Scott backfill: newly imported artist profiles, videos and tracks enter unpublished Founder Studio drafts. Existing published records are preserved; channel sync no longer silently publishes or overwrites a founder-approved artist profile. Both YouTube discovery config files and both Python sync scripts default to draft-only.
- Storage audit found two unreferenced objects in public media buckets (one 10.7 MB audio file and one 27.0 MB video file). Added an owner-only, exact-path quarantine function and a dry-run/confirm control in System Health. It rechecks every relevant database URL/path column, verifies the destination bucket is private and size-safe, then moves (does not delete) the files into private quarantine. No files have been moved yet; the action remains unavailable until the operations migration is applied and the function is deployed.
- Supabase's latest project audit reports leaked-password protection disabled. This global Auth setting remains unchanged pending a separate decision because it affects registration and password-reset behavior. Performance checks show unused-index notices only; no indexes were removed.
- Fresh website validation caught a malformed Astro icon attribute and a React default-prop ordering issue introduced during the logo replacement. Both source fixes are committed; the next website CI run must pass before this work is marked validated.

**Current decision:** PR #239 remains open and draft. Android API validation is now PR-gated after the Flutter suite passes. No production signing, APK publication, Supabase deployment, merge or release is authorized.
