import { createClient } from "npm:@supabase/supabase-js@2.119.0";

const allowedOrigins = new Set([
  "https://suwilanjisinkamba184-cmd.github.io",
  "http://localhost:4321",
  "http://127.0.0.1:4321",
]);
const destinationBucket = "ht storage";
const destinationFolder = "quarantine/orphaned-media/2026-12-17";
const orphanAllowlist = [
  {
    sourceBucket: "hte-audio",
    sourcePath: "b268df9e-eff5-43b9-a38f-869b33add38b/1793386023105-AUD-20240702-WA0005.mp3",
    fileName: "1793386023105-AUD-20240702-WA0005.mp3",
    expectedBytes: 10678386,
    references: [
      ["tracks", "audio_url"], ["tracks", "source_url"], ["videos", "video_url"],
      ["releases", "cover_url"], ["artists", "image_url"], ["audio_ads", "audio_url"],
      ["hte_download_jobs", "object_path"], ["hte_download_branding_settings", "jingle_url"],
      ["hte_marketing_campaigns", "media_url"], ["profiles", "avatar_url"],
    ],
  },
  {
    sourceBucket: "hte-video",
    sourcePath: "b268df9e-eff5-43b9-a38f-869b33add38b/1793673294932-27714.mp4",
    fileName: "1793673294932-27714.mp4",
    expectedBytes: 27040375,
    references: [
      ["videos", "video_url"], ["tracks", "audio_url"], ["tracks", "source_url"],
      ["hte_download_jobs", "object_path"], ["hte_marketing_campaigns", "media_url"],
    ],
  },
];

function reply(body: unknown, status: number, origin: string | null) {
  return new Response(JSON.stringify(body), {
    status,
    headers: {
      "Content-Type": "application/json",
      "Cache-Control": "no-store",
      "Access-Control-Allow-Origin": origin && allowedOrigins.has(origin) ? origin : "https://suwilanjisinkamba184-cmd.github.io",
      "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Vary": "Origin",
    },
  });
}

async function hasReference(admin: any, table: string, column: string, fileName: string) {
  const { data, error } = await admin.from(table).select(column).like(column, `%${fileName}%`).limit(1);
  if (error) throw new Error(`Could not verify ${table}.${column} references: ${error.message}`);
  return (data || []).length > 0;
}

async function listObject(admin: any, bucket: string, path: string) {
  const parts = path.split("/");
  const fileName = parts.pop()!;
  const folder = parts.join("/");
  const { data, error } = await admin.storage.from(bucket).list(folder, { limit: 100 });
  if (error) throw new Error(`Could not inspect storage bucket ${bucket}: ${error.message}`);
  return (data || []).find((item: { name: string }) => item.name === fileName) || null;
}

