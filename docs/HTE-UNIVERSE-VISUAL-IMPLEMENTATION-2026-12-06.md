# HTE Universe visual implementation — 6 December 2026

## Approved visual direction

Use the user's supplied HTE Universe reference board as the visual target:
- Obsidian black surfaces with metallic gold highlights and restrained silver typography.
- The official HTE monogram logo from `high-tech-logo.svg`; do not redraw or substitute it.
- Editorial hero art, artwork-led shelves, circular artist portraits, premium rounded cards, subtle gold borders/glows, and a compact persistent mini-player.
- Brand line: **Music. Creativity. Connection.**
- Product identity: **HTE Universe — The Pride of Africa**.

## Architecture

- Flutter owns the cross-platform presentation layer.
- The existing Kotlin/Jetpack Compose Android host retains Android-specific capabilities and native services.
- The Flutter-to-native bridge must continue to use the existing single Media3 playback/session service. Do not create a second player in Flutter.
- Supabase remains the existing backend and RLS authority. Do not change project identity, schema, policies, credentials, or secrets as part of visual work.
- Keep the existing application ID `com.hightechentertainment.app`, signing identity, and release configuration unchanged.

## Implemented in this visual pass

- Replaced the plain Flutter landing page with an artwork-led home experience.
- Home shelves are populated from the published Supabase catalogue (tracks, artists, videos and releases); no fabricated artist or catalogue entries are introduced.
- Added a premium hero, branded search affordance, trending track shelf, artist shelf, video shelf and catalogue counts.
- Refined the Flutter mini-player with current artwork and gold playback controls.
- Aligned native Android theme and splash colours with the Flutter palette.
- Updated the splash tagline to **Music. Creativity. Connection.**
- Pointed Android adaptive launcher icons at the existing `ht_logo.png` brand artwork.

## Remaining parity gates before Flutter becomes the default launcher

The Flutter interface is currently an in-app preview opened from the Compose top-bar sparkle icon. Compose remains the default production launcher. The Flutter candidate still does not provide complete feature parity for every native surface; do not switch the production launcher or remove Compose fallback until these are implemented and verified:
- Founder Studio role-gated modules (catalogue, artists, bookings, analytics, AI marketing).
- Notifications and settings.
- Complete artist profile and release detail navigation.
- Expanded now-playing screen, queue, previous/next boundary states, background playback and media session controls.
- Video player lifecycle, fullscreen/orientation, poster fallbacks and provider-specific YouTube handoff.
- Spotify provider handoff (never treat a Spotify webpage as a raw audio stream).
- Flutter-initiated secure downloads and offline-library lifecycle. New Flutter downloads remain disabled until an approved server-side gateway path is available; the existing Supabase function is deliberately unchanged.
- Authentication callbacks, Google OAuth return-to-app flow, sign-out and session restoration.

## Required validation

- Flutter format, analyze and widget tests.
- Android Flutter AAR build, Kotlin compile, unit tests, instrumentation tests, lint and CodeQL.
- Confirm launcher icon and splash on Android 14/15 physical devices.
- Verify existing package ID and signing certificate are unchanged.
- Test Supabase authentication/RLS and Media3 audio/video paths without changing production backend configuration.
- Test compact layouts on Android Go/low-memory devices and wider layouts for cross-platform readiness.

This document describes a visual implementation milestone, not a release approval. The existing release candidate remains a draft until all gates pass.
