import { useEffect, useMemo, useRef, useState } from 'react';
import { slugify } from '../lib/slugify';
import { createClient, type SupabaseClient } from '@supabase/supabase-js';

type Track = { id:string; title:string; artist?:string|null; genre?:string|null; audio_url?:string|null; source_url?:string|null; source_platform?:string|null; rights_status?:string|null; download_allowed?:boolean|null; branded_audio_url?:string|null; download_branding_status?:string|null; cover_url?:string|null; producer_credits?:string[]|null; composer_credits?:string[]|null; featured_artists?:string[]|null; record_label?:string|null; isrc?:string|null };
type Artist = { id:string; name:string; bio?:string|null; image_url?:string|null; youtube_url?:string|null; spotify_url?:string|null };
type Release = { id:string; title:string; release_date?:string|null; cover_url?:string|null; spotify_url?:string|null };
type Video = { id:string; title:string; artist?:string|null; description?:string|null; video_url:string; thumbnail_url?:string|null; download_url?:string|null; source_platform?:string|null };
type Data = { tracks:Track[]; artists:Artist[]; releases:Release[]; videos:Video[] };

const empty:Data = { tracks:[], artists:[], releases:[], videos:[] };
const GUEST_SAVED_KEY = 'hte.savedTracks.guest.v1';
const USER_SAVED_PREFIX = 'hte.savedTracks.user.';
let client:SupabaseClient|null = null;

function supabase() {
  if (client) return client;
  const cfg = (window as Window & { HTE_SUPABASE_CONFIG?:{url:string;publishableKey:string} }).HTE_SUPABASE_CONFIG;
  if (!cfg?.url || !cfg?.publishableKey) throw new Error('The music service is not configured.');
  client = createClient(cfg.url, cfg.publishableKey, { auth:{ persistSession:true, autoRefreshToken:true, detectSessionInUrl:true, flowType:'pkce' } });
  return client;
}

function withTimeout<T>(request:PromiseLike<T>,ms=12000):Promise<T> {
  let timer:number|undefined;
  return Promise.race([
    Promise.resolve(request),
    new Promise<never>((_,reject)=>{
      timer=window.setTimeout(()=>reject(new Error('The catalogue request took too long. Check your connection and retry.')),ms);
    })
  ]).finally(()=>{if(timer!==undefined)window.clearTimeout(timer)});
}

function safeHttps(value?:string|null) {
  try {
    const url = new URL(String(value || ''));
    if (url.protocol !== 'https:' || url.username || url.password) return '';
    return url.href;
  } catch { return ''; }
}

function safeStorageDownload(value?:string|null,allowedBuckets:string[]=['hte-audio','ht storage','hte-video','hte-videos']) {
  const safe = safeHttps(value);
  if (!safe) return '';
  try {
    const cfg = (window as Window & { HTE_SUPABASE_CONFIG?:{url:string} }).HTE_SUPABASE_CONFIG;
    if (!cfg?.url || new URL(safe).origin !== new URL(cfg.url).origin) return '';
    const path = decodeURIComponent(new URL(safe).pathname);
    const match = path.match(/\/storage\/v1\/object\/(?:public|sign|authenticated)\/([^/]+)\/(.+)$/);
    if (!match) return '';
    return allowedBuckets.includes(decodeURIComponent(match[1])) ? safe : '';
  } catch { return ''; }
}

function safeYouTubeChannel(value?:string|null) {
  const safe = safeHttps(value);
  if (!safe) return '';
  try {
    const url = new URL(safe);
    const host = url.hostname.toLowerCase().replace(/^www\./,'');
    const parts = url.pathname.split('/').filter(Boolean);
    return ['youtube.com','m.youtube.com','music.youtube.com'].includes(host) &&
      parts.length > 0 &&
      (parts[0].startsWith('@') || ['channel','c','user'].includes(parts[0].toLowerCase()))
      ? safe : '';
  } catch { return ''; }
}

function safeSpotifyArtist(value?:string|null) {
  const safe = safeHttps(value);
  if (!safe) return '';
  try {
    const url = new URL(safe);
    if (url.hostname.toLowerCase() !== 'open.spotify.com') return '';
    const parts = url.pathname.split('/').filter(Boolean).filter(part=>!/^intl-[a-z]{2}$/i.test(part));
    const index = parts.indexOf('artist');
    const id = parts[index + 1] || '';
    return index >= 0 && /^[A-Za-z0-9]{22}$/.test(id)
      ? 'https://open.spotify.com/artist/' + id : '';
  } catch { return ''; }
}

function spotifyEmbed(value?:string|null) {
  const raw = String(value || '').trim();
  const uriMatch = raw.match(/^spotify:(track|album|playlist|artist|show|episode):([A-Za-z0-9]+)$/i);
  if (uriMatch) return 'https://open.spotify.com/embed/' + uriMatch[1] + '/' + uriMatch[2] + '?theme=0';
  const safe = safeHttps(raw);
  if (!safe) return '';
  try {
    const url = new URL(safe);
    if (url.hostname.replace(/^www\./i,'').toLowerCase() !== 'open.spotify.com') return '';
    const parts = url.pathname.split('/').filter(Boolean).filter(part=>!/^intl-[a-z]{2}$/i.test(part));
    const offset = parts[0] === 'embed' ? 1 : 0;
    const type = parts[offset], id = parts[offset + 1];
    if (!['track','album','playlist','artist','show','episode'].includes(type) || !/^[A-Za-z0-9]+$/.test(id || '')) return '';
    return 'https://open.spotify.com/embed/' + type + '/' + id + '?theme=0';
  } catch { return ''; }
}

