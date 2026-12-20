#!/usr/bin/env python3
"""Assemble the RUNE lab's stills (tests/vfx_rune.gd, VFX_SCENE=rune_matrix) into one sheet: a row per school (labelled
with the spell's game name from rune_names.json, which the lab writes from the grammar's own builder), a column per beat.
The read columns (the foe's eye, 8 m, the caster's camera) carry the glyph's size on that screen from rune_glyph.json (the
lab's GLYPH measure: % of the screen height, bible 10.1 asks 15% of the foe's; and the distance to the rune).

  python3 tools/vfx_rune_matrix.py SHOT_DIR OUT.png [tile_w]
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
BEATS = ["carve", "wait", "trigger", "burst", "aftermath", "foe_wait", "foe_burst", "wait_8m", "caster_wait"]
# (the column's camera: the 3/4 lab view; the foe's eye, 1.6 m high where he stands 1.5 m behind the rune; an eye 8 m
# from the rune, bible 4.5's readability distance; the caster's own magister camera, the rune ~14 m from it)
CAMS = {"foe_wait": ("wait", "foe's eye"), "foe_burst": ("burst", "foe's eye"), "wait_8m": ("wait", "eye at 8 m"),
        "caster_wait": ("wait", "caster's camera")}
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def main() -> None:
    d, out = sys.argv[1], sys.argv[2]
    tw = int(sys.argv[3]) if len(sys.argv) > 3 else 360
    names = json.load(open(os.path.join(d, "rune_names.json")))
    gp = os.path.join(d, "rune_glyph.json")
    glyph = json.load(open(gp)) if os.path.exists(gp) else {}
    first = Image.open(os.path.join(d, f"rune_{SCHOOLS[0]}_{BEATS[0]}.png"))
    th = round(tw * first.height / first.width)
    left, top, gap = 250, 64, 4
    sheet = Image.new("RGB", (left + len(BEATS) * (tw + gap), top + len(SCHOOLS) * (th + gap)), (14, 14, 18))
    dr = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(FONT, 22)
    fb = ImageFont.truetype(BOLD, 22)
    fs = ImageFont.truetype(FONT, max(11, tw // 24))
    for j, b in enumerate(BEATS):
        beat, cam = CAMS.get(b, (b, "3/4 view"))
        x = left + j * (tw + gap) + tw // 2
        dr.text((x, top // 2 - 12), beat, font=fb, fill=(235, 228, 210), anchor="mm")
        dr.text((x, top // 2 + 14), cam, font=f, fill=(170, 165, 150), anchor="mm")
    for i, sc in enumerate(SCHOOLS):
        y = top + i * (th + gap)
        dr.text((12, y + th // 2 - 14), names.get(sc, sc), font=fb, fill=(243, 234, 210), anchor="lm")
        dr.text((12, y + th // 2 + 14), sc, font=f, fill=(170, 165, 150), anchor="lm")
        for j, b in enumerate(BEATS):
            p = os.path.join(d, f"rune_{sc}_{b}.png")
            if os.path.exists(p):
                sheet.paste(Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS), (left + j * (tw + gap), y))
            g = glyph.get(f"rune_{sc}_{b}")
            if g is not None and b in CAMS:
                lab = f"glyph {g['h_pct']:.1f}% of screen h, {g['w_pct']:.1f}% w, {g['dist_m']:.1f} m"
                dr.text((left + j * (tw + gap) + 6, y + th - 6), lab, font=fs, fill=(255, 245, 200), anchor="ld",
                        stroke_width=2, stroke_fill=(0, 0, 0))
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
