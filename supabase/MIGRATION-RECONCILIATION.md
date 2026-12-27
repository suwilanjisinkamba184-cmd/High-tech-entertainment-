# Supabase migration reconciliation inventory

## Latest production verification (2026-12-27)

This section supersedes the 2026-12-02 note below that described the download nonce unique index as missing.

- Read-only production inspection confirms `public.hte_download_jobs_request_nonce_key` exists as a **unique partial index** on `request_nonce` where the nonce is not null.
- The live `public.hte_download_jobs` table currently has zero rows, zero null nonces and zero duplicate nonce rows.
- No production migration is required for this index, and no DDL was applied during this verification.
- The live migration ledger contains the later December 2026 artist-link, founder-owner, Founder Studio operations, private music-submission and foreign-key-index migration versions. Keep those exact ledger versions aligned with their source files.
- The production download Edge Function is currently version 9; no production deployment was made during this work. The revised branch uses Supabase Auth to verify a member's access token, requires a caller-generated one-time request nonce, and applies the rolling-hour quota to a server-side hash of the authenticated user ID. It does not trust client-supplied IP headers or require an external proxy secret. The website caller update is isolated in PR #278 and must be reviewed alongside this backend contract before release. Cleanup remains restricted to the trusted GitHub OIDC workflow.

**Project:** `wqrxacjbsldbnoekbkbf`  
**Audit date:** 2026-12-02  
**Live migration ledger:** 57 records  
**Repository formal migrations:** 62 numbered files (+ one non-standard SQL file)  
**Live version coverage:** 53/57 exact-version matches; four live-only versions map to source equivalents under alternate timestamps

## Status

The repository contains 62 numbered migration files. The live Supabase ledger contains 57 versions: 53 match source filenames exactly, while four live-only version IDs correspond to source migrations recorded under different timestamps. This is **version reconciliation, not yet a clean-replay certification**. Several early migrations were reconstructed from live catalog metadata, and several related migrations are intentionally consolidated into one source file with no-op version markers.

The 2026-12-02 read-only audit verified the resulting live objects for the four alternate-version migrations: the client privilege grants match the source, the contact rate-limit function has the expected empty search path, and the Founder-only content policies are present. The atomic download quota function and request_nonce column are present, but the unique request_nonce index expected by the source migration is missing. The live download-jobs table currently has zero rows and no duplicate nonces, so that index can be added safely after clean-replay validation.

Do not reset or replay the production database. The live project also contains an empty legacy `public.public` table with RLS enabled and no application-code references; it is intentionally excluded from the clean application schema baseline. The additional source files are classified below as already-applied effects, alternate-version equivalents, no-op markers, or the one remaining index action. No production migration was applied during this audit.

