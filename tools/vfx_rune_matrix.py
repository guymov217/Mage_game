#!/usr/bin/env python3
"""Assemble the RUNE lab's stills (tests/vfx_rune.gd, VFX_SCENE=rune_matrix) into one sheet: a row per school (labelled
with the spell's game name from rune_names.json, which the lab writes from the grammar's own builder), a column per beat.

  python3 tools/vfx_rune_matrix.py SHOT_DIR OUT.png [tile_w]
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
BEATS = ["carve", "wait", "trigger", "burst", "aftermath"]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def main() -> None:
    d, out = sys.argv[1], sys.argv[2]
    tw = int(sys.argv[3]) if len(sys.argv) > 3 else 480
    names = json.load(open(os.path.join(d, "rune_names.json")))
    first = Image.open(os.path.join(d, f"rune_{SCHOOLS[0]}_{BEATS[0]}.png"))
    th = round(tw * first.height / first.width)
    left, top, gap = 250, 44, 4
    sheet = Image.new("RGB", (left + len(BEATS) * (tw + gap), top + len(SCHOOLS) * (th + gap)), (14, 14, 18))
    dr = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(FONT, 22)
    fb = ImageFont.truetype(BOLD, 22)
    for j, b in enumerate(BEATS):
        dr.text((left + j * (tw + gap) + tw // 2, top // 2), b, font=fb, fill=(235, 228, 210), anchor="mm")
    for i, sc in enumerate(SCHOOLS):
        y = top + i * (th + gap)
        dr.text((12, y + th // 2 - 14), names.get(sc, sc), font=fb, fill=(243, 234, 210), anchor="lm")
        dr.text((12, y + th // 2 + 14), sc, font=f, fill=(170, 165, 150), anchor="lm")
        for j, b in enumerate(BEATS):
            p = os.path.join(d, f"rune_{sc}_{b}.png")
            if os.path.exists(p):
                sheet.paste(Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS), (left + j * (tw + gap), y))
    sheet.save(out)
    print(out, sheet.size)


if __name__ == "__main__":
    main()