const DEFAULT_COVER_BASE = import.meta.env.BASE_URL.endsWith('/') ? import.meta.env.BASE_URL : `${import.meta.env.BASE_URL}/`;
const DEFAULT_COVER = `${DEFAULT_COVER_BASE}images/brand/high-tech-hero.svg`;

function Cover({src,alt}:{src?:string|null;alt:string}) {
  const safe = safeHttps(src);
  const [failed,setFailed] = useState(false);
  const imageSrc = safe && !failed ? safe : DEFAULT_COVER;
  return <div className="cover-art">
    <img src={imageSrc} alt={safe && !failed ? alt : "High-Tech Entertainment promotional artwork used as the default cover"} loading="lazy" decoding="async"
      onError={event => { if (imageSrc !== DEFAULT_COVER) setFailed(true); else event.currentTarget.style.display = "none"; }} />
  </div>;
}

function videoMimeType(value:string) {
  try {
    const extension = new URL(value).pathname.split('.').pop()?.toLowerCase() || '';
    const types:Record<string,string> = { mp4:'video/mp4', m4v:'video/mp4', webm:'video/webm', mov:'video/quicktime' };
    return types[extension] || '';
  } catch { return ''; }
}

function formatMediaTime(seconds:number) {
  if (!Number.isFinite(seconds) || seconds < 0) return "0:00";
  const mins = Math.floor(seconds / 60);
  const secs = Math.floor(seconds % 60).toString().padStart(2,"0");
  return mins + ":" + secs;
}

function AudioPlayer({src,title,downloadUrl,downloadDisabled=false,onPlay,onEnded}:{src:string;title:string;downloadUrl?:string;downloadDisabled?:boolean;onPlay?:()=>void;onEnded?:()=>void}) {
  const audioRef = useRef<HTMLAudioElement>(null);
  const [playing,setPlaying] = useState(false);
  const [current,setCurrent] = useState(0);
  const [duration,setDuration] = useState(0);
  const [metadataLoaded,setMetadataLoaded] = useState(false);
  const [failed,setFailed] = useState(false);
  const togglePlayback = async () => {
    const audio = audioRef.current;
    if (!audio) return;
    if (audio.paused) { try { if (failed) audio.load(); await audio.play(); setFailed(false); } catch { setFailed(true); } }
    else audio.pause();
  };
  const retryPlayback = async () => {
    const audio = audioRef.current;
    if (!audio) return;
    setFailed(false);
    setMetadataLoaded(false);
    setDuration(0);
    audio.load();
    try { await audio.play(); setFailed(false); } catch { setFailed(true); }
  };
  return <div className="hte-audio-player">
    <audio ref={audioRef} src={src} preload="none"
      onLoadedMetadata={event=>{setDuration(event.currentTarget.duration || 0);setMetadataLoaded(true);}}
      onDurationChange={event=>{setDuration(event.currentTarget.duration || 0);setMetadataLoaded(true);}}
      onCanPlay={()=>{setMetadataLoaded(true);setFailed(false);}}
      onTimeUpdate={event=>setCurrent(event.currentTarget.currentTime)}
      onPlay={()=>{setPlaying(true);onPlay?.();}}
      onPause={()=>setPlaying(false)}
      onEnded={()=>{setPlaying(false);setCurrent(0);onEnded?.();}}
      onError={()=>{setPlaying(false);setFailed(true);}} />
    <div className="hte-audio-controls">
      <button type="button" className="hte-player-play" onClick={()=>void togglePlayback()} aria-label={playing ? "Pause " + title : "Play " + title}>{playing ? "Ⅱ" : "▶"}</button>
      <div className="hte-audio-track"><div className="hte-audio-title">{title}</div>
        <input className="hte-player-seek" type="range" min="0" max={Math.max(duration,1)} step="0.1" value={Math.min(current,duration || 0)} disabled={!duration} aria-label={"Seek " + title}
          onChange={event=>{const value=Number(event.currentTarget.value);if(audioRef.current){audioRef.current.currentTime=value;setCurrent(value);}}} />
      </div>
      <span className="hte-player-time" aria-live="polite">{failed ? "Unavailable" : duration > 0 ? formatMediaTime(current) + " / " + formatMediaTime(duration) : metadataLoaded ? "Duration unavailable" : "Tap play to load duration"}</span>
    </div>
    {failed && <div className="hte-player-error" role="alert"><p>This audio could not be loaded. Check your connection and try again.</p><div className="video-error-actions"><button type="button" className="video-retry-button" onClick={()=>void retryPlayback()}>Retry audio ↻</button><a className="text-link" href={src} target="_blank" rel="noopener noreferrer">Open audio file ↗</a></div></div>}
    {downloadUrl ? <a className="hte-player-download" href={downloadUrl}>Download audio <span aria-hidden="true">↓</span></a> : downloadDisabled ? <button type="button" className="hte-player-download" disabled>Download unavailable — rights review</button> : null}
  </div>;
}

