"""Draws the app icon: the day ring with a glowing gap on the ember gradient. Run: python3 scripts/make_icon.py"""
import math
from PIL import Image, ImageDraw, ImageFilter

S = 1024
top, mid, bottom = (0x3B, 0x10, 0x0E), (0x7E, 0x24, 0x15), (0xB8, 0x46, 0x1F)
glow_a, glow_b = (0xFF, 0xB3, 0x6B), (0xFF, 0x7A, 0x45)

def mix(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))

img = Image.new("RGB", (S, S))
px = img.load()
for y in range(S):
    t = y / (S - 1)
    c = mix(top, mid, t * 2) if t < 0.5 else mix(mid, bottom, (t - 0.5) * 2)
    for x in range(S):
        px[x, y] = c

cx = cy = S / 2
r, w = 340, 112
box = [cx - r, cy - r, cx + r, cy + r]

ring = Image.new("RGBA", (S, S), (0, 0, 0, 0))
ImageDraw.Draw(ring).ellipse(box, outline=(255, 255, 255, 46), width=w)
img.paste(ring, (0, 0), ring)

# The gap: an arc from about 7 to 1 o'clock on the 24-hour ring, clockwise from the top.
start, end = -90 + 360 * 0.21, -90 + 360 * 0.52
arc = Image.new("RGBA", (S, S), (0, 0, 0, 0))
d = ImageDraw.Draw(arc)
steps = 90
for i in range(steps):
    a0 = start + (end - start) * i / steps
    a1 = start + (end - start) * (i + 1) / steps + 0.6
    d.arc(box, a0, a1, fill=mix(glow_a, glow_b, i / steps) + (255,), width=w)
for a in (start, end):
    x, y = cx + (r - w / 2) * math.cos(math.radians(a)), cy + (r - w / 2) * math.sin(math.radians(a))
    c = glow_a if a == start else glow_b
    d.ellipse([x - w / 2, y - w / 2, x + w / 2, y + w / 2], fill=c + (255,))
small = arc.resize((S // 4, S // 4)).filter(ImageFilter.GaussianBlur(9)).resize((S, S))
halo = Image.new("RGBA", (S, S), glow_b + (0,))
halo.putalpha(small.getchannel("A").point(lambda v: int(v * 0.55)))
img.paste(halo, (0, 0), halo)
img.paste(arc, (0, 0), arc)

# The dose: a white dot where the gap begins.
x, y = cx + (r - w / 2) * math.cos(math.radians(start)), cy + (r - w / 2) * math.sin(math.radians(start))
ImageDraw.Draw(img).ellipse([x - 34, y - 34, x + 34, y + 34], fill=(255, 255, 255))

img.save("Ferrily/Resources/Assets.xcassets/AppIcon.appiconset/icon.png")
