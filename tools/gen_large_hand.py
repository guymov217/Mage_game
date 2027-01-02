#!/usr/bin/env python3
"""A wizard's hand for when it is made large (GrowingWizard.hand): its own finer model, in cells as fine as his body's
are once it is five and a half times its size. -> data/large_hand.json

Fifteen pieces on their joints (the palm with the wrist and the ball of the thumb, the thumb's two, three of each
finger), each closed by itself, so that a bent joint never opens. The left hand, about its wrist: the fingers down (-y),
the palm toward -x, the thumb toward +z; the right one is its mirror (scripts/ordan/large_hand.gd).
A cell: where it is, which way the flesh faces there, how much lighter, redder or darker than his own skin it is, and
which of its sides are seen. The wrist's cut end is flesh and two bones (a colour of its own, not his skin's)."""
import base64
import json
import os
import numpy as np

CELL = 0.0026
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
V = lambda *a: np.array(a, float)

# name, its knuckle, how far it spreads from the others at rest (deg), lengths, radii at the three joints and the tip
FINGERS = [
    ("index", V(0.003, -0.088, 0.0305), 5.0, [0.046, 0.029, 0.025], [0.0110, 0.0101, 0.0093, 0.0080]),
    ("middle", V(0.004, -0.092, 0.0100), 0.0, [0.050, 0.032, 0.026], [0.0114, 0.0104, 0.0095, 0.0082]),
    ("ring", V(0.003, -0.088, -0.0105), -5.0, [0.047, 0.030, 0.025], [0.0108, 0.0098, 0.0090, 0.0078]),
    ("little", V(0.001, -0.080, -0.0300), -12.0, [0.037, 0.024, 0.022], [0.0097, 0.0087, 0.0080, 0.0070]),
]
THUMB = (V(-0.007, -0.046, 0.046), V(-0.28, -0.66, 0.70), V(0.62, 0.30, 0.72), [0.039, 0.033], [0.0138, 0.0126, 0.0106])
WRIST_TOP = 0.024


def capsule(P, a, b, ra, rb):
    d = b - a
    t = np.clip(((P - a) @ d) / (d @ d), 0, 1)
    return np.linalg.norm(P - a - t[..., None] * d, axis=-1) - (ra + (rb - ra) * t)


def blob(P, c, r):
    q = (P - c) / r
    n = np.linalg.norm(q, axis=-1)
    return (n - 1.0) * min(r)


def melt(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0, 1)
    return b * (1 - h) + a * h - k * h * (1 - h)


