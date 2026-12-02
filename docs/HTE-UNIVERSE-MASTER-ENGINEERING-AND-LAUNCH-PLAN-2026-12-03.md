# HTE Universe — Master Engineering and Launch Plan

**Prepared:** 2 December 2026  
**Target launch:** 3 December 2026  
**Repository:** `suwilanjisinkamba184-cmd/High-tech-entertainment-`  
**Candidate branch:** `release/2026-12-03-master-candidate-v3`  
**Fusion repair branch:** `fix/2026-12-02-ht-universe-fusion-master`  
**Production baseline:** `main` at `de8240c426d7037b065ddf6a83579f4b1d89e14b`  
**Status:** Candidate in validation; not approved for production release.

## 1. Product and architecture decision

The approved product direction is a hybrid Android architecture:

- **Flutter owns the primary HTE Universe user experience:** launcher/home shell, navigation, screen composition, design system, catalogue browsing, search, account surfaces, settings and Founder Studio UI.
- **Jetpack Compose/Kotlin remains the native Android capability layer:** Android lifecycle and permissions, Media3 playback/session service, native video playback where needed, DownloadManager, notifications, platform security and Android-specific integrations.
- A narrow, typed platform-channel boundary connects Flutter UI to native services. Flutter must not create a second ExoPlayer or second Android playback authority.
- Supabase remains the shared backend. Existing project identity, database policies, storage buckets and credentials are preserved. No service-role or provider secret is embedded in Flutter, Kotlin or website JavaScript.
- Existing Compose screens and working native functionality remain available until equivalent Flutter flows are implemented and accepted. Flutter becomes the launcher only after feature parity and device validation.

This uses Flutter's documented add-to-app/AAR model and avoids a disruptive full rewrite. Reference: https://docs.flutter.dev/add-to-app/android/project-setup

## 2. Compatibility policy

- Android 14 / API 34 is the primary real-device acceptance baseline because it matches the current user device.
- CI coverage remains API 34, 35 and 36.
- The current Android project declares `minSdk 26` (Android 8). Retain that minimum for this release unless dependency and device tests prove it cannot be supported safely; do not drop older users solely to simplify development.
- Current build configuration uses compile SDK 37 and target SDK 36. Confirm target-SDK requirements and Play/distribution requirements before changing these values.
- Test low-memory devices and Android Go constraints, not just emulator performance.

## 3. Feature preservation and parity backlog

The existing integration candidate contains Flutter AAR packaging, catalogue access, Supabase auth/library repositories, audio transport bridged to Media3, native video playback, YouTube handoff and policy-checked HTE-hosted downloads.

Before Flutter becomes the default launcher, complete and test:

1. Founder Studio access, role checks, every founder section and safe error handling.
2. Voice Companion entry and native session lifecycle.
3. Member Library, favourites, playlists, downloads and offline playback.
4. Multi-track queue, next/previous, shuffle, repeat, seek and media-session state.
5. Compact and expanded player layouts, including wide screens and rotation.
6. Google OAuth cold-start and warm-start callbacks for both native and Flutter clients.
7. HTE gold/silver/obsidian typography and component parity.
8. Retryable loading/error/empty states and accessible touch/focus behaviour.

Do not mark a feature complete merely because its screen or button exists. Validate the complete action and its backend/native effect.

## 4. Confirmed CI evidence and unresolved failures

The earlier Flutter/Jetpack integration PR #204 is the ancestor of the consolidated v3 candidate in PR #209 (46 commits ahead, no commits behind at the comparison point). Treat #209 as the single integration candidate; do not merge both PRs independently. PR #204 remains open/draft as historical source work until the successor has passed all gates.

On candidate SHA `da3572c183964ee3c070e7454dc3ae9994ceefb5`, the website build, website redesign validation, temporary-download validation and CodeQL all completed successfully. The Android API 34, 35 and 36 jobs all stopped at Flutter UI validation: 22 tests passed and 2 failed in each matrix job. The failing assertions expected catalogue download URLs on `cdn.hightechentertainment.com`, while the current URL policy accepts direct media only from the HTE Supabase Storage project host. This is a concrete fixture/policy mismatch; it is not an Android Gradle, emulator or native compilation failure. No later Android steps ran in that workflow.

