import { readFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
const read = path => readFile(new URL('../' + path, import.meta.url), 'utf8');
const [migration,seo,artistPage,releasePage,home,music,booking,admin,app,trackUpload,videoUpload,videoAdmin,artistLinks,videoLinks,syncArtist,backfill,buffer,voice,promoVideo,banner] = await Promise.all([
  read('supabase/migrations/20261216063702_hte_artist_profile_links_and_video_artist_ids.sql'),
  read('scripts/generate-public-seo-data.mjs'),
  read('website/src/pages/artists/[id]-[slug].astro'),
  read('website/src/pages/releases/[id]-[slug].astro'),
  read('website/src/pages/index.astro'),
  read('website/src/pages/music/index.astro'),
  read('website/src/pages/bookings/index.astro'),
  read('admin/index.html'),
  read('assets/app.js'),
  read('assets/admin-upload.js'),
  read('assets/admin-video.js'),
  read('assets/admin-enhancements.js'),
  read('assets/founder-artist-links.js'),
  read('assets/founder-video-artist-links.js'),
  read('supabase/functions/sync-artist-catalogue/index.ts'),
  read('supabase/functions/backfill-will-scott/index.ts'),
  read('.github/workflows/buffer-social-schedule.yml'),
  read('hte-universe-native/app/src/main/java/com/hightechentertainment/app/HteVoiceAssistantEngine.kt'),
  read('scripts/create_daily_marketing_video.py'),
  read('scripts/create_daily_promotion_banner.py')
]);
const checks = [
  ['artist profile URLs are additive and constrained', migration.includes('youtube_url text') && migration.includes('spotify_url text') && migration.includes('artists_youtube_url_https_check') && migration.includes('artists_spotify_url_https_check')],
  ['videos have a safe nullable artist foreign key', migration.includes('foreign key (artist_id) references public.artists(id)') && migration.includes('on delete set null')],
  ['video artist backfill uses unique published profiles and known aliases', migration.includes("when 'robertozambia' then 'roberto'") && migration.includes('mapped.match_count=1') && migration.includes('where is_published = true')],
  ['ambiguous video names are not forced into a profile', migration.includes('mapped.match_count=1')],
  ['existing YouTube channel IDs backfill only single-channel artists', migration.includes('having count(distinct youtube_channel_id)=1')],
  ['Spotify embed release links are normalized', migration.includes('open[.]spotify[.]com/embed/') && migration.includes('https://open.spotify.com/')],
  ['public SEO data exports artist links and stable video IDs', seo.includes('youtube_url,spotify_url') && seo.includes('id,artist_id,title,artist,video_url')],
  ['artist pages resolve videos by artist ID and display releases', artistPage.includes('String(video.artist_id||\'\')===String(artist.id)') && artistPage.includes('SPOTIFY RELEASES')],
  ['release pages normalize Spotify embed URLs', releasePage.includes("parts[0]==='embed'")],
  ['Astro pages use the configured component alias', home.includes("from '@/components/PublicDiscoveryHighlights'") && music.includes("from '@/components/PublicCatalogue'") && booking.includes("from '@/components/PublicBookingForm'")],
  ['Founder Studio exposes artist and catalogue selectors', admin.includes('data-artist-select') && admin.includes('founder-artist-links.js') && admin.includes('founder-video-artist-links.js')],
  ['new artist records store official profile links', app.includes('youtube_url:youtubeUrl||null') && app.includes('spotify_url:spotifyUrl||null')],
  ['track and video uploads persist artist IDs', trackUpload.includes("artist_id:String(data.get('artist_id')||'').trim()||null") && videoUpload.includes("artist_id:String(d.get('artist_id')||'').trim()||null")],
  ['existing tracks and videos can be manually linked', videoLinks.includes('data-video-artist-id') && videoAdmin.includes("artist_id:String(d.get('artist_id')||'').trim()||null")],
  ['artist catalogue sync stores channel URL and artist ID', syncArtist.includes('youtube_url: youtubeProfileUrl') && syncArtist.includes('artist_id: artist.id')],
  ['Will Scott backfill uses a dedicated shared secret', backfill.includes('BACKFILL_SHARED_SECRET') && backfill.includes('artist_id: artist.id')],
  ['Buffer scheduler uses the daily 18:30 CAT Facebook slot and Facebook metadata', buffer.includes('30 16 * * *') && buffer.includes('18:30') && buffer.includes('metadata: { facebook: { type: post } }')],
  ['Buffer artist links use the stored canonical slug and allowlisted streaming domains', buffer.includes('selected_artist["slug"]') && buffer.includes('allowed_hosts') && buffer.includes('youtube.com') && buffer.includes('spotify.com')],
  ['Buffer weekly promo video is a review artifact and is never auto-posted to YouTube', buffer.includes('Render weekly HTE promo video (Mondays only)') && buffer.includes('Save weekly HTE promo video for approval') && buffer.includes('upload-artifact@v4') && !buffer.includes('create_post(yt_channel') && !buffer.includes('YOUTUBE_CHANNEL')],
  ['weekly promo video uses the new official HTE Universe logo', promoVideo.includes('hte-universe-logo.jpg') && !promoVideo.includes('high-tech-logo.svg') && promoVideo.includes('HTE UNIVERSE')],
  ['daily promotional banners use the approved HTE logo and fail closed when it is missing', banner.includes('hte-universe-logo.jpg') && banner.includes('Required approved HTE logo is missing') && banner.includes('HTE UNIVERSE')],
  ['daily Buffer promotions upload and attach a branded banner instead of text-only fallback', buffer.includes('uploads.buffer.com/uploads') && buffer.includes('assets: [{{ image: {{ id: "{asset}" }} }}]') && buffer.includes('refusing a text-only promotional post')],
  ['Buffer late jobs skip instead of posting late', buffer.includes('more than 10 minutes late') && buffer.includes('timedelta(minutes=10)')],
  ['Buffer manual runs have safe dry-run and publish timing', buffer.includes('GITHUB_EVENT_NAME') && buffer.includes('DRY_RUN')],
  ['microphone permission failure is handled without restoring Compose UI', voice.includes('checkSelfPermission(Manifest.permission.RECORD_AUDIO)')]
];
for (const [label, ok] of checks) {
  console.log((ok ? 'PASS ' : 'FAIL ') + label);
  assert.ok(ok, label);
}
assert.ok(!migration.toLowerCase().includes('create policy'), 'migration must not add RLS policies');
assert.ok(!migration.toLowerCase().includes('enable row level security'), 'migration must not change RLS enablement');
console.log('All artist, Supabase, Founder Studio, Buffer and Android regression contracts passed: ' + checks.length);
