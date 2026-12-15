# HTE Universe — Master Application Audit and Recovery Plan

**Status:** Active audit / implementation plan  
**Integration destination:** PR #239 only  
**Current branch:** `integration/hte-universe-ui-recovery-2026-12-07`  
**Historical baseline:** the initial audit was written against an earlier integration head; the superseding source verification is in section 12.  
**Production main:** Must remain unchanged until all gates pass.

## 1. Non-negotiable architecture decision

HTE Universe has exactly one user-facing application UI: **Flutter**.

- Flutter owns every screen, route, navigation item, settings page, account/profile page, library, catalogue, player chrome, video manager, HTE Assistant interface, and Founder Studio screen.
- Kotlin/Android is a platform-services layer only: Media3 engines/services, Android permissions, notifications, downloads, secure storage, audio focus, device integration, and Flutter platform-view/channel adapters.
- Jetpack Compose UI is permanently retired. Do not restore or recreate any native Compose UI file, screen, Activity, navigation destination, dependency, plugin or fallback. Rebuild any required user-facing feature in Flutter; Kotlin remains platform services and embedded-media infrastructure only.
- Keep the existing package ID `com.hightechentertainment.app`, production signing certificate/keystore identity, Supabase project/schema/RLS/secrets, public website and canonical SEO routes unchanged.
- Keep PR #239 as the sole integration destination. Do not involve PR #289 before the application is repaired and verified.

## 2. Historical baseline findings from source and latest CI (superseded by section 12)

### Confirmed architecture/UI defects
1. The Android manifest currently declares `.MainActivity` as the MAIN/LAUNCHER activity while `.HteFlutterActivity` is separately declared. This means Flutter is not the sole app entry point.
2. The source tree still contains user-facing Compose destinations/components including the legacy home shell, settings hub, account/member centre, Founder Studio and assistant dialog.
3. Flutter's current bottom navigation has only Home, Discover, Videos, Library and Account. Settings, Founder Studio and the full assistant experience are not represented as a complete Flutter navigation system.
4. Flutter's account and other flows still bridge to native Activities; those must become Flutter routes before the Compose UI is retired.

### Confirmed media defects
1. `HteAndroidVideoPlaybackPort.open()` explicitly sends YouTube IDs to `openExternalUrl`, which launches an external YouTube/app/browser handoff. This is the direct cause of the user's YouTube redirection.
2. HTE-hosted videos call `openVideo`, which launches the separate `HteVideoPlayerActivity`. It is not an embedded player surface in the Flutter screen.
3. The Flutter media port exposes only open/close/retry for video; it does not yet provide a complete in-screen controller contract for state, buffering, errors, progress, fullscreen, captions, playback speed, or lifecycle.
4. Audio playback already has a Media3-backed `MediaSessionService` and Flutter MethodChannel/EventChannel adapters. The architecture exists, but the user reports controls/layout and playback reliability problems; it needs queue, lifecycle, offline, interruption and UI acceptance tests rather than a second audio engine.

### Confirmed HTE Assistant defects
1. Sherpa-ONNX ASR, Kokoro int8 male TTS and a low-memory Piper voice engine exist in Kotlin source.
2. The assistant architecture document states that the active assistant UI is text-only and speech/wake-word are not yet activated as a complete user feature.
3. The voice engine is not yet exposed as a complete Flutter-owned assistant experience. The Hey HTE activation flow, permission UX, model download/verification, command capture, response playback, pause/resume and low-memory fallback require end-to-end integration and device testing.
4. The HTE-only gateway and approved-source policy must remain; no general-web knowledge expansion is permitted.

### Download and rights findings
1. The server-side `hte-download-delivery` function checks publication, direct HTE source, `download_allowed`, `rights_status = owned_or_licensed`, approved HTE audio storage and temporary staging before returning a short-lived URL.
2. The UI must not bypass these checks. A missing rights flag is a real permission/metadata issue, not a button bug. The artist/owner/admin workflow must provide a visible rights status and an authorised route to submit/confirm proof and mark the track owned/licensed.
3. The Flutter client must fail closed until the track is marked eligible and the required branded export is ready. The signed temporary URL must never be persisted; only stable media identity and local file metadata may be stored.
4. The most recent CI failure exposed an accidental weakening of this client eligibility check. It has been reverted in commit `8488a232894413e047b934a17827cde5b41d4256`; the relevant Flutter test must be rerun on the new head.

