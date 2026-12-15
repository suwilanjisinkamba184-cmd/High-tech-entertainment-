# HTE Universe — Coding Agent Instructions

## Mission
Make small, reviewable, tested changes to HTE Universe. Read this file and the current release-acceptance document before changing application code.

## Architecture and ownership
- Flutter/Dart is the only user-facing application UI and navigation shell.
- Kotlin/Android provides platform services and embedded media surfaces only. Compose screens and dependencies are retired; do not reintroduce Compose as an alternate app UI.
- Android Media3 remains the single playback engine. Flutter must use the existing native media bridge and playback service; do not add a second playback engine.
- HTE Sonic Engine is an opt-in C++17 DSP core connected through JNI and the existing Media3 audio-processing path. It remains disabled by default until physical-device acceptance passes.
- Supabase is the existing backend and source of truth for the shared catalogue and account data.

## Protected invariants — do not change without explicit approval
- Android application ID/package: `com.hightechentertainment.app`.
- Existing signing certificate, keystore, key alias, signing configuration and release identity.
- Supabase project URL/identity, schema, migrations, RLS policies, credentials and secrets.
- Existing Android Media3 playback service and platform integrations used by Flutter.
- Existing HTE logo artwork and approved black / metallic-gold / silver brand identity.
- Do not publish APKs, create production releases, or merge draft PRs as part of routine work.
- Do not change ABI filters, minimum SDK, app identity or release signing to make a local build pass.

## Engineering workflow
- Work on the requested feature branch. Do not push directly to `main`.
- Keep pull requests draft until implementation and relevant checks pass.
- Run Flutter `flutter pub get`, `flutter analyze` and `flutter test` for Flutter changes.
- Run Android unit tests and build validation for Kotlin/Compose changes; run the API 34/35/36 CI matrix where configured.
- Run the HTE Sonic CMake/CTest suite for native DSP changes.
- Physical-device claims require actual device test evidence. CI success is not proof of OEM launcher, audio latency, battery, memory or playback acceptance.
- Inspect failing job logs and fix the underlying issue; do not weaken tests or disable checks to manufacture a pass.

## Security
- Never commit, print or paste API keys, provider keys, Supabase credentials, signing keys, keystores, `.env` files or local databases.
- Never expose provider/API keys in Flutter or other mobile-client code. Any production AI integration must be server-side.
- Do not bind local development services to public interfaces or create public tunnels unless explicitly approved.
- Preserve least privilege and existing RLS enforcement.

## FreeLLMAPI and coding agents
- FreeLLMAPI is an optional local development/model gateway for coding-agent experiments. It is not an approved production dependency for the HTE mobile app or public AI features.
- Keep FreeLLMAPI bound to loopback (`127.0.0.1`) during local development. Do not expose its dashboard or API publicly.
- Provider free-tier quotas, availability, tool support and terms can change; never describe them as unlimited or guaranteed.
- Do not add FreeLLMAPI credentials or provider keys to this repository.
- Composio is an integration/action layer; FreeLLMAPI supplies model inference; Codex or another coding agent performs code work; GitHub Actions validates changes. These roles are separate.
- Any proposal to use FreeLLMAPI for user-facing production inference requires a separate security, provider-terms, reliability and cost review plus explicit approval.
