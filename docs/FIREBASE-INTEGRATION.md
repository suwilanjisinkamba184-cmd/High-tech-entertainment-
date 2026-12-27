# HTE Universe: Firebase support integration

## Architecture decision

Supabase remains the single system of record for identity and application data.

- Supabase Auth: member and founder sign-in on both website and Android.
- Supabase Postgres + RLS: profiles, roles, permissions, catalogue, bookings, submissions and admin data.
- Firebase: optional supporting services only (Android Cloud Messaging, Android Crashlytics and consent-gated website Analytics).
- Firebase Authentication, Firestore and Realtime Database are intentionally not enabled. Do not create a second user directory or copy Supabase roles into Firebase.

A member registers once with Supabase and uses the same credentials on both clients. A role is never trusted from client-side Firebase data or editable Supabase user metadata; authorization remains enforced by trusted Supabase app metadata, RPCs and RLS.

## Android setup (opt-in)

The native app ID must remain `com.hightechentertainment.app`. Register that exact, case-sensitive application ID in the HTE Firebase project. Download the matching `google-services.json` and place it at:

`hte-universe-native/app/google-services.json`

The Gradle build applies Google Services and Crashlytics and includes Firebase Messaging / Crashlytics only when that file exists. Without it, the existing app build follows its current dependency path. Do not change the package ID, signing certificate, keystore, version code or Supabase configuration as part of Firebase setup.

Before enabling production messaging:
1. Add a native Firebase Messaging service and request notification permission using the existing app notification settings.
2. Register each FCM token against the authenticated Supabase user through a narrowly scoped Edge Function. Enforce ownership, token rotation, revocation on sign-out and rate limits. Never accept a user ID supplied by the client as proof of ownership.
3. Send messages only from a trusted server using Firebase Admin SDK / FCM HTTP v1. Keep service-account credentials in Supabase secrets or GitHub Actions secrets; never ship them in the APK or website.
4. Test token refresh, sign-out, account switching, notification permission denial, background delivery and Android devices without Google Play services. Keep in-app Supabase notifications as a fallback.
5. Enable Crashlytics collection only after an explicit privacy review and user-facing disclosure/consent decision. Do not attach email addresses, access tokens, message content or private profile data to crash reports.

## Website setup (opt-in)

The optional module `website/src/scripts/firebase-analytics.js` initializes Firebase Analytics only when BOTH conditions are met:
- `window.HTE_FIREBASE_CONFIG` contains the public Firebase Web App config.
- `window.HTE_ANALYTICS_CONSENT === true` is set by the site's consent UI.

Load the config and consent state before importing the module. The config values are public identifiers, not server credentials. Never put Firebase Admin service-account credentials, Supabase service-role keys or private API secrets in browser code. The module does not initialize Firebase Auth, Firestore or Realtime Database.

Do not enable analytics until the site's privacy notice / consent experience is approved. If consent is absent or denied, the module does nothing.

## Required Firebase project setup

The connected Firebase project is `high-tech-a88c7`, and its Android app registration uses the exact package ID `com.hightechentertainment.app`. The matching `google-services.json` is present in this opt-in integration branch for release builds. The Firebase Android API key inside that file is public client configuration, not a server credential; Firebase SDK initialization requires client configuration to be present in the app. Do not copy it into the APK as if it were a private secret or rely on backend storage to hide it.

Restrict the Firebase API key in Google Cloud Console: apply Android application restrictions for `com.hightechentertainment.app` using the production signing certificate SHA-1/SHA-256 fingerprints, and limit allowed APIs to only those required by the Firebase SDKs in use. Verify restrictions against the production signing identity before release. The current Composio Firebase connection does not have permission to inspect or change Google Cloud API-key restrictions, so that verification remains an external console task.

All private server credentials—including Firebase Admin service-account credentials if/when FCM sending is enabled, Supabase service-role credentials, and other privileged API secrets—must remain in Supabase Edge Function secrets or GitHub Actions secrets. Never commit them, expose them to browser code, or package them in the APK. This PR does not provision a Firebase Admin service account or enable server-side FCM sending.

Firebase setup references:
- Android setup: https://firebase.google.com/docs/android/setup
- Android Google Services config: https://firebase.google.com/docs/android/google-services-plugin-and-file
- Crashlytics: https://firebase.google.com/docs/crashlytics/android/get-started
- Web setup: https://firebase.google.com/docs/web/setup

## Release gates

- Keep this PR separate from Supabase PR #284 and website admin PR #285.
- Do not deploy or enable Firebase services before project configuration and privacy review.
- Do not merge until the normal Android and website workflows pass.
- Do not merge Firebase Auth, Firestore or Realtime Database into the architecture without a separately reviewed migration plan.