### Latest CI snapshot at head `87a3c7e` (before the eligibility-check correction)
- HTE Sonic native DSP tests: passed.
- Temporary download delivery validation: passed.
- Website validation and redesign validation: passed.
- Supabase migration/security SQL validation: passed.
- HTE Assistant gateway workflow: failed at Flutter validation; Deno allowlist/type-check job passed.
- Production Android validation: failed at Flutter validation, so API 34/35/36 build, instrumentation, lint and packaging steps were skipped.
- Flutter test output: 41 passed, 1 failed. The failing test was `track download requires rights approval and completed branding`; the failure was caused by the temporary weakened client eligibility predicate.
- Java/Kotlin CodeQL was still in progress at the time of the snapshot; JavaScript/TypeScript CodeQL had passed.
- No physical-device acceptance result is available. No production release is authorised.

## 3. Master development workstreams

### Workstream A — Flutter-only application shell
- Make `HteFlutterActivity` the only MAIN/LAUNCHER entry point after Flutter route parity is complete.
- Remove the launcher intent filter from the Compose `MainActivity`; keep only non-UI platform responsibilities where necessary.
- Build one Flutter navigation model for Home, Discover, Music, Videos, Library, Downloads, HTE Assistant, Founder Studio, Profile and Settings.
- Move Settings, account/profile, membership, Founder Studio, diagnostics-facing user flows and assistant surfaces into Flutter.
- Replace native Activity navigation with typed Flutter routes and platform-service calls.
- Remove Compose screens from production navigation; do not maintain two competing UI systems.
- Ensure deep links and Google/Supabase auth callbacks route into Flutter without losing session state.

### Workstream B — Unified media architecture and video manager
- One Flutter-owned Video Library/Manager for HTE catalogue videos and YouTube catalogue entries.
- YouTube playback: use the official YouTube embedded IFrame Player inside the Flutter video experience. Do not open the YouTube app/browser as the normal play action. Respect YouTube branding, ads, restrictions, controls and playback policies; do not extract stream URLs or route YouTube media through Media3.
- HTE-hosted playback: use Media3 ExoPlayer with Android codecs through an embedded Android PlatformView/PlayerView hosted inside the Flutter screen. No separate native video Activity as the normal player.
- One Flutter controller layer for play/pause, seek, progress, buffering, error/retry, fullscreen, orientation, playback speed, captions where supported, and lifecycle.
- Add stable media identity, poster fallback, URL validation, content-type validation and clear unavailable/offline states.
- Handle player disposal, source switching, rapid taps, background/foreground transitions, audio focus and screen rotation.
- Support HTE video downloads only when the server provides a separately approved download URL and rights are confirmed. Never use a YouTube playback URL as a download source.
- Test YouTube videos and HTE-hosted MP4/WebM assets separately; provider restrictions must not be confused with HTE CDN failures.

### Workstream C — Audio engine and player upgrade
- Retain Media3 ExoPlayer/MediaSession as the single Android audio playback authority.
- Upgrade the Flutter audio UI: compact mini-player, full-screen player, queue sheet, seek bar, artwork, track/artist details, next/previous, shuffle, repeat-one/all/off, loading/error states and accessible controls.
- Repair queue identity/index mapping, rapid track selection, stale asynchronous resolutions, audio/video switching, and playback-state restoration.
- Verify background playback, lock-screen/media notification controls, Bluetooth/headset buttons, audio focus, noisy-route pause, interruptions, app process recreation and service reconnection.
- Verify supported formats, MIME handling, progressive streaming, buffering/retry and network changes.
- Offline playback: stable media IDs, no persisted signed URLs, local URI validation, legacy download migration, queue insertion and delete/cancel consistency.
- Equalizer and Sonic DSP remain optional and disabled by default until performance, compatibility and battery gates pass. Preserve the existing 10-band EQ and safe DSP path; do not let unsupported formats break playback.

### Workstream D — HTE Assistant voice recovery
- Build one Flutter assistant screen and one Flutter voice-state controller.
- Bridge to the existing Sherpa-ONNX microphone/ASR and Kokoro/Piper TTS engine through a documented platform interface.
- Explicitly request microphone permission; explain when listening is active; stop capture when the user closes the assistant, revokes permission, or app lifecycle requires it.
- Implement Hey HTE activation while the assistant is active; do not silently enable always-on background microphone capture.
- Complete command capture, transcript, cancellation, assistant response, speech output, interrupt/stop speech, retry and error reporting.
- Install voice models on demand with progress, storage checks, checksum validation, retry/resume and low-memory fallback.
- Keep the preferred deep male voice and selectable voices; Piper is the low-memory fallback.
- Keep HTE-only sources and server-side secrets. No ElevenLabs voice agent; the separate ElevenLabs Ad Studio feature is outside this migration.
- Test offline speech recognition and local TTS independently from cloud answer availability; do not imply that the cloud knowledge gateway works offline.

