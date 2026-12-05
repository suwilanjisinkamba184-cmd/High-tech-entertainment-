# HTE Universe Android Flutter–Jetpack integration

## Scope

The active application target is Android only. Windows desktop support and Windows OAuth are out of scope for this milestone. The production Android application remains:

- Application ID: `com.hightechentertainment.app`
- Existing Android signing certificate: unchanged
- Native baseline: Jetpack Compose + Media3
- Shared interface layer: Flutter project at `hte-universe-flutter`
- Backend: existing Supabase project and policies; no production schema or secret changes

## Host architecture

The Flutter source project is packaged as a Flutter Android module AAR in CI, then consumed by the existing `:app` module under `hte-universe-native` through a local Maven repository. This follows Flutter's documented add-to-app AAR flow and keeps Flutter's plugin Gradle toolchain isolated from the production native host. It keeps one Android package and one installable application rather than creating a second Flutter-only APK.

The existing Compose launcher remains the stable fallback while Flutter feature parity is tested. The new `HteFlutterActivity` is embedded in that same package and is reachable from the home search bar's sparkle action (accessible label: **Open Flutter interface preview**). It uses the existing native app-integrity check and Supabase callback handling.

## Native media ownership

Android Media3 remains the playback authority:

- `HtePlaybackService` owns the background audio player and MediaSession.
- `HtePlaybackController` owns the shared MediaController connection.
- `HteFlutterMediaBridge` exposes a narrow MethodChannel and EventChannels to Flutter.
- `HteAndroidAudioPlaybackPort` maps Flutter queue, transport, shuffle, repeat and playback snapshots to Media3.
- `HteVideoPlayerActivity` uses Media3 for secure HTTPS video playback.
- `HteAndroidOfflineMediaPort` maps offline downloads and progress to Android DownloadManager.

Flutter widgets must use these ports; they must not create a second ExoPlayer or bypass the Android service.

## Authentication

The existing `com.hightechentertainment.app://auth-callback` intent filter is hosted by `HteFlutterActivity`. Its intent handler forwards the callback to the existing Kotlin Supabase client; Flutter's registered plugins also receive the Activity intent. The Flutter Supabase client continues to use the existing public project URL and publishable key. No service-role key is shipped to the app.

## Validation gates

The Android workflow installs Flutter, resolves/analyzes/tests the Flutter source project, generates the Android module AARs, and then runs the existing Android API 34/35 unit, instrumentation, lint and build checks against the same native host.

A successful Flutter widget test or generated Flutter runner build alone is not evidence of a fused application. The required evidence is a successful build and instrumentation run of `hte-universe-native/app` with the Flutter AAR dependency and native media bridge present.

## Deliberately not claimed yet

This PR is a staged integration, not a production release. The existing Compose shell remains the default while the Flutter interface is previewable. The Flutter catalogue now routes supported direct HTE media to the native playback and download ports. Saved-download management, broader feature parity and physical Android device testing remain before Flutter can replace the Compose launcher. The production APK signing and publishing workflow remains disabled. No merge, release, signing-key change or Supabase production mutation is included.
