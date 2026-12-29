# HTE Marketplace — Competitor Research and Product Requirements Register

**Research artifact:** `HTE Market place Redesign – Competitor & Market Analysis` (completed 2026-12-28).
**Product decision:** HTE Connect is the umbrella; HTE Marketplace is its physical-goods commerce module.
**Evidence standard:** Competitor feature observations are not proof of customer demand. The research report is a competitor scan, not a statistically representative customer survey. Validate demand with Zambian buyer and seller interviews before claiming consensus.

## Competitor landscape

| Platform | Observed positioning / capabilities in the research | Product implication for HTE | Evidence status |
|---|---|---|---|
| TRADEit Zambia | Listings and auction-style selling; seller listing/membership fees; buyer and seller arrange payment and delivery directly. | Be explicit about fees and transaction responsibility. Consider auctions only if validated and supported by a clear moderation model. | Source-backed in the research; confirm current terms before launch. https://tradeitzambia.com/ · https://tradeitzambia.com/terms-conditions/ · https://tradeitzambia.com/faqs/ |
| ZamPlace | Free listing proposition, smart search, location-based results, chat, seller profiles and ratings. | Treat low-friction seller onboarding, local discovery and communication as competitive expectations; do not copy ratings without transaction eligibility and abuse controls. | Source-backed product description; verify current app behavior. https://play.google.com/store/apps/details?id=com.cresora.zamplace |
| ZedMarket | Map-based discovery, keyword/category search, seller messaging and call/SMS/WhatsApp contact, reporting and buyer-safety guidance. | Prioritize location-aware discovery, clear contact paths, reporting and prominent anti-scam guidance. | Source-backed product description; verify current app behavior. https://play.google.com/store/apps/details?id=app.zedmarket.twa |
| ZedMall | Managed shopping model, ZMW pricing, local mobile-money options and shipment updates. | Local payment and fulfilment are important benchmarks, but require approved providers, reconciliation and operational support before HTE advertises them. | Source-backed website review; verify checkout and coverage before making comparisons. https://zedmall.co.zm/ |
| Jumia / Jumia Logistics | Marketplace operations with payment and logistics capabilities; logistics material describes delivery through pick-up/drop-off points and third-party partners. | Treat delivery as a partner-led operational workstream; do not promise nationwide coverage or tracking without signed partners and tests. | Source-backed corporate logistics description. https://group.jumia.com/business/logistics |

### Adjacent alternatives named in the research

Facebook Marketplace, OLX Zambia, ShopZed, Shoprite and KmartZ were identified as adjacent alternatives or retail competition. The retained research artifact does not provide sufficiently detailed, source-linked feature evidence for each of these names. Keep them on the competitor watchlist, but do not publish comparative claims until current product pages, terms or app behavior are checked.

## Cross-market findings and implications

1. **Trust and fraud prevention:** Competitors emphasize in-person inspection and caution around advance mobile-money transfers. HTE should show practical safety advice near buyer actions, provide reporting, and make moderation status clear. Verification badges must only follow a documented check.
2. **Seller onboarding:** Free or low-friction listing is a visible competitor proposition. HTE should keep application steps lightweight while retaining private intake and founder review before publication.
3. **Discovery:** Search, category navigation, price sorting, location results and map discovery recur across products. HTE MVP should prioritize category, keyword, price and town/province filters; radius/map discovery can follow when location data and mapping are reliable.
4. **Communication:** Call, WhatsApp and in-app chat are common contact patterns. Start with clear, consent-based enquiries; add in-platform messaging only with authentication, rate limits, abuse reporting and moderation.
5. **Payments:** Mobile money is locally relevant, but peer-to-peer marketplaces often leave payment arrangements to buyers and sellers. HTE must not imply that displaying a seller's number is payment processing. MTN MoMo, Airtel Money, cards, COD or escrow require provider onboarding, secure server-side transaction verification, reconciliation and support.
6. **Fulfilment:** Managed platforms demonstrate the value of delivery updates and partner networks. HTE should start with transparent pickup/collection arrangements and only add courier booking/tracking after partner agreements and operational testing.
7. **Fees and monetization:** Competitor models vary between free listings and seller fees. HTE should publish a transparent fee schedule before charging and test seller willingness to pay rather than assume a preferred model.
8. **Mobile usability and SEO:** Design for low-friction mobile browsing, readable product information, accessible controls and indexable category content. A PWA/app and push notifications are later-stage work, not prerequisites for a safe web MVP.
9. **Support and disputes:** Provide a clear support contact and reporting process first. A formal dispute service must define eligibility, evidence, response times and responsibility before it is promised.

## Prioritized HTE requirements

| Priority | Requirement | Acceptance evidence |
|---|---|---|
| P0 | Private seller application and founder-controlled publication | A seller cannot publish directly; pending submissions are not returned by public catalogue queries; moderation actions are auditable. |
| P0 | Buyer safety and listing/user reporting | Safety guidance is visible; report intake has an owner and response process; abuse is rate-limited. |
| P0 | Accurate status and transparent fees | Pages distinguish live, onboarding, planned and unavailable capabilities; no unapproved fee or payment claim. |
| P1 | Search and filters | Keyword, category, price range, condition and town/province filters work against approved listings only. |
| P1 | Seller profile and contact consent | Public fields are minimized; contact details appear only with seller consent and approval. |
| P1 | Buyer/seller communication | Enquiries work with spam controls, privacy notices and reporting. |
| P2 | Ratings and reviews | Only eligible completed transactions can create reviews; moderation and appeal process exists. |
| P2 | Payment integrations | Provider approval, server-side verification, reconciliation, refunds/failure handling and security review pass before release. |
| P2 | Delivery and tracking | Named partners, coverage, pricing, status updates and support responsibility are documented and tested. |
| P2 | Auctions, boosts and paid promotion | Product/legal rules, anti-manipulation controls and transparent fees are specified before implementation. |

## Product boundaries

- The legacy ZentriMark HTML contains no confirmed auction or bidding workflow; do not promise auction continuity based on the supplied file.
- The legacy page's Mobile Money number field is seller contact information, not a payment integration.
- HTE Marketplace must not display invented products, sample sellers, fake ratings or unverified badges.
- HTEPay/escrow, card and mobile-money checkout, in-app chat, verified sellers, dispute resolution, delivery tracking and paid boosts remain planned until implemented and independently tested.
- This research does not establish market size, competitor market share, customer satisfaction scores or statistically representative pain-point prevalence.

## Source and validation register

- TRADEit Zambia: https://tradeitzambia.com/ ; https://tradeitzambia.com/terms-conditions/ ; https://tradeitzambia.com/faqs/
- ZamPlace app listing: https://play.google.com/store/apps/details?id=com.cresora.zamplace
- ZedMarket app listing: https://play.google.com/store/apps/details?id=app.zedmarket.twa
- ZedMall: https://zedmall.co.zm/
- Jumia Logistics: https://group.jumia.com/business/logistics
- Adjacent watchlist requiring fresh evidence: Facebook Marketplace, OLX Zambia, ShopZed, Shoprite and KmartZ.

Before launch, refresh each source, record access date and exact observation, and add direct buyer/seller interview evidence with consent. Do not turn competitor feature descriptions into claims that users have reported a problem unless the user evidence exists.