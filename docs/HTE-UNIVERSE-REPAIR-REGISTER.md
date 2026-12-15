# HTE Universe — Consolidated Repair Register

**Integration PR:** [#239 — HTE Universe single consolidated integration](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/239)  
**Only integration branch:** `integration/hte-universe-ui-recovery-2026-12-07`  
**Production branch:** `main` (must remain unchanged until release gates pass)  
**Status:** Active — not release-ready  
**Last source/document review:** 15 December 2026

This register is the operational checklist for application recovery. The [Master Audit and Recovery Plan](HTE-UNIVERSE-MASTER-AUDIT-AND-RECOVERY-PLAN.md) contains the detailed architecture, historical findings, and acceptance criteria. The [Website Expansion Plan](HTE-UNIVERSE-WEB-EXPANSION.md) is a separate phased website scope and is not a claim that those future modules are already delivered.

## Protected invariants

- Flutter is the only user-facing app UI. Kotlin/Android is limited to platform services, Media3 and embedded platform surfaces.
- Keep package ID `com.hightechentertainment.app`, production signing certificate/keystore identity, Supabase project/schema/RLS/secrets, GitHub Pages hosting, canonical URLs and sitemap policy unchanged.
- Keep SIMON AI caller separate from the HTE app UI and calling behavior.
- Do not merge PR #239, deploy Supabase, publish an APK, change signing identity, or publish version 4.3.1/build 55 until every applicable gate passes.
- Do not start a fresh Android build until source corrections and required documents have been reviewed and synchronized, then Flutter format/analyze/tests pass.

## Workstream register

| Workstream | Source status | Required evidence before release |
|---|---|---|
| Flutter-only shell and legacy Compose retirement | Source migration is present in PR #239; the Flutter activity is the app launcher and former Compose screens/dependencies are removed per the current source review. | Fresh API 34/35/36 build, navigation/deep-link/auth regression tests, device verification that no legacy Compose UI or Activity is reachable. |
| Netflix-style catalogue and responsive UI | Flutter catalogue shell and cinematic rails are present. | Full route-by-route visual/interaction review on compact phones, tablets and larger text; verify loading/empty/error states, scrolling, focus and navigation. |
| YouTube embedded playback | Official YouTube IFrame Player route is present. Legacy external/native handoffs are fail-closed. | Test playable, private, deleted and embedding-disabled videos; ensure all stay in-app and unsupported content is not falsely presented as playable. |
| HTE-hosted video playback | Flutter route with embedded Android Media3 PlatformView is present; standalone native video Activity was removed. | Device tests for actual playback, buffering, seek/controls, fullscreen, rotation, route disposal, background/foreground and network loss. |
| Audio and offline library | Media3 remains the playback authority; rights-checked temporary download flow and fresh-URL retry are implemented. | Re-run rights/branding tests, offline queue/migration/delete/cancel tests, service recreation, audio focus, notification and Bluetooth controls; verify signed URLs are never persisted. |
| Founder Studio | Flutter owner-console sections and role checks are present in source. | Real owner and non-owner sessions; verify backend/RLS authorization and real CRUD/publish/upload/delete, bookings, inbox, analytics, marketing and download-branding actions. UI presence alone is insufficient. |
| HTE Assistant | Sherpa-ONNX ASR, Kokoro int8 TTS and Piper low-memory fallback are implemented in the native platform layer and exposed to Flutter. | Permission and active-listening UX, model checksum/install/resume, ASR/TTS, voice selection, stop/interruption, offline/online HTE-only knowledge and low-memory device tests. |
| Security and backend boundaries | Existing Supabase identity and server-side rights/role checks are preserved in source. | Fresh security SQL, RLS, allowlist, secret scanning, CodeQL and optional-backend startup tests. No production migration/deployment as part of source validation. |
| Website and SEO | GitHub Pages/Astro changes are retained in PR #239. | Fresh Astro build, route/canonical/robots/sitemap validation, responsive/accessibility checks and deployment verification after approval. |
| Signing and release | Release workflow is configured to protect production signing and publishing. No signed candidate is authorised by this register. | Compare signer certificate SHA-256 against known production identity, verify same-package in-place upgrade, APK metadata/version and install/launch on supported devices. |

## Latest CI evidence and correction

- Android workflow run `49563678506` checked out merge ref `22ffc1244ccd47fa32e1a071be5103220bb0e2dc`, containing PR head `fce2992e8d23283e88881a7434df6f0c1ca40c35`.
- All API 34/35/36 Android jobs failed in the Flutter validation step before Android SDK setup, AAR generation, Gradle compilation, emulator tests, lint or APK packaging.
- Flutter reported 45 passing tests and one failure: `android_media_ports_test.dart` still expected the retired `openVideo` native Activity channel call.
- Commit `4ae9de17756661e02a5c031c074fe0859dd14041` corrected that stale test to expect `flutter_embedded_video_required` and zero native channel calls. This correction has not yet been verified by a subsequent workflow run.
- HTE Assistant workflow run `49563678243` failed at the same Flutter validation stage; its Deno allowlist, policy tests and type-check passed.
- CodeQL run `49563678247`: JavaScript/TypeScript analysis passed; Java/Kotlin analysis was still in progress at the time of review.
- Website validation, website redesign validation, temporary download delivery validation, Supabase migration/security SQL validation and HTE Sonic native DSP tests passed in that workflow batch. These results do not prove Android readiness.
- Flutter dependency resolution reported four packages with newer versions incompatible with current constraints. Review compatibility deliberately; do not blindly upgrade or loosen dependency constraints.

## Ordered next steps — do not skip

1. Finish source review for stale native video handoffs and stale tests; update this register and the Master Audit whenever evidence changes.
2. Review the app-facing documents for contradictory pre-migration claims; preserve historical findings but clearly label superseded source states.
3. Complete the static/source review of Flutter catalogue, YouTube and HTE-hosted players, Founder Studio authorization/actions, assistant bridge, offline download rights, and startup/lifecycle behavior.
4. Only after steps 1–3 are complete, run Flutter formatting, analysis and the full Flutter test suite.
5. If Flutter validation passes, run Android API 34/35/36 compilation, instrumentation, lint and packaging validation, followed by CodeQL and website/security checks.
6. Complete physical-device and real-account acceptance.
7. Verify production signing certificate continuity and same-package in-place upgrade.
8. Only then consider marking PR #239 ready, merging, deployment or APK publication. Each production action requires its own approval and applicable checks.

**Current decision:** No fresh Android build has been deliberately started after commit `4ae9de17756661e02a5c031c074fe0859dd14041`. The previous automatic PR workflow failure is recorded above. No merge, release, APK publication or Supabase deployment is authorised.