The fusion repair branch applies these changes:
- Keep Flutter as the primary UI layer and the existing Kotlin/Jetpack host as the Android capability layer, using the official add-to-app/AAR model and one Media3 playback authority.
- Restrict direct playback URLs to the expected HTE audio/video buckets.
- Separate track download eligibility from the source object URL. Flutter requests a download through the `hte-download-delivery` Edge Function with a client-generated UUID v4 nonce; the server rechecks track publication, ownership/licensing, branding and quota, stages the file in the private temporary bucket, and returns a short-lived signed URL.
- Require the native DownloadManager bridge to accept only signed `hte-download-temp/requests/` audio URLs with a token. Public audio objects are not offline download URLs.
- Disable video downloading in Flutter and reject video downloads in the native bridge until a separate rights-aware video delivery flow exists. Video playback remains available.
- Bound the Edge Function request body, require a valid client request nonce for replay protection, and restrict source objects to the approved `hte-audio` bucket. Both website download entry points (`branded-download.js` and `assets/branded-download.js`) now generate and submit UUID v4 request nonces too, so the server contract remains compatible across web and Flutter clients.
- Align test fixtures with the actual HTE Supabase storage host and add URL-policy regression tests.

These changes are candidate code only. They have not yet passed CI or been deployed. The Edge Function has not been deployed, no Supabase migration or production setting has been changed, and no signing/release workflow has been enabled. The next gate is Flutter analysis/tests and AAR generation, followed by Android unit/instrumentation/lint checks on API 34/35/36 and CodeQL on the fusion branch.

No production APK was signed or published. Production release and signed-candidate generation remain disabled.

## 5. Security and abuse-resistance programme

Use OWASP MASVS/MASWE/MASTG as the mobile security verification framework: https://mas.owasp.org/

Required controls:

- Enforce Supabase RLS and server-side role checks for every Founder Studio operation. Hiding UI is not authorization.
- Keep service-role keys, ElevenLabs keys, email-provider keys and signing materials in server-side secret stores only.
- Use short-lived tokens, PKCE, strict redirect allow-lists and separate callback ownership for native and Flutter auth clients.
- Validate all external URLs, media identifiers, MIME types, file signatures, upload size and download permissions.
- Download only HTE-hosted media explicitly marked as downloadable and rights-cleared. Never convert a YouTube/Spotify playback URL into an HTE download.
- Apply rate limits at the server/edge layer, avoid trusting caller-supplied forwarding headers, and use bounded resource/time limits.
- Protect Founder Studio with role-based access, audit events for publish/unpublish/delete/role changes and private handling of enquiries.
- Keep dependency updates, CodeQL, secret scanning and CI checks active. Review and resolve alerts; do not dismiss real vulnerabilities to obtain a green badge.
- Maintain a tested recovery process for compromised accounts, provider keys and signing credentials.

### Current code-scanning observations

The Composio-connected GitHub security scan returned six open CodeQL alerts on the earlier Flutter integration branch: four path-injection findings in legacy `server.js`, one insecure-randomness finding in `assets/app.js`, and one missing-rate-limiting finding in `server.js`.

Initial candidate changes now constrain upload paths to the upload directory and replace the `Math.random()` UUID fallback with Web Crypto. The legacy upload route already applies a custom in-memory rate-limit middleware; CodeQL did not recognise that wrapper. Re-run CodeQL and verify the resulting alert state before claiming remediation. The legacy `server.js` is not included in the GitHub Pages build output, but it remains repository code and must still be hardened if it is ever deployed.

The connected scans returned no open Dependabot or secret-scanning alerts at the time queried. This is not proof that every scanner is enabled or that no secret exists; verify repository security-feature configuration separately.

## 6. Supabase and download safeguards

- Do not reset, replay or apply migrations to production as part of this launch.
- Reconcile the migration-ledger discrepancy recorded in the 2 December website audit before any further schema deployment.
- Use direct Supabase Edge Function delivery; do not deploy an HTE Cloudflare Worker. The function accepts only the Supabase gateway-provided `cf-connecting-ip` for quota accounting and fails closed when it is absent. Verify spoofed `x-forwarded-for`/custom IP headers cannot change the gateway-observed IP and complete real-browser download tests before production deployment.
- Re-test anonymous, ordinary-member and founder access against database/API endpoints.
- Review the previously recorded disabled leaked-password protection setting in Supabase Auth and confirm the project's available configuration.
- Preserve private buckets for private content; public media buckets must contain only intentionally public and rights-cleared media.

## 7. Website and Founder Studio

The production website remains Astro static output hosted on GitHub Pages. GitHub Pages is the canonical host; do not reintroduce Netlify, Cloudflare Pages or Cloudflare Workers.