function Spotify({url,title}:{url:string;title:string}) {
  const embed = spotifyEmbed(url);
  const safe = safeHttps(url);
  if (!embed) return safe ? <a className="text-link" href={safe} target="_blank" rel="noopener noreferrer">Open on Spotify ↗</a> : <p className="muted small">Spotify link unavailable.</p>;
  const height = embed.includes('/track/') || embed.includes('/episode/') ? 152 : 352;
  const openUrl = safe ? safe.replace('/embed/','/') : embed.replace('/embed/','/');
  return <div className="hte-spotify-shell"><iframe title={'Listen to ' + title + ' on Spotify'} src={embed} width="100%" height={height} loading="lazy" referrerPolicy="strict-origin-when-cross-origin" allow="autoplay; clipboard-write; encrypted-media; fullscreen; picture-in-picture" allowFullScreen /><a className="text-link spotify-open-link" href={openUrl} target="_blank" rel="noopener noreferrer" aria-label={'Open ' + title + ' in Spotify to manage offline downloads'}>Open Spotify for its offline download options ↗</a><p className="spotify-playback-note">Full-track playback and offline downloads are managed by Spotify. Open in Spotify to use its Download option when available; HTE does not download or re-host Spotify streams.</p></div>;
}

function videoPoster(value?:string|null) {
  const safe = safeHttps(value);
  if (!safe) return '';
  try {
    const url = new URL(safe);
    const host = url.hostname.replace(/^www\./,'').toLowerCase();
    let id = '';
    if (host === 'youtu.be') id = url.pathname.split('/').filter(Boolean)[0] || '';
    else if (['youtube.com','m.youtube.com','music.youtube.com','youtube-nocookie.com'].includes(host)) {
      const parts = url.pathname.split('/').filter(Boolean);
      id = url.searchParams.get('v') || (['embed','shorts','live'].includes(parts[0]) ? parts[1] : '');
    }
    return /^[A-Za-z0-9_-]{11}$/.test(id) ? 'https://img.youtube.com/vi/' + id + '/hqdefault.jpg' : safe;
  } catch { return ''; }
}

function VideoPlayer({url,title,poster,logoSrc,watermark=false}:{url:string;title:string;poster?:string|null;logoSrc:string;watermark?:boolean}) {
  const safe = safeHttps(url);
  const embed = videoEmbed(url);
  const safePoster = videoPoster(poster);
  const direct = !!safe && (new URL(safe).pathname.includes('/storage/v1/object/') || /\.(mp4|webm|mov|m4v)$/i.test(new URL(safe).pathname));
  const videoRef = useRef<HTMLVideoElement>(null);
  const [failed,setFailed] = useState(false);
  const [failureReason,setFailureReason] = useState('');
  const [metadataLoaded,setMetadataLoaded] = useState(false);
  const [attempt,setAttempt] = useState(0);
  const [playing,setPlaying] = useState(false);
  const [current,setCurrent] = useState(0);
  const [duration,setDuration] = useState(0);
  const [muted,setMuted] = useState(false);
  const togglePlayback = async () => {
    const video = videoRef.current;
    if (!video) return;
    if (video.paused) { try { await video.play(); setFailed(false); setFailureReason(''); } catch { setFailureReason('The video could not start. Try again or open the original file.'); setFailed(true); } }
    else video.pause();
  };
  const toggleMute = () => { const video=videoRef.current; if(!video)return; video.muted=!video.muted; setMuted(video.muted); };
  const fullscreen = () => { const video=videoRef.current; if(video?.requestFullscreen) void video.requestFullscreen(); };

  if (embed) return <div className="video-player-shell video-embed-shell"><iframe className="video-embed" title={'Watch ' + title} src={embed} loading="lazy" referrerPolicy="strict-origin-when-cross-origin" allow="accelerometer; autoplay; clipboard-write; encrypted-media; gyroscope; picture-in-picture; web-share" allowFullScreen /><a className="text-link" href={safe || url} target="_blank" rel="noopener noreferrer" aria-label={embed.includes('youtube-nocookie.com') ? 'Open ' + title + ' on YouTube' : 'Open ' + title + ' original video'}>{embed.includes('youtube-nocookie.com') ? 'Open on YouTube ↗' : 'Open original video ↗'}</a>{embed.includes('youtube-nocookie.com') && <p className="spotify-playback-note">YouTube manages its own offline Save/Download options where available. HTE does not download or re-host YouTube streams.</p>}</div>;
  if (direct && safe) return <div className="video-player-shell hte-direct-video-shell">
    {failed ? <div className="video-load-error" role="alert">{safePoster && <img className="video-fallback-poster" src={safePoster} alt={title + ' video preview'} loading="lazy" decoding="async" />}<p>{failureReason || "This video could not be played in the embedded player."}</p><div className="video-error-actions"><button type="button" className="video-retry-button" onClick={()=>{setFailed(false);setFailureReason('');setMetadataLoaded(false);setDuration(0);setAttempt(value=>value+1)}}>Retry video ↻</button><a className="text-link" href={safe} target="_blank" rel="noopener noreferrer">Open video directly ↗</a></div></div> : <>
      <video key={attempt} ref={videoRef} className="video-direct" preload="none" playsInline poster={safePoster || undefined}
        onLoadedMetadata={event=>{setDuration(event.currentTarget.duration || 0);setMetadataLoaded(true);}}
        onDurationChange={event=>{setDuration(event.currentTarget.duration || 0);setMetadataLoaded(true);}}
        onTimeUpdate={event=>setCurrent(event.currentTarget.currentTime)}
        onPlay={()=>{setPlaying(true);setFailed(false);setFailureReason('');}} onPause={()=>setPlaying(false)}
        onEnded={()=>{setPlaying(false);setCurrent(0);}}
        onError={event=>{const code=event.currentTarget.error?.code;setPlaying(false);if(code===1){setFailed(false);setMetadataLoaded(false);setDuration(0);return;}setFailureReason(code===4?'This browser cannot decode this video format. Try Chrome or open the original video.':code===2?'The video stream could not be loaded. Check your connection and retry.':'The video could not be decoded by this browser.');setFailed(true);}}
        onCanPlay={()=>{setFailed(false);setFailureReason('');setMetadataLoaded(true);}}>
        <source src={safe} type={videoMimeType(safe) || undefined} />
      </video>
      {watermark && <img className="hte-video-watermark" src={logoSrc} alt="" aria-hidden="true" />}
      <div className="hte-video-controls">
        <button type="button" className="hte-player-play" onClick={()=>void togglePlayback()} aria-label={playing ? "Pause " + title : "Play " + title}>{playing ? "Ⅱ" : "▶"}</button>
        <span className="hte-player-time" aria-live="polite">{metadataLoaded ? formatMediaTime(current) : "Ready"}</span>
        <input className="hte-player-seek" type="range" min="0" max={Math.max(duration,1)} step="0.1" value={Math.min(current,duration || 0)} disabled={!duration} aria-label={"Seek " + title}
          onChange={event=>{const value=Number(event.currentTarget.value);if(videoRef.current){videoRef.current.currentTime=value;setCurrent(value);}}} />
        <span className="hte-player-time">{metadataLoaded ? formatMediaTime(duration) : "Tap play"}</span>
        <button type="button" className="hte-player-utility" onClick={toggleMute} aria-label={muted ? "Unmute video" : "Mute video"}>{muted ? "Unmute" : "Mute"}</button>
        <button type="button" className="hte-player-utility" onClick={fullscreen} aria-label="Enter fullscreen">Full screen</button>
      </div>
      <a className="text-link" href={safe} target="_blank" rel="noopener noreferrer">Open original video ↗</a>
    </>}
  </div>;
  return safe ? <a className="text-link" href={safe} target="_blank" rel="noopener noreferrer">Watch video ↗</a> : <div className="video-load-error"><p>Video link unavailable.</p></div>;
}

