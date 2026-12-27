import { createClient } from "npm:@supabase/supabase-js@2.119.0";
import { normalizeTrustedClientIp } from "../_shared/trusted-client-ip.mjs";

const allowedOrigins = new Set([
  "https://suwilanjisinkamba184-cmd.github.io",
  "http://localhost:4321",
  "http://127.0.0.1:4321",
]);
const corsHeaders = (origin: string | null) => ({
  "Access-Control-Allow-Origin": origin && allowedOrigins.has(origin) ? origin : "https://suwilanjisinkamba184-cmd.github.io",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
  "Vary": "Origin",
});
const reply = (body: unknown, status = 200, origin: string | null = null) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders(origin), "Content-Type": "application/json", "Cache-Control": "no-store" },
  });

function cleanText(value: unknown, max: number): string {
  return String(value ?? "").replace(/[\u0000-\u001f\u007f]/g, " ").trim().slice(0, max);
}
function cleanNames(value: unknown, maxItems = 12): string[] {
  if (!Array.isArray(value)) return [];
  return [...new Set(value.map((item) => cleanText(item, 100)).filter(Boolean))].slice(0, maxItems);
}
function normalize(value: string): string {
  return value.normalize("NFKD").toLowerCase().replace(/[\u0300-\u036f]/g, "")
    .replace(/[^a-z0-9]+/g, " ").trim().replace(/\s+/g, " ");
}
function creditedNames(value: string): string[] {
  return String(value || "").split(/\s*(?:,|&|\+|\bft\.?|\bfeat\.?|\bfeaturing)\s*/i).map(normalize).filter(Boolean);
}
function hasPrefix(bytes: Uint8Array, values: number[], offset = 0): boolean {
  return values.every((value, index) => bytes[offset + index] === value);
}
function validAudio(bytes: Uint8Array, ext: string): boolean {
  if (ext === "mp3") return hasPrefix(bytes, [0x49,0x44,0x33]) || (bytes[0] === 0xff && (bytes[1] & 0xe0) === 0xe0);
  if (ext === "m4a") return bytes.length > 12 && String.fromCharCode(...bytes.slice(4,8)) === "ftyp";
  if (ext === "wav") return hasPrefix(bytes,[0x52,0x49,0x46,0x46]) && String.fromCharCode(...bytes.slice(8,12)) === "WAVE";
  if (ext === "flac") return hasPrefix(bytes,[0x66,0x4c,0x61,0x43]);
  if (ext === "ogg") return hasPrefix(bytes,[0x4f,0x67,0x67,0x53]);
  if (ext === "aac") return bytes.length > 2 && bytes[0] === 0xff && (bytes[1] & 0xf6) === 0xf0;
  return false;
}
function validArtwork(bytes: Uint8Array, ext: string): boolean {
  if (ext === "jpg" || ext === "jpeg") return hasPrefix(bytes,[0xff,0xd8,0xff]);
  if (ext === "png") return hasPrefix(bytes,[0x89,0x50,0x4e,0x47,0x0d,0x0a,0x1a,0x0a]);
  if (ext === "webp") return hasPrefix(bytes,[0x52,0x49,0x46,0x46]) && String.fromCharCode(...bytes.slice(8,12)) === "WEBP";
  return false;
}
async function sha256(bytes: Uint8Array): Promise<string> {
  const digestBuffer = new ArrayBuffer(bytes.byteLength);
  new Uint8Array(digestBuffer).set(bytes);
  const digest = await crypto.subtle.digest("SHA-256", digestBuffer);
  return [...new Uint8Array(digest)].map((v) => v.toString(16).padStart(2,"0")).join("");
}
function safePath(path: unknown, userId: string, submissionId: string, kind: "audio" | "artwork"): boolean {
  const value = String(path ?? "");
  return value.startsWith(userId + "/" + submissionId + "/" + kind + "/")
    && !value.includes("..") && !value.includes("\\") && value.length < 500;
}