### Workstream E — Complete feature parity and settings
- Catalogue: artists, releases, tracks, videos, search, filters, detail pages and published/unpublished visibility.
- Library: playlists, favourites/saved tracks, recently played, queue, history, downloads, offline playback and deletion.
- Account: login, registration, Google OAuth, session restore, sign-out, profile editing and account/member status.
- Founder Studio: dashboard, catalogue management, artists/releases, booking/enquiries, analytics, AI Ad Studio/marketing entry points and permission-gated actions.
- Settings: account, playback, downloads/storage, audio quality/equalizer, voice/assistant, notifications, privacy, permissions, theme and app information.
- Preserve all intended app capabilities. Missing features are restored or explicitly tracked; they are not silently removed to make the UI simpler.

### Workstream F — Download rights and delivery
- Preserve the server's fail-closed checks and RLS.
- Display precise track eligibility states: rights not confirmed, rights rejected, branding pending, ready to download, temporary delivery failed, and downloaded/offline.
- Add an authorised rights-review workflow for owner/manager/admin roles, including proof/attestation fields supported by the existing schema and an audit trail. Do not invent a new rights approval by client-side flags.
- Recheck rights server-side at the moment of every download request.
- Generate a fresh temporary URL per attempt, enqueue immediately, and never store the signed URL.
- Show progress, pause/cancel/retry, completion, file validation and offline playback status in Flutter.

### Workstream G — Premium UI/UX redesign
- Use HTE black, brushed gold `#C5A45A`, silver `#BFC3C7`, white/grey, Montserrat/Inter.
- Replace dated buttons, inconsistent spacing, competing visual hierarchies and cluttered navigation with a consistent component system.
- Establish responsive layouts for small Android phones, Android Go/low-memory devices, tablets and wide layouts.
- Provide accessible touch targets, contrast, typography scaling, loading skeletons, empty/error states and reduced-motion behavior.
- Design player screens as first-class product surfaces, not default system controls with minimal styling.
- Use one reusable Flutter component library and design tokens.

### Workstream H — Security, performance and release reliability
- Preserve package identity, production signer, Supabase project/schema/RLS and server-only secrets.
- Verify URL allowlists, embedded YouTube WebView restrictions, download temporary URL handling, model archive extraction safety and file-provider boundaries.
- Verify privacy disclosures for microphone, cloud assistant processing, analytics, downloads and account data.
- Test cold start, low RAM, storage pressure, network loss/recovery, memory leaks, audio focus and thermal/battery behavior.
- Run Flutter format/analyze/tests; Kotlin compile/unit/instrumentation/lint; C++ DSP tests; Deno assistant tests; CodeQL JS/TS and Java/Kotlin; Android API 34/35/36 matrix.
- Build a device-test APK only for testing; production release must use the existing production signing identity and same-package in-place upgrade verification.

## 4. Acceptance gates — no merge or release until all pass

1. **One UI:** fresh install launches Flutter; every user-facing destination remains in Flutter; no Compose Activity is reachable through ordinary navigation.
2. **YouTube:** supported YouTube videos play inside the HTE Flutter video experience using the official embed; normal play does not open YouTube externally.
3. **HTE video:** hosted videos play inline in Flutter through the Media3 surface; controls, orientation, lifecycle and error recovery work.
4. **Audio:** queue, mini/full player, background, notification, Bluetooth, seek, shuffle/repeat, EQ and supported codecs pass.
5. **Downloads:** confirmed eligible HTE tracks download; unconfirmed/unauthorised tracks are blocked with an actionable reason; temporary URLs are not persisted; offline playback passes.
6. **Assistant:** microphone permission, Hey HTE activation, ASR, Kokoro speech output, low-memory Piper fallback, stop/cancel and HTE-only answers pass on target devices.
7. **Feature parity:** account/auth, settings, Founder Studio, catalogue, library, playlists, downloads and profile pass.
8. **Compatibility:** Android API 34, 35 and 36 builds/tests pass; target low-memory Android device testing passes.
9. **Security:** CodeQL, RLS, download delivery, source allowlist, model integrity and privacy checks pass.
10. **Upgrade:** same package and existing production signing certificate verified; existing users can upgrade in place without losing protected app data.
11. **Physical-device sign-off:** test on available representative Android devices, including Android Go/low-memory hardware. Automated CI is not a substitute for device playback and permission testing.

