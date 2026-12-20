#!/usr/bin/env python3
"""The Nova matrix (tests/vfx_nova.gd, VFX_SCENE=matrix): schools x start / expand / hit / fade / aura, one sheet.

    python3 tools/vfx_nova_sheet.py <tile dir> <probe log> <out.png>

Rows are labelled with the spell's game name, read from the probe's NAME lines (Grammar.spell_name: the name builder);
the tile size comes from data/vfx.json vfx.lab.nova.tile_px. Deterministic: the same tiles give the same sheet.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

COLS = [("start", "start (N+3)"), ("expand", "expand (8 m/s)"), ("hit", "hit"), ("fade", "fade / aftermath"), ("aura", "aura (held)")]
FONT_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "fonts")
FONT = os.path.join(FONT_DIR, "AlegreyaSans-Medium.ttf")
FONT_B = os.path.join(FONT_DIR, "AlegreyaSans-Bold.ttf")


def main(tiles: str, log: str, out: str) -> None:
    here = os.path.dirname(os.path.abspath(__file__))
    data = json.load(open(os.path.join(here, "..", "data", "vfx.json")))
    lab = data["vfx.lab.nova"]["value"]
    tw, th = lab["tile_px"]
    lh = lab["label_px"]
    schools = data["vfx.mvp_schools"]["value"]
    names = {}
    costs = {}
    for line in open(log, errors="replace"):
        p = line.strip().split(" ", 2)
        if len(p) == 3 and p[0] == "NAME":
            names[p[1]] = p[2]
        if line.startswith("COST "):
            q = line.split()
            costs.setdefault(q[1], {})[q[2]] = " ".join(q[3:])
    left = 230
    head = 44
    sheet = Image.new("RGB", (left + tw * len(COLS), head + (th + 4) * len(schools) + 40), (14, 15, 20))
    d = ImageDraw.Draw(sheet)
    f = ImageFont.truetype(FONT, 17)
    fb = ImageFont.truetype(FONT_B, 22)
    fs = ImageFont.truetype(FONT, 13)
    for i, (_, label) in enumerate(COLS):
        d.text((left + i * tw + 10, 12), label, fill=(225, 220, 205), font=f)
    for r, sc in enumerate(schools):
        y = head + r * (th + 4)
        d.text((14, y + th // 2 - 30), names.get(sc, sc), fill=(245, 238, 220), font=fb)
        d.text((14, y + th // 2 + 2), sc, fill=(150, 156, 170), font=f)
        for i, (key, _) in enumerate(COLS):
            fn = os.path.join(tiles, "nova_%s_%s.png" % (sc, key))
            if not os.path.exists(fn):
                d.text((left + i * tw + 10, y + th // 2), "(missing)", fill=(200, 80, 80), font=f)
                continue
            im = Image.open(fn).convert("RGB").resize((tw, th), Image.LANCZOS)
            sheet.paste(im, (left + i * tw, y))
    d.text((14, sheet.height - 30), "ORDAN - the Nova ending, six reference schools, the wave (ring of the school's burst along the floor at 8 m/s, "
           "striking a dummy wizard, a stone pillar and a wood screen) and the aura (the school's idle wrapped round the robe).",
           fill=(150, 156, 170), font=fs)
    sheet.save(out)
    print("sheet", out, sheet.size, "names", len(names))


if __name__ == "__main__":
    main(*sys.argv[1:4])