| Live version | Live migration name | Source file | Recovery method |
|---|---|---|---|
| `20261027232300` | `add_admin_audio_update_policy` | `supabase/migrations/20261027232300_add_admin_audio_update_policy.sql` | Reconstructed baseline combining setup/admin policies plus the previously untracked videos table and initial Founder write policies |
| `20261028002834` | `fix_hte_catalog_schema_and_storage` | `supabase/migrations/20261028002834_fix_hte_catalog_schema_and_storage.sql` | Consolidated marker; final baseline schema is in 20261027232300 |
| `20261028002944` | `optimize_hte_admin_rls_policies` | `supabase/migrations/20261028002944_optimize_hte_admin_rls_policies.sql` | Consolidated marker; final initial admin policies are in 20261027232300 |
| `20261028102747` | `profiles_and_private_avatars` | `supabase/migrations/20261028102747_profiles_and_private_avatars.sql` | Copied from SUPABASE-REDESIGN-MIGRATION.sql |
| `20261030180810` | `consolidate_catalog_read_policies` | `supabase/migrations/20261030180810_consolidate_catalog_read_policies.sql` | Copied from supplemental SQL |
| `20261030202848` | `add_spotify_release_links` | `supabase/migrations/20261030202848_add_spotify_release_links.sql` | Reconstructed from live schema and setup baseline |
| `20261030230016` | `add_booking_notification_log` | `supabase/migrations/20261030230016_add_booking_notification_log.sql` | Reconstructed from live table, constraints, grants and RLS |
| `20261030231014` | `create_public_support_feedback` | `supabase/migrations/20261030231014_create_public_support_feedback.sql` | Reconstructed from live table, constraints, grants and RLS |
| `20261030231529` | `secure_public_booking_submission_rpc` | `supabase/migrations/20261030231529_secure_public_booking_submission_rpc.sql` | Reconstructed from live function definitions and execute grants |
| `20261031232509` | `hte_streaming_features` | `supabase/migrations/20261031232509_hte_streaming_features.sql` | Reconstructed from live streaming/library tables and RLS |
| `20261101121639` | `revoke_anon_personal_app_data_access` | `supabase/migrations/20261101121639_revoke_anon_personal_app_data_access.sql` | Reconstructed revoke plus role table/helper RPCs and role-aware public catalogue reads for artists, releases, tracks and videos |
| `20261101121711` | `split_audio_ads_founder_policies` | `supabase/migrations/20261101121711_split_audio_ads_founder_policies.sql` | Reconstructed from live audio_ads policies |
| `20261101191601` | `hte_role_based_admin_access` | `supabase/migrations/20261101191601_hte_role_based_admin_access.sql` | Consolidated marker; role table and helper RPCs are in 20261101121639 to satisfy earlier dependencies |
| `20261101191636` | `hte_admin_security_cleanup` | `supabase/migrations/20261101191636_hte_admin_security_cleanup.sql` | Consolidated marker; function grants are in 20261101121639 |
| `20261101191840` | `hte_revoke_anonymous_personal_data_grants` | `supabase/migrations/20261101191840_hte_revoke_anonymous_personal_data_grants.sql` | Consolidated marker; anonymous revokes are in 20261101121639 |
| `20261101192215` | `hte_rate_limit_booking_notifications` | `supabase/migrations/20261101192215_hte_rate_limit_booking_notifications.sql` | Reconstructed from live private rate-limit table and function |
| `20261101192359` | `hte_booking_rate_limit_hardening` | `supabase/migrations/20261101192359_hte_booking_rate_limit_hardening.sql` | Reconstructed from live contact-message trigger |
| `20261101194034` | `hte_partner_admin_contact_directory` | `supabase/migrations/20261101194034_hte_partner_admin_contact_directory.sql` | Reconstructed from the live empty HTE admin contact directory table, constraints, RLS and grants |
| `20261102200232` | `create_hte_artwork_bucket` | `supabase/migrations/20261102200232_create_hte_artwork_bucket.sql` | Copied from supplemental SQL |
| `20261102200923` | `allow_admin_artwork_library_listing` | `supabase/migrations/20261102200923_allow_admin_artwork_library_listing.sql` | Copied from supplemental SQL |
| `20261102201210` | `add_secure_admin_user_directory` | `supabase/migrations/20261102201210_add_secure_admin_user_directory.sql` | Copied from supplemental SQL |
| `20261102201315` | `add_secure_admin_analytics` | `supabase/migrations/20261102201315_add_secure_admin_analytics.sql` | Copied from supplemental SQL |
| `20261105020850` | `create_app_notifications` | `supabase/migrations/20261105020850_app_notifications_and_video_storage.sql` | Consolidated source containing notifications, video bucket and target policies |
| `20261105020932` | `ensure_hte_videos_storage` | `supabase/migrations/20261105020932_ensure_hte_videos_storage.sql` | Consolidated marker; video bucket included in 20261105020850 |
| `20261105021142` | `restrict_app_notification_targets` | `supabase/migrations/20261105021142_restrict_app_notification_targets.sql` | Consolidated marker; final notification policy included in 20261105020850 |
| `20261107070030` | `native_android_bookings_workflow` | `supabase/migrations/20261107070030_native_android_bookings_workflow.sql` | Consolidated source for native booking, avatar, release description and founder access-check RPC |
| `20261107070158` | `native_android_bookings_workflow` | `supabase/migrations/20261107070158_native_android_bookings_workflow.sql` | Consolidated marker; included in 20261107070030 |
| `20261107070320` | `native_android_public_avatar_delivery` | `supabase/migrations/20261107070320_native_android_public_avatar_delivery.sql` | Consolidated marker; included in 20261107070030 |
| `20261107071201` | `native_android_release_descriptions` | `supabase/migrations/20261107071201_native_android_release_descriptions.sql` | Consolidated marker; included in 20261107070030 |
| `20261107071316` | `restrict_anonymous_booking_privileges` | `supabase/migrations/20261107071316_restrict_anonymous_booking_privileges.sql` | Consolidated marker; included in 20261107070030 |
| `20261107071614` | `least_privilege_native_bookings` | `supabase/migrations/20261107071614_least_privilege_native_bookings.sql` | Consolidated marker; included in 20261107070030 |
| `20261107071850` | `native_founder_access_check_rpc` | `supabase/migrations/20261107071850_native_founder_access_check_rpc.sql` | Consolidated marker; included in 20261107070030 |
| `20261107072031` | `set_founder_check_rpc_invoker` | `supabase/migrations/20261107072031_set_founder_check_rpc_invoker.sql` | Consolidated marker; included in 20261107070030 |
| `20261107084008` | `native_booking_status_only_updates` | `supabase/migrations/20261107084008_native_booking_status_only_updates.sql` | Consolidated marker; included in 20261107070030 |
| `20261108025145` | `secure_member_booking_notifications_20261108` | `supabase/migrations/20261108025145_secure_member_booking_notifications_20261108.sql` | Copied from supplemental SQL |
| `20261108030703` | `consolidate_contact_messages_insert_policy` | `supabase/migrations/20261108030703_consolidate_contact_messages_insert_policy.sql` | Copied from supplemental SQL |
| `20261108031032` | `guest_booking_rpc_compatibility` | `supabase/migrations/20261108031032_guest_booking_rpc_compatibility.sql` | Copied from supplemental SQL |
| `20261108031111` | `guest_booking_rpc_definer` | `supabase/migrations/20261108031111_guest_booking_rpc_definer.sql` | Copied from supplemental SQL |
| `20261108032148` | `private_guest_booking_rpc` | `supabase/migrations/20261108032148_private_guest_booking_rpc.sql` | Copied from supplemental SQL |
| `20261108032308` | `move_admin_rpc_private` | `supabase/migrations/20261108032308_move_admin_rpc_private.sql` | Copied from supplemental SQL |
| `20261108230111` | `hte_ai_marketing_agent` | `supabase/migrations/20261108230111_hte_ai_marketing_agent.sql` | Copied from formal source with corrected live version |
| `20261108230316` | `hte_marketing_created_by_idx` | `supabase/migrations/20261108230316_hte_marketing_created_by_idx.sql` | Copied from formal source with corrected live version |
| `20261116162504` | `hte_catalogue_audience_download_branding_20261116` | `supabase/migrations/20261116162504_hte_catalogue_audience_download_branding_20261116.sql` | Copied from supplemental SQL |
| `20261116162608` | `index_hte_audience_artist_events_20261116` | `supabase/migrations/20261116162608_index_hte_audience_artist_events_20261116.sql` | Reconstructed from live index definition; idempotent |
| `20261116162721` | `hte_download_branding_settings_20261116` | `supabase/migrations/20261116162721_hte_download_branding_settings_20261116.sql` | Copied from supplemental SQL |
| `20261120082626` | `public_artist_drafts_discoverable_20261120` | `supabase/migrations/20261120082626_public_artist_drafts_discoverable_20261120.sql` | Existing formal migration |
| `20261120083422` | `split_download_branding_read_and_admin_policies_20261120` | `supabase/migrations/20261120083422_split_download_branding_read_and_admin_policies_20261120.sql` | Existing formal migration |
| `20261120180335` | `enable_realtime_for_releases_and_videos` | `supabase/migrations/20261120180335_enable_realtime_for_releases_and_videos.sql` | Existing formal migration |
| `20261121153907` | `hte_secure_temporary_downloads_20261121` | `supabase/migrations/20261121153907_hte_secure_temporary_downloads_20261121.sql` | Copied from supplemental SQL |
| `20261121154050` | `hte_temp_download_limit_100mb_20261121` | `supabase/migrations/20261121154050_hte_temp_download_limit_100mb_20261121.sql` | Copied from supplemental SQL |
| `20261121154406` | `hte_temp_download_allow_flac_20261121` | `supabase/migrations/20261121154406_hte_temp_download_allow_flac_20261121.sql` | Copied from supplemental SQL |
| `20261121161222` | `hte_download_jobs_track_idx_and_contact_select_policy_20261121` | `supabase/migrations/20261121161222_hte_download_jobs_track_idx_and_contact_policy_20261121.sql` | Copied from supplemental SQL |
| `20261121162206` | `hte_download_jobs_service_role_policy_20261121` | `supabase/migrations/20261121162206_hte_download_jobs_service_role_policy_20261121.sql` | Copied from supplemental SQL |