## 5. Current implementation status

- **Confirmed complete in source:** several backend/security/media foundations exist, including Media3 audio service, queue and offline-download foundations, secure temporary delivery, YouTube URL classification, HTE Assistant gateway policy and offline voice model engine.
- **Confirmed incomplete:** Flutter-only launcher/navigation, full Flutter settings/account/Founder Studio parity, embedded YouTube player, inline Media3 video surface, complete player controls, Flutter voice-assistant integration and physical-device acceptance.
- **Active correction:** restore the strict download eligibility predicate after the latest CI test caught a weakened client check. Commit: `8488a232894413e047b934a17827cde5b41d4256`.
- **Not authorised:** merge PR #239, merge/deploy PR #289, publish a production APK, change signing identity, or modify the production Supabase project/schema.

## 6. Working rule

Every implementation change belongs on PR #239. Each workstream must have a source-level change, automated tests, workflow evidence, and device acceptance evidence where hardware behavior is involved. Do not report a feature as fixed merely because source code exists or a workflow passed unrelated tests.

## 7. Additional scope confirmed — 14 December 2026

The owner confirmed that the recovery must combine all previously implemented capabilities, the existing master audit workstreams, and the following additions. These are part of the same PR #239 delivery scope; they do not replace existing features.

### 7.1 Single Flutter product interface
- Flutter is the only user-facing UI and navigation framework after feature parity is reached.
- Migrate every remaining Compose screen and flow, including Member Centre, profile, account status, settings and all Founder Studio modules.
- Keep Kotlin/Android for Media3, foreground/background playback, audio focus, notifications, permissions, platform channels, offline voice engines and other device services.
- Do not switch the production launcher to Flutter until the Flutter equivalents of every currently reachable Compose flow are implemented and tested. This prevents an incomplete migration from hiding existing features.
- Remove Compose UI dependencies and files only after source search, build and test evidence proves no remaining product screen or required service depends on them.

### 7.2 HTE voice assistant
- ElevenLabs voice-agent integration remains excluded. Do not reintroduce it.
- Complete the local Sherpa-ONNX speech recognition and Kokoro TTS path, with the existing low-memory Piper fallback where appropriate.
- Integrate assistant state, wake phrase controls, voice selection, stop/cancel and permissions into Flutter.
- Keep HTE answers restricted to approved HTE knowledge sources; cloud knowledge availability must be clearly distinguished from offline voice operation.

### 7.3 Founder Studio UI and feature management
- Add an owner-only UI Management area that can import a declarative, versioned HTE UI configuration file, validate its schema, preview it, approve it and publish it to compatible app versions.
- UI configuration may control supported layouts, component choices, content ordering, design tokens and feature visibility. It must not execute arbitrary scripts, native code or downloaded binaries.
- Add a modular feature registry with server-controlled feature flags, compatibility requirements, permissions, rollout/rollback and audit history.
- New functionality that requires Dart/native code, new permissions, database changes or bundled assets must still go through source control, automated tests, a signed Android release and the normal update process.
- Provide an update notice and a safe link/route to the approved release. Do not attempt silent APK installation or bypass Android install confirmation.
- Keep Founder Studio owner-only with server role verification and RLS; UI hiding is not an authorization boundary.

### 7.4 Instrumental-beat licensing and promotional protection
- Add per-track founder-controlled policy fields for download permission, app-only playback, promotional preview status and watermark profile. Reuse existing rights structures where possible; add only reviewed, additive schema changes if required.
- Promotional instrumental beats default to no download button and no offline export.
- Their approved playback path must include an audible promotional watermark, with the agreed wording: “Purchase your tracks today.” The watermark must be mixed into the preview/output path, not only displayed as screen text.
- Apply Android secure-window protection to restricted playback screens and disable supported capture paths where Android permits. Clearly document that external recording devices, modified operating systems and some system-level capture paths cannot be guaranteed against.
- Enforce rights and delivery permissions server-side on every request. Do not expose an unrestricted source URL or treat a client-side lock as content protection.

