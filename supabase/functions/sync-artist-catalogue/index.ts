import { createClient } from "npm:@supabase/supabase-js@2";

const PROJECT_REF = "wqrxacjbsldbnoekbkbf";
const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info, x-supabase-access-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
});
const blocked = /\b(live stream|live performance|full concert|podcast|interview|reaction|behind the scenes|vlog|news bulletin|shorts compilation)\b/i;
const slugify = (value: string) => value.toLowerCase().normalize("NFKD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 70) || "artist";
const durationSeconds = (value: string) => {
  const m = value.match(/^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$/);
  return m ? Number(m[1] || 0) * 3600 + Number(m[2] || 0) * 60 + Number(m[3] || 0) : 0;
};
const cleanTitle = (value: string) => {
  const normalized = value.replace(/_/g, " ").replace(/\s+/g, " ").trim();
  const parts = normalized.split(/\s+[-–—]\s+/);
  const candidate = parts.length > 1 ? parts[parts.length - 1] : normalized;
  return candidate.replace(/\s*\((?:official\s+)?(?:music\s+)?(?:video|audio|lyric\s+video|visualizer)\)\s*/ig, " ").replace(/\s+/g, " ").trim() || normalized;
};
async function youtube(key: string, endpoint: string, params: Record<string,string>) {
  const url = new URL("https://www.googleapis.com/youtube/v3/" + endpoint);
  for (const [k,v] of Object.entries({ ...params, key })) url.searchParams.set(k,v);
  const response = await fetch(url);
  const data = await response.json();
  if (!response.ok) throw new Error(String(data?.error?.message || "YouTube API request failed"));
  return data;
}
async function validateToken(token: string) {
  const response = await fetch(`https://api.supabase.com/v1/projects/${PROJECT_REF}`, { headers: { authorization: `Bearer ${token}` } });
  return response.ok;
}
Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return reply({ error: "POST required" }, 405);
  const token = req.headers.get("x-supabase-access-token") || "";
  try { if (!token || !(await validateToken(token))) return reply({ error: "Unauthorized sync request." }, 401); }
  catch { return reply({ error: "Could not validate sync authorization." }, 401); }
  const apiKey = Deno.env.get("YOUTUBE_API_KEY") || "";
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") || "";
  const projectUrl = Deno.env.get("SUPABASE_URL") || "";
  if (!apiKey || !serviceKey || !projectUrl) return reply({ error: "YouTube catalogue sync is not configured." }, 503);
  let body: any;
  try { body = await req.json(); } catch { return reply({ error: "Invalid JSON body." }, 400); }
  const raw = String(body.channel || "").trim();
  if (!raw) return reply({ error: "Provide a YouTube channel URL, @handle, or UC channel ID." }, 400);
  const urlChannel = raw.match(/youtube\.com\/channel\/(UC[A-Za-z0-9_-]{22})/i);
  const urlHandle = raw.match(/youtube\.com\/@([^/?#]+)/i);
  const videoLink = raw.match(/(?:youtube\.com\/watch\?[^#]*v=|youtu\.be\/)([A-Za-z0-9_-]{11})/i);
  const value = urlChannel?.[1] || urlHandle?.[1] || raw;
  const admin = createClient(projectUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });
  try {
    let videoOwnerChannelId = "";
    if (videoLink) {
      const videoMeta = await youtube(apiKey, "videos", { part: "snippet", id: videoLink[1] });
      videoOwnerChannelId = String(videoMeta.items?.[0]?.snippet?.channelId || "");
      if (!videoOwnerChannelId) return reply({ error: "Could not resolve the channel that uploaded this video link." }, 404);
    }
    const channelParam = videoOwnerChannelId ? { id: videoOwnerChannelId } : (/^UC[A-Za-z0-9_-]{20,}$/.test(value) ? { id: value } : { forHandle: value.replace(/^@/, "") });
    const resolved = await youtube(apiKey, "channels", { part: "snippet,contentDetails", ...channelParam });
    const channel = resolved.items?.[0];
    if (!channel?.id || !channel.contentDetails?.relatedPlaylists?.uploads) return reply({ error: "Channel not found or uploads playlist unavailable.", channel: raw }, 404);
    const channelId = channel.id as string;
    const knownNames: Record<string,string> = {
      "yomaps": "Yo Maps", "chef187official": "Chef 187", "macky2official": "Macky 2",
      "slapdeeofficial": "Slapdee", "chileonemrzambia": "Chile One Mr Zambia",
      "robertozambia": "Roberto", "kupakontra": "Kupa Kontra",
      "simpledealer-s3z": "Simple Dealer", "spoonmwaba": "Briness Aka. Spoon Mwaba",
      "vinchenzombale": "Vinchenzo M'bale", "dopeboyszambia7995": "Dope Boys Zambia",
      "willscottzm412": "Will Scott ZM",
      "ucn-rwhwmjlawkl5xu9nbjsg": "Yo Maps",
      "uc2agaiyrrh0_ozzcduyt0hg": "Shenky",
      "ucdowhu7jcnzec5mpd-bi08g": "Macky 2",
      "ucnm97p9hpabhc5zzne0yqfg": "Slapdee",
      "ucf3bbgozstbdhmgapnpn12w": "Roberto",
      "ucracfmxcx9zqjwstctqgalg": "Kupa Kontra",
      "ucgrak2xfjldlovqhummvy5w": "Simple Dealer",
      "ucxis59pradzwvf-em02u4qw": "Briness Aka. Spoon Mwaba",
      "ucy1enimykyqfsyvuv0brmww": "Vinchenzo M'bale",
      "ucv3n9i7pvi33s8a1adbyljg": "Dope Boys Zambia",
      "uc4ynjqxekk98ip5rmeq9agg": "Will Scott ZM",
      "uc3ngm_xhnqzjtpfkmxme95a": "Chile One Mr Zambia",
      "uclskiqnjeketzqrxtmz9iaa": "Lightening R V Lighters International.",
      "ucb9qmgolojzy0snohiqbola": "Chef 187",
      "uc2rlbtemf88vnsheyadwduw": "Ace Trap",
      "ucp6myu7k7ypexhcgkldaela": "Riskey Chimo"
    };
    let artistName = (knownNames[value.replace(/^@/, "").toLowerCase()] || String(channel.snippet?.title || raw)).trim().slice(0,160);
    let slug = slugify(artistName);
    let artist: any = null;
    const youtubeProfileUrl = "https://www.youtube.com/channel/" + channelId;
    const { data: byChannel, error: channelLookupError } = await admin.from("artists").select("id,name,slug,youtube_url").eq("youtube_url", youtubeProfileUrl).maybeSingle();
    if (channelLookupError) throw channelLookupError;
    const { data: bySlug, error: findError } = byChannel
      ? { data: null, error: null }
      : await admin.from("artists").select("id,name,slug,youtube_url").eq("slug", slug).maybeSingle();
    if (findError) throw findError;
    const existingArtist = byChannel || bySlug;
    if (existingArtist) {
      if (existingArtist.youtube_url && existingArtist.youtube_url !== youtubeProfileUrl) {
        return reply({ success: false, error: "This artist slug is already linked to a different YouTube channel. Founder review is required before syncing it." }, 409);
      }
      artistName = existingArtist.name;
      slug = existingArtist.slug;
      if (!existingArtist.youtube_url) {
        const { error } = await admin.from("artists").update({ youtube_url: youtubeProfileUrl }).eq("id", existingArtist.id);
        if (error) throw error;
      }
      artist = { id: existingArtist.id, name: existingArtist.name, slug: existingArtist.slug };
    } else {
      const { data, error } = await admin.from("artists").insert({
        name: artistName, slug, bio: null, youtube_url: youtubeProfileUrl, is_published: false,
      }).select("id,name,slug").single();
      if (error) throw error;
      artist = data;
    }

    const pageToken = String(body.page_token || "");
    const playlist = await youtube(apiKey, "playlistItems", {
      part: "snippet,contentDetails", playlistId: channel.contentDetails.relatedPlaylists.uploads,
      maxResults: "50", ...(pageToken ? { pageToken } : {}),
    });
    const ids = [...new Set((playlist.items || []).map((item: any) => item.contentDetails?.videoId || item.snippet?.resourceId?.videoId).filter((id: any) => typeof id === "string"))];
    const details: any[] = [];
    for (let i=0; i<ids.length; i+=50) {
      const result = await youtube(apiKey, "videos", { part: "snippet,contentDetails,status", id: ids.slice(i,i+50).join(",") });
      details.push(...(result.items || []));
    }
    const eligible = details.filter(video => {
      if (video.status?.privacyStatus !== "public" || video.status?.embeddable === false) return false;
      const seconds = durationSeconds(video.contentDetails?.duration || "");
      return seconds >= 60 && seconds <= 1800 && !!video.snippet?.title && !blocked.test(video.snippet.title);
    });
    const eligibleIds = eligible.map(video => video.id);
    const existingVideoIds = new Set<string>();
    const existingTrackUrls = new Set<string>();
    if (eligibleIds.length) {
      const [videosResult, tracksResult] = await Promise.all([
        admin.from("videos").select("youtube_id").in("youtube_id", eligibleIds),
        admin.from("tracks").select("source_url").in("source_url", eligibleIds.map(id => "https://www.youtube.com/watch?v=" + id)),
      ]);
      if (videosResult.error) throw videosResult.error;
      if (tracksResult.error) throw tracksResult.error;
      for (const row of videosResult.data || []) if (row.youtube_id) existingVideoIds.add(row.youtube_id);
      for (const row of tracksResult.data || []) if (row.source_url) existingTrackUrls.add(row.source_url);
    }
    const videoRows = eligible.filter(v => !existingVideoIds.has(v.id)).map(v => {
      const thumbs = v.snippet?.thumbnails || {};
      return {
        title: String(v.snippet?.title || "Untitled video").slice(0,240), artist: artistName, artist_id: artist.id,
        description: String(v.snippet?.description || "").slice(0,5000),
        video_url: "https://www.youtube.com/watch?v=" + v.id,
        thumbnail_url: thumbs.maxres?.url || thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || null,
        is_published: false, youtube_id: v.id, youtube_channel_id: channelId,
        source_platform: "youtube", download_url: null, published_at: v.snippet?.publishedAt || null,
      };
    });
    if (videoRows.length) {
      const { error } = await admin.from("videos").insert(videoRows);
      if (error && !String(error.message).toLowerCase().includes("duplicate")) throw error;
    }
    const preferred = new Map<string, any>();
    for (const v of eligible) {
      const rawTitle = String(v.snippet?.title || "Untitled track").slice(0,240);
      const title = cleanTitle(rawTitle);
      if (!title) continue;
      const priority = /\bofficial\s+(?:music\s+)?audio\b/i.test(rawTitle) ? 0 : /\bofficial\s+(?:music\s+)?video\b/i.test(rawTitle) ? 1 : 2;
      const key = title.toLowerCase();
      const previous = preferred.get(key);
      if (!previous || priority < previous.priority) {
        const thumbs = v.snippet?.thumbnails || {};
        preferred.set(key, { priority, row: {
          title, artist: artistName, artist_id: artist.id,
          source_url: "https://www.youtube.com/watch?v=" + v.id, source_platform: "youtube",
          cover_url: thumbs.maxres?.url || thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || null,
          genre: "Music", duration_seconds: durationSeconds(v.contentDetails?.duration || ""),
          is_published: false, rights_status: "external_link", download_allowed: false,
          download_branding_status: "not_applicable",
        }});
      }
    }
    const trackRows = [...preferred.values()].map(x => x.row).filter(row => !existingTrackUrls.has(row.source_url));
    if (trackRows.length) {
      const { error } = await admin.from("tracks").insert(trackRows);
      if (error && !String(error.message).toLowerCase().includes("duplicate")) throw error;
    }
    return reply({
      success: true, artist: artistName, artistId: artist.id, artistSlug: artist.slug, channelId,
      playlistItemsScanned: ids.length, eligibleUploads: eligible.length,
      importedVideos: videoRows.length, importedTracks: trackRows.length,
      nextPageToken: playlist.nextPageToken || null, done: !playlist.nextPageToken,
    });
  } catch (error) {
    console.error("HTE artist catalogue sync failed", error);
    return reply({ error: error instanceof Error ? error.message : "Artist catalogue sync failed." }, 500);
  }
});
