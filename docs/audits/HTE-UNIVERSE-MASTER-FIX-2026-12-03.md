# HTE Universe — Master Fix Audit (3 December 2026)

## Scope and safety boundary

- Repository: `suwilanjisinkamba184-cmd/High-tech-entertainment-`.
- Working branch: `release/2026-12-03-master-candidate-v3` (PR #209).
- Audited head before this repair: `cbac5f9dacd7201c2ea4b0e6c75e1d50f03d16a7`.
- Production base: `main` at `de8240c426d7037b065ddf6a83579f4b1d89e14b`.
- PR #204 (`feat/android-flutter-jetpack-aar-integration`) is an ancestor of PR #209: GitHub comparison reports 78 commits ahead and zero behind. Do not merge #204 independently.
- This work is limited to the draft candidate branch. It does not merge a PR, change `main`, deploy an Edge Function, run a Supabase migration, alter production data/settings/secrets, change signing material, or publish an APK.

## Evidence from the latest candidate CI

Candidate SHA `cbac5f9` was tested by GitHub Actions on 2 December 2026:

- Flutter AAR generation, Flutter analysis and Flutter tests passed.
- Android unit tests and instrumentation smoke tests passed on API 34, 35 and 36.
- The Android matrix failed at `:app:lintDebug` on all three API jobs.
- The exact lint error was `UnsafeOptInUsageError` at `UniverseShell.kt:625`: the launcher callback constructs `HteFlutterActivity`, whose class is marked `@UnstableApi`, but the calling composable did not opt in.
- The Flutter action also warned that `cache-dependency-path` is not a supported input for `subosito/flutter-action@v2`.
- The pull-request path filter did not include `hte-universe-flutter/**`, the Flutter AAR build script, or its module template. Flutter-only changes could therefore miss this Android validation workflow.
- Website validation, website redesign validation, temporary-download validation, and CodeQL all passed for the same candidate SHA.
- The workflow had `contents: write` even though signed-candidate and public-release operations are explicitly disabled during recovery; its manual `publish_release` input was not wired to the hard-coded false release flag.

## Candidate fixes in this commit

1. Add the existing Media3 `@UnstableApi` marker to the `UniverseShell()` composable that launches `HteFlutterActivity`. This addresses the exact lint call site; it does not suppress lint globally or weaken lint severity.
2. Mirror the Flutter module, AAR script, and module-template paths into the `pull_request` trigger so Flutter changes cannot bypass Android validation.
3. Replace the unsupported Flutter-action cache input with the supported `pub-cache-key`, derived from the Flutter module `pubspec.yaml`.
4. Reduce this recovery workflow's GitHub token permission to `contents: read` and make manual dispatch validation-only. Public release and signed candidate generation remain disabled.

## Security review observations

- The temporary-download SQL RPC uses a transaction-scoped advisory lock keyed by the hashed visitor IP, counts the rolling one-hour quota and inserts the job in the same transaction, and enforces a unique request nonce.
- The RPC revokes execution from `PUBLIC`, `anon`, and `authenticated`, and grants execution only to `service_role`. The download-jobs table policy is also service-role-only.
- The Edge Function uses only the Supabase gateway `cf-connecting-ip` value for quota identity and fails closed if it is absent; it does not trust caller-supplied forwarded-IP chains.
- The function checks publication, direct HTE source platform, owned/licensed rights, download permission, branded HTE storage location, supported format, a 100 MiB maximum, and returns a 180-second signed URL from the private temporary bucket.
- Scheduled cleanup is authenticated with GitHub OIDC and constrained to the trusted repository, `main` ref, and cleanup workflow identity.
- GitHub's queried endpoints returned zero open CodeQL alerts for the PR #209 merge ref, zero open Dependabot alerts, and zero open secret-scanning alerts. Empty alert results do not independently prove every repository scanning feature is enabled.
- A remaining deployment prerequisite is a real Supabase-gateway test proving caller-supplied `CF-Connecting-IP`, `X-Forwarded-For`, and custom IP headers cannot alter the gateway-observed client address. The Edge Function has not been deployed as part of this audit.
- File size/MIME validation currently occurs after the private temporary copy. The candidate should retain the post-copy validation; source-object metadata preflight is a worthwhile additional cost-control improvement to test before deployment, not a reason to weaken current checks.

## Required verification after this commit

1. Confirm PR #209 receives a fresh run for Flutter, Android API 34/35/36, website, temporary-download validation, and CodeQL.
2. Require debug lint and release lint to pass; verify the release/R8 validation step is reached.
3. Keep production signing and publishing disabled during this validation cycle.
4. Complete the documented physical-device parity checks on the owner's Android 14 device, including Flutter/Compose fallback, playback, background audio, downloads, OAuth, Founder Studio, and Voice Companion.
5. Verify package `com.hightechentertainment.app`, version `4.3.1` / build `55`, and signing-certificate continuity only in an explicitly approved signed-candidate workflow.
6. Do not approve release until every master-plan gate is green and the owner approves the final artifact.

**Status:** targeted source and workflow repairs are prepared on the PR #209 candidate. This audit is not a release approval and does not claim that the new CI run has passed.
