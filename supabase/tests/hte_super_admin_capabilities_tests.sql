-- HTE Super Admin capability assertions.
-- Run only on a disposable PostgreSQL/Supabase-compatible test database.
DO $test$
DECLARE
  owner_id uuid := '10000000-0000-4000-8000-000000000001';
  member_id uuid := '10000000-0000-4000-8000-000000000002';
  listed integer;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_proc p JOIN pg_namespace n ON n.oid=p.pronamespace
    WHERE n.nspname='public' AND p.proname='hte_is_owner' AND p.prosecdef
  ) THEN RAISE EXCEPTION 'Owner check RPC must exist as SECURITY DEFINER'; END IF;
  IF NOT has_function_privilege('authenticated','public.hte_is_owner()','EXECUTE')
     OR has_function_privilege('anon','public.hte_is_owner()','EXECUTE') THEN
    RAISE EXCEPTION 'Owner check RPC grants are incorrect';
  END IF;
  IF NOT has_function_privilege('authenticated','public.hte_owner_list_users(text,integer,integer)','EXECUTE')
     OR has_function_privilege('anon','public.hte_owner_list_users(text,integer,integer)','EXECUTE')
     OR has_function_privilege('anon','public.hte_owner_user_preview(uuid)','EXECUTE') THEN
    RAISE EXCEPTION 'Owner-only user RPC grants are incorrect';
  END IF;
  IF NOT EXISTS (
    SELECT 1 FROM pg_class c JOIN pg_namespace n ON n.oid=c.relnamespace
    WHERE n.nspname='private' AND c.relname='hte_admin_error_events' AND c.relrowsecurity
  ) THEN RAISE EXCEPTION 'Admin error events must have RLS enabled'; END IF;
  IF has_table_privilege('anon','private.hte_admin_error_events','SELECT')
     OR has_table_privilege('authenticated','private.hte_admin_error_events','SELECT')
     OR has_table_privilege('authenticated','private.hte_admin_error_events','INSERT')
     OR NOT has_table_privilege('service_role','private.hte_admin_error_events','INSERT')
     OR NOT has_table_privilege('service_role','private.hte_admin_error_events','SELECT') THEN
    RAISE EXCEPTION 'Admin error event privileges are incorrect';
  END IF;
  IF EXISTS (
    SELECT 1 FROM private.hte_feature_flags
    WHERE flag_key IN ('founder_user_management','founder_feature_controls','founder_error_monitoring','founder_read_only_preview')
      AND enabled IS DISTINCT FROM false
  ) THEN RAISE EXCEPTION 'New admin feature flags must default off'; END IF;

  IF has_function_privilege('authenticated','public.hte_admin_list_feature_flags()','EXECUTE')
     OR has_function_privilege('anon','public.hte_admin_list_feature_flags()','EXECUTE')
     OR NOT has_function_privilege('service_role','public.hte_admin_list_feature_flags()','EXECUTE')
     OR has_function_privilege('authenticated','public.hte_admin_append_audit(uuid,text,text,text,text,text,jsonb)','EXECUTE')
     OR NOT has_function_privilege('service_role','public.hte_admin_append_audit(uuid,text,text,text,text,text,jsonb)','EXECUTE')
     OR has_function_privilege('anon','public.hte_admin_list_errors(integer)','EXECUTE') THEN
    RAISE EXCEPTION 'Service-role bridge RPC grants are incorrect';
  END IF;

  INSERT INTO auth.users (id,email,created_at,last_sign_in_at)
  VALUES (owner_id,'owner-test@hte.invalid',now(),now()),
         (member_id,'member-test@hte.invalid',now(),NULL)
  ON CONFLICT (id) DO NOTHING;
  INSERT INTO private.user_roles (user_id,role,is_active)
  VALUES (owner_id,'owner',true)
  ON CONFLICT (user_id) DO UPDATE SET role='owner',is_active=true;

  PERFORM set_config('request.jwt.claim.sub',owner_id::text,true);
  PERFORM set_config('request.jwt.claim.role','authenticated',true);
  IF public.hte_is_owner() IS DISTINCT FROM true THEN RAISE EXCEPTION 'Owner session was not recognised'; END IF;
  BEGIN
    PERFORM 1 FROM public.hte_owner_list_users(NULL,10,0);
    RAISE EXCEPTION 'User directory RPC ignored the default-off user-management flag';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  BEGIN
    PERFORM 1 FROM public.hte_owner_user_preview(member_id);
    RAISE EXCEPTION 'Preview RPC ignored the default-off preview flag';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;

  -- Enable the two owner controls through the service-only bridge for CI.
  PERFORM set_config('request.jwt.claim.role','service_role',true);
  PERFORM 1 FROM public.hte_admin_set_feature_flag(
    'founder_user_management', true, owner_id, 'CI enable user tools', 'ci-user-tools'
  );
  PERFORM 1 FROM public.hte_admin_set_feature_flag(
    'founder_read_only_preview', true, owner_id, 'CI enable safe preview', 'ci-preview'
  );
  PERFORM set_config('request.jwt.claim.role','authenticated',true);
  SELECT count(*) INTO listed FROM public.hte_owner_list_users(NULL,100,0);
  IF listed < 2 THEN RAISE EXCEPTION 'Owner user directory did not return paginated users'; END IF;
  IF NOT EXISTS (SELECT 1 FROM public.hte_owner_user_preview(member_id)) THEN
    RAISE EXCEPTION 'Owner read-only user preview did not return the selected user';
  END IF;

  PERFORM set_config('request.jwt.claim.sub',member_id::text,true);
  IF public.hte_is_owner() IS DISTINCT FROM false THEN RAISE EXCEPTION 'Ordinary user was incorrectly recognised as owner'; END IF;
  BEGIN
    PERFORM 1 FROM public.hte_owner_list_users(NULL,10,0);
    RAISE EXCEPTION 'Ordinary user unexpectedly accessed the owner directory';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
  IF public.hte_error_reporting_enabled() IS DISTINCT FROM false THEN
    RAISE EXCEPTION 'Error reporting must remain off until the owner enables it';
  END IF;

  -- Service-role bridge can read flags and append auditable changes/errors.
  PERFORM set_config('request.jwt.claim.role','service_role',true);
  PERFORM 1 FROM public.hte_admin_list_feature_flags();
  PERFORM 1 FROM public.hte_admin_set_feature_flag(
    'founder_read_only_preview', true, owner_id, 'CI test toggle', 'ci-request-1'
  );
  PERFORM public.hte_admin_append_audit(
    owner_id, 'ci_audit_test', 'test', 'ci-target', 'success', 'ci-request-2', '{}'::jsonb
  );
  PERFORM public.hte_admin_record_error(
    member_id, 'ci_error', 'synthetic test error', 'ci-test', '/test'
  );
  FOR attempt IN 1..10 LOOP
    PERFORM public.hte_admin_record_error(
      member_id, 'ci_rate_limit', 'synthetic rate-limit test', 'ci-test', '/test'
    );
  END LOOP;
  SELECT count(*) INTO listed
    FROM private.hte_admin_error_events
   WHERE user_id = member_id AND created_at >= now() - interval '1 minute';
  IF listed <> 5 THEN RAISE EXCEPTION 'Server-side error reporting rate limit did not cap events at five per minute'; END IF;
  PERFORM 1 FROM public.hte_admin_set_feature_flag(
    'founder_error_monitoring', true, owner_id, 'CI enable diagnostics', 'ci-error-monitoring'
  );
  PERFORM set_config('request.jwt.claim.role','authenticated',true);
  IF public.hte_error_reporting_enabled() IS DISTINCT FROM true THEN
    RAISE EXCEPTION 'Authenticated error-reporting gate did not reflect owner enablement';
  END IF;
  PERFORM set_config('request.jwt.claim.role','service_role',true);
  SELECT count(*) INTO listed FROM public.hte_admin_list_audit(20);
  IF listed < 2 THEN RAISE EXCEPTION 'Service-role audit listing did not return recorded events'; END IF;
  SELECT count(*) INTO listed FROM public.hte_admin_list_errors(20);
  IF listed <> 5 THEN RAISE EXCEPTION 'Service-role error listing did not return the rate-limited event set'; END IF;

  PERFORM set_config('request.jwt.claim.role','authenticated',true);
  BEGIN
    PERFORM 1 FROM public.hte_admin_list_feature_flags();
    RAISE EXCEPTION 'Authenticated client unexpectedly used the service-only RPC';
  EXCEPTION WHEN insufficient_privilege THEN NULL;
  END;
END;
$test$;
