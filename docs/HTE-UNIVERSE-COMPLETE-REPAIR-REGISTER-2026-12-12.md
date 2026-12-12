# HTE Universe — complete repair register

Date: 12 December 2026  
Tracking PR: [#239 — consolidated app recovery, assistant and repair integration](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/239)  
Single integration destination: [PR #239](https://github.com/suwilanjisinkamba184-cmd/High-tech-entertainment-/pull/239)

This register consolidates the actionable findings from the integration review, subsequent repair notes, and the current source inspection. All application repairs and required app-integration website changes are tracked in PR #239; there is no separate PR #289. It is deliberately broader than the first repair patch. A review finding is a lead to verify against the current head, not proof that the issue is still present. Items marked “implemented/documented” still require fresh CI or device evidence where noted.

## Website changes retained during integration sync

- PR #246 website catalogue analytics and fail-closed SEO safeguards are merged into `main` and are being retained in this integration branch.
- PR #251 responsive HTE wordmark and Founder Studio logo sizing are merged into `main` and are being retained in this integration branch.
- PR #205 removes the dedicated Cloudflare download Worker and routes the website download request directly to the existing Supabase `hte-download-delivery` Edge Function. The function uses the hosted platform `cf-connecting-ip` header for fail-closed abuse limiting; this is not an authorization substitute. The change is source-only and does not deploy the function or apply database migrations.
- PR #241 update-checksum and embedded-player URL hardening, and PR #243 media-URL credential rejection and stale-download cleanup, are being integrated into this same application repair branch.
- The website changes are source integration only; this repair branch does not deploy the live GitHub Pages site.
- Preserve GitHub Pages hosting, canonical URLs, sitemap/indexing safeguards, the existing Supabase project and data policies.

## Blocking / major repair work

| Area | Required repair or evidence | Current disposition |
|---|---|---|
| Flutter/native Supabase configuration parity | Pass the same resolved public Supabase URL and publishable key into Flutter AAR and native Gradle; never introduce service-role credentials. | Earlier #239 follow-up says Dart defines were added. Revalidate on final head and with an override test. |
| Download acceptance coverage | Provide a safe, repeatable fixture for an app-managed DownloadManager audio record. Clearly distinguish browser-delivered catalogue downloads from app-managed offline records. | Documentation was clarified in #252; a deterministic fixture and actual Library playback test remain to be supplied/run. |
| Production upgrade compatibility | Test a production-signed APK with the same package ID as an in-place upgrade, preserving app data and DownloadManager records. Never uninstall or clear data for this test. | Runbook now documents the gate. Physical test remains NOT RUN until a correctly signed candidate is available. |
| Flutter/native authentication ownership | Prevent stale Flutter tokens from replacing a different native account after a failed sync or later native sign-in. Define one authoritative session handoff, handle sign-out/refresh races, and add cross-account regression tests. | Implemented on PR #239: native user identity is returned to Flutter, a different native account is imported before Flutter refresh, and auth changes are serialized/latest-event guarded. New pure policy tests added; full CI and device validation pending. |
| Legacy offline audio | Play completed legacy audio records without mediaId by DownloadManager ID; validate completion, audio type and local app-owned URI. | Implemented in #252 with JVM unit tests; still needs build and device validation. |
| Flutter playback widget tests | Mock or inject the playback EventChannel listen/cancel lifecycle without inventing playback events. | Implemented in #252; run Flutter tests on final head. |
| Local native build workflow | Document and execute Flutter 3.47.0 AAR generation before native Gradle build. | README updated in #252; verify clean-checkout workflow. |
| Optional-backend startup | Guard Supabase initialization and every account/session handler when public backend configuration is absent or client initialization fails. Preview must open without crashing. | Source has a readiness guard, but initialization ordering and failure paths need targeted tests and re-review. |
| Queue selection after filtering | Preserve the selected original queue item when unsupported media entries are filtered. If the selected entry is rejected, return an error rather than silently playing another track. | Implemented using original-index mapping and explicit regression tests for filtered, missing and out-of-range selections; final CI run pending. |
| Website temporary downloads | Remove the dedicated Cloudflare Worker; route browser requests directly to the existing Supabase Edge Function and validate trusted client-IP input for abuse limiting. | Implemented in PR #239 from PR #205; Worker source and HMAC proxy helper removed. No live Supabase deployment or migration applied. |
| Embedded player navigation | Allow only HTTPS URLs on approved YouTube/player hosts in the Android embedded-player WebView; reject credentials and unapproved destinations. | Added host allowlist and navigation interception; requires native tests and device validation. |
| Playable media URL credentials | Reject HTTPS media URLs containing embedded user information for both audio and video. | Added credential rejection and unit coverage; requires native test run. |
| Stale offline download metadata | Remove app metadata when DownloadManager no longer contains the referenced download. | Implemented; requires Android device validation. |
| Update APK checksum | Require a valid 64-character SHA-256 digest before downloading an update; reject missing or malformed digest. | Implemented fail-closed; requires release metadata and update-flow validation. |
| Sonic unsupported audio formats | Bypass Sonic cleanly for unsupported PCM/channel layouts (including multichannel) so Media3 normal playback remains available; retain mono/stereo processing. | Implemented: Media3 returns NOT_SET for non-PCM16 or channel counts outside 1–2; unit tests cover mono, stereo, multichannel, float PCM and unavailable native library. Keep Sonic disabled by default pending CI/device validation. |
| Download retry and URL freshness | Restore retry for failed app-managed downloads by resolving a fresh authorised URL from stable media identity. Never persist signed temporary URLs. | Unresolved; retry must not reuse expired URLs or weaken entitlement checks. |
| Playback handoff race | Invalidate pending queue/download resolutions when video or external Spotify/YouTube handoff begins. Older async requests must not restart audio after the handoff. | Implemented with a playback-generation gate that invalidates pending queue resolutions on newer queue, video or external-player requests; pure regression test added. |
| Voice assistant architecture | Replace ElevenLabs Conversation SDK path with the agreed in-app HTE assistant, “Hey HTE” activation and Kokoro/Sherpa-ONNX speech. HTE-only sources; no Google TTS. Include microphone permission, offline model lifecycle, cancellation, retry, and accessible manual activation. | Unresolved; current VoiceAssistantDialog still imports ElevenLabs. |
| Voice startup retry race | Keep a failed startup attempt guarded until its asynchronous cleanup finishes; ignore terminal callbacks from older attempts so they cannot tear down a newer session. | Unresolved and relevant while legacy SDK code remains; re-evaluate during the replacement. |
| Security/build/test gates | Verify app integrity and security policy wiring, URL/transport allowlists, dependency compatibility, API 34/35/36, Flutter, Kotlin, C++ DSP, CodeQL and GitHub Pages workflows on the final candidate. | Fresh checks are running on the consolidated PR #239 head; completion and final status must be verified before merge. |
| Physical acceptance | Test launch/fallback, auth, audio, video, provider handoff, offline downloads, account/Founder Studio, accessibility, backgrounding, and upgrade on supported retail devices. | NOT RUN / outstanding. |

## Additional implemented application repairs

- PR #210 Founder Studio bookings and analytics panels, safe deletion confirmation, download settings loading/error/retry states, profile-image MIME validation, accessible status announcements and the HTE gold theme are integrated in PR #239. These use existing database tables/RPCs; no migration or live schema change is part of this patch.
- The mini-player, YouTube poster fallback, filtered queue selection, playback handoff gate, Sonic format bypass, soft-knee limiter, and MediaController main-thread release guard have implementation and regression coverage. All still require final CI/device evidence.

## Remaining review findings — minor / functional / stability

These were reported in the PR #239 review and must be checked against the current branch:

1. **Member Center assistant action:** the visible action now opens the HTE Assistant text-first panel and no longer promises an active voice session.
2. **Library membership consistency:** if membership insert/delete commits but its timestamp update fails, notify observers of the committed change; make retry repair secondary work without duplicate inserts.
3. **Malformed YouTube URLs:** catch invalid UTF-8/percent escapes in URL path/query decoding and return null so stored poster thumbnails can still be used.
4. **Queue/video/external handoff:** implemented with the playback-generation gate and regression coverage.
5. **Mini-player state:** implemented by supplying the latest playback snapshot as StreamBuilder initialData.
6. **YouTube poster fallback:** implemented with exact-URL deduplication only; a CDN filename cannot suppress a YouTube thumbnail of the same quality.
7. **Sonic host-test robustness:** implemented with always-active CHECK assertions so Release/NDEBUG tests still validate.
8. **Sonic limiter behaviour:** implemented with a rational soft knee beginning below the final ceiling; below-knee samples remain unchanged and the final clamp is only a safety guard.
9. **Sonic settings application:** the Settings screen explains that saved Sonic settings apply after playback service restart; Sonic remains disabled by default.
10. **Media3 instrumentation cleanup:** MediaController lease release now asserts the Android main thread and does not swallow release failures; background playback remains owned by MediaSessionService.
11. **Download retry UI:** expose retry for failed records only when a fresh authorised URL can be resolved from stable identity.
12. **Voice assistant stale callbacks:** prevent callbacks from an older failed startup attempt from clearing or terminating a newer connection.
13. **Release acceptance documentation:** explicitly describe native OfflineDownloadManager metadata and lookup changes so they are included in regression coverage.
14. **Visual implementation documentation:** distinguish secure browser delivery from app-managed offline downloads; remove stale statements that new Flutter catalogue downloads are disabled.
15. **Transport-policy tests:** use otherwise-valid storage object paths and vary only scheme/port in HTTP and port rejection fixtures, so each test proves its intended guard.
16. **Library refresh duplication:** use the repository revision listener as the single Library refresh trigger after mutations; avoid duplicate refreshes and callbacks after widget disposal.
17. **Limiter test strength:** tests now verify below-knee preservation, above-knee reduction and the final ceiling using checks that remain active in Release.

The review grouped 27 minor comments across these areas; the list above consolidates overlapping locations and repeated variants into actionable repair units. Three additional nitpick comments were included in the review: two overlap the transport-policy and Library-refresh items above, and one overlaps limiter test coverage.

## Release gates — all must be evidenced

- [ ] Final PR head has fresh passing GitHub Actions runs and commit statuses.
- [ ] Flutter analyze and widget/unit tests pass.
- [ ] Native Kotlin unit tests, lint, and Android instrumentation pass.
- [ ] Android API 34, 35 and 36 validation passes.
- [ ] C++ Sonic tests pass in Debug and Release/NDEBUG configurations.
- [ ] CodeQL/security checks pass.
- [ ] Website GitHub Pages build passes without SEO/indexing/hosting changes.
- [ ] Production-signed same-package in-place upgrade test passes without data deletion.
- [ ] Physical-device acceptance passes on the agreed Android devices.
- [ ] No unapproved signing, package ID, Supabase project/schema/RLS, Media3 authority, or production release changes.

## Protected boundaries

- PR #289 does not exist in this repository and is not part of the build or integration plan; do not add it as a dependency.
- Do not change package ID `com.hightechentertainment.app`, production signing keys/certificate, Supabase project/schema/RLS/secrets, or Media3 as playback authority.
- Keep Compose as the production launcher/fallback until Flutter parity is physically verified.
- Keep Sonic disabled by default until its stability and performance gates pass.
- Keep the SIMON AI caller as a separate service; HTE may only emit the permitted, consent-backed booking/enquiry event.
- Do not publish build 55 / version 4.3.1 or create a production release from this repair draft.
