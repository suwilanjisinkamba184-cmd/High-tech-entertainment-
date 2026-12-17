-- Keep one active founder owner and make the founder role non-delegable.
CREATE UNIQUE INDEX IF NOT EXISTS user_roles_single_active_owner_idx
  ON private.user_roles (role)
  WHERE role = 'owner' AND is_active;

CREATE OR REPLACE FUNCTION private.hte_assign_role(
  _user_id uuid,
  _role text,
  _active boolean DEFAULT true
)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
BEGIN
  IF auth.uid() IS NULL OR NOT private.hte_has_role(ARRAY['owner']) THEN
    RAISE EXCEPTION 'Owner access required' USING errcode = '42501';
  END IF;

  IF _role IS NULL OR _role NOT IN ('owner','admin','music_promoter','partner') THEN
    RAISE EXCEPTION 'Unsupported HTE role' USING errcode = '22023';
  END IF;

  IF _user_id IS NULL OR NOT EXISTS (
    SELECT 1 FROM auth.users u WHERE u.id = _user_id
  ) THEN
    RAISE EXCEPTION 'Target account does not exist' USING errcode = '22023';
  END IF;

  IF _role = 'owner' AND _user_id <> auth.uid() THEN
    RAISE EXCEPTION 'The founder owner role cannot be delegated' USING errcode = '42501';
  END IF;

  IF _user_id = auth.uid() AND (_role <> 'owner' OR NOT COALESCE(_active, true)) THEN
    RAISE EXCEPTION 'The founder owner role cannot be reassigned or deactivated' USING errcode = '42501';
  END IF;

  INSERT INTO private.user_roles(user_id, role, is_active, created_by)
  VALUES (_user_id, _role, COALESCE(_active, true), auth.uid())
  ON CONFLICT (user_id) DO UPDATE
    SET role = EXCLUDED.role,
        is_active = EXCLUDED.is_active,
        created_by = auth.uid();
END;
$function$;
