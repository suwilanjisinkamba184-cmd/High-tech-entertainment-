# HTE Universe — Flutter/Android integration register

Flutter is the only user-facing application UI. Android source in this directory hosts Flutter and provides platform integrations; it contains no Compose screens or alternate navigation.

## Integrated components
- `HteFlutterActivity` is the app launcher, auth callback target and Flutter host.
- Flutter owns Home, catalogue, Library, Account, Settings, Member Center, HTE Assistant and Founder Studio.
- Android Media3 remains the single playback authority through the existing playback service and Flutter media bridge.
- Android DownloadManager supports app-managed offline audio, and Flutter Library exposes local records and removal.
- The Flutter platform bridge streams Founder Studio media into existing Supabase buckets, preserving owner checks, file limits, unpublished defaults and storage cleanup.
- Founder Studio includes tracks, videos, artists, releases, bookings, inbox, analytics, AI Ad Studio, marketing drafts and download branding. Publishing remains a separate owner action.
- Flutter Settings exposes local preferences, download controls, signed update integrity/download/install, temporary cache clearing and diagnostics.
- The HTE AI Voice Assistant keeps its local speech services and authenticated HTE-only knowledge gateway.
- HTE Sonic remains opt-in and disabled by default until physical-device acceptance.

## Backend and security
- Existing Supabase project identity, schema, RLS policies and trusted Edge Functions remain unchanged.
- The `hte_my_role` RPC and database RLS remain the Founder Studio authorization boundary.
- Client code contains no provider secrets or service-role key.
- Update packages require a valid SHA-256, HTTPS source, matching application identity and signing identity before Android opens the installer.

## Compatibility and release safety
- Package ID remains `com.hightechentertainment.app`.
- Current source version is 4.3.1 / versionCode 55; production signing configuration and certificate are unchanged.
- The app remains a draft integration until fresh CI and physical-device acceptance pass.
- No database migration, production deployment or public APK publication is part of this source integration.
