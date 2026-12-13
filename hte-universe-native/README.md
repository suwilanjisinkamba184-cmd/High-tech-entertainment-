# HTE Universe — clean Android rebuild

Standalone Android application built from a new Kotlin + Jetpack Compose source tree. It does not import or depend on the legacy Flutter/native application source.

- Application ID: `com.hightechentertainment.app`
- UI: Kotlin 2.4.21, Jetpack Compose, Material 3
- Android build: AGP 9.3.1, Gradle 9.6.0, JDK 17, compile SDK 37 / target SDK 36
- Visual direction: black / metallic gold / silver; crown, orbiting stars, rotating headphones and video-camera motifs
- Brand: **HTE Universe — The Pride of Africa**
- Supporting line: **Music. Creativity. Connection.**

## Build

Requires JDK 17, Android SDK 37, Gradle 9.6.0 and Flutter 3.47.0 (for the embedded Flutter module/AAR):

From the repository root, generate the Flutter AAR repository before invoking the native Gradle build:

```sh
.github/scripts/build-hte-flutter-aar.sh
```

Then build and test the native module:

```sh
gradle --no-daemon :app:assembleDebug
gradle --no-daemon :app:testDebugUnitTest
```

## Core dependency baseline

- Compose BOM 2026.06.01 (API 37 build baseline)
- AndroidX Activity Compose 1.13.0
- AndroidX Lifecycle 2.11.0 (API 37)
- AndroidX Core KTX 1.19.1 (API 37)
- Media3 1.11.1
- Supabase Kotlin 3.9.0
- Ktor 3.6.1
- Sherpa-ONNX 2.0.4 for offline speech recognition and speech synthesis
- Apache Commons Compress 1.28.0 for verified offline voice-model installation
- HTE AI voice stack: local Zipformer speech recognition, Kokoro int8 voices, and lightweight Piper fallback; with on-device voice processing and speech synthesis.

AndroidX Core 1.19.x and Lifecycle 2.11.x are aligned with API 37 and AGP 9.1+. The project now compiles against API 37 while target SDK remains 36, avoiding opt-in to newer runtime behavior until compatibility testing is complete. AGP 9.3.1 is paired with Gradle 9.6.0; Kotlin 2.4.21 is retained with the documented temporary AGP built-in Kotlin/new DSL opt-outs.

## Backend configuration

The Android build reads only the Supabase project URL and **publishable** key from Gradle properties or environment variables:

- `SUPABASE_URL`
- `SUPABASE_PUBLISHABLE_KEY`

For GitHub Actions, configure these as repository Actions secrets with those exact names. Do not commit `local.properties`, secret keys, service-role keys, signing files or passwords. The client deliberately rejects missing runtime configuration instead of silently connecting to an unintended backend.

The first integration layer includes the Supabase Kotlin client, PKCE auth configuration, email/password member auth operations, and a read-only published-track repository. Founder authorization must be enforced by trusted server-side app metadata and database RLS; a UI-only role check is not security.

## Signing and release safety

Production signing continues to read the existing `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` and `ANDROID_STORE_PASSWORD` GitHub Actions secrets. The workflow decodes the keystore only into the runner's temporary directory, checks the APK signer against the existing public release, and removes the temporary keystore even if a later step fails. Never commit or rotate these secrets as part of a dependency update.

## Security boundary

Only approved credentials/configuration may be migrated from the previous project. Never copy legacy source files, UI, layouts, assets or application modules. Keep keystore material and API secrets in GitHub Actions secrets / secure local storage; never commit secret values.

## Current milestone

- Clean Compose project foundation and branded startup prototype.
- Supabase client/auth/catalogue data layer; SDK 37 toolchain aligned with AGP 9.3.1, Gradle 9.6.0 and Kotlin 2.4.21.
- Media3 1.11.1 playback, HLS and DASH libraries included as the native media foundation.
- CI uses current Node 24 GitHub Actions releases and verifies the original production signing certificate.
- The source tree now includes the Media3 playback service and UI, 15-second branded splash, offline download manager, Founder Studio, member account/profile flows and native video playback. These paths still require complete end-to-end and physical-device acceptance; CI smoke tests are not a substitute for device testing.


## Native release and update strategy

The Kotlin/Jetpack Compose application uses signed, versioned APK releases. The in-app updater checks the latest GitHub Release, downloads over HTTPS, resumes interrupted downloads, verifies the published SHA-256 digest when supplied, and hands the APK to Android's package installer. Android enforces that an in-place update is signed by the same application certificate. Publish a full native APK for Kotlin, Compose, manifest, dependency, or other native-code security fixes.

The existing Shorebird OTA workflow is retained for the legacy Flutter application only. Shorebird patches Dart code in that Flutter runtime; it cannot patch this native Kotlin/Compose application. Do not label a Shorebird patch as an update to the native app. Catalogue and remote configuration changes can continue to arrive through the Supabase backend without replacing the APK.

Native release tags use `native-v` plus the Gradle `versionName` (for example, `native-v4.0.1`). The native updater filters only this tag namespace, so it cannot offer a legacy Flutter/Shorebird APK as a native Compose update. The Android release workflow verifies the production signing certificate against the established release certificate before publishing the APK asset.
