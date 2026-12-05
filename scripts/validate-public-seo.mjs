import { access, readFile } from 'node:fs/promises';
import { resolve, sep } from 'node:path';

const root = resolve(process.cwd());
const dist = resolve(root, 'dist');
const base = new URL('https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/');
const sitemapPath = resolve(dist, 'sitemap.xml');
const robotsPath = resolve(dist, 'robots.txt');

const [sitemap, robots] = await Promise.all([
  readFile(sitemapPath, 'utf8'),
  readFile(robotsPath, 'utf8')
]);

const locations = [...sitemap.matchAll(/<loc>([^<]+)<\/loc>/g)].map(match => match[1].trim());
if (locations.length === 0) throw new Error('Sitemap contains no URLs.');

const unique = new Set(locations);
if (unique.size !== locations.length) throw new Error('Sitemap contains duplicate URLs.');

const requiredRoutes = [
  '', 'services/', 'services/music-production/', 'services/mixing-mastering/',
  'services/artist-promotion/', 'services/software-development/', 'videos/',
  'journal/', 'journal/prepare-for-a-recording-session/', 'journal/from-beat-to-release/'
];
for (const route of requiredRoutes) {
  const expected = new URL(route, base).href;
  if (!unique.has(expected)) throw new Error('Sitemap is missing an important public route: ' + expected);
}

if (!robots.includes('User-agent: *') || !robots.includes('Allow: /')) {
  throw new Error('robots.txt must allow public crawling.');
}
if (!robots.includes('Sitemap: ' + new URL('sitemap.xml', base).href)) {
  throw new Error('robots.txt does not point to the published sitemap.');
}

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
  if (!canonicalTag) throw new Error('Sitemap page has no canonical URL: ' + location);
  if (new URL(canonicalTag[1], base).href !== url.href) {
    throw new Error('Canonical URL does not match sitemap URL: ' + location);
  }
  if (robotsTag && /\bnoindex\b/i.test(robotsTag[1])) {
    throw new Error('Noindex page must not appear in the sitemap: ' + location);
  }
}

console.log('Public SEO validation passed: ' + locations.length + ' sitemap URLs, canonical metadata, page titles, descriptions and crawl rules verified.');
