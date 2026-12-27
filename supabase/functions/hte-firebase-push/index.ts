import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

function base64Url(bytes: Uint8Array): string {
  let binary = "";
  for (const byte of bytes) binary += String.fromCharCode(byte);
  return btoa(binary).replace(/=/g, "").replace(/\+/g, "-").replace(/\//g, "_");
}
function pemBytes(pem: string): Uint8Array {
  const encoded = pem.replace(/-----BEGIN PRIVATE KEY-----|-----END PRIVATE KEY-----|\s/g, "");
  const binary = atob(encoded);
  return Uint8Array.from(binary, (char) => char.charCodeAt(0));
}
async function firebaseAccessToken(serviceAccount: Record<string, string>): Promise<string> {
  const now = Math.floor(Date.now() / 1000);
  const header = base64Url(new TextEncoder().encode(JSON.stringify({ alg: "RS256", typ: "JWT" })));
  const claims = base64Url(new TextEncoder().encode(JSON.stringify({
    iss: serviceAccount.client_email,
    scope: "https://www.googleapis.com/auth/firebase.messaging",
    aud: "https://oauth2.googleapis.com/token",
    iat: now,
    exp: now + 3600,
  })));
  const unsigned = header + "." + claims;
  const key = await crypto.subtle.importKey(
    "pkcs8",
    pemBytes(serviceAccount.private_key),
    { name: "RSASSA-PKCS1-v1_5", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const signature = new Uint8Array(await crypto.subtle.sign(
    "RSASSA-PKCS1-v1_5", key, new TextEncoder().encode(unsigned),
  ));
  const assertion = unsigned + "." + base64Url(signature);
  const response = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: new URLSearchParams({
      grant_type: "urn:ietf:params:oauth:grant-type:jwt-bearer",
      assertion,
    }),
  });
  const payload = await response.json();
  if (!response.ok || typeof payload.access_token !== "string") {
    throw new Error("Firebase OAuth token exchange failed.");
  }
  return payload.access_token;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed." }, 405);

  const authorization = req.headers.get("Authorization") || "";
  if (!authorization.startsWith("Bearer ")) return json({ error: "Authentication required." }, 401);

  const supabaseUrl = Deno.env.get("SUPABASE_URL") || "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || "";
  const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    return json({ error: "Supabase server configuration is incomplete." }, 503);
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { persistSession: false, autoRefreshToken: false },
    global: { headers: { Authorization: authorization } },
  });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return json({ error: "Invalid or expired session." }, 401);
  const admin = createClient(supabaseUrl, serviceRoleKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON body." }, 400); }
  const action = body.action;

  if (action === "register" || action === "unregister") {
    const token = typeof body.token === "string" ? body.token.trim() : "";
    if (token.length < 100 || token.length > 4096) {
      return json({ error: "Invalid device token." }, 400);
    }
    if (action === "register") {
      const { error } = await admin.from("hte_device_tokens").upsert({
        user_id: userData.user.id,
        token,
        platform: "android",
        last_seen_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      }, { onConflict: "token" });
      if (error) return json({ error: "Device registration failed." }, 500);
      return json({ success: true, registered: true });
    }
    const { error } = await admin.from("hte_device_tokens")
      .delete().eq("user_id", userData.user.id).eq("token", token);
    if (error) return json({ error: "Device removal failed." }, 500);
    return json({ success: true, unregistered: true });
  }

  if (action !== "send") return json({ error: "Unknown action." }, 400);
  const { data: canManage, error: roleError } = await userClient.rpc("hte_can_manage_notifications");
  if (roleError || canManage !== true) return json({ error: "Owner or administrator access required." }, 403);

  const title = typeof body.title === "string" ? body.title.trim() : "";
  const messageBody = typeof body.body === "string" ? body.body.trim() : "";
  const category = typeof body.category === "string" ? body.category : "announcement";
  const targetUserId = typeof body.user_id === "string" ? body.user_id : null;
  if (!title || title.length > 150 || !messageBody || messageBody.length > 3000) {
    return json({ error: "Title or message is invalid." }, 400);
  }
  if (!["release", "account", "announcement"].includes(category)) {
    return json({ error: "Invalid notification category." }, 400);
  }

  const { error: inboxError } = await admin.from("app_notifications").insert({
    user_id: targetUserId,
    title,
    body: messageBody,
    category,
  });
  if (inboxError) return json({ error: "In-app notification could not be saved." }, 500);

  const serviceAccountJson = Deno.env.get("FIREBASE_SERVICE_ACCOUNT_JSON") || "";
  if (!serviceAccountJson) {
    await admin.from("hte_notification_delivery_audit").insert({
      actor_user_id: userData.user.id,
      target_user_id: targetUserId,
      target_type: targetUserId ? "user" : "broadcast",
      category,
      status: "not_configured",
    });
    return json({ success: true, in_app_saved: true, push_sent: 0, push_status: "firebase_admin_not_configured" }, 202);
  }

  try {
    const serviceAccount = JSON.parse(serviceAccountJson) as Record<string, string>;
    if (!serviceAccount.project_id || !serviceAccount.client_email || !serviceAccount.private_key) {
      return json({ error: "Firebase service-account configuration is invalid." }, 503);
    }
    if (serviceAccount.project_id !== "high-tech-a88c7") {
      return json({ error: "Firebase service account does not belong to the configured HTE project." }, 503);
    }
    const { data: tokenRows, error: tokenError } = await admin
      .from("hte_device_tokens")
      .select("id,token")
      .eq(targetUserId ? "user_id" : "platform", targetUserId || "android")
      .limit(500);
    if (tokenError) throw new Error("Device tokens could not be loaded.");

    const accessToken = await firebaseAccessToken(serviceAccount);
    let sent = 0;
    let failed = 0;
    for (const row of tokenRows || []) {
      const response = await fetch(
        `https://fcm.googleapis.com/v1/projects/${encodeURIComponent(serviceAccount.project_id)}/messages:send`,
        {
          method: "POST",
          headers: {
            Authorization: `Bearer ${accessToken}`,
            "Content-Type": "application/json",
          },
          body: JSON.stringify({
            message: {
              token: row.token,
              data: { title, body: messageBody, category },
              android: { priority: "HIGH" },
            },
          }),
        },
      );
      if (response.ok) sent++;
      else {
        failed++;
        const detail = await response.text();
        if (response.status === 404 || detail.includes("UNREGISTERED")) {
          await admin.from("hte_device_tokens").delete().eq("id", row.id);
        }
      }
    }

    await admin.from("hte_notification_delivery_audit").insert({
      actor_user_id: userData.user.id,
      target_user_id: targetUserId,
      target_type: targetUserId ? "user" : "broadcast",
      category,
      push_sent: sent,
      push_failed: failed,
      status: failed > 0 ? "failed" : "sent",
    });

    return json({ success: true, in_app_saved: true, push_sent: sent, push_failed: failed });
  } catch (error) {
    console.error("HTE Firebase push delivery failed", error);
    await admin.from("hte_notification_delivery_audit").insert({
      actor_user_id: userData.user.id,
      target_user_id: targetUserId,
      target_type: targetUserId ? "user" : "broadcast",
      category,
      status: "failed",
    });
    return json({ success: true, in_app_saved: true, push_sent: 0, push_status: "delivery_failed" }, 202);
  }
});
