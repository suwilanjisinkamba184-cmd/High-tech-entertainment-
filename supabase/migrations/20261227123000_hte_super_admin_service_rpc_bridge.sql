-- Service-role RPC bridge for private HTE admin tables.
-- The private schema remains unexposed to PostgREST; Edge Functions call these
-- narrowly scoped public wrappers using the service-role key only.
BEGIN;

CREATE OR REPLACE FUNCTION public.hte_admin_list_feature_flags()
RETURNS TABLE(flag_key text, enabled boolean, description text, updated_at timestamptz)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
    SELECT f.flag_key, f.enabled, f.description, f.updated_at
    FROM private.hte_feature_flags f
    ORDER BY f.flag_key;
END;
$function$;

CREATE OR REPLACE FUNCTION public.hte_admin_set_feature_flag(
  _flag_key text, _enabled boolean, _actor uuid, _reason text, _request_id text
)
RETURNS TABLE(flag_key text, enabled boolean)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  IF _actor IS NULL OR NULLIF(btrim(_reason), '') IS NULL THEN
    RAISE EXCEPTION 'Actor and reason are required' USING ERRCODE = '22023';
  END IF;

  RETURN QUERY
  UPDATE private.hte_feature_flags f
     SET enabled = _enabled, updated_at = now(), updated_by = _actor
   WHERE f.flag_key = _flag_key
   RETURNING f.flag_key, f.enabled;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Feature flag not found' USING ERRCODE = 'P0002';
  END IF;

  INSERT INTO private.hte_admin_audit_log
    (actor_user_id, action, target_type, target_id, outcome, request_id, metadata)
  VALUES
    (_actor, 'feature_flag_changed', 'feature_flag', _flag_key, 'success',
     COALESCE(_request_id, ''), jsonb_build_object('enabled', _enabled, 'reason', _reason));
END;
$function$;

CREATE OR REPLACE FUNCTION public.hte_admin_append_audit(
  _actor uuid, _action text, _target_type text, _target_id text,
  _outcome text, _request_id text, _metadata jsonb DEFAULT '{}'::jsonb
)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  IF _actor IS NULL OR NULLIF(btrim(_action), '') IS NULL
     OR NULLIF(btrim(_target_type), '') IS NULL
     OR _outcome NOT IN ('success', 'denied', 'failed') THEN
    RAISE EXCEPTION 'Invalid audit event' USING ERRCODE = '22023';
  END IF;
  INSERT INTO private.hte_admin_audit_log
    (actor_user_id, action, target_type, target_id, outcome, request_id, metadata)
  VALUES
    (_actor, left(_action,100), left(_target_type,80), left(COALESCE(_target_id,''),200),
     _outcome, left(COALESCE(_request_id,''),120),
     CASE WHEN jsonb_typeof(_metadata)='object' THEN _metadata ELSE '{}'::jsonb END);
END;
$function$;

CREATE OR REPLACE FUNCTION public.hte_admin_list_audit(_limit integer DEFAULT 100)
RETURNS TABLE(
  id bigint, actor_user_id uuid, action text, target_type text, target_id text,
  outcome text, request_id text, metadata jsonb, created_at timestamptz
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
    SELECT a.id, a.actor_user_id, a.action, a.target_type, a.target_id,
           a.outcome, a.request_id, a.metadata, a.created_at
    FROM private.hte_admin_audit_log a
    ORDER BY a.created_at DESC
    LIMIT LEAST(GREATEST(COALESCE(_limit,100),1),100);
END;
$function$;

CREATE OR REPLACE FUNCTION public.hte_admin_list_errors(_limit integer DEFAULT 100)
RETURNS TABLE(
  id uuid, user_id uuid, error_code text, message text, source text,
  route text, created_at timestamptz
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
    SELECT e.id, e.user_id, e.error_code, e.message, e.source, e.route, e.created_at
    FROM private.hte_admin_error_events e
    ORDER BY e.created_at DESC
    LIMIT LEAST(GREATEST(COALESCE(_limit,100),1),100);
END;
$function$;

CREATE INDEX IF NOT EXISTS hte_admin_error_events_user_created_at_idx
  ON private.hte_admin_error_events (user_id, created_at DESC);

CREATE OR REPLACE FUNCTION public.hte_admin_record_error(
  _user_id uuid, _error_code text, _message text, _source text, _route text
)
RETURNS void
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE recent_count integer;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  IF _user_id IS NULL OR NULLIF(btrim(_error_code), '') IS NULL
     OR NULLIF(btrim(_message), '') IS NULL OR NULLIF(btrim(_source), '') IS NULL THEN
    RAISE EXCEPTION 'User, error code, message and source are required' USING ERRCODE = '22023';
  END IF;

  -- Enforce the per-user limit in the database, not only in browser memory.
  PERFORM pg_advisory_xact_lock(hashtextextended(_user_id::text, 0));
  SELECT count(*) INTO recent_count
    FROM private.hte_admin_error_events e
   WHERE e.user_id = _user_id
     AND e.created_at >= now() - interval '1 minute';
  IF recent_count >= 5 THEN
    RETURN;
  END IF;

  INSERT INTO private.hte_admin_error_events(user_id,error_code,message,source,route)
  VALUES (_user_id, left(_error_code,80), left(_message,500), left(_source,120), left(COALESCE(_route,''),200));
END;
$function$;

CREATE OR REPLACE FUNCTION public.hte_admin_get_target_role(_user_id uuid)
RETURNS text
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
DECLARE result text;
BEGIN
  IF COALESCE(auth.role(), '') <> 'service_role' THEN
    RAISE EXCEPTION 'Service role required' USING ERRCODE = '42501';
  END IF;
  SELECT r.role INTO result
    FROM private.user_roles r
   WHERE r.user_id = _user_id AND r.is_active
   LIMIT 1;
  RETURN COALESCE(result, 'user');
END;
$function$;

REVOKE ALL ON FUNCTION public.hte_admin_list_feature_flags() FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.hte_admin_set_feature_flag(text,boolean,uuid,text,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.hte_admin_append_audit(uuid,text,text,text,text,text,jsonb) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.hte_admin_list_audit(integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.hte_admin_list_errors(integer) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.hte_admin_record_error(uuid,text,text,text,text) FROM PUBLIC, anon, authenticated;
REVOKE ALL ON FUNCTION public.hte_admin_get_target_role(uuid) FROM PUBLIC, anon, authenticated;

GRANT EXECUTE ON FUNCTION public.hte_admin_list_feature_flags() TO service_role;
GRANT EXECUTE ON FUNCTION public.hte_admin_set_feature_flag(text,boolean,uuid,text,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.hte_admin_append_audit(uuid,text,text,text,text,text,jsonb) TO service_role;
GRANT EXECUTE ON FUNCTION public.hte_admin_list_audit(integer) TO service_role;
GRANT EXECUTE ON FUNCTION public.hte_admin_list_errors(integer) TO service_role;
GRANT EXECUTE ON FUNCTION public.hte_admin_record_error(uuid,text,text,text,text) TO service_role;
GRANT EXECUTE ON FUNCTION public.hte_admin_get_target_role(uuid) TO service_role;

COMMIT;
