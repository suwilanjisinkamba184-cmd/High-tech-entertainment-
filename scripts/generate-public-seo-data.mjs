import { readFile, writeFile } from 'node:fs/promises';
import { resolve } from 'node:path';

const root = resolve(process.cwd());
const configPath = resolve(root, 'supabase-config.js');
const outputPath = resolve(root, 'website/src/data/public-seo.json');
const source = await readFile(configPath, 'utf8');
const url = source.match(/url:\s*['"]([^'"]+)['"]/)?.[1];
const key = source.match(/publishableKey:\s*['"]([^'"]+)['"]/)?.[1];

async function fetchPublic(table, select, filters = {}) {
  if (!url || !key) throw new Error('HTE public SEO generation requires the configured Supabase URL and publishable key.');
  const pageSize = 100;
  const maxRows = 10000;
  const allRows = [];
  try {
    for (let offset = 0; offset < maxRows; offset += pageSize) {
      const endpoint = new URL('/rest/v1/' + table, url);
      endpoint.search = new URLSearchParams({
        select,
        order: 'created_at.desc',
        limit: String(pageSize),
        offset: String(offset),
        is_published: 'eq.true',
        ...filters
      }).toString();
      const response = await fetch(endpoint, {
        headers: { apikey: key, Authorization: 'Bearer ' + key, Accept: 'application/json' },
        signal: AbortSignal.timeout(12000)
      });
      if (!response.ok) {
        throw new Error(`Supabase returned HTTP ${response.status} at offset ${offset}.`);
      }
      const rows = await response.json();
      if (!Array.isArray(rows)) throw new Error(`Supabase returned an invalid response at offset ${offset}.`);
      if (rows.length === 0) break;
      allRows.push(...rows.filter(row => row && row.id != null));
      if (rows.length < pageSize) break;
      if (offset + pageSize >= maxRows) {
        throw new Error(`The ${maxRows}-row safety limit was reached; refusing to publish a truncated dataset.`);
      }
    }
  } catch (error) {
    throw new Error(`HTE SEO data: unable to fetch the complete published ${table} dataset: ${error.message}`, { cause: error });
  }
  return allRows.map(row => {
    const clean = {};
    for (const field of ['id','artist_id','name','title','bio','image_url','cover_url','release_date','spotify_url','artist','genre','source_url','source_platform','audio_url','release_id','duration_seconds','video_url','youtube_id','thumbnail_url','description','published_at','created_at','producer_credits','composer_credits','featured_artists','record_label','isrc']) {
      if (typeof row[field] === 'string' || typeof row[field] === 'number') clean[field] = row[field];
    }
    clean.id = String(row.id);
    return clean;
  });
}

async function fetchPublicWithOptionalFields(table, preferredSelect, legacySelect, filters = {}) {
  try {
    return await fetchPublic(table, preferredSelect, filters);
  } catch (error) {
    if (!String(error?.message || '').includes('HTTP 400')) throw error;
    console.warn('HTE SEO data: optional contributor fields are not available yet; using the compatible catalogue schema.');
    return await fetchPublic(table, legacySelect, filters);
  }
}

const data = {
  artists: await fetchPublic('artists', 'id,name,bio,image_url,youtube_url,spotify_url,created_at'),
  releases: await fetchPublic('releases', 'id,title,release_date,cover_url,spotify_url,created_at'),
  tracks: await fetchPublicWithOptionalFields(
    'tracks',
    'id,title,artist_id,artist,genre,cover_url,source_url,source_platform,audio_url,release_id,duration_seconds,producer_credits,composer_credits,featured_artists,record_label,isrc,created_at',
    'id,title,artist_id,artist,genre,cover_url,source_url,source_platform,audio_url,release_id,duration_seconds,created_at'
  ),
  videos: await fetchPublic('videos', 'id,artist_id,title,artist,video_url,source_platform,youtube_id,thumbnail_url,description,published_at,created_at')
};

// The founder profile and public catalogue are expected production content.
// Guard against refusing to publish empty catalogue/profile routes when the public API
// is unavailable or a query/schema regression has removed those records.
const normalizeArtistName = value => String(value || '').normalize('NFD')
  .replace(/[\u0300-\u036f]/g, '').toLowerCase().replace(/\s+/g, ' ').trim();
const founderArtistId = '08003652-dd97-4346-bd62-342da0e4b940';
let founderProfile = data.artists.find(artist =>
  artist.id === founderArtistId || normalizeArtistName(artist.name) === 'l junior zm'
);
if (!founderProfile) {
  const exactFounderRows = await fetchPublic(
    'artists',
    'id,name,bio,image_url,created_at',
    { id: 'eq.' + founderArtistId }
  );
  founderProfile = exactFounderRows[0];
  if (founderProfile) data.artists.push(founderProfile);
}
if (!url || !key) {
  throw new Error('HTE public SEO generation requires the configured Supabase URL and publishable key.');
}
if (!data.artists.length || !data.tracks.length) {
  throw new Error(`HTE public SEO generation returned incomplete catalogue data: ${data.artists.length} artists and ${data.tracks.length} tracks. Refusing to publish empty catalogue/profile routes.`);
}
if (!founderProfile) {
  throw new Error('The published L Junior ZM artist profile was not returned by Supabase. Check its publication status and public SELECT policy before deploying.');
}
await writeFile(outputPath, JSON.stringify(data, null, 2) + '\n', 'utf8');
console.log(`HTE SEO data prepared: ${data.artists.length} published artists, ${data.releases.length} published releases, ${data.tracks.length} published tracks and ${data.videos.length} published videos. Founder profile: ${founderProfile.id}.`);
