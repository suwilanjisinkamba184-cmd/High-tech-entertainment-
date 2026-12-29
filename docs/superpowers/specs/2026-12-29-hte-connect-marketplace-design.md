# HTE Connect + HTE Marketplace — Product Design

**Date:** 2026-12-29  
**Owner:** Suwilanji (Simon) Sinkamba  
**Status:** Approved direction; implementation begins on an isolated branch.

## Intent
Make HTE Connect the wider community, creator and business connection area inside HTE Universe. Integrate the former ZentriMark concept as **HTE Marketplace**, the commerce section of HTE Connect, instead of publishing it as a separate product. Bring the existing marketplace HTML and Zambia marketplace research into HTE Universe without disturbing the music website or Android app.

## Goals
- Establish HTE Connect as the umbrella entry point and HTE Marketplace as its commerce destination.
- Replace ZentriMark identity, old ownership, Stadium Restaurant content and old contact details.
- Use approved contacts: phone/WhatsApp **0766739286** and email **suwilanjisinkamba184@gmail.com**.
- Present a mobile-first Zambian marketplace with product discovery, categories, location/price filters, seller onboarding, trust and safety, and founder-led moderation.
- Keep seller submissions private until the founder has reviewed and approved them.
- Do not describe planned capabilities or integrations as live.
- Preserve the existing Astro/GitHub Pages stack and black/gold/silver design language.
- Keep work on a feature branch and submit a draft PR; do not merge or publish to production.

## Non-goals
- Do not migrate or connect Firebase project zentrimark-a9008 without a security, ownership, data-retention and rules audit.
- Do not expose Firebase Admin credentials, service-account keys, payment secrets or privileged tokens in browser code.
- Do not claim MTN MoMo, Airtel Money, escrow/HTEPay, card payments, courier booking, delivery tracking, in-app chat, seller verification, ratings or dispute resolution are operational until backend and provider integrations exist and pass tests.
- Do not automatically publish seller submissions.
- Do not alter the HTE Android app, package identity, signing configuration, Supabase project or music catalogue.
- Do not invent competitor reviews, market-share figures or customer survey findings.

## Approaches considered
1. **Separate standalone HTE Marketplace website:** quickest reuse of old HTML, but creates a disconnected product and duplicates HTE identity, navigation, security and operations.
2. **HTE Connect umbrella with HTE Marketplace as a module (selected):** integrates commerce into the existing HTE Universe Astro site, provides one platform identity, and allows community/business modules to grow without coupling their data stores.
3. **Full transactional marketplace immediately:** could eventually provide accounts, messaging, payments, escrow and delivery, but the current HTML writes directly to Firestore and no verified moderation/payment backend or Firebase rules have been established. Shipping this now creates trust and security risks.

Selected approach is option 2. Build platform entry points and safe onboarding first; follow with separately reviewed backend work once data ownership, authentication, authorization, moderation and payment providers are verified.

## Research evidence and product implications
Research reviewed 2026-12-29:
- **TRADEit Zambia** describes product/service listings, auctions, accounts and seller membership plans. Its terms state that payments are not made on-platform and buyers/sellers arrange the transaction themselves. Sources: https://tradeitzambia.com/ ; https://tradeitzambia.com/terms-conditions/ ; https://tradeitzambia.com/faqs/
- **ZamPlace** describes free listings, secure login, smart search, location-based results, in-app chat, seller profiles/ratings and reporting. These are baseline expectations to account for, not claims of unmet demand. Source: https://play.google.com/store/apps/details?id=com.cresora.zamplace
- **ZedMarket** describes map-based listing discovery, seller messaging, call/SMS/WhatsApp contact, reporting, and safety guidance warning users not to send mobile money before seeing an item. Implication: safety education and reporting should be prominent. Source: https://play.google.com/store/apps/details?id=app.zedmarket.twa
- **ZedMall** presents a managed cross-border shopping model with ZMW pricing, MTN/Airtel/Zamtel mobile-money checkout and shipment updates. It demonstrates local payment and fulfilment expectations but does not prove HTE has those integrations. Source: https://zedmall.co.zm/
- **Jumia Logistics** describes delivery coverage through pick-up/drop-off points and third-party logistics partners. HTE should treat fulfilment as a partner/integration workstream, not promise nationwide tracking before partners are contracted. Source: https://group.jumia.com/business/logistics

### Research-derived requirements
- Make seller identity and listing status visible; introduce verification only after real checks.
- Plan search and category/location/price filtering.
- Plan seller/buyer messaging and listing/user reporting.
- Put safety education close to buyer actions; advise buyers to inspect goods and avoid advance transfers to unverified sellers.
- Plan a dispute and support process with defined response ownership.
- Design for mobile-first low-friction browsing and lightweight listing submission.
- Treat MTN MoMo/Airtel Money/Zamtel, escrow, delivery and tracking as integrations requiring provider approval, backend controls and test transactions.
- Distinguish peer-to-peer classifieds from managed retail fulfilment and auctions.
- This is competitor-product research, not a quantified customer survey. Validate demand with seller/buyer interviews before claiming customer consensus.

## First implementation slice
- Add /connect/ as the HTE Connect umbrella page.
- Add /market/ as the HTE Marketplace page linked from HTE Connect.
- Update Explore so HTE Connect and HTE Market link to these pages and are accurately labelled onboarding/early access, not fully operational marketplace modules.
- Use approved HTE contact details in clear contact links.
- Provide a seller-interest application that opens a prefilled WhatsApp message to HTE; it must say the message is a private application, not a published listing. No image, payment or identity documents are requested in this first intake.
- Provide buyer safety guidance and a contact path.
- Keep public catalogue empty/coming soon until a moderated listing backend exists.
- Quarantine old Firebase integration pending audit; do not copy its public-write behavior.

## Founder review and publication rule
Every seller application is private and pending. Only a founder-authorized backend workflow may transition a listing to approved/published. The front-end must never allow a seller to set approval status or write directly to the public catalogue. The initial WhatsApp intake is a manual private enquiry only; it does not create a listing record.

## Acceptance criteria
- HTE Connect links to HTE Marketplace.
- Explore links to both pages.
- Both pages use the shared HTE Universe layout and black/gold/silver styling.
- HTE Marketplace contains approved phone/email and no ZentriMark, Thomson Phiri, Stadium Restaurant or former contact details.
- Application messaging explicitly says no public listing is created until founder review.
- No live payment, escrow, seller verification, chat, tracking or listing publication is claimed without a working integration.
- No Firebase credentials or direct public-write code are copied into new pages.
- Astro check and production build pass before merge; PR remains draft until reviewed.
