# HTE Universe — Release Acceptance Matrix (7 December 2026)

This matrix records what can be verified from source/CI and what still requires a real Android device or an authenticated backend account. A passing CI run is not physical-device acceptance.

The initial compact-layout test run exposed use of removed `TestFlutterView.textScaleFactor` APIs. The test now supplies an explicit `TextScaler` through the app's `MaterialApp.builder`, and the workflow branch filters include `feat/**` so stacked feature-branch pull requests receive the Android and CodeQL validation matrix.

## Protected invariants

- Application ID remains `com.hightechentertainment.app`.
- Existing release signing configuration and certificate identity must remain unchanged.
- Supabase project identity, schema, RLS policies, credentials and secrets must not be changed for this work.
- Compose/native Android remains the production fallback until Flutter parity and device acceptance pass.
- Media3 remains the only playback engine. Flutter is a presentation/controller layer.
- HTE Sonic Engine remains opt-in and disabled by default until device acceptance passes.
- Keep the official HTE logo artwork; only safe-zone insetting is allowed, not a redraw.

## Current evidence and gaps

| Area | Source/CI evidence | Acceptance status |
|---|---|---|
| Responsive Flutter shell | Existing tests cover 390×844 phone and 1280×800 wide layout. This branch adds 320×568 compact-screen and 2× text-scale/scroll regression tests. | Code tests added; execution pending CI. Not device-verified. |
| Expanded player | Uses viewport-aware artwork sizing and a vertical scroll view. | Source reviewed; compact-device interaction still required. |
| Flutter settings/profile parity | Flutter Account currently provides sign-in/sign-up, Google OAuth handoff, signed-in state, notifications and sign-out. Native Compose SettingsHub contains playback, audio, network, downloads and update settings. A complete Flutter settings/profile equivalent is not present in this candidate. | Open. Do not claim parity. |
| Founder Studio | Access must continue to be enforced by existing Supabase role/RLS checks. The current Flutter Account page is not the complete Founder Studio. | Open. Requires authorized owner/artist/member accounts and backend integration tests. |
| YouTube | Valid YouTube catalogue URLs are normalized and handed to the official YouTube app/browser. This is a provider handoff, not embedded in-app playback. | URL policy/source path exists; actual app/browser handoff and return flow not device-verified. |
| Spotify | Canonical Spotify track URLs are validated and handed to Spotify app/browser. Spotify pages are not passed to Media3 as raw audio. | URL policy/source path exists; installed-app and browser-fallback paths not device-verified. |
| Offline library | Android DownloadManager bridge can enqueue, list, observe and remove downloads. Flutter's current download action reports Android downloads; a complete browsable offline-library experience and offline playback acceptance are not established by this candidate. | Open. Test completed downloads, local playback, restart, airplane mode, cancel/remove and storage errors. |
| HTE Sonic Engine | C++ DSP unit tests and Android JNI instrumentation coverage are included in the implementation. Engine is opt-in with pass-through/native-unavailable fallback. | CI/native tests do not establish real-time audio quality, latency, CPU, memory or battery on physical devices. |
| Launcher icon | Adaptive icon references the existing logo and an inset foreground asset. | Asset wiring reviewed; OEM mask appearance not device-verified. |

## Physical-device matrix

Run the same test set on the available target devices: Infinix Smart 10, Infinix Hot 60i and iQOO F5. Include the older Android Go handset only if it remains part of the supported device set. Record the exact model, Android version, app build, ABI, date and test operator for each run.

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
- Verify Founder Studio modules with an authorized role and confirm unauthorized accounts are denied by backend RLS. Never test by weakening RLS or using service-role credentials in the client.

### Provider playback
- YouTube: test a valid public video with YouTube installed, then without it (browser fallback); verify playback begins, audio/video are synchronized, Back returns to HTE and the catalogue remains usable.
- Spotify: test a valid track link with Spotify installed and with Spotify unavailable; verify app handoff/browser fallback and return to HTE. Confirm Spotify URLs never enter the Media3 direct-audio queue.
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
- Verify EQ bypass, mono/stereo input, sample-rate changes, Bluetooth/wired route changes, pause/resume and fallback when native processing is unavailable.
- Keep Sonic disabled by default until all supported device classes pass.

### Launcher icon
- Inspect launcher home screen, app drawer, recent-apps/task switcher, Settings > Apps and notification shade where the icon appears.
- Verify round, squircle and OEM-specific masks do not clip the HTE mark; check monochrome/themed icon where supported.
- Confirm the artwork remains the official HTE logo and the dark background is preserved.

## Completion rule

A gate is complete only when its automated tests pass and the corresponding manual evidence is attached (screenshots/video where visual, logs/measurements where performance). Mark device-only checks as **NOT RUN** until evidence exists. Do not publish a production APK or switch the production launcher based solely on host CI.
