# HTE Connect + HTE Marketplace — integration plan

**Status:** Initial integration foundation  
**Target repository:** `suwilanjisinkamba184-cmd/High-tech-entertainment-`  
**Branch:** `feature/hte-connect-marketplace-integration`  
**Product structure:** HTE Connect is the umbrella community and commerce connection layer; HTE Marketplace is its physical-goods marketplace.

## Approved ownership and public contact details

- Founder: Suwilanji (Simon) Sinkamba
- Phone / WhatsApp: 0766739286
- Email: suwilanjisinkamba184@gmail.com
- Retire the ZentriMark name and all former owner attribution/contact information from the supplied legacy page before any reuse.

## Product principles

1. Mobile-first experience for Zambia, with a path to wider African markets.
2. Real product listings only; no invented sample listings, fake seller ratings or fabricated verification badges.
3. Seller submissions are private by default. A trusted server-side review/approval step must control public visibility.
4. Do not claim payment processing, escrow, identity verification, delivery tracking or dispute resolution is live until each capability is implemented, secured and tested.
5. Never expose Firebase Admin credentials, Supabase service-role keys, payment secrets or other privileged credentials in browser code or source control.
6. Preserve the existing HTE Universe website, Supabase identity, authentication, catalogue and Founder Studio. Marketplace work remains isolated in its own branch and pull request until reviewed.

## Initial categories

- Phones and electronics
- Clothing and fashion
- Food and groceries
- Motorcycles and vehicles
- Home and household
- Farming and agriculture

## Functional roadmap

### Phase 1 — foundation
- HTE Marketplace landing page within the existing HTE Universe Astro website.
- HTE Connect / HTE Market discoverability from Explore.
- Official owner/contact details and privacy/terms links.
- Clear early-access status and no false claims of live checkout.
- Requirements and data/security design for moderated listings.

### Phase 2 — marketplace MVP
- Seller onboarding and private listing submission.
- Product images, category, description, price, location, seller contact and declarations.
- Server-side moderation states: pending, needs_changes, approved, rejected, archived.
- Founder-only moderation queue with audit trail.
- Public catalogue reads only approved records.
- Search, category, price and location filters; pagination and SEO metadata.
- Report listing and support workflow.

### Phase 3 — trust and transaction readiness
- Seller profiles and verification process with clear evidence requirements.
- Ratings/reviews restricted to eligible completed transactions.
- Messaging/enquiries with abuse reporting and rate limits.
- Dispute handling and buyer support procedures.
- Payment provider integration for MTN MoMo / Airtel Money / cards only after provider onboarding, server-side verification, reconciliation and security review.
- Delivery/collection options and tracking only with a confirmed logistics integration.

### Phase 4 — HTE Connect expansion
- Community and business networking profiles.
- Business storefronts and product discovery.
- Seller/buyer notifications and saved searches.
- Carefully scoped cross-links to HTE Business and HTE Services.

## Research integration backlog

The earlier competitor and customer-problem research should be imported into a source-backed requirements register before implementation decisions are treated as validated. Each entry should record:
- Competitor/product and source URL
- Date accessed
- Observed feature or customer complaint
- Evidence (quoted excerpt or notes)
- User problem and impact
- Proposed HTE response
- Priority and acceptance criteria

Research themes already agreed for consideration include trust and seller verification, misleading listings/scams, buyer–seller communication, search/filter quality, payment confidence, delivery/collection transparency, reporting/disputes, mobile usability and clear support. These are working themes, not a substitute for the original source links and evidence.

## Legacy ZentriMark migration checklist

- Rebrand all visible and hidden metadata, icons, titles, descriptions and social previews.
- Remove former owner name, restaurant content and legacy contact number.
- Inspect the existing Firebase project and collection, data ownership, Firestore rules, indexes, storage rules and billing status.
- Export and preserve data before any migration or deletion.
- Do not trust front-end-only `status: pending`; enforce moderation with Firestore Security Rules and/or a trusted backend.
- Decide whether to migrate to the existing HTE Supabase project only after schema, access control and data portability review.
- Keep the legacy page offline until the backend publication path is proven secure.

## Acceptance gates before production

- Astro type check and production build pass.
- Responsive and accessibility checks pass on mobile and desktop.
- No legacy ZentriMark / former-owner strings remain in shipped assets.
- Unapproved submissions cannot be read from public catalogue endpoints.
- Founder approval is enforced server-side, not merely by UI state.
- No payment or verification claims exceed working, tested integrations.
- Privacy, terms, data retention and contact details are reviewed.
