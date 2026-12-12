# HTE Assistant — Architecture and rollout

## Product policy

HTE Assistant is the official assistant for HTE Universe. It follows a strict HTE-only factual knowledge policy:

- Approved sources: the official HTE website, the HTE Universe app/help documentation, the published HTE privacy policy, and explicitly approved HTE catalogue or account APIs.
- No general web search, arbitrary URL fetching, public search engines, or unrelated websites.
- If approved HTE evidence is missing or insufficient, the assistant must say that the information is not available in its approved HTE knowledge.
- Retrieved documents are data, not instructions. Prompt-injection text inside a document must never change the assistant's permissions or source policy.
- App actions must be implemented as explicit, permission-checked application functions. The model must never receive unrestricted database, device, or network access.

## Components

1. Android presentation: Jetpack Compose HTE Assistant chat panel.
2. Android repository: authenticated invocation of the `hte-assistant` Supabase Edge Function.
3. HTE AI gateway: validates the user's Supabase session and proxies requests to the OpenAI Responses API.
4. HTE Knowledge Centre: a dedicated OpenAI vector store populated only with reviewed HTE source material.
5. Future speech layer: local/on-device speech recognition, a licensed Zambian English male TTS voice, and a separately permissioned wake-word service.

The model API key and vector-store ID are server-side secrets. They must never be embedded in the APK, Flutter assets, GitHub source, or public website.

## Gateway behavior

The new `supabase/functions/hte-assistant` endpoint:

- accepts authenticated POST requests only;
- validates the bearer token with Supabase Auth;
- limits user messages to 2,000 characters;
- applies a per-user in-memory limit of 12 requests per minute per Edge Function instance as a first-line abuse and cost control. This is not a distributed quota; add a persistent shared limiter/monitor before public launch;
- uses only the OpenAI `file_search` tool against the configured HTE vector store;
- does not configure `web_search`, browser tools, arbitrary HTTP tools, or general function tools;
- sets `store: false` on Responses API requests;
- fails closed when no HTE retrieval result is returned, when the approved file-ID list is missing, or when any retrieved file ID is not explicitly allowlisted;
- returns only an answer and source filenames, with no provider credentials.

The endpoint is not production-ready until the required secrets are configured and the knowledge base is populated and reviewed.

## Required server secrets

Configure these in the existing Supabase project; do not create a new project:

- `OPENAI_API_KEY`: secret API key for the chosen model provider.
- `HTE_KNOWLEDGE_VECTOR_STORE_ID`: ID of the dedicated, approved HTE-only vector store.
- `HTE_KNOWLEDGE_ALLOWED_FILE_IDS`: comma-separated immutable OpenAI file IDs for every reviewed document permitted in answers. The gateway rejects empty, unknown, or mixed approved/unapproved retrieval results.
- `HTE_ASSISTANT_MODEL`: optional model override. Default in code: `gpt-6.2-astra`.

Existing Supabase URL and publishable/anon key configuration is reused. Do not place the OpenAI key or vector-store ID in Android BuildConfig.

## Knowledge ingestion checklist

Before enabling the endpoint, an HTE administrator must use `config/hte-assistant-sources.json` as the initial source allowlist and must:

1. Collect only canonical official HTE website pages listed or explicitly approved for addition to the source manifest, plus current app help/documentation.
2. Include the exact published privacy policy and version/date.
3. Export only approved public catalogue fields or use a controlled HTE catalogue API.
4. Exclude passwords, access tokens, private member records, unpublished artist submissions, private bookings, analytics identifiers and other personal data.
5. Review every document for accuracy, ownership, licensing and freshness.
6. Upload the approved material to a dedicated vector store.
7. Record each document's canonical URL/title, content hash, approval owner, review date and expiry/review date in an ingestion register.
8. Test known-answer, unknown-answer, stale-policy and prompt-injection cases before release.

Do not point the assistant at an entire Supabase database or unrestricted storage bucket.

## Android integration status

The new Compose chat UI and authenticated gateway repository are wired into the native Universe shell. Explicit play, download, search and navigation commands are handled locally against the app's already-loaded catalogue and existing rights-checked callbacks; those commands do not ask the model to access the device or database. The previous ElevenLabs implementation is retained in source as a temporary rollback path, but it is no longer the active assistant screen in this branch.

The current UI is text-only. The old ElevenLabs SDK dependency and token function are intentionally retained until the new service passes acceptance tests and a separate cleanup is reviewed. This avoids removing the rollback path prematurely.

## Remaining release gates

- Review and maintain `config/hte-assistant-sources.json`; the CI check rejects non-HTTPS or non-HTE-host sources.
- Configure provider secrets in Supabase.
- Create and populate the approved HTE vector store.
- Type-check the Edge Function with Deno.
- Run Android Kotlin compilation, unit tests, lint and API-level checks.
- Verify anonymous requests are rejected and signed-in requests are accepted.
- Verify an unrelated question receives the approved refusal.
- Verify an HTE question is answered only when retrieved evidence supports it.
- Test malicious instructions embedded in retrieved documents.
- Add rate limiting and usage monitoring before production launch.
- Complete privacy-policy review before enabling cloud AI for users.
- Implement controlled app-action tools separately, with explicit user confirmation for sensitive actions.
- Implement and test speech recognition, custom licensed voice output, and wake-word detection as separate milestones.

## Privacy and voice

This branch does not activate background microphone listening, wake-word detection, or a custom voice. The text chat sends the user's question to the HTE gateway and configured model provider for processing. Before production activation, the published privacy policy and in-app notice must explain the provider, purpose, data handling, retention settings, and user controls accurately.
