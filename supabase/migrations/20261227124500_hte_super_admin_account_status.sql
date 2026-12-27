-- Add account suspension state to the owner-only user directory and preview.
-- These RPCs are introduced by the preceding unmerged PR migrations.
BEGIN;

DROP FUNCTION IF EXISTS public.hte_owner_list_users(text, integer, integer);
CREATE FUNCTION public.hte_owner_list_users(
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
  avatar_url text,
  banned_until timestamptz
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF NOT private.hte_has_role(ARRAY['owner']::text[]) THEN
    RAISE EXCEPTION 'Owner access required' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  SELECT u.id, u.email::text, u.created_at, u.last_sign_in_at,
         COALESCE(r.role, 'user')::text, p.display_name, p.avatar_url, u.banned_until
  FROM auth.users u
  LEFT JOIN private.user_roles r ON r.user_id=u.id AND r.is_active
  LEFT JOIN public.profiles p ON p.id=u.id
  WHERE COALESCE(NULLIF(btrim(_search), ''), '') = ''
     OR u.email ILIKE '%' || btrim(_search) || '%'
     OR COALESCE(p.display_name, '') ILIKE '%' || btrim(_search) || '%'
  ORDER BY u.created_at DESC NULLS LAST, u.id
  LIMIT LEAST(GREATEST(COALESCE(_limit,50),1),100)
  OFFSET GREATEST(COALESCE(_offset,0),0);
END;
$function$;
REVOKE ALL ON FUNCTION public.hte_owner_list_users(text,integer,integer) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_owner_list_users(text,integer,integer) TO authenticated;

DROP FUNCTION IF EXISTS public.hte_owner_user_preview(uuid);
CREATE FUNCTION public.hte_owner_user_preview(_user_id uuid)
RETURNS TABLE (
  user_id uuid,
  email text,
  created_at timestamptz,
  last_sign_in_at timestamptz,
  role text,
  display_name text,
  bio text,
  avatar_url text,
  profile_updated_at timestamptz,
  banned_until timestamptz
)
LANGUAGE plpgsql SECURITY DEFINER SET search_path = ''
AS $function$
BEGIN
  IF NOT private.hte_has_role(ARRAY['owner']::text[]) THEN
    RAISE EXCEPTION 'Owner access required' USING ERRCODE = '42501';
  END IF;
  RETURN QUERY
  SELECT u.id, u.email::text, u.created_at, u.last_sign_in_at,
         COALESCE(r.role, 'user')::text, p.display_name, p.bio, p.avatar_url,
         p.updated_at, u.banned_until
  FROM auth.users u
  LEFT JOIN private.user_roles r ON r.user_id=u.id AND r.is_active
  LEFT JOIN public.profiles p ON p.id=u.id
  WHERE u.id=_user_id;
END;
$function$;
REVOKE ALL ON FUNCTION public.hte_owner_user_preview(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_owner_user_preview(uuid) TO authenticated;

COMMIT;
