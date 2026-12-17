"""The foe-value measurement for a map (docs/style/environment_bar.md, hard gates 4 and 5): for each pair the probe wrote
(val_<z>_AB.png and val_<z>_AB_mask.png: the magister view, and the same frame with only the foe drawn white-lit on
black), the foe mask, the ring around it (dilate 20 px minus dilate 4 px), the median Rec.709 luma of each on the final
frame, |dL| for the whole foe and for his hat (the top 25 % of the mask's rows); gate 5 (fair light) per position;
and gate 6 on every magister frame (environment pixels over HSV saturation 0.45 where value > 0.25, the foe and a
40 px margin round him excluded; pixels over 0.85 luma within 120 px of the foe). Prints the table, writes a sheet
(the 5 x 2 foe grid: A sees B on top, B sees A below, ordered by z) and a squint sheet (Gaussian 8 px, grey).

    python3 tools/lib_value_check.py SHOT_DIR [out.png [squint.png]]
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


def zkey(nm):
    z = nm.rsplit("_", 1)[0].replace("m", "-").replace("p", ".")
    try:
        return float(z)
    except ValueError:
        return 0.0


def sat_gate(img, m):
    a = img[..., :3].astype(np.float32) / 255.0
    mx = a.max(-1)
    mn = a.min(-1)
    sat = np.where(mx > 1e-4, (mx - mn) / np.maximum(mx, 1e-4), 0.0)
    env = ~ndi.binary_dilation(m, iterations=40)
    over = env & (sat > 0.45) & (mx > 0.25)
    L = luma(img)
    near = ndi.binary_dilation(m, iterations=120) & env
    return float(over.mean()), int((near & (L > 0.85)).sum()), float((env & (L > 0.85)).mean())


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
    d["sat"], d["hot_near"], d["hot"] = sat_gate(img, m)
    d["dL_hat"] = abs(d["hat"] - d["hat_ring"])
    return d, img, m, ring


def main():
    shot = sys.argv[1]
    out = sys.argv[2] if len(sys.argv) > 2 else os.path.join(shot, "lib_value_sheet.png")
    pairs = sorted((p for p in glob.glob(os.path.join(shot, "val_*.png")) if not p.endswith("_mask.png")),
                   key=lambda p: (p.endswith("_BA.png"), zkey(os.path.basename(p)[4:-7] + "_x")))
    tiles = []
    squint = []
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
        print("%-14s %6.3f %6.3f %6.3f %6.3f %6.3f %6.3f %s   gate6: sat>0.45 %.2f%%  >0.85 near foe %d px  >0.85 %.2f%%" % (nm, d["foe"], d["ring"], d["dL"], d["hat"], d["hat_ring"], d["dL_hat"], "PASS" if ok else "FAIL", d["sat"] * 100, d["hot_near"], d["hot"] * 100))
        ys, xs = np.nonzero(m)
        cy, cx = int(ys.mean()), int(xs.mean())
        y0, y1 = max(0, cy - 190), min(img.shape[0], cy + 190)
        x0, x1 = max(0, cx - 150), min(img.shape[1], cx + 150)
        if nm.endswith("_AB") or nm.endswith("_BA"):
            g = ndi.gaussian_filter(luma(img), 8.0 * img.shape[0] / 900.0)
            squint.append((nm, Image.fromarray((np.clip(g, 0, 1) * 255).astype(np.uint8)).resize((480, 270))))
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
        cols = max(1, (len(tiles) + 1) // 2) if len(tiles) > 6 else min(len(tiles), 6)
        rows_n = (len(tiles) + cols - 1) // cols
        sheet = Image.new("RGB", (cols * 300, rows_n * 430 + 24), (10, 10, 12))
        for i, tl in enumerate(tiles):
            sheet.paste(tl, ((i % cols) * 300, 24 + (i // cols) * 430))
        ImageDraw.Draw(sheet).text((8, 6), "Great Library: foe value separation (yellow: foe mask, cyan: ring 4..20 px). Gate: dL >= 0.10, hat >= 0.08", fill=(230, 230, 230))
        sheet.save(out)
        print("sheet:", out)
    if squint and len(sys.argv) > 3:
        sq = [q for q in squint if zkey(q[0][:-3] + "_x") == 0.0] or squint[:2]
        sheet = Image.new("RGB", (480 * len(sq), 300), (10, 10, 12))
        for i, (nm, im) in enumerate(sq):
            sheet.paste(im.convert("RGB"), (i * 480, 24))
            ImageDraw.Draw(sheet).text((i * 480 + 6, 6), "squint (Gaussian 8 px, grey): %s" % nm, fill=(230, 230, 230))
        sheet.save(sys.argv[3])
        print("squint:", sys.argv[3])


if __name__ == "__main__":
    main()