function videoEmbed(value?:string|null) {
  const safe = safeHttps(value);
  if (!safe) return '';
  try {
    const url = new URL(safe);
    const host = url.hostname.replace(/^www\./,'').toLowerCase();
    if (host === 'youtu.be') {
      const id = url.pathname.split('/').filter(Boolean)[0] || '';
      return /^[A-Za-z0-9_-]{11}$/.test(id) ? 'https://www.youtube-nocookie.com/embed/' + id + '?rel=0' : '';
    }
    if (['youtube.com','m.youtube.com','music.youtube.com','youtube-nocookie.com'].includes(host)) {
      const parts = url.pathname.split('/').filter(Boolean);
      const id = url.searchParams.get('v') || (['embed','shorts','live'].includes(parts[0]) ? parts[1] : '');
      return /^[A-Za-z0-9_-]{11}$/.test(id || '') ? 'https://www.youtube-nocookie.com/embed/' + id + '?rel=0' : '';
    }
    if (host === 'vimeo.com' || host === 'player.vimeo.com') {
      const parts = url.pathname.split('/').filter(Boolean);
      const id = [...parts].reverse().find(part=>/^\d+$/.test(part)) || '';
      return id ? 'https://player.vimeo.com/video/' + id : '';
    }
  } catch { return ''; }
  return '';
}

const ANALYTICS_VISITOR_KEY = 'hte.analytics.visitor.v1';
const ANALYTICS_SESSION_KEY = 'hte.analytics.session.v1';

function createAnalyticsId() {
  if (typeof crypto === 'undefined' || typeof crypto.getRandomValues !== 'function') {
    throw new Error('Secure browser randomness is unavailable; audience analytics is disabled.');
  }
  if (typeof crypto.randomUUID === 'function') return crypto.randomUUID();
  const bytes = new Uint8Array(16);
  crypto.getRandomValues(bytes);
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  const hex = Array.from(bytes, byte => byte.toString(16).padStart(2, '0')).join('');
  return [
    hex.slice(0, 8),
    hex.slice(8, 12),
    hex.slice(12, 16),
    hex.slice(16, 20),
    hex.slice(20)
  ].join('-');
}

