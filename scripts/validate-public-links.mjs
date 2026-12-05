import { access, readdir, readFile, stat } from 'node:fs/promises';
import { extname, relative, resolve, sep } from 'node:path';

const root = resolve(process.cwd());
const dist = resolve(root, 'dist');
const base = new URL('https://suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-/');

async function walk(directory) {
  const entries = await readdir(directory, { withFileTypes: true });
  const files = [];
  for (const entry of entries) {
    const path = resolve(directory, entry.name);
    if (entry.isDirectory()) files.push(...await walk(path));
    else if (entry.isFile() && extname(entry.name).toLowerCase() === '.html') files.push(path);
  }
  return files;
}

function pageUrlFor(file) {
  const route = relative(dist, file).split(sep).join('/');
  return new URL(route.replace(/(^|\/)index\.html$/i, '$1'), base);
}

function getAttribute(markup, name) {
  const doubleQuoted = markup.match(new RegExp('\\b' + name + '\\s*=\\s*"([^"]*)"', 'i'));
  const singleQuoted = markup.match(new RegExp("\\b" + name + "\\s*=\\s*'([^']*)'", 'i'));
  return doubleQuoted?.[1] ?? singleQuoted?.[1] ?? '';
}

async function resolvePublishedFile(url) {
  if (url.origin !== base.origin) return null;
  if (!url.pathname.startsWith(base.pathname)) {
    throw new Error('Internal link escapes the GitHub Pages base path: ' + url.href);
  }
  const route = decodeURIComponent(url.pathname.slice(base.pathname.length));
  const candidates = route.endsWith('/')
    ? [resolve(dist, route, 'index.html')]
    : [resolve(dist, route), resolve(dist, route, 'index.html'), resolve(dist, route + '.html')];
  for (const candidate of candidates) {
    if (candidate !== dist && !candidate.startsWith(dist + sep)) continue;
    try { await access(candidate); if ((await stat(candidate)).isFile()) return candidate; } catch { /* try the next static route shape */ }
  }
  throw new Error('Broken internal website link or asset: ' + url.href);
}

const pages = await walk(dist);
if (!pages.length) throw new Error('No generated HTML pages found for link validation.');

const pageCache = new Map();
let checkedLinks = 0;
for (const file of pages) {
  const html = await readFile(file, 'utf8');
  const pageUrl = pageUrlFor(file);
  const elements = html.matchAll(/<(a|img|script|link|source|video|iframe|audio)\b[^>]*>/gi);
  for (const match of elements) {
    const tag = match[1].toLowerCase();
    const markup = match[0];
    const attribute = tag === 'a' || tag === 'link' ? 'href' : 'src';
    const value = getAttribute(markup, attribute);
    if (tag === 'img' && !/\balt\s*=/i.test(markup)) {
      throw new Error('Image is missing an alt attribute in ' + relative(dist, file));
    }
    if (!value || /^(?:mailto:|tel:|javascript:|data:|blob:)/i.test(value)) continue;
    const target = new URL(value, pageUrl);
    if (target.origin !== base.origin) continue;
    const targetFile = await resolvePublishedFile(target);
    checkedLinks++;
    if (target.hash) {
      let htmlForTarget = pageCache.get(targetFile);
      if (!htmlForTarget) { htmlForTarget = await readFile(targetFile, 'utf8'); pageCache.set(targetFile, htmlForTarget); }
      const id = decodeURIComponent(target.hash.slice(1));
      const escaped = Array.from(id).map(character => /[.*+?^$()|[\]\\]/.test(character) ? '\\' + character : character).join('');
      if (!new RegExp("\\b(?:id|name)=[\"']" + escaped + "[\"']", 'i').test(htmlForTarget)) {
        throw new Error('Broken in-page anchor #' + id + ' in ' + relative(dist, file));
      }
    }
  }
}

console.log('Public link validation passed: ' + pages.length + ' HTML pages and ' + checkedLinks + ' internal links/assets checked.');