def noise(shape, seed):
    """Each cell a little its own, and patches a few cells wide."""
    r = np.random.default_rng(seed)
    fine = r.uniform(-1, 1, shape)
    wide = r.uniform(-1, 1, [s // 5 + 3 for s in shape])
    ix = [np.arange(s) / 5.0 for s in shape]
    i0 = [x.astype(int) for x in ix]
    fr = [x - i for x, i in zip(ix, i0)]
    out = np.zeros(shape)
    for dx in (0, 1):
        for dy in (0, 1):
            for dz in (0, 1):
                w = [np.where(d, f, 1 - f) for d, f in zip((dx, dy, dz), fr)]
                out += wide[np.ix_(i0[0] + dx, i0[1] + dy, i0[2] + dz)] * w[0][:, None, None] * w[1][None, :, None] * w[2][None, None, :]
    return fine, out


def near(x, at, w):
    return np.exp(-((x - at) / w) ** 2)


def line(P, pts, w):
    """How near a crease drawn through `pts` (y, z) of the palm."""
    d = np.full(P.shape[:-1], 1e9)
    Q = P[..., 1:]
    for a, b in zip(pts[:-1], pts[1:]):
        a, b = np.array(a), np.array(b)
        e = b - a
        t = np.clip(((Q - a) @ e) / (e @ e), 0, 1)
        d = np.minimum(d, np.linalg.norm(Q - a - t[..., None] * e, axis=-1))
    return d < w


def curve(p0, p1, p2, n=10):
    p0, p1, p2 = map(np.array, (p0, p1, p2))
    return [tuple((1 - t) ** 2 * p0 + 2 * t * (1 - t) * p1 + t * t * p2) for t in np.linspace(0, 1, n)]


def piece(lo, hi, sdf, paint, seed, own=None):
    n = [int(np.ceil((h - l) / CELL)) for l, h in zip(lo, hi)]
    ax = [l + (np.arange(k) + 0.5) * CELL for l, k in zip(lo, n)]
    P = np.stack(np.meshgrid(*ax, indexing="ij"), -1)
    D = sdf(P)
    full = np.pad(D < 0, 1)
    sides = np.zeros(D.shape, int)
    for i, (axis, step) in enumerate([(0, 1), (0, -1), (1, 1), (1, -1), (2, 1), (2, -1)]):
        sides |= (~np.roll(full, -step, axis)[1:-1, 1:-1, 1:-1]).astype(int) << i
    seen = (D < 0) & (sides > 0)
    G = np.stack(np.gradient(D, CELL), -1)
    G /= np.linalg.norm(G, axis=-1, keepdims=True) + 1e-9
    fine, wide = noise(D.shape, seed)
    C = paint(P, G) * (1 + 0.045 * fine + 0.05 * wide)[..., None]
    C[..., 1] *= 1 - 0.025 * wide           # (patches a little redder)
    C[..., 2] *= 1 - 0.04 * wide
    mine = np.zeros(D.shape, bool) if own is None else own(P, C)
    idx = np.argwhere(seen)
    buf = np.zeros((len(idx), 11), np.uint8)
    buf[:, :3] = idx
    buf[:, 3:6] = np.clip(np.round(G[seen] * 127), -127, 127).astype(np.int8).view(np.uint8)
    buf[:, 6:9] = np.clip(np.round(C[seen] * 127.5), 0, 255)      # (0..2 times his skin; or a colour, 0..2)
    buf[:, 9] = sides[seen]
    buf[:, 10] = mine[seen]
    return {"lo": [round(float(v), 5) for v in lo], "n": len(idx), "cells": base64.b64encode(buf.tobytes()).decode()}


def digit(length, ra, rb, last, seed, thumb=False):
    """One bone's length of a finger: its joint at the origin, along -y, the nail's side +x."""
    end = -(length - (rb if last else 0.0))
    nail_y = (-length + 0.0015, -length + (0.0165 if thumb else 0.0135))

    def sdf(P):
        d = capsule(P, V(0, 0, 0), V(0, end, 0), ra, rb)
        d = melt(d, blob(P, V(ra * 0.28, 0, 0), V(ra * 0.92, ra * 1.0, ra * 1.02)), 0.003)        # the knuckle
        mid = end * 0.5
        d = melt(d, blob(P, V(-ra * 0.32, mid, 0), V(ra * 0.86, abs(end) * 0.42, ra * 0.92)), 0.004)   # the pad between
        if last:
            d = melt(d, blob(P, V(-rb * 0.25, end * 0.92, 0), V(rb * 0.95, rb * 1.35, rb * 1.06)), 0.003)
            y = P[..., 1]
            plate = np.maximum.reduce([np.abs(P[..., 2]) - rb * 0.74, y - nail_y[1], nail_y[0] - y,
                                       np.abs(P[..., 0] - rb * 0.80 + (P[..., 2] / rb) ** 2 * rb * 0.30) - CELL * 0.95])
            d = np.minimum(d, plate)
        return d

    def paint(P, G):
        x, y, z = P[..., 0], P[..., 1], P[..., 2]
        back = np.clip(G[..., 0], 0, 1)
        front = np.clip(-G[..., 0], 0, 1)
        C = np.ones(P.shape)
        C += front[..., None] * V(0.10, 0.06, 0.05)
        C *= 1 - (back * near(y, 0, ra * 0.8))[..., None] * V(0.03, 0.10, 0.11)         # the knuckle, redder
        for k in (-0.55, 0.0, 0.55):                                                     # and its folds
            C[(back > 0.45) & (np.abs(y - k * ra) < CELL * 0.5)] *= 0.87
        for k in ((0.0, -0.3) if not last else (0.0,)):
            C[(front > 0.30) & (np.abs(y - k * ra) < CELL * 0.5)] *= 0.66                # where it bends
        if last:
            C *= 1 - (front * near(y, end, rb * 1.2))[..., None] * V(0.0, 0.10, 0.10)
            nail = (back > 0.2) & (x > rb * 0.42) & (np.abs(z) < rb * 0.74) & (y < nail_y[1]) & (y > nail_y[0] - CELL)
            rim = (back > 0.2) & (x > rb * 0.3) & (np.abs(z) < rb * 0.98) & (y < nail_y[1] + CELL) & (y > nail_y[0]) & ~nail
            C[rim] *= 0.70
            C[nail] = V(1.26, 1.12, 1.10)
            C[nail & (y > nail_y[1] - CELL * 1.6) & (np.abs(z) < rb * 0.45)] = V(1.42, 1.34, 1.32)
            C[nail & (y < nail_y[0] + CELL * 1.0)] = V(1.52, 1.50, 1.44)
        return C

    r = max(ra, rb) * 1.5
    return piece(V(-r, -length - 0.004, -r), V(r, ra * 1.25, r), sdf, paint, seed)


def palm():
    base = THUMB[0]

    def sdf(P):
        d = np.full(P.shape[:-1], 1.0)
        for name, k, _s, _l, r in FINGERS:
            w = V(-0.001, -0.010, k[2] * 0.52)
            d = melt(d, capsule(P, w, k, 0.0150, r[0] * 1.12), 0.010)
        d = melt(d, capsule(P, V(-0.006, -0.020, 0.018), base, 0.0165, THUMB[4][0] * 1.06), 0.012)     # the thumb's root
        d = melt(d, blob(P, V(-0.0135, -0.037, 0.0235), V(0.0125, 0.027, 0.0175)), 0.008)             # its ball
        d = melt(d, blob(P, V(-0.0110, -0.043, -0.0240), V(0.0110, 0.033, 0.0135)), 0.008)            # the edge's
        d = melt(d, blob(P, V(-0.0075, -0.081, 0.002), V(0.0095, 0.010, 0.0370)), 0.007)              # under the fingers
        d = melt(d, capsule(P, V(0.001, -0.085, 0.030), V(-0.005, -0.056, 0.046), 0.0055, 0.0065), 0.012)   # the web
        # The wrist: as thick as a wrist below, narrower up in the sleeve, its end closed.
        t = np.clip((P[..., 1] + 0.006) / (WRIST_TOP + 0.006), 0, 1)
        rz, rx = 0.0215 - 0.0095 * t, 0.0165 - 0.0060 * t
        q = np.sqrt(((P[..., 2] + 0.002) / rz) ** 2 + (P[..., 0] / rx) ** 2)
        wrist = np.maximum((q - 1) * 0.5 * (rx + rz), np.maximum(-P[..., 1] - 0.020, P[..., 1] - WRIST_TOP))
        d = np.where(P[..., 1] > 0.004, wrist, melt(d, wrist, 0.010))
        d = np.minimum(np.where(P[..., 1] > WRIST_TOP, 1.0, d), 1.0)
        for name, k, _s, _l, r in FINGERS:                                                           # the sinews
            a = V(0.0125, -0.016, k[2] * 0.42)
            d = melt(d, capsule(P, a, k + V(r[0] * 0.62, 0.004, 0), 0.0030, 0.0032), 0.004)
            d = melt(d, blob(P, k + V(r[0] * 0.45, 0, 0), V(r[0] * 0.95, r[0] * 1.05, r[0] * 1.02)), 0.003)
        d = melt(d, blob(P, V(0.009, 0.001, -0.016), V(0.0075, 0.008, 0.0065)), 0.004)                 # the wrist's bone
        return d

    heart = curve((-0.064, -0.041), (-0.078, -0.004), (-0.083, 0.021))
    head = curve((-0.050, -0.036), (-0.056, 0.000), (-0.071, 0.037))
    life = curve((-0.070, 0.037), (-0.046, 0.001), (-0.013, 0.006))
    fate = curve((-0.020, -0.002), (-0.045, -0.006), (-0.070, 0.006))

    def paint(P, G):
        back = np.clip(G[..., 0], 0, 1)
        front = np.clip(-G[..., 0], 0, 1)
        C = np.ones(P.shape)
        C += front[..., None] * V(0.11, 0.06, 0.05)
        for name, k, _s, _l, r in FINGERS:
            near_k = np.exp(-(((P[..., 1] - k[1]) ** 2 + (P[..., 2] - k[2]) ** 2) / (r[0] * 0.95) ** 2))
            C *= 1 - (back * near_k)[..., None] * V(0.04, 0.13, 0.14)
            between = back * np.exp(-((P[..., 2] - k[2] * 0.9) / 0.0028) ** 2) * (P[..., 1] > k[1] + 0.012) * (P[..., 1] < -0.02)
            C *= 1 + between[..., None] * 0.07
            C[(back > 0.4) & (np.abs(P[..., 1] - k[1] - 0.003) < CELL * 0.5) & (np.abs(P[..., 2] - k[2]) < r[0] * 0.7)] *= 0.82
        ball = np.exp(-(((P[..., 1] + 0.037) / 0.022) ** 2 + ((P[..., 2] - 0.0235) / 0.015) ** 2))
        C *= 1 - (front * ball)[..., None] * V(0.0, 0.07, 0.08)
        for pts, w, k in ((heart, 0.66, 0.60), (head, 0.62, 0.62), (life, 0.70, 0.58), (fate, 0.5, 0.78)):
            C[(front > 0.25) & line(P, pts, CELL * w)] *= k
        for y in (-0.006, -0.001):                                                                     # the wrist's two folds
            C[(front > 0.3) & (np.abs(P[..., 1] - y) < CELL * 0.5)] *= 0.70
        return C

    def own(P, C):
        """The cut end up in the sleeve: skin round it, flesh, the two bones."""
        top = P[..., 1] > WRIST_TOP - CELL
        q = np.sqrt((P[..., 2] + 0.002) ** 2 + P[..., 0] ** 2)
        bone = np.minimum(np.hypot(P[..., 2] - 0.0035, P[..., 0]), np.hypot(P[..., 2] + 0.0065, P[..., 0])) < 0.0036
        inside = top & (q < 0.0095)
        C[inside] *= V(0.55, 0.07, 0.06)
        C[inside & bone] = V(0.93, 0.89, 0.80)
        return inside

    return piece(V(-0.032, -0.108, -0.046), V(0.024, WRIST_TOP + CELL, 0.066), sdf, paint, 7, own)


def main():
    pieces = [dict(palm(), name="palm", on=-1, at=[0, 0, 0], spread=0.0, length=0.088, r=0.02)]
    at, way, back, ls, rs = THUMB
    y = -way / np.linalg.norm(way)
    x = back - (back @ y) * y
    x /= np.linalg.norm(x)
    z = np.cross(x, y)
    on = 0
    for i in range(2):
        pieces.append(dict(digit(ls[i], rs[i], rs[i + 1], i == 1, 20 + i, True), name="thumb%d" % (i + 1), on=on, spread=0.0,
                           at=[float(v) for v in (at if i == 0 else V(0, -ls[0], 0))], length=ls[i], r=rs[i],
                           **({"basis": [round(float(v), 5) for v in np.concatenate([x, y, z])]} if i == 0 else {})))
        on = len(pieces) - 1
    for f, (name, k, spread, ls, rs) in enumerate(FINGERS):
        on = 0
        for i in range(3):
            pieces.append(dict(digit(ls[i], rs[i], rs[i + 1], i == 2, 30 + f * 3 + i), name="%s%d" % (name, i + 1), on=on,
                               at=[float(v) for v in (k if i == 0 else V(0, -ls[i - 1], 0))], spread=spread if i == 0 else 0.0, length=ls[i], r=rs[i]))
            on = len(pieces) - 1
    out = {"cell": CELL, "pieces": pieces}
    with open(os.path.join(ROOT, "data", "large_hand.json"), "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    print(sum(p["n"] for p in pieces), "cells", os.path.getsize(os.path.join(ROOT, "data", "large_hand.json")), "bytes")


if __name__ == "__main__":
    main()