function getAnalyticsIdentity() {
  try {
    let visitorId = localStorage.getItem(ANALYTICS_VISITOR_KEY);
    if (!visitorId || !/^[0-9a-f-]{36}$/i.test(visitorId)) {
      visitorId = createAnalyticsId();
      localStorage.setItem(ANALYTICS_VISITOR_KEY, visitorId);
    }
    let sessionId = sessionStorage.getItem(ANALYTICS_SESSION_KEY);
    if (!sessionId || !/^[0-9a-f-]{36}$/i.test(sessionId)) {
      sessionId = createAnalyticsId();
      sessionStorage.setItem(ANALYTICS_SESSION_KEY, sessionId);
    }
    return { visitorId, sessionId };
  } catch {
    return { visitorId: createAnalyticsId(), sessionId: createAnalyticsId() };
  }
}

async function recordAudienceEvent(db:SupabaseClient,eventType:'page_view'|'track_play',trackId?:string) {
  const identity = getAnalyticsIdentity();
  const { error } = await db.from('hte_audience_events').insert({
    visitor_id: identity.visitorId,
    session_id: identity.sessionId,
    event_type: eventType,
    track_id: trackId || null,
    page_path: window.location.pathname.slice(0,300),
    source: 'website'
  });
  if (error) throw error;
}

function readSavedIds(key = GUEST_SAVED_KEY) {
  try {
    const parsed:unknown = JSON.parse(localStorage.getItem(key) || '[]');
    return Array.isArray(parsed) ? [...new Set(parsed.filter((id):id is string => typeof id === 'string'))] : [];
  } catch { return []; }
}