Deno.serve(async (req) => {
  const origin = req.headers.get("Origin");
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders(origin) });
  if (req.method !== "POST") return reply({ error: "Method not allowed" },405,origin);
  if (origin && !allowedOrigins.has(origin)) return reply({ error: "Origin not allowed" },403,origin);

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY") || Deno.env.get("SUPABASE_PUBLISHABLE_KEY") || "";
  const authorization = req.headers.get("Authorization") || "";
  const token = authorization.replace(/^Bearer\s+/i,"");
  if (!url || !serviceKey || !anonKey) return reply({ error: "Submission service is not configured" },503,origin);
  if (!token || token === authorization) return reply({ error: "Sign in before submitting music" },401,origin);
  const contentLength = Number(req.headers.get("Content-Length") || 0);
  if (contentLength > 256_000) return reply({ error: "Submission metadata is too large" },413,origin);

  const admin = createClient(url,serviceKey,{auth:{persistSession:false,autoRefreshToken:false}});
  const {data:auth,error:authError} = await admin.auth.getUser(token);
  if (authError || !auth.user) return reply({ error: "Your session is invalid. Sign in again." },401,origin);
  if (!auth.user.email_confirmed_at) return reply({ error: "Verify your email address before submitting music." },403,origin);
  const userId = auth.user.id;

  let input: Record<string,unknown>;
  try { input = await req.json(); } catch { return reply({ error: "Invalid submission data" },400,origin); }
  if (cleanText(input.website,200)) return reply({ error: "Submission rejected" },400,origin);
  if (input.terms_accepted !== true) return reply({ error: "Accept the HTE music submission terms before submitting." },400,origin);
  const startedAt = Number(input.form_started_at || 0);
  if (!Number.isFinite(startedAt) || Date.now() - startedAt < 3000 || Date.now() - startedAt > 3_600_000) {
    return reply({ error: "Please review the form and try again." },400,origin);
  }

  const submissionId = cleanText(input.submission_id,36);
  if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-8][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(submissionId)) {
    return reply({ error: "Invalid submission identifier" },400,origin);
  }
  const releaseType = input.release_type === "album" ? "album" : input.release_type === "single" ? "single" : "";
  const releaseTitle = cleanText(input.release_title,180);
  const primaryArtist = cleanText(input.primary_artist,180);
  const labelName = cleanText(input.label_name,180);
  const featuredArtists = cleanNames(input.featured_artists);
  const rawRights = input.rights_declaration && typeof input.rights_declaration === "object"
    ? input.rights_declaration as Record<string,unknown> : {};
  const rights = {
    master_rights_confirmed: rawRights.master_rights_confirmed === true,
    composition_rights_confirmed: rawRights.composition_rights_confirmed === true,
    performer_consents_confirmed: rawRights.performer_consents_confirmed === true,
    artwork_rights_confirmed: rawRights.artwork_rights_confirmed === true,
    sample_clearance_confirmed: rawRights.sample_clearance_confirmed === true,
    label_authorized: rawRights.label_authorized === true,
  };
  const tracks = Array.isArray(input.tracks) ? input.tracks.slice(0,30) as Record<string,unknown>[] : [];
  if (!releaseType || !releaseTitle || !primaryArtist) return reply({ error: "Release type, release title and primary artist are required." },400,origin);
  if ((releaseType === "single" && tracks.length !== 1) || (releaseType === "album" && (tracks.length < 2 || tracks.length > 30))) {
    return reply({ error: releaseType === "single" ? "A single must contain exactly one track." : "An album must contain between 2 and 30 tracks." },400,origin);
  }
  const requiredRights: Array<keyof typeof rights> = ["master_rights_confirmed","composition_rights_confirmed","performer_consents_confirmed","artwork_rights_confirmed","sample_clearance_confirmed"];
  const hasNamedLabel = !!labelName || tracks.some((item) => !!cleanText(item.record_label,180));
  if (requiredRights.some((key) => rights[key] !== true) || (hasNamedLabel && rights.label_authorized !== true)) {
    return reply({ error: "Confirm the music, composition, performer, artwork and applicable label permissions before submitting." },400,origin);
  }
  const artworkPath = cleanText(input.artwork_path,500);
  if (!safePath(artworkPath,userId,submissionId,"artwork")) return reply({ error: "Artwork must be uploaded to your private submission folder." },400,origin);
  const {data:uploadIntent,error:intentError}=await admin.from("music_submission_upload_intents")
    .select("*").eq("submission_id",submissionId).eq("user_id",userId).eq("status","uploading").maybeSingle();
  if(intentError||!uploadIntent)return reply({error:"Your secure upload session was not found. Start the submission again."},409,origin);
  if(new Date(uploadIntent.expires_at).getTime()<=Date.now())return reply({error:"Your secure upload session expired. Start the submission again."},410,origin);
  if(uploadIntent.release_type!==releaseType||uploadIntent.artwork_path!==artworkPath||!Array.isArray(uploadIntent.expected_tracks)||uploadIntent.expected_tracks.length!==tracks.length){
    return reply({error:"The submitted files do not match the secure upload session."},409,origin);
  }

  const clientIp=normalizeTrustedClientIp(req.headers.get("cf-connecting-ip")||"")||((origin==="http://localhost:4321"||origin==="http://127.0.0.1:4321")?"127.0.0.1":null);
  if(!clientIp)return reply({error:"The submission service could not verify this connection."},503,origin);
  const ipHash=await sha256(new TextEncoder().encode(serviceKey+":"+clientIp));
  const {data:ipAllowed,error:ipLimitError}=await admin.rpc("hte_consume_music_submission_rate_limit",{
    _action:"submit",_ip_hash:ipHash,_max_requests:10,_window_seconds:86400
  });
  if(ipLimitError){console.error("HTE submission IP rate-limit check failed",ipLimitError);return reply({error:"Submission protection is temporarily unavailable. Please retry."},503,origin);}
  if(ipAllowed!==true)return reply({error:"Too many music submissions from this connection. Please try again tomorrow."},429,origin);

  const {count:dailyCount,error:countError} = await admin.from("music_submissions")
    .select("id",{count:"exact",head:true})
    .eq("submitted_by",userId)
    .gte("created_at",new Date(Date.now()-24*60*60*1000).toISOString());
  if (countError) return reply({ error: "Could not check your submission limit. Please retry." },500,origin);
  if ((dailyCount || 0) >= 3) return reply({ error: "You can submit up to three releases in a 24-hour period. Please try again tomorrow." },429,origin);

  const artworkExt = artworkPath.split(".").pop()?.toLowerCase() || "";
  if (!["jpg","jpeg","png","webp"].includes(artworkExt)) return reply({ error: "Artwork must be JPG, PNG or WebP." },400,origin);
  const {data:artworkBlob,error:artworkError} = await admin.storage.from("hte-submission-artwork").download(artworkPath);
  if (artworkError || !artworkBlob) return reply({ error: "The private artwork upload could not be verified." },400,origin);
  if (artworkBlob.size < 1 || artworkBlob.size > 10*1024*1024 || artworkBlob.size !== Number(uploadIntent.artwork_size_bytes)) return reply({ error: "Artwork size does not match the secure upload intent." },413,origin);
  const artworkBytes = new Uint8Array(await artworkBlob.arrayBuffer());
  if (!validArtwork(artworkBytes,artworkExt)) return reply({ error: "Artwork file content does not match its file extension." },422,origin);

  const fingerprint = await sha256(new TextEncoder().encode(normalize(releaseTitle) + "|" + normalize(primaryArtist)));
  const {data:similar,error:similarError} = await admin.from("music_submissions")
    .select("id,status").eq("metadata_fingerprint",fingerprint).limit(5);
  if (similarError) return reply({ error: "Could not complete the duplicate submission check." },500,origin);
  const riskFlags: string[] = [];
  if (similar?.length) riskFlags.push("similar_release_metadata");

  // Compare track title + credited artist names with the existing HTE catalogue.
  // This is a manual-review signal, not a copyright ownership determination.
  const [{data:catalogueTracks,error:catalogueTrackError},{data:catalogueVideos,error:catalogueVideoError}]=await Promise.all([
    admin.from("tracks").select("title,artist").eq("is_published",true).limit(5000),
    admin.from("videos").select("title,artist").eq("is_published",true).limit(5000)
  ]);
  if(catalogueTrackError||catalogueVideoError)return reply({error:"Could not complete the catalogue rights-screening check."},500,origin);
  const catalogueRows=[...(catalogueTracks||[]),...(catalogueVideos||[])];
  for(const item of tracks){
    const titleKey=normalize(cleanText(item.title,180));
    const submittedArtists=[primaryArtist,...featuredArtists,...cleanNames(item.featured_artists)].map(normalize).filter(Boolean);
    const titleMatches=catalogueRows.filter(row=>normalize(String(row.title||""))===titleKey);
    if(titleMatches.some(row=>creditedNames(String(row.artist||"")).some(name=>submittedArtists.includes(name)))){
      riskFlags.push("catalogue_title_artist_match");
      break;
    }
  }

  const preparedTracks: Record<string,unknown>[] = [];
  const seenHashes = new Set<string>();
  let totalAudioBytes = 0;
  for (let index=0; index<tracks.length; index++) {
    const item = tracks[index];
    const title = cleanText(item.title,180);
    const path = cleanText(item.audio_path,500);
    const originalName = cleanText(item.original_file_name,180);
    const expected = uploadIntent.expected_tracks[index] as Record<string,unknown>;
    const ext = originalName.split(".").pop()?.toLowerCase() || "";
    if (!title || !originalName || !safePath(path,userId,submissionId,"audio")
        || path !== expected.audio_path || originalName !== expected.original_file_name
        || Number(item.file_size_bytes) !== Number(expected.file_size_bytes)) {
      return reply({ error: "Track " + (index+1) + " is missing a title or valid private audio file." },400,origin);
    }
    if (!["mp3","m4a","wav","flac","ogg","aac"].includes(ext)) {
      return reply({ error: "Track " + (index+1) + " has an unsupported audio format." },400,origin);
    }
    const {data:audioBlob,error:audioError} = await admin.storage.from("hte-music-submissions").download(path);
    if (audioError || !audioBlob) return reply({ error: "Track " + (index+1) + " could not be verified in private storage." },400,origin);
    if (audioBlob.size < 1 || audioBlob.size > 50*1024*1024 || audioBlob.size !== Number(expected.file_size_bytes)) return reply({ error: "Track " + (index+1) + " size does not match the secure upload intent." },413,origin);
    totalAudioBytes += audioBlob.size;
    if (totalAudioBytes > 150*1024*1024) return reply({ error: "The combined audio in one release must be 150 MB or smaller." },413,origin);
    const audioBytes = new Uint8Array(await audioBlob.arrayBuffer());
    if (!validAudio(audioBytes,ext)) return reply({ error: "Track " + (index+1) + " file content does not match its extension." },422,origin);
    const producerCredits = cleanNames(item.producer_credits);
    const composerCredits = cleanNames(item.composer_credits);
    if (!producerCredits.length || !composerCredits.length) {
      return reply({ error: "Track " + (index+1) + " must list at least one producer and one composer/songwriter. If the same person filled both roles, enter the name in both fields." },400,origin);
    }
    const hash = await sha256(audioBytes);
    if (seenHashes.has(hash)) return reply({ error: "The same audio file was selected more than once." },409,origin);
    seenHashes.add(hash);
    const [{data:priorSubmission,error:priorSubmissionError},{data:priorTrack,error:priorTrackError}] = await Promise.all([
      admin.from("music_submission_tracks").select("id").eq("audio_sha256",hash).limit(1),
      admin.from("tracks").select("id").eq("audio_sha256",hash).limit(1),
    ]);
    if (priorSubmissionError || priorTrackError) return reply({ error: "Could not complete the audio duplicate check." },500,origin);
    if (priorSubmission?.length || priorTrack?.length) return reply({ error: "Track " + (index+1) + " matches an audio file already submitted to or published by HTE." },409,origin);
    const mimeByExt: Record<string,string> = {
      mp3:"audio/mpeg",m4a:"audio/mp4",wav:"audio/wav",flac:"audio/flac",ogg:"audio/ogg",aac:"audio/aac",
    };
    const isrc = cleanText(item.isrc,12).toUpperCase();
    if (isrc && !/^[A-Z]{2}[A-Z0-9]{3}[0-9]{7}$/.test(isrc)) {
      return reply({ error: "Track " + (index+1) + " has an invalid ISRC. Use the 12-character international recording code." },400,origin);
    }
    preparedTracks.push({
      track_number:index+1,
      title,
      audio_path:path,
      original_file_name:originalName,
      mime_type:mimeByExt[ext],
      file_size_bytes:audioBlob.size,
      audio_sha256:hash,
      producer_credits:producerCredits,
      composer_credits:composerCredits,
      featured_artists:cleanNames(item.featured_artists),
      record_label:cleanText(item.record_label,180) || labelName || null,
      isrc:isrc || null,
    });
  }

  const {data:created,error:createError} = await admin.from("music_submissions").insert({
    id:submissionId,
    submitted_by:userId,
    release_type:releaseType,
    release_title:releaseTitle,
    primary_artist:primaryArtist,
    featured_artists:featuredArtists,
    label_name:labelName || null,
    artwork_path:artworkPath,
    rights_declaration:rights,
    metadata_fingerprint:fingerprint,
    risk_score:Math.min(100,riskFlags.length*25),
    risk_flags:riskFlags,
    copyright_status:riskFlags.length ? "flagged" : "manual_review",
    status:"pending_review",
    promotion_fee_zmw:75.00,
  }).select("id,status,created_at").single();
  if (createError || !created) return reply({ error: createError?.code === "23505" ? "This submission has already been received." : "Your submission could not be saved. Please retry." },500,origin);

  const {error:trackInsertError} = await admin.from("music_submission_tracks").insert(preparedTracks.map((track) => ({
    ...track, submission_id:submissionId,
  })));
  if (trackInsertError) {
    await admin.from("music_submissions").delete().eq("id",submissionId);
    return reply({ error: trackInsertError.code === "23505" ? "An identical audio file has already been submitted." : "The track details could not be saved." },trackInsertError.code === "23505" ? 409 : 500,origin);
  }

  await admin.from("music_submission_activity").insert({
    submission_id:submissionId,
    actor_id:userId,
    event_type:"submitted",
    details:{release_type:releaseType,track_count:preparedTracks.length,risk_flags:riskFlags},
  });
  await admin.from("music_submission_upload_intents").update({status:"submitted"}).eq("submission_id",submissionId).eq("status","uploading");
  return reply({
    success:true,
    submission:created,
    risk_flags:riskFlags,
    message:"Your music has been submitted privately for HTE founder review. It is not published.",
  },201,origin);
});
