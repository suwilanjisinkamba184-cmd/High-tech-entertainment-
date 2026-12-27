#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

# Astro is the single source of truth for the public homepage. Shared account,
# Founder Studio, and legacy Supabase modules are copied alongside it.
mkdir -p website/public/images/brand
OFFICIAL_Hte_LOGO="hte-universe-flutter/assets/brand/hte-universe-official-logo.webp"
test -s "$OFFICIAL_Hte_LOGO" || { echo "The official HTE Universe logo asset is missing." >&2; exit 1; }
cp "$OFFICIAL_Hte_LOGO" website/public/images/brand/hte-universe-official-logo.webp
rm -f website/public/hte-universe-logo.jpg website/public/images/brand/hte-universe-official-logo.jpg website/public/high-tech-logo.svg
cp supabase-config.js website/public/supabase-config.js

# Pre-render published artist, release, track and video detail pages for search and discovery.
node scripts/generate-public-seo-data.mjs

npm --prefix website install --no-audit --no-fund
npm --prefix website run check
npm --prefix website run build

rm -rf dist
mkdir -p dist
cp -R website/dist/. dist/
cp -R assets admin account dist/

# Convert the repository's source AAC into the normalized MP3 served by the website.
test -s assets/booking-confirmation.aac || { echo "Missing source booking-confirmation.aac" >&2; exit 1; }
if ! command -v ffmpeg >/dev/null 2>&1; then
  if command -v sudo >/dev/null 2>&1; then
    sudo apt-get update
    sudo apt-get install -y ffmpeg
  elif [ "$(id -u)" -eq 0 ] && command -v apt-get >/dev/null 2>&1; then
    apt-get update
    apt-get install -y ffmpeg
  else
    echo "ffmpeg is required for the production booking-confirmation sound." >&2
    exit 1
  fi
fi
if command -v ffmpeg >/dev/null 2>&1; then
  SOURCE_AUDIO_DURATION="$(ffprobe -v error -show_entries format=duration -of default=noprint_wrappers=1:nokey=1 assets/booking-confirmation.aac)"
  ffmpeg -y -i assets/booking-confirmation.aac -af "highpass=f=35,lowpass=f=18000,loudnorm=I=-16:TP=-1.5:LRA=11,alimiter=limit=0.891,atrim=duration=${SOURCE_AUDIO_DURATION},asetpts=PTS-STARTPTS" -ar 44100 -ac 2 -codec:a libmp3lame -b:a 192k -write_xing 1 dist/assets/booking-confirmation.mp3
  test -s dist/assets/booking-confirmation.mp3 || { echo "MP3 conversion failed" >&2; exit 1; }
fi
rm -f dist/assets/booking-confirmation.aac
test ! -e dist/assets/booking-confirmation.aac || { echo "Source AAC must not be published" >&2; exit 1; }

cp app-download.html robots.txt sitemap.xml account-deletion.html privacy-policy.html music-spotlight.html dist/
node scripts/generate-public-sitemap.mjs

# Verify the homepage includes visible search controls, year archive filters, and a no-JavaScript video fallback.
grep -Fq 'href={base + "music/"}' website/src/pages/index.astro || { echo "Homepage music destination is missing." >&2; exit 1; }
grep -Fq 'href={base + "videos/"}' website/src/pages/index.astro || { echo "Homepage video destination is missing." >&2; exit 1; }
grep -Fq 'href={base + "services/"}' website/src/pages/index.astro || { echo "Homepage services destination is missing." >&2; exit 1; }
grep -Fq 'href={base + "bookings/"}' website/src/pages/index.astro || { echo "Homepage booking destination is missing." >&2; exit 1; }
grep -Fq 'href={base + "submit-music/"}' website/src/pages/index.astro || { echo "Homepage music submission destination is missing." >&2; exit 1; }
! grep -Fq 'id="public-tracks"' website/src/pages/index.astro || { echo "Music catalogue must stay on its dedicated page." >&2; exit 1; }
! grep -Fq 'id="public-videos"' website/src/pages/index.astro || { echo "Video catalogue must stay on its dedicated page." >&2; exit 1; }
! grep -Fq 'id="booking-form"' website/src/pages/index.astro || { echo "Booking form must stay on its dedicated page." >&2; exit 1; }
test -s assets/catalogue-experience.js || { echo "Catalogue search and archive controller is missing." >&2; exit 1; }
test -s assets/catalogue-experience.css || { echo "Catalogue search and archive styles are missing." >&2; exit 1; }
test -s website/src/pages/submit-music/index.astro || { echo "Artist music submission page is missing." >&2; exit 1; }
test -s assets/music-submission.js || { echo "Artist music submission controller is missing." >&2; exit 1; }
test -s assets/founder-music-submissions.js || { echo "Founder music review controller is missing." >&2; exit 1; }
test -s assets/founder-music-submissions.css || { echo "Founder music review styles are missing." >&2; exit 1; }
test -s assets/founder-command-centre.js || { echo "Founder Command Centre controller is missing." >&2; exit 1; }
test -s assets/founder-command-centre.css || { echo "Founder Command Centre styles are missing." >&2; exit 1; }

