# HTE Universe website and Founder Studio audit

**Audit date:** 2 December 2026  
**Repository:** `suwilanjisinkamba184-cmd/High-tech-entertainment-`  
**Production branch:** `main`  
**Audit baseline:** `main` at `de8240c426d7037b065ddf6a83579f4b1d89e14b`; brand work reviewed from PR #193 head  
**Scope:** public website, Founder Studio, shared catalogue/media workflows, SEO, accessibility, security, build and deployment controls.

## Executive assessment

HTE Universe already has a meaningful production foundation: an Astro static website, GitHub Pages publishing, a shared Supabase backend, public music and video catalogues, member account routes, and a founder-only administration workspace. It should be improved incrementally. A wholesale rewrite would create avoidable risk to authentication, catalogue permissions, storage and downloads.

This audit separates verified repository facts from items that still require a real browser, production account or device test. A successful static build is not proof that every authenticated workflow works.

## Architecture and controls verified in source

- Astro 7.4.13 builds the public site to static output.
- `website/astro.config.mjs` defines the GitHub Pages canonical URL and project base path.
- `scripts/build-website.sh` builds Astro, copies the shared account, Founder Studio and asset modules into the Pages artifact, and performs local-reference, sitemap, anchor and JavaScript syntax checks.
- `.github/workflows/publish-github-pages.yml` publishes the validated `main` branch to GitHub Pages.
- Supabase is the shared data/auth/storage backend. Browser code uses the public publishable key; privileged secrets are intended to remain in Edge Function secrets.
- Founder access is checked through the existing admin role RPC and database policies. Founder content writes are intentionally restricted.
- The Founder Studio includes overview, music, video, artist, release, enquiries, AI advertising, marketing and settings areas.
- Existing operational tools include table search and CSV export, upload previews, publication toggles, video management, and campaign draft management.

## Confirmed findings and changes in this audit branch

### FND-01 — Founder Studio accent palette did not match the approved HTE identity

**Evidence:** `assets/founder-studio-full-ui.css` defined a cyan accent and used blue/cyan gradients. It also referenced `--studio-silver` without defining it in the same Founder Studio token scope.

**Change:** define the silver token as `#bfc3c7`, map the legacy cyan token to silver for compatibility, align the selected navigation and login/dashboard gradients with gold and silver, and make navigation SVG strokes explicit.

**Validation still required:** inspect the actual Founder Studio at phone, tablet and desktop widths and compare contrast/focus states.

### FND-02 — AI Marketing Agent persisted outdated brand metadata

**Evidence:** `assets/ai-marketing-agent.js` saved new campaign content with brand `High-Tech Entertainment` and tagline `Music. Beats. Production. Beyond.`.

**Change:** new campaign drafts now use brand `HTE Universe` and tagline `Music. Creativity. Connection.`. Existing saved campaigns are not rewritten.

**Safety:** campaign creation remains draft-only. The code explicitly avoids enqueueing or publishing campaigns until provider OAuth, scopes, media checks and founder approval are implemented and verified.

### FND-03 — AI Ad Studio example script used the retired public-facing slogan

**Evidence:** `assets/ai-ad-studio.js` sample introduced High-Tech Entertainment as the public-facing product and used the former slogan.

**Change:** the sample now introduces HTE Universe as the creative home of High-Tech Entertainment and uses the approved HTE Universe tagline. The default sample title is also updated. Existing locally saved scripts are not overwritten.

### FND-04 — Founder Studio browser identity was incomplete

**Evidence:** the Founder Studio page used a legacy blue-black theme colour and did not declare its own favicon.

**Change:** align the browser theme colour to the black HTE identity and point the page favicon at the current HTE brand logo. Asset query versions are refreshed to avoid stale browser cache.

## Priority backlog

### P0 — Release and security gates

