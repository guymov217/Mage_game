"""The value-separation measurement of docs/style/environment_bar.md (hard gates 4 and 5), on the stills of
tests/env_court_probe.gd (VALUE=AB and VALUE=BA): for each direction and foe position k, value_<dir>_<k>.png (the viewer's
magister view) and value_<dir>_<k>_mask.png (the foe alone, white on black).

    foe   = the mask; ring = dilate(mask, 20 px) minus dilate(mask, 4 px)
    dL    = |median luma(foe) - median luma(ring)|          (gate 4: >= 0.10)
    hat   = the mask's top 25 % rows, against the ring in those rows   (>= 0.08)
    fair  = |dL(A sees B at z) - dL(B sees A at -z)|         (gate 5: <= 0.03; -z: the point twin)
Luma: Rec.709 on the final sRGB frame (0..1). Prints the table and writes value_sheet.png (crops with the mask's outline,
the ring and the numbers).

    python3 tools/value_check.py <dir> [out.png]
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as ndi

GRID = [-3.0, -1.5, 0.0, 1.5, 3.0]


def luma(img):
    a = np.asarray(img.convert("RGB"), np.float32) / 255.0
    return a[..., 0] * 0.2126 + a[..., 1] * 0.7152 + a[..., 2] * 0.0722


def disk(r):
    y, x = np.mgrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


def measure(frame, mask_img):
    L = luma(frame)
    m = luma(mask_img) > 0.5
    m = ndi.binary_opening(m, iterations=1)
    d4 = ndi.binary_dilation(m, disk(4))
    d20 = ndi.binary_dilation(m, disk(20))
    ring = d20 & ~d4
    rows = np.nonzero(m.any(1))[0]
    top, bot = rows.min(), rows.max()
    cut = top + int((bot - top) * 0.25)
    hat = m.copy()
    hat[cut + 1:] = False
    hring = ring.copy()
    hring[cut + 1:] = False
    hring[:max(0, top - 20)] = hring[:max(0, top - 20)]
    out = dict(foe=float(np.median(L[m])), ring=float(np.median(L[ring])),
               hat=float(np.median(L[hat])), hat_ring=float(np.median(L[hring])) if hring.any() else float("nan"),
               box=(int(np.nonzero(m.any(0))[0].min()), int(top), int(np.nonzero(m.any(0))[0].max()), int(bot)))
    out["dL"] = abs(out["foe"] - out["ring"])
    out["dL_hat"] = abs(out["hat"] - out["hat_ring"])
    return out, m, ring


def main():
    d = sys.argv[1]
    out_png = sys.argv[2] if len(sys.argv) > 2 else os.path.join(d, "value_sheet.png")
    res = {}
    crops = []
    for dr in ("AB", "BA", "BAs"):
        for k in range(len(GRID)):
            f = os.path.join(d, "value_%s_%d.png" % (dr, k))
            mf = os.path.join(d, "value_%s_%d_mask.png" % (dr, k))
            if not (os.path.exists(f) and os.path.exists(mf)):
                continue
            img = Image.open(f).convert("RGB")
            r, m, ring = measure(img, Image.open(mf))
            res[(dr, k)] = r
            x0, y0, x1, y1 = r["box"]
            pad = 40
            cx0, cy0, cx1, cy1 = max(0, x0 - pad), max(0, y0 - pad), min(img.width, x1 + pad), min(img.height, y1 + pad)
            a = np.asarray(img).copy()
            edge = m & ~ndi.binary_erosion(m)
            redge = ring & ~ndi.binary_erosion(ring)
            a[edge] = (255, 255, 0)
            a[redge] = (0, 200, 255)
            crop = Image.fromarray(a[cy0:cy1, cx0:cx1]).resize((220, int(220 * (cy1 - cy0) / max(1, cx1 - cx0))))
            crops.append((dr, k, crop, r))
    print("dir  z     foe    ring   dL     hat    hatring dL_hat  gate4")
    ok = True
    for (dr, k), r in sorted(res.items()):
        g4 = r["dL"] >= 0.10 and r["dL_hat"] >= 0.08
        if dr != "BAs":  # (BAs is the light-only check of gate 5: B's look on A's spot, not a view a player has)
            ok &= g4
        print("%s  %+4.1f  %.3f  %.3f  %.3f  %.3f  %.3f   %.3f   %s" % (dr, GRID[k], r["foe"], r["ring"], r["dL"], r["hat"], r["hat_ring"], r["dL_hat"], "PASS" if g4 else "FAIL"))
    # Gate 5 compares A sees B at z with B sees A at -z (the point twin). As played the two robes differ (look.robe_a/b), so
    # the foe's own albedo is in dL too; BAs (VALUE_SAME=1: the foe in B's look on A's spot) leaves the light alone.
    verdict = {}
    for other, title in (("BA", "as played (the robes differ)"), ("BAs", "light alone (the same robe both ways)")):
        print("fairness, %s: A sees B at z vs B sees the foe at -z" % title)
        fair_ok = None
        for k in range(len(GRID)):
            a = res.get(("AB", k))
            b = res.get((other, len(GRID) - 1 - k))
            if a and b:
                diff = abs(a["dL"] - b["dL"])
                fair_ok = (fair_ok is not False) and diff <= 0.03
                print("  z %+4.1f: %.3f vs %.3f  diff %.3f  ring %.3f vs %.3f  %s" % (GRID[k], a["dL"], b["dL"], diff, a["ring"], b["ring"], "PASS" if diff <= 0.03 else "FAIL"))
        verdict[other] = fair_ok
    g5 = verdict["BAs"] if verdict["BAs"] is not None else verdict["BA"]
    print("GATE4 %s  GATE5 %s%s" % ("PASS" if ok else "FAIL", "PASS" if g5 else "FAIL", " (light alone)" if verdict["BAs"] is not None else ""))
    if crops:
        h = max(c[2].height for c in crops) + 60
        sheet = Image.new("RGB", (220 * 5 + 60, h * 3 + 50), (16, 18, 26))
        dr_ = ImageDraw.Draw(sheet)
        try:
            font = ImageFont.truetype("DejaVuSans.ttf", 13)
        except OSError:
            font = ImageFont.load_default()
        dr_.text((10, 8), "Value separation (gate 4: dL >= 0.10, hat >= 0.08). Yellow: foe mask, cyan: ring 4..20 px. Rows: A sees B, B sees A, B's look on A's spot (light-only check).", fill=(230, 230, 230), font=font)
        for (dr, k, crop, r) in crops:
            row = {"AB": 0, "BA": 1, "BAs": 2}[dr]
            x = 30 + k * 220
            y = 34 + row * h
            sheet.paste(crop, (x, y))
            col = (140, 230, 140) if r["dL"] >= 0.10 and r["dL_hat"] >= 0.08 else (255, 120, 110)
            dr_.text((x + 4, y + crop.height + 4), "%s z=%+.1f dL=%.3f hat=%.3f" % (dr, GRID[k], r["dL"], r["dL_hat"]), fill=col, font=font)
            dr_.text((x + 4, y + crop.height + 22), "foe %.2f ring %.2f" % (r["foe"], r["ring"]), fill=(200, 200, 200), font=font)
        sheet.save(out_png)
        print("sheet:", out_png)


if __name__ == "__main__":
    main()
