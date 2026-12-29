# HTE Universe video production architecture

## Current operating decision

AI-generated video production is **paused**. The Kaggle/CogVideoX implementation in this branch is retained as an experimental, manual-only option for a future founder-approved pilot. It is not part of the daily promotion workflow, and it must not run on a schedule.

The active HTE promotion strategy is to advertise music and instrumental beats uploaded to HTE Universe, plus verified upcoming releases approved by the founder. Facebook and YouTube receive short, playable promotional/announcement videos only. YouTube uses Shorts-format vertical clips. Facebook uses playable native video/Reels where supported. No link-only post, static image, storyboard, or template is a substitute for a video.

## Promotion workflow

1. **Catalogue check** — use live Supabase and HTE website data. Verify each item is published before saying it is available now. For upcoming releases, verify status, date and founder authorization.
2. **Rights check** — use only HTE-owned or properly authorized footage and audio excerpts. A generic rights status does not automatically prove permission for every promotional use. If the permission for a preview is unclear, do not use that track's audio.
3. **Video production** — use existing HTE-owned/authorized footage or a genuine authorized short clip. Remove original camera audio when replacing it with an approved soundtrack. Do not re-upload full songs or third-party music videos.
4. **Brand finishing** — use the exact official `hte-universe-logo.jpg` from this repository. Do not redraw or substitute the logo. Use black, brushed gold #C5A45A, silver and white.
5. **Platform adaptation** — create YouTube Shorts and Facebook playable video drafts with platform-specific captions and verified HTE item URLs.
6. **Draft-only handoff** — attach the actual MP4 file to Buffer. Read back the draft and confirm the video asset, channel, caption, link and unscheduled status.
7. **Founder approval** — never schedule or publish without explicit approval. The only approved Facebook destination is the High-Tech Entertainment Page. The retired Hi-tech music promotion Page must never be used. Verify the connected YouTube channel identity before publishing.

## Current completed example — 29 December 2026

A generic HTE instrumental-beats promotional video was prepared from existing HTE1.mp4 DAW footage, the user-supplied Project_3.mp3 soundtrack and the exact official logo. It is 26.2 seconds, 720x1280, H.264/AAC. Original camera audio was removed; the source footage was retained in the central frame with a vertical branded layout.

This is a **general HTE instrumental-beats advertisement**, not a preview of the catalogue item “Free beats”. Do not claim that Project_3.mp3 is the same audio as that catalogue track, and do not reuse this generic clip as a track-specific advertisement.

The MP4 is stored in Google Drive as `HTE-Universe-Instrumental-Beats-Promo.mp4`. Viewer-only, undiscoverable link access is enabled solely for Buffer media retrieval. Buffer contains an unscheduled draft for the official High-Tech Entertainment Facebook Page and a draft for the connected YouTube channel. Both drafts were read back with an actual video/mp4 asset and status=draft. No public post was made.

The connected YouTube Buffer channel is currently labelled “High-tech entertainment use addition”. Verify that it is the official HTE Universe channel before publishing.

## Catalogue correction

The published track “Free beats” by L Junior ZM was incorrectly associated with the “Honda Fit” release. Its `release_id` was cleared to NULL. Its title, audio URL, artwork URL, publication status and rights status were preserved. It is now treated as a standalone published track until the correct release association is confirmed.

## AI pilot — dormant and manual-only

The following experimental assets remain in the repository:

- `ai-video/kaggle/hte_daily_ai_video.ipynb` — HTE-specific CogVideoX-2B notebook.
- `ai-video/kaggle/kernel-metadata.json` — private Kaggle notebook metadata.
- `.github/workflows/hte-daily-ai-video.yml` — manual `workflow_dispatch` only. There is no cron schedule. Do not run it unless the founder explicitly resumes the AI video pilot.

No Kaggle API credentials are required for the current music-promotion workflow. If the founder later resumes the AI pilot, credentials must be stored only as repository Actions secrets (`KAGGLE_USERNAME` and `KAGGLE_KEY`), never in source files or chat. Free GPU availability and quotas are not guaranteed.

## Safety and publishing safeguards

- AI video generation is paused; no scheduled AI jobs.
- No paid API, credits, subscription or upgrade without explicit approval.
- No fabricated artists, titles, dates, prices, rights, availability or links.
- No full-track or third-party full-video re-uploads.
- No public publishing without founder approval.
- Never target the retired Facebook Page.
- Never claim a script, image, storyboard or AI run is a finished video; require a real validated MP4.
