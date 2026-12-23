"""Regenerates the Binux images from bubber-original.png.  Run: python3 assets/make_assets.py"""
import os, random
from PIL import Image, ImageDraw, ImageFilter, ImageChops

here = os.path.dirname(os.path.abspath(__file__))
src = Image.open(os.path.join(here, "bubber-original.png")).convert("RGBA")
box = src.split()[-1].getbbox()
bub = src.crop(box)

def square(img, size, pad=0.12):
    inner = int(size * (1 - 2 * pad))
    w, h = img.size
    s = inner / max(w, h)
    im = img.resize((max(1, int(w * s)), max(1, int(h * s))), Image.LANCZOS)
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out.paste(im, ((size - im.width) // 2, (size - im.height) // 2), im)
    return out

for s in (16, 22, 32, 48, 64, 128, 256, 512):
    square(bub, s, 0.06).save(os.path.join(here, f"bubber-{s}.png"))
square(bub, 512, 0.06).save(os.path.join(here, "bubber.png"))

# Wallpaper: dark purple with soft glowing orbs, made to sit under glass panels.
W, H = 3840, 2160
random.seed(7)
base = Image.new("RGB", (W, H), (11, 7, 20))
d = ImageDraw.Draw(base)
for y in range(H):
    t = y / H
    d.line([(0, y), (W, y)], fill=(int(11 + 14 * t), int(7 + 6 * t), int(20 + 34 * t)))
glow = Image.new("RGB", (W, H), (0, 0, 0))
g = ImageDraw.Draw(glow)
orbs = [(0.18, 0.30, 700, (123, 63, 228)), (0.78, 0.22, 560, (167, 112, 255)),
        (0.62, 0.78, 820, (88, 38, 190)), (0.10, 0.85, 480, (140, 80, 240)),
        (0.92, 0.70, 360, (200, 140, 255))]
for fx, fy, r, col in orbs:
    cx, cy = int(fx * W), int(fy * H)
    g.ellipse((cx - r, cy - r, cx + r, cy + r), fill=tuple(int(c * 0.26) for c in col))
glow = glow.filter(ImageFilter.GaussianBlur(300))
img = ImageChops.add(base, glow)
# faint glass discs
disc = Image.new("RGBA", (W, H), (0, 0, 0, 0))
dd = ImageDraw.Draw(disc)
for fx, fy, r in [(0.30, 0.62, 300), (0.70, 0.40, 420), (0.50, 0.15, 160)]:
    cx, cy = int(fx * W), int(fy * H)
    dd.ellipse((cx - r, cy - r, cx + r, cy + r), fill=(255, 255, 255, 10), outline=(200, 160, 255, 40), width=3)
img = Image.alpha_composite(img.convert("RGBA"), disc)
# small Bubber, low-key, bottom right
b = square(bub, 360, 0.0)
b.putalpha(b.split()[-1].point(lambda v: int(v * 0.35)))
img.alpha_composite(b, (W - 520, H - 480))
vig = Image.new("L", (W, H), 0)
ImageDraw.Draw(vig).ellipse((-W * 0.15, -H * 0.2, W * 1.15, H * 1.2), fill=255)
vig = vig.filter(ImageFilter.GaussianBlur(400))
black = Image.new("RGBA", (W, H), (6, 3, 12, 255))
img = Image.composite(img, black, vig)
img = img.convert("RGB")
os.makedirs(os.path.join(here, "wallpaper"), exist_ok=True)
img.save(os.path.join(here, "wallpaper", "3840x2160.jpg"), quality=90)
img.resize((1920, 1080), Image.LANCZOS).save(os.path.join(here, "wallpaper", "1920x1080.jpg"), quality=90)
img.resize((480, 270), Image.LANCZOS).save(os.path.join(here, "wallpaper", "preview.jpg"), quality=85)
# User profile picture: Bubber on a dark purple disc-friendly square
face = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
fd = ImageDraw.Draw(face)
for r in range(128, 0, -1):
    t = r / 128
    c = (int(26 + 40 * (1 - t)), int(14 + 20 * (1 - t)), int(48 + 70 * (1 - t)), 255)
    fd.ellipse((128 - r, 128 - r, 128 + r, 128 + r), fill=c)
fb = square(bub, 256, 0.20)
face.alpha_composite(fb)
face.save(os.path.join(here, "face.png"))
print("done")
