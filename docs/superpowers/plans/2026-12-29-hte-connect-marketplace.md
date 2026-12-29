# HTE Connect + HTE Marketplace Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans or superpowers:subagent-driven-development to implement this plan task-by-task. Steps use checkbox syntax for tracking.

**Goal:** Integrate HTE Connect and HTE Marketplace into the existing HTE Universe website as a safe, mobile-first, founder-reviewed commerce entry point.

**Architecture:** Use existing Astro static-site routes and shared SiteLayout. HTE Connect is the umbrella landing page; HTE Marketplace is a linked module. Initial seller intake is a private, prefilled WhatsApp enquiry and does not write listings to a database.

**Tech Stack:** Astro 7, TypeScript-enabled Astro page scripts, existing global CSS and GitHub Pages static deployment.

**Spec:** docs/superpowers/specs/2026-12-29-hte-connect-marketplace-design.md

## Global Constraints
- Preserve the existing HTE Universe Astro/GitHub Pages stack and base path /High-tech-entertainment-/.
- Use black, brushed gold #C5A45A, silver #BFC3C7, white/grey and Inter/Montserrat.
- Official contacts: 0766739286, suwilanjisinkamba184@gmail.com.
- Seller applications remain private and pending founder review.
- Do not reuse old ZentriMark Firebase direct-write behavior.
- Do not claim payments, escrow, verification, chat, tracking or publishing are live.
- Do not modify Android app, signing identity, Supabase project or music catalogue.

## Review Focus
- Invalid or empty seller form fields must be blocked by native validation before WhatsApp opens.
- Long text and URL-encoded content must survive prefilled message generation.
- Mobile navigation and cards must remain usable at narrow widths.
- Seller applications must not be described or implemented as public listings.
- Missing or unconfigured payment/delivery providers must never be represented as available services.

---

### Task 1: Add the HTE Connect umbrella page

**Files:**
- Create: website/src/pages/connect/index.astro

**Interfaces:**
- Consumes: shared SiteLayout and Astro BASE_URL.
- Produces: public /connect/ entry point with sections for community/creators, businesses and HTE Marketplace.

- [ ] Add semantic page content and responsive black/gold/silver styling.
- [ ] Link the marketplace module to /market/, business directory to /business/, and current HTE home/explore pages.
- [ ] Include accessible navigation, headings, keyboard focus and reduced-motion-safe behavior.
- [ ] State that modules are introduced in stages and only explicitly labelled live services are currently available.

### Task 2: Add the HTE Marketplace onboarding page

**Files:**
- Create: website/src/pages/market/index.astro

**Interfaces:**
- Consumes: shared SiteLayout, official HTE contact details, and approved product/research requirements.
- Produces: public /market/ page with seller application, buyer safety guidance, contact paths and honest launch status.

- [ ] Add seller application fields for product name, category, price, condition, town, seller name and seller contact; do not ask for bank, PIN or mobile-money secret data.
- [ ] Add a required consent checkbox and native validity checks.
- [ ] Build a prefilled WhatsApp message addressed to 260766739286; explain that the seller must review/send it and that it is a private application only.
- [ ] Add a mailto contact link for suwilanjisinkamba184@gmail.com.
- [ ] Add clear safety guidance; do not promise escrow, payments, verification, chat or delivery tracking.
- [ ] Keep the public catalogue in an onboarding state until a secure moderated backend is ready.

### Task 3: Connect the Explore directory

**Files:**
- Modify: website/src/pages/explore/index.astro

**Interfaces:**
- Consumes: routes from Tasks 1–2.
- Produces: accurate navigation from Explore to HTE Connect and HTE Marketplace.

- [ ] Change HTE Connect to an onboarding/early-access link to connect/.
- [ ] Change HTE Market to an onboarding/early-access link to market/.
- [ ] Keep other Explore modules and statuses unchanged.

### Task 4: Record research and legacy backend guardrails

**Files:**
- Create: docs/superpowers/specs/2026-12-29-hte-connect-marketplace-design.md
- Create: docs/superpowers/plans/2026-12-29-hte-connect-marketplace.md

**Interfaces:**
- Consumes: competitor research and user-approved ownership/contact details.
- Produces: source-backed decision record and implementation checklist.

- [ ] Record competitor evidence and limitations (product research, not a quantified customer survey).
- [ ] Record Firebase project zentrimark-a9008 as quarantined pending audit.
- [ ] Record server-side founder moderation requirement before public listing.

### Task 5: Verify and open a draft pull request

**Files:**
- Verify: new Astro pages and modified Explore route.

- [ ] Run npm run check in website/.
- [ ] Run npm run build in website/.
- [ ] Inspect diff and confirm old ZentriMark/Thomson/Stadium/old phone references do not appear in the new HTE Marketplace page.
- [ ] Open a draft PR against main; do not merge or publish.
