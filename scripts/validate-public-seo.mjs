import { access, readFile } from 'node:fs/promises';
import { resolve, sep } from 'node:path';

const root = resolve(process.cwd());
const dist = resolve(root, 'dist');
const base = new URL('https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/');
const sitemapPath = resolve(dist, 'sitemap.xml');
const videoSitemapPath = resolve(dist, 'video-sitemap.xml');
const robotsPath = resolve(dist, 'robots.txt');

function metaContent(html, key, attribute = 'property') {
  const tag = html.match(new RegExp('<meta\\b(?=[^>]*\\b' + attribute + '=["\\x27]' + key + '["\\x27])[^>]*>', 'i'))?.[0];
  return tag?.match(/\bcontent=["']([^"']*)["']/i)?.[1]?.trim() || '';
}

const [sitemap, videoSitemap, robots] = await Promise.all([
  readFile(sitemapPath, 'utf8'),
  readFile(videoSitemapPath, 'utf8'),
  readFile(robotsPath, 'utf8')
]);

const locations = [...sitemap.matchAll(/<loc>([^<]+)<\/loc>/g)].map(match => match[1].trim());
if (locations.length === 0) throw new Error('Sitemap contains no URLs.');

const unique = new Set(locations);
if (unique.size !== locations.length) throw new Error('Sitemap contains duplicate URLs.');
if (!sitemap.includes('xmlns:video="http://www.google.com/schemas/sitemap-video/1.1"') || !videoSitemap.includes('xmlns:video="http://www.google.com/schemas/sitemap-video/1.1"')) throw new Error('Sitemap is missing the Google Video namespace.');
const videoBlocks = videoSitemap.split('<video:video>').slice(1).map(block => block.split('</video:video>')[0]);
const videoLocations = videoSitemap.split('<loc>').slice(1).map(part => part.split('</loc>')[0].trim());
if (videoLocations.length !== videoBlocks.length) throw new Error('Every video sitemap URL must include exactly one VideoObject entry.');
if (new Set(videoLocations).size !== videoLocations.length) throw new Error('Video sitemap contains duplicate URLs.');
for (const location of videoLocations) if (!unique.has(location)) throw new Error('Video sitemap URL is missing from the main sitemap: ' + location);
const seoData = JSON.parse(await readFile(resolve(root, 'website/src/data/public-seo.json'), 'utf8'));
if ((seoData.videos || []).length && !videoBlocks.length) throw new Error('Published video catalogue has no video sitemap entries.');
for (const block of videoBlocks) {
  for (const tag of ['<video:thumbnail_loc>', '<video:title>', '<video:description>']) {
    if (!block.includes(tag) || !block.includes('</' + tag.slice(1))) throw new Error('Video sitemap entry is missing ' + tag + '.');
  }
  if (!block.includes('<video:player_loc>https://') && !block.includes('<video:content_loc>https://')) throw new Error('Video sitemap entry has no crawlable player or content URL.');
  if (/token=|signature=|X-Amz-Signature=/i.test(block)) throw new Error('Video sitemap must not publish temporary signed media URLs.');
}

const requiredRoutes = [
  '', 'services/', 'services/music-production/', 'services/mixing-mastering/',
  'services/artist-promotion/', 'services/software-development/', 'videos/',
  'journal/', 'journal/prepare-for-a-recording-session/', 'journal/from-beat-to-release/'
];
for (const route of requiredRoutes) {
  const expected = new URL(route, base).href;
  if (!unique.has(expected)) throw new Error('Sitemap is missing an important public route: ' + expected);
}

if (!robots.includes('User-agent: *') || !robots.includes('Allow: /High-tech-entertainment-/')) {
  throw new Error('robots.txt must explicitly allow the public GitHub Pages project path.');
}
if (!robots.includes('Disallow: /High-tech-entertainment-/admin/') || !robots.includes('Disallow: /High-tech-entertainment-/account/')) {
  throw new Error('robots.txt must scope private-route crawl rules to the HTE project path.');
}
if (!robots.includes('Sitemap: ' + new URL('sitemap.xml', base).href) || !robots.includes('Sitemap: ' + new URL('video-sitemap.xml', base).href)) {
  throw new Error('robots.txt does not point to both published sitemaps.');
}
if (!robots.includes('authoritative crawler policy is served from the account-level host root')) throw new Error('Project-path robots.txt must identify the authoritative account-level host-root policy.');
for (const privatePage of ['admin/index.html', 'account/index.html']) {
  const html = await readFile(resolve(dist, privatePage), 'utf8');
  if (!html.includes('name=\"robots\"') || !html.includes('noindex')) {
    throw new Error('Private route must retain a noindex robots meta tag: ' + privatePage);
  }
}