1. **Temporary downloads:** PR #205 proposes replacing an undeployed Cloudflare Worker ingress with direct Supabase Edge Function calls. Do not merge/deploy until the Supabase gateway's trusted client-IP header behavior is independently verified against caller-supplied spoofed headers, and a real browser download test passes.
2. **Migration reconciliation:** the main-branch migration inventory reports 53 live versions, while the PR #205 summary reports 57. Reconcile this discrepancy against the actual linked project's migration ledger before any migration deployment. Never reset or replay production.
3. **Founder authorization:** re-test direct database/API access as anonymous, ordinary authenticated member and founder. Hiding a button is not authorization; RLS and server-side checks must enforce each permission.
4. **Upload safety:** test file size/type validation, storage ownership, failed-upload cleanup, database insert failure recovery, duplicate submissions and retry behavior.
5. **Secrets and supply chain:** keep service-role, provider API and signing secrets out of browser bundles and source control; keep dependency and CodeQL checks active.

### P1 — Public discovery and conversion

1. Give each important artist, release and video a stable, crawlable page with unique title, description, canonical URL, share image and structured data where appropriate.
2. For videos, provide stable accessible thumbnails, accurate upload dates and VideoObject metadata. The video catalogue page alone is not equivalent to an individual watch page.
3. Keep the sitemap limited to canonical, public, indexable pages. Keep private account/admin pages out of the sitemap and noindex them.
4. Ensure homepage calls to action lead to meaningful next steps: listen, watch, explore artists, book a service or contact HTE.
5. Replace generic stock visuals with authentic HTE artwork, artist-approved imagery and real production photography. Do not fabricate artist credits, release dates, play counts or testimonials.
6. Review page titles, headings, descriptions, Open Graph previews and internal links across every service, journal, artist, release and video route.

### P1 — Founder Studio operations

1. Add an explicit publishing-state model to each content workflow: draft, ready for review, published, scheduled (only when scheduling is implemented), and failed.
2. Make upload outcomes recoverable: show progress, file validation, retry guidance, final storage/record state and cleanup status. Never report success until both storage and database operations have succeeded.
3. Add safe edit/update flows for artist and release metadata, artwork replacement and track/video associations, with confirmation for destructive actions.
4. Keep enquiries private. Do not include private enquiries in CSV export or public analytics.
5. Make analytics definitions explicit: distinguish page views, unique visitors, track plays, downloads, enquiries and conversion events. Do not present estimates as verified counts.
6. Add an audit trail for publishing, unpublishing, deleting, role changes and marketing approvals.
7. Ensure every AI-generated campaign and advert remains a draft until a founder explicitly approves it. Show connection status only when provider authorization and scopes have been checked.

### P1 — Accessibility and responsive behavior

- Target WCAG 2.2 AA.
- Test keyboard-only navigation, visible focus, focus not obscured by sticky headers, accessible authentication, form labels and error recovery.
- Verify touch targets and table/form overflow on narrow screens.
- Preserve reduced-motion preferences.
- Provide meaningful alt text for informative artwork and empty alt text for decorative marks.
- Check contrast for muted text, disabled controls, status badges and chart labels.

### P2 — Performance and reliability

- Measure field and lab Core Web Vitals. Targets: LCP ≤ 2.5s, INP < 200ms, CLS < 0.1.
- Prioritize and size the hero image; use responsive WebP/AVIF where supported, lazy-load below-the-fold media and reserve image/player dimensions.
- Defer non-critical scripts and avoid loading Supabase or third-party embeds on pages that do not need them.
- Load YouTube embeds only after user intent where appropriate; preserve poster and external-source fallback.
- Test slow/unstable mobile networks and low-memory Android browsers, not only desktop broadband.

### P2 — Quality engineering

- Add browser end-to-end tests for public catalogue search, video playback, account login/logout, founder login, upload, edit, publish/unpublish, CSV export and enquiry privacy.
- Add visual regression screenshots for desktop, tablet and mobile Founder Studio views.
- Add accessibility automation plus manual keyboard/screen-reader checks.
- Run production artifact tests on the exact GitHub Pages output, not only source files.
- Record the result of real-device tests and the tested browser/device versions.