### 7.5 Shared website and app publishing
- Website and HTE Universe must read from the same approved catalogue/content source for songs, beats, videos, artists and releases.
- Publishing, editing, artwork updates, unpublishing and deletion from the authorised Founder Studio workflow must propagate to both surfaces.
- Draft and pending content remains private. Both clients must respect the same publication, rights, moderation and availability state.
- Preserve the existing Supabase project, identity and RLS; inspect the actual schema and existing website queries before proposing migrations or duplicate tables.

### 7.6 Flutter platform enhancements
- Add modular architecture and remote configuration for compatible features.
- Add configurable themes, supported home-screen layouts and player presentation.
- Add personalised discovery, listening history, favourites, smart playlists and search suggestions using consented/available catalogue and activity data.
- Add deep links for tracks, artists, releases and videos; accessible controls, responsive tablet layouts and localisation foundations.
- Add operational crash/performance diagnostics, app health reporting and clear empty/loading/error states.
- Preserve low-memory/Android Go behavior and reduced-motion/accessibility settings.

### 7.7 Startup and splash requirements
- Remove the extra Android system splash logo so the loading presentation contains one HTE logo, not two stacked marks.
- Keep the branded intro and user startup-sound preference, but mount/initialise the real application shell and Media3 audio services underneath the visual splash.
- Splash animation or intro playback must not block audio engine, session, queue or catalogue initialisation.
- Flutter's final splash becomes the single branded implementation after the Flutter launcher migration; until parity is reached, the existing launcher remains in place with the duplicate system icon suppressed.
- Test cold start, warm start, background/foreground, audio focus, startup-sound disabled, and devices with slower storage/CPU.

### 7.8 Additional release acceptance gates
- UI import rejects malformed, unsupported, oversized and executable content; preview and rollback are verified.
- Feature flags fail safely when remote configuration is unavailable and cannot grant privileged backend access.
- Instrumental previews contain the audible watermark, do not expose downloads, and apply supported capture restrictions.
- A founder publication change appears consistently on both website and app; unpublishing is reflected on both.
- New APK versions retain the existing application ID and production signing certificate and support in-place upgrades.



## 9. Superseding source review — 15 December 2026

This section supersedes the earlier baseline statements above where they describe the pre-cutover launcher and Compose implementation. The earlier findings remain historical evidence explaining why the migration was required; they are not the current source state.

### Verified on integration branch `integration/hte-universe-ui-recovery-2026-12-07`

- PR #239 head was updated during this review. The Flutter launcher activity `.HteFlutterActivity` is the sole MAIN/LAUNCHER activity in `AndroidManifest.xml`.
- The former Compose launcher and screens were not present at their former paths: `MainActivity.kt`, `UniverseShell.kt`, `Universe2026Home.kt`, `FounderStudioScreen.kt`, `SettingsHub.kt`, `MemberCenter.kt`, `VoiceAssistantDialog.kt`, `HteSplashScreen.kt`, and the old Compose design components.
- The Android app Gradle dependencies no longer declare Compose UI or Activity Compose dependencies.
- Flutter routes expose Home, Discover, Videos, Library and Account. Settings, Member Center and Founder Studio are reachable from the Flutter Account route; HTE Assistant is reachable from the Flutter home experience.
- YouTube playback is implemented through the official IFrame Player in a Flutter-owned WebView route. HTE-hosted video playback uses the embedded Media3 PlatformView.
- The old standalone `HteVideoPlayerActivity` path has now been removed from the manifest and source. The legacy native `openVideo`/ `closeVideo` channel calls fail closed instead of opening a native video Activity.
- Sherpa-ONNX, Kokoro and Piper voice services are bridged to Flutter through `HteFlutterVoiceBridge`.
- Founder Studio is a Flutter owner console with role checking through `hte_my_role`, catalogue management, booking/enquiry sections, analytics, marketing and download-branding sections.

### Repair commits added during this review

- `135ce52833d086598c971df6bf39218d8b95b428` — add the required Media3 `UnstableApi` opt-in to `HteFlutterPlatformTools`, addressing the only reported Android lint error on the previously tested head.
- `9a04362132dd7f64d4253fcf0d5c11d086ab3f5e` — remove the standalone native video Activity handoff from the media bridge.
- `e7cd5dff1527f76a8cf86ee31edc5f2c42894bf4` — remove the standalone video Activity from the Android manifest.
- `54343a2b4b77a1869d13cd11fd69392216b34fb4` and `7a9eea89b03cdfe491ac91025e4e5885bf95ee5f` — enforce Flutter-owned embedded video routes in the Dart media adapter and remove obsolete native bridge state.
- `89075cf520c10acf6fa680d9c691f2fef39f306f` — delete `HteVideoPlayerActivity.kt`.

