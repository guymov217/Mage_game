#!/usr/bin/env python3
"""The Beam form's colour-vision gate (bible 2.3) and white share (1.1), measured on the beam lab's stills.

    python3 tools/vfx_beam_ladder.py <tiles dir> [<out dir>]

For every school with beam_<school>_sustain.png and beam_<school>_ref.png (the same lab camera without the beam; not the
foe's: his camera follows him and the beam pushes him, so his reference no longer lines up), the beam's own pixels are those changed from the reference by more than the gate's
diff_min and inside the bible's mask (L* > mask_L, or chroma > mask_C with L* > mask_C_L; data/vfx_beam.json
vfx.beam.gate). Prints per school the median L*, the share over L* 95 and the median colour, then the closest pairs of
median colours (CIEDE76 and CIEDE2000) under normal vision and deutan, protan and tritan (Machado 2009, severity 1.0),
and writes beam_ladder.json; with <out dir>, spell_beam_cvd.png (per school: the sustain still, greyscale, deutan,
protan, tritan). Deterministic: same tiles, same numbers.
"""
import itertools
import json
import os
import sys

import numpy as np
from PIL import Image

SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
HERE = os.path.dirname(os.path.abspath(__file__))
GATE = json.load(open(os.path.join(HERE, "..", "data", "vfx_beam.json")))["vfx.beam.gate"]["value"]
CVD = {   # Machado, Oliveira and Fernandes 2009, severity 1.0, on linear RGB
    "deutan": np.array([[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]]),
    "protan": np.array([[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]]),
    "tritan": np.array([[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]]),
}


def lin(c):
    c = c / 255.0
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def srgb(c):
    c = np.clip(c, 0, 1)
    return np.where(c <= 0.0031308, 12.92 * c, 1.055 * c ** (1 / 2.4) - 0.055) * 255.0


def lab(rgb):
    l = lin(rgb)
    x = (l[..., 0] * 0.4124 + l[..., 1] * 0.3576 + l[..., 2] * 0.1805) / 0.95047
    y = l[..., 0] * 0.2126 + l[..., 1] * 0.7152 + l[..., 2] * 0.0722
    z = (l[..., 0] * 0.0193 + l[..., 1] * 0.1192 + l[..., 2] * 0.9505) / 1.08883
    f = lambda t: np.where(t > 0.008856, np.cbrt(t), 7.787 * t + 16 / 116)
    fx, fy, fz = f(x), f(y), f(z)
    return np.stack([116 * fy - 16, 500 * (fx - fy), 200 * (fy - fz)], -1)


def de2000(a, b):
    L1, a1, b1 = a
    L2, a2, b2 = b
    C1, C2 = np.hypot(a1, b1), np.hypot(a2, b2)
    Cm = (C1 + C2) / 2
    G = 0.5 * (1 - np.sqrt(Cm ** 7 / (Cm ** 7 + 25 ** 7)))
    a1p, a2p = a1 * (1 + G), a2 * (1 + G)
    C1p, C2p = np.hypot(a1p, b1), np.hypot(a2p, b2)
    h1p = np.degrees(np.arctan2(b1, a1p)) % 360
    h2p = np.degrees(np.arctan2(b2, a2p)) % 360
    dLp, dCp = L2 - L1, C2p - C1p
    dh = h2p - h1p
    if C1p * C2p == 0:
        dh = 0
    elif dh > 180:
        dh -= 360
    elif dh < -180:
        dh += 360
    dHp = 2 * np.sqrt(C1p * C2p) * np.sin(np.radians(dh / 2))
    Lm, Cmp = (L1 + L2) / 2, (C1p + C2p) / 2
    hm = h1p + h2p
    if C1p * C2p != 0:
        hm = (h1p + h2p + 360) / 2 if abs(h1p - h2p) > 180 else (h1p + h2p) / 2
    T = 1 - 0.17 * np.cos(np.radians(hm - 30)) + 0.24 * np.cos(np.radians(2 * hm)) + 0.32 * np.cos(np.radians(3 * hm + 6)) - 0.20 * np.cos(np.radians(4 * hm - 63))
    dTh = 30 * np.exp(-(((hm - 275) / 25) ** 2))
    Rc = 2 * np.sqrt(Cmp ** 7 / (Cmp ** 7 + 25 ** 7))
    Sl = 1 + 0.015 * (Lm - 50) ** 2 / np.sqrt(20 + (Lm - 50) ** 2)
    Sc, Sh = 1 + 0.045 * Cmp, 1 + 0.015 * Cmp * T
    Rt = -np.sin(np.radians(2 * dTh)) * Rc
    return float(np.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2 + Rt * (dCp / Sc) * (dHp / Sh)))


