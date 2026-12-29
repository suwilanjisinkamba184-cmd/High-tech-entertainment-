# Legacy ZentriMark HTML — Technical and Security Audit

**Audit date:** 2026-12-29
**Source reviewed:** Library file `zentrimark.html` (63,490 bytes; 434 lines).
**Target product:** HTE Marketplace within HTE Connect.
**Disposition:** Reuse product requirements and safe presentation patterns only. Do not deploy the legacy HTML or reconnect its Firebase client as-is.

## Executive finding

The supplied HTML contains a browser-side Firestore write path. It initializes Firebase project `zentrimark-a9008`, targets the `listings` collection, and exposes `window.ZM.submit` as a direct `addDoc()` call. The same page subscribes to the latest 50 documents and renders them as live listings. The HTML does not import Firebase Authentication, enforce a founder approval step, or mediate writes through a trusted server endpoint.

This is a confirmed code-level risk, not proof that the deployed Firestore rules are permissive. Firestore Security Rules, Firebase App Check configuration, project ownership, storage configuration and existing data were not included in the HTML and remain unverified.

## Findings

| Severity | Finding | Evidence in supplied HTML | Required treatment |
|---|---|---|---|
| High — rules-dependent | Direct client write to `listings` | Firebase SDK imports Firestore; `window.ZM.submit = d => fs.addDoc(col, ...)` | Do not reuse. Require authenticated, rate-limited server-side intake and founder-controlled moderation. Inspect rules before any project access or migration. |
| High — rules-dependent | Public live-listing subscription | `onSnapshot(query(col, orderBy(createdAt, desc), limit(50)))` reads listing documents directly | Public catalogue must expose approved records only. Confirm rules and data classification before any read access. |
| High | No approval workflow in the page | Submitted records contain listing fields and timestamp; no trusted `pending/approved/rejected` transition | Enforce moderation on a trusted backend. Never trust a seller-supplied status field. |
| Medium | Sample fallback can look like real inventory | The page falls back to local sample records when live data is absent or Firebase fails | Do not migrate or publish sample records as real products. HTE Marketplace currently displays no fabricated listings. |
| Medium | Photo stored inline in Firestore document | Browser resizes image to a base64 JPEG and includes it in the listing payload | Future uploads should use controlled object storage with MIME, size, ownership and access checks; keep document metadata separate. |
| Medium | Seller contact data is part of each listing | Listing cards use seller phone values for call and WhatsApp actions | Do not expose seller phone numbers until the seller has consented and the listing is approved. Minimize public personal data. |
| Medium | Legacy identity and unrelated content | Title/meta, theme, navigation, footer and content include ZentriMark, Thomson Phiri, Stadium Restaurant and old phone number `0975 464 227` | Remove all old brand, owner, restaurant and contact material from HTE output. Use only HTE-approved identity and contacts. |
| Low / configuration-dependent | Firebase web config is embedded in HTML | Web API key, project ID, app ID and sender ID appear in the module script | These are client configuration identifiers, not Firebase Admin credentials. Do not treat the web API key as a server secret; verify API-key restrictions and rely on Security Rules/App Check for protection. |

## Observed legacy behavior

- Categories: Phones, Clothing, Food, Motorcycles, Household and Farming.
- Discovery: text search over item name/location, category chips, saved items and price sorting.
- Seller form: item name, category, price, town, phone/Mobile Money number and optional photo.
- The form attempts to publish immediately; there is no founder review or appeal/correction workflow.
- Buyer contact is direct call/WhatsApp. The page does not implement a payment gateway, escrow, courier booking or verified delivery tracking.
- The supplied HTML references a service worker and manifest/icon files that were not part of the supplied artifact; those assets were not audited.
- No auction/bidding workflow was found in the supplied HTML. Do not claim auction functionality is being preserved unless a separate source is provided.

## Firebase project `zentrimark-a9008` — required audit before any migration

1. Confirm the project owner and authorized access with the account holder.
2. Inspect Firestore Security Rules, indexes, collections, document schema and any Firebase App Check enforcement.
3. Inspect Authentication providers and user/administrator records; the supplied HTML itself does not authenticate users.
4. Inspect Storage rules and bucket contents; the supplied HTML does not upload photos to Firebase Storage.
5. Check project billing, quotas, active hosting/functions and any other deployed clients before changing configuration.
6. Export and back up data before any schema change, migration or deletion.
7. Classify existing listing records and sample/fallback data; do not publish unreviewed seller contact details.
8. Decide whether the legacy data should remain in Firebase or be migrated to the existing HTE backend only after ownership, schema, privacy and authorization review.

**No Firebase project, rules, data, users, storage objects or billing settings were changed as part of this audit.**

## HTE Marketplace implementation decision

- Keep the current HTE Marketplace page on the existing HTE Universe Astro/GitHub Pages stack.
- Keep seller intake private. The current WhatsApp application is a manual enquiry and does not create a database record or public listing.
- When a backend is implemented, use server-side validation, authenticated founder authorization, audit events and explicit states such as `pending`, `needs_changes`, `approved`, `rejected` and `archived`.
- Public catalogue queries must return only `approved` records. Sellers must not be able to set or modify moderation state.
- Store images in controlled object storage, not base64 fields in listing documents.
- Add abuse controls, rate limits, reporting and retention/deletion procedures before opening public submissions.
- Do not advertise MTN MoMo, Airtel Money, HTEPay/escrow, ratings, seller verification, in-app chat, disputes, delivery or tracking as live until the relevant integration is implemented and tested.

## Verification checklist for the remaining integration

- [x] Original HTML recovered from the user's Library and inspected.
- [x] Legacy direct Firestore write and live-read code identified.
- [x] Legacy owner, restaurant and contact details identified for removal.
- [x] HTE Marketplace redesign already uses private seller-interest intake and no public listing writes.
- [ ] Inspect Firebase console rules, ownership, data and storage with authorized project access.
- [ ] Confirm exact legacy data export/retention decision.
- [ ] Implement a trusted seller-submission and founder-moderation backend.
- [ ] Add integration and authorization tests proving unapproved listings are not publicly readable.
- [ ] Re-run website, security and accessibility checks after backend implementation.