Deno.serve(async (req) => {
  const origin = req.headers.get("origin");
  if (req.method === "OPTIONS") return reply({ ok: true }, 200, origin);
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405, origin);
  if (origin && !allowedOrigins.has(origin)) return reply({ error: "Origin not allowed" }, 403, origin);

  const authorization = req.headers.get("authorization") || "";
  if (!authorization.startsWith("Bearer ")) return reply({ error: "Authentication required" }, 401, origin);
  const token = authorization.slice(7).trim();
  const url = Deno.env.get("SUPABASE_URL") || "";
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  if (!url || !anonKey || !serviceKey) return reply({ error: "Quarantine service is not configured" }, 503, origin);

  const authClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: userData, error: userError } = await authClient.auth.getUser(token);
  if (userError || !userData.user) return reply({ error: "A valid signed-in account is required" }, 401, origin);

  const admin = createClient(url, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  const { data: role, error: roleError } = await admin.rpc("hte_my_role", { _user_id: userData.user.id });
  if (roleError || role !== "owner") return reply({ error: "Only the founder account can quarantine orphaned media" }, 403, origin);

  let apply = false;
  try {
    const body = await req.json();
    apply = body?.apply === true;
  } catch {
    return reply({ error: "A valid JSON request is required" }, 400, origin);
  }

  const { error: auditTableError } = await admin.from("hte_admin_audit_log").select("id", { count: "exact", head: true });
  if (auditTableError) return reply({ error: "Apply the Founder Activity Log migration before quarantining media" }, 503, origin);

  const { data: buckets, error: bucketError } = await admin.storage.listBuckets();
  if (bucketError) return reply({ error: "Could not verify the private quarantine bucket" }, 503, origin);
  const quarantineBucket = (buckets || []).find((bucket) => bucket.name === destinationBucket);
  if (!quarantineBucket || quarantineBucket.public !== false) return reply({ error: "The quarantine destination is missing or is not private" }, 503, origin);
  const destinationLimit = Number(quarantineBucket.file_size_limit || 0);

  const plan: Array<{ file: string; status: string; [key: string]: unknown }> = [];
  for (const item of orphanAllowlist) {
    const destinationPath = `${destinationFolder}/${item.fileName}`;
    const references: string[] = [];
    for (const [table, column] of item.references) {
      if (await hasReference(admin, table, column, item.fileName)) references.push(`${table}.${column}`);
    }
    if (references.length) {
      plan.push({ file: item.fileName, status: "referenced", references });
      continue;
    }

    const [sourceObject, destinationObject] = await Promise.all([
      listObject(admin, item.sourceBucket, item.sourcePath),
      listObject(admin, destinationBucket, destinationPath),
    ]);
    if (!sourceObject && destinationObject) {
      plan.push({ file: item.fileName, status: "already_quarantined", destination: destinationPath });
      continue;
    }
    if (sourceObject && destinationObject) {
      plan.push({ file: item.fileName, status: "destination_exists", destination: destinationPath });
      continue;
    }
    if (!sourceObject) {
      plan.push({ file: item.fileName, status: "source_missing", destination: destinationPath });
      continue;
    }
    const size = Number(sourceObject.metadata?.size || 0);
    if (size && size !== item.expectedBytes) {
      plan.push({ file: item.fileName, status: "size_changed", expected_bytes: item.expectedBytes, actual_bytes: size });
      continue;
    }
    if (destinationLimit && item.expectedBytes > destinationLimit) {
      plan.push({ file: item.fileName, status: "destination_limit_exceeded", limit_bytes: destinationLimit });
      continue;
    }
    plan.push({
      file: item.fileName,
      status: "ready",
      source_bucket: item.sourceBucket,
      destination_bucket: destinationBucket,
      destination: destinationPath,
      size_bytes: size || item.expectedBytes,
    });
  }

  if (plan.some((item) => item.status === "referenced" || item.status === "size_changed" || item.status === "destination_exists" || item.status === "destination_limit_exceeded")) {
    return reply({ success: false, applied: false, items: plan, error: "At least one object failed the safety checks; no files were moved." }, 409, origin);
  }
  if (!apply) return reply({ success: true, applied: false, items: plan, message: "Dry run only. No storage objects were moved." }, 200, origin);

  const results: Array<{ file: string; status: string; [key: string]: unknown }> = [];
  for (const item of orphanAllowlist) {
    const status = plan.find((entry) => entry.file === item.fileName)?.status ?? "not_planned";
    if (status !== "ready") {
      results.push({ file: item.fileName, status });
      continue;
    }
    const destinationPath = `${destinationFolder}/${item.fileName}`;
    const { data, error } = await admin.storage.from(item.sourceBucket).move(
      item.sourcePath,
      destinationPath,
      { destinationBucket },
    );
    if (error) {
      results.push({ file: item.fileName, status: "move_failed", error: error.message });
      continue;
    }
    const movedObject = await listObject(admin, destinationBucket, destinationPath);
    if (!movedObject) {
      results.push({ file: item.fileName, status: "verification_failed" });
      continue;
    }
    const { error: auditError } = await admin.from("hte_admin_audit_log").insert({
      actor_id: userData.user.id,
      action: "storage.orphan_quarantined",
      entity_type: "storage_object",
      entity_id: destinationPath,
      details: {
        source_bucket: item.sourceBucket,
        destination_bucket: destinationBucket,
        file_name: item.fileName,
        size_bytes: item.expectedBytes,
      },
    });
    if (auditError) {
      console.warn("Quarantine audit event failed; attempting to restore the public object", auditError.message);
      const { error: restoreError } = await admin.storage.from(destinationBucket).move(
        destinationPath,
        item.sourcePath,
        { destinationBucket: item.sourceBucket },
      );
      results.push({ file: item.fileName, status: restoreError ? "private_quarantine_without_audit" : "audit_failed_restored" });
      continue;
    }
    results.push({ file: item.fileName, status: "quarantined", destination: destinationPath, data });
  }

  const failed = results.some((item) => !["quarantined", "already_quarantined", "source_missing"].includes(item.status));
  return reply({ success: !failed, applied: true, items: results }, 200, origin);
});