# Ensure the public video catalogue retains recent YouTube posts and older HTE uploads with real download links.
grep -Fq "eq('source_platform','upload')" assets/videos.js || { echo "Public video catalogue must include uploaded HTE videos outside the recent-feed window." >&2; exit 1; }
grep -Fq "video-download-original" assets/videos.js || { echo "Public uploaded-video download control is missing." >&2; exit 1; }

for file in terms-of-service.html; do
  if [ ! -s "$file" ]; then
    echo "Required source page is missing: $file" >&2
    exit 1
  fi
  install -D -m 0644 "$file" "dist/$file"
done

node scripts/validate-public-seo.mjs

for file in google31fdb4754075f7bd.html googled2aa97c2eb951371.html; do
  if [ -s "$file" ]; then cp "$file" dist/; fi
done

touch dist/.nojekyll

for file in index.html app-download.html robots.txt sitemap.xml video-sitemap.xml supabase-config.js account-deletion.html privacy-policy.html music-spotlight.html terms-of-service.html admin/index.html account/index.html submit-music/index.html assets/site.css assets/app.js assets/videos.js assets/emil-interaction-polish.css assets/music-submission.js assets/founder-music-submissions.js assets/founder-music-submissions.css assets/founder-command-centre.js assets/founder-command-centre.css images/brand/hte-universe-official-logo.webp; do
  # Original artwork must be present in the actual published output.

  test -s "dist/$file" || { echo "Missing required build output: $file" >&2; exit 1; }
done
for file in business/index.html services/index.html services/music-production/index.html services/mixing-mastering/index.html services/artist-promotion/index.html services/software-development/index.html journal/index.html journal/prepare-for-a-recording-session/index.html journal/from-beat-to-release/index.html videos/index.html submit-music/index.html; do
  test -s "dist/$file" || { echo "Missing published SEO service page: $file" >&2; exit 1; }
done
if [ ! -s dist/assets/booking-confirmation.mp3 ]; then
  echo "Missing production booking-confirmation MP3." >&2
  exit 1
fi
test -s dist/images/brand/high-tech-hero.svg || { echo "Missing published HTE hero artwork." >&2; exit 1; }

# Catch "UI regenerated but nothing changed": the published artifact must
# contain the Astro homepage, not the legacy root HTML.
python - <<'PY'
from pathlib import Path
import re
import xml.etree.ElementTree as ET

root = Path("dist")
homepage = (root / "index.html").read_text(encoding="utf-8")
required_homepage_markers = (
    "Music, business &amp; digital experiences",
    "from Africa to the world.",
    "topbar",
    "hte-universe-official-logo.webp",
    "assets/app.js?v=",
    "One platform.",
    "Music &amp; Artists",
    "Watch videos",
    "View services",
    "Make a booking",
    "Submit music",
    "supabase-config.js",
    "explore/",
    "_astro/",
)
missing_homepage = [marker for marker in required_homepage_markers if marker not in homepage]
if missing_homepage:
    raise SystemExit("Published homepage is missing Astro UI markers: " + ", ".join(missing_homepage))

video_page = (root / "videos" / "index.html").read_text(encoding="utf-8")
if "assets/videos.js?v=" not in video_page:
    raise SystemExit("Dedicated videos page is missing its video catalogue loader.")

