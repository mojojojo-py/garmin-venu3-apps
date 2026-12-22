"""Generate Connect IQ bitmap fonts (BMFont text format + PNG atlas) from Barlow Condensed.

Glyphs are white on transparent, so the watch tints them with the current draw colour.
Writes watchface/resources/fonts/<name>.fnt + <name>.png and fonts.xml.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "watchface" / "resources" / "fonts"
OUT.mkdir(parents=True, exist_ok=True)
BOLD = str(ROOT / "fonts" / "barlow-condensed.bold-italic.ttf")

CHARS = " 0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZ.,:/%-'°+·"

# name: (font file, pixel size, extra tracking in px)
FONTS = {
    "value": (BOLD, 46, 1),    # data values in the right column
    "label": (BOLD, 19, 3),    # small spaced-out labels
    "date": (BOLD, 30, 2),     # date line and bottom figures
}


def build(name, path, size, tracking):
    font = ImageFont.truetype(path, size)
    ascent, descent = font.getmetrics()
    line_h = ascent + descent
    glyphs = []
    for ch in CHARS:
        adv = round(font.getlength(ch)) + tracking
        if ch == " ":
            glyphs.append((ch, None, 0, 0, adv))
            continue
        pad = size
        img = Image.new("L", (adv + pad * 2, line_h + pad * 2), 0)
        ImageDraw.Draw(img).text((pad, pad), ch, font=font, fill=255)
        box = img.getbbox()
        if box is None:
            glyphs.append((ch, None, 0, 0, adv))
            continue
        crop = img.crop(box)
        glyphs.append((ch, crop, box[0] - pad, box[1] - pad, adv))

    # simple row packing into a 512-wide atlas
    W, x, y, row_h, spots = 512, 1, 1, 0, []
    for ch, im, *_ in glyphs:
        if im is None:
            spots.append((0, 0))
            continue
        if x + im.width + 1 > W:
            x, y, row_h = 1, y + row_h + 1, 0
        spots.append((x, y))
        x += im.width + 1
        row_h = max(row_h, im.height)
    H = 1
    while H < y + row_h + 1:
        H *= 2
    atlas = Image.new("RGBA", (W, H), (255, 255, 255, 0))
    lines = [
        f'info face="Barlow Condensed" size={size} bold=1 italic=1 charset="" unicode=1 stretchH=100 smooth=1 aa=1 padding=0,0,0,0 spacing=1,1',
        f"common lineHeight={line_h} base={ascent} scaleW={W} scaleH={H} pages=1 packed=0",
        f'page id=0 file="{name}.png"',
        f"chars count={len(glyphs)}",
    ]
    for (ch, im, xo, yo, adv), (px, py) in zip(glyphs, spots):
        w = h = 0
        if im is not None:
            white = Image.new("RGBA", im.size, (255, 255, 255, 0))
            white.putalpha(im)
            atlas.paste(white, (px, py))
            w, h = im.size
        lines.append(f"char id={ord(ch)} x={px} y={py} width={w} height={h} xoffset={xo} yoffset={yo} xadvance={adv} page=0 chnl=15")
    atlas.save(OUT / f"{name}.png")
    (OUT / f"{name}.fnt").write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"{name}: size {size}, line {line_h}, atlas {W}x{H}")


def main():
    for name, (path, size, tracking) in FONTS.items():
        build(name, path, size, tracking)
    xml = ["<fonts>"]
    for name in FONTS:
        xml.append(f'    <font id="{name.capitalize()}Font" filename="{name}.fnt" antialias="true"/>')
    xml.append("</fonts>")
    (OUT / "fonts.xml").write_text("\n".join(xml) + "\n", encoding="utf-8")


if __name__ == "__main__":
    main()