## Current source-only and alternate-version reconciliation (2026-12-02)

The exact comparison found nine source-only numbered files, four live-only version IDs, and one non-standardly named SQL file. The following live checks were read-only; no migration was executed.

| Repository file | Live version/effect | Verification | Current action |
|---|---|---|---|
| `20261107090000_founder_only_content_writes.sql` | Founder-only content write policies | The expected Founder/admin policy set is present on `artists`, `releases`, `tracks` and `videos`; the source file documents recovered manual DDL. | Effect already present; do not replay merely to repair the ledger. |
| `20261109090000_hte_ai_marketing_agent.sql` | No-op marker | Its DDL is represented by live version `20261108230111`. | Deprecated marker; do not apply as a second DDL migration. |
| `20261109093000_hte_marketing_created_by_idx.sql` | No-op marker | Its DDL is represented by live version `20261108230316`. | Deprecated marker; do not apply as a second DDL migration. |
| `20261120103000_shared_video_catalogue_sources.sql` | Shared video source metadata | The live `videos` table has `youtube_id`, `youtube_channel_id`, `source_platform`, `download_url` and `published_at`; `videos_youtube_id_key` and `videos_published_created_at_idx` exist. | Resulting schema effect is present; no missing column/index action identified. |
| `20261121140000_backfill_native_video_download_urls.sql` | Native video download URL backfill | The live query found zero eligible native uploads with a missing `download_url`. | No-op on the current data set; no production backfill needed now. |
| `20261121170000_hte_atomic_download_quota.sql` | Live version `20261122104533` | The `request_nonce` column, status constraint, expiry index and quota function are present. The expected unique index `hte_download_jobs_request_nonce_key` is absent; only a non-unique request-nonce index exists. The table has zero rows and zero duplicate nonce groups. | **Outstanding database action:** add the unique request-nonce index through the existing migration after clean-replay validation and explicit production approval. The Edge Function already maps duplicate-key error `23505` to HTTP 409. |
| `20261121173000_hte_revoke_excess_client_table_privileges.sql` | Live version `20261122104538` | Effective `anon` and `authenticated` table privileges match the intended least-privilege grants/revokes for the audited tables. | Equivalent live-only version; no additional privilege change identified. |
| `20261121204500_hte_contact_rate_limit_search_path.sql` | Live version `20261122104543` | `public.hte_contact_rate_limit` has the expected empty `search_path` configuration. | Equivalent live-only version; no additional function change identified. |
| `20261121230000_hte_founder_only_content_writes.sql` | Live version `20261122104548` | The Founder-only write policy set is present in the live catalogue tables. | Equivalent live-only version; no additional policy change identified. |

