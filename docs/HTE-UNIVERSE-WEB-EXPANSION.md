# HTE Universe website expansion

Status: implementation scope for the consolidated HTE Universe integration. These capabilities are not considered released until their implementation, authorization tests, accessibility checks, and GitHub Pages deployment have all passed.

## Product areas

1. **Artist Portal**
   - Authenticated artist workspace with artist-owned profile editing, music/video submission, release requests, and submission status.
   - Enforce ownership through Supabase Row Level Security and server-side authorization; never trust a client-supplied artist ID.

2. **Advanced Music Analytics**
   - Founder and artist views for plays, video views, engagement, referral/campaign attribution, and date-range comparisons.
   - Separate public aggregate reporting from private artist-level and founder-only data. Do not expose raw listener identities.

3. **Booking and Enquiry CRM**
   - Extend the existing Founder Inbox into a pipeline with status, assignment, client history, follow-up date, and activity log.
   - Preserve the public booking RPC, rate limits, notification log, and existing confirmation semantics.

4. **AI Marketing Studio**
   - Extend the existing marketing agent and campaign tools with campaign briefs, caption variants, approved creative assets, scheduling handoff, and results reporting.
   - Keep provider credentials server-side. Require a human approval step before publishing or spending campaign budget.

5. **Digital Artist Press Kits**
   - Generate shareable, printable artist EPK pages with approved biography, photos, releases, embeds, achievements, and booking contact.
   - Artist controls what is public; private contact details and draft assets remain private.

6. **Release Management**
   - Add artist release submissions, metadata/artwork validation, review comments, approval/rejection states, scheduled publication, and catalogue status.
   - Publication must be founder-authorized and must not create empty or unverified public catalogue routes.

7. **HTE Fan Community**
   - Build on existing follows, favourites, playlists, and listening history with opt-in artist updates, community posts, and in-app notifications.
   - Add user controls, notification preferences, abuse reporting, and privacy-safe fan counts.

## Integration boundaries

- GitHub Pages remains the only public web host.
- Keep the current Supabase project, authentication identity, schema, and RLS protections. Schema changes must be additive migrations with explicit rollback notes and policy tests.
- Never put service-role keys, OAuth client secrets, YouTube/social provider secrets, or email credentials in browser code or static build output.
- YouTube and Spotify integrations must use permitted public metadata and official embeds/links; do not scrape private analytics or bypass provider permissions.
- Facebook/Instagram publishing and email delivery require server-side integrations, explicit account authorization, and user approval.
- Google Search Console is a monitoring workflow; it does not guarantee indexing.
- Preserve canonical URLs, robots rules, sitemap generation, current public catalogue URLs, and the black/gold/silver HTE brand system.
- Keep SIMON AI calling separate from the HTE website experience.

## Delivery sequence

1. Reconcile the existing Founder Studio, artist catalogue, booking inbox, analytics, and marketing agent before adding parallel implementations.
2. Implement Artist Portal and Release Management with ownership/RLS tests.
3. Complete Booking CRM and analytics using existing secure tables/RPCs.
4. Add press kits and opt-in fan community features.
5. Extend AI Marketing Studio with server-only integrations and approval gates.
6. Run Astro build/check, mobile and keyboard accessibility checks, RLS/security tests, sitemap/canonical validation, and GitHub Pages deployment checks.

## Release acceptance

A feature is not marked complete because a navigation item or mock screen exists. It must have working data flows, loading/empty/error states, authorization tests, responsive UI, and verified deployment. Production Supabase migrations and external account connections are not applied by this source-only change.
