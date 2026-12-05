# HTE Universe Android Completion Plan
**Research date:** 2 December 2026  
**Scope:** Android only. No Windows, iOS or website work is included in this completion plan.

## 1. Mission and release rule

Finish HTE Universe as a stable, polished Android music and entertainment app. Fix verified defects, complete unfinished user journeys, improve UI/UX, secure the backend boundary, and prove the result on CI and representative physical Android devices.

“Ready” means all mandatory gates in Section 10 pass. A green Flutter analysis job, a successful AAR build, or a compiled APK alone is not a release sign-off. No release is to be published until the existing signing certificate, package identity, backend configuration and device behavior have been verified.

## 2. Protected project decisions

- Android application ID remains `com.hightechentertainment.app`.
- Preserve the existing production signing key/certificate and signing configuration. Never generate a replacement production key.
- Preserve the existing Supabase project, database, storage buckets, edge functions and RLS policies unless a separately reviewed migration is proven necessary.
- Keep production credentials out of source control, logs, test reports and client-facing error messages.
- Preserve the existing Compose launcher/fallback until the alternative UI passes parity and device tests.
- Do not make the Flutter/native hybrid the default launcher solely because it compiles.
- Keep this work Android-only. Do not introduce Windows or iOS targets into this milestone.
- Do not publish, tag or merge a release candidate as production-ready while any mandatory gate is red.

## 3. Current verified engineering baseline

