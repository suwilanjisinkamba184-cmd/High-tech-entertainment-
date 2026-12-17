import { createClient } from "npm:@supabase/supabase-js@2";

const PROJECT_REF = "wqrxacjbsldbnoekbkbf";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, apikey, content-type, x-client-info, x-supabase-access-token",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};
const reply = (body: unknown, status = 200) => new Response(JSON.stringify(body), {
  status,
  headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" },
});
const blocked = /\b(live stream|live performance|full concert|podcast|interview|reaction|behind the scenes|vlog|news bulletin)\b/i;
const slugify = (value: string) => value.toLowerCase().normalize("NFKD").replace(/[\u0300-\u036f]/g, "").replace(/[^a-z0-9]+/g, "-").replace(/^-|-$/g, "").slice(0, 70) || "artist";
const knownNames: Record<string,string> = { "ucdowhu7jcnzec5mpd-bi08g": "Macky 2", "ucnm97p9hpabhc5zzne0yqfg": "Slapdee", "ucf3bbgozstbdhmgapnpn12w": "Roberto", "ucn-rwhwmjlawkl5xu9nbjsg": "Yo Maps", "uc2agaiyrrh0_ozzcduyt0hg": "Shenky", "ucracfmxcx9zqjwstctqgalg": "Kupa Kontra",
  "ucgrak2xfjldlovqhummvy5w": "Simple Dealer", "ucxis59pradzwvf-em02u4qw": "Briness Aka. Spoon Mwaba",
  "ucy1enimykyqfsyvuv0brmww": "Vinchenzo M'bale", "ucv3n9i7pvi33s8a1adbyljg": "Dope Boys Zambia",
  "uc4ynjqxekk98ip5rmeq9agg": "Will Scott ZM", "uc3ngm_xhnqzjtpfkmxme95a": "Chile One Mr Zambia",
  "uclskiqnjeketzqrxtmz9iaa": "Lightening R V Lighters International.", "ucb9qmgolojzy0snohiqbola": "Chef 187",
  "uc2rlbtemf88vnsheyadwduw": "Ace Trap", "ucp6myu7k7ypexhcgkldaela": "Riskey Chimo" };

function cleanTrackTitle(value: string) {
  const normalized = value.replace(/_/g, " ").replace(/\s+/g, " ").trim();
  const parts = normalized.split(/\s+[-–—]\s+/);
  const candidate = parts.length > 1 ? parts[parts.length - 1] : normalized;
  return candidate
    .replace(/\s*\((?:official\s+)?(?:music\s+)?(?:video|audio|lyric\s+video|visualizer)\)\s*/ig, " ")
    .replace(/\s+/g, " ")
    .trim() || normalized;
}

