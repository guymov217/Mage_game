#!/usr/bin/env python3
"""The colour-vision gate (bible 2.3) on the BURST lab's engine renders (tests/vfx_burst.gd, VFX_SCENE=burst_matrix).

    python3 tools/vfx_burst_gate.py <tiles dir> <out.png> [<out.json>]

Per school, the effect's own pixels are the ones its matte marks (burst_<school>_<beat>_matte.png: the same camera in
the same frame seeing only the effects' nodes), in the release and body tiles; without a matte, the pixels that differ
from the clean plate (burst_<school>_plate.png). The pixels measured are the composite's (glow and blending included). Measured, as the bible's gate measures the concept boards (tools/vfx_concept_boards.py):
  - the ladder: the median L* of each school's effect pixels (release and body pooled), against its step +-4;
  - the rendered medians' minimum CIEDE2000 between any two schools, under normal, deutan, protan, tritan (>= 10);
  - adjacent ladder steps in greyscale (>= 8 L* apart).
The sheet shows the body column under normal / deutan / protan / tritan / greyscale with the effect's outline, and the
numbers, PASS or FAIL per rule. Exits 1 if any rule fails. Deterministic: the same tiles give the same numbers.
"""
import json, os, sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from vfx_concept_boards import LADDER, de2000, lab, sim  # noqa: E402  (the boards' own Machado / Lab / CIEDE2000)

ROOT = os.path.dirname(HERE)
SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
MODES = ["normal", "deutan", "protan", "tritan", "grey"]
DIFF = 0.06          # (a pixel is the effect's when it differs from the plate by more than this, in sRGB 0..1)


def _font(name, size):
    return ImageFont.truetype(os.path.join(ROOT, "art", "fonts", name), size)


def _img(path):
    return np.asarray(Image.open(path).convert("RGB"), float) / 255.0


MATTE = 0.03        # (a matte pixel is the effect's when it is brighter than the matte's black by more than this)


def mask(d, sc, beat, tile):
    mp = os.path.join(d, "burst_%s_%s_matte.png" % (sc, beat))
    if os.path.exists(mp):
        m = _img(mp)
        bg = np.median(m.reshape(-1, 3), 0)
        # (an empty matte, the release frame drawn before the effect joined the matte's layer, measures nothing: the
        # plate is no fallback there, it differs from the tile by the caster's own pose and the light)
        return np.abs(m - bg).max(-1) > MATTE
    return np.abs(tile - _img(os.path.join(d, "burst_%s_plate.png" % sc))).max(-1) > DIFF


def measure(d):
    out = {}
    for sc in SCHOOLS:
        px = {m: [] for m in MODES}
        for beat in ("release", "body"):
            t = _img(os.path.join(d, "burst_%s_%s.png" % (sc, beat)))
            m = mask(d, sc, beat, t)
            if not m.any():
                raise ValueError(f"{sc} {beat}: empty effect mask, recapture the missing beat")
            for mode in MODES:
                px[mode].append(sim(t[m], mode))
        res = {}
        for mode in MODES:
            p = np.concatenate(px[mode])
            L = lab(p)
            res[mode] = {"median": [float(np.median(L[:, i])) for i in range(3)], "n": int(len(p))}
        out[sc] = res
    gate = {"ladder": {}, "min_de": {}, "steps": []}
    for sc in SCHOOLS:
        L = out[sc]["normal"]["median"][0]
        gate["ladder"][sc] = {"L": round(L, 1), "target": LADDER[sc], "ok": abs(L - LADDER[sc]) <= 4}
    for mode in ["normal", "deutan", "protan", "tritan"]:
        best = (1e9, "")
        for i, a in enumerate(SCHOOLS):
            for b in SCHOOLS[i + 1:]:
                de = de2000(out[a][mode]["median"], out[b][mode]["median"])
                best = min(best, (de, "%s/%s" % (a, b)))
        gate["min_de"][mode] = {"de": round(best[0], 1), "pair": best[1], "ok": best[0] >= 10}
    order = sorted(SCHOOLS, key=lambda s: -LADDER[s])
    for a, b in zip(order, order[1:]):
        dl = out[a]["grey"]["median"][0] - out[b]["grey"]["median"][0]
        gate["steps"].append({"pair": "%s>%s" % (a, b), "dL": round(dl, 1), "ok": dl >= 8})
    return out, gate