### Live-only version IDs

| Live ledger version | Corresponding repository source file | Reconciliation result |
|---|---|---|
| `20261122104533` | `20261121170000_hte_atomic_download_quota.sql` | Function/table effects match apart from the missing unique nonce index. |
| `20261122104538` | `20261121173000_hte_revoke_excess_client_table_privileges.sql` | Effective table privileges verified. |
| `20261122104543` | `20261121204500_hte_contact_rate_limit_search_path.sql` | Function search-path configuration verified. |
| `20261122104548` | `20261121230000_hte_founder_only_content_writes.sql` | Founder-only policy effects verified. |

### Non-standard migration file

`20261120_member_booking_history.sql` does not use the 14-digit migration version format. Its intended member booking-history read policy is already present on `contact_messages`. Keep this file out of automated migration replay until it is either normalized into a properly versioned migration or retired as an already-applied manual change.

## Required validation before sign-off

1. Create a clean temporary Supabase branch/database.
2. Replay the 62 numbered migration files in numeric order and resolve the non-standard booking-history file before treating the directory as fully reproducible.
3. Verify that `20261121170000_hte_atomic_download_quota.sql` creates `hte_download_jobs_request_nonce_key`; confirm the duplicate-nonce preflight remains clear.
4. Compare tables, columns, constraints, indexes, functions, triggers, policies, grants, storage buckets and realtime publication against the live project.
5. Run the SQL assertions in `supabase/tests/htesecurity_privilege_tests.sql` and `supabase/tests/htedownloadquota_tests.sql`.
6. Only after the clean replay and review pass, request explicit approval before applying the missing unique index migration to production.

The inventory must not be treated as proof that the consolidated/reconstructed SQL is byte-for-byte identical to the original manual migration statements.
