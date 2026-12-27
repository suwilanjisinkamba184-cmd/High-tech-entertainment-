-- HTE admin backend foundation privilege assertions.
-- Run only on a disposable test database after the matching migration.
DO $test$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='private' AND c.relname='hte_feature_flags' AND c.relrowsecurity
  ) THEN RAISE EXCEPTION 'Feature flags must exist in private schema with RLS enabled'; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='private' AND c.relname='hte_admin_audit_log' AND c.relrowsecurity
  ) THEN RAISE EXCEPTION 'Admin audit log must exist in private schema with RLS enabled'; END IF;

  IF has_table_privilege('anon','private.hte_feature_flags','SELECT')
     OR has_table_privilege('authenticated','private.hte_feature_flags','SELECT')
     OR has_table_privilege('anon','private.hte_admin_audit_log','SELECT')
     OR has_table_privilege('authenticated','private.hte_admin_audit_log','SELECT')
     OR has_table_privilege('authenticated','private.hte_admin_audit_log','INSERT')
  THEN RAISE EXCEPTION 'Client roles must not access private admin control tables'; END IF;

  IF NOT has_table_privilege('service_role','private.hte_feature_flags','SELECT')
     OR NOT has_table_privilege('service_role','private.hte_feature_flags','UPDATE')
     OR NOT has_table_privilege('service_role','private.hte_admin_audit_log','INSERT')
  THEN RAISE EXCEPTION 'Trusted service role is missing required private-table privileges'; END IF;

  IF EXISTS (
    SELECT 1 FROM private.hte_feature_flags
    WHERE enabled IS TRUE
  ) THEN RAISE EXCEPTION 'New feature flags must default to disabled'; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='private.hte_admin_audit_log'::regclass
      AND tgname='hte_admin_audit_no_row_mutation' AND NOT tgisinternal
  ) OR NOT EXISTS (
    SELECT 1 FROM pg_trigger
    WHERE tgrelid='private.hte_admin_audit_log'::regclass
      AND tgname='hte_admin_audit_no_truncate' AND NOT tgisinternal
  ) THEN RAISE EXCEPTION 'Audit log must reject UPDATE, DELETE and TRUNCATE'; END IF;

  IF NOT EXISTS (
    SELECT 1 FROM pg_indexes
    WHERE schemaname='private' AND indexname='hte_admin_audit_log_created_at_idx'
  ) THEN RAISE EXCEPTION 'Audit log chronological index is missing'; END IF;
END;
$test$;