def sheet(d, out_png, gate):
    tw, th, lw, top = 384, 216, 170, 120
    im = Image.new("RGB", (lw + tw * len(MODES) + 520, top + th * len(SCHOOLS) + 20), (14, 15, 22))
    dr = ImageDraw.Draw(im)
    dr.text((16, 14), "BURST colour-vision gate (bible 2.3) on engine renders: the body beat", fill=(243, 234, 210), font=_font("Cinzel.ttf", 28))
    dr.text((16, 56), "effect pixels = the matte (the same frame drawn with only the effects); outlined in cyan", fill=(170, 164, 150), font=_font("AlegreyaSans-Regular.ttf", 20))
    for i, mode in enumerate(MODES):
        dr.text((lw + i * tw + 10, top - 30), mode if mode != "grey" else "greyscale", fill=(170, 164, 150), font=_font("AlegreyaSans-Medium.ttf", 21))
    for j, sc in enumerate(SCHOOLS):
        y = top + j * th
        dr.text((14, y + th // 2 - 14), sc, fill=(243, 234, 210), font=_font("Cinzel.ttf", 22))
        t = _img(os.path.join(d, "burst_%s_body.png" % sc))
        m = mask(d, sc, "body", t)
        edge = m & ~(np.roll(m, 1, 0) & np.roll(m, -1, 0) & np.roll(m, 1, 1) & np.roll(m, -1, 1))
        for i, mode in enumerate(MODES):
            s = sim(t, mode).copy()
            s[edge] = (0.0, 0.9, 0.9) if mode != "grey" else (1.0, 1.0, 1.0)
            tile = Image.fromarray((np.clip(s, 0, 1) * 255).astype(np.uint8)).resize((tw, th), Image.LANCZOS)
            im.paste(tile, (lw + i * tw, y))
    x = lw + tw * len(MODES) + 20
    f = _font("AlegreyaSans-Regular.ttf", 19)
    y = top
    ok = lambda b: "PASS" if b else "FAIL"
    dr.text((x, y), "ladder: median L* (target +-4)", fill=(243, 234, 210), font=_font("AlegreyaSans-Medium.ttf", 21))
    y += 30
    for sc in SCHOOLS:
        g = gate["ladder"][sc]
        dr.text((x, y), "%-12s %5.1f  (%d)  %s" % (sc, g["L"], g["target"], ok(g["ok"])), fill=(200, 230, 200) if g["ok"] else (255, 150, 130), font=f)
        y += 26
    y += 14
    dr.text((x, y), "min CIEDE2000 of the medians (>= 10)", fill=(243, 234, 210), font=_font("AlegreyaSans-Medium.ttf", 21))
    y += 30
    for mode, g in gate["min_de"].items():
        dr.text((x, y), "%-7s %5.1f  %s  %s" % (mode, g["de"], g["pair"], ok(g["ok"])), fill=(200, 230, 200) if g["ok"] else (255, 150, 130), font=f)
        y += 26
    y += 14
    dr.text((x, y), "greyscale steps (>= 8 L*)", fill=(243, 234, 210), font=_font("AlegreyaSans-Medium.ttf", 21))
    y += 30
    for g in gate["steps"]:
        dr.text((x, y), "%-20s %5.1f  %s" % (g["pair"], g["dL"], ok(g["ok"])), fill=(200, 230, 200) if g["ok"] else (255, 150, 130), font=f)
        y += 26
    im.save(out_png)
    print("saved", out_png, im.size)


if __name__ == "__main__":
    if len(sys.argv) < 3:
        print(__doc__)
        sys.exit(2)
    o, g = measure(sys.argv[1])
    sheet(sys.argv[1], sys.argv[2], g)
    if len(sys.argv) > 3:
        json.dump({"medians": o, "gate": g}, open(sys.argv[3], "w"), indent=2)
    print(json.dumps(g, indent=1))
    checks = [*g["ladder"].values(), *g["min_de"].values(), *g["steps"]]
    if not all(row["ok"] for row in checks):
        sys.exit(1)