### Current verification status and remaining acceptance gates

- The last available Android CI run was against the pre-repair head `98595ba85c9c9f339eb011fdf287873ac0fc909f`. Kotlin compilation, unit tests and emulator instrumentation progressed; both API 34 and API 36 jobs then failed at `lintDebug` on the missing Media3 opt-in. API 35 was cancelled. The HTE Assistant Android job failed at the same lint stage; its Deno source allowlist and type-check job passed.
- The lint failure has been corrected in source, but GitHub has not yet returned a workflow run or status check for the new repair head. Do not mark the repair as CI-verified until a new run completes.
- The previous lint report also contained 47 warnings. The full warning inventory still needs review; do not suppress warnings globally.
- Flutter formatting, analysis and tests must be rerun on the latest head, including the YouTube no-external-handoff test.
- Validate the embedded YouTube player against playable, private, deleted and embedding-disabled examples. The player must remain in-app and show an unavailable state for unsupported videos.
- Validate HTE-hosted Media3 playback, buffering, fullscreen, route disposal, orientation and lifecycle on physical devices.
- Validate Founder Studio using real owner and non-owner accounts, including upload, edit, delete, publish, bookings, inbox, analytics, marketing and download branding. UI presence is not proof of backend operation.
- Validate HTE Assistant microphone permissions, model download/checksum, ASR, Kokoro TTS, Piper low-memory fallback, stop/interruption, and offline versus online knowledge behavior on physical devices.
- Complete Android API 34/35/36 builds, CodeQL, signing-certificate continuity and same-package in-place upgrade verification.
- Physical-device acceptance remains outstanding. No merge, Supabase deployment, signed APK publication or production release is authorised until every gate above passes.


## 10. Superseding CI and source review — 15 December 2026 (latest evidence)

This section supersedes the CI snapshot and pre-cutover statements above wherever newer source or workflow evidence differs.

### Current automated evidence before the next validation run

- GitHub Actions production Android workflow run `49563678506` checked out PR #239's merge ref `22ffc1244ccd47fa32e1a071be5103220bb0e2dc` (merge of PR head `fce2992e8d23283e88881a7434df6f0c1ca40c35` into base `9fe76f1759225ccd43a7e71e1ab1d84f9d602bf4`). Its three API 34/35/36 jobs stopped in the Flutter validation step before Android SDK setup, AAR generation, Gradle compilation, emulator tests, lint or APK packaging.
- The Flutter validation reported `45 tests passed, 1 failed`. The failing test was `android_media_ports_test.dart: HTE-hosted video stays on the native Media3 video player`. It expected the retired `openVideo` MethodChannel handoff, but the current Flutter adapter correctly fails closed with `flutter_embedded_video_required` because video must be opened from the Flutter-owned embedded Media3 PlatformView route.
- Corrected that stale test in commit `4ae9de17756661e02a5c031c074fe0859dd14041`. It now asserts the fail-closed exception and verifies that no legacy native Activity channel call occurs. This source correction has not yet been validated by a subsequent workflow run.
- The separate HTE Assistant workflow run `49563678243` failed at the same Flutter validation stage; its Deno allowlist, policy tests and Edge Function type-check passed. It did not reach Android AAR/Gradle checks.
- CodeQL run `49563678247`: JavaScript/TypeScript analysis passed; Java/Kotlin analysis was still running at the time checked. Do not mark CodeQL complete until the run concludes.
- Website validation, website redesign validation, temporary download delivery validation, Supabase migration/security SQL validation and HTE Sonic native DSP tests passed in the same PR workflow batch. These results do not establish Android build or device acceptance.
- Flutter dependency resolution reported four packages with newer versions incompatible with the current declared constraints. This is informational, not a test failure; do not perform blind major-version upgrades. Review package compatibility and lockfile drift separately before changing constraints.

### Correct current video contract

