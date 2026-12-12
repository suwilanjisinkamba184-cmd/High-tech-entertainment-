# HTE Universe UI Recovery — Test and Rollback Runbook

## Purpose

This guide explains how to validate the Flutter presentation preview while preserving the existing Compose/native application as the safe production entry point.

## Current integration state

- Pull request: [#239 — HTE Universe recovery](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/239)
- Flutter preview is opened from the sparkle action in the existing Compose top bar.
- Compose remains the default launcher and fallback.
- Kotlin/Jetpack Compose owns Android capabilities; Media3 remains the single audio playback engine.
- The C++ HTE Sonic Engine is optional and disabled by default.
- The Account screen routes to the existing Member Center/Founder Studio rather than creating a second permission system.
- Eligible Flutter track downloads open the existing first-party HTE delivery page. The Android bridge accepts only a valid track UUID and a fixed first-party destination; the page performs rights/branding checks and requests short-lived delivery through the already-deployed trusted gateway. Flutter does not generate gateway signatures or persist signed delivery URLs. Browser-delivered files are stored by the browser in system Downloads and are separate from app-managed DownloadManager records shown by the Library. Video downloads remain disabled until rights-aware video delivery is approved. Do not bypass this route, embed privileged keys, or weaken backend checks.

## Safe test installation

The CI-generated Android test APK is debug-signed. It is not a production update package and must not replace an existing installation signed with the production key.

1. Keep the currently installed production HTE Universe app and its data.
2. Prefer a spare Android device or a separate test device for the debug APK.
3. If Android reports a signature conflict, stop. Do not uninstall the production app merely to force the debug build onto the same device.
4. Record the device model, Android version, APK build, ABI and test date.
5. Capture screenshots and short screen recordings for layout, navigation and playback results. Remove personal account details before sharing evidence.

## Test sequence

1. Open the Compose app and confirm the original home screen still works.
2. Open the Flutter preview from the sparkle action.
3. Check Home, Discover, Videos, Library and Account at compact width and enlarged text.
4. Open the expanded player and queue; verify the mini-player and navigation remain accessible.
5. Test HTE-hosted audio/video and the YouTube/Spotify handoff paths with valid catalogue links. For an eligible track, verify the first-party HTE secure-download page opens; separately verify the Library's app-managed offline-download list and completed local audio playback. Browser-saved files remain in system Downloads.
6. Open the full account centre and verify existing profile, settings and Founder Studio access.
7. Confirm existing app-managed offline downloads remain visible/usable in Library, and confirm browser-delivered downloads are stored separately in system Downloads. For upgrade compatibility, prepare an APK signed with the established production certificate and the same application ID, install it in place over the existing production app (do not uninstall, clear storage or reset app data), then verify the pre-existing DownloadManager records remain visible and playable. A debug APK using the separate .dev application ID cannot validate production upgrade compatibility. If a correctly signed candidate APK is not available, mark this gate NOT RUN.
8. Leave Sonic Engine disabled unless a dedicated performance test is being run.

## Rollback

- Exit the Flutter preview and return to the existing Compose home screen.
- Do not change the production launcher, package ID, signing identity, Supabase configuration or release workflow as part of UI testing.
- If a test-only installation causes issues on a spare device, remove that test installation and restore the device's normal app from its approved production distribution.
- Report the device model, exact steps, expected result, actual result and relevant logs/screenshots. Do not share signing keys, access tokens or service-role credentials.

## What CI does not prove

Passing CI does not prove real audio/video playback, third-party app handoff, offline playback, Founder Studio role enforcement, OEM launcher appearance, DSP latency, CPU, memory or battery use on a physical device. Those remain explicit manual acceptance gates.
