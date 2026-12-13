# HTE UNIVERSE — integrated native source register

The canonical Android implementation is Kotlin + Jetpack Compose in this directory. The compact uploaded starter archive was reviewed but not copied wholesale because it defines duplicate application and Media3 service entry points.

## Integrated components
- Original High-Tech Entertainment logo retained for launcher, round launcher and Android 12+ splash; the custom branded splash displays the same logo and synchronizes the bundled startup recording to a 15-second visual sequence.
- Compose 2026 screens retained, with a single app-scoped Media3 session service and a waveform mini/full player.
- Supabase PKCE authentication and Google Credential Manager sign-in, with a browser fallback when no web client ID is configured.
- Founder uploads remain gated by the existing server-verified owner role; media upload operations use bounded streaming and the existing Supabase storage buckets.
- Offline media downloads use Android DownloadManager and app-specific storage; metered downloads respect the user's network policy and Data Saver setting.
- HTE AI Voice Assistant uses Sherpa-ONNX for on-device English speech recognition, Kokoro int8 for local speech output on capable devices, and a lightweight Piper male voice on low-memory Android devices. The assistant uses the authenticated HTE-only knowledge gateway for factual questions and keeps playback/navigation/search/download actions inside the app.
- Native update checks retain the native-release tag filter so a legacy Flutter APK cannot be offered to the Compose app.

## Verified existing Supabase backend
- Production already has `public.hte_my_role()` as a SECURITY INVOKER RPC. It delegates to `private.hte_current_role()`, whose SECURITY DEFINER implementation is confined to the unexposed private schema, uses an empty search path, checks `auth.uid()`, and returns only the active caller's role. Anonymous execution is denied and authenticated execution is granted.
- The native voice replacement does not require a new database migration. The existing `hte-assistant` Edge Function remains the authenticated, approved-HTE-knowledge gateway.
- Existing Founder-only RLS policies remain the final authorization layer. No production database changes or secret changes were applied by this PR.

## Compatibility and release safety
- Package ID remains `com.hightechentertainment.app`; next release candidate is 4.0.2 / versionCode 34, incremented above the previous 4.0.1 / code 33 build.
- Existing production signing configuration and Supabase project are not rotated or modified by this source merge.
- The uploaded starter's duplicate `HteApp`, `HteRoot` and playback service are not added.
- No destructive database migration is included.
- Release readiness still requires fresh CI compile, unit tests, Android lint, production signing certificate comparison and installation on a physical Android device.
