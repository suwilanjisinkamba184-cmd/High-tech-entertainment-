## Scope
End-to-end Android FCM token registration and trusted Supabase-to-Firebase push delivery. This PR depends on Firebase foundation PR #286 and keeps Firebase Admin credentials server-side.

## Included
- Private server-managed FCM device-token table with RLS denial for client roles.
- Authenticated registration and unregister actions; token ownership comes only from verified Supabase JWT.
- Owner/admin-only send action, checked through Supabase role authorization.
- Firebase HTTP v1 OAuth using a server-only `FIREBASE_SERVICE_ACCOUNT_JSON` secret.
- Push messages are data-only so the Android app can respect its existing notification preference.
- Android FCM service, token registration on authenticated app resume, and token revocation before sign-out.
- Existing Supabase identity, package ID, signing identity and PR #239 remain unchanged.

## Required setup before push delivery
- Provision a Firebase service-account JSON with Firebase Cloud Messaging send permission as Supabase Edge Function secret `FIREBASE_SERVICE_ACCOUNT_JSON`. Never commit or place it in the Android app.
- Apply the included migration and deploy `hte-firebase-push` only after review.
- Verify Firebase Android API key restrictions and release signing certificate.
- Validate on a physical Android device with notification permission enabled.

## Safety
- No production migration or function deployment performed by this PR.
- No Firebase Auth, Firestore or Realtime Database.
- PR is draft and depends on #286; no merge or production deployment.
