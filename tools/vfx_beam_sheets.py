#!/usr/bin/env python3
"""The Beam form's contact sheets (bible 4.3), from the beam lab's stills (tests/vfx_beam.gd, VFX_SCENE=matrix).

    python3 tools/vfx_beam_sheets.py <tiles dir> <out dir>

Writes:
  spell_beam_matrix.png    rows = the MVP schools, columns = charge / strike / the strike from the foe's own camera (12 m,
                           1:1 crop) / sustain / the sustain from the foe's camera / the same in greyscale (L*) / the
                           contact on stone (reel) or the wizard (matrix) / release (the far end half retracted)
  spell_beam_contacts.png  rows = the MVP schools, columns = each recorded surface (stone / wood / a wizard)
Row labels are the game's spell names as the grammar built them (beam_names.json, written by the lab), never typed here;
the costs measured in the run (beam_costs.json) go under each name. Deterministic: same tiles, same sheet.
"""
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]   # bible 2.3 ladder order is not the point here: 2.1's
TILE = (400, 225)
BUDGET = {}   # bible 6.11, as the lab wrote it from data/vfx_beam.json (vfx.beam.budget)
LABEL_W = 330
HEAD_H = 44
BG = (14, 15, 20)
INK = (236, 230, 216)
DIM = (150, 156, 170)
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONT_B = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def font(path, px):
    for candidate in (path, "segoeuib.ttf" if path == FONT_B else "segoeui.ttf"):
        try:
            return ImageFont.truetype(candidate, px)
        except OSError:
            pass
    return ImageFont.load_default()


def strike_window(tiles_dir, s):
    """Where the lab cut the foe's strike crop out of his full strike still (found by exact match): (x, y, w, h) or None."""
    full = os.path.join(tiles_dir, f"beam_{s}_foe_strike.png")
    crop = os.path.join(tiles_dir, f"beam_{s}_foe_strike_crop.png")
    if not (os.path.exists(full) and os.path.exists(crop)):
        return None
    a = np.asarray(Image.open(full).convert("RGB")).astype(np.int16)
    c = np.asarray(Image.open(crop).convert("RGB")).astype(np.int16)
    h, w = c.shape[:2]
    win = np.lib.stride_tricks.sliding_window_view(a, (h, w), axis=(0, 1))   # (H-h+1, W-w+1, 3, h, w)
    for dy, dx in ((h // 2, w // 2), (h // 3, w // 3), (0, 0)):
        hits = np.argwhere(np.all(win[:, :, :, dy, dx] == c[dy, dx], axis=-1))
        for y, x in hits:
            if np.array_equal(a[y:y + h, x:x + w], c):
                return int(x), int(y), w, h
    return None


def tile_image(tiles_dir, s, col):
    """A column's picture: beam_<s>_<col>.png; "<name>:grey" is that picture in greyscale (its L*, bible 2.3).
    The foe's sustain crop is cut from his full sustain still in the strike crop's window (his camera and the beam's two
    ends are the same then: the sweep holds on him), so the two foe columns frame the same place."""
    name, _, mode = col.partition(":")
    p = os.path.join(tiles_dir, f"beam_{s}_{name}.png")
    if not os.path.exists(p):
        return None
    im = Image.open(p).convert("RGB")
    if name == "foe_sustain_crop":
        box = strike_window(tiles_dir, s)
        full = os.path.join(tiles_dir, f"beam_{s}_foe_sustain.png")
        if box is not None and os.path.exists(full):
            x, y, w, h = box
            im = Image.open(full).convert("RGB").crop((x, y, x + w, y + h))
    if mode == "grey":
        a = np.asarray(im).astype(float) / 255.0
        lin = np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
        y = lin @ np.array([0.2126, 0.7152, 0.0722])
        L = np.where(y > 0.008856, 116 * np.cbrt(y) - 16, 903.3 * y) / 100.0
        im = Image.fromarray((np.clip(L, 0, 1) * 255).astype(np.uint8)).convert("RGB")
    return im


def sheet(tiles_dir, names, costs, cols, title, out_path, readings=None):
    rows = [s for s in SCHOOLS if any(tile_image(tiles_dir, s, c) is not None for c, _ in cols)]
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
            lines = [f"Held · {c.get('voxels_sustain', 0)} voxels, {c.get('draws_sustain', 0)} draws",
                     f"Peak · {c.get('voxels_after_fire', 0)} voxels, {c.get('draws_after_fire', 0)} draws",
                     f"Contact lights · {c.get('lights_sustain', 0)}",
                     f"Max {BUDGET.get('voxels', '?')} voxels, {BUDGET.get('draw_calls', '?')} draws, {BUDGET.get('lights', '?')} light"]
            if readings and s in readings:
                m = readings[s]
                lines.append(f"Median L* {m['med_L']:.1f} · {m['over95']:.1%} above 95")
            for j, ln in enumerate(lines):
                d.text((16, y + 54 + j * 24), ln, fill=DIM, font=font(FONT, 17))
        for i, (col, _) in enumerate(cols):
            t = tile_image(tiles_dir, s, col)
            if t is None:
                continue
            t = t.resize(TILE, Image.LANCZOS)
            img.paste(t, (LABEL_W + i * TILE[0], y))
    img.save(out_path)
    print("SAVED", out_path, img.size)


def main():
    tiles_dir, out_dir = sys.argv[1], sys.argv[2]
    os.makedirs(out_dir, exist_ok=True)
    names = json.load(open(os.path.join(tiles_dir, "beam_names.json")))
    costs = {}
    for fn in sorted(os.listdir(tiles_dir)):
        if fn.startswith("beam_costs") and fn.endswith(".json"):
            cj = json.load(open(os.path.join(tiles_dir, fn)))
            costs.update(cj.get("schools", {}))
            BUDGET.update({k: int(v) for k, v in cj.get("budget", {}).items()})
    # The matrix probe fires at a wizard. Only the reel sweeps across the other surfaces.
    contacts = [(key, caption) for key, caption in (("contact_stone", "Stone impact"), ("contact_wood", "Wood impact"),
                                                   ("contact_body", "Wizard impact"))
                if any(os.path.isfile(os.path.join(tiles_dir, f"beam_{s}_{key}.png")) for s in SCHOOLS)]
    ladder = os.path.join(tiles_dir, "beam_ladder.json")
    readings = {}
    if os.path.isfile(ladder):
        with open(ladder) as f:
            readings = json.load(f)["lab"]["schools"]
    sheet(tiles_dir, names, costs, [("charge", "Charge"), ("strike", "Strike"),
                                    ("foe_strike_crop", "Incoming strike at 12 m"), ("sustain", "Sustained beam"),
                                    ("foe_sustain_crop", "Incoming beam at 12 m"), ("foe_sustain_crop:grey", "Incoming beam in greyscale"),
                                    *contacts[:1], ("release", "Release")],
          "Ordan · Rays across the six schools", os.path.join(out_dir, "spell_beam_matrix.png"), readings)
    if contacts:
        sheet(tiles_dir, names, {}, contacts, "Ordan · Ray impacts by surface", os.path.join(out_dir, "spell_beam_contacts.png"))


if __name__ == "__main__":
    main()