## External research and standards

- Google Search Essentials: https://developers.google.com/search/docs/essentials
- Google Core Web Vitals: https://developers.google.com/search/docs/appearance/core-web-vitals
- Google video SEO: https://developers.google.com/search/docs/appearance/video
- Google VideoObject structured data: https://developers.google.com/search/docs/appearance/structured-data/video
- W3C WCAG 2.2: https://www.w3.org/TR/WCAG22/
- OWASP Top 10:2025: https://owasp.org/Top10/2025/
- Supabase production security checklist: https://supabase.com/docs/guides/security/production-checklist
- Supabase Auth: https://supabase.com/docs/guides/auth


## Global platform benchmarking and product opportunities

A comparison of public creator-platform documentation shows several patterns HTE can adapt without copying another service:

- **Bandcamp:** discovery is strengthened by accurate genre/tag metadata, artist recommendations, fan collections and a connected community. Direct-to-fan sales, pre-orders, subscriptions, merch and listening parties create ways for fans to support artists beyond passive streams. HTE opportunity: improve genre and artist metadata first; consider a small direct-support/merch and event workflow only after payment, fulfilment, rights and tax requirements are designed.
- **Spotify for Artists:** artist tools distinguish listeners from followers, show audience and playlist information, and provide release-engagement reporting for the first 28 days. HTE opportunity: build trustworthy first-party metrics around follows, saves, track starts, release-page visits, referrals and enquiry conversions; show date ranges and geography only where the source data supports them.
- **SoundCloud for Artists:** creator workflows combine uploads, metadata, distribution, audience insights, promotion and monetization. HTE opportunity: make Founder Studio a coherent release-operations workspace with one reliable source of truth for track metadata, artwork, rights confirmation, platform links, publication state and performance.

The recommended sequence is not to promise global distribution or monetization prematurely. Start with accurate catalogue metadata, reliable discovery, audience follow/notification options, release campaigns and founder-visible analytics. Add direct payments, subscriptions, merch, ticketing or royalty workflows only after legal, rights, payment-provider, fraud and fulfilment requirements are reviewed.

Benchmark sources:
- Bandcamp Artist Guide: https://bandcamp.com/guide
- Bandcamp subscriptions: https://bandcamp.com/subscriptions
- Spotify listener and follower stats: https://support.spotify.com/to/artists/article/understanding-your-listener-and-follower-stats/
- Spotify release engagement: https://support.spotify.com/pw/artists/article/understanding-release-engagement/
- SoundCloud for Artists overview: https://help.soundcloud.com/hc/en-us/articles/360051799993-Anatomy-of-SoundCloud-for-Artists
- SoundCloud insights: https://soundcloud.com/getstarted/insights/

## Deployment and safety decisions

- GitHub Pages remains the only production website host.
- Do not introduce Netlify or Cloudflare Pages/Workers as a new hosting dependency.
- Keep the current Supabase project, authentication callbacks, database contents, RLS, storage buckets and Edge Functions intact unless a separately reviewed migration is proven necessary.
- Do not merge, deploy, publish releases or modify production credentials as part of this audit branch.
- PR #193 remains the brand-identity change set; this audit branch is based on its head so its changes can be reviewed as a follow-up without duplicating the branding work.
- External Netlify status checks appeared on PR #193 despite GitHub Pages being the declared production host. Treat these as an integration/configuration cleanup item, not evidence of a successful or required Netlify deployment.

## Verification status

**Completed in source:** four Founder Studio brand-consistency fixes described above; source changes committed to this audit branch.

**Not yet verified:** GitHub Actions for this new branch, browser rendering, live login, live upload, real download delivery, real social-provider authorization, Search Console indexing, and production field performance metrics.

No production Supabase data or configuration was changed by this audit.