The active integration proposal is [PR #204](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/204), a draft and not merged or released.

What the latest run proves:
- Flutter dependency resolution, analysis and widget tests passed.
- Flutter module AAR generation passed.
- CodeQL Java/Kotlin and JavaScript/TypeScript jobs passed.
- Android unit tests failed on both API 34 and API 35 at `HteFlutterMediaBridgeUrlPolicyTest.acceptsDirectSecureHostedVideoFiles` (assertion at test line 10).
- Because unit tests failed, instrumentation compilation/execution, lint and release compile stages were skipped.
- Physical-device validation has not been demonstrated.
- No production APK was published by this run.

Immediate first repair: inspect the URL-policy implementation and its test fixture together, determine whether the test expectation or accepted-host/file-extension policy is wrong, make the smallest justified correction, and add boundary cases. Do not weaken the policy merely to make the test green.

## 4. Recommended technical architecture

### 4.1 One source of truth per capability
Use the native Android host and Media3 service as the single playback authority. Flutter UI, if retained, must call the same native playback/session API rather than owning a second independent player or queue. Use one catalogue repository contract and one stable media identifier across UI, queue, download metadata and analytics.

### 4.2 Layered architecture and state
Follow Android's recommended separation:
- UI: Compose or Flutter presentation, design system, navigation, loading/empty/error states.
- Presentation state: screen-level ViewModels/state holders, immutable UI state, lifecycle-aware collection.
- Domain: use cases for play, queue, download, favourite, search, authentication and catalogue actions where shared logic merits it.
- Data: repositories for Supabase, local persistence, media session and downloads.
- Platform: Media3, Android DownloadManager/Media3 DownloadService, intents, notifications and permissions.

Use unidirectional data flow, repositories, Kotlin coroutines/Flow and lifecycle-aware state collection. Do not let composables/widgets call Supabase or raw platform services directly. Keep interfaces small and testable.

### 4.3 Flutter integration decision
Flutter officially supports adding a module to an existing Android app as a Gradle subproject or AAR. The AAR route is a reasonable isolation strategy for this project because the direct plugin integration conflicted with the existing Android Gradle/Kotlin toolchain. Retain it only if the complete native host build, runtime, plugin registration, auth callback, media bridge, memory use and device tests pass. Otherwise prefer the stable Compose implementation and move UI improvements into Compose rather than shipping a fragile dual-framework app.

Do not maintain two complete parallel implementations of every screen. Select one production UI owner after the parity evaluation and retire unused preview paths only after migration evidence is complete.

## 5. UI and UX completion specification

### Visual system
- Apply the approved HTE Universe black / metallic gold / silver / white identity consistently.
- Use the approved logo assets; do not recreate or substitute the logo without approval.
- Establish reusable typography, spacing, radii, elevation, icon sizing, motion and color tokens.
- Use real artwork/posters and meaningful fallback states; no broken image placeholders or generic paper icons.
- Keep the home screen focused: greeting/profile, search, favourites, category filters, featured content, playlists/releases and persistent mini-player.
- Make the mini-player compact, visible above bottom navigation, and consistent across screens.
- Use consistent top bars, bottom navigation, back behavior, loading skeletons, empty states, retry actions and friendly error messages.
- Remove visual clutter, oversized overlays and unnecessary animations. Animations must not block input or cause jank.

### Required screens and journeys
1. First launch, splash and app restoration.
2. Home, search and catalogue browsing.
3. Artist, album, playlist, release and track detail.
4. Audio playback, queue, shuffle, repeat, seek and favourites.
5. Video catalogue, poster selection, video playback and orientation changes.
6. Downloads: queued, downloading, paused/failed, completed, play offline, remove and retry.
7. Profile, settings, equalizer and playback preferences.
8. Sign-in, Google OAuth, callback/deep link, session restore, sign-out and account errors.
9. AI voice assistant: permission/request state, listening/thinking/speaking states, interruption, timeout, retry and friendly fallback.
10. Network loss, slow network, empty catalogue, expired session and backend outage.

### UX rules
- Every tappable item has a clear purpose, adequate touch target and accessible label.
- Search must remain present and useful, with clear, recent and no-results states.
- Buttons must never be decorative or silently inert.
- Every asynchronous action must show progress and a final success/failure state.
- Preserve scroll position and playback state when navigating back.
- No raw stack traces, HTTP response bodies, tokens or internal function names in customer-facing messages.
- Respect Android system back, notification shade, audio focus, headset disconnect and app lifecycle.

## 6. Functional defect register and completion work

| Area | Known reported problem / risk | Required fix and proof |
|---|---|---|
| Splash/branding | Logo/casing reappeared or disappeared inconsistently; splash assets/animation regressed | Verify exact approved asset, crop/scale, light/dark backgrounds, startup timing and no unwanted player controls; screenshot test |
| UI/overlays | AI dialog/overlay too large or broken | Responsive width constraints, insets, keyboard behavior, dismiss/back behavior and compact layout tests |
| Catalogue art | Video thumbnails missing | Validate image URL mapping, poster extraction/metadata, caching, placeholder and retry; test real catalogue records |
| Video | Videos sometimes play as audio or player looks plain | Route only video media to video surface; verify MIME/container/codec, native Media3 PlayerView, surface lifecycle, orientation and audio/video sync |
| Spotify | Links do not play in app | Use supported Spotify embed/app handoff; never treat a Spotify webpage as a direct audio stream; communicate external-app fallback clearly |
| YouTube | Many URLs rejected | Parse supported YouTube URL forms and IDs; use official YouTube playback/handoff approach and poster fallback; do not scrape streams or bypass platform restrictions |
| Downloads | Download list/progress/offline lifecycle incomplete | One persistent download authority; show progress, cancel/retry/remove, storage errors and offline playback; validate only rights-cleared HTE-hosted assets |
| Mini-player | Hidden behind navigation | Reserve bottom inset, shared shell layout and screen-level screenshot tests |
| OAuth | Google sign-in returns to browser instead of app | Verify manifest intent filters, redirect allowlist, PKCE, callback activity routing and session restore using real device OAuth flow |
| Supabase | URL/project identity concerns; production data must remain intact | Confirm runtime project identity without exposing secrets; validate RLS for anonymous/authenticated roles; test only approved non-destructive reads/writes |
| AI voice | ElevenLabs/function errors; internal errors visible | Trace request/response contract, auth, timeout, quota, cancellation and retry; server-side secrets only; map failures to safe messages |
| Settings | Preferences and controls need reliable persistence | DataStore-backed settings, validation, reset behavior and process-restart tests |
| Performance | Low-memory/Android Go devices are important | Profile cold start, memory, image loading, scrolling, playback and background use on low/mid-tier physical devices |

Treat this register as a list of reported issues and risks, not a claim that every defect has been reproduced in the current branch. Reproduce and attach evidence before changing unrelated code.

## 7. Media, provider and backend rules

### Audio
- Media3 ExoPlayer + MediaSessionService remains the playback engine.
- Correctly handle audio focus, noisy/headphone disconnect, calls, media buttons, notification controls, queue changes, resume and process recreation.
- Verify formats and server response headers; reject unsupported or non-media URLs with a helpful message.
- Never pass provider webpages into ExoPlayer as if they were media files.

### Video
- Use a video-capable Media3 surface for direct hosted video.
- Validate content type and supported codecs/container before starting playback.
- YouTube must use the official permitted playback/handoff integration. Spotify must use its supported embed/app experience. Do not scrape, proxy or download third-party protected streams.

### Downloads
- Download only HTE-owned or explicitly licensed media.
- Persist stable media IDs and metadata, handle duplicate requests, retries, cancellation, insufficient storage, network changes and app restart.
- Prefer Media3 DownloadService/DownloadManager for streaming/offline media use cases where appropriate; use Android DownloadManager only where its limitations and lifecycle fit the requirement.
- A completed download must be playable offline and removable from the app.

### Supabase and secrets
- Keep only public/publishable client configuration in the app; never embed service-role keys or provider private keys.
- Enforce authorization with RLS, not UI visibility alone.
- Test anonymous read, authenticated read/write, owner-only operations and denied cross-user access.
- Validate OAuth redirect URI, PKCE and Android deep-link ownership.
- Never run destructive SQL or alter production policies without a reviewed migration, backup/rollback plan and explicit approval.

## 8. Familiar developer and tool roster

These are the project's recommended collaborators/tools and their specific responsibilities. A tool being listed does not mean it is currently connected, enabled, paid for or has completed a review.

| Familiar | Role in HTE completion | What it should do | Required guardrail |
|---|---|---|---|
| ChatGPT (GPT-6) | Technical lead, planner and integration coordinator | Maintain defect register, design decisions, implementation tasks, review evidence and release checklist | Must not claim tests passed without CI/device evidence |
| Gemini / Android Studio agent | Independent Android/Kotlin/Compose reviewer | Audit Gradle, Kotlin, Compose UI, Android lifecycle, Media3 and runtime logs; propose focused fixes | Review output; do not let it rewrite protected identity/config |
| GitHub Copilot | Implementation agent | Apply small scoped changes, refactor safely, add tests and iterate on build failures | Human/PR review; no blind broad rewrites |
| CodeRabbit | Pull-request reviewer | Review diffs for correctness, regressions, security, test gaps and maintainability | Treat comments as hypotheses; reproduce and validate |
| SonarQube Cloud | Static analysis and maintainability | Detect code smells, bugs, security hotspots and enforce quality gate | Configure Android/Kotlin coverage and avoid treating score as proof of runtime correctness |
| GitGuardian / ggshield | Secret scanning | Scan commits and CI changes for exposed credentials and certificates | Revoke/rotate confirmed exposed secrets; do not print secret values |
| Codecov | Coverage reporting | Publish unit/integration coverage and highlight untested changes | Coverage percentage is not a quality guarantee |
| GitHub Actions | CI gate and build provenance | Flutter analyze/test, Android unit tests, instrumentation, lint, release compile, artifact/report upload | PR checks required; publishing disabled for feature branches |
| CodeQL | Static security analysis | Scan Java/Kotlin and JS/Dart where supported/configured | Fix actionable findings and review exclusions |
| Firebase Test Lab | Device matrix testing | Run instrumentation/Robo tests across Android versions and device models | Confirm available device matrix, quotas and pricing before scheduling |
| Supabase | Backend/data/auth platform | Verify auth, RLS, storage, edge function contracts and logs | No production mutation without approved plan |
| ElevenLabs | Voice generation/voice agent provider | Verify voice API contract, latency, authentication, quota and graceful failure | Private API keys only on trusted server side |
| Composio | Workflow integration/orchestration | Coordinate connected developer tools and task handoffs where supported | Verify connected account permissions; avoid uncontrolled production actions |
| Android Studio Profiler / Macrobenchmark | Runtime/performance evidence | Measure startup, scrolling, memory, CPU, frame timing and key journeys | Benchmark release-like builds on physical devices |
| OWASP MASVS / MASTG | Mobile security baseline | Review storage, crypto, auth, network, platform, code quality and privacy | Security sign-off must include manual checks, not scanners alone |

### Developer collaboration workflow
1. ChatGPT writes a narrowly scoped issue/task with expected behavior and test cases.
2. Copilot implements only that scope in a feature branch.
3. Gemini performs an independent Android-focused review.
4. CodeRabbit reviews the pull request diff.
5. CI runs unit, widget, instrumentation, lint, CodeQL, secret scanning and coverage.
6. SonarQube/Codecov report quality and coverage where configured.
7. A human reviews the actual diff, test reports and risk before merge.
8. Device testing confirms real playback, auth, downloads and UX.
9. Release owner verifies signer, package, version, artifact hash and rollback path.

## 9. Research-backed standards

The plan follows the following primary-source guidance:
- Android architecture: layered UI/data separation, repositories, unidirectional data flow, coroutines/Flow, ViewModels, lifecycle-aware collection and testable state.
- Android quality: startup responsiveness, stable rendering, no ANRs, current platform compatibility, battery/background behavior and production build hygiene.
- Jetpack Compose: semantics-based UI tests, accessibility labels, touch targets and screen-reader behavior.
- Performance: Macrobenchmark and Baseline Profiles for startup and critical user journeys.
- Media3: ExoPlayer, MediaSessionService, audio focus, media controls and background playback.
- Flutter: official add-to-app module/AAR approach, with ABI and plugin compatibility constraints.
- Supabase: JWT-based auth, PKCE/deep links and RLS-based authorization.
- OWASP: MASVS/MASTG mobile security testing baseline.
- Firebase Test Lab: device matrices and instrumentation test evidence.

## 10. Execution sequence and mandatory gates

### Phase 0 — Stabilize the branch
- [ ] Inspect and repair the failing direct-video URL-policy test without weakening URL safety.
- [ ] Add positive and negative URL tests: HTTPS allowed host, HTTP rejected, provider page rejected, unsupported extension rejected, query/fragment handling, malformed URI, redirect/host edge cases.
- [ ] Re-run Flutter analyze and widget tests.
- [ ] Re-run Android API 34 and 35 unit tests.

**Gate:** all unit/widget checks pass on both matrix legs.

### Phase 1 — Prove the Android host
- [ ] Complete Flutter AAR integration.
- [ ] Compile instrumentation tests.
- [ ] Run API 34 and API 35 emulator instrumentation.
- [ ] Run debug and release lint.
- [ ] Assemble unsigned release variant (compile-only).
- [ ] Verify manifest exported components, permissions, deep links and ABI support.
- [ ] Confirm Compose fallback and Flutter route both launch without crashes.

**Gate:** CI green for AAR, host build, instrumentation and lint.

### Phase 2 — Finish core media
- [ ] Audio: queue, seek, previous/next, shuffle/repeat, background, notification, audio focus, interruptions and resume.
- [ ] Video: poster, correct video rendering, audio/video sync, rotation, lifecycle and error states.
- [ ] Provider handling: YouTube/Spotify permitted handoff and clear UX.
- [ ] Downloads: persistence, progress, retry, cancel, remove and offline playback.

**Gate:** automated tests plus manual device test for every media journey.

### Phase 3 — Finish account and AI
- [ ] OAuth callback and PKCE on actual Android devices.
- [ ] Session restore, logout and expired-session recovery.
- [ ] RLS checks for each data operation.
- [ ] AI voice success, timeout, permission denial, network loss, quota, cancel and fallback tests.
- [ ] Confirm no private provider credentials in APK or logs.

**Gate:** auth and AI scenarios pass without exposing secrets or raw errors.

### Phase 4 — UI/UX polish and accessibility
- [ ] Capture baseline screenshots for every screen.
- [ ] Apply approved HTE design tokens and brand assets consistently.
- [ ] Fix layout insets, keyboard overlap, mini-player/nav overlap and dialog sizing.
- [ ] Add Compose semantics/Flutter semantics and meaningful content descriptions.
- [ ] Test TalkBack, touch target sizes, font scaling, contrast, dark theme and system navigation.
- [ ] Test empty, loading, offline, error and success states.
- [ ] Confirm search, catalogue, profile and settings are fully functional.

**Gate:** screen-by-screen checklist and accessibility pass; no known blocking visual defects.

### Phase 5 — Performance and security
- [ ] Macrobenchmark cold/warm startup and core navigation.
- [ ] Generate and validate Baseline Profile if performance data justifies it.
- [ ] Profile memory, CPU, image loading and scrolling on low-end device.
- [ ] Test Doze/background playback, battery and network transitions.
- [ ] Complete OWASP MASVS/MASTG risk-based review.
- [ ] Run CodeQL, dependency audit, secret scan and static quality gate.

**Gate:** no unresolved critical/high security issue; no crash/ANR or severe performance regression.

### Phase 6 — Physical-device acceptance and release
Test at minimum:
- [ ] Android 14 Go / low-memory representative device (itel A50 class).
- [ ] Mid/high-tier Android device (iQOO F5 class).
- [ ] Infinix Smart/Hot class device.
- [ ] Wi-Fi, mobile data, poor network, offline and reconnect.
- [ ] Incoming call/notification, Bluetooth/headphone disconnect, app background/foreground and process death.
- [ ] Fresh install, upgrade install, sign-in, sign-out and existing user data.
- [ ] APK signer matches the preserved production certificate.
- [ ] Package ID remains unchanged.
- [ ] Version/versionCode explicitly approved.
- [ ] Release APK hash and artifact retained; rollback to prior stable release documented.

**Final gate:** all above checks pass, device report is reviewed, no critical/high blocker remains, and release owner explicitly approves publication.

## 11. Definition of done

HTE Universe is ready only when:
- The app installs and upgrades without changing its package identity or signing certificate.
- Main navigation, search, catalogue, audio, video, downloads, auth, settings and AI voice journeys work end-to-end.
- Media playback behaves correctly in foreground/background and during interruptions.
- UI is consistent with approved branding, responsive to small screens and accessible.
- Backend authorization is enforced and secrets are not exposed.
- CI is green on supported Android API matrix, instrumentation and lint.
- Physical-device tests pass on low- and mid/high-tier devices.
- Security, performance and release evidence are attached to the release candidate.
- Production release is intentionally approved; a draft PR or test APK is never described as a public release.

## 12. Source links

- [Android architecture recommendations](https://developer.android.com/topic/architecture/recommendations)
- [Android core app quality guidelines](https://developer.android.com/docs/quality-guidelines/core-app-quality)
- [Compose UI testing](https://developer.android.com/develop/ui/compose/testing)
- [Compose accessibility testing](https://developer.android.com/guide/topics/ui/accessibility/testing)
- [Macrobenchmark](https://developer.android.com/topic/performance/benchmarking/macrobenchmark-overview)
- [Baseline Profiles](https://developer.android.com/topic/performance/baselineprofiles/create-baselineprofile)
- [Media3 playback app](https://developer.android.com/media/implement/playback-app)
- [MediaSessionService background playback](https://developer.android.com/media/media3/session/background-playback)
- [Media3 downloads](https://developer.android.com/media/media3/exoplayer/downloading-media)
- [Flutter add-to-app](https://docs.flutter.dev/add-to-app)
- [Flutter Android AAR integration](https://docs.flutter.dev/add-to-app/android/project-setup)
- [Supabase Android Kotlin quickstart](https://supabase.com/docs/guides/getting-started/quickstarts/kotlin)
- [Supabase Kotlin deep links and PKCE](https://supabase.com/docs/reference/kotlin/initializing)
- [OWASP MAS project](https://owasp.org/projects/mobile-application-security)
- [OWASP MASTG testing](https://mas.owasp.org/MASTG/0x04b-Mobile-App-Security-Testing/)
- [Firebase Test Lab Android](https://firebase.google.com/docs/test-lab/android/get-started)
- [GitHub Copilot agent mode](https://docs.github.com/en/copilot/how-tos/copilot-in-the-ide/use-copilot-agents/use-agent-mode)
- [GitGuardian ggshield](https://docs.gitguardian.com/internal-repositories-monitoring/ggshield/getting_started)
- [Codecov quick start](https://docs.codecov.com/docs/quick-start)

---
**Status:** Research and plan documented. Implementation remains in progress. PR #204 is a draft; current Android unit-test failure is an open blocker. No production release is approved by this document.
