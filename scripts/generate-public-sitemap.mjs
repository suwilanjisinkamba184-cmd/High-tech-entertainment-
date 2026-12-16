import { readFile, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const root = resolve(process.cwd());
const base = 'https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/';
const sitemapPath = resolve(root, 'sitemap.xml');
const dataPath = resolve(root, 'website/src/data/public-seo.json');
const outputPath = resolve(root, 'dist/sitemap.xml');
const videoOutputPath = resolve(root, 'dist/video-sitemap.xml');
const [source, dataSource] = await Promise.all([readFile(sitemapPath, 'utf8'), readFile(dataPath, 'utf8')]);
const data = JSON.parse(dataSource);
const xmlEscape = value => String(value ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;').replace(/"/g, '&quot;').replace(/'/g, '&apos;');
const slugify = (value, fallback = 'item') => String(value || fallback).normalize('NFKD').replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 70) || fallback;
const validId = value => /^[A-Za-z0-9_-]{1,80}$/.test(String(value || ''));
const safeHttpsUrl = value => {
  try {
    const url = new URL(String(value || ''));
    if (url.protocol !== 'https:' || url.username || url.password) return '';
    for (const key of ['token', 'signature', 'expires', 'X-Amz-Signature', 'X-Amz-Credential']) {
      if ([...url.searchParams.keys()].some(param => param.toLowerCase() === key.toLowerCase())) return '';
    }
    return url.href;
  } catch { return ''; }
};
const youtubeIdFrom = value => {
  try {
    const url = new URL(String(value || ''));
    const host = url.hostname.replace(/^www\./, '').toLowerCase();
    const parts = url.pathname.split('/').filter(Boolean);
    const id = host === 'youtu.be' ? parts[0] : ['youtube.com', 'm.youtube.com', 'music.youtube.com', 'youtube-nocookie.com'].includes(host)
      ? url.searchParams.get('v') || (['embed', 'shorts', 'live'].includes(parts[0]) ? parts[1] : '') : '';
    return /^[A-Za-z0-9_-]{11}$/.test(String(id || '')) ? String(id) : '';
  } catch { return ''; }
};
const validDate = value => {
  const time = Date.parse(String(value || ''));
  return Number.isFinite(time) ? new Date(time).toISOString() : '';
};
const urls = new Map();
const addUrl = (url, lastmod = '') => {
  const previous = urls.get(url);
  if (!previous || (lastmod && lastmod > previous)) urls.set(url, lastmod);
};
for (const match of source.matchAll(/<loc>([^<]+)<\/loc>/g)) addUrl(match[1].trim());
const addRecords = (records, route, titleField, fallback) => {
  for (const item of records || []) {
    if (!validId(item?.id) || !item?.[titleField]) continue;
    const url = base + route + encodeURIComponent(String(item.id)) + '-' + slugify(item[titleField], fallback) + '/';
    addUrl(url, validDate(item.updated_at || item.published_at || item.created_at));
  }
};
const normalizeArtistName = value => String(value || '').toLowerCase().replace(/[^a-z0-9]+/g, ' ').trim();
const creditedNames = value => String(value || '').split(/\s*(?:,|&|\+|\bft\.?|\bfeat\.?|\bfeaturing\b)\s*/i).map(normalizeArtistName).filter(Boolean);
const indexableArtists = (data.artists || []).filter(artist => {
  const name = normalizeArtistName(artist.name);
  const bio = String(artist.bio || '').trim();
  const meaningfulBio = bio.length >= 80 && !/^(?:official )?artist profile on HTE Universe\b/i.test(bio) && !/^discover .+ on HTE Universe\. Explore published music and official updates from High-Tech Entertainment\.?$/i.test(bio);
  const hasTrack = (data.tracks || []).some(track => String(track.artist_id || '') === String(artist.id) || normalizeArtistName(track.artist) === name || creditedNames(track.artist).includes(name));
  const hasVideo = (data.videos || []).some(video => normalizeArtistName(video.artist) === name || creditedNames(video.artist).includes(name));
  return meaningfulBio || hasTrack || hasVideo;
});
addRecords(indexableArtists, 'artists/', 'name', 'artist');
addRecords(data.releases, 'releases/', 'title', 'release');
addRecords(data.tracks, 'tracks/', 'title', 'track');
addRecords(data.videos, 'videos/', 'title', 'video');

