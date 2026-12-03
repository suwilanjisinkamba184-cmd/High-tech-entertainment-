# HTE Universe 2026 — UI/UX Redesign Blueprint

Status: design and architecture specification only  
Baseline: PR #209 candidate  
Baseline commit: `91b7bed35d5e5ddde22db7542a3912cb9b7a7d2e`  
Base branch: `main`  
Design branch: `design/hte-universe-2026-ui-blueprint`

## Executive decision

Do not replace the existing Flutter application with the supplied standalone `hte_ui.dart` demo. Treat that proposal as a visual reference and selectively port its strongest ideas: refined typography, consistent spacing tokens, clearer hero hierarchy, responsive carousel sizing, flexible expanded collections, search clearing, explicit empty states, reduced-motion handling and responsive navigation.

The production redesign must evolve the existing app in place. The current candidate already contains real Supabase catalogue/authentication repositories, native Android playback and offline-media ports, YouTube video handoff, favourites/playlists, secure track download preparation and loading/error states. Replacing these with the demo timer and hard-coded catalogue would be a regression.

## Baseline audit — confirmed from PR #209 source

- Flutter project: `hte-universe-flutter/`
- Entry: `lib/main.dart` → `HteApp` → `HteShell`
- Theme: `lib/src/hte_theme.dart`
- Main shell: `lib/src/hte_shell.dart` (approximately 1,759 lines; should be decomposed incrementally)
- Existing destinations: Home, Discover, Videos, Library, Account.
- Existing responsive shell: NavigationBar on compact windows; NavigationRail on wider windows; wide content max width 1,240.
- Existing data: Supabase-backed catalogue and authentication.
- Existing media: `HteAndroidAudioPlaybackPort` stream snapshots, Android offline-media port, YouTube video playback handoff.
- Existing library actions: favourites and playlists for authenticated users.
- Existing download policy: track download requests are rights-aware and go through the `hte-download-delivery` Supabase Edge Function.
- Known gap: video downloads are explicitly unavailable until a rights-aware delivery implementation exists.
- Known gap: Founder Studio is not a primary navigation destination or complete migrated Flutter experience. Access must continue to be enforced by Supabase roles and row-level security.
- Existing home is currently an introductory/launch surface with catalogue counts and Explore/Watch actions; it needs a richer editorial discovery feed.
- Current candidate workflow run 47056966911 completed successfully; API 34, API 35 and API 36 validation jobs all reported success. This is CI evidence, not proof of physical-device UX acceptance.

## Non-negotiable architecture boundaries

1. Flutter owns presentation, navigation, responsive layouts, accessibility, screen state and UI animations.
2. Kotlin/Jetpack owns Android platform integration, Media3/OS media services, background playback, MediaSession, notifications, Android downloads and platform permissions.
3. Supabase remains the backend for authentication, catalogue, library, roles, row-level security and secure delivery.
4. Existing application ID, production signing identity, Supabase project/configuration, database schema and Edge Function security contracts must not be changed as part of visual redesign.
5. Do not create a second standalone app, a parallel catalogue, fake production data, a replacement media bridge or a new entry point that bypasses `HteApp`.
6. Keep PR #209, its active workflow, and `main` untouched while the design work is isolated.

## Product information architecture

### Public/member experience

- Home: personalized greeting, search, featured release, latest releases, trending tracks, artists, curated playlists, recently played and continue watching.
- Discover: search and filters, genres, moods, new releases, trending content and artist discovery.
- Videos: official videos, lessons and editorial collections; preserve official YouTube/provider restrictions.
- Library: recently played, favourites, playlists, downloads and watch history, with clear signed-out states.
- Account: profile, authentication, preferences, notifications, privacy/security, app information and update controls.
- Full player: artwork, track metadata, actual playback timeline, seek, queue, previous/next, shuffle/repeat and supported source information.
- Video detail/player: poster, source/provider identity, description and official playback handoff.
- Artist/release detail: biography/metadata, artwork, tracks, videos and related releases where catalogue data supports them.

