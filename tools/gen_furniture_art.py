"""The social courts' breakable furniture (scripts/ordan/maps/party_furniture.gd): a tea table and a study cabinet.

    python3 tools/gen_furniture_art.py          # both
    python3 tools/gen_furniture_art.py tea      # one

Each model is sculpted once, joint by joint: every cell remembers which joint it belongs to. The whole model
(art/voxel/party_<kind>.glb), its pieces (party_<kind>_chunks.glb) and the pieces' solids (party_<kind>_hulls.json) are all cut
from that one sculpture, so a plank in the air is the plank that lay on the table. 2 cm voxels, front +Z, feet at y = 0.

A piece's node name carries what scripts/game/breakable.gd reads (`c08_l4_g0_n5` piece, litres, on the ground, neighbours), and
`_z<joint>` what the furniture's own script asks for ("zpot"; a z, so that no reader of l, g or n takes it for a number).
"""
import json
import math
import os
import sys

import numpy as np
from scipy.spatial import ConvexHull

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, pack, tint, vnoise  # noqa: E402
import gen_env_art  # noqa: E402,F401  (registers the environment's own surfaces: brass, lamp...)

OUT = os.path.join(os.path.dirname(__file__), "..", "art", "voxel")
VS = 0.02

OAK = (0.60, 0.33, 0.17)
HONEY = (0.74, 0.45, 0.22)
BARK = (0.36, 0.18, 0.12)
WALNUT = (0.27, 0.14, 0.12)
BRASS = (0.93, 0.70, 0.32)
TEAL = (0.10, 0.47, 0.50)
DEEP = (0.06, 0.29, 0.36)
CREAM = (0.97, 0.92, 0.80)
BLUE = (0.15, 0.32, 0.62)
TEA = (0.52, 0.22, 0.07)
RUBY = (0.72, 0.15, 0.18)
INK = (0.22, 0.16, 0.18)
LEATHER = [(0.68, 0.20, 0.20), (0.13, 0.50, 0.47), (0.17, 0.27, 0.56), (0.80, 0.44, 0.18), (0.48, 0.24, 0.45), (0.24, 0.47, 0.60), (0.36, 0.46, 0.20)]


class Joints:
    """A sculpture whose cells know their joint."""

    def __init__(self, lo, hi):
        self.s = V.Sculpt(VS, lo, hi)
        self.lab = np.zeros(self.s.shape, np.int32)
        self.names = []
        self.x, self.y, self.z = np.broadcast_arrays(*self.s.grids())

    def part(self, name):
        if name not in self.names:
            self.names.append(name)
        return self.names.index(name) + 1

    def put(self, name, mask, col):
        """Fills `mask` for the joint `name`. A cell another joint already took stays that joint's (two solids never share a cell)."""
        k = self.part(name)
        mask = mask & ((self.lab == 0) | (self.lab == k))
        self.s.put(mask, col)
        self.lab[mask] = k

    def ink(self, name, mask, col):
        self.s.recolor(mask & (self.lab == self.part(name)), col)

    def box(self, name, a, b, col):
        self.put(name, self.s.box_mask(a, b), col)


def wood(base, along, seed, var=0.05):
    """One board: long soft lanes of grain along it, each lane one shade (so the quads still merge)."""
    def f(ix, iy, iz, x, y, z):
        i = [ix, iy, iz]
        p = [x, y, z]
        a, b = [k for k in (0, 1, 2) if k != along]
        run = np.floor(p[along] / 0.18 + 3.0 * hash3(i[a], i[b], 0, seed)).astype(np.int64)
        lane = hash3(i[a], i[b], run, seed + 1)
        c = tint(base, var, lane)
        c[lane < 0.16] *= 0.84
        return pack("wood", c)
    return f


def lathe(j, name, c, rows, y0, y1, col, inner=None):
    """A turned solid round the vertical through c: `rows` [(t, r), ...]; `inner` a radius to leave empty (a cup)."""
    ts, rs = [r[0] for r in rows], [r[1] for r in rows]
    t = (j.y - y0) / (y1 - y0)
    r = np.interp(t, ts, rs)
    d = np.hypot(j.x - c[0], j.z - c[1])
    m = (d < r) & (t >= 0) & (t < 1)
    if inner is not None:
        m &= d >= r - inner
    j.put(name, m, col)
    return d, t