const seenArtistDescriptions = new Set();
for (const location of locations) {
  const url = new URL(location);
  if (url.origin !== base.origin || !url.pathname.startsWith(base.pathname)) {
    throw new Error('Sitemap URL is outside the official GitHub Pages site: ' + location);
  }
  const route = decodeURIComponent(url.pathname.slice(base.pathname.length));
  if (route.split('/').some(segment => segment === 'admin' || segment === 'account')) {
    throw new Error('Private route must not appear in the sitemap: ' + location);
  }

  let htmlPath = resolve(dist, route || 'index.html');
  if (route.endsWith('/')) htmlPath = resolve(htmlPath, 'index.html');
  if (!htmlPath.startsWith(dist + sep) && htmlPath !== resolve(dist, 'index.html')) {
    throw new Error('Sitemap path escapes the published output: ' + location);
  }
  try {
    await access(htmlPath);
  } catch {
    throw new Error('Sitemap URL has no generated HTML page: ' + location);
  }

  const html = await readFile(htmlPath, 'utf8');
  const title = html.match(/<title[^>]*>([\s\S]*?)<\/title>/i);
  const description = html.match(/<meta\b(?=[^>]*\bname=["']description["'])[^>]*\bcontent=["']([^"']+)["'][^>]*>/i);
  const canonicalTag = html.match(/<link\b(?=[^>]*\brel=["']canonical["'])[^>]*\bhref=["']([^"']+)["'][^>]*>/i);
  const robotsTag = html.match(/<meta\b(?=[^>]*\bname=["']robots["'])[^>]*\bcontent=["']([^"']+)["'][^>]*>/i);

  if (!title || !title[1].trim()) throw new Error('Sitemap page has no title: ' + location);
  if (!description || !description[1].trim()) throw new Error('Sitemap page has no meta description: ' + location);
  const titleText = title?.[1].replace(/&(?:amp|quot|lt|gt|#39|#x27);/gi, 'x').trim() || '';
  const descriptionText = description?.[1].replace(/&(?:amp|quot|lt|gt|#39|#x27);/gi, 'x').trim() || '';
  if (route.startsWith('videos/') && titleText.length > 60) throw new Error('Video page title exceeds 60 characters: ' + location);
  if (route.startsWith('videos/') && descriptionText.length > 160) throw new Error('Video meta description exceeds 160 characters: ' + location);
  if (route.startsWith('releases/') && descriptionText.length > 160) throw new Error('Release meta description exceeds 160 characters: ' + location);
  if (route.startsWith('artists/')) {
    if (seenArtistDescriptions.has(descriptionText)) throw new Error('Artist profile meta descriptions must be unique: ' + location);
    seenArtistDescriptions.add(descriptionText);
  }
  if (route.startsWith('videos/') && route !== 'videos/' && !html.includes('class="video-details"')) throw new Error('Video page is missing its server-rendered details section: ' + location);
  if (route.startsWith('videos/') && route !== 'videos/' && !html.includes('class="related-videos"') && !html.includes('class="video-context"')) throw new Error('Video page is missing related or standalone viewing context: ' + location);
  if (route.startsWith('artists/') && !html.includes('class="artist-overview"')) throw new Error('Artist page is missing its catalogue overview: ' + location);
  if (route.startsWith('tracks/') && !html.includes('class="track-information"')) throw new Error('Track page is missing its server-rendered track information: ' + location);
  if (route.startsWith('tracks/') && !html.includes('class="related-tracks"') && !html.includes('class="track-context"')) throw new Error('Track page is missing related or standalone listening context: ' + location);
  if (!canonicalTag) throw new Error('Sitemap page has no canonical URL: ' + location);
  if (new URL(canonicalTag[1], base).href !== url.href) {
    throw new Error('Canonical URL does not match sitemap URL: ' + location);
  }

  const ogTitle = metaContent(html, 'og:title');
  const ogDescription = metaContent(html, 'og:description');
  const ogUrl = metaContent(html, 'og:url');
  const ogImage = metaContent(html, 'og:image');
  const twitterCard = metaContent(html, 'twitter:card', 'name');
  const twitterTitle = metaContent(html, 'twitter:title', 'name');
  const twitterDescription = metaContent(html, 'twitter:description', 'name');
  const twitterImage = metaContent(html, 'twitter:image', 'name');
  if (!ogTitle || !ogDescription || !ogUrl || !ogImage) {
    throw new Error('Public page is missing Open Graph metadata: ' + location);
  }
  if (new URL(ogUrl, base).href !== url.href) {
    throw new Error('Open Graph URL does not match canonical URL: ' + location);
  }
  if (!/^https:\/\//i.test(ogImage)) {
    throw new Error('Open Graph image must use HTTPS: ' + location);
  }
  if (twitterCard !== 'summary_large_image' || !twitterTitle || !twitterDescription || !twitterImage) {
    throw new Error('Public page is missing Twitter card metadata: ' + location);
  }
  if (twitterTitle !== ogTitle || twitterDescription !== ogDescription || new URL(twitterImage, base).href !== new URL(ogImage, base).href) {
    throw new Error('Twitter card metadata does not match Open Graph metadata: ' + location);
  }
  if (robotsTag && /\bnoindex\b/i.test(robotsTag[1])) {
    throw new Error('Noindex page must not appear in the sitemap: ' + location);
  }
}

// The app-download page is intentionally noindex, but still needs complete social metadata
// when a founder shares the temporary download-status page.
const downloadHtml = await readFile(resolve(dist, 'app-download.html'), 'utf8');
const downloadCanonical = metaContent(downloadHtml, 'og:url');
if (!metaContent(downloadHtml, 'og:title') || !metaContent(downloadHtml, 'og:description') ||
    !downloadCanonical || !metaContent(downloadHtml, 'og:image') ||
    metaContent(downloadHtml, 'twitter:card', 'name') !== 'summary_large_image' ||
    !metaContent(downloadHtml, 'twitter:title', 'name') ||
    !metaContent(downloadHtml, 'twitter:description', 'name') ||
    !metaContent(downloadHtml, 'twitter:image', 'name')) {
  throw new Error('App download status page is missing social preview metadata.');
}
if (!/\bnoindex\b/i.test(metaContent(downloadHtml, 'robots', 'name'))) {
  throw new Error('App download status page must remain noindex.');
}

console.log('Public SEO validation passed: ' + locations.length + ' sitemap URLs, canonical/Open Graph/Twitter metadata, page titles, descriptions and crawl rules verified.');
