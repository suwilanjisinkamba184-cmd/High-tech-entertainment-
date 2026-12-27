# HTE Universe Super Admin Centre — Implementation Plan

**Tracking issue:** #TBD  
**Branch:** `feature/hte-super-admin-centre`  
**Status:** Planning and implementation gate; not production-enabled.

## Architecture boundaries

- **Founder Studio UI:** user directory, account overview, feature controls, audit viewer and safe read-only user preview.
- **Supabase security work:** separate migration/backend PR. All privileged operations must enforce authorization server-side.
- **Android:** no changes to package identity, signing, release workflow or user-facing app UI in this workstream.

## Existing foundation to reuse

The repository already defines `hte_admin_list_users()`, guarded by `private.hte_has_role(array['owner','admin'])`, returning user ID, email, registration timestamp, last sign-in timestamp and role. Reuse it after verifying current schema and grants. Do not create a duplicate user-directory RPC.

The Supabase migration reconciliation inventory says source coverage is not clean-replay certification. Test migrations on a disposable Supabase branch/database; never reset production.

## Delivery sequence

### 1. Inventory and contracts
- Map current Founder Studio routes, authentication context, role checks, Supabase client boundaries and existing admin components.
- Map actual payment provider and transaction schema before designing refunds.
- Identify supported session-revocation/password-reset mechanisms.
- Confirm current schema and migration ledger.

### 2. Secure backend (separate PR)
- Add least-privilege RPCs/Edge Functions only where a verified gap exists.
- Keep service-role credentials server-side.
- Add append-only admin audit records, with trusted server-only insertion.
- Add feature flag storage and safe defaults; flags must not bypass entitlements or security.
- Add explicit, idempotent, permission-checked suspension/restore and payment refund operations only when supported by verified provider APIs.
- Test owner/admin/user/anon boundaries and RLS.

### 3. Founder Studio UI
- Searchable and paginated user directory.
- Account detail: role, created date, last sign-in, status.
- Safe read-only preview; no credential/session impersonation or access to private user data.
- Password-reset email action and session revocation only if supported by verified backend capability.
- Suspend/restore with confirmation, reason and audit event.
- Feature flag controls with confirmation, rollout scope and audit event.
- Audit log viewer with filters.
- Refund interface only after provider and transaction source are verified; no fake refund buttons.

### 4. Release gates
- Clean disposable database migration replay and schema comparison.
- Backend security tests and UI tests.
- CI green; no production deployment until reviewed and approved.
- Verify Android and website builds remain unaffected.

## Security invariants
- UI visibility is not authorization.
- Every privileged action checks the caller's role server-side.
- Never expose service-role keys, passwords, access tokens or refresh tokens.
- No actual user impersonation.
- Refunds and account restrictions require explicit confirmation and durable audit records.
- No production database reset.
