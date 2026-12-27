-- Authenticated FCM device registration and owner/admin notification delivery.
-- Tokens are private server data; clients never read them directly.
BEGIN;

CREATE TABLE IF NOT EXISTS public.hte_device_tokens (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  token text NOT NULL UNIQUE CHECK (char_length(token) BETWEEN 100 AND 4096),
  platform text NOT NULL DEFAULT 'android' CHECK (platform IN ('android')),
  device_id text,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now(),
  last_seen_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS public.hte_notification_delivery_audit (
  id bigint GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  actor_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  target_user_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  target_type text NOT NULL CHECK (target_type IN ('user','broadcast')),
  category text NOT NULL CHECK (category IN ('release','account','announcement')),
  push_sent integer NOT NULL DEFAULT 0 CHECK (push_sent >= 0),
  push_failed integer NOT NULL DEFAULT 0 CHECK (push_failed >= 0),
  status text NOT NULL CHECK (status IN ('sent','not_configured','failed')),
  created_at timestamptz NOT NULL DEFAULT now()
);
CREATE INDEX IF NOT EXISTS hte_notification_delivery_audit_created_idx
  ON public.hte_notification_delivery_audit(created_at DESC);
ALTER TABLE public.hte_notification_delivery_audit ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.hte_notification_delivery_audit FROM PUBLIC, anon, authenticated;
GRANT INSERT, SELECT ON public.hte_notification_delivery_audit TO service_role;

CREATE INDEX IF NOT EXISTS hte_device_tokens_user_idx
  ON public.hte_device_tokens(user_id) WHERE char_length(token) > 0;

ALTER TABLE public.hte_device_tokens ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.hte_device_tokens FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE, DELETE ON public.hte_device_tokens TO service_role;

DROP POLICY IF EXISTS "Deny client access to HTE device tokens" ON public.hte_device_tokens;
CREATE POLICY "Deny client access to HTE device tokens"
  ON public.hte_device_tokens FOR ALL TO anon, authenticated
  USING (false) WITH CHECK (false);

CREATE OR REPLACE FUNCTION public.hte_can_manage_notifications()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT private.hte_has_role(ARRAY['owner','admin']::text[]);
$function$;

REVOKE ALL ON FUNCTION public.hte_can_manage_notifications() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_can_manage_notifications() TO authenticated;

COMMIT;
