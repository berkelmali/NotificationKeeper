"""Turns the PNGs of objects.py into assets/art: python tools/art/pack.py <folder>

Needs Pillow. The lock's frames go into one strip, left to right.
"""
import os
import sys

from PIL import Image, ImageChops, ImageDraw

src, out = sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else "assets/art"
os.makedirs(out, exist_ok=True)


def save(image, name, quality=82):
    path = os.path.join(out, name + ".webp")
    image.save(path, quality=quality, alpha_quality=90, method=6)
    print(f"{name}: {image.width}x{image.height}, {os.path.getsize(path) // 1024} KB")


def picture(name):
    return Image.open(os.path.join(src, name + ".png")).convert("RGBA")


frames = [picture(f"lock_{i:02d}").resize((336, 336), Image.LANCZOS) for i in range(12)]
strip = Image.new("RGBA", (336 * len(frames), 336))
for i, frame in enumerate(frames):
    strip.paste(frame, (336 * i, 0))
save(strip, "lock")
for name in ("mail", "box", "archive"):
    save(picture(name), name)

# The bubble's glass: what shone on black becomes white of that opacity.
shine = picture("bubble").convert("L")
big = Image.new("L", (shine.width * 4,) * 2)
ImageDraw.Draw(big).ellipse((4, 4, big.width - 5, big.height - 5), fill=255)
shine = ImageChops.multiply(shine, big.resize(shine.size, Image.LANCZOS))
glass = Image.new("RGBA", shine.size, (255, 255, 255, 0))
glass.putalpha(shine)
save(glass, "bubble")