ET.parse(root / "sitemap.xml")
ET.parse(root / "video-sitemap.xml")
missing = []
for page in root.rglob("*.html"):
    source = page.read_text(encoding="utf-8")
    for value in re.findall(r'''(?:href|src)=["']([^"'#]+)["']''', source, flags=re.I):
        if re.match(r"^(?:https?:|mailto:|tel:|data:|javascript:|//)", value, flags=re.I):
            continue
        target = value.split("?", 1)[0].split("#", 1)[0]
        if not target:
            continue
        is_root_reference = target.startswith("/")
        if target.startswith("/High-tech-entertainment-/"):
            target = target[len("/High-tech-entertainment-/"):]
            is_root_reference = True
        resolved = (root / target.lstrip("/") if is_root_reference else page.parent / target).resolve()
        if target.startswith("../"):
            resolved = (page.parent / target).resolve()
        try:
            resolved.relative_to(root.resolve())
        except ValueError:
            missing.append(f"{page}: reference escapes build output: {value}")
            continue
        if not resolved.exists() and not (resolved / "index.html").exists():
            missing.append(f"{page}: missing local reference: {value}")

for stylesheet in root.rglob("*.css"):
    source = stylesheet.read_text(encoding="utf-8")
    for value in re.findall(r'''url\(\s*['"]?([^'")]+)['"]?\s*\)''', source, flags=re.I):
        value = value.strip()
        if re.match(r"^(?:https?:|data:|#|//)", value, flags=re.I):
            continue
        target = value.split("?", 1)[0].split("#", 1)[0]
        is_root_reference = target.startswith("/")
        if target.startswith("/High-tech-entertainment-/"):
            target = target[len("/High-tech-entertainment-/"):]
            is_root_reference = True
        resolved = (root / target.lstrip("/") if is_root_reference else stylesheet.parent / target).resolve()
        try:
            resolved.relative_to(root.resolve())
        except ValueError:
            missing.append(f"{stylesheet}: reference escapes build output: {value}")
            continue
        if not resolved.exists():
            missing.append(f"{stylesheet}: missing CSS reference: {value}")

if missing:
    raise SystemExit("\n".join(missing))
print("Astro homepage markers, sitemap XML, local HTML references, and CSS assets are valid.")
PY


# Keep the private Founder Studio's AI workspaces aligned with the approved HTE Universe identity.
grep -Fq 'HTE UNIVERSE / AI PRODUCTION' admin/index.html || { echo "Founder Studio AI Ad Studio branding is stale." >&2; exit 1; }
grep -Fq 'e.g. HTE Universe station promo' admin/index.html || { echo "Founder Studio AI Ad Studio sample title is stale." >&2; exit 1; }
grep -Fq 'HTE UNIVERSE / SOCIAL COMMAND' admin/index.html || { echo "Founder Studio AI Marketing Agent branding is stale." >&2; exit 1; }
grep -Fq 'Prepare a reusable campaign for HTE Universe.' admin/index.html || { echo "Founder Studio campaign copy is stale." >&2; exit 1; }
! grep -Fq 'HIGH-TECH ENTERTAINMENT / AI PRODUCTION' admin/index.html || { echo "Legacy AI Ad Studio brand copy remains." >&2; exit 1; }
! grep -Fq 'HIGH-TECH ENTERTAINMENT / SOCIAL COMMAND' admin/index.html || { echo "Legacy AI Marketing Agent brand copy remains." >&2; exit 1; }

# Validate section anchors and JavaScript syntax in the exact files that will be published.
python - <<'PY'
from html.parser import HTMLParser
from pathlib import Path
from urllib.parse import urlsplit, unquote
import subprocess
import tempfile

root = Path("dist")

