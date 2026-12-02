# HTE Universe Android App — Research-Backed Completion Plan

**Research checked:** 2 December 2026  
**Scope:** Android phones first. Windows and desktop targets are excluded.  
**Working implementation:** PR #204 — [Android-only Flutter + Jetpack integration](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/204)  
**Status:** Plan and remediation work in progress. This is not a release approval.

## 1. Executive decision

Finish HTE Universe as one Android application with one package identity and one authoritative media engine. Keep the existing Jetpack Compose + AndroidX Media3 foundation responsible for Android lifecycle, audio playback, background playback, notifications, media sessions and direct hosted video. Continue evaluating Flutter as a shared presentation layer only after its Android AAR integration is stable and feature parity is proven.

Do not replace working native features merely to make the UI cross-platform. Do not introduce a second player, second download engine, duplicate catalogue source of truth, or second production app identity.

Protected invariants:
- Application ID remains `com.hightechentertainment.app`.
- Existing signing certificate and private signing configuration remain unchanged.
- Existing Supabase production project, schema, access policies and production data remain unchanged unless a separately reviewed migration is approved.
- No Supabase service-role key or other server secret is embedded in the APK.
- Compose remains the safe launcher/fallback until the Flutter experience passes all gates.
- No production release is published from a feature branch or before device validation.

## 2. What we know is failing or incomplete

This register separates observed evidence from items that still require hands-on verification.

| Area | Evidence / current gap | Required outcome |
|---|---|---|
| Android build gate | Latest PR #204 workflow run 46764679638 failed on both API 34 and API 35 at `:app:testDebugUnitTest`. The failing test is `HteFlutterMediaBridgeUrlPolicyTest.acceptsDirectSecureHostedVideoFiles`; 1 of 76 native unit tests failed. | Fix URL parsing and rerun the full Android matrix. |
| Flutter module integration | Flutter analysis/widget tests passed and Flutter AAR generation passed in the same run. | Prove the AAR is consumed by the real Android host through unit, instrumentation, lint and release compile checks. |
| UI/UX parity | Flutter interface is currently a preview entry point; Compose remains the default launcher. | Audit every screen and user journey, then choose one production shell only after parity and device evidence. |
| Audio playback | Flutter-to-Media3 bridge and queue/control mapping exist. | Verify real catalogue items, metadata/artwork, queue ordering, seeking, shuffle/repeat, Bluetooth/headset controls, lock-screen controls, audio focus, interruptions and playback resumption. |
| Video | Native Media3 activity handles direct hosted video; YouTube uses official app/browser handoff. | Verify aspect ratio, orientation, lifecycle, subtitles where supported, errors and return-to-catalogue. Never treat a YouTube watch page as a direct media file. |
| Downloads | Android DownloadManager bridge and progress events exist; saved-download management is not yet complete in the Flutter UI. | Add a complete downloads screen: active, paused/cancelled, failed, completed, open/play, retry, delete, storage and offline states. |
| Authentication | Native Supabase deep-link handling is retained and Flutter Activity is registered for the callback. | Test Google OAuth, magic links, password reset, expired links, app-not-installed/browser return, process recreation and sign-out on physical devices. |
| AI voice | Earlier reports include backend function errors and overly large dialog/overlay. | Test the full request/response path, timeout, permissions, network loss, empty response, provider failure and safe fallback; show short, actionable user-facing errors. |
| Media provider links | Spotify and YouTube links have different playback rules from HTE-hosted files. | Use provider-approved embed/app handoff. Do not download or re-stream third-party provider content. |
| Device quality | App has been used on Android 14 Go and other Android phones, but no current PR #204 device test evidence exists. | Test at least one low-memory Android Go device and one current mid-range/high-performance phone, plus emulator API coverage. |
| Release readiness | PR #204 remains an open draft; no release was published by this PR. | All checks green, signer identity verified, release candidate installed and tested, rollback package retained. |

### Newly isolated CI defect

