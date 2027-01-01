# HTE Universe — isolated test copy for Blood evaluation

This branch contains a full source snapshot of the HTE repository for experimentation. Use this branch only; do not merge Blood experiments into `main` until reviewed.

## Android test copy

The Android module already defines a separate debug application ID:
- Production application ID: `com.hightechentertainment.app`
- Debug/test application ID: `com.hightechentertainment.app.dev`
- Debug version name receives the `-dev` suffix.

Build the debug APK from this branch (from the repository root):

```sh
cd hte-universe-native
./gradlew :app:assembleDebug
```

Expected APK:
`hte-universe-native/app/build/outputs/apk/debug/app-debug.apk`

Install it alongside the production app using:

```sh
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

Because the debug variant uses the `.dev` application ID, it installs as a separate test app and does not replace the production HTE Universe installation.

## Blood evaluation scope

Blood is evaluated separately in `blood-lab/`. First run the Blood smoke test. Then choose one small, isolated, deterministic utility from the Android app (for example, a pure formatting or validation rule) and implement an equivalent Blood test case. Compare outputs against the existing Kotlin behavior.

Do not rewrite Android UI, media playback, authentication, networking, database access, signing, or production build configuration in Blood. Blood is pre-alpha; it is not an Android application replacement or a supported Android/Gradle build language.

## Safety boundaries

- Never build or publish a release APK from this experiment.
- Do not copy keystores, signing credentials, API keys, Supabase secrets, user data, or production configuration into `blood-lab/`.
- Do not change the production package ID, signing identity, production backend, or `main`.
- A successful Blood smoke test does not mean Blood has been integrated into Android. The first milestone is a standalone utility comparison only.
