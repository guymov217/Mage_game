#!/usr/bin/env python3
"""The Raise contact sheet (bible 4.6, 8.2): the tiles the Raise lab saved (tests/vfx_raise.gd, VFX_SCENE=matrix) in a
grid, schools x disc / rise / hold / end, plus the Pit, each row titled with the spell's name from the grammar
(raise_names.json, written by the lab). Deterministic: the same tiles give the same pixels.
    python3 tools/raise_sheet.py <shots dir> <out.png> [tile_w tile_h]
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROWS = ["fire", "water", "earth", "air", "ice", "telekinesis", "pit"]
COLS = ["disc", "rise", "hold", "end"]
COL_TITLES = {"disc": "ground disc (0.3 s)", "rise": "rising, row by row", "hold": "hold", "end": "end"}


def main() -> None:
    src, out = sys.argv[1], sys.argv[2]
    tw, th = (int(sys.argv[3]), int(sys.argv[4])) if len(sys.argv) > 4 else (480, 270)
    names = json.load(open(os.path.join(src, "raise_names.json")))["names"]
    here = os.path.dirname(os.path.abspath(__file__))
    fonts = os.path.join(here, "..", "art", "fonts")
    title_f = ImageFont.truetype(os.path.join(fonts, "Cinzel.ttf"), 26)
    head_f = ImageFont.truetype(os.path.join(fonts, "AlegreyaSans-Medium.ttf"), 22)
    left, top, gap = 230, 46, 4
    w = left + len(COLS) * (tw + gap)
    h = top + len(ROWS) * (th + gap)
    sheet = Image.new("RGB", (w, h), (10, 11, 16))
    d = ImageDraw.Draw(sheet)
    for ci, c in enumerate(COLS):
        d.text((left + ci * (tw + gap) + 8, 12), COL_TITLES[c], font=head_f, fill=(200, 196, 186))
    for ri, r in enumerate(ROWS):
        y = top + ri * (th + gap)
        title = names.get(r, r)
        words = title.split(" ")
        lines = [" ".join(words[:-1]), words[-1]] if len(words) > 1 else [title]
        for li, ln in enumerate(lines):
            d.text((12, y + th // 2 - 30 + li * 32), ln, font=title_f, fill=(240, 232, 214))
        for ci, c in enumerate(COLS):
            p = os.path.join(src, "raise_%s_%s.png" % (r, c))
            if not os.path.exists(p):
                continue
            im = Image.open(p).convert("RGB").resize((tw, th), Image.LANCZOS)
            sheet.paste(im, (left + ci * (tw + gap), y))
    sheet.save(out)
    print("SAVED", out, sheet.size)


if __name__ == "__main__":
    main()