def board(j, nm, half, i, a, b, run, edge):
    """One half of board `i` of the table (z from a to b): its top, moulding, share of the apron and of the runner."""
    x, y, z = j.x, j.y, j.z
    run = run & half
    j.put(nm, run & (y >= 0.88) & (y < 0.92), wood(HONEY if i != 1 else (0.68, 0.40, 0.20), 0, 31 + i))
    j.put(nm, run & (y >= 0.86) & (y < 0.88) & (edge < -0.02), wood(BARK, 0, 41 + i))
    arch = 0.76 + 0.05 * np.abs(np.cos(x * math.pi / 0.32))
    if i != 1:
        face = np.abs(np.abs(z) - 0.35) < 0.02
        j.put(nm, run & face & (np.abs(x) < 0.56) & (y >= arch) & (y < 0.86), wood(OAK, 0, 51 + i))
        j.ink(nm, face & (np.abs(y - 0.83) < 0.012) & (np.abs(np.mod(x + 0.08, 0.16) - 0.08) < 0.012), pack("brass", BRASS))
    side = np.abs(np.abs(x) - 0.63) < 0.02
    j.put(nm, run & side & (np.abs(z) < 0.27) & (y >= 0.77) & (y < 0.86), wood(OAK, 2, 61 + i))
    # The dark inlay near the board's edge.
    j.ink(nm, run & (y >= 0.90) & (np.abs(edge + 0.05) < 0.011), pack("wood", BARK))
    # The runner: teal, gold braid, a woven row of diamonds; it hangs over the front and the back, with tassels.
    cloth = (np.abs(x) < 0.22)
    top = cloth & run & (y >= 0.92) & (y < 0.94)
    hang = np.zeros_like(top)
    if i != 1:
        hang = cloth & (np.abs(np.abs(z) - 0.43) < 0.011) & (np.sign(z) == np.sign(a + b)) & (y >= 0.74 + 0.02 * (np.mod(np.floor(x / 0.02), 4) == 0)) & (y < 0.94)
    fold = lambda ix, iy, iz, X, Y, Z: pack("cloth", tint(TEAL, 0.05, hash3(ix // 3, 0, iz // 5, 71)))
    j.put(nm, top | hang, fold)
    rug = top | hang
    j.ink(nm, rug & (np.abs(np.abs(x) - 0.19) < 0.011), pack("cloth", BRASS))
    j.ink(nm, rug & (np.abs(x) < 0.16) & (np.abs(np.abs(np.mod(z + 0.07, 0.14) - 0.07) + np.abs(np.mod(x + 0.07, 0.14) - 0.07) - 0.05) < 0.012), pack("cloth", (0.93, 0.80, 0.52)))
    j.ink(nm, hang & (y < 0.80), pack("cloth", BRASS))


def tea():
    j = Joints((-0.80, 0.0, -0.50), (0.80, 1.40, 0.50))
    x, y, z = j.x, j.y, j.z
    # Four turned legs: a foot, a long vase, rings of brass, a square block under the apron.
    for i in range(4):
        lx, lz = (0.60 if i % 2 else -0.60), (0.32 if i >= 2 else -0.32)
        nm = "leg%d" % i
        lathe(j, nm, (lx, lz), [(0, 0.05), (0.05, 0.06), (0.09, 0.034), (0.16, 0.034), (0.30, 0.058), (0.46, 0.062), (0.66, 0.040), (0.86, 0.034), (0.92, 0.055), (1, 0.055)], 0.0, 0.70, wood(OAK, 1, 11 + i))
        for ry in (0.08, 0.60):
            j.put(nm, (np.hypot(x - lx, z - lz) < 0.058) & (np.abs(y - ry) < 0.012), pack("brass", BRASS))
        j.box(nm, (lx - 0.06, 0.70, lz - 0.06), (lx + 0.06, 0.86, lz + 0.06), wood(BARK, 1, 21 + i))
    # Three boards, a moulded edge a step in below them, and the apron cut in shallow arches.
    edge = np.maximum(np.abs(x) - 0.72, np.abs(z) - 0.42)
    corner = np.hypot(np.maximum(np.abs(x) - 0.62, 0), np.maximum(np.abs(z) - 0.32, 0))
    for i in range(3):
        a, b = [(-0.42, -0.14), (-0.14, 0.14), (0.14, 0.42)][i]
        run = (z >= a) & (z < b) & (corner < 0.105)
        # A board gives across its grain where the runner ends: its two halves meet in a ragged tooth, each its own joint.
        tooth = 0.27 * (1 if i % 2 else -1) + 0.06 * (hash3(np.floor(z / 0.04).astype(np.int64), 0, 0, 81 + i) - 0.5) + 0.02 * (np.mod(np.floor(z / 0.02), 2))
        for nm, half in (("plank%da" % i, x < tooth), ("plank%db" % i, x >= tooth)):
            board(j, nm, half, i, a, b, run, edge)
    # The teapot: a foot, a round belly, a shoulder, a lid with its knob; a looped handle and an upswept spout.
    px, pz, y0 = 0.0, -0.04, 0.94
    china = pack("marble", CREAM)
    d, t = lathe(j, "pot", (px, pz), [(0, 0.085), (0.05, 0.085), (0.09, 0.105), (0.28, 0.165), (0.45, 0.182), (0.60, 0.170), (0.74, 0.120), (0.78, 0.095), (0.80, 0.112), (0.86, 0.105), (0.93, 0.055), (0.95, 0.024), (1, 0.034)], y0, y0 + 0.36, china)
    pot = j.lab == j.part("pot")
    j.ink("pot", pot & (t > 0.30) & (t < 0.56), pack("marble", TEAL))
    j.ink("pot", pot & (((t > 0.24) & (t < 0.30)) | ((t > 0.56) & (t < 0.62))), pack("brass", BRASS))
    ang = np.arctan2(z - pz, x - px)
    star = np.abs(np.mod(ang + math.pi / 8, math.pi / 4) - math.pi / 8) * 0.18 + np.abs(y - (y0 + 0.155))
    j.ink("pot", pot & (star < 0.034), pack("marble", CREAM))
    j.ink("pot", pot & ((t < 0.07) | ((t > 0.79) & (t < 0.84)) | (t > 0.94)), pack("brass", BRASS))
    ring = np.abs(np.hypot((x + 0.215) / 1.0, (y - (y0 + 0.185)) / 1.15) - 0.088)
    j.put("pot", (np.hypot(ring, z - pz) < 0.021) & (x < -0.12), pack("marble", BLUE))
    spout = [(0.13, 0.10, 0.040), (0.20, 0.12, 0.034), (0.245, 0.17, 0.030), (0.265, 0.23, 0.027), (0.30, 0.275, 0.024)]
    for (ax, ay, ar), (bx, by, br) in zip(spout[:-1], spout[1:]):
        j.put("pot", j.s.seg_mask((ax, y0 + ay, pz), (bx, y0 + by, pz), (ar + br) * 0.5), china)
    j.put("pot", j.s.seg_mask((0.285, y0 + 0.262, pz), (0.31, y0 + 0.285, pz), 0.030), pack("brass", BRASS))
    # Two cups on their saucers, with tea in them.
    for sd, nm in ((-1, "cup"), (1, "saucer")):
        cx, cz = sd * 0.46, 0.14 if sd < 0 else 0.02
        lathe(j, nm, (cx, cz), [(0, 0.075), (0.5, 0.115), (1, 0.115)], 0.92, 0.96, china)
        j.ink(nm, (np.hypot(x - cx, z - cz) > 0.095), pack("marble", BLUE))
        lathe(j, nm, (cx, cz), [(0, 0.040), (0.35, 0.062), (1, 0.078)], 0.96, 1.08, china)
        r = np.hypot(x - cx, z - cz)
        j.ink(nm, (np.abs(y - 1.03) < 0.011) & (r < 0.09), pack("marble", BLUE if sd < 0 else RUBY))
        j.ink(nm, (y > 1.06) & (r < 0.058), pack("marble", TEA))
        loop = np.abs(np.hypot(x - (cx + sd * 0.085), y - 1.02) - 0.036)
        j.put(nm, (np.hypot(loop, z - cz) < 0.015) & (r > 0.06), pack("marble", BLUE if sd < 0 else RUBY))
    # A candle in a brass dish: the light it is seen by (the game hangs a small warm lamp here).
    cx, cz = 0.32, -0.24
    lathe(j, "candle", (cx, cz), [(0, 0.05), (0.4, 0.07), (1, 0.075)], 0.92, 0.96, pack("brass", BRASS))
    j.put("candle", (np.hypot(x - cx, z - cz) < 0.032) & (y >= 0.96) & (y < 1.10 + 0.02 * (x > cx)), pack("plaster", (0.96, 0.88, 0.70)))
    j.put("candle", (np.hypot(x - cx, z - cz) < 0.031 - 0.25 * np.abs(y - 1.15)) & (y >= 1.10) & (y < 1.22), pack("lamp", (1.0, 0.72, 0.30)))
    return j


def book(j, nm, a, b, ink, along, seed):
    """A closed book: cover, cream page block, raised brass bands. along 1: it stands, spine to +Z; 0: it lies flat, spine to +Z."""
    j.box(nm, a, b, lambda ix, iy, iz, X, Y, Z: pack("cloth", tint(ink, 0.05, hash3(ix // 2, iy // 6, 0, seed))))
    s = j.s
    if along == 1:
        j.ink(nm, s.box_mask((a[0] + 0.019, b[1] - 0.021, a[2]), (b[0] - 0.019, b[1], b[2] - 0.03)), pack("plaster", CREAM))
        h = b[1] - a[1]
        for f in (0.14, 0.80):
            j.ink(nm, s.box_mask((a[0], a[1] + f * h - 0.011, b[2] - 0.03), (b[0], a[1] + f * h + 0.011, b[2] + 1)), pack("brass", BRASS))
        if seed % 2 == 0:
            j.ink(nm, s.box_mask((a[0] + 0.021, a[1] + 0.42 * h, b[2] - 0.03), (b[0] - 0.021, a[1] + 0.60 * h, b[2] + 1)), pack("cloth", (0.94, 0.80, 0.50)))
    else:
        j.ink(nm, s.box_mask((a[0], a[1] + 0.019, a[2]), (b[0], b[1] - 0.019, b[2] - 0.05)), pack("plaster", CREAM))
        w = b[0] - a[0]
        for f in (0.15, 0.85):
            j.ink(nm, s.box_mask((a[0] + f * w - 0.02, a[1], b[2] - 0.03), (a[0] + f * w + 0.02, b[1], b[2] + 1)), pack("brass", BRASS))


def study():
    j = Joints((-0.80, 0.0, -0.32), (0.80, 2.24, 0.36))
    x, y, z = j.x, j.y, j.z
    s = j.s
    for sd, nm in ((-1, "postl"), (1, "postr")):
        m = (x * sd >= 0.60) & (x * sd < 0.70) & (z >= -0.26) & (z < 0.22) & (y >= 0.0) & (y < 1.88)
        j.put(nm, m, wood(OAK, 1, 101))
        # The sides: two sunk panels. The front: a fluted pilaster on a block, under a capital.
        sunk = m & (x * sd > 0.68) & (z > -0.18) & (z < 0.14) & (((y > 0.24) & (y < 0.86)) | ((y > 0.98) & (y < 1.70)))
        s.c[sunk] = 0
        j.lab[sunk] = 0
        j.ink(nm, (x * sd > 0.66) & (z > -0.18) & (z < 0.14) & (((y > 0.24) & (y < 0.86)) | ((y > 0.98) & (y < 1.70))), wood(BARK, 1, 103))
        pil = (x * sd >= 0.58) & (x * sd < 0.72) & (z >= 0.18) & (z < 0.26)
        j.put(nm, pil & (y >= 0.0) & (y < 1.88), wood(HONEY, 1, 105))
        flute = (z > 0.24) & (y > 0.24) & (y < 1.68) & ((np.abs(x * sd - 0.63) < 0.011) | (np.abs(x * sd - 0.67) < 0.011))
        s.c[flute & (j.lab == j.part(nm))] = 0
        j.lab[flute] = 0
        j.ink(nm, pil & (z > 0.21) & (y > 0.24) & (y < 1.68) & (np.abs(x * sd - 0.65) < 0.04) & (z < 0.24), wood(BARK, 1, 107))
        for ya, yb, g in ((0.0, 0.16, 0.02), (1.78, 1.88, 0.02)):
            j.box(nm, (min(sd * 0.56, sd * 0.74), ya, 0.16), (max(sd * 0.56, sd * 0.74), yb, 0.28), wood(OAK, 0, 109))
        for yy in (0.17, 0.21, 1.73, 1.77):
            j.put(nm, (x * sd >= 0.57) & (x * sd < 0.73) & (z >= 0.18) & (z < 0.27) & (np.abs(y - yy) < 0.011), pack("brass", BRASS))
    # The back: narrow walnut boards, each its own shade.
    j.put("back", (np.abs(x) < 0.60) & (z >= -0.26) & (z < -0.20) & (y >= 0.10) & (y < 1.88),
          lambda ix, iy, iz, X, Y, Z: pack("wood", tint(WALNUT, 0.10, hash3(np.floor((X + 0.6) / 0.12).astype(np.int64), 0, 0, 111)) * np.where(np.mod(X + 0.6, 0.12) < 0.02, 0.6, 1.0)[:, None]))
    # The plinth, cut in an arch, and two shelves with a brass rail at their lip.
    j.put("base", (np.abs(x) < 0.60) & (z >= -0.20) & (z < 0.20) & (y >= 0.10) & (y < 0.16), wood(OAK, 0, 113))
    j.put("base", (np.abs(x) < 0.56) & (z >= 0.18) & (z < 0.24) & (y >= 0.02 + 0.08 * np.clip(1.0 - (x / 0.42) ** 2, 0, 1)) & (y < 0.18), wood(HONEY, 0, 115))
    for nm, ya in (("shelf", 0.66), ("rail", 1.26)):
        j.put(nm, (np.abs(x) < 0.60) & (z >= -0.20) & (z < 0.20) & (y >= ya) & (y < ya + 0.04), wood(OAK, 0, 117))
        j.put(nm, (np.abs(x) < 0.58) & (z >= 0.18) & (z < 0.22) & (y >= ya - 0.02) & (y < ya + 0.04), wood(HONEY, 0, 119))
        j.ink(nm, (z > 0.20) & (y > ya + 0.0) & (y < ya + 0.02), pack("brass", BRASS))
        for bx in (-0.5, 0.5):   # carved brackets under it
            j.put(nm, (np.abs(x - bx) < 0.03) & (z >= 0.10) & (z < 0.18) & (y >= ya - 0.02 - (z - 0.10) * 0.0 - 0.06 * (1 - (z - 0.10) / 0.08)) & (y < ya), wood(BARK, 1, 121))
    # The crown: a stepped cornice and an arched pediment with an amber lamp in a brass sun.
    j.put("crown", (np.abs(x) < 0.70) & (z >= -0.26) & (z < 0.26) & (y >= 1.88) & (y < 1.92), wood(BARK, 0, 123))
    j.put("crown", (np.abs(x) < 0.74) & (z >= -0.28) & (z < 0.30) & (y >= 1.92) & (y < 1.96), wood(HONEY, 0, 125))
    j.put("crown", (np.abs(x) < 0.76) & (z >= -0.28) & (z < 0.32) & (y >= 1.96) & (y < 1.98), pack("brass", BRASS))
    j.put("crown", (np.abs(x) < 0.74) & (z >= -0.28) & (z < 0.30) & (y >= 1.98) & (y < 2.00), wood(OAK, 0, 127))
    ped = (z >= 0.18) & (z < 0.26) & (y >= 2.00) & (y < 2.02 + 0.18 * np.clip(np.cos(x * math.pi / 1.16), 0, 1) ** 1.5)
    j.put("crown", ped & (np.abs(x) < 0.58), wood(OAK, 0, 129))
    top = 2.02 + 0.18 * np.clip(np.cos(x * math.pi / 1.16), 0, 1) ** 1.5
    j.put("crown", (z >= 0.16) & (z < 0.28) & (np.abs(x) < 0.60) & (np.abs(y - top) < 0.018), wood(HONEY, 0, 131))
    gr = np.hypot(x, y - 2.09)
    ray = np.mod(np.arctan2(y - 2.09, x) + math.pi / 8, math.pi / 4) - math.pi / 8
    j.put("crown", (z >= 0.24) & (z < 0.28) & (gr < 0.075 + 0.025 * (np.abs(ray) < 0.2)), pack("brass", BRASS))
    j.put("crown", (z >= 0.26) & (z < 0.31) & (gr < 0.046), pack("lamp", (1.0, 0.70, 0.30)))
    for sd in (-1, 1):
        lathe(j, "crown", (sd * 0.66, 0.20), [(0, 0.04), (0.25, 0.025), (0.6, 0.055), (0.85, 0.035), (1, 0.012)], 2.00, 2.14, pack("brass", BRASS))
    # Below: a row of volumes, the last one leaning, beside a pile of lying books with a blue star globe on it. Each its own.
    at = -0.56
    for i, (w, h) in enumerate(((0.14, 0.42), (0.10, 0.34), (0.16, 0.44), (0.12, 0.38))):
        book(j, "bookv%d" % i, (at, 0.16, -0.14 + 0.02 * (i % 2)), (at + w, 0.16 + h, 0.14 - 0.02 * (i % 3 == 1)), LEATHER[(i * 2) % 7], 1, 140 + i)
        at += w
    u = (x - (at + 0.02)) + (y - 0.16) * -0.24
    m = (u >= 0) & (u < 0.10) & (y >= 0.16) & (y < 0.52) & (z >= -0.14) & (z < 0.12)
    j.put("bookv4", m, pack("cloth", LEATHER[4]))
    j.ink("bookv4", m & (z > 0.09) & ((np.abs(y - 0.23) < 0.011) | (np.abs(y - 0.45) < 0.011)), pack("brass", BRASS))
    yy = 0.16
    for i, (w, h) in enumerate(((0.38, 0.10), (0.34, 0.08), (0.30, 0.08))):
        off = (0.0, 0.02, -0.02)[i]
        book(j, "books%d" % i, (0.36 - w / 2 + off, yy, -0.12), (0.36 + w / 2 + off, yy + h, 0.16 - 0.02 * (i % 2)), LEATHER[(i * 3 + 1) % 7], 0, 160 + i)
        yy += h
    j.put("orb", (np.hypot(x - 0.35, z) < 0.045) & (y >= yy) & (y < yy + 0.02), pack("brass", BRASS))
    j.put("orb", j.s.sphere_mask((0.35, yy + 0.09, 0.0), 0.082), pack("marble", BLUE))
    j.ink("orb", (y > yy + 0.02) & (np.abs((y - yy - 0.09) + (x - 0.35) * 0.45) < 0.013), pack("brass", BRASS))
    # Above: a crowded row of tomes of every height.
    at = -0.57
    for i, (w, h) in enumerate(((0.18, 0.46), (0.14, 0.40), (0.16, 0.50), (0.20, 0.44), (0.14, 0.38), (0.16, 0.48), (0.14, 0.42))):
        book(j, "bookt%d" % i, (at, 1.30, -0.16 + 0.02 * (i % 2)), (at + w, 1.30 + h, 0.16 - 0.02 * (i % 3)), LEATHER[(i * 3 + 2) % 7], 1, 180 + i)
        at += w
    # The middle, on show: the great open book leaning back on the shelf, two page blocks curling from the spine.
    k = 0.42
    v = (y - 0.72) * math.cos(k) - (z - 0.14) * math.sin(k)        # up the page
    w = (y - 0.72) * math.sin(k) + (z - 0.14) * math.cos(k)        # out of the page, toward the reader
    ax = np.abs(x)
    nm = "folio"
    clear = (y >= 0.70) & (y < 1.25)
    j.put(nm, clear & (ax < 0.48) & (v >= -0.02) & (v < 0.50) & (w >= -0.05) & (w < 0.0), pack("cloth", BLUE))
    curl = 0.024 + 0.040 * np.clip(np.sin(np.clip(ax / 0.46, 0, 1) * math.pi) ** 0.7, 0, 1)
    page = clear & (ax < 0.45) & (v >= 0.01) & (v < 0.47) & (w >= 0.0) & (w < curl)
    j.put(nm, page, pack("plaster", CREAM))
    j.ink(nm, page & (ax < 0.014), pack("plaster", (0.62, 0.52, 0.40)))
    j.ink(nm, clear & (w < 0.0) & (ax > 0.42) & ((v < 0.05) | (v > 0.44)), pack("brass", BRASS))
    line = np.mod(np.floor(v / 0.02), 2) == 0
    words = hash3(np.floor(x / 0.06).astype(np.int64), np.floor(v / 0.02).astype(np.int64), 0, 199) < 0.78
    j.ink(nm, page & (x < -0.05) & (x > -0.40) & (v > 0.06) & (v < 0.36) & line & words, pack("plaster", INK))
    j.ink(nm, page & (np.abs(x + 0.225) < 0.10) & (np.abs(v - 0.41) < 0.016), pack("plaster", RUBY))
    dr = np.hypot(x - 0.225, v - 0.24)
    rays = np.mod(np.arctan2(v - 0.24, x - 0.225) + math.pi / 6, math.pi / 3) - math.pi / 6
    j.ink(nm, page & (np.abs(dr - 0.13) < 0.012), pack("plaster", BLUE))
    j.ink(nm, page & (dr < 0.12) & (np.abs(rays) * dr < 0.013), pack("plaster", TEAL))
    j.ink(nm, page & (dr < 0.03), pack("plaster", RUBY))
    j.put(nm, clear & (np.abs(x - 0.03) < 0.021) & (v > -0.02) & (v < 0.48) & (w >= curl) & (w < curl + 0.02), pack("cloth", RUBY))
    return j


def export(kind, j):
    name = "party_" + kind
    s, lab = j.s, j.lab
    assert ((s.c != 0) == (lab != 0)).all(), "every cell belongs to a joint"
    tris = V.export(s, os.path.join(OUT, name + ".glb"), name=name)
    # Numbered so that sorting the names keeps the numbers the neighbours are counted by.
    n = len(j.names)
    near = [set() for _ in range(n)]
    for ax in range(3):
        a = np.moveaxis(lab, ax, 0)
        p, q = a[:-1], a[1:]
        m = (p > 0) & (q > 0) & (p != q)
        for u, w in set(zip(p[m].tolist(), q[m].tolist())):
            near[u - 1].add(w - 1)
            near[w - 1].add(u - 1)
    meshes, hulls, table = {}, [], []
    for i, label in enumerate(j.names):
        m = lab == i + 1
        ix = np.nonzero(m)
        lo = [int(a.min()) for a in ix]
        hi = [int(a.max()) + 1 for a in ix]
        sl = tuple(slice(lo[a], hi[a]) for a in range(3))
        sub = V.Sculpt(VS, s.lo + np.array(lo) * VS, s.lo + np.array(hi) * VS)
        own = s.c.copy()
        if label.startswith("plank"):   # the torn end of a board: bare, pale wood
            other = lab == (j.names.index(label[:-1] + ("b" if label[-1] == "a" else "a")) + 1)
            torn = m & (np.roll(other, 1, 0) | np.roll(other, -1, 0) | np.roll(other, 1, 2) | np.roll(other, -1, 2)) & ((own >> 24) == V.MAT_ID["wood"])
            own[torn] = pack("wood", (0.90, 0.70, 0.44))
        sub.c[...] = np.where(m[sl], own[sl], 0)
        prims = V.primitives(V.mesh(sub))
        litres = m.sum() * VS ** 3 * 1000.0
        ground = int(ix[1].min() == 0)
        nb = "-".join(str(k) for k in sorted(near[i])) or "x"
        node = "c%02d_l%d_g%d_n%s_z%s" % (i, max(1, round(litres)), ground, nb, label)
        meshes[node] = {mat: arr for (_g, mat), arr in prims.items()}
        cells = np.stack(ix, 1)
        corners = np.unique(np.concatenate([cells + np.array(o) for o in np.ndindex(2, 2, 2)]), axis=0) * VS + s.lo
        hull = corners[ConvexHull(corners).vertices]
        # A solid of a few dozen points: thin the round ones by snapping to 4 cm and hulling again.
        if len(hull) > 48:
            mid = hull.mean(0)
            snap = np.unique(mid + np.round((hull - mid) / 0.04) * 0.04, axis=0)
            hull = np.clip(snap, corners.min(0), corners.max(0))
            hull = hull[ConvexHull(hull).vertices]
        hulls.append([round(float(v), 3) for v in hull.reshape(-1)])
        table.append((label, round(litres, 1), ground, nb, len(hull), [round(float(v), 2) for v in corners.min(0)], [round(float(v), 2) for v in corners.max(0)]))
    ptris = V.write_glb(os.path.join(OUT, name + "_chunks.glb"), meshes, VS)
    with open(os.path.join(OUT, name + "_hulls.json"), "w") as fh:
        json.dump({"names": j.names, "chunks": hulls}, fh, separators=(",", ":"))
    print("%s: %d triangles whole, %d in %d pieces" % (name, tris, ptris, n))
    for row in table:
        print("   ", *row)


if __name__ == "__main__":
    for kind, fn in (("tea", tea), ("study", study)):
        if len(sys.argv) < 2 or kind in sys.argv[1:]:
            export(kind, fn())