- The Dart `HteAndroidVideoPlaybackPort.open()` intentionally rejects direct invocation for both YouTube and HTE-hosted videos. It is not the in-screen playback controller; it prevents old callers from launching an external provider or standalone Activity.
- YouTube content must be opened by the Flutter route containing the official IFrame Player. HTE-hosted content must be opened by the Flutter route containing the embedded Android Media3 PlatformView. The player widgets own playback lifecycle and unavailable/error state.
- The regression tests must assert absence of external/native Activity handoffs. Tests expecting `openVideo` or a standalone native video Activity are obsolete and must be migrated, not restored.
- Physical playback acceptance remains outstanding: YouTube playable/private/deleted/embedding-disabled cases; HTE-hosted MP4 playback, buffering, controls, lifecycle, rotation and fullscreen; plus Android Go memory behavior.

### Pre-build gate after this correction

Do not start a new Android build or release candidate until the current PR head has been reviewed for all stale test expectations and document contradictions, and the repair register and this master audit are synchronized. After that source/document gate is complete, run Flutter format, analyze and the full test suite first. Only if those pass should the Android API 34/35/36 build, instrumentation, lint, CodeQL and signing-continuity validation proceed. No signed candidate, APK publication, Supabase deployment or merge is authorised by this validation sequence.


---

## 12. Superseding source verification — 15 December 2026

This section is the current source-of-truth correction to the earlier baseline findings in sections 1–10. Earlier findings document the migration history and must not be repeated as current defects where the source has since changed.

### Flutter-only UI and permanent Compose retirement

The current integration branch has been checked directly:

- `hte-universe-native/app/src/main/AndroidManifest.xml` assigns both `MAIN/LAUNCHER` and the OAuth deep-link intent filter to `.HteFlutterActivity`.
- `HteFlutterActivity` extends `FlutterActivity`; its documented role is to bridge Android platform services to Flutter.
- The former native presentation paths `MainActivity.kt`, `UniverseShell.kt`, `FounderStudioScreen.kt`, `SettingsHub.kt` and `VoiceAssistantDialog.kt` do not exist in the current branch (GitHub contents lookup returned not found for each path).
- `hte-universe-native/app/build.gradle.kts` contains no Jetpack Compose UI dependencies or Compose compiler/plugin configuration.
- The Android module retains Kotlin for platform services, Media3, voice, secure storage, notifications, permissions and Flutter platform/channel bridges. These are not permission to recreate native Compose product screens.

**Permanent rule:** Do not restore, recreate, re-add, or use any native Jetpack Compose UI file, screen, Activity, navigation destination, dependency, plugin or fallback in HTE Universe. Flutter owns every user-facing screen and navigation route. Kotlin/Android is platform-services and embedded-media infrastructure only. Future UI features, including Founder Studio, Settings, Member Centre, account/profile and HTE Assistant, must be implemented in Flutter.

The Flutter shell's current primary destinations are Home, Discover, Videos, Library and Account. Other feature routes must be verified through Flutter navigation and interaction tests. A feature being present as a source file is not proof that the user can discover or complete its workflow. The PR workflow now runs `.github/scripts/verify-hte-flutter-only-ui.sh`, which rejects restored legacy native screen paths, Compose APIs/dependencies and a non-Flutter launcher.

### Current embedded media source

- YouTube playback uses a Flutter-owned WebView route and the official YouTube IFrame Player API. The route must stay inside the app; unavailable, private, deleted or embedding-disabled videos must show an in-app unavailable state and must never launch YouTube/browser as a fallback.
- HTE-hosted video uses a Flutter-owned route with the registered AndroidView type `hte.universe/video_player`; the native PlatformView hosts Media3 ExoPlayer/PlayerView.
- Both embedded player types must pause when the app leaves the foreground. PR #239 now pauses active native Media3 video surfaces from the Activity stop callback and pauses the YouTube IFrame through a Flutter app-lifecycle observer; playback requires explicit user resume after returning.
- These source paths do not replace physical-device acceptance for playable/unavailable examples, buffering, seeking, fullscreen, rotation, pause/resume lifecycle, network loss and Android Go memory behavior.

### YouTube submission eligibility tightened

The founder-only `submit-public-video` Edge Function now requires YouTube Data API metadata to report both `privacyStatus = public` and `embeddable = true` before a video can enter the HTE catalogue as an unpublished submission. The Flutter IFrame route still handles provider-side changes and hides videos that later become unavailable or embedding-disabled. No schema or production deployment was performed.

### Founder Studio video upload rights gate repaired