export default function PublicCatalogue({base='/',logoSrc = base + 'images/brand/hte-universe-official-logo.webp'}:{logoSrc?:string;base?:string}) {
  const [data,setData] = useState<Data>(empty);
  const [loading,setLoading] = useState(true);
  const [errors,setErrors] = useState<string[]>([]);
  const [retry,setRetry] = useState(0);
  const [search,setSearch] = useState('');
  const [genre,setGenre] = useState('');
  const [savedOnly,setSavedOnly] = useState(false);
  const [savedIds,setSavedIds] = useState<string[]>([]);
  const [savedReady,setSavedReady] = useState(false);
  const [userId,setUserId] = useState<string|null>(null);
  const currentUserId = useRef<string|null>(null);
  const [syncNotice,setSyncNotice] = useState('');
  const recordedPlays = useRef(new Set<string>());
  const playHistoryIds = useRef(new Map<string,string>());
  const completedPending = useRef(new Set<string>());

  useEffect(() => {
    setSavedIds(readSavedIds());
    setSavedReady(true);
  },[]);

  useEffect(() => {
    let db:SupabaseClient;
    try { db = supabase(); } catch { return; }
    const pageKey = 'hte.analytics.page.' + window.location.pathname;
    try {
      if (sessionStorage.getItem(pageKey)) return;
      sessionStorage.setItem(pageKey, '1');
    } catch { /* Analytics remains best-effort when browser storage is unavailable. */ }
    void recordAudienceEvent(db,'page_view').catch(() => {
      try { sessionStorage.removeItem(pageKey); } catch { /* Ignore storage failures. */ }
    });
  },[]);

  useEffect(() => {
    if (savedReady) {
      try { localStorage.setItem(userId ? USER_SAVED_PREFIX + userId + '.v1' : GUEST_SAVED_KEY,JSON.stringify(savedIds)); }
      catch { setSyncNotice('This browser could not save favourites locally.'); }
    }
  },[savedIds,savedReady,userId]);

  useEffect(() => {
    let active = true;
    let db:SupabaseClient;
    try { db = supabase(); }
    catch (e) { setErrors(['music service']); setLoading(false); return; }

    const load = async () => {
      setLoading(true);
      setErrors([]);
      const trackRequest = withTimeout(db.from('tracks').select('id,title,artist,genre,audio_url,source_url,source_platform,rights_status,download_allowed,branded_audio_url,download_branding_status,cover_url,producer_credits,composer_credits,featured_artists,record_label,isrc,created_at').eq('is_published',true).order('created_at',{ascending:false}).limit(60),12000)
        .then(result => result.error
          ? withTimeout(db.from('tracks').select('id,title,artist,genre,audio_url,source_url,source_platform,rights_status,download_allowed,branded_audio_url,download_branding_status,cover_url,created_at').eq('is_published',true).order('created_at',{ascending:false}).limit(60),12000)
          : result);
      const requests = await Promise.allSettled([
        trackRequest,
        withTimeout(db.from('artists').select('id,name,bio,image_url,youtube_url,spotify_url,created_at').eq('is_published',true).order('created_at',{ascending:false}).limit(60),12000),
        withTimeout(db.from('releases').select('id,title,release_date,cover_url,spotify_url,created_at').eq('is_published',true).order('created_at',{ascending:false}).limit(60),12000),
        withTimeout(db.from('videos').select('id,title,artist,description,video_url,thumbnail_url,download_url,source_platform,created_at').eq('is_published',true).order('created_at',{ascending:false}).limit(40),12000)
      ]);
      if (!active) return;
      const names = ['tracks','artists','releases','videos'];
      const next:Data = {...empty};
      const failed:string[] = [];
      requests.forEach((result,index) => {
        if (result.status === 'fulfilled' && !result.value.error) {
          (next as any)[names[index]] = result.value.data || [];
        } else {
          failed.push(names[index]);
          console.warn('HTE catalogue section unavailable:', names[index]);
        }
      });
      setData(next);
      setErrors(failed);
      setLoading(false);
    };
    void load();
    return () => { active = false; };
  },[retry]);

  useEffect(() => {
    let active = true;
    let db:SupabaseClient;
    try { db = supabase(); } catch { return; }

    const syncFavorites = async (id:string) => {
      try {
        const userKey = USER_SAVED_PREFIX + id + '.v1';
        const local = [...new Set([...readSavedIds(userKey),...readSavedIds(GUEST_SAVED_KEY)])];
        if (active && currentUserId.current === id) setSavedIds(local);
        const {data:cloud,error} = await db.from('user_favorites').select('track_id').eq('user_id',id);
        if (error) throw error;
        const merged = [...new Set([...(cloud || []).map((row:{track_id:string})=>row.track_id),...local])];
        if (active && currentUserId.current === id) setSavedIds(merged);
        if (local.length) {
          const {error:saveError} = await db.from('user_favorites').upsert(
            local.map(track_id=>({user_id:id,track_id})),
            {onConflict:'user_id,track_id',ignoreDuplicates:true}
          );
          if (saveError) throw saveError;
        }
        if (currentUserId.current === id) {
          try {
            localStorage.setItem(userKey,JSON.stringify(merged));
            localStorage.removeItem(GUEST_SAVED_KEY);
          } catch { /* Cloud favourites remain available even if local storage is disabled. */ }
        }
        if (active && currentUserId.current === id) setSyncNotice('');
      } catch (e) {
        console.warn('HTE favourites could not sync.');
        if (active && currentUserId.current === id) setSyncNotice('Your saved tracks remain on this device. Cloud sync is temporarily unavailable.');
      }
    };

    const {data:{subscription}} = db.auth.onAuthStateChange((_event,session) => {
      const id = session?.user?.id || null;
      currentUserId.current = id;
      if (active) setUserId(id);
      if (id) void syncFavorites(id);
      else if (active) { setSavedIds(readSavedIds(GUEST_SAVED_KEY)); setSyncNotice(''); }
    });
    void db.auth.getSession().then(({data}) => {
      const id = data.session?.user?.id || null;
      currentUserId.current = id;
      if (active) setUserId(id);
      if (id) void syncFavorites(id);
      else if (active) setSavedIds(readSavedIds(GUEST_SAVED_KEY));
    }).catch(() => console.warn('HTE account state could not be refreshed.'));

    return () => { active = false; subscription.unsubscribe(); };
  },[]);

  const genres = useMemo(
    () => [...new Set(data.tracks.map(track=>String(track.genre || 'Music').trim()).filter(Boolean))].sort((a,b)=>a.localeCompare(b)),
    [data.tracks]
  );

  const filteredTracks = useMemo(() => {
    const query = search.trim().toLowerCase();
    return data.tracks.filter(track => {
      const matchesText = !query || [track.title,track.artist,track.genre].some(value=>String(value || '').toLowerCase().includes(query));
      const matchesGenre = !genre || String(track.genre || 'Music').trim() === genre;
      const matchesSaved = !savedOnly || savedIds.includes(track.id);
      return matchesText && matchesGenre && matchesSaved;
    });
  },[data.tracks,search,genre,savedOnly,savedIds]);

  const toggleSaved = (trackId:string) => {
    const alreadySaved = savedIds.includes(trackId);
    setSavedIds(current => alreadySaved ? current.filter(id=>id!==trackId) : [...current,trackId]);
    if (userId) {
      const db = supabase();
      const request = alreadySaved
        ? db.from('user_favorites').delete().eq('user_id',userId).eq('track_id',trackId)
        : db.from('user_favorites').upsert({user_id:userId,track_id:trackId},{onConflict:'user_id,track_id'});
      void request.then(({error}) => {
        if (error) {
          console.warn('HTE favourite change could not be synced.');
          setSyncNotice('A favourite could not sync. It is still saved on this device.');
        } else setSyncNotice('');
      });
    }
  };

  const recordPlay = async (trackId:string) => {
    void recordAudienceEvent(supabase(),'track_play',trackId).catch(() => {
      console.warn('HTE public listening activity could not be recorded.');
    });
    if (!userId) return;
    const playKey = userId + ':' + trackId;
    if (recordedPlays.current.has(playKey)) return;
    recordedPlays.current.add(playKey);
    try {
      const db = supabase();
      const {data,error} = await db.from('listening_history').insert({user_id:userId,track_id:trackId}).select('id').single();
      if (error) throw error;
      if (data?.id) {
        playHistoryIds.current.set(playKey,data.id);
        if (completedPending.current.delete(playKey)) {
          const {error:updateError} = await db.from('listening_history').update({completed:true}).eq('id',data.id).eq('user_id',userId);
          if (updateError) throw updateError;
          recordedPlays.current.delete(playKey);
          playHistoryIds.current.delete(playKey);
        }
      }
    } catch (e) {
      completedPending.current.delete(playKey);
      recordedPlays.current.delete(playKey);
      console.warn('HTE listening activity could not be recorded.');
    }
  };

  const markCompleted = async (trackId:string) => {
    if (!userId) return;
    const playKey = userId + ':' + trackId;
    const historyId = playHistoryIds.current.get(playKey);
    if (!historyId) { completedPending.current.add(playKey); return; }
    try {
      const db = supabase();
      const {error} = await db.from('listening_history').update({completed:true}).eq('id',historyId).eq('user_id',userId);
      if (error) throw error;
      recordedPlays.current.delete(playKey);
      playHistoryIds.current.delete(playKey);
    } catch (e) { console.warn('HTE listening completion could not be recorded.'); }
  };

  const queryError = errors.length > 0;

  return <div className="catalogue">
    {queryError && <div className="catalogue-alert" role="alert"><span>Some catalogue sections could not load: {errors.join(', ')}.</span><button type="button" className="text-link" onClick={()=>setRetry(value=>value+1)}>Retry</button></div>}
    {loading && <p className="muted" role="status">Loading the HTE catalogue…</p>}
    <section className="catalogue-section" id="music">
      <div className="section-heading"><div><span className="eyebrow">THE SOUND</span><h2>Listen to the latest.</h2></div><span className="section-count">{filteredTracks.length} of {data.tracks.length} tracks</span></div>
      <div className="catalogue-tools" role="search" aria-label="Search and filter music">
        <label className="catalogue-search"><span className="sr-only">Search tracks and artists</span><input type="search" value={search} onChange={event=>setSearch(event.target.value)} placeholder="Search tracks or artists…" /></label>
        <label className="catalogue-genre"><span className="sr-only">Filter by genre</span><select value={genre} onChange={event=>setGenre(event.target.value)}><option value="">All genres</option>{genres.map(value=><option value={value} key={value}>{value}</option>)}</select></label>
        <button type="button" className="catalogue-saved-toggle" aria-pressed={savedOnly} onClick={()=>setSavedOnly(value=>!value)}>{savedOnly ? '♥ Showing saved' : '♡ Saved tracks'}</button>
        {(search || genre || savedOnly) && <button type="button" className="catalogue-clear" onClick={()=>{setSearch('');setGenre('');setSavedOnly(false)}}>Clear filters</button>}
      </div>
      {syncNotice && <p className="catalogue-sync-note" role="status">{syncNotice}</p>}
      {filteredTracks.length ? <div className="card-grid">{filteredTracks.map(track=>{
        const platform = String(track.source_platform || 'direct').toLowerCase();
        const source = safeHttps(track.audio_url) || (platform === 'direct' || platform === 'upload' ? safeHttps(track.source_url) : '');
        const externalSource = safeHttps(track.source_url);
        const spotifyUrl = platform === 'spotify' ? externalSource : track.audio_url;
        const spotify = spotifyEmbed(spotifyUrl);
        const isYoutube = platform === 'youtube' && !!externalSource;
        const placeholderTitle = !!spotify && /^spotify track(?:\s+[a-z0-9]{22})?$/i.test(track.title.trim());
        const placeholderArtist = !!spotify && (!track.artist?.trim() || /^(artist details pending|unknown artist|tba|to be announced)$/i.test(track.artist.trim()));
        const isStorageAudio = !!safeStorageDownload(source,['hte-audio','ht storage']);
        const isAudioFile = (platform === 'direct' || platform === 'upload') && !!source && (isStorageAudio || /\.(mp4|mp3|m4a|wav|aac|ogg|flac|opus|webm)$/i.test(new URL(source).pathname));
        const brandedAudio = safeStorageDownload(track.branded_audio_url,['hte-audio','ht storage']);
        const canDownload = platform === 'direct' && !!brandedAudio && track.download_allowed === true && track.rights_status === 'owned_or_licensed' && track.download_branding_status === 'ready';
        const downloadPage = (location.pathname.startsWith('/High-tech-entertainment-/') ? '/High-tech-entertainment-/' : '/') + 'download/?track=' + encodeURIComponent(track.id);
        const downloadUrl = canDownload ? downloadPage : '';
        const saved = savedIds.includes(track.id);
        return <article className="media-card" key={track.id}>
          <Cover src={track.cover_url} alt={track.title + ' artwork'} />
          <div className="card-copy">
            <span className="tag">{track.genre || 'Music'}</span>{!placeholderTitle && <h3><a className="catalogue-item-detail" href={base + 'tracks/' + encodeURIComponent(track.id) + '-' + slugify(track.title,'track') + '/'}>{track.title}</a></h3>}{!placeholderArtist && <p className="muted">{track.artist || 'High-Tech Entertainment'}</p>}
            {(track.producer_credits?.length||track.composer_credits?.length||track.record_label)&&<p className="muted small track-credit-line">{track.producer_credits?.length?'Producer: '+track.producer_credits.join(', '):''}{track.composer_credits?.length?(track.producer_credits?.length?' · ':'')+'Composer: '+track.composer_credits.join(', '):''}{track.record_label?((track.producer_credits?.length||track.composer_credits?.length)?' · ':'')+'Label: '+track.record_label:''}</p>}
            {spotify && (placeholderTitle || placeholderArtist) && <p className="muted small">Track details are shown in the Spotify player.</p>}
            {spotify ? <Spotify url={safeHttps(spotifyUrl) || ''} title={placeholderTitle ? 'this track' : track.title} /> : isYoutube ? <VideoPlayer url={externalSource} title={track.title} logoSrc={logoSrc} /> : isAudioFile ? <AudioPlayer src={source} title={track.title} downloadUrl={downloadUrl} downloadDisabled={isStorageAudio && !canDownload} onPlay={()=>void recordPlay(track.id)} onEnded={()=>void markCompleted(track.id)} /> : platform !== 'direct' && externalSource ? <a className="text-link" href={externalSource} target="_blank" rel="noopener noreferrer">Open original platform ↗</a> : source ? <a className="text-link" href={source} target="_blank" rel="noopener noreferrer">Open audio ↗</a> : <p className="muted small">Audio coming soon.</p>}
            <button type="button" className="catalogue-save-button" aria-pressed={saved} onClick={()=>toggleSaved(track.id)}>{saved ? '♥ Saved' : '♡ Save track'}</button>
          </div>
        </article>;
      })}</div> : !loading && <p className="empty">{data.tracks.length ? 'No tracks match these filters.' : 'New music is on the way. Check back soon.'}</p>}
    </section>
    <section className="catalogue-section" id="artists"><div className="section-heading"><div><span className="eyebrow">THE ROSTER</span><h2>Meet the artists.</h2></div><span className="section-count">{data.artists.length} artists</span></div>
      {data.artists.length ? <div className="card-grid artist-grid">{data.artists.map(artist=>{
        const youtubeLink = safeYouTubeChannel(artist.youtube_url);
        const spotifyLink = safeSpotifyArtist(artist.spotify_url);
        const profileLink = base + 'artists/' + encodeURIComponent(artist.id) + '-' + slugify(artist.name,'artist') + '/';
        return <article className="media-card artist-card" key={artist.id}><Cover src={artist.image_url} alt={artist.name + ' portrait'} /><div className="card-copy"><h3><a className="catalogue-item-detail" href={profileLink}>{artist.name}</a></h3><p className="muted">{artist.bio||'Artist · HTE Universe'}</p><div className="artist-directory-links">{youtubeLink && <a className="text-link" href={youtubeLink} target="_blank" rel="noopener noreferrer">YouTube channel ↗</a>}{spotifyLink && <a className="text-link" href={spotifyLink} target="_blank" rel="noopener noreferrer">Spotify profile ↗</a>}<a className="text-link artist-profile-link" href={profileLink}>View artist profile ↗</a></div></div></article>;
      })}</div>:!loading && <p className="empty">{errors.includes('artists') ? 'Artist profiles could not be loaded. Retry above.' : 'Artist profiles will appear here soon.'}</p>}
    </section>
    <section className="catalogue-section" id="releases"><div className="section-heading"><div><span className="eyebrow">OFFICIAL DROPS</span><h2>Projects & releases.</h2></div><span className="section-count">{data.releases.length} releases</span></div>
      {data.releases.length ? <div className="card-grid release-grid">{data.releases.map(release=><article className="media-card" key={release.id}><Cover src={release.cover_url} alt={release.title + ' cover'} /><div className="card-copy"><h3>{release.title}</h3><p className="muted">{release.release_date||'Official release'}</p>{release.spotify_url&&<Spotify url={release.spotify_url} title={release.title}/>}</div></article>)}</div>:!loading && <p className="empty">{errors.includes('releases') ? 'Official releases could not be loaded. Retry above.' : 'Official releases will appear here soon.'}</p>}
    </section>
    <section className="catalogue-section" id="videos"><div className="section-heading"><div><span className="eyebrow">WATCH & EXPERIENCE</span><h2>Visual releases.</h2></div><span className="section-count">{data.videos.length} videos</span></div>
      {data.videos.length ? <div className="card-grid video-grid">{data.videos.map(video=>{
        // A playback URL is never a download fallback. Only an explicit HTE upload download_url is eligible.
        const downloadableVideo = video.source_platform === 'upload'
          ? safeStorageDownload(video.download_url,['hte-video','hte-videos'])
          : '';
        return <article className="media-card" key={video.id}><VideoPlayer url={video.video_url} title={video.title} poster={video.thumbnail_url} logoSrc={logoSrc} watermark={video.source_platform === 'upload'} />{video.source_platform === 'upload' && (downloadableVideo
          ? <a className="hte-player-download" href={downloadableVideo + (downloadableVideo.includes('?') ? '&' : '?') + 'download'} download>Download original video <span aria-hidden="true">↓</span></a>
          : <button type="button" className="hte-player-download" disabled title="The founder must approve a downloadable HTE video file.">Download pending HTE approval</button>)}<div className="card-copy"><h3 className="video-card-title" title={video.title}><a className="catalogue-item-detail" href={base + 'videos/' + encodeURIComponent(video.id) + '-' + slugify(video.title,'video') + '/'}>{video.title}</a></h3><p className="muted video-card-description">{[video.artist,video.description].filter(Boolean).join(' · ')}</p></div></article>;
      })}</div>:!loading && <p className="empty">{errors.includes('videos') ? 'Official videos could not be loaded. Retry above.' : 'Official videos will appear here soon.'}</p>}
    </section>
  </div>;
}
