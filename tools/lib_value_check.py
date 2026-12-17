"""The foe-value measurement for a map (docs/style/environment_bar.md, hard gates 4 and 5): for each pair the probe wrote
(val_<z>_AB.png and val_<z>_AB_mask.png: the magister view, and the same frame with only the foe drawn white-lit on
black), the foe mask, the ring around it (dilate 20 px minus dilate 4 px), the median Rec.709 luma of each on the final
frame, |dL| for the whole foe and for his hat (the top 25 % of the mask's rows). Prints the table, writes a sheet.

    python3 tools/lib_value_check.py SHOT_DIR [out.png]
"""
import glob
import os
import sys

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as ndi


def luma(a):
    a = a[..., :3].astype(np.float32) / 255.0
    return 0.2126 * a[..., 0] + 0.7152 * a[..., 1] + 0.0722 * a[..., 2]


def measure(img_p, mask_p):
    img = np.asarray(Image.open(img_p).convert("RGB"))
    m = luma(np.asarray(Image.open(mask_p).convert("RGB"))) > 0.04
    m = ndi.binary_opening(m, iterations=1)
    lab, n = ndi.label(m)
    if n == 0:
        return None
    sizes = ndi.sum(m, lab, range(1, n + 1))
    m = lab == (1 + int(np.argmax(sizes)))
    m = ndi.binary_fill_holes(m)
    L = luma(img)
    ring = ndi.binary_dilation(m, iterations=20) & ~ndi.binary_dilation(m, iterations=4)
    rows = np.nonzero(m.any(axis=1))[0]
    top = rows.min() + int((rows.max() - rows.min() + 1) * 0.25)
    hat = m.copy()
    hat[top:] = False
    hat_ring = ndi.binary_dilation(hat, iterations=20) & ~ndi.binary_dilation(m, iterations=4)
    hat_ring[top + 20:] = False
    d = dict(foe=float(np.median(L[m])), ring=float(np.median(L[ring])), hat=float(np.median(L[hat])),
             hat_ring=float(np.median(L[hat_ring])), px=int(m.sum()))
    d["dL"] = abs(d["foe"] - d["ring"])
    d["dL_hat"] = abs(d["hat"] - d["hat_ring"])
    return d, img, m, ring


def main():
    shot = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(shot, "lib_value_sheet.png")
    pairs = sorted(p for p in glob.glob(os.path.join(shot, "val_*.png")) if not p.endswith("_mask.png"))
    tiles = []
    print("%-14s %6s %6s %6s %6s %6s %6s %s" % ("view", "foe", "ring", "dL", "hat", "hring", "dLhat", "pass"))
    res = {}
    for p in pairs:
        mp = p[:-4] + "_mask.png"
        if not os.path.exists(mp):
            continue
        r = measure(p, mp)
        if r is None:
            print(os.path.basename(p), "no foe in the mask")
            continue
        d, img, m, ring = r
        nm = os.path.basename(p)[4:-4]
        ok = d["dL"] >= 0.10 and d["dL_hat"] >= 0.08
        res[nm] = d
        print("%-14s %6.3f %6.3f %6.3f %6.3f %6.3f %6.3f %s" % (nm, d["foe"], d["ring"], d["dL"], d["hat"], d["hat_ring"], d["dL_hat"], "PASS" if ok else "FAIL"))
        ys, xs = np.nonzero(ndi.binary_dilation(m, iterations=40))
        y0, y1, x0, x1 = max(0, ys.min()), ys.max(), max(0, xs.min()), xs.max()
        crop = img[y0:y1, x0:x1].copy()
        edge = (m ^ ndi.binary_erosion(m))[y0:y1, x0:x1]
        redge = (ring ^ ndi.binary_erosion(ring))[y0:y1, x0:x1]
        crop[edge] = (255, 255, 0)
        crop[redge] = (0, 200, 255)
        im = Image.fromarray(crop)
        im.thumbnail((300, 380))
        canvas = Image.new("RGB", (300, 430), (16, 16, 20))
        canvas.paste(im, ((300 - im.width) // 2, 0))
        dr = ImageDraw.Draw(canvas)
        dr.text((6, 388), "%s  %s" % (nm, "PASS" if ok else "FAIL"), fill=(230, 230, 230))
        dr.text((6, 404), "dL %.3f  hat %.3f" % (d["dL"], d["dL_hat"]), fill=(230, 230, 230))
        dr.text((6, 418), "foe %.2f ring %.2f" % (d["foe"], d["ring"]), fill=(170, 170, 170))
        tiles.append(canvas)
    for nm in sorted(res):
        if nm.endswith("_AB"):
            other = nm[:-3] + "_BA"
            if other in res:
                print("fair %-8s |dL(AB) - dL(BA)| = %.3f %s" % (nm[:-3], abs(res[nm]["dL"] - res[other]["dL"]), "PASS" if abs(res[nm]["dL"] - res[other]["dL"]) <= 0.03 else "FAIL"))
    if tiles:
        cols = min(len(tiles), 6)
        rows_n = (len(tiles) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 300, rows_n * 430 + 24), (10, 10, 12))
        for i, tl in enumerate(tiles):
            sheet.paste(tl, ((i % cols) * 300, 24 + (i // cols) * 430))
        ImageDraw.Draw(sheet).text((8, 6), "Great Library: foe value separation (yellow: foe mask, cyan: ring 4..20 px). Gate: dL >= 0.10, hat >= 0.08", fill=(230, 230, 230))
        sheet.save(out)
        print("sheet:", out)


if __name__ == "__main__":
    main()
