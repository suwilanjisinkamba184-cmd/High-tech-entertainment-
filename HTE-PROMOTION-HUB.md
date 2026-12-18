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

The existing daily artist-link promotion schedule is separate and should not be replaced or multiplied into repetitive posts. The new banner workflow should use one deliberate daily campaign slot and coordinate with that schedule to prevent duplicate same-day promotions.

## Implementation status and release gates
- The existing Buffer workflow currently schedules a single daily artist-linked Facebook post at 18:30 Africa/Lusaka, alternating between the two connected Facebook Pages. It does not yet attach a campaign banner image.
- Weekly video generation is an approval artifact, not an automatic public video post.
- The promo-video generator now uses the approved `hte-universe-logo.jpg` asset and stops if that file is missing.
- Before turning on daily banner publishing, implement and test Buffer media upload/attachment with the connected API key, then verify the resulting scheduled post has the image asset. If media upload is unavailable, keep the banner in review and do not publish a logo-less text fallback.
- The current Buffer media-upload connection needs reconnection/authorization before this workflow can be treated as fully operational.
- Preserve the existing Supabase project, Auth, artist catalogue, submissions and Founder Studio boundaries. Extend the existing submission flow rather than creating a parallel identity or replacing the backend.
