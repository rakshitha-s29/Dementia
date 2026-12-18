"""Draws the cogne logo into the Android launcher icons, the web icons and
the favicon. Geometry matches lib/shared/widgets/cogne_logo.dart.

Run from the project folder:  python tool/branding/make_icons.py
"""
import math
import os
from PIL import Image, ImageDraw

BG = (250, 247, 242, 255)  # cream, the app background
ARC = (91, 155, 224, 255)
LINK = (123, 135, 132, 255)
NODE = (31, 110, 85, 255)
RING = (127, 214, 176, 255)
CENTRE = (122, 62, 11, 255)
CENTRE_RING = (217, 147, 46, 255)
NODES = [40, 100, 180, 260, 320]
LINKS = [40, 180, 320]


def draw_logo(size, scale=1.0, background=True, rounded=True):
    ss = 4  # draw large, then shrink, for smooth edges
    big = size * ss
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    if background:
        if rounded:
            d.rounded_rectangle([0, 0, big - 1, big - 1], radius=int(big * 0.22), fill=BG)
        else:
            d.rectangle([0, 0, big, big], fill=BG)
    s = big / 100 * scale
    cx = cy = big / 2

    def at(deg):
        r = math.radians(deg)
        return cx + math.cos(r) * 34 * s, cy - math.sin(r) * 34 * s

    box = [cx - 34 * s, cy - 34 * s, cx + 34 * s, cy + 34 * s]
    # PIL angles go clockwise from 3 o'clock: draw from 40 deg to 320 deg the long way.
    d.arc(box, start=40, end=320, fill=ARC, width=max(1, int(4.2 * s)))
    for deg in LINKS:
        d.line([(cx, cy), at(deg)], fill=LINK, width=max(1, int(1.6 * s)))

    def dot(x, y, r, fill, ring, w):
        d.ellipse([x - r, y - r, x + r, y + r], fill=fill, outline=ring, width=max(1, int(w)))

    for deg in NODES:
        x, y = at(deg)
        dot(x, y, 7 * s, NODE, RING, 1.8 * s)
    dot(cx, cy, 10.5 * s, CENTRE, CENTRE_RING, 2 * s)
    return img.resize((size, size), Image.LANCZOS)


def save(img, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save(path)
    print("wrote", path)


if __name__ == "__main__":
    for folder, px in {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}.items():
        save(draw_logo(px), f"android/app/src/main/res/mipmap-{folder}/ic_launcher.png")
    save(draw_logo(192, rounded=False), "web/icons/Icon-192.png")
    save(draw_logo(512, rounded=False), "web/icons/Icon-512.png")
    # Maskable icons keep the mark inside the safe zone (inner 80%).
    save(draw_logo(192, scale=0.78, rounded=False), "web/icons/Icon-maskable-192.png")
    save(draw_logo(512, scale=0.78, rounded=False), "web/icons/Icon-maskable-512.png")
    save(draw_logo(64), "web/favicon.png")
    save(draw_logo(512), "tool/branding/cogne-logo-512.png")
