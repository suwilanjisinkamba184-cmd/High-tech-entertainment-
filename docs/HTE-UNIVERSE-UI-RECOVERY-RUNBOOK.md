# HTE Universe — Flutter-only validation and rollback runbook

## Purpose

This runbook describes the current HTE Universe architecture and its correction-first validation sequence for PR #239.

**Permanent architecture rule:** Flutter is the only user-facing application UI and navigation layer. Do not restore or recreate any native Jetpack Compose UI file, screen, Activity, navigation destination, dependency, plugin or fallback. Kotlin is limited to Android platform services, Media3 playback surfaces, voice/media bridges, permissions, notifications, secure storage and downloads.

## Current integration state

- Integration PR: [#239 — HTE Universe recovery](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/239)
- The Android manifest launches `.HteFlutterActivity`, which hosts Flutter.
- The legacy Compose presentation screens and dependencies are removed from the current branch. PR validation includes `.github/scripts/verify-hte-flutter-only-ui.sh`, which rejects reintroduced Compose UI code/dependencies and a non-Flutter launcher.
- Flutter owns Home, Discover, Videos, Library, Account, Settings, Member Centre, Founder Studio and HTE Assistant routes.
- YouTube playback uses the official embedded IFrame Player inside Flutter. HTE-hosted video uses a Flutter route with an embedded Media3 PlatformView.
- Media3 remains the single audio playback authority. The C++ HTE Sonic Engine is optional and disabled by default.
- Founder Studio owner permissions and backend RLS remain authoritative. HTE-hosted video uploads require explicit rights attestation and remain unpublished drafts until approval.
- HTE Assistant speech uses the local Sherpa-ONNX/Kokoro stack with Piper low-memory fallback. SIMON AI caller remains a separate service and is not part of the HTE app.
- Eligible Flutter track downloads use the existing first-party HTE delivery flow with server-side rights/branding checks and short-lived delivery. Flutter does not generate gateway signatures or persist signed delivery URLs. Browser-delivered files are separate from app-managed DownloadManager records. Video downloads remain disabled unless a separate approved rights-aware delivery path exists.

## Correction-first sequence

1. Finish source repairs and synchronize the master audit, repair register, assistant architecture and app-facing documentation.
2. Confirm that no native Compose source, dependency, launcher or fallback has returned.
3. Run Flutter dependency resolution, Dart formatting, Flutter analysis and the full Flutter test suite.
4. If any check reveals a defect, return to correction mode and update the source and documents.
5. Only after the correction/document gate and Flutter checks pass, obtain explicit approval before manually dispatching Android API 34/35/36 compilation, instrumentation and lint.
6. Complete Java/Kotlin CodeQL, security/backend checks and physical-device acceptance.
7. Verify production signer continuity and same-package in-place upgrade.
8. Only after all gates pass may PR #239 be considered ready for merge or release. Each production action requires separate approval.

**No Android AAR/Gradle build, APK packaging, signing, release or deployment is authorized during the current correction phase.**

## Safe test installation

A CI-generated debug APK is not a production update package and must not replace an existing installation signed with the production key.

1. Keep the currently installed production HTE Universe app and its data.
2. Prefer a spare Android device or a separate test device for any debug APK.
3. If Android reports a signature conflict, stop. Do not uninstall the production app merely to force the debug build onto the same device.
4. Record device model, Android version, APK build, ABI and test date.
5. Capture screenshots and short screen recordings for layout, navigation and playback results. Remove personal account details before sharing evidence.

## Physical-device acceptance sequence

1. Launch HTE Universe and confirm Flutter opens directly as the only app UI.
2. Check Home, Discover, Videos, Library, Account, Settings, Member Centre, Founder Studio and HTE Assistant on compact width and enlarged text.
3. Verify responsive navigation, back-stack behavior, deep links, auth callback handling and state restoration.
4. Test a known embeddable public YouTube video inside HTE Universe. Test private, deleted and embedding-disabled videos; each must remain in-app and be hidden/unavailable, never handed to YouTube/browser.
5. Test HTE-hosted video playback, buffering, controls, seek, fullscreen, rotation, background/foreground lifecycle, network loss and route disposal.
6. Test audio playback, queue identity, mini-player, background service, audio focus, Bluetooth/headset controls and notifications.
7. Test app-managed offline downloads and confirm browser-delivered downloads remain separate in system Downloads.
8. Test Founder Studio with a real owner account and a non-owner account. Verify role denial, uploads, rights attestation, approval/unpublish/delete, bookings, inbox, analytics and RLS enforcement.
9. Test HTE Assistant microphone permission, active listening, ASR, Kokoro voice, Piper fallback, stop/interruption, model install/checksum and online HTE-only answers. Confirm offline voice and cloud knowledge availability are distinct.
10. Test Android Go memory/storage behavior, startup, process recreation and battery/performance.
11. For upgrade compatibility, use the signed production candidate artifact generated by PR #239 on API 35 after its certificate-continuity check passes. Install it in place over the existing production app; do not uninstall, clear storage or reset app data. Verify existing DownloadManager records remain visible and playable. A debug APK using a separate `.dev` application ID cannot validate production upgrade compatibility. If a correctly signed candidate is unavailable, mark this gate NOT RUN.

## Rollback and containment

- If a Flutter route or platform bridge fails, use the in-app error/retry state and capture diagnostics; do not restore a native Compose fallback.
- Do not change the production launcher, package ID, signing identity, Supabase configuration or release workflow as part of UI testing.
- If a test-only installation causes issues on a spare device, remove that test installation and restore the device's normal app from its approved production distribution.
- Report device model, exact steps, expected result, actual result and relevant logs/screenshots. Do not share signing keys, access tokens or service-role credentials.

## What CI does not prove

Passing CI does not prove real audio/video playback, YouTube provider availability, offline playback, Founder Studio owner/non-owner authorization, OEM behavior, DSP latency, CPU/memory/battery use or same-package production upgrade on a physical device. These remain explicit manual acceptance gates.
