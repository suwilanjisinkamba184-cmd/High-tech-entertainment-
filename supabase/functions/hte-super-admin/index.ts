import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });
const clean = (value: unknown, max: number) => String(value ?? "")
  .replace(/[\r\n\t]+/g, " ")
  .replace(/[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}/gi, "[email]")
  .replace(/eyJ[A-Za-z0-9_-]{20,}/g, "[redacted-token]")
  .trim().slice(0, max);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const url = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  if (!url || !anonKey || !serviceKey) return json({ error: "Admin service is not configured" }, 503);

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "Authentication required" }, 401);

  const userClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const serviceClient = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await userClient.auth.getUser();
  const actor = authData.user;
  if (authError || !actor) return json({ error: "Authentication required" }, 401);

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "A valid JSON body is required" }, 400); }
  const operation = String(body.operation ?? "");
  const requestId = crypto.randomUUID();

  // Authenticated users may report only their own sanitised client errors.
  if (operation === "report_error") {
    const { data: monitoringEnabled, error: monitoringError } = await userClient.rpc("hte_error_reporting_enabled");
    if (monitoringError || monitoringEnabled !== true) return json({ ok: true, skipped: true });
    const errorCode = clean(body.error_code, 80);
    const message = clean(body.message, 500);
    const source = clean(body.source, 120);
    const route = clean(body.route, 200);
    if (!errorCode || !message || !source) return json({ error: "error_code, message and source are required" }, 400);
    const { error } = await serviceClient.rpc("hte_admin_record_error", {
      _user_id: actor.id, _error_code: errorCode, _message: message, _source: source, _route: route,
    });
    if (error) return json({ error: "Could not record the error event" }, 500);
    return json({ ok: true });
  }

  const { data: isOwner, error: ownerError } = await userClient.rpc("hte_is_owner");
  if (ownerError || isOwner !== true) return json({ error: "Owner access required" }, 403);

  const allowedFlags = new Set([
    "founder_user_management", "founder_feature_controls",
    "founder_error_monitoring", "founder_read_only_preview",
  ]);
  const featureEnabled = async (flagKey: string) => {
    const { data, error } = await serviceClient.rpc("hte_admin_list_feature_flags");
    if (error) throw new Error("Feature controls could not be verified");
    return (data ?? []).some((flag: { flag_key: string; enabled: boolean }) => flag.flag_key === flagKey && flag.enabled === true);
  };

  const audit = async (action: string, targetType: string, targetId: string, metadata: Record<string, unknown> = {}) => {
    const { error } = await serviceClient.rpc("hte_admin_append_audit", {
      _actor: actor.id, _action: action, _target_type: targetType, _target_id: targetId,
      _outcome: "success", _request_id: requestId, _metadata: metadata,
    });
    if (error) throw new Error("Administrative audit event could not be written");
  };

  try {
    if (operation === "list_users") {
      if (!(await featureEnabled("founder_user_management"))) return json({ error: "User management is disabled. Enable it in Feature controls first." }, 403);
      const { data, error } = await userClient.rpc("hte_owner_list_users", {
        _search: clean(body.search, 120) || null,
        _limit: Math.min(Math.max(Number(body.limit) || 50, 1), 100),
        _offset: Math.max(Number(body.offset) || 0, 0),
      });
      if (error) return json({ error: "User directory is unavailable" }, 500);
      return json({ users: data ?? [] });
    }
    if (operation === "user_preview") {
      if (!(await featureEnabled("founder_user_management")) || !(await featureEnabled("founder_read_only_preview"))) return json({ error: "User management and read-only preview must be enabled first." }, 403);
      const userId = String(body.user_id ?? "");
      if (!/^[0-9a-f-]{36}$/i.test(userId)) return json({ error: "A valid user_id is required" }, 400);
      const { data, error } = await userClient.rpc("hte_owner_user_preview", { _user_id: userId });
      if (error) return json({ error: "Read-only user preview is unavailable" }, 500);
      return json({ preview: data?.[0] ?? null });
    }
    if (operation === "list_feature_flags") {
      const { data, error } = await serviceClient.rpc("hte_admin_list_feature_flags");
      if (error) return json({ error: "Feature controls are unavailable" }, 500);
      return json({ flags: data ?? [] });
    }
    if (operation === "set_feature_flag") {
      const flagKey = String(body.flag_key ?? "");
      const enabled = body.enabled;
      const reason = clean(body.reason, 300);
      if (!allowedFlags.has(flagKey) || typeof enabled !== "boolean" || !reason) {
        return json({ error: "A valid registered flag_key, enabled value and reason are required" }, 400);
      }
      if (flagKey !== "founder_feature_controls" && !(await featureEnabled("founder_feature_controls"))) {
        return json({ error: "Feature controls are disabled. Enable that control first." }, 403);
      }
      const { data, error } = await serviceClient.rpc("hte_admin_set_feature_flag", {
        _flag_key: flagKey, _enabled: enabled, _actor: actor.id, _reason: reason, _request_id: requestId,
      });
      if (error || !data?.[0]) return json({ error: "Feature flag was not changed" }, 404);
      return json({ flag: data[0] });
    }
    if (operation === "block_user" || operation === "unblock_user") {
      if (!(await featureEnabled("founder_user_management"))) return json({ error: "User management is disabled. Enable it in Feature controls first." }, 403);
      const userId = String(body.user_id ?? "");
      const reason = clean(body.reason, 300);
      if (!/^[0-9a-f-]{36}$/i.test(userId) || !reason) return json({ error: "A valid user_id and reason are required" }, 400);
      if (userId === actor.id) return json({ error: "You cannot block your own owner account" }, 400);
      const { data: targetRole, error: roleError } = await serviceClient.rpc("hte_admin_get_target_role", { _user_id: userId });
      if (roleError) return json({ error: "Target account role could not be verified" }, 500);
      if (["owner", "admin"].includes(String(targetRole))) return json({ error: "Founder and administrator accounts cannot be blocked here" }, 403);
      const { error } = await serviceClient.auth.admin.updateUserById(userId, {
        ban_duration: operation === "block_user" ? "876000h" : "none",
      });
      if (error) return json({ error: "Account status could not be changed" }, 500);
      await audit(operation, "user", userId, { reason });
      return json({ ok: true, user_id: userId, blocked: operation === "block_user" });
    }
    if (operation === "record_password_reset") {
      if (!(await featureEnabled("founder_user_management"))) return json({ error: "User management is disabled. Enable it in Feature controls first." }, 403);
      const userId = String(body.user_id ?? "");
      if (!/^[0-9a-f-]{36}$/i.test(userId)) return json({ error: "A valid user_id is required" }, 400);
      await audit("password_reset_email_requested", "user", userId);
      return json({ ok: true });
    }
    if (operation === "list_audit") {
      const { data, error } = await serviceClient.rpc("hte_admin_list_audit", { _limit: 100 });
      if (error) return json({ error: "Audit history is unavailable" }, 500);
      return json({ events: data ?? [] });
    }
    if (operation === "list_errors") {
      if (!(await featureEnabled("founder_error_monitoring"))) return json({ errors: [], disabled: true });
      const { data, error } = await serviceClient.rpc("hte_admin_list_errors", { _limit: 100 });
      if (error) return json({ error: "Error history is unavailable" }, 500);
      return json({ errors: data ?? [] });
    }
    return json({ error: "Unsupported admin operation" }, 400);
  } catch (error) {
    return json({ error: error instanceof Error ? error.message : "Admin operation failed" }, 500);
  }
});
