import { createClient } from "npm:@supabase/supabase-js@2";

const CHANNEL_HANDLE = "willscottzm412";
const ARTIST_NAME = "Will Scott ZM";
const ARTIST_SLUG = "will-scott-zm";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info, x-backfill-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
});
const blocked = /\b(live stream|full concert|podcast|interview|reaction|behind the scenes|vlog|news bulletin|shorts compilation)\b/i;

function durationSeconds(value: string) {
  const match = value.match(/^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$/);
  if (!match) return 0;
  return Number(match[1] || 0) * 3600 + Number(match[2] || 0) * 60 + Number(match[3] || 0);
}
function cleanTitle(value: string) {
  const normalized = value.replace(/_/g, " ").replace(/\s+/g, " ").trim();
  const parts = normalized.split(/\s+[-–—]\s+/);
  const candidate = parts.length > 1 ? parts[parts.length - 1] : normalized;
  return candidate.replace(/\s*\((?:official\s+)?(?:music\s+)?(?:video|audio|lyric\s+video|visualizer)\)\s*/ig, " ").replace(/\s+/g, " ").trim() || normalized;
}
// Constant-time string comparison so the secret cannot be guessed by timing.
function safeEqual(a: string, b: string) {
  if (a.length !== b.length) return false;
  let diff = 0;
  for (let i = 0; i < a.length; i++) diff |= a.charCodeAt(i) ^ b.charCodeAt(i);
  return diff === 0;
}
async function youtube(apiKey: string, endpoint: string, params: Record<string,string>) {
  const url = new URL("https://www.googleapis.com/youtube/v3/" + endpoint);
  for (const [key,value] of Object.entries({ ...params, key: apiKey })) url.searchParams.set(key,value);
  const response = await fetch(url);
  const data = await response.json();
  if (!response.ok) throw new Error(String(data?.error?.message || "YouTube API request failed"));
  return data;
}
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "Method not allowed" }, 405);
  const youtubeKey = Deno.env.get("YOUTUBE_API_KEY") || "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  const projectUrl = Deno.env.get("SUPABASE_URL") || "";
  if (!youtubeKey || !serviceKey || !projectUrl) return reply({ error: "YouTube catalogue sync is not configured." }, 503);
  const backfillSecret = Deno.env.get("BACKFILL_SHARED_SECRET") || "";
  if (!backfillSecret) return reply({ error: "YouTube catalogue sync is not configured." }, 503);
  const providedSecret = req.headers.get("x-backfill-secret") || "";
  if (!safeEqual(providedSecret, backfillSecret)) return reply({ error: "Unauthorized sync request." }, 401);
  let body: any;
  try { body = await req.json(); } catch { return reply({ error: "Invalid sync request." }, 400); }
  if (body?.action !== "backfill") return reply({ error: "Unknown sync action." }, 400);

  const admin = createClient(projectUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  try {
    const resolved = await youtube(youtubeKey, "channels", {
      part: "snippet,contentDetails",
      forHandle: CHANNEL_HANDLE,
    });
    const channel = resolved.items?.[0];
    if (!channel?.id || !channel.contentDetails?.relatedPlaylists?.uploads) {
      return reply({ error: "The supplied YouTube channel could not be resolved." }, 404);
    }
    const { data: artist, error: artistError } = await admin.from("artists")
      .select("id,youtube_url").eq("slug", ARTIST_SLUG).maybeSingle();
    if (artistError) throw artistError;
    if (!artist?.id) return reply({ error: "Will Scott ZM artist profile is missing from the catalogue." }, 409);
    const youtubeProfileUrl = "https://www.youtube.com/channel/" + channel.id;
    if (!artist.youtube_url) {
      const { error: profileLinkError } = await admin.from("artists").update({ youtube_url: youtubeProfileUrl }).eq("id", artist.id);
      if (profileLinkError) throw profileLinkError;
    }

    const pageToken = typeof body.page_token === "string" ? body.page_token : "";
    const page = await youtube(youtubeKey, "playlistItems", {
      part: "snippet,contentDetails",
      playlistId: channel.contentDetails.relatedPlaylists.uploads,
      maxResults: "50",
      ...(pageToken ? { pageToken } : {}),
    });
    const candidates = (page.items || []).map((item: any) => ({
      id: item.contentDetails?.videoId,
      publishedAt: item.snippet?.publishedAt || item.contentDetails?.videoPublishedAt || "",
    })).filter((item: any) => item.id);
    const ids = [...new Set(candidates.map((item: any) => item.id))];
    const details: any[] = [];
    for (let i = 0; i < ids.length; i += 50) {
      const batch = ids.slice(i, i + 50);
      const result = await youtube(youtubeKey, "videos", {
        part: "snippet,contentDetails,status", id: batch.join(","),
      });
      details.push(...(result.items || []));
    }
    const candidateById = new Map<string, any>(candidates.map((item: any) => [item.id, item] as [string, any]));
    const eligible = details.filter(video => {
      const candidate = candidateById.get(video.id);
      if (!candidate || video.status?.privacyStatus !== "public" || video.status?.embeddable === false) return false;
      const duration = durationSeconds(video.contentDetails?.duration || "");
      if (duration < 60 || duration > 1800) return false;
      const title = String(video.snippet?.title || "");
      return !!title && !blocked.test(title);
    });
    const eligibleIds = eligible.map(video => video.id);
    const { data: existingVideos, error: videoLookupError } = eligibleIds.length
      ? await admin.from("videos").select("youtube_id").in("youtube_id", eligibleIds)
      : { data: [], error: null };
    if (videoLookupError) throw videoLookupError;
    const existingVideoIds = new Set((existingVideos || []).map((row: any) => row.youtube_id));
    const videoRows = eligible.filter(video => !existingVideoIds.has(video.id)).map(video => {
      const thumbs = video.snippet?.thumbnails || {};
      return {
        title: String(video.snippet?.title || "").slice(0, 240),
        artist: ARTIST_NAME,
        artist_id: artist.id,
        description: String(video.snippet?.description || "").slice(0, 5000),
        video_url: "https://www.youtube.com/watch?v=" + video.id,
        thumbnail_url: thumbs.maxres?.url || thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || null,
        is_published: false,
        youtube_id: video.id,
        youtube_channel_id: channel.id,
        source_platform: "youtube",
        published_at: video.snippet?.publishedAt || candidateById.get(video.id)?.publishedAt || null,
        download_url: null,
      };
    });
    if (videoRows.length) {
      const { error } = await admin.from("videos").insert(videoRows);
      if (error) throw error;
    }

    const preferred = new Map<string, any>();
    for (const video of eligible) {
      const rawTitle = String(video.snippet?.title || "Untitled track").slice(0, 240);
      const title = cleanTitle(rawTitle);
      const priority = /\bofficial\s+(?:music\s+)?audio\b/i.test(rawTitle) ? 0 : /\bofficial\s+(?:music\s+)?video\b/i.test(rawTitle) ? 1 : 2;
      const key = title.toLowerCase();
      const current = preferred.get(key);
      if (title && (!current || priority < current.priority)) {
        const thumbs = video.snippet?.thumbnails || {};
        preferred.set(key, {
          priority,
          row: {
            title,
            artist: ARTIST_NAME,
            artist_id: artist.id,
            source_url: "https://www.youtube.com/watch?v=" + video.id,
            source_platform: "youtube",
            cover_url: thumbs.maxres?.url || thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || null,
            genre: "Music",
            duration_seconds: durationSeconds(video.contentDetails?.duration || ""),
            is_published: false,
            rights_status: "external_link",
            download_allowed: false,
            download_branding_status: "not_applicable",
          },
        });
      }
    }
    const trackCandidates = [...preferred.values()].map(item => item.row);
    const trackUrls = trackCandidates.map(row => row.source_url);
    const trackTitles = [...new Set(trackCandidates.map(row => row.title))];
    const { data: existingTracks, error: trackLookupError } = trackUrls.length
      ? await admin.from("tracks").select("source_url,title").eq("artist_id", artist.id).in("title", trackTitles)
      : { data: [], error: null };
    if (trackLookupError) throw trackLookupError;
    const existingTrackUrls = new Set((existingTracks || []).map((row: any) => row.source_url));
    const existingTrackTitles = new Set((existingTracks || []).map((row: any) => String(row.title || "").trim().toLowerCase()));
    const newTracks = trackCandidates.filter(row =>
      !existingTrackUrls.has(row.source_url) && !existingTrackTitles.has(String(row.title).trim().toLowerCase())
    );
    if (newTracks.length) {
      const { error } = await admin.from("tracks").insert(newTracks);
      if (error) throw error;
    }
    return reply({
      success: true,
      artist: ARTIST_NAME,
      channelId: channel.id,
      scanned: ids.length,
      eligible: eligible.length,
      importedVideos: videoRows.length,
      importedTracks: newTracks.length,
      nextPageToken: page.nextPageToken || null,
      done: !page.nextPageToken,
    });
  } catch (error) {
    console.error("Will Scott ZM catalogue backfill failed", error);
    return reply({ error: "Artist catalogue backfill failed." }, 500);
  }
});