The Founder Studio HTE-hosted video upload form previously allowed upload without a rights attestation. The Flutter form now requires the owner to confirm that they own the video or have permission to upload/distribute it. Flutter validates MP4/M4V/MOV/WebM MIME types and the 1-byte–500 MB size range before uploading optional artwork; the native platform bridge passes the attestation into `FounderStudioRepository.uploadVideo`, which independently revalidates rights, MIME type and size before uploading to HTE storage. Native unit tests cover the fail-closed policy. Video records remain unpublished drafts until owner approval. This source repair does not add or alter Supabase columns, policies or production data.

### OAuth callback mismatch repaired

Flutter's Google OAuth redirect and the Android manifest both use:

`com.hightechentertainment.app://flutter-auth-callback`

The native Supabase client and `HteFlutterActivity.handleSupabaseIntent` previously expected the stale host `auth-callback`. PR #239 now aligns the native scheme/host constants and intent check with Flutter and the manifest, and adds `AuthRedirectUriTest.kt` to protect the values. This is a source-level repair only. Confirm that the exact redirect remains allowlisted in the existing Supabase Auth provider settings during the authorized device acceptance; do not alter the production project as part of this code change.

### Correction-first CI controls

The previous PR automation automatically entered Flutter AAR generation and Android SDK setup before the correction phase was complete. The workflow definitions have now been changed:

- `.github/workflows/hte-universe-flutter.yml`: every PR runs Flutter dependency resolution, format check, analysis and tests only. Android API 34/35/36 AAR/Gradle/instrumentation/lint work is gated behind a manual `workflow_dispatch` input `run_android_build=true`.
- `.github/workflows/validate-hte-assistant.yml`: Deno source-policy and gateway checks remain automatic; native Android compilation is gated behind manual `run_android_build=true`.
- `.github/workflows/codeql.yml`: JavaScript/TypeScript analysis remains automatic; Android/Java/Kotlin analysis is gated behind manual `run_android_analysis=true`.
- `.github/workflows/hte-sonic-native-tests.yml`: native DSP compilation/tests are manual-only through `workflow_dispatch` input `run_native_dsp_tests=true` during correction mode.
- Latest Flutter-only run `49573890077` on PR head `3391e1801842d6d57f42c59e48ffbb9406d22901` passed the permanent Flutter-only UI guard, `flutter analyze` (no issues) and all 46 Flutter tests. Android AAR/Gradle validation and Android Java/Kotlin CodeQL were skipped as intended. The new native Founder Studio upload-policy unit tests are source-present but unexecuted until separately approved Android validation.

Do not manually dispatch any Android build or Android CodeQL job until source corrections, documentation synchronization and Flutter format/analyze/test checks have passed and the user has approved that validation stage. Release signing/publication remains separately disabled and unauthorized.

### Gradle resolution finding

The earlier Android workflow failed during Flutter module AAR generation when Gradle attempted to resolve the Kotlin DSL plugin marker at version 6.6.4. This occurred before native app Gradle compilation, unit tests, instrumentation, lint or APK packaging. The plugin version exists; the exact runner-side repository/network resolution failure has not been conclusively diagnosed. The AAR build-script comment that incorrectly stated 6.4.2 has been corrected. Do not pin or downgrade the plugin/toolchain without reproducible evidence. Diagnose with full Gradle dependency-resolution logs during a separately approved Android validation run.

### Current correction and release gates

1. Complete the source audit, including Flutter navigation, catalogue/player states, Founder Studio real actions/RLS, auth lifecycle, assistant controls, downloads/rights and documentation.
2. Keep all Compose UI paths permanently absent; add regression checks to prevent reintroduction of Compose dependencies and legacy screen paths.
3. Keep the app package ID, production signer, existing Supabase project/schema/RLS/secrets, GitHub Pages hosting and canonical SEO URLs unchanged.
4. Complete Flutter formatting, analysis and the full Flutter test suite. PR automation must not start Android AAR/Gradle compilation.
5. Only after the correction/document gate and Flutter checks pass, obtain explicit approval for Android API 34/35/36 build, instrumentation and lint.
6. Complete Java/Kotlin CodeQL, security, backend and physical-device acceptance; verify the existing Supabase redirect allowlist without changing production settings.
7. Verify the production signing certificate and same-package in-place upgrade before release consideration.
8. Keep PR #239 draft and unmerged. No APK publication, Supabase deployment, production website deployment, signing change or release is authorized by these repairs.