Preserve the current website and improve incrementally:

- Founder Studio: consistent HTE visual tokens, responsive layouts, upload recovery, explicit draft/review/published states, safe destructive actions, audit history and accurate analytics.
- Public discovery: accurate artist/release/video pages, canonical URLs, metadata, sitemap hygiene, real artwork and no fabricated credits, play counts or testimonials.
- Security: Supabase RLS, no privileged browser keys, safe input/output handling, authenticated founder actions, private enquiries and dependency/security scans.
- Reliability: run the exact GitHub Pages artifact checks and browser tests on mobile, tablet and desktop.
- GitHub Pages does not provide arbitrary server response-header configuration in the same way as a configurable web server. Use supported static protections and do not claim that CSP/HSTS/security headers are configured unless verified in the deployed response.

Detailed findings are in `docs/HTE-UNIVERSE-WEBSITE-FOUNDER-STUDIO-AUDIT-2026-12-02.md`.

## 8. Legal, privacy and intellectual-property accuracy

The public-facing service is **HTE Universe**, using the **High-Tech Entertainment** brand. The current operator information supplied by the owner is:

- Operator/founder: Simon Suwilanji Sinkamba, professionally known as L Junior ZM.
- PACRA status: High-Tech Entertainment is not currently registered with PACRA as a separate company. Do not claim incorporation, company registration or a registration number.
- Physical address: Kwacha Road, 1482, 10101 Kitwe, Copperbelt Province, Zambia.
- Telephone: +260 766 739 286.
- Email: suwilanjisinkamba184@gmail.com.

The candidate updates the Privacy Policy and canonical Terms of Service to reflect this operator identity and contact information. The former duplicate Terms of Use page is marked as superseded.

Before publication, obtain qualified Zambian legal review of the Data Protection Act, 2021; Electronic Communications and Transactions Act, 2021; Copyright and Performance Rights Act; consumer terms; controller/DPO/registration obligations; breach-response duties; retention schedule; and any cross-border processing disclosures.

Copyright safeguards:

- Catalogue presence does not prove ownership.
- Require written rights/permissions for artist uploads, recordings, beats, samples, artwork, videos, distribution and monetisation.
- Keep separate records of owner, licence scope, territory, term, exclusivity, permitted downloads and attribution.
- Do not claim that HTE owns an artist's work unless a signed agreement transfers or licenses the relevant rights.
- Provide a clear rights-holder complaint channel and promptly review credible notices.
- Do not make legal-compliance or zero-risk guarantees.

## 9. Release gates for 3 December 2026

A launch is approved only when all applicable gates are green:

1. Branch is based on current `main` and all merge conflicts are resolved.
2. Flutter analysis, widget tests and AAR packaging pass.
3. Android unit tests, debug/release lint and API 34/35/36 instrumentation pass.
4. CodeQL Java/Kotlin and JavaScript/TypeScript complete successfully; high/critical alerts are fixed or demonstrably non-exploitable and formally reviewed.
5. Supabase/RLS/auth/download checks pass without production schema or secret changes.
6. Website build, internal links, metadata, account flows and Founder Studio workflows pass.
7. Privacy/Terms/founder/contact details are verified and legal review completed.
8. Existing package ID, versioning policy and signing certificate continuity are verified.
9. A signed APK is installed and tested on the owner's Android 14 device; existing compatible devices receive smoke tests where available.
10. Owner approves the final release artifact and launch notes.

If a critical gate fails, do not publish a production APK merely to meet the calendar date. Keep the last known-good production release available and communicate the delay honestly.

## 10. Official references

- Flutter add-to-app: https://docs.flutter.dev/add-to-app
- Flutter Android project setup: https://docs.flutter.dev/add-to-app/android/project-setup
- OWASP Mobile Application Security: https://owasp.org/projects/mobile-application-security
- OWASP MASVS: https://mas.owasp.org/MASVS/
- Zambia Data Protection Act, 2021: https://www.parliament.gov.zm/node/8853
- Zambia Electronic Communications and Transactions Act, 2021: https://zambialii.org/akn/zm/act/2021/4/eng%402021-03-24
- Zambia Copyright and Performance Rights Act: https://www.parliament.gov.zm/sites/default/files/documents/acts/Copyright%20and%20Performance%20Rights%20Act.pdf

---

**Release statement:** This document is the master engineering direction and launch checklist. It is not evidence that the app or website has passed all gates, is legally certified, or is ready for public release.
