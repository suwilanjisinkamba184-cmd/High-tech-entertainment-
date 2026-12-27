-- Allow authenticated app clients to ask whether opt-in diagnostics are enabled.
-- The error monitoring flag is false by default and only the owner can change it.
CREATE OR REPLACE FUNCTION public.hte_error_reporting_enabled()
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = ''
AS $function$
  SELECT auth.uid() IS NOT NULL AND EXISTS (
    SELECT 1 FROM private.hte_feature_flags f
    WHERE f.flag_key = 'founder_error_monitoring' AND f.enabled
  );
$function$;
REVOKE ALL ON FUNCTION public.hte_error_reporting_enabled() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.hte_error_reporting_enabled() TO authenticated;