const videoByUrl = new Map();
for (const video of data.videos || []) {
  if (!validId(video?.id) || !video?.title) continue;
  const pageUrl = base + 'videos/' + encodeURIComponent(String(video.id)) + '-' + slugify(video.title, 'video') + '/';
  const youtubeId = /^[A-Za-z0-9_-]{11}$/.test(String(video.youtube_id || '')) ? String(video.youtube_id) : youtubeIdFrom(video.video_url);
  const youtube = !!youtubeId;
  const sourceUrl = safeHttpsUrl(video.video_url);
  const directVideo = !youtube && sourceUrl && (/\.(mp4|m4v|webm|mov)(?:$|\?)/i.test(sourceUrl) || /\/storage\/v1\/object\/public\//i.test(sourceUrl));
  const playerUrl = youtube ? 'https://www.youtube.com/embed/' + youtubeId : '';
  const contentUrl = directVideo ? sourceUrl : '';
  const thumbnail = safeHttpsUrl(video.thumbnail_url) || (youtube ? 'https://i.ytimg.com/vi/' + youtubeId + '/hqdefault.jpg' : '');
  if (!thumbnail || (!playerUrl && !contentUrl)) continue;
  const description = String(video.description || ('Watch ' + video.title + (video.artist ? ' by ' + video.artist : '') + ' on HTE Universe.')).replace(/\s+/g, ' ').trim().slice(0, 2048);
  const published = validDate(video.published_at);
  const duration = Number(video.duration_seconds);
  const tags = [video.artist, video.genre].filter(value => typeof value === 'string' && value.trim()).slice(0, 5);
  videoByUrl.set(pageUrl, { thumbnail, title: String(video.title).slice(0, 100), description, playerUrl, contentUrl, published, duration: Number.isInteger(duration) && duration > 0 && duration <= 28800 ? duration : 0, tags });
}

const entries = [...urls.entries()].sort(([a], [b]) => a.localeCompare(b)).map(([url, lastmod]) => {
  const video = videoByUrl.get(url);
  const parts = ['    <loc>' + xmlEscape(url) + '</loc>'];
  if (lastmod) parts.push('    <lastmod>' + xmlEscape(lastmod) + '</lastmod>');
  if (video) {
    const videoParts = [
      '      <video:thumbnail_loc>' + xmlEscape(video.thumbnail) + '</video:thumbnail_loc>',
      '      <video:title>' + xmlEscape(video.title) + '</video:title>',
      '      <video:description>' + xmlEscape(video.description) + '</video:description>'
    ];
    if (video.playerUrl) videoParts.push('      <video:player_loc>' + xmlEscape(video.playerUrl) + '</video:player_loc>');
    if (video.contentUrl) videoParts.push('      <video:content_loc>' + xmlEscape(video.contentUrl) + '</video:content_loc>');
    if (video.published) videoParts.push('      <video:publication_date>' + xmlEscape(video.published) + '</video:publication_date>');
    if (video.duration) videoParts.push('      <video:duration>' + video.duration + '</video:duration>');
    for (const tag of video.tags) videoParts.push('      <video:tag>' + xmlEscape(tag.slice(0, 100)) + '</video:tag>');
    parts.push('    <video:video>\n' + videoParts.join('\n') + '\n    </video:video>');
  }
  return '  <url>\n' + parts.join('\n') + '\n  </url>';
});
const xml = '<?xml version="1.0" encoding="UTF-8"?>\n' +
  '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:video="http://www.google.com/schemas/sitemap-video/1.1">\n' +
  entries.join('\n') + '\n</urlset>\n';
const videoEntries = entries.filter(entry => entry.includes('<video:video>'));
const videoXml = '<?xml version="1.0" encoding="UTF-8"?>\n' +
  '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:video="http://www.google.com/schemas/sitemap-video/1.1">\n' +
  videoEntries.join('\n') + '\n</urlset>\n';
await Promise.all([writeFile(outputPath, xml, 'utf8'), writeFile(videoOutputPath, videoXml, 'utf8')]);
console.log('HTE sitemaps generated: ' + urls.size + ' public URLs and ' + videoEntries.length + ' video URLs.');
