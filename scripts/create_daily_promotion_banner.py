#!/usr/bin/env python3
"""Render one original HTE artist/producer submission banner with the approved logo."""
from datetime import datetime
from pathlib import Path
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import math

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "output"
OUT.mkdir(exist_ok=True)
logo_path = ROOT / "hte-universe-logo.jpg"
if not logo_path.is_file():
    raise SystemExit(f"Required approved HTE logo is missing: {logo_path}")

W, H = 1080, 1350
today = datetime.now()
day = today.timetuple().tm_yday
output = OUT / f"hte-promotion-banner-{today:%Y-%m-%d}.jpg"
logo = Image.open(logo_path).convert("RGBA")
logo.thumbnail((310, 310), Image.Resampling.LANCZOS)

font_bold = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
font_regular = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
def font(size, bold=True):
    return ImageFont.truetype(font_bold if bold else font_regular, size)

campaigns = [
    ("ARTISTS & PRODUCERS", "YOUR SOUND DESERVES\nTO BE DISCOVERED", "Submit your music or beats for HTE review."),
    ("MUSIC PROMOTION", "PUT YOUR NEXT RELEASE\nIN THE SPOTLIGHT", "Artists: send us your official music link."),
    ("BEAT SPOTLIGHTS", "PRODUCERS, SHOWCASE\nYOUR SOUND", "Submit instrumentals with licensing details."),
    ("HTE UNIVERSE", "MUSIC. BEATS.\nPRODUCTION. BEYOND.", "Connect with HTE about promotion and production."),
    ("ARTIST DISCOVERY", "LET THE WORLD\nHEAR YOUR MUSIC", "Send your release for consideration."),
    ("PRODUCER NETWORK", "MAKE YOUR BEATS\nHEARD", "Share a preview and your official purchase link."),
    ("SUBMISSIONS OPEN", "ARTISTS. BEATMAKERS.\nCREATORS.", "Submit your work for review by HTE Universe."),
]
eyebrow, headline, subline = campaigns[(day - 1) % len(campaigns)]

im = Image.new("RGB", (W, H), (5, 6, 9))
pix = im.load()
for y in range(H):
    lift = int(18 * (1 - y / H))
    for x in range(W):
        edge = int(5 * abs((x / W) - .5))
        pix[x, y] = (7 + lift // 4 + edge, 8 + lift // 5 + edge, 11 + lift // 4 + edge)

glow = Image.new("RGBA", (W, H), (0, 0, 0, 0))
gd = ImageDraw.Draw(glow)
gd.ellipse((190, 120, 890, 820), fill=(190, 139, 48, 38))
glow = glow.filter(ImageFilter.GaussianBlur(125))
im = Image.alpha_composite(im.convert("RGBA"), glow)
d = ImageDraw.Draw(im)

# Orbital rings and fine gold/silver framing.
d.arc((75, 85, 1005, 1015), 205, 335, fill=(197, 164, 90, 175), width=3)
d.arc((115, 125, 965, 975), 25, 155, fill=(191, 195, 199, 100), width=2)
d.line((105, 1035, 975, 1035), fill=(197, 164, 90, 190), width=3)

def centered(txt, y, fnt, fill, spacing=10):
    box = d.multiline_textbbox((0, 0), txt, font=fnt, spacing=spacing, align="center")
    d.multiline_text(((W - (box[2] - box[0])) / 2, y), txt, font=fnt,
                     fill=fill, spacing=spacing, align="center")

# Exact supplied logo: no replacement or generated mark.
centered(eyebrow, 120, font(29), (210, 185, 126, 255))
im.alpha_composite(logo, ((W - logo.width) // 2, 250))
d = ImageDraw.Draw(im)
centered(headline, 700, font(54), (245, 226, 186, 255), spacing=18)
centered(subline, 890, font(27, False), (213, 216, 220, 255))
centered("SUBMIT VIA HTE UNIVERSE", 1080, font(28), (224, 190, 116, 255))
centered("suwilanjisinkamba184-cmd.github.io/High-tech-entertainment-", 1140,
         font(16, False), (175, 180, 187, 255))
centered("ZAMBIA  •  GLOBAL VIBES", 1215, font(18, False), (150, 156, 164, 255))

im.convert("RGB").save(output, "JPEG", quality=94, optimize=True)
if not output.exists() or output.stat().st_size < 30_000:
    raise SystemExit("Banner render failed validation.")
print(f"BANNER={output}")
print(f"BYTES={output.stat().st_size}")
print(f"CAMPAIGN={eyebrow}")
