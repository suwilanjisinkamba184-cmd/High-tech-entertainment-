-- HTE Founder Studio backend foundation.
-- Private server-managed feature flags and append-only admin audit events.
-- This migration is intentionally isolated from Android and website UI code.
BEGIN;

CREATE SCHEMA IF NOT EXISTS private;
REVOKE ALL ON SCHEMA private FROM PUBLIC;
GRANT USAGE ON SCHEMA private TO authenticated, service_role;

CREATE TABLE IF NOT EXISTS private.hte_feature_flags (
  flag_key text PRIMARY KEY CHECK (flag_key ~ '^[a-z][a-z0-9_]{1,62}$'),
  enabled boolean NOT NULL DEFAULT false,
  description text NOT NULL DEFAULT '',
  updated_at timestamptz NOT NULL DEFAULT now(),
  updated_by uuid REFERENCES auth.users(id) ON DELETE SET NULL
);
ALTER TABLE private.hte_feature_flags ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Deny client access to HTE feature flags" ON private.hte_feature_flags;
CREATE POLICY "Deny client access to HTE feature flags"
  ON private.hte_feature_flags FOR ALL TO anon, authenticated
  USING (false) WITH CHECK (false);
REVOKE ALL ON TABLE private.hte_feature_flags FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE private.hte_feature_flags TO service_role;

CREATE TABLE IF NOT EXISTS private.hte_admin_audit_log (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  action text NOT NULL CHECK (length(action) BETWEEN 1 AND 100),
  target_type text NOT NULL CHECK (length(target_type) BETWEEN 1 AND 80),
  target_id text,
  outcome text NOT NULL DEFAULT 'success'
    CHECK (outcome IN ('success','denied','failed')),
  request_id text,
  metadata jsonb NOT NULL DEFAULT '{}'::jsonb
    CHECK (jsonb_typeof(metadata) = 'object'),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS hte_admin_audit_log_created_at_idx
  ON private.hte_admin_audit_log (created_at DESC);
CREATE INDEX IF NOT EXISTS hte_admin_audit_log_actor_created_at_idx
  ON private.hte_admin_audit_log (actor_user_id, created_at DESC);
ALTER TABLE private.hte_admin_audit_log ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Deny client access to HTE admin audit log" ON private.hte_admin_audit_log;
CREATE POLICY "Deny client access to HTE admin audit log"
  ON private.hte_admin_audit_log FOR ALL TO anon, authenticated
  USING (false) WITH CHECK (false);
REVOKE ALL ON TABLE private.hte_admin_audit_log FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON TABLE private.hte_admin_audit_log TO service_role;
GRANT USAGE, SELECT ON SEQUENCE private.hte_admin_audit_log_id_seq TO service_role;

-- No default-on flags: each capability remains disabled until explicitly enabled
-- by a trusted server-side operation after its own authorization checks.
INSERT INTO private.hte_feature_flags (flag_key, enabled, description)
VALUES
  ('founder_user_management', false, 'Founder Studio user-management controls'),
  ('founder_session_tools', false, 'Founder Studio session-management controls'),
  ('founder_feature_controls', false, 'Founder Studio feature-flag controls')
ON CONFLICT (flag_key) DO NOTHING;


-- Enforce append-only behavior even for trusted service-role sessions.
CREATE OR REPLACE FUNCTION private.hte_reject_admin_audit_mutation()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  RAISE EXCEPTION 'HTE admin audit events are append-only';
END;
$function$;
REVOKE ALL ON FUNCTION private.hte_reject_admin_audit_mutation() FROM PUBLIC, anon, authenticated;
DROP TRIGGER IF EXISTS hte_admin_audit_no_row_mutation ON private.hte_admin_audit_log;
CREATE TRIGGER hte_admin_audit_no_row_mutation
  BEFORE UPDATE OR DELETE ON private.hte_admin_audit_log
  FOR EACH ROW EXECUTE FUNCTION private.hte_reject_admin_audit_mutation();
DROP TRIGGER IF EXISTS hte_admin_audit_no_truncate ON private.hte_admin_audit_log;
CREATE TRIGGER hte_admin_audit_no_truncate
  BEFORE TRUNCATE ON private.hte_admin_audit_log
  FOR EACH STATEMENT EXECUTE FUNCTION private.hte_reject_admin_audit_mutation();

COMMIT;
