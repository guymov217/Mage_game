"""The ORDAN logo (docs/style/title_and_maker.md 2.2): our own carved letterforms, drawn cell by cell on a grid 28 cells
high (serifed, narrow, chiselled: wedge serifs and a flare at the stroke ends, in the spirit of carved inscriptions),
never a font. Each letter is a slab 6 cells deep with a bevelled face, and a groove 2 cells wide cut along the middle of
every stroke that holds light. Writes data/logo_ordan.json: {"h": 28, "letters": [{"x0", "w", "cells": [[x, y, z, role]]}]}
with role 0 the stone face, 1 the groove (the warm light), 2 the bevel; and "mark": the academy's carved rule under it.

    python3 tools/gen_logo.py
"""
import json
import math
import os

import numpy as np

H = 28          # cap height in cells
DEPTH = 6
STEM = 6.4      # a stem's width
HAIR = 3.4      # a hairline's width
OUT = os.path.join(os.path.dirname(__file__), "..", "data", "logo_ordan.json")


def seg(px, py, ax, ay, bx, by):
    vx, vy = bx - ax, by - ay
    t = np.clip(((px - ax) * vx + (py - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
    return np.hypot(px - (ax + vx * t), py - (ay + vy * t)), t


def stroke(px, py, a, b, w0, w1=None, flare=0.0):
    """A stroke from a to b, its width w0 -> w1, flared at both ends (the chisel's entry and exit)."""
    w1 = w0 if w1 is None else w1
    d, t = seg(px, py, *a, *b)
    w = w0 + (w1 - w0) * t
    w = w * (1.0 + flare * (np.clip(1 - t * 6, 0, 1) ** 2 + np.clip(t * 6 - 5, 0, 1) ** 2))
    return d - w / 2, d, w


def serif(px, py, cx, cy, half, up):
    """A wedge serif: a foot as wide as `half` each side at (cx, cy), tapering into the stem (up: it rises from a base)."""
    dy = (py - cy) * (1 if up else -1)
    reach = half * (1.0 - np.clip(dy / 3.2, 0, 1) ** 0.7)
    return (np.abs(px - cx) < reach) & (dy >= 0) & (dy < 3.2)


def letter(ch, w):
    xs = np.arange(w) + 0.5
    ys = np.arange(H) + 0.5
    X, Y = np.meshgrid(xs, ys, indexing="ij")
    solid = np.zeros(X.shape, bool)
    groove_d = np.full(X.shape, 99.0)
    strokes = []
    top, bot = H - 0.0, 0.0
    if ch == "O":
        cx, cy = w / 2, H / 2
        rx, ry = w / 2 - 0.3, H / 2 - 0.3
        # thick at the sides, thin at top and bottom (the stress of a broad chisel)
        a = np.arctan2((Y - cy) / ry, (X - cx) / rx)
        r = np.hypot((X - cx) / rx, (Y - cy) / ry)
        th = (HAIR + (STEM - HAIR) * np.abs(np.cos(a))) / ((rx + ry) / 2)
        solid |= (r < 1.0) & (r > 1.0 - th)
        groove_d = np.minimum(groove_d, np.abs(r - (1.0 - th / 2)) * (rx + ry) / 2)
    else:
        if ch == "R":
            strokes = [((3.2, bot), (3.2, top), STEM),
                       ((3.2, top - HAIR / 2), (w - 9.5, top - HAIR / 2), HAIR),
                       ((3.2, 13.0), (w - 9.5, 13.0), HAIR),
                       ((w - 6.0, 8.0), (w - 2.2, bot + 0.6), STEM * 0.95)]
            bowl_c = (w - 9.5, (top - HAIR / 2 + 13.0) / 2)
            ry = (top - HAIR / 2 - 13.0) / 2
            a = np.arctan2(Y - bowl_c[1], X - bowl_c[0])
            rr = np.hypot((X - bowl_c[0]) / 6.4, (Y - bowl_c[1]) / ry)
            th = (HAIR + (STEM - HAIR) * np.abs(np.cos(a))) / ((6.4 + ry) / 2)
            m = (X >= bowl_c[0]) & (rr < 1.0) & (rr > 1.0 - th)
            solid |= m
            groove_d = np.where(X >= bowl_c[0], np.minimum(groove_d, np.abs(rr - (1.0 - th / 2)) * (6.4 + ry) / 2), groove_d)
            strokes.append(((w - 9.5, 13.0), (w - 6.0, 8.0), STEM * 0.8))
        elif ch == "D":
            strokes = [((3.2, bot), (3.2, top), STEM),
                       ((3.2, top - HAIR / 2), (w - 12.0, top - HAIR / 2), HAIR),
                       ((3.2, bot + HAIR / 2), (w - 12.0, bot + HAIR / 2), HAIR)]
            c = (w - 12.0, H / 2)
            rx, ry = 11.0, H / 2 - HAIR / 4
            a = np.arctan2(Y - c[1], X - c[0])
            rr = np.hypot((X - c[0]) / rx, (Y - c[1]) / ry)
            th = (HAIR + (STEM - HAIR) * np.abs(np.cos(a))) / ((rx + ry) / 2)
            m = (X >= c[0]) & (rr < 1.0) & (rr > 1.0 - th)
            solid |= m
            groove_d = np.where(X >= c[0], np.minimum(groove_d, np.abs(rr - (1.0 - th / 2)) * (rx + ry) / 2), groove_d)
        elif ch == "A":
            strokes = [((2.4, bot), (w / 2 - 0.4, top), HAIR),
                       ((w / 2 + 0.4, top), (w - 2.4, bot), STEM),
                       ((w * 0.27, 8.5), (w * 0.73, 8.5), HAIR)]
            solid |= (np.abs(X - w / 2) < 2.4) & (Y > top - 1.6)
        elif ch == "N":
            strokes = [((3.0, bot), (3.0, top), HAIR),
                       ((w - 3.0, bot), (w - 3.0, top), HAIR),
                       ((3.0, top), (w - 3.0, bot), STEM)]
        for a_, b_, wd in strokes:
            sd, d, ww = stroke(X, Y, a_, b_, wd, flare=0.25)
            solid |= sd < 0
            groove_d = np.where(sd < 0, np.minimum(groove_d, d), groove_d)
        # wedge serifs at the stems' ends
        ends = {"R": [(3.2, bot, True), (3.2, top, False), (w - 2.2, bot, True)],
                "D": [(3.2, bot, True), (3.2, top, False)],
                "A": [(2.4, bot, True), (w - 2.4, bot, True)],
                "N": [(3.0, bot, True), (w - 3.0, top, False), (3.0, top, False)]}[ch]
        for ex, ey, up in ends:
            solid |= serif(X, Y, ex, ey if up else ey, 4.6, up)
    solid &= (Y >= 0) & (Y < H)
    groove = solid & (groove_d < 0.75)
    cells = []
    for i in range(X.shape[0]):
        for j in range(X.shape[1]):
            if not solid[i, j]:
                continue
            # the bevel: a cell on the letter's edge is one cell shallower at its face
            edge = any(not (0 <= i + di < X.shape[0] and 0 <= j + dj < X.shape[1] and solid[i + di, j + dj]) for di, dj in ((1, 0), (-1, 0), (0, 1), (0, -1)))
            for z in range(DEPTH):
                face = z == DEPTH - 1
                if edge and face:
                    continue
                role = 0
                if groove[i, j] and z >= DEPTH - 2:
                    if face:
                        continue        # (the groove is cut into the face: its floor holds the light)
                    role = 1
                elif edge and z == DEPTH - 2:
                    role = 2
                cells.append([i, j, z, role])
    return cells


def mark(w):
    """The academy mark (a ring with a small diamond at its heart) on a thin carved rule under the word. (The stroke up
    through the ring's top is left out here: on the title, alone and lit, ring-and-stroke read as a power button.)"""
    cells = []
    for i in range(w):
        x = i + 0.5 - w / 2
        if abs(x) < w / 2 - 1 and abs(x) > 7:
            for z in range(3):
                cells.append([i, 0, z, 1 if z == 2 and abs(x) < w / 2 - 6 else 0])
    for i in range(-6, 7):
        for j in range(-6, 7):
            r = math.hypot(i, j)
            if abs(r - 4.2) < 0.9 or abs(i) + abs(j) <= 2:
                for z in range(3):
                    cells.append([w // 2 + i, j, z, 1 if z == 2 else 0])
    return cells


def main():
    widths = {"O": 26, "R": 24, "D": 25, "A": 26, "N": 25}
    gap = 4
    x0 = 0
    letters = []
    for ch in "ORDAN":
        w = widths[ch]
        letters.append({"ch": ch, "x0": x0, "w": w, "cells": letter(ch, w)})
        x0 += w + gap
    total = x0 - gap
    out = {"_about": "The ORDAN logo, generated by tools/gen_logo.py (title_and_maker.md 2.2). Cells [x, y, z, role]: role 0 "
                     "stone, 1 groove (light), 2 bevel; y up, z toward the viewer.", "h": H, "depth": DEPTH, "w": total,
           "letters": letters, "mark": {"w": total, "y": -9, "cells": mark(total)}}
    with open(OUT, "w") as f:
        json.dump(out, f, separators=(",", ":"))
    n = sum(len(l["cells"]) for l in letters)
    print("logo: %d x %d cells, %d letter cells, %d mark cells -> %s" % (total, H, n, len(out["mark"]["cells"]), OUT))


if __name__ == "__main__":
    main()
