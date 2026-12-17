#!/usr/bin/env python3
"""The Beam form's contact sheets (bible 4.3), from the beam lab's stills (tests/vfx_beam.gd, VFX_SCENE=matrix).

    python3 tools/vfx_beam_sheets.py <tiles dir> <out dir>

Writes:
  spell_beam_matrix.png    rows = the MVP schools, columns = strike / sustain / contact (stone) / release
  spell_beam_contacts.png  rows = the MVP schools, columns = the contact flower on stone / wood / a wizard
Row labels are the game's spell names as the grammar built them (beam_names.json, written by the lab), never typed here;
the costs measured in the run (beam_costs.json) go under each name. Deterministic: same tiles, same sheet.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]   # bible 2.3 ladder order is not the point here: 2.1's
TILE = (480, 270)
BUDGET = {}   # bible 6.11, as the lab wrote it from data/vfx_beam.json (vfx.beam.budget)
LABEL_W = 340
HEAD_H = 44
BG = (14, 15, 20)
INK = (236, 230, 216)
DIM = (150, 156, 170)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONT_B = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(path, px):
    try:
        return ImageFont.truetype(path, px)
    except OSError:
        return ImageFont.load_default()


def sheet(tiles_dir, names, costs, cols, title, out_path):
    rows = [s for s in SCHOOLS if any(os.path.exists(os.path.join(tiles_dir, f"beam_{s}_{c}.png")) for c, _ in cols)]
    w = LABEL_W + TILE[0] * len(cols)
    h = HEAD_H * 2 + TILE[1] * len(rows)
    img = Image.new("RGB", (w, h), BG)
    d = ImageDraw.Draw(img)
    d.text((16, 10), title, fill=INK, font=font(FONT_B, 24))
    for i, (_, head) in enumerate(cols):
        d.text((LABEL_W + i * TILE[0] + 12, HEAD_H + 10), head, fill=DIM, font=font(FONT, 20))
    for r, s in enumerate(rows):
        y = HEAD_H * 2 + r * TILE[1]
        d.text((16, y + 14), names.get(s, s), fill=INK, font=font(FONT_B, 24))
        c = costs.get(s)
        if c:
            lines = [f"held: {c.get('own_voxels_sustain', 0)} vox, {c.get('own_draws_sustain', 0)} draws",
                     f"  (budget {BUDGET.get('voxels', '?')} / {BUDGET.get('draw_calls', '?')} / {BUDGET.get('lights', '?')} light)",
                     f"+ release tails: {c.get('voxels_sustain', 0)} vox, {c.get('draws_sustain', 0)} draws",
                     f"{c.get('lights_sustain', 0)} light at the contact"]
            for j, ln in enumerate(lines):
                d.text((16, y + 54 + j * 24), ln, fill=DIM, font=font(FONT, 17))
        for i, (col, _) in enumerate(cols):
            p = os.path.join(tiles_dir, f"beam_{s}_{col}.png")
            if not os.path.exists(p):
                continue
            t = Image.open(p).convert("RGB").resize(TILE, Image.LANCZOS)
            img.paste(t, (LABEL_W + i * TILE[0], y))
    img.save(out_path)
    print("SAVED", out_path, img.size)


def main():
    tiles_dir, out_dir = sys.argv[1], sys.argv[2]
    names = json.load(open(os.path.join(tiles_dir, "beam_names.json")))
    costs = {}
    for fn in sorted(os.listdir(tiles_dir)):
        if fn.startswith("beam_costs") and fn.endswith(".json"):
            cj = json.load(open(os.path.join(tiles_dir, fn)))
            costs.update(cj.get("schools", {}))
            BUDGET.update({k: int(v) for k, v in cj.get("budget", {}).items()})
    sheet(tiles_dir, names, costs, [("strike", "strike (N+3)"), ("sustain", "sustain"), ("contact_stone", "contact flower"),
                                    ("release", "release (stop+4: far end first)")],
          "Beam (Ray): every MVP school, beat by beat", os.path.join(out_dir, "spell_beam_matrix.png"))
    sheet(tiles_dir, names, {}, [("contact_stone", "on stone"), ("contact_wood", "on wood"), ("contact_body", "on a wizard")],
          "Beam (Ray): the contact flower by surface", os.path.join(out_dir, "spell_beam_contacts.png"))


if __name__ == "__main__":
    main()