The failed test exercises a secure video URL containing a query token. The URL policy derived the extension from Android's decoded `lastPathSegment`, which can mishandle signed CDN paths. The implementation has now been changed on PR #204 to derive the extension from the parsed URI path separately from the query string. This is a targeted code change, **not yet a verified fix**; the next CI run must prove it.

## 3. Recommended technical architecture

### Android host and UI

- Keep one Android application and one package.
- Keep native Android lifecycle, permissions, intents, app links, notifications and foreground services in Kotlin.
- Use Jetpack Compose for stable Android-native screens and fallback.
- Keep Flutter in the Android add-to-app/AAR model while the integration is evaluated. Avoid applying Flutter's Gradle plugin directly to the production host if it reintroduces the existing AGP/Kotlin conflict.
- Enforce one design system: HTE black, metallic gold, silver, white and neutral grey; consistent typography, spacing, iconography, motion and component states.
- Use ViewModels, immutable UI state, repositories and unidirectional data flow. UI components should not call Supabase or platform APIs directly.

Android's architecture guidance recommends distinct UI and data layers, repositories, unidirectional data flow, lifecycle-aware state collection and a single-activity approach for modern apps. Apply the principles incrementally; do not force a disruptive rewrite. See [Android app architecture](https://developer.android.com/topic/architecture) and [architecture recommendations](https://developer.android.com/topic/architecture/recommendations).

### Media ownership

- Existing Media3 `MediaSessionService` remains the single audio playback authority.
- Flutter talks to it through the narrow platform bridge; Flutter must not instantiate a second ExoPlayer.
- Use Media3's supported session/controller model for lock-screen and external controls.
- Keep video playback in a lifecycle-aware native Media3 player screen for direct HTE-hosted files.
- Use Android DownloadManager or a deliberate Media3 offline-download implementation consistently; do not create competing download managers.
- Persist media IDs, queue state and download metadata safely. Do not persist short-lived signed URLs as durable identifiers.

