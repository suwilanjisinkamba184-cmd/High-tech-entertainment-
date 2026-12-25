# HTE Universe — Flutter application and Android platform services

Flutter is the only user-facing UI and navigation system. Kotlin provides Android platform integrations, secure file streaming, diagnostics, speech services, audio processing and the shared Media3 playback service. The Android app has no Compose screens or alternate Compose navigation.

- Application ID: `com.hightechentertainment.app`
- UI: Flutter 3.47.0 / Dart 3.12 with HTE black / metallic gold / silver styling
- Android support: minimum SDK 34 (Android 14+); compile SDK 37 / target SDK 37; CI matrix API 34/35/36
- Android build: AGP 9.3.1, native Gradle 9.7.0, Flutter AAR wrapper Gradle 9.6.0, JDK 17
- Media: Android Media3 is the single playback authority
- Brand: **HTE Universe**
- Motto: **Music. Beats. Production. Beyond.**
- App branding uses the approved `assets/brand/hte-universe-official-logo.webp`; keep the artwork unchanged.

## Build

Requires JDK 17, Android SDK 37, Gradle 9.6.0 and Flutter 3.47.0. The app minimum supported Android version is API 34 (Android 14).

From the repository root, generate the Flutter AAR repository:

```sh
.github/scripts/build-hte-flutter-aar.sh
```

Then validate the Flutter module and Android host:

```sh
cd hte-universe-flutter
flutter pub get
flutter analyze
flutter test
cd ../hte-universe-native
gradle --no-daemon :app:assembleDebug
gradle --no-daemon :app:testDebugUnitTest
```

The production workflow also runs Android instrumentation on API 34, 35 and 36, Android lint, Flutter AAR generation and unsigned release validation. CI evidence does not replace retail-device acceptance.

## Android platform services

- Media3 1.11.1 for the shared playback service/session, audio/video playback and platform player surface.
- Supabase Kotlin 3.9.0 and Ktor 3.6.1 for native authentication, streamed owner media uploads and platform functions.
- Sherpa-ONNX 2.0.4 and Apache Commons Compress 1.28.0 for offline speech models and on-device voice support.
- AndroidX Core, Credentials, Lifecycle and SplashScreen APIs for platform integration.
- HTE Sonic Engine remains opt-in and disabled by default until device acceptance passes.

## Backend configuration

The Android build reads the existing Supabase project URL and **publishable** key from Gradle properties or environment variables:

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`

Configure these as GitHub Actions secrets or variables. Do not commit service-role keys, provider secrets, signing files, passwords or local databases. Flutter and Kotlin client operations use authenticated users and the existing Supabase RLS policies.

## Founder Studio and platform bridge

Flutter owns the Founder Studio interface. It calls the existing owner-checked Kotlin repository for bounded streaming uploads and managed-storage cleanup. Publishing and content access remain protected by the owner-role RPC and Supabase RLS. Campaigns and generated advertisements are drafts until an owner separately publishes them.

The Flutter platform bridge also exposes signed update verification, DownloadManager records, notification permission, diagnostics and Android file selection. It does not expose provider secrets to the app.

## Signing and release safety

The existing production signing configuration and certificate are unchanged. GitHub Actions reads signing secrets only on the runner, verifies the APK signer against the established certificate and removes temporary keystore files after the job. Do not sign a public release or publish an APK as part of routine implementation.

## Current acceptance

- Flutter is the sole user-facing Android UI and navigation system.
- Kotlin contains Android services and platform adapters; Compose UI sources and dependencies are removed.
- Media3 remains the single playback engine.
- Supabase project identity, schema, RLS policies, credentials and secrets are unchanged.
- API 34/35/36 CI and physical-device acceptance are required before release.
