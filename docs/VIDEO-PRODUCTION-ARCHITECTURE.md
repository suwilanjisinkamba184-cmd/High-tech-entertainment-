# HTE Universe video production architecture

## Status

This is the implementation plan for replacing the repetitive template-only video process with an AI-assisted production pipeline that does not require the founder to own an NVIDIA workstation.

The repository's current `scripts/create_daily_marketing_video.py` is a deterministic Pillow/FFmpeg motion-graphics renderer. It is not an AI video generator. Its short weekly text rotation explains why successive outputs can look repetitive. It is retained only as a fallback render.

## Target flow

1. **Daily job/orchestrator** — the existing `HTE Daily Video + Music` automation remains the single daily schedule owner (08:00 Africa/Lusaka). Do not create a second daily automation.
2. **Brief and originality check** — create a fresh concept, scene prompts, caption and shot list; compare with recent HTE outputs/ideas and reject near-duplicates.
3. **Remote AI rendering** — pilot the open-source `alirezayaned/AI-Video-Generation` CogVideoX-2B notebook on Kaggle or Google Colab free GPU. The repository describes multi-scene generation and FFmpeg stitching. Free accelerator availability, usage quotas, session limits and notebook execution rules are controlled by the host platform and are not guaranteed.
4. **Brand finishing** — download the rendered scenes, assemble with FFmpeg, add captions and the exact official `hte-universe-logo.jpg` from this repository. Do not use `high-tech-logo.svg` as a substitute.
5. **Validation** — require a non-empty MP4, valid video stream, expected portrait dimensions, sensible duration, audible/intentional audio policy, successful logo overlay, and a fresh concept fingerprint before marking a render complete.
6. **Private handoff** — store the validated MP4 in a private/restricted staging location and create a Buffer Idea/draft with the asset and platform-specific caption. Do not auto-publish the generated video.
7. **Founder approval** — only publish after explicit review. The only approved Facebook destination is the High-Tech Entertainment Page. Never target the retired Hi-tech music promotion page. Do not publish music-link promotions to YouTube.

## Free compute reality

- GitHub Actions is suitable for orchestration, metadata checks, FFmpeg finishing, artifact handoff and status reporting. Its standard hosted runners are not a free, unlimited AI video GPU service.
- Kaggle or Colab may provide free GPU sessions, but availability, quotas, maximum session length, account eligibility and unattended execution can change. A free notebook run is a pilot, not a guaranteed daily production SLA.
- The founder's Android phone is not a practical host for CogVideoX inference.
- If a free GPU session is unavailable, report the blocker and save a script/storyboard or use the explicitly labelled non-AI fallback. Never claim that a video was AI-generated unless a real MP4 from the model exists and passes validation.
- No paid API, credits, subscription or upgrade may be used without explicit founder approval.

## Model and licensing guardrails

- Pilot: [AI-Video-Generation](https://github.com/alirezayaned/AI-Video-Generation), using CogVideoX-2B on a free Colab/Kaggle GPU.
- Do not use that project's optional AudioLDM2 sound-effects stage for HTE commercial outputs: its README identifies that component as CC-BY-NC-SA-4.0 (non-commercial). Use narration or audio assets whose licenses explicitly permit commercial use.
- Before publishing any model-generated output, review the selected model and dependency licenses, source-image rights, voice rights, music rights and any platform disclosure requirements.
- Keep model execution outside the HTE production website and mobile app. The pipeline must not introduce a new public endpoint or expose API keys in browser code.

## Current safeguards introduced in this branch

- The legacy `daily-marketing-video.yml` workflow is manual-only and saves a fallback render as an artifact; it no longer auto-publishes directly to Facebook.
- The legacy `buffer-social-schedule.yml` workflow is disabled as a scheduled publisher. It previously targeted two Facebook channels, including the retired page, and could duplicate the separate daily automation.
- The fallback renderer now loads `hte-universe-logo.jpg` and fails closed if the official asset is missing.
- The existing daily automation and its schedule are not changed by this repository branch.

## Remaining integration work

1. Confirm the founder can sign in to Kaggle (preferred pilot) or Colab and has free accelerator access.
2. Run one small test notebook manually and verify model inference, runtime, MP4 output and licensing.
3. Add a secure, user-authorized remote execution handoff. Store Kaggle credentials only as repository Actions secrets or an approved secret manager; never commit them.
4. Implement upload/download and private staging, then connect the validated asset to a Buffer Idea.
5. Run an end-to-end test in draft-only mode. Do not enable automatic public publishing.

## Acceptance criteria

- A genuine model-generated MP4 exists; a script, prompt, storyboard or Buffer Idea does not count as a video.
- The video concept differs materially from recent HTE outputs.
- The exact official HTE logo is visibly overlaid after generation.
- Commercial-use rights are checked for every model, voice, sound and input asset.
- The MP4 passes validation and is available in private staging.
- A Buffer draft is read back successfully and points to the actual video asset.
- No post is published without founder approval; no retired page is targeted.