function durationSeconds(value: string) {
  const match = value.match(/^PT(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?$/);
  if (!match) return 0;
  return Number(match[1] || 0) * 3600 + Number(match[2] || 0) * 60 + Number(match[3] || 0);
}
async function validateManagementToken(token: string) {
  const response = await fetch(`https://api.supabase.com/v1/projects/${PROJECT_REF}`, {
    headers: { authorization: `Bearer ${token}` },
  });
  return response.ok;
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
  if (!youtubeKey || !serviceKey || !projectUrl) return reply({ error: "Zambian music sync is not configured in Supabase." }, 503);
  const managementToken = req.headers.get("x-supabase-access-token") || "";
  let authorised = false;
  try { authorised = !!managementToken && await validateManagementToken(managementToken); } catch { authorised = false; }
  if (!authorised) return reply({ error: "Unauthorized sync request." }, 401);

  let body: any;
  try { body = await req.json(); } catch { return reply({ error: "Invalid sync request." }, 400); }
  if (body?.action !== "sync") return reply({ error: "Unknown sync action." }, 400);

  const channels = Array.isArray(body.channels) ? body.channels.map((x: unknown) => String(x).trim()).filter(Boolean).slice(0, 30) : [];
  if (!channels.length) return reply({ error: "No approved artist channels were supplied." }, 400);
  const lookbackDays = Math.max(1, Math.min(45, Number(body.lookback_days) || 21));
  const maxPosts = Math.max(1, Math.min(20, Number(body.max_posts_per_run) || 8));
  const minDuration = Math.max(30, Number(body.min_duration_seconds) || 60);
  const maxDuration = Math.max(minDuration, Math.min(1800, Number(body.max_duration_seconds) || 900));
  const cutoff = Date.now() - lookbackDays * 24 * 60 * 60 * 1000;
  const admin = createClient(projectUrl, serviceKey, { auth: { persistSession: false, autoRefreshToken: false } });

  try {
    const channelResults = await Promise.all(channels.map(async (handle: string) => {
      try {
        const channelIdentifier = handle.replace(/^@/, "");
        const channelQuery: Record<string, string> = /^UC[A-Za-z0-9_-]{20,}$/.test(channelIdentifier) ? { id: channelIdentifier } : { forHandle: channelIdentifier };
        const resolved = await youtube(youtubeKey, "channels", { part: "snippet,contentDetails", ...channelQuery });
        const channel = resolved.items?.[0];
        if (!channel?.id || !channel.contentDetails?.relatedPlaylists?.uploads) return null;
        return { id: channel.id, name: channel.snippet?.title || handle, uploads: channel.contentDetails.relatedPlaylists.uploads };
      } catch (error) {
        console.warn("Skipping unresolved YouTube channel", handle, error);
        return null;
      }
    }));
    const approved = channelResults.filter(Boolean) as {id:string;name:string;uploads:string;artistId?:string}[];
    for (const channel of approved) {
      channel.name = knownNames[channel.id.toLowerCase()] || channel.name;
      const slug = slugify(channel.name);
      const channelUrl = "https://www.youtube.com/channel/" + channel.id;
      const { data: byChannel, error: channelLookupError } = await admin.from("artists").select("id,name,slug,youtube_url").eq("youtube_url", channelUrl).maybeSingle();
      if (channelLookupError) throw channelLookupError;
      const { data: bySlug, error: slugLookupError } = byChannel
        ? { data: null, error: null }
        : await admin.from("artists").select("id,name,slug,youtube_url").eq("slug", slug).maybeSingle();
      if (slugLookupError) throw slugLookupError;
      const existingArtist = byChannel || bySlug;
      if (existingArtist) {
        if (existingArtist.youtube_url && existingArtist.youtube_url !== channelUrl) {
          console.warn("Skipping channel mapped to a different artist YouTube URL; founder review required", channel.id);
          continue;
        }
        if (!existingArtist.youtube_url) {
          const { error } = await admin.from("artists").update({ youtube_url: channelUrl }).eq("id", existingArtist.id);
          if (error) throw error;
        }
        channel.name = existingArtist.name;
        channel.artistId = existingArtist.id;
      } else {
        const { data: artistRow, error: insertError } = await admin.from("artists").insert({
          name: channel.name, slug, bio: null, youtube_url: channelUrl, is_published: false,
        }).select("id").single();
        if (insertError) throw insertError;
        channel.artistId = artistRow.id;
      }
    }
    const playlistResults = await Promise.all(approved.map(async channel => {
      try {
        const result = await youtube(youtubeKey, "playlistItems", {
          part: "snippet,contentDetails", playlistId: channel.uploads, maxResults: "10",
        });
        return (result.items || []).map((item: any) => ({
          id: item.contentDetails?.videoId,
          channelId: channel.id,
          channelName: channel.name,
          artistId: channel.artistId,
          publishedAt: item.snippet?.publishedAt || item.contentDetails?.videoPublishedAt || "",
        })).filter((item: any) => item.id && Date.parse(item.publishedAt) >= cutoff);
      } catch (error) {
        console.warn("Skipping unavailable YouTube uploads playlist", channel.name, channel.id, error);
        return [];
      }
    }));
    const candidates = playlistResults.flat();
    const uniqueIds = [...new Set(candidates.map((item: any) => item.id))];
    if (!uniqueIds.length) return reply({ success: true, imported: 0, scannedChannels: approved.length, message: "No recent uploads found." });

    const details: any[] = [];
    for (let i = 0; i < uniqueIds.length; i += 50) {
      const batch = uniqueIds.slice(i, i + 50);
      const result = await youtube(youtubeKey, "videos", { part: "snippet,contentDetails,status", id: batch.join(",") });
      details.push(...(result.items || []));
    }
    const candidateById = new Map(candidates.map((item: any) => [item.id, item]));
    const eligible = details.filter(video => {
      const candidate = candidateById.get(video.id);
      if (!candidate || video.status?.privacyStatus !== "public" || video.status?.embeddable === false) return false;
      const published = Date.parse(video.snippet?.publishedAt || candidate.publishedAt);
      if (!Number.isFinite(published) || published < cutoff) return false;
      const duration = durationSeconds(video.contentDetails?.duration || "");
      if (duration < minDuration || duration > maxDuration) return false;
      const title = String(video.snippet?.title || "");
      return !!title && !blocked.test(title);
    }).slice(0, maxPosts);

    if (!eligible.length) return reply({ success: true, imported: 0, scannedChannels: approved.length, message: "No eligible recent music videos found." });
    const ids = eligible.map(video => video.id);
    const { data: existing, error: existingError } = await admin.from("videos").select("youtube_id").in("youtube_id", ids);
    if (existingError) throw existingError;
    const existingIds = new Set((existing || []).map((row: any) => row.youtube_id));
    const rows = eligible.filter(video => !existingIds.has(video.id)).map(video => {
      const candidate = candidateById.get(video.id);
      const thumbs = video.snippet?.thumbnails || {};
      const thumbnail = thumbs.maxres?.url || thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || "";
      return {
        title: String(video.snippet?.title || "").slice(0, 240),
        artist: candidate.channelName,
        artist_id: candidate.artistId,
        youtube_channel_id: candidate.channelId,
        description: String(video.snippet?.description || "").slice(0, 5000),
        video_url: "https://www.youtube.com/watch?v=" + video.id,
        thumbnail_url: thumbnail,
        is_published: false,
        youtube_id: video.id,
        source_platform: "youtube",
        published_at: video.snippet?.publishedAt || candidate.publishedAt,
        download_url: null,
      };
    });
    if (rows.length) {
      const { error: insertError } = await admin.from("videos").insert(rows);
      if (insertError) throw insertError;
    }

    // The Music catalogue uses tracks; keep YouTube releases discoverable there too.
    // These remain external links: never copy the YouTube media or enable downloads.
    const candidateTracks = eligible.map(video => {
      const candidate = candidateById.get(video.id);
      const thumbs = video.snippet?.thumbnails || {};
      const thumbnail = thumbs.maxres?.url || thumbs.high?.url || thumbs.medium?.url || thumbs.default?.url || "";
      const rawTitle = String(video.snippet?.title || "Untitled track").slice(0, 240);
      const normalizedRawTitle = rawTitle.replace(/_/g, " ");
      const priority = /\bofficial\s+(?:music\s+)?audio\b/i.test(normalizedRawTitle)
        ? 0
        : /\bofficial\s+(?:music\s+)?video\b/i.test(normalizedRawTitle)
        ? 1
        : 2;
      return {
        priority,
        track: {
          title: cleanTrackTitle(rawTitle),
          artist: String(candidate?.channelName || video.snippet?.channelTitle || "Unknown artist").slice(0, 160),
          artist_id: candidate?.artistId || null,
          source_url: "https://www.youtube.com/watch?v=" + video.id,
          source_platform: "youtube",
          cover_url: thumbnail,
          genre: "Music",
          duration_seconds: durationSeconds(video.contentDetails?.duration || ""),
          is_published: false,
          rights_status: "external_link",
          download_allowed: false,
          download_branding_status: "not_applicable",
        },
      };
    }).filter(item => !!item.track.title && !!item.track.source_url);

    // Prefer official audio over a matching official music video and prevent
    // duplicate title/artist entries when a channel uploads both versions.
    const preferredByKey = new Map<string, typeof candidateTracks[number]>();
    for (const candidate of candidateTracks) {
      const key = candidate.track.title.trim().toLowerCase() + "|" + candidate.track.artist.trim().toLowerCase();
      const current = preferredByKey.get(key);
      if (!current || candidate.priority < current.priority) preferredByKey.set(key, candidate);
    }
    const trackCandidates = Array.from(preferredByKey.values()).map(item => item.track);

    let importedTracks = 0;
    if (trackCandidates.length) {
      const trackUrls = trackCandidates.map(track => track.source_url);
      const uniqueArtists = [...new Set(trackCandidates.map(track => track.artist))];
      const uniqueTitles = [...new Set(trackCandidates.map(track => track.title))];
      const { data: existingTracks, error: trackLookupError } = await admin
        .from("tracks")
        .select("id,source_url,artist_id")
        .in("source_url", trackUrls);
      if (trackLookupError) throw trackLookupError;
      const existingTrackUrls = new Set((existingTracks || []).map((track: any) => track.source_url));
      for (const existingTrack of existingTracks || []) {
        if (!existingTrack.artist_id) {
          const candidate = trackCandidates.find(track => track.source_url === existingTrack.source_url);
          if (candidate?.artist_id) {
            const { error: linkError } = await admin.from("tracks").update({ artist_id: candidate.artist_id }).eq("id", existingTrack.id).is("artist_id", null);
            if (linkError) throw linkError;
          }
        }
      }
      const newTracks = trackCandidates.filter(track => !existingTrackUrls.has(track.source_url));
      if (newTracks.length) {
        const { error: trackInsertError } = await admin.from("tracks").insert(newTracks);
        if (trackInsertError) throw trackInsertError;
        importedTracks = newTracks.length;
      }
    }

    return reply({
      success: true,
      imported: rows.length,
      importedTracks,
      skippedDuplicates: eligible.length - rows.length,
      scannedChannels: approved.length,
      titles: rows.map(row => row.title),
    });
  } catch (error) {
    console.error("Zambian music sync failed", error);
    return reply({ error: error instanceof Error ? error.message : "Zambian music sync failed." }, 500);
  }
});
