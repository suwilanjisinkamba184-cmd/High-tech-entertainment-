# HTE Connect × ZedConnect Africa — Integration Status

**Checked:** 2026-12-29  
**Purpose:** Keep the selected backend, existing application scope, and remaining integration gates explicit.

## Approved platform boundary

- HTE Connect is the umbrella area inside HTE Universe; HTE Marketplace is its commerce module.
- The selected permanent backend/storage for HTE Connect and HTE Marketplace is the Supabase project `zedconnect-africa` (`aiknbtkqjromhfqajake`, `eu-west-1`).
- The existing `High-tech entertainment` Supabase project remains separate and must not be modified or reused for HTE Connect.
- The legacy ZentriMark Firebase implementation is not to be reactivated or copied. Its old browser-side Firestore write path remains quarantined pending its own ownership, rules, data-retention and security review.

## Verified ZedConnect backend state

- Project status: `ACTIVE_HEALTHY` (PostgreSQL 17).
- Existing public schema: 23 tables, all with RLS enabled; 19 recorded migrations; six extensions.
- Existing domain tables cover countries/regions/cities, profiles and roles, providers, businesses, services, service media, portfolio items, availability, bookings and booking events, conversations/messages, reviews/reports, notifications, payment intents, subscriptions and audit logs.
- Current Auth user count and Storage object count are both zero. The `provider-media` bucket exists (public read, 15 MB limit, JPEG/PNG/WebP/MP4); there is no goods-specific media bucket.
- No Edge Functions or Supabase development branches currently exist.
- The security advisor reported no findings in the latest completed scan. The performance advisor reported 17 overlapping permissive-policy findings and 34 unused-index findings. Do not delete policies or indexes without proving the intended access semantics and observing real workload.
- The `user_roles` insert policy permits a user to add only their own `provider` or `business` role; it does not permit self-assignment of `admin`.
- Auth provider settings, redirect URLs, email confirmation and SMTP configuration still require a supported dashboard/API review before launch.

## Existing application repository state

- Repository: `suwilanjisinkamba184-cmd/zedconnect-africa`.
- `main` currently contains only the README. The application source is on `develop` and is proposed in [PR #1](https://github.com/suwilanjisinkamba184-cmd/zedconnect-africa/pull/1).
- PR #1 implements a services marketplace: provider/business profiles, service discovery, bookings, messaging, reviews and moderation. It is not yet merged or publicly deployed.
- The existing Supabase schema and application do **not** contain a physical-goods product/listing catalogue. The `providers` and `services` tables must not be repurposed as product records.
- PR #1 has previously passed type-check, lint and build validation, and its secret scan reported no secrets. A Node 24 compatibility update to its GitHub Actions workflow was committed on `develop`; the new CI run is pending at the time of this record.

## HTE Universe website integration state

- [HTE website PR #290](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/290) adds `/connect/` and `/market/`, updates Explore navigation, and records competitor research and the legacy Firebase audit.
- PR #290 is still a draft. Its current seller intake is a private, prefilled WhatsApp enquiry; it does not write a database record or publish a listing. The public catalogue is intentionally not live.
- The latest recorded validation, redesign validation, CodeQL and GitGuardian checks passed; CodeQL reported no new alerts and GitGuardian found no secrets.
- The pages must not claim that payments, escrow, seller verification, in-app messaging, dispute handling, delivery tracking or public listing publication are live.

## Required next integration phase

1. Confirm the development-branch cost and obtain explicit approval before creating a Supabase branch or incurring compute charges. Do not apply experimental DDL to production as a shortcut.
2. Design a separate physical-goods domain in the selected `zedconnect-africa` project. At minimum this needs moderated product listings, seller ownership, category/location/price/condition fields, product media metadata, reporting, and an auditable founder approval transition. Keep service-provider bookings as a separate domain.
3. Design a dedicated goods-media storage bucket and path-scoped upload/update/delete policies. Do not expose private application data through the existing public provider-media bucket.
4. Validate RLS for anonymous catalogue reads, seller-owned drafts, founder-only moderation, and private applications. Test role escalation resistance and the complete listing approval/rejection lifecycle.
5. Review and consolidate overlapping permissive policies only where the resulting `USING` and `WITH CHECK` behavior is demonstrably equivalent. Retain unused indexes until production workload evidence supports removal.
6. Verify Auth settings and trusted founder-admin bootstrap. Never place a Supabase service-role/secret key in browser code; frontend clients use only the project's publishable key.
7. Generate typed database definitions, integrate the goods catalogue into the HTE Marketplace experience, run CI and security checks, and only then plan hosting/public launch.

## Changes deliberately not made

No Supabase schema, data, Auth settings, Storage policies, API keys, or production resources were changed by this status review. No branch was created and no repository PR was merged or deployed. The HTE production Supabase project was not accessed for modifications.


## No-cost implementation update — 2026-12-29

- A paid Supabase development branch was explicitly declined and was not created.
- The HTE Marketplace physical-goods schema is being developed in ZedConnect Africa PR #2: https://github.com/suwilanjisinkamba184-cmd/zedconnect-africa/pull/2
- The proposal adds a separate `marketplace_products` domain, founder-only moderation RPC and audit history, public approved-only views, and private product-media storage. It does not repurpose service-provider or booking records.
- A free GitHub Actions PostgreSQL 17 job has passed the initial migration/RLS lifecycle test. The job is being expanded to type-check, lint and build the Next.js application after the latest UI additions.
- PR #2 remains draft and the migration has not been applied to the live Supabase project. No live backend schema, Auth, Storage or data changes have been made.
- The ZedConnect app now has a marketplace route for approved-product browsing, private seller submissions, seller status/history and correction resubmission, plus a founder moderation queue. It still requires final CI validation and deployment planning.
- The HTE Universe GitHub Pages pages in PR #290 remain an informational entry point. They must link to a deployed ZedConnect marketplace only after a hosting URL is selected and verified.


- Follow-up security review PR #3 (https://github.com/suwilanjisinkamba184-cmd/zedconnect-africa/pull/3) removed the need to grant anonymous usage on the private schema. The migration now uses a narrowly granted public helper for approved-media access; PR #3 is merged into the ZedConnect `develop` branch.
- ZedConnect PR #2 (goods catalogue and seller/admin UI) and PR #3 (private-schema access hardening) are merged into `develop`, not `main`. The main ZedConnect application PR remains open for final validation and release review.
