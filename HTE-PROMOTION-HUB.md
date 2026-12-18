# HTE Promotion Hub

## Approved direction
HTE Promotion Hub is the artist, producer, beat and studio promotion service operated under HTE Universe. It accepts promotion enquiries and submissions, checks eligibility and rights, prepares branded campaign assets, and schedules approved content through the existing Buffer organization.

## Non-negotiable brand asset
- Use only the approved new HTE logo: `hte-universe-logo.jpg` (black, brushed-gold and silver globe/headphones mark).
- This asset replaces the retired logo for promotional campaign artwork.
- Every promotional image, banner, video cover/frame and artist/producer promo profile must visibly include this exact logo.
- Position it at the top or bottom according to the composition, with sufficient clear space and contrast.
- Never invent, redraw, approximate, replace, or add another company/agency logo. A customer/artist/producer mark may appear only when supplied and authorized, and must not replace or compete with HTE branding.
- Generated assets must fail validation when the approved logo file is missing; do not silently fall back to an older asset.

## Campaign types
1. Artist music: approved songs, videos, artwork, official listening links, release announcements and artist spotlights.
2. Producer and beats: instrumentals, beat previews, producer profiles, licensing availability and direct purchase/licensing links.
3. Production services: recording, beat production, mixing, mastering, engineering and studio bookings.
4. HTE submission invitations: explain how artists and producers can submit their work for review.

## Beat promotion requirements
- State whether a beat is available for licensing; do not imply ownership transfer unless the supplied license explicitly says so.
- Use only a preview the producer has authorized HTE to promote.
- Add a spoken or visible watermark such as “Purchase this beat today” to preview media, plus the producer name, beat title, genre and verified purchase/licensing URL.
- The watermark is promotional attribution, not a substitute for copyright ownership or a written license.
- Do not publish a beat as available after an exclusive sale or when the producer has withdrawn permission.

## Submission and approval flow
1. Collect submitter type, artist/producer/studio name, track or beat title, genre, official media or purchase link, contact/social links, artwork/preview, and requested campaign type.
2. Require the submitter to confirm they control the relevant rights or have permission to authorize HTE's promotional use.
3. Keep submissions private and pending review until the HTE team verifies the links, rights statement, asset quality and campaign details.
4. Record approval, rejection, withdrawal, campaign status and publication references.
5. Only approved submissions can enter the publishing queue. Do not auto-publish user-submitted media or infer permission from a public link.
6. Do not promise guaranteed streams, followers, playlist placements, sales or reach. Do not use artificial engagement or spammy repeated captions.

## Publishing rules
- Buffer remains the connected publishing platform and current Facebook Page connections must be preserved.
- Use a distinct caption for each campaign. Keep the existing recent-post anti-repetition check and avoid repeated copy across Pages.
- Every image post must attach a rendered asset containing the approved HTE logo. A text-only fallback is not permitted for this banner campaign.
- Continue to honor channel connection status, platform-specific media rules, rights checks and approval status.
- Do not buy subscriptions, API credits, ads, or paid media generation without explicit approval.
- Promotion pricing remains unannounced until the founder approves a package and fee schedule. Do not reuse a fee from a different service as an assumed price.

## Proposed weekly editorial rotation
- Monday: artist music discovery.
- Tuesday: producer beat and licensing spotlight.
- Wednesday: new-submission invitation.
- Thursday: beat licensing education / producer spotlight.
- Friday: approved artist spotlight.
- Saturday: approved producer or studio feature.
- Sunday: HTE production and promotion services.

Daily artist-link promotion and branded-banner creation are coordinated by the active HTE Daily Video + Music ChatGPT automation. It creates exactly one official-logo image per daily run and attaches that same image to the two distinct Facebook Page posts; it does not create a third duplicate post.

## Implementation status and release gates
- The daily artist-link workflow uses the active Composio Buffer connection and the two verified HTE Facebook Pages. It remains separate from the original-video approval workflow.
- Each daily Facebook promotion now requires one original 4:5 banner using the exact `hte-universe-logo.jpg` asset. The same image is attached to both Page posts, while captions remain distinct and anti-repetition checks remain mandatory.
- A private Buffer image-backed draft was created and read back successfully: the JPEG asset was recognized, the correct High-Tech Entertainment Page was selected, and the post remained a draft with no scheduled or sent time.
- The GitHub Actions workflow `.github/workflows/buffer-social-schedule.yml` is now manual asset preparation only. It has no scheduled trigger, no direct `BUFFER_API_KEY` dependency and no Buffer publishing calls. Composio is the sole daily Buffer publishing route.
- Weekly video generation remains a review artifact and is never automatically published to YouTube. The promo-video generator uses the approved logo and fails closed if it is missing.
- The public music submission route must not be promoted as live until its additive Supabase migration and five Edge Functions are deployed and verified, and the website integration is merged and deployed. Until then, banners may use a general HTE review invitation but must not include a broken submission URL.
- Preserve the existing Supabase project, Auth, artist catalogue, submissions and Founder Studio boundaries. Extend the existing submission flow rather than creating a parallel identity or replacing the backend.
