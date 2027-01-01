"""Turns the PNGs of objects.py into assets/art: python tools/art/pack.py <folder> [assets/art] [names]

Needs Pillow. The lock's frames go into one strip, left to right.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw

src, out = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "assets/art"
NAMES = sys.argv[3].split(",") if len(sys.argv) > 3 else ["lock", "mail", "box", "archive", "bubble", "bridge"]
os.makedirs(out, exist_ok=True)


def save(image, name, quality=82):
    path = os.path.join(out, name + ".webp")
    image.save(path, quality=quality, alpha_quality=90, method=6)
    print(f"{name}: {image.width}x{image.height}, {os.path.getsize(path) // 1024} KB")


def picture(name):
    return Image.open(os.path.join(src, name + ".png")).convert("RGBA")


if "lock" in NAMES:
    frames = [picture(f"lock_{i:02d}").resize((336, 336), Image.LANCZOS) for i in range(12)]
    strip = Image.new("RGBA", (336 * len(frames), 336))
    for i, frame in enumerate(frames):
        strip.paste(frame, (336 * i, 0))
    save(strip, "lock")
for name in ("mail", "box", "archive"):
    if name in NAMES:
        save(picture(name), name)

if "bubble" in NAMES:
    # The bubble's glass: what shone on black becomes white of that opacity.
    shine = picture("bubble").convert("L")
    big = Image.new("L", (shine.width * 4,) * 2)
    ImageDraw.Draw(big).ellipse((4, 4, big.width - 5, big.height - 5), fill=255)
    shine = ImageChops.multiply(shine, big.resize(shine.size, Image.LANCZOS))
    glass = Image.new("RGBA", shine.size, (255, 255, 255, 0))
    glass.putalpha(shine)
    save(glass, "bubble")

if "bridge" in NAMES:
    # Wider than high: nothing stands above the phones or below them.
    for name in ("bridge", "bridge_lit"):
        whole = picture(name)
        save(whole.crop((0, whole.height // 5, whole.width, whole.height * 4 // 5)), name)
