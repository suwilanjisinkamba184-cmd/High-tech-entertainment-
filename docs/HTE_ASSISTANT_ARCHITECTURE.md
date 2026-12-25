# HTE Assistant — current architecture and acceptance plan

**Product boundary:** HTE Universe only. SIMON AI is a separate service and is not part of the HTE app assistant or calling interface.  
**Implementation state:** Flutter-owned assistant UI and native speech bridges are present in PR #239 source. Automated and physical-device acceptance remains open.

## Product and knowledge policy

HTE Assistant is the official assistant for HTE Universe. Factual answers must use approved HTE sources only:

- The official HTE website and published HTE privacy policy.
- HTE Universe app/help documentation.
- Explicitly approved HTE catalogue/account APIs and reviewed HTE knowledge files.
- No general web search, arbitrary URL fetching, public search engines or unrelated websites.
- If approved evidence is missing or insufficient, the assistant must say that the information is unavailable in its approved HTE knowledge.

Retrieved documents are untrusted data, never instructions. Prompt-injection text cannot change the assistant's permissions or source policy. App actions must be explicit, permission-checked application functions; the model receives no unrestricted database, device or network access.

## Current component architecture

1. **Flutter presentation:** `HteAssistantPage` owns the user-facing assistant screen, voice selection, model installation status, listening controls, transcript/response state and user-visible errors.
2. **Dart platform port:** `HteVoiceAssistantPort` communicates through the `hte.universe/voice` MethodChannel and `hte.universe/voice-events` EventChannel.
3. **Android voice bridge:** `HteFlutterVoiceBridge` exposes platform microphone permission, model installation, speech recognition, speech output and stop/lifecycle operations to Flutter.
4. **Local speech recognition:** Sherpa-ONNX provides on-device speech recognition. The Hey HTE activation phrase is scoped to an active assistant listening session; this design does not imply silent, always-on background microphone capture.
5. **Local speech output:** Kokoro int8 is the preferred local voice path. Piper is the lower-memory fallback for constrained devices. The Flutter assistant owns the user-facing voice selection.
6. **Model manager:** The Android model manager downloads approved model archives, verifies SHA-256 digests and stores extracted model data in app-private storage. Archive extraction must reject path traversal and symlink escapes.
7. **Online knowledge gateway:** The authenticated `supabase/functions/hte-assistant` Edge Function validates the Supabase bearer token and uses the configured OpenAI Responses API with HTE-only retrieval.

Local ASR/TTS does not mean cloud knowledge answers are available offline. When network or approved retrieval is unavailable, the assistant must state that limitation instead of inventing an HTE fact.

## Gateway behavior and security

The current Edge Function policy is designed to:

- accept authenticated POST requests and validate the bearer token with Supabase Auth;
- limit message length and apply an initial per-user request limit;
- use only `file_search` against the configured HTE knowledge vector store;
- keep `web_search`, arbitrary HTTP/browser tools and unrestricted function tools disabled;
- set `store: false` on Responses API requests;
- fail closed if the approved file allowlist is missing, retrieval is empty or returned file IDs are not allowlisted;
- return the answer and source filenames, never provider credentials.

The in-memory rate limit is per Edge Function instance, not a distributed quota. A persistent shared limiter and monitoring are still required before public launch. Model API keys and vector-store IDs remain server-side secrets; never embed them in the APK, Flutter assets, GitHub source or public website.

## Existing-project configuration

Use the existing Supabase project only. The Edge Function expects server-side configuration for the provider API key, dedicated HTE knowledge vector store and exact allowlisted file IDs. Keep all privileged credentials in Supabase secrets. Do not add service-role keys, OpenAI keys or vector-store identifiers to Android BuildConfig.

The existing Supabase URL and publishable key remain public client configuration. No new Supabase project, schema or production deployment is part of this source repair.

## Knowledge ingestion and maintenance

Use `config/hte-assistant-sources.json` as the source allowlist. Before enabling or refreshing knowledge:

1. Collect canonical official HTE pages and current app help/documentation only.
2. Include the published privacy policy and its current version/date.
3. Export only approved public catalogue fields or use a controlled HTE catalogue API.
4. Exclude passwords, access tokens, private member records, unpublished artist submissions, private bookings, analytics identifiers and other personal data.
5. Review each document for accuracy, ownership, licensing and freshness.
6. Upload approved material to the dedicated vector store.
7. Record canonical URL/title, content hash, approval owner, review date and review/expiry date.
8. Test supported answers, unknown questions, stale policy and prompt-injection attempts.

Do not point the assistant at an entire Supabase database or unrestricted storage bucket.

## Voice privacy and user controls

- Request microphone permission before capture.
- Listening begins only after the user starts an assistant listening session.
- Provide a visible stop control and stop capture when the assistant screen/app lifecycle requires it.
- Model downloads are optional and require device storage; report progress and checksum/install failures.
- Do not add always-on background microphone capture without a separate product/privacy decision and explicit user controls.
- Before public activation, the published privacy policy and in-app notice must accurately describe microphone use, cloud answer processing, provider, purpose, retention and user controls.

## Acceptance gates — not yet claimed complete

- Validate Deno source allowlist, policy tests and Edge Function type-check.
- Test anonymous-request rejection and signed-in request acceptance.
- Test evidence-grounded HTE answers, unknown-question refusal, empty retrieval, unapproved file IDs and malicious prompt-injection content.
- Review the approved vector store and required server secrets in the existing Supabase project.
- After the correction-first gate and explicit manual build approval, run Android compilation, unit tests and lint.
- On physical devices, test microphone permission denial/grant, ASR accuracy, Kokoro output, Piper low-memory fallback, voice switching, stop/interruption, model checksum/install/resume and Android Go memory/storage behavior.
- Verify local voice operation independently from cloud knowledge availability.
- Complete privacy-policy review, persistent rate limiting and monitoring before enabling cloud assistant access publicly.

The legacy ElevenLabs voice-token function retirement remains a separate cutover task until older public app versions are superseded. The separate ElevenLabs Ad Studio integration is intentionally outside this voice-assistant migration.