Keep the five primary destinations unless usability testing demonstrates a better structure. Avoid overcrowding bottom navigation with every feature. Put secondary journeys in contextual routes and sheets.

### Founder Studio

Founder Studio is a protected creator/owner workspace, not a public sixth tab for every member. Add a clearly discoverable entry in Account or an authenticated role-aware workspace switcher. Only show it to authorized roles, and continue to enforce every permission on the backend.

Founder Studio areas:
- Overview and activity.
- Music catalogue and track metadata.
- Video library.
- Artists and artist profiles.
- Releases and release scheduling/status.
- Bookings and enquiries inbox.
- AI Ad Studio.
- AI Marketing Agent and content calendar.
- Analytics and audience insights where supported by real data.
- Workspace settings and access management.

Do not display fake metrics or placeholder admin actions as if they were live.

## Visual direction

Create a distinctive HTE Universe visual language: premium African entertainment with global production quality. It should feel cinematic, editorial and music-led—not like a generic Material dashboard.

Brand tokens:
- Obsidian `#090A0B`
- Surface `#111214`
- Raised surface `#1B1D20`
- Metallic gold `#C5A45A`
- Gold highlight `#F5E7BF`
- Silver `#BFC3C7`
- Primary text `#F3EFE6`
- Secondary text `#AAA69D`
- Divider `#39352D`

Use the existing approved HTE logo asset. Use real release/artist/video artwork when available, with intentional branded fallbacks when not. Prioritize editorial artwork compositions, strong typographic hierarchy, controlled metallic accents, rich but restrained surfaces, and consistent motion. Avoid excessive glow, random gradients, tiny labels, generic placeholder icons and decorative animation that harms performance.

## Screen and component architecture proposal

Decompose the current large shell incrementally; do not perform a risky all-at-once rewrite.

Suggested structure (adapt to existing conventions rather than blindly creating duplicates):

- `lib/src/app/`: app shell, route definitions, navigation destinations and role-aware guards.
- `lib/src/design_system/`: tokens, theme, typography, spacing, radii, motion, shared buttons and surfaces.
- `lib/src/features/home/`: home feed, hero, editorial sections and content rails.
- `lib/src/features/discover/`: search, filters, genre/mood browsing and results.
- `lib/src/features/catalogue/`: track, artist, release and video detail views.
- `lib/src/features/player/`: mini-player, full player, queue and playback presentation adapters.
- `lib/src/features/videos/`: official video details and playback presentation.
- `lib/src/features/library/`: favourites, playlists, downloads and history.
- `lib/src/features/account/`: profile, auth, settings and notifications.
- `lib/src/features/founder_studio/`: protected dashboard and creator tools.
- `lib/src/shared/widgets/`: artwork, loading, empty, error and responsive primitives.

Keep repositories and media ports in their current backend/media boundaries. UI widgets consume existing repositories/streams through small view models/controllers; do not let widgets directly reimplement network, playback or authorization logic.

## Required design and interaction details

- Mini-player must read actual `HtePlaybackSnapshot` values; no periodic demo timer or assumed 200-second duration.
- Full player must seek using actual media duration/position and reflect buffering, completion, queue changes and errors.
- Switching tabs must preserve meaningful scroll/search state where appropriate.
- Search must support clear, no-results, loading, error and retry states.
- Artwork must support loading, broken URL and missing-artwork fallbacks.
- Carousel height must accommodate system text scaling; expanded content must reflow without fixed-ratio clipping.
- Use responsive constraints and window size, not device model assumptions.
- Wide layouts must constrain reading/content width and use available space intentionally.
- Avoid adding large image assets or expensive blur effects to every card; cache artwork and profile rebuilds.

## Priority order

