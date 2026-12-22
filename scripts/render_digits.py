"""Render the big time digits for the watch face as PNG bitmaps.

Hours: Barlow Condensed (italic), ice-blue to champagne gradient.
Minutes: same glyphs with a graphite fill and a fine steel edge.
Always-on: thin grey outline of the glyphs.
All digits share one cell width so the time does not jump as digits change.
Barlow Condensed is under the SIL Open Font License (see fonts/OFL.txt).

Usage: python scripts/render_digits.py [font.ttf] [--preview NAME]
  --preview NAME writes only watchface/NAME.png, leaving the bitmaps untouched.
"""
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "watchface" / "resources" / "drawables" / "digits"
OUT.mkdir(parents=True, exist_ok=True)

FONT = str(ROOT / "fonts" / "barlow-condensed.extrabold-italic.ttf")
RENDER = 260          # font size used for rendering (downscaled afterwards)
TARGET_H = 142        # final cell height in pixels on a 454 px screen
SHEAR = 0.0           # extra slant; the font is already italic
HOUR_GRAD = ((132, 216, 255), (244, 226, 169))    # ice blue -> champagne
MIN_GRAD = ((76, 84, 96), (20, 24, 31))           # slate -> near black
MIN_EDGE = (194, 204, 214)                         # fine inner steel edge
AOD = (130, 130, 130)
AOD_STROKE = 3


def glyph_masks():
    font = ImageFont.truetype(FONT, RENDER)
    if "bahnschrift" in FONT.lower():
        font.set_variation_by_name("Bold Condensed")
    masks = {}
    for d in "0123456789":
        img = Image.new("L", (RENDER * 2, RENDER * 2), 0)
        ImageDraw.Draw(img).text((RENDER // 2, RENDER // 4), d, font=font, fill=255)
        w, h = img.size
        # shear to the right (italic): x' = x + SHEAR * (h - y)
        img = img.transform((w, h), Image.AFFINE, (1, SHEAR, -SHEAR * h, 0, 1, 0), resample=Image.BICUBIC)
        masks[d] = img
    # common bounding box over all digits so every cell has the same size and baseline
    box = None
    for m in masks.values():
        b = m.getbbox()
        box = b if box is None else (min(box[0], b[0]), min(box[1], b[1]), max(box[2], b[2]), max(box[3], b[3]))
    pad = 8
    box = (box[0] - pad, box[1] - pad, box[2] + pad, box[3] + pad)
    return {d: m.crop(box) for d, m in masks.items()}


def gradient(size, colors):
    top, bottom = colors
    w, h = size
    g = Image.new("RGB", size)
    px = g.load()
    for y in range(h):
        t = y / max(1, h - 1)
        c = tuple(round(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    return g


def outline(mask, width):
    grown = mask.copy()
    for _ in range(width):
        grown = grown.filter(__import__("PIL.ImageFilter", fromlist=["MaxFilter"]).MaxFilter(3))
    shrunk = mask.copy()
    for _ in range(width):
        shrunk = shrunk.filter(__import__("PIL.ImageFilter", fromlist=["MinFilter"]).MinFilter(3))
    return ImageChops.subtract(mask, shrunk)


def finish(rgb, alpha, scale):
    img = Image.merge("RGBA", (*rgb.split(), alpha))
    w, h = img.size
    return img.resize((round(w * scale), round(h * scale)), Image.LANCZOS)


def main():
    global FONT
    args = sys.argv[1:]
    preview = None
    if "--preview" in args:
        i = args.index("--preview")
        preview = args[i + 1]
        del args[i:i + 2]
    if args:
        FONT = args[0]

    masks = glyph_masks()
    sample = next(iter(masks.values()))
    scale = TARGET_H / sample.size[1]
    hgrad = gradient(sample.size, HOUR_GRAD)
    mgrad = gradient(sample.size, MIN_GRAD)
    hours, mins = {}, {}
    for d, m in masks.items():
        ring = outline(m, AOD_STROKE)
        hours[d] = finish(hgrad, m, scale)
        minute_rgb = Image.composite(Image.new("RGB", m.size, MIN_EDGE), mgrad, ring)
        mins[d] = finish(minute_rgb, m, scale)
        if preview is None:
            hours[d].save(OUT / f"h{d}.png")
            mins[d].save(OUT / f"m{d}.png")
            finish(Image.new("RGB", m.size, AOD), ring, scale).save(OUT / f"a{d}.png")
    w, h = hours["0"].size
    print(f"{Path(FONT).name}: cell {w}x{h}, scale {scale:.3f}")

    # preview sheet: 08 over 36, stacked as on the watch
    step = w - 14
    sheet = Image.new("RGBA", (step + w, h * 2 + 6), (0, 0, 0, 255))
    for i, d in enumerate("08"):
        sheet.alpha_composite(hours[d], (i * step, 0))
    for i, d in enumerate("36"):
        sheet.alpha_composite(mins[d], (i * step, h + 6))
    sheet.save(ROOT / "watchface" / f"{preview or 'digits_preview'}.png")


if __name__ == "__main__":
    main()