See [Media3 background playback](https://developer.android.com/media/media3/session/background-playback), [ExoPlayer setup](https://developer.android.com/media/media3/exoplayer/hello-world) and [Media3 network/caching guidance](https://developer.android.com/media/media3/exoplayer/network-stacks).

### Supabase and authentication

- Keep the existing production Supabase project.
- Use the public/publishable client key in the app; enforce authorization with database policies and server-side functions.
- Verify deep links and PKCE configuration against the current Kotlin client and Flutter client. Avoid two independent auth sessions that disagree about the signed-in user.
- Add clear session-expiry and offline states; never log access tokens, refresh tokens or personal data.
- Test every callback path on real Android devices.

References: [Supabase Kotlin initialization and deep links](https://supabase.com/docs/reference/kotlin/initializing) and [native mobile deep linking](https://supabase.com/docs/guides/auth/native-mobile-deep-linking).

### YouTube and Spotify boundaries

- YouTube content should use the official embedded player where embedding is supported, or hand off to the official YouTube app/browser. A YouTube page URL is not a downloadable MP4 URL.
- Spotify integration should use the official Spotify Android App Remote/authorization model or an approved Spotify embed/link. It controls playback in the Spotify app with user authorization; it is not a replacement for Spotify's own player and does not grant permission to extract or download tracks.
- HTE-owned files may use HTE's direct playback/download pipeline only when rights and hosting permissions are confirmed.

References: [YouTube IFrame Player API](https://developers.google.com/youtube/iframe_api_reference), [Spotify Android SDK](https://developer.spotify.com/documentation/android) and [Spotify Developer Policy](https://developer.spotify.com/policy).

## 4. UI and UX completion specification

The UI audit must cover every screen, dialog, overlay, navigation path and error state—not just the home screen.

### Core navigation and visual system

1. Home: compact greeting/profile area, persistent search, category filters, featured releases and clear content hierarchy.
2. Browse/catalogue: searchable music and video catalogue with artwork, artist, duration, media type and availability.
3. Player: compact mini-player above navigation; full player with artwork, progress, queue, shuffle/repeat and clear loading/error states.
4. Video: proper 16:9 presentation, visible controls, orientation handling, safe-area handling and reliable back navigation.
5. Library: favourites, history, playlists and a real downloads manager.
6. Profile/settings: account status, privacy, playback preferences, equalizer only where functional, storage/download controls, app version and update flow.
7. AI assistant: compact, dismissible interface that never obscures primary navigation; permission and failure explanations must be understandable.
8. Authentication: consistent sign-in, registration, reset, verification, loading and signed-out screens.

### Required UX behaviours

- Every tap target has a clear purpose and accessible label.
- Search remains available and works across the supported catalogue.
- Loading, empty, offline, permission-denied, expired-session and retry states are designed—not blank screens.
- Mini-player never sits behind the bottom navigation or system bars.
- Back navigation preserves sensible screen and playback state.
- Artwork and video thumbnails have placeholders, loading states and broken-image fallbacks.
- Motion is restrained and does not delay task completion.
- Layouts support small phones, larger phones, font scaling, landscape video and system insets.
- Use TalkBack semantics, adequate contrast, scalable text and touch targets.
- Do not display raw stack traces, HTTP codes, SQL errors, function names or provider secrets to customers.

### Visual QA method

Create approved reference screenshots for home, browse, player, video, downloads, sign-in and settings. Run screenshot/golden tests at fixed device sizes and compare changes in pull requests. Use Compose semantics tests for functional accessibility and UI interactions. Android recommends Compose UI tests and screenshot testing for verifying layout behaviour and visual regressions.

References: [Compose UI testing](https://developer.android.com/develop/ui/compose/testing), [Android screenshot testing](https://developer.android.com/training/testing/ui-tests/screenshot) and [Core app quality guidelines](https://developer.android.com/docs/quality-guidelines/core-app-quality).

## 5. Toolchain and reviewer roles

Use tools for specific jobs; avoid running several AI agents that independently rewrite the same files.

| Tool / specialist | Assigned responsibility | Evidence required |
|---|---|---|
| Android Studio + Kotlin/Jetpack Compose | Native Android implementation, profiler, layout inspector, emulator and device debugging | Repro steps, profiler trace, build/test result |
| AndroidX Media3 | Audio/video engine, session, notification and media controls | Playback and lifecycle test results |
| Flutter/Dart + official AAR add-to-app | Shared UI module, only while host integration remains stable | Flutter analyze/tests and AAR host build |
| Supabase | Existing backend/auth integration | Auth flow tests, RLS/policy review, no service-role key in APK |
| GitHub Actions | Reproducible CI across API levels, build artifacts and release gates | Green workflow runs and retained reports |
| Gemini | Independent architecture, UX and regression audit; propose fixes, not unreviewed bulk edits | Findings with file/line evidence and test proposal |
| GitHub Copilot | Apply narrowly scoped implementation changes after the fix is agreed | Small PRs with tests |
| CodeRabbit | Pull-request review for logic, security, regressions and maintainability | All critical/high findings addressed or justified |
| GitHub CodeQL | Static security analysis for supported Kotlin/Java and other configured languages | No unresolved high/critical alerts |
| SonarQube Cloud | Maintainability, duplication, code smells and quality trend | Quality gate passes; baseline documented |
| GitGuardian | Detect accidentally committed secrets | No active secrets; rotate any exposed credential |
| Codecov | Coverage trends and changed-code coverage | Coverage report; tests cover new bridge/policy logic |
| Firebase Test Lab | Run Android tests on representative physical-device models and OS versions | Device matrix results and captured failures |
| Figma | Maintain the approved design system and reference screens | Screen references and component tokens |
| Maestro or Android UI Automator | Repeat end-to-end user journeys on real/emulated Android devices | Reproducible journey reports and screenshots |
| OWASP MASVS/MASTG | Mobile security checklist and test method | Risk-based security assessment and remediation log |

AI review is advisory, not proof. A reviewer must cite the exact code path and reproduce the problem. Only one implementation branch should own a given fix.

## 6. Ordered implementation plan and exit gates

### Gate 0 — Protect and baseline

- Freeze the existing package ID, signing identity, production backend and public release.
- Record current main-branch build and known production APK signer/version.
- Inventory all screens, navigation routes, Supabase tables/functions, media sources and feature flags.
- Capture current app screenshots and a reproducible issue list.
- Keep PR #204 draft until the host build and tests are green.

**Exit:** protected invariants documented; baseline reproducible.

### Gate 1 — Make the Android build trustworthy

- Rerun Flutter analysis and widget tests.
- Rerun AAR generation.
- Verify the signed-URL extension parsing change with positive and negative tests: query strings, fragments, encoded paths, uppercase extensions, malformed URLs, HTTP rejection, provider pages and host spoofing.
- Run native unit tests on API 34 and 35; add the current Android API level.
- Compile instrumentation tests, run emulator tests, run debug/release lint and assemble an unsigned release compile artifact.
- Ensure CodeQL and secret scanning complete.

**Exit:** all required checks pass on the same commit; no skipped mandatory validation step.

### Gate 2 — Stabilize core media

- Validate audio queue, seek, shuffle, repeat, metadata, artwork, headset/Bluetooth and system controls.
- Validate background playback through screen lock, app switch, notification interruption, call interruption and process recreation.
- Validate direct HTE-hosted video playback and YouTube handoff separately.
- Complete download list, progress, cancel, retry, delete, offline playback and storage failure paths.
- Add regression tests for every reproduced playback/download bug.

**Exit:** every media journey passes on emulator and physical devices; no audio/video cross-routing.

### Gate 3 — Authentication, backend and AI

- Test Google OAuth and Supabase callback handling, magic links, password reset, expired callbacks and logout.
- Verify one consistent auth state between native and Flutter surfaces.
- Verify Row Level Security and user-scoped data; confirm no server secret in app resources, logs or build outputs.
- Test AI voice success, timeout, denial, provider outage, no speech, network loss and cancellation.
- Convert technical failures into friendly, actionable messages while retaining redacted diagnostics for developers.

**Exit:** auth and backend journeys pass with no credential leakage or cross-user data access.

### Gate 4 — UI/UX parity and accessibility

- Audit every screen against the specification in section 4.
- Standardize typography, spacing, gold/black/silver tokens, icons, buttons, cards, sheets and navigation.
- Fix mini-player/nav overlap, oversized AI overlay, missing thumbnails, inconsistent player surfaces and broken back navigation.
- Add screenshot/golden tests and Compose semantics tests.
- Run TalkBack, large font, contrast, landscape and small-screen checks.

**Exit:** no P0/P1 usability or accessibility defects; approved visual references match the implementation.

### Gate 5 — Performance, compatibility and security

- Profile cold start, home rendering, search, scrolling, image loading, playback start and memory use.
- Optimize image caching and list rendering; use Baseline Profiles/Macrobenchmark only after measuring a baseline.
- Test low-memory Android Go and representative Android 14/15/16 devices.
- Run OWASP MASVS/MASTG checks for storage, authentication, network, platform, code, resilience and privacy.
- Test offline/intermittent connectivity and permission revocation.

**Exit:** no reproducible crash, ANR, data-loss or critical/high security issue; performance budgets agreed and met.

### Gate 6 — Release candidate and controlled rollout

- Check current Google Play target API policy. As of 2 December 2026, Google Play's stated requirement from 31 August 2026 is Android 16 / API 36 or higher for new apps and updates. Verify the actual Gradle target SDK and migration behaviour before submission.
- Build a signed candidate only through the protected release workflow.
- Verify application ID, version code/name, certificate fingerprint and APK/AAB contents against the known production identity.
- Install over the existing app without data loss; test fresh install and upgrade.
- Complete physical-device acceptance and rollback rehearsal.
- Publish only after explicit release approval.

**Exit:** signed artifact verified, all mandatory checks green, physical-device acceptance recorded, rollback plan ready.

Reference: [Google Play target API level requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en).

## 7. Device acceptance matrix

Minimum practical test matrix:

- Android 14 Go / low-memory device: startup, sign-in, search, scrolling, audio, video, downloads, memory pressure and background behaviour.
- Android 14/15 mainstream phone: complete end-to-end journeys and upgrade install.
- Android 16 device/emulator: current target-SDK behaviour, permissions, notifications, foreground service and compatibility.
- API 34 and API 35 emulators: regression coverage until support policy changes.
- One different OEM skin: verify battery restrictions, background playback and deep links.

The user's previously reported devices are useful candidates, but none should be treated as having passed the current PR until the current build is installed and the test checklist is completed.

## 8. Release acceptance checklist

- [ ] Flutter analyze and tests pass.
- [ ] Flutter AAR generation passes.
- [ ] Android unit tests pass on the required API matrix.
- [ ] Android instrumentation tests pass.
- [ ] Debug and release lint pass.
- [ ] Unsigned release compile passes.
- [ ] CodeQL and secret scanning pass.
- [ ] Media, auth, download and AI end-to-end journeys pass.
- [ ] Screenshot and accessibility checks pass.
- [ ] Low-memory and current Android device checks pass.
- [ ] OWASP mobile security review has no unresolved critical/high issue.
- [ ] App ID and signing certificate match the production baseline.
- [ ] Upgrade installation preserves user data.
- [ ] Release artifact and rollback artifact are verified.
- [ ] Explicit release approval recorded.

## 9. Research references

1. Android Developers — [Guide to app architecture](https://developer.android.com/topic/architecture)
2. Android Developers — [Architecture recommendations](https://developer.android.com/topic/architecture/recommendations)
3. Android Developers — [Media3 background playback](https://developer.android.com/media/media3/session/background-playback)
4. Android Developers — [Media3 ExoPlayer](https://developer.android.com/media/media3/exoplayer/hello-world)
5. Android Developers — [Compose testing](https://developer.android.com/develop/ui/compose/testing)
6. Android Developers — [Screenshot testing](https://developer.android.com/training/testing/ui-tests/screenshot)
7. Android Developers — [Core app quality](https://developer.android.com/docs/quality-guidelines/core-app-quality)
8. Android Developers — [Baseline Profiles](https://developer.android.com/codelabs/android-baseline-profiles-improve)
9. Supabase — [Kotlin client initialization and deep links](https://supabase.com/docs/reference/kotlin/initializing)
10. Supabase — [Native mobile deep linking](https://supabase.com/docs/guides/auth/native-mobile-deep-linking)
11. Google for Developers — [YouTube IFrame Player API](https://developers.google.com/youtube/iframe_api_reference)
12. Spotify — [Android SDK](https://developer.spotify.com/documentation/android)
13. Spotify — [Developer Policy](https://developer.spotify.com/policy)
14. OWASP — [Mobile Application Security Verification Standard](https://mas.owasp.org/MASVS/)
15. OWASP — [Mobile Application Security Testing Guide](https://mas.owasp.org/MASTG/)
16. GitHub — [CodeQL build options for Java/Kotlin](https://docs.github.com/en/code-security/reference/code-scanning/codeql/build-options-for-compiled-languages)
17. Google Play — [Target API level requirements](https://support.google.com/googleplay/android-developer/answer/11926878?hl=en)

---

**Decision rule:** no “ready” or “fixed” status is allowed based only on code changes, an AI review, a Flutter test, or a successful CI subset. HTE Universe is ready only when every required release gate is evidenced on the same candidate and the candidate passes physical Android device acceptance.
