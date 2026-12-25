#!/usr/bin/env python3
"""App Store screenshots: a caption over each screen, 1320x2868 (the 6.9-inch iPhone slot).

  python3 tools/appstore/frames.py SCREENS_DIR OUT_DIR [lang]

SCREENS_DIR holds the pictures the iOS workflow takes (branch screens, design/screens).
"""
import json, sys
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

W, H = 1320, 2868
LATIN = ["/usr/share/fonts/opentype/inter/InterDisplay-Bold.otf", "/usr/share/fonts/opentype/inter/Inter-Bold.otf",
         "/usr/share/fonts/truetype/inter/Inter-Bold.ttf", "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"]
CJK = "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc"
CJK_INDEX = {"ja": 0, "ko": 1, "zh-Hans": 2, "zh-Hant": 3}
LANG = "en"


def load_font(size):
    if LANG in CJK_INDEX:
        return ImageFont.truetype(CJK, size, index=CJK_INDEX[LANG])
    for path in LATIN:
        if Path(path).exists():
            return ImageFont.truetype(path, size)
    raise SystemExit("No caption font found")
TOP, BOTTOM = (58, 14, 8), (178, 62, 30)  # the app's ember gradient

SHOTS = [
    ("01-today-light.png", "one"), ("14-widget-help-light.png", "lock"), ("03-doctor-light.png", "five"),
    ("02-course-b-light.png", "four"), ("02-course-light.png", "three"), ("16-schedule-light.png", "seven"),
    ("12-check-in-light.png", "two"),
]
CAPTIONS = {"en": {
    "lock": "The countdown,\nright on your Lock Screen",
    "one": "Took your iron?\nSee when your coffee gap ends",
    "two": "Ten seconds a week:\nhow you felt",
    "seven": "Every day, every other day\nor chosen days",
    "three": "Every dose\non one calendar",
    "four": "Ferritin and hemoglobin\nover time",
    "five": "A summary ready\nfor your doctor",
    "six": "Your gaps, set the way\nyou were told",
}}


def background():
    col = Image.new("RGB", (1, H))
    for y in range(H):
        t = y / (H - 1)
        col.putpixel((0, y), tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return col.resize((W, H))


def fit(draw, text, width, size=104):
    while size > 56:
        font = load_font(size)
        if max(draw.textlength(line, font=font) for line in text.split("\n")) <= width:
            return font
        size -= 4
    return load_font(size)


def frame(screen, caption):
    out = background()
    draw = ImageDraw.Draw(out)
    font = fit(draw, caption, W - 160)
    draw.multiline_text((W // 2, 300), caption, font=font, fill="white", anchor="mm", align="center", spacing=24)
    shot = Image.open(screen).convert("RGB")
    if "-b-" in Path(screen).name:
        # A scrolled screen: the status bar lies over the content, so start below it.
        paper = shot.getpixel((8, shot.height // 2))
        cut = shot.crop((0, 340, shot.width, shot.height))
        shot = Image.new("RGB", shot.size, paper)
        shot.paste(cut, (0, 60))
    sw = 1060
    shot = shot.resize((sw, round(shot.height * sw / shot.width)), Image.LANCZOS)
    x, y, r = (W - sw) // 2, 560, 96
    visible = shot.crop((0, 0, sw, H - y + r))  # runs off the bottom edge, like a phone held up
    mask = Image.new("L", visible.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, sw, visible.height + r), r, fill=255)
    shadow = Image.new("RGBA", out.size, (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle((x - 6, y + 14, x + sw + 6, H + r), r, fill=(0, 0, 0, 110))
    out = Image.alpha_composite(out.convert("RGBA"), shadow.filter(ImageFilter.GaussianBlur(30))).convert("RGB")
    ImageDraw.Draw(out).rounded_rectangle((x - 10, y - 10, x + sw + 10, H + r), r + 10, fill=(30, 8, 5))
    out.paste(visible, (x, y), mask)
    return out


def main():
    src, dst = Path(sys.argv[1]), Path(sys.argv[2])
    global LANG
    lang = LANG = sys.argv[3] if len(sys.argv) > 3 else "en"
    extra = Path(__file__).parent / "data" / "captions.json"
    captions = dict(CAPTIONS)
    if extra.exists():
        captions.update(json.loads(extra.read_text()))
    folder = src / lang if lang != "en" and (src / lang).is_dir() else src
    dst.mkdir(parents=True, exist_ok=True)
    for i, (name, key) in enumerate(SHOTS, 1):
        if not (folder / name).exists():
            print("missing", folder / name)
            continue
        frame(folder / name, captions[lang][key]).save(dst / f"{i:02d}.png")
    print("wrote", len(list(dst.glob("*.png"))), "to", dst)


if __name__ == "__main__":
    main()