### P0 — preserve and stabilize the core experience
- Preserve existing authentication, Supabase catalogue, favourites/playlists, audio playback, YouTube handoff and secure track download paths.
- Replace demo-only progress with the existing real playback snapshot stream.
- Refine Home, Discover, Videos, Library and Account without changing their data contracts.
- Extract the mini-player and shared artwork/status components from the monolithic shell.
- Add full-player route/sheet that uses the existing native playback port.
- Correct responsive, text-scale, overflow and navigation-state issues.
- Add accessibility semantics and meaningful feedback for all active controls.

### P1 — complete the member experience
- Artist, track, release and video detail experiences.
- Better editorial discovery and personalized sections using existing catalogue data.
- Queue, playback controls, watch history and download management views.
- Account/profile preferences, notifications and app update surfaces.
- Protected Founder Studio route and overview shell, using existing role checks and backend policies.

### P2 — advanced experience after verified backend support
- Full Founder Studio workflows: artist/release management, bookings, enquiries, AI Ad Studio and AI Marketing Agent.
- Analytics and audience insights based only on supported source data.
- Advanced motion, richer editorial transitions and tablet/desktop refinements.
- Additional video download functionality only after a secure rights-aware delivery design is implemented.

## Accessibility and responsive acceptance criteria

- Test at 100%, 130%, 160% and the largest practical Android text/display settings; no clipped essential labels or inaccessible controls.
- TalkBack can identify every interactive element with meaningful labels and state.
- Touch targets are at least 48×48 dp.
- Maintain WCAG-informed text contrast; do not rely on gold color alone to communicate selected/error/success state.
- Honor reduced-motion preferences.
- Support portrait, landscape, split-screen and resizable windows where the platform supports them.
- Use NavigationBar for compact windows and NavigationRail or a more suitable wide layout for expanded windows.
- On wide windows, constrain main content and use multi-column editorial layouts where helpful.
- Avoid nested unbounded scrollables and verify keyboard/focus navigation on wider layouts.

## Performance targets

- Keep the app usable on Android 14 Go-class hardware and constrained memory.
- Avoid unnecessary dependencies and heavyweight animation packages.
- Prefer lazy lists/grids, image caching, appropriately sized artwork and const widgets.
- Avoid decoding full-resolution cover images for small thumbnails.
- Keep scrolling and player controls responsive while artwork loads.
- Do not perform synchronous expensive work in build methods.
- Measure with Flutter DevTools and on physical devices; do not claim performance from code inspection alone.

## Validation plan

1. `dart format` and `flutter analyze`.
2. Unit tests for view models/adapters and repository contract preservation.
3. Widget tests for each destination, signed-out/signed-in states, loading/error/empty states, search clearing and text scaling.
4. Golden/screenshot review for phone, small phone, landscape, tablet and wide layouts.
5. Playback integration tests for actual position/duration, play/pause, seek, track change, completion, buffering and background behavior.
6. Supabase integration checks for authentication, catalogue, favourites, playlists, role gating and secure download requests.
7. Android API 34/35/36 CI matrix and a separate physical-device acceptance pass.
8. Manual TalkBack, large-text, reduced-motion, network-loss and low-memory checks.
9. Report exact failures and limitations. CI success must not be described as physical-device approval.

## Delivery gates

- Phase 1: architecture-preserving design plan and screen inventory.
- Phase 2: implement design-system and Home/Discover/Video/Library/Account refinements in a separate feature branch.
- Phase 3: integrate full player and role-gated Founder Studio shell.
- Phase 4: complete P1/P2 workflows only where backend contracts exist.
- Phase 5: automated and physical-device validation; prepare reviewable screenshots/build.
- Do not merge, publish, deploy, change signing, or alter production backend configuration without explicit approval.

## Reference decision on the supplied standalone proposal

Adopt its visual principles, not its implementation. Specifically retain the refined type scale, spacing consistency, responsive hero/card hierarchy, adaptive carousel sizing, flexible expanded collections, search clear action, empty-state icon and reduced-motion behavior. Replace the demo timer, demo models, standalone `main()`, hard-coded catalogue and independent navigation shell with the existing HTE repositories, media ports, app entry point and routing architecture.