class PageAudit(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()
        self.hrefs = []
        self.inline_scripts = []
        self.current_script = None

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if attrs.get("id"):
            self.ids.add(attrs["id"])
        if tag == "a" and attrs.get("href"):
            self.hrefs.append(attrs["href"])
        if tag == "script":
            self.current_script = {
                "src": attrs.get("src"),
                "type": (attrs.get("type") or "").lower(),
                "body": "",
            }

    def handle_data(self, data):
        if self.current_script is not None and not self.current_script["src"]:
            self.current_script["body"] += data

    def handle_endtag(self, tag):
        if tag == "script" and self.current_script is not None:
            item = self.current_script
            if (not item["src"] and item["type"] not in (
                "application/ld+json", "application/json", "application/manifest+json"
            ) and item["body"].strip()):
                self.inline_scripts.append(item["body"])
            self.current_script = None

pages = sorted(root.rglob("*.html"))
audits = {}
for page in pages:
    audit = PageAudit()
    audit.feed(page.read_text(encoding="utf-8"))
    audits[page.resolve()] = audit

broken_anchors = []
for page in pages:
    for href in audits[page.resolve()].hrefs:
        if href.startswith(("https://", "http://", "mailto:", "tel:", "data:", "javascript:", "//")):
            continue
        parts = urlsplit(href)
        if not parts.fragment:
            continue
        raw_path = unquote(parts.path)
        if raw_path.startswith("/High-tech-entertainment-/"):
            target = root / raw_path[len("/High-tech-entertainment-/"):].lstrip("/")
        elif raw_path.startswith("/"):
            target = root / raw_path.lstrip("/")
        elif raw_path:
            target = (page.parent / raw_path).resolve()
        else:
            target = page
        if target.is_dir():
            target = target / "index.html"
        if target.exists() and target.suffix.lower() == ".html":
            target_audit = audits.get(target.resolve())
            if target_audit is None:
                target_audit = PageAudit()
                target_audit.feed(target.read_text(encoding="utf-8"))
            if parts.fragment not in target_audit.ids:
                broken_anchors.append(f"{page}: {href} -> missing #{parts.fragment}")

if broken_anchors:
    raise SystemExit("\n".join(broken_anchors))

syntax_failures = []
for script in sorted((root / "assets").glob("*.js")):
    result = subprocess.run(["node", "--check", str(script)], capture_output=True, text=True)
    if result.returncode:
        syntax_failures.append(f"{script}: {result.stderr or result.stdout}")

with tempfile.TemporaryDirectory(prefix="hte-inline-js-") as tmp:
    counter = 0
    for page in pages:
        for source in audits[page.resolve()].inline_scripts:
            counter += 1
            path = Path(tmp) / f"inline-{counter}.js"
            path.write_text(source, encoding="utf-8")
            result = subprocess.run(["node", "--check", str(path)], capture_output=True, text=True)
            if result.returncode:
                syntax_failures.append(f"{page}: {result.stderr or result.stdout}")

if syntax_failures:
    raise SystemExit("\n".join(syntax_failures))

app_js = (root / "assets/app.js").read_text(encoding="utf-8")
video_js = (root / "assets/videos.js").read_text(encoding="utf-8")
selector = "$$('[data-start-form],#contact-form,#booking-form,#feedback-form')"
if selector not in app_js:
    raise SystemExit("Shared form initialization must use querySelectorAll.")
if "$('[data-start-form],#contact-form,#booking-form,#feedback-form')" in app_js.replace(selector, ""):
    raise SystemExit("Shared form initialization contains the fatal single-element selector.")
if "function withTimeout(promise,ms,message)" not in app_js:
    raise SystemExit("Shared Supabase operations must have bounded timeouts.")
if "The music catalogue is taking too long to respond" not in app_js:
    raise SystemExit("Public music catalogue timeout fallback is missing.")
if "HTE video catalogue request timed out after 12 seconds" not in video_js:
    raise SystemExit("Public video catalogue timeout fallback is missing.")

print(f"Verified {len(pages)} HTML pages, internal anchor targets, external asset JS, inline JS, and catalogue timeout fallbacks.")
PY

# Keep the member profile and Founder Studio available in the published artifact.
for route in account admin; do
  test -s "dist/$route/index.html" || { echo "Missing published route: $route/" >&2; exit 1; }
done
grep -Eq 'href="[^"]*account/"' dist/index.html || { echo "Homepage is missing the account navigation link." >&2; exit 1; }
grep -Eq 'href="[^"]*admin/"' dist/index.html || { echo "Homepage is missing the Founder Studio navigation link." >&2; exit 1; }

# Check every generated HTML page for broken local links/assets and missing image alt attributes.
node scripts/validate-public-links.mjs

echo "Astro + React website build output prepared in dist/"