def beam_pixels(tile, ref):
    a = np.asarray(Image.open(tile).convert("RGB")).astype(float)
    b = np.asarray(Image.open(ref).convert("RGB")).astype(float)
    changed = np.abs(a - b).sum(-1) > GATE["diff_min"]
    px = a[changed]
    L = lab(px)
    C = np.hypot(L[:, 1], L[:, 2])
    keep = (L[:, 0] > GATE["mask_L"]) | ((C > GATE["mask_C"]) & (L[:, 0] > GATE["mask_C_L"]))
    return px[keep]


def med_lab(px, mode):
    l = lin(px)
    if mode != "normal":
        l = np.clip(l @ CVD[mode].T, 0, 1)
    return np.median(lab(srgb(l)), 0)


def report(tiles, view):
    res = {}
    for s in SCHOOLS:
        t = os.path.join(tiles, f"beam_{s}_{view}sustain.png")
        r = os.path.join(tiles, f"beam_{s}_{view}ref.png")
        if os.path.exists(t) and os.path.exists(r):
            px = beam_pixels(t, r)
            if len(px):
                res[s] = px
    out = {"schools": {}, "pairs": {}}
    for s, px in res.items():
        L = lab(px)
        out["schools"][s] = {"med_L": round(float(np.median(L[:, 0])), 1), "over95": round(float(np.mean(L[:, 0] > 95)), 3),
                             "n": int(len(px)), "med_ab": [round(float(np.median(L[:, 1])), 1), round(float(np.median(L[:, 2])), 1)]}
        print(f"{view or 'lab '}{s:12s} n={len(px):6d} med L*={out['schools'][s]['med_L']:5.1f} over95={out['schools'][s]['over95'] * 100:4.1f}% a,b={out['schools'][s]['med_ab']}")
    for mode in ["normal", "deutan", "protan", "tritan"]:
        meds = {s: med_lab(px, mode) for s, px in res.items()}
        pairs = sorted(((float(np.linalg.norm(meds[a] - meds[b])), de2000(meds[a], meds[b]), a, b) for a, b in itertools.combinations(meds, 2)))
        out["pairs"][mode] = [{"a": a, "b": b, "de76": round(d, 1), "de2000": round(e, 1)} for d, e, a, b in pairs]
        worst76 = pairs[0] if pairs else None
        worst00 = min(pairs, key=lambda p: p[1]) if pairs else None
        if pairs:
            print(f"  {mode:7s} closest de76 {worst76[0]:5.1f} ({worst76[2]}/{worst76[3]})  closest de2000 {worst00[1]:5.1f} ({worst00[2]}/{worst00[3]})")
    return out


def cvd_sheet(tiles, out_path):
    rows = []
    for s in SCHOOLS:
        p = os.path.join(tiles, f"beam_{s}_sustain.png")
        if not os.path.exists(p):
            continue
        f = np.asarray(Image.open(p).convert("RGB")).astype(float)
        g = np.clip(lab(f)[..., 0] / 100, 0, 1)
        tiles_ = [f, np.repeat(g[..., None] * 255, 3, -1)]
        for mode in ["deutan", "protan", "tritan"]:
            tiles_.append(srgb(np.clip(lin(f) @ CVD[mode].T, 0, 1)))
        rows.append(np.concatenate(tiles_, 1))
    if rows:
        im = Image.fromarray(np.concatenate(rows, 0).astype(np.uint8))
        im = im.resize((im.width // 2, im.height // 2), Image.LANCZOS)
        im.save(out_path)
        print("SAVED", out_path, im.size)


def main():
    tiles = sys.argv[1]
    res = {"lab": report(tiles, "")}
    json.dump(res, open(os.path.join(tiles, "beam_ladder.json"), "w"), indent=1)
    if len(sys.argv) > 2:
        cvd_sheet(tiles, os.path.join(sys.argv[2], "spell_beam_cvd.png"))


if __name__ == "__main__":
    main()
