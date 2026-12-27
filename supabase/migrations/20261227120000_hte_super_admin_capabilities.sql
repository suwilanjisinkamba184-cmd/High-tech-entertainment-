-- Owner-only capabilities for the HTE Universe Super Admin Centre.
-- This migration is backend-only. It does not apply itself to production.
BEGIN;

CREATE TABLE IF NOT EXISTS private.hte_admin_error_events (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  error_code text NOT NULL CHECK (length(error_code) BETWEEN 1 AND 80),
  message text NOT NULL CHECK (length(message) BETWEEN 1 AND 500),
  source text NOT NULL CHECK (length(source) BETWEEN 1 AND 120),
  route text NOT NULL DEFAULT '' CHECK (length(route) <= 200),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS hte_admin_error_events_created_at_idx
  ON private.hte_admin_error_events (created_at DESC);
CREATE INDEX IF NOT EXISTS hte_admin_error_events_user_created_idx
  ON private.hte_admin_error_events (user_id, created_at DESC);
ALTER TABLE private.hte_admin_error_events ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS "Deny client access to HTE admin error events"
  ON private.hte_admin_error_events;
CREATE POLICY "Deny client access to HTE admin error events"
  ON private.hte_admin_error_events FOR ALL TO anon, authenticated
  USING (false) WITH CHECK (false);
REVOKE ALL ON TABLE private.hte_admin_error_events FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT ON TABLE private.hte_admin_error_events TO service_role;

INSERT INTO private.hte_feature_flags (flag_key, enabled, description)
VALUES
  ('founder_error_monitoring', false, 'Founder-only application error monitoring'),
  ('founder_read_only_preview', false, 'Founder-only safe read-only user preview')
ON CONFLICT (flag_key) DO NOTHING;

CREATE OR REPLACE FUNCTION public.hte_is_owner()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.hte_has_role(ARRAY['owner']::text[]);
$function$;
REVOKE ALL ON FUNCTION public.hte_is_owner() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_is_owner() TO authenticated;

CREATE OR REPLACE FUNCTION public.hte_owner_list_users(
  _search text DEFAULT NULL,
  _limit integer DEFAULT 50,
  _offset integer DEFAULT 0
)
RETURNS TABLE (
  user_id uuid,
  email text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  role text,
  display_name text,
  avatar_url text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.hte_has_role(ARRAY['owner']::text[]) THEN
    RAISE EXCEPTION 'Owner access required'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    u.id,
    u.email::text,
    u.created_at,
    u.last_sign_in_at,
    COALESCE(r.role, 'user')::text,
    p.display_name,
    p.avatar_url
  FROM auth.users AS u
  LEFT JOIN private.user_roles AS r ON r.user_id = u.id AND r.is_active
  LEFT JOIN public.profiles AS p ON p.id = u.id
  WHERE COALESCE(NULLIF(btrim(_search), ''), '') = ''
     OR u.email ILIKE '%' || btrim(_search) || '%'
     OR COALESCE(p.display_name, '') ILIKE '%' || btrim(_search) || '%'
  ORDER BY u.created_at DESC NULLS LAST, u.id
  LIMIT LEAST(GREATEST(COALESCE(_limit, 50), 1), 100)
  OFFSET GREATEST(COALESCE(_offset, 0), 0);
END;
$function$;
REVOKE ALL ON FUNCTION public.hte_owner_list_users(text, integer, integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_owner_list_users(text, integer, integer) TO authenticated;

CREATE OR REPLACE FUNCTION public.hte_owner_user_preview(_user_id uuid)
RETURNS TABLE (
  user_id uuid,
  email text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  role text,
  display_name text,
  bio text,
  avatar_url text,
  profile_updated_at timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = ''
AS $function$
BEGIN
  IF NOT private.hte_has_role(ARRAY['owner']::text[]) THEN
    RAISE EXCEPTION 'Owner access required'
      USING ERRCODE = '42501';
  END IF;

  RETURN QUERY
  SELECT
    u.id,
    u.email::text,
    u.created_at,
    u.last_sign_in_at,
    COALESCE(r.role, 'user')::text,
    p.display_name,
    p.bio,
    p.avatar_url,
    p.updated_at
  FROM auth.users AS u
  LEFT JOIN private.user_roles AS r ON r.user_id = u.id AND r.is_active
  LEFT JOIN public.profiles AS p ON p.id = u.id
  WHERE u.id = _user_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.hte_owner_user_preview(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_owner_user_preview(uuid) TO authenticated;

COMMIT;
