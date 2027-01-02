"""The furniture of the other social courts, sculpted joint by joint as in gen_furniture_art.py (whose rules these follow):

    python3 tools/gen_furniture_more.py [catch casket stall still pots round stool bucket] [--look out.png]

catch   the frozen lake: a fishing table with the winter's prize fish on its stand, a pail of small ones, a mug, a lantern
casket  the graveyard: a tall lined casket stood on end, its tenant at home in his best hat
stall   the bell market: a fruit stall under a striped awning, a great pumpkin among the melons
still   the alchemy hall: a bench with a copper still, its flasks and a burner
pots    the greenhouse: a potting bench with its pots, a watering can and one proud sprout
round   a round oak table on one turned foot, a compass star laid into its top   (round, stool and bucket stand in no room by
stool   a three-legged stool with a round seat                                     themselves: what a spell may bring along where
bucket  a small oak bucket with two iron hoops and a rope                          a room has nothing of its own, WholeMover.bring)
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, pack, tint  # noqa: E402
from gen_furniture_art import (Joints, wood, lathe, export, OAK, HONEY, BARK, WALNUT, BRASS, TEAL, DEEP, CREAM, BLUE, RUBY, INK)  # noqa: E402

PINE = (0.66, 0.49, 0.31)
GREY = (0.44, 0.36, 0.31)
SNOW = (0.88, 0.93, 1.0)
BONE = (0.90, 0.85, 0.70)
IRON = (0.20, 0.21, 0.26)
CLAY = (0.76, 0.36, 0.20)
LEAF = (0.22, 0.50, 0.22)
COPPER = (0.80, 0.42, 0.24)
FLAME = (1.0, 0.72, 0.30)


def planks(j, cuts, half, top, cols, seed, thick=0.06, off=0.27):
    """The table's boards, front to back between `cuts`, each broken across its grain at a ragged tooth into halves a and b."""
    x, y, z = j.x, j.y, j.z
    for i, (a, b) in enumerate(zip(cuts[:-1], cuts[1:])):
        end = half - 0.02 * (hash3(i, 0, 0, seed) > 0.5)
        run = (z >= a) & (z < b) & (np.abs(x) < end) & (y >= top - thick) & (y < top)
        tooth = off * (1 if i % 2 else -1) + 0.07 * (hash3(np.floor(z / 0.04).astype(np.int64), 0, 0, seed + i) - 0.5) + 0.02 * np.mod(np.floor(z / 0.02), 2)
        for nm, side in (("plank%da" % i, x < tooth), ("plank%db" % i, x >= tooth)):
            j.put(nm, run & side, wood(cols[i % len(cols)], 0, seed + 10 + i))
            j.ink(nm, run & (y >= top - 0.02) & (np.abs(z - b) < 0.011) & (i < len(cuts) - 2), pack("wood", BARK))
            for nx in (-half + 0.10, half - 0.10):
                j.ink(nm, run & (y >= top - 0.02) & (np.hypot(x - nx, z - (a + b) / 2) < 0.016), pack("iron", IRON))


def lantern(j, nm, c, y0):
    x, y, z = j.x, j.y, j.z
    d = np.maximum(np.abs(x - c[0]), np.abs(z - c[1]))
    j.put(nm, (d < 0.075) & (y >= y0) & (y < y0 + 0.03), pack("brass", BRASS))
    j.put(nm, (d < 0.045) & (y >= y0 + 0.03) & (y < y0 + 0.17), pack("lamp", FLAME))
    post = (np.abs(np.abs(x - c[0]) - 0.055) < 0.011) & (np.abs(np.abs(z - c[1]) - 0.055) < 0.011)
    j.put(nm, post & (y >= y0 + 0.03) & (y < y0 + 0.17), pack("brass", BRASS))
    j.put(nm, (d < 0.085 - np.clip(y - y0 - 0.17, 0, 1) * 1.1) & (y >= y0 + 0.17) & (y < y0 + 0.23), pack("brass", BRASS))
    ring = np.abs(np.hypot(x - c[0], y - (y0 + 0.255)) - 0.03)
    j.put(nm, (np.hypot(ring, z - c[1]) < 0.013) & (y > y0 + 0.22), pack("brass", BRASS))


def small_fish(j, nm, c, ang, size, back):
    """A fish of the length 2 * size lying along `ang` on what is under it."""
    x, y, z = j.x, j.y, j.z
    u = (x - c[0]) * math.cos(ang) + (z - c[2]) * math.sin(ang)
    w = -(x - c[0]) * math.sin(ang) + (z - c[2]) * math.cos(ang)
    v = y - c[1]
    body = (u / size) ** 2 + (w / (size * 0.36)) ** 2 + (v / (size * 0.26)) ** 2 < 1
    tail = (u < -size * 0.80) & (u > -size * 1.35) & (np.abs(w) < (-u - size * 0.7) * 0.75) & (np.abs(v) < 0.012)
    j.put(nm, body | tail, pack("marble", (0.80, 0.86, 0.90)))
    j.ink(nm, w < -size * 0.08, pack("marble", back))
    j.ink(nm, np.hypot(u - size * 0.66, w - size * 0.06) < 0.016, pack("marble", INK))


def catch():
    j = Joints((-0.84, 0.0, -0.52), (0.84, 1.56, 0.52))
    x, y, z = j.x, j.y, j.z
    s = j.s
    # Two trestles: slanted legs, a tie across them, and a bearer under the boards.
    for sd, nm in ((-1, "leg0"), (1, "leg1")):
        cx = 0.52 * sd
        for f in (-1, 1):
            j.put(nm, (np.abs(x - cx) < 0.05) & (np.abs(z - f * (0.42 - 0.26 * y)) < 0.05) & (y < 0.80), wood(GREY, 1, 211 + f))
        j.put(nm, (np.abs(x - cx) < 0.035) & (np.abs(z) < 0.34) & (np.abs(y - 0.34) < 0.04), wood(PINE, 2, 213))
        j.box(nm, (cx - 0.06, 0.78, -0.40), (cx + 0.06, 0.86, 0.40), wood(BARK, 2, 215))
    planks(j, (-0.42, -0.14, 0.14, 0.42), 0.74, 0.92, (PINE, (0.58, 0.42, 0.28), (0.71, 0.54, 0.35)), 221)
    # Snow along the back of the boards, and what dripped and froze under the front.
    for i in range(3):
        for h in "ab":
            nm = "plank%d%s" % (i, h)
            deep = 0.028 + 0.03 * hash3(np.floor(x / 0.08).astype(np.int64), 0, 0, 231)
            j.put(nm, (y >= 0.92) & (y < 0.92 + deep) & (z < -0.31 + 0.05 * np.sin(x * 9)) & (z > -0.42) & (np.abs(x) < 0.73) & ((x < 0.27 * (1 if i % 2 else -1)) == (h == "a")) & (i == 0), pack("plaster", SNOW))
            icicle = (np.abs(z - 0.405) < 0.013) & (y < 0.86) & (y > 0.86 - 0.16 * hash3(np.floor(x / 0.04).astype(np.int64), 1, 0, 233) ** 2) & (np.mod(np.floor(x / 0.02), 2) == 0)
            if i == 2:
                j.put(nm, icicle & (np.abs(x) < 0.72) & ((x < -0.27) == (h == "a")), pack("ice", (0.66, 0.86, 0.98)))
    # The prize: a fish as long as a man's leg, stood in a cradle with its rosette, and as surprised as he will be.
    for fx in (-0.16, 0.20):
        j.put("stand", (np.abs(x - fx) < 0.03) & (np.abs(z + 0.04) < 0.13) & (y >= 0.92) & (y < 0.98 + 1.1 * np.abs(z + 0.04)), wood(WALNUT, 2, 241))
    j.box("stand", (-0.20, 0.92, -0.08), (0.24, 0.96, 0.0), wood(WALNUT, 0, 243))
    cy, cz = 1.17, -0.04
    u = (x - 0.02) / 0.56
    arc = cy + 0.05 * np.clip(u, -1, 1) ** 2
    hh = np.interp(u, [-1.0, -0.86, -0.5, 0.0, 0.45, 0.8, 0.95, 1.0], [0.035, 0.045, 0.115, 0.175, 0.175, 0.13, 0.085, 0.0])
    ww = np.interp(u, [-1.0, -0.86, -0.5, 0.0, 0.45, 0.8, 0.95, 1.0], [0.02, 0.024, 0.06, 0.10, 0.11, 0.095, 0.065, 0.0])
    body = ((y - arc) / np.maximum(hh, 1e-3)) ** 2 + ((z - cz) / np.maximum(ww, 1e-3)) ** 2 < 1
    body &= u > -0.98
    mouth = (u > 0.86) & (np.abs(y - arc) < (u - 0.84) * 0.34)
    scale = lambda ix, iy, iz, X, Y, Z: pack("marble", tint((0.80, 0.86, 0.90), 0.05, hash3((ix + iy) // 2, (ix - iy) // 2, 0, 245)))
    j.put("fish", body & ~mouth, scale)
    j.ink("fish", (y > arc + 0.03 + 0.02 * np.sin(x * 26)), pack("marble", (0.12, 0.42, 0.52)))
    j.ink("fish", (y > arc + 0.10), pack("marble", (0.07, 0.27, 0.38)))
    j.ink("fish", (y < arc - 0.09), pack("marble", (0.97, 0.80, 0.62)))
    j.ink("fish", (np.hypot((u - 0.62) * 0.9, (y - arc) / 0.24) < 0.42) & (np.hypot((u - 0.62) * 0.9, (y - arc) / 0.24) > 0.34) & (u < 0.62), pack("marble", RUBY))
    j.ink("fish", (u > 0.80) & (np.abs(y - arc) < (u - 0.80) * 0.5), pack("marble", RUBY))
    for f in (-1, 1):
        r = np.hypot(x - 0.42, y - 1.225)
        j.put("fish", (r < 0.056) & (np.abs(z - (cz + f * 0.095)) < 0.026), pack("marble", (1.0, 0.98, 0.90)))
        j.ink("fish", (r < 0.027) & (np.abs(z - (cz + f * 0.112)) < 0.02), pack("marble", INK))
        fin = (x > 0.02) & (x < 0.24) & (np.abs(y - (1.08 - (0.24 - x) * 0.35)) < 0.03 + (0.24 - x) * 0.12) & (np.abs(z - (cz + f * (0.10 + (0.24 - x) * 0.22))) < 0.014)
        j.put("fish", fin, pack("marble", (0.90, 0.42, 0.20)))
    tail = (x < -0.50) & (x > -0.76) & (np.abs(z - cz) < 0.016) & (np.abs(y - 1.22) < 0.05 + (-0.50 - x) * 0.62) & (np.abs(y - 1.22) > (-0.62 - x) * 0.75)
    j.put("fish", tail, pack("marble", (0.90, 0.42, 0.20)))
    back = (x > -0.28) & (x < 0.20) & (np.abs(z - cz) < 0.013) & (y > 1.28) & (y < 1.40 + 0.05 * np.sin((x + 0.28) * 6.5) - 0.02 * (np.mod(np.floor(x / 0.02), 3) == 0))
    j.put("fish", back, pack("marble", (0.90, 0.42, 0.20)))
    ro = np.hypot(x + 0.02, y - 1.14)
    j.put("fish", (ro < 0.066 + 0.008 * np.cos(np.arctan2(y - 1.14, x + 0.02) * 8)) & (z > 0.04) & (z < 0.09), pack("cloth", RUBY))
    j.ink("fish", (ro < 0.036) & (z > 0.06), pack("brass", BRASS))
    for f in (-1, 1):
        j.put("fish", (np.abs(x + 0.02 - f * (0.02 + (1.10 - y) * 0.3)) < 0.021) & (y < 1.10) & (y > 0.99) & (z > 0.05) & (z < 0.08), pack("cloth", RUBY))
    # A pail of small ones on the ground, tails up; three more on the board; a mug of something hot; a lantern.
    d, t = lathe(j, "pail", (0.06, 0.16), [(0, 0.12), (1, 0.165)], 0.0, 0.30, wood(PINE, 1, 251))
    for yy in (0.06, 0.24):
        j.ink("pail", (np.abs(y - yy) < 0.011) & (d > 0.11), pack("iron", IRON))
    j.ink("pail", (y > 0.28) & (d < 0.13), pack("ice", (0.72, 0.88, 0.96)))
    for k, (ax, az) in enumerate(((-0.05, 0.03), (0.05, -0.02), (0.0, -0.05), (0.03, 0.06))):
        px, pz, h = 0.06 + 1.3 * ax, 0.16 + 1.3 * az, 0.13 + 0.03 * (k % 3)
        j.put("pail", (np.hypot(x - px, z - pz) < 0.022) & (y >= 0.28) & (y < 0.28 + h), pack("marble", (0.62, 0.76, 0.84)))
        j.put("pail", (np.abs(z - pz) < 0.012) & (y >= 0.28 + h - 0.04) & (y < 0.32 + h) & (np.abs(x - px) < 0.018 + (y - 0.24 - h) * 0.7) & (np.abs(x - px) > (y - 0.29 - h) * 0.8), pack("marble", (0.24, 0.48, 0.60)))
    small_fish(j, "sprat0", (-0.20, 0.95, 0.26), 0.25, 0.115, (0.22, 0.46, 0.60))
    small_fish(j, "sprat1", (0.08, 0.95, 0.30), -0.2, 0.10, (0.50, 0.42, 0.30))
    small_fish(j, "sprat2", (0.62, 0.95, -0.20), 1.3, 0.11, (0.22, 0.46, 0.60))
    lathe(j, "cup", (0.36, 0.26), [(0, 0.062), (0.5, 0.068), (1, 0.074)], 0.92, 1.07, pack("marble", TEAL))
    r = np.hypot(x - 0.36, z - 0.26)
    j.ink("cup", (y > 1.05) & (r < 0.056), pack("marble", (0.36, 0.18, 0.10)))
    j.ink("cup", (np.abs(y - 1.0) < 0.011), pack("marble", CREAM))
    loop = np.abs(np.hypot(x - 0.45, y - 0.995) - 0.038)
    j.put("cup", (np.hypot(loop, z - 0.26) < 0.015) & (r > 0.06), pack("marble", TEAL))
    lantern(j, "candle", (0.60, 0.16), 0.92)
    return j


def casket():
    j = Joints((-0.72, 0.0, -0.36), (0.72, 2.34, 0.46))
    x, y, z = j.x, j.y, j.z
    half = np.interp(y, [0.10, 1.42, 2.12], [0.34, 0.60, 0.36])
    ax = np.abs(x)
    up = (y >= 0.10) & (y < 2.12)
    split = 1.02 + 0.06 * (hash3(np.floor(x / 0.06).astype(np.int64), 0, 0, 301) - 0.5)
    # A long box, wide at the shoulders, stood on a stone step: boards behind, a plush lining, two sides each in two lengths.
    j.box("base", (-0.52, 0.0, -0.32), (0.52, 0.06, 0.40), pack("stone", (0.46, 0.46, 0.54)))
    j.box("base", (-0.46, 0.06, -0.28), (0.46, 0.10, 0.32), pack("stone", (0.56, 0.55, 0.62)))
    for nm, part in (("back0", y < split), ("back1", y >= split)):
        j.put(nm, up & part & (ax < half) & (z >= -0.24) & (z < -0.18), wood(WALNUT, 1, 311))
        j.put(nm, up & part & (ax < half - 0.06) & (z >= -0.18) & (z < -0.14), lambda ix, iy, iz, X, Y, Z: pack("cloth", tint((0.50, 0.10, 0.16), 0.07, hash3(ix // 5, iy // 5, 0, 313))))
        tuft = (np.hypot(np.mod(x + 0.06, 0.12) - 0.06, np.mod(y, 0.14) - 0.07) < 0.014)
        j.ink(nm, tuft & (z > -0.17), pack("brass", BRASS))
    wall = up & (ax < half) & (ax >= half - 0.06) & (z >= -0.18) & (z < 0.20)
    for sd, nm in ((-1, "sidel"), (1, "sider")):
        for k, part in ((0, y < split), (1, y >= split)):
            j.put("%s%d" % (nm, k), wall & (x * sd > 0) & part, wood(OAK, 1, 321 + k))
            j.put("%s%d" % (nm, k), up & part & (x * sd > 0) & (ax < half + 0.02) & (ax >= half - 0.08) & (z >= 0.20) & (z < 0.24), wood(HONEY, 1, 325))
            j.ink("%s%d" % (nm, k), (z > 0.21) & (np.abs(ax - half + 0.03) < 0.012), pack("brass", BRASS))
        for yy in (0.62, 1.52):   # its carrying handles
            ring = np.abs(np.hypot(z - 0.02, (y - yy) * 1.4) - 0.075)
            hh = np.interp(yy, [0.10, 1.42, 2.12], [0.34, 0.60, 0.36])
            j.put("%s%d" % (nm, int(yy > 1.02)), (ring < 0.014) & (x * sd >= hh - 0.03) & (x * sd < hh + 0.04), pack("brass", BRASS))
    j.put("crown", (y >= 2.12) & (y < 2.18) & (ax < 0.40) & (z >= -0.26) & (z < 0.26), wood(BARK, 0, 331))
    ped = (y >= 2.18) & (y < 2.18 + 0.13 * np.clip(1 - (ax / 0.36) ** 2, 0, 1)) & (z >= 0.12) & (z < 0.22)
    j.put("crown", ped, wood(HONEY, 0, 333))
    j.put("crown", (np.hypot(x, y - 2.225) < 0.045) & (z >= 0.20) & (z < 0.27), pack("lamp", FLAME))
    # The tenant.
    bone = lambda ix, iy, iz, X, Y, Z: pack("plaster", tint(BONE, 0.05, hash3(ix // 3, iy // 3, iz // 3, 341)))
    zc = 0.0
    for sd, l, a in ((-1, "shinl", "arml"), (1, "shinr", "armr")):
        cx = sd * 0.12
        j.put(l, (np.hypot(x - cx, z - zc) < np.interp(y, [0.10, 0.20, 0.45, 0.50, 0.56, 0.84, 0.90], [0.045, 0.03, 0.034, 0.05, 0.034, 0.036, 0.05])) & (y >= 0.14) & (y < 0.90), bone)
        j.box(l, (cx - 0.045, 0.10, -0.05), (cx + 0.045, 0.16, 0.14), bone)
        j.put(a, j.s.seg_mask((sd * 0.24, 1.42, zc), (sd * 0.33, 1.10, 0.02), 0.030), bone)
        j.put(a, j.s.seg_mask((sd * 0.33, 1.10, 0.02), (sd * 0.10, 1.02, 0.16), 0.026), bone)
        j.put(a, j.s.sphere_mask((sd * 0.33, 1.10, 0.02), 0.042), bone)
        j.put(a, j.s.sphere_mask((sd * 0.24, 1.42, zc), 0.052), bone)
        for k in range(3):
            j.put(a, j.s.seg_mask((sd * 0.10, 1.03 - 0.03 * k, 0.16), (-sd * 0.02, 1.05 - 0.035 * k, 0.18), 0.013), bone)
    j.put("hips", ((x / 0.17) ** 2 + ((y - 0.95) / 0.085) ** 2 + ((z - zc) / 0.075) ** 2 < 1) & ~((np.hypot(ax - 0.07, y - 0.96) < 0.032)), bone)
    j.put("ribs", (np.hypot(x, z + 0.03) < 0.034) & (y >= 1.02) & (y < 1.53), bone)
    cage = ((x / 0.19) ** 2 + ((y - 1.32) / 0.19) ** 2 + ((z - zc) / 0.115) ** 2 < 1) & ((x / 0.15) ** 2 + ((y - 1.32) / 0.17) ** 2 + ((z - zc) / 0.085) ** 2 >= 1)
    j.put("ribs", cage & (np.mod(np.floor((y + 0.25 * np.abs(x)) / 0.02), 3) != 0), bone)
    j.put("ribs", (np.abs(x) < 0.022) & (z > 0.07) & (z < 0.12) & (y > 1.20) & (y < 1.45), bone)
    j.put("ribs", (np.abs(y - 1.46) < 0.016) & (ax < 0.24) & (np.abs(z - zc - 0.03) < 0.02), bone)
    hy = 1.665
    j.put("skull", ((x / 0.115) ** 2 + ((y - hy) / 0.115) ** 2 + ((z - 0.0) / 0.13) ** 2 < 1), bone)
    j.put("skull", (ax < 0.075) & (y >= 1.55) & (y < 1.62) & (z >= -0.02) & (z < 0.115), bone)
    j.ink("skull", (np.hypot(ax - 0.046, y - hy + 0.005) < 0.030) & (z > 0.05), pack("plaster", INK))
    j.ink("skull", (np.hypot(ax - 0.046, y - hy + 0.005) < 0.0125) & (z > 0.05), pack("lamp", (0.45, 0.95, 0.80)))
    j.ink("skull", (ax < 0.014) & (np.abs(y - hy + 0.055) < 0.018) & (z > 0.05), pack("plaster", INK))
    j.ink("skull", (np.abs(y - 1.585) < 0.011) & (z > 0.05) & (ax < 0.07), pack("plaster", INK))
    j.ink("skull", (np.abs(y - 1.605) < 0.011) & (z > 0.09) & (np.mod(np.floor(x / 0.02), 2) == 0), pack("plaster", INK))
    # His hat: once blue, bent at the tip, a brass buckle.
    r = np.hypot(x, z)
    j.put("skull", (y >= 1.74) & (y < 1.76) & (r < 0.185), pack("cloth", BLUE))
    lean = np.clip(y - 1.90, 0, 1) * 0.55
    j.put("skull", (y >= 1.76) & (y < 2.09) & (np.hypot(x - lean, z) < 0.115 * (2.12 - y) / 0.36 + 0.008), pack("cloth", BLUE))
    j.ink("skull", (y >= 1.76) & (y < 1.80) & (r > 0.06), pack("cloth", RUBY))
    j.ink("skull", (y >= 1.76) & (y < 1.80) & (ax < 0.035) & (z > 0.06), pack("brass", BRASS))
    # A candle at either foot.
    for sd, nm in ((-1, "stub"), (1, "candle")):
        d = np.hypot(x - sd * 0.44, z - 0.26)
        j.put(nm, (d < 0.07) & (y >= 0.10) & (y < 0.12), pack("brass", BRASS))
        top = 0.34 if sd > 0 else 0.26
        j.put(nm, (d < 0.045) & (y >= 0.12) & (y < top - 0.02 * (x * sd > 0.44)), pack("plaster", (0.96, 0.88, 0.70)))
        j.put(nm, (d < 0.026 - 0.2 * np.abs(y - top - 0.03)) & (y >= top - 0.02) & (y < top + 0.10), pack("lamp", FLAME))
    return j


def ball(j, nm, c, r, col, squash=1.0):
    j.put(nm, j.s.sphere_mask(c, r, (1, squash, 1)), col)


def stall():
    j = Joints((-0.86, 0.0, -0.54), (0.86, 2.36, 0.66))
    x, y, z = j.x, j.y, j.z
    for sd, nm in ((-1, "postl"), (1, "postr")):
        px = sd * 0.68
        j.put(nm, (np.abs(x - px) < 0.045) & (np.abs(z + 0.38) < 0.045) & (y < 2.22), wood(OAK, 1, 401))
        j.put(nm, (np.abs(x - px) < 0.07) & (np.abs(z + 0.38) < 0.07) & (y < 0.10), wood(BARK, 1, 403))
        j.put(nm, (np.abs(x - px) < 0.025) & (np.abs((y - 1.72) - (z + 0.38) * 0.62) < 0.03) & (z > -0.36) & (z < 0.12), wood(OAK, 2, 405))
        leg = "leg%d" % (sd > 0)
        j.put(leg, (np.abs(x - px) < 0.05) & (np.abs(z - 0.32) < 0.05) & (y < 0.80), wood(OAK, 1, 407))
    # The front: a painted panel with a sun; a sloped counter of two boards; a lip that keeps the fruit in.
    j.put("front", (np.abs(x) < 0.63) & (z >= 0.30) & (z < 0.34) & (y >= 0.24) & (y < 0.78), lambda ix, iy, iz, X, Y, Z: pack("wood", tint(TEAL, 0.10, np.mod(np.floor((X + 0.63) / 0.126), 2))))
    sun = np.hypot(x, y - 0.51)
    ray = np.abs(np.mod(np.arctan2(y - 0.51, x) + math.pi / 10, math.pi / 5) - math.pi / 10)
    j.ink("front", (z > 0.32) & ((sun < 0.10) | ((sun < 0.19) & (sun > 0.12) & (ray * sun < 0.018))), pack("wood", (0.96, 0.74, 0.30)))
    j.ink("front", (np.abs(y - 0.26) < 0.02) | (np.abs(y - 0.76) < 0.02), wood(HONEY, 0, 413))
    top = 0.86 - 0.0 * z
    for i, (a, b) in enumerate(((-0.42, -0.02), (-0.02, 0.40))):
        tooth = 0.24 * (1 if i else -1) + 0.07 * (hash3(np.floor(z / 0.04).astype(np.int64), 0, 0, 421 + i) - 0.5)
        for h, side in (("a", x < tooth), ("b", x >= tooth)):
            j.put("plank%d%s" % (i, h), side & (z >= a) & (z < b) & (np.abs(x) < 0.76) & (y >= 0.80) & (y < top), wood(HONEY if i else (0.66, 0.38, 0.19), 0, 423 + i))
            if i == 1:
                j.put("plank1%s" % h, side & (z >= 0.38) & (z < 0.42) & (np.abs(x) < 0.76) & (y >= 0.80) & (y < 0.93), wood(OAK, 0, 427))
    # The awning, in two halves: broad stripes, a scalloped hem, bound in brass thread.
    roof = 2.22 - 0.42 * (z + 0.44)
    col = lambda ix, iy, iz, X, Y, Z: pack("cloth", np.where(np.mod(np.floor((X + 0.84) / 0.14), 2)[:, None] == 0, np.array(RUBY), np.array(CREAM)) * (0.94 + 0.06 * hash3(ix // 4, 0, iz // 6, 431))[:, None])
    for nm, side in (("awna", x < 0.0), ("awnb", x >= 0.0)):
        j.put(nm, side & (np.abs(x) < 0.84) & (z >= -0.48) & (z < 0.56) & (np.abs(y - roof) < 0.026), col)
        edge = 2.22 - 0.42 * 1.0
        hem = edge - 0.13 - 0.045 * np.abs(np.sin((x + 0.84) * math.pi / 0.14))
        j.put(nm, side & (np.abs(x) < 0.84) & (z >= 0.54) & (z < 0.58) & (y < edge + 0.02) & (y >= hem), col)
        j.ink(nm, (z >= 0.54) & (np.abs(y - edge + 0.05) < 0.011), pack("cloth", BRASS))
    # What is for sale. The pumpkin is not, it is the owner's pride.
    lob = lambda cx, cz, n: 1.0 - 0.07 * np.abs(np.cos(np.arctan2(z - cz, x - cx) * n / 2.0))
    d = np.sqrt(((x + 0.02) / lob(-0.02, -0.14, 10)) ** 2 + ((y - 1.03) / 0.80) ** 2 + ((z + 0.14) / lob(-0.02, -0.14, 10)) ** 2)
    j.put("pumpkin", d < 0.215, pack("marble", (0.93, 0.47, 0.12)))
    j.ink("pumpkin", (np.abs(np.cos(np.arctan2(z + 0.14, x + 0.02) * 5.0)) > 0.94), pack("marble", (0.76, 0.32, 0.08)))
    j.put("pumpkin", (np.hypot(x + 0.02 - (y - 1.18) * 0.4, z + 0.14) < 0.030) & (y >= 1.16) & (y < 1.30), pack("wood", (0.34, 0.42, 0.18)))
    j.put("pumpkin", (np.hypot(x - 0.09, (z + 0.10) * 1.3) < 0.06) & (np.abs(y - 1.20 + (x - 0.05) * 0.3) < 0.012), pack("leaf", LEAF))
    for i, (cx, cz, r) in enumerate(((-0.48, -0.20, 0.155), (0.46, -0.22, 0.150), (-0.30, 0.06, 0.125))):
        stripe = np.sin(np.arctan2(z - cz, x - cx) * 7 + 2.2 * np.sin(y * 34)) > 0.15
        ball(j, "melon%d" % i, (cx, 0.86 + r * 0.94, cz), r, pack("marble", (0.20, 0.47, 0.20)))
        j.ink("melon%d" % i, stripe, pack("marble", (0.52, 0.72, 0.32)))
    fruit = [((0.92, 0.52, 0.12), 0.068), ((0.80, 0.16, 0.14), 0.062), ((0.95, 0.78, 0.22), 0.060)]
    spots = [(0.12, 0.20), (0.27, 0.26), (0.24, 0.10), (0.41, 0.15), (0.56, 0.06), (0.57, 0.24), (0.02, 0.30), (-0.13, 0.26), (-0.50, 0.24), (-0.64, 0.10)]
    for i, (cx, cz) in enumerate(spots):
        c, r = fruit[i % 3]
        ball(j, "fruit%d" % i, (cx, 0.86 + r, cz), r, pack("marble", c))
        j.put("fruit%d" % i, (np.hypot(x - cx, z - cz) < 0.013) & (y >= 0.85 + 2 * r) & (y < 0.90 + 2 * r), pack("wood", BARK))
    lantern(j, "candle", (-0.28, 0.28), 0.86)
    return j


def flask(j, nm, c, y0, r, liquid, neck=0.12):
    """A round glass: a pale skin over its liquid, a long neck, a cork."""
    x, y, z = j.x, j.y, j.z
    d = np.hypot(x - c[0], z - c[1])
    m = (((d / r) ** 2 + ((y - y0 - r * 0.92) / r) ** 2) < 1) & (y >= y0)
    j.put(nm, m, pack("marble", liquid))
    j.ink(nm, m & (y > y0 + r * 1.25), pack("marble", (0.72, 0.86, 0.90)))
    j.ink(nm, m & (np.hypot(x - c[0] + r * 0.5, y - y0 - r * 1.15) < r * 0.2) & (z > c[1]), pack("marble", (1, 1, 1)))
    j.put(nm, (d < 0.026) & (y >= y0 + r * 1.7) & (y < y0 + r * 1.8 + neck), pack("marble", (0.72, 0.86, 0.90)))
    j.put(nm, (d < 0.036) & (y >= y0 + r * 1.8 + neck - 0.02) & (y < y0 + r * 1.8 + neck + 0.03), pack("wood", (0.62, 0.42, 0.24)))


def still():
    j = Joints((-0.84, 0.0, -0.50), (0.84, 1.66, 0.50))
    x, y, z = j.x, j.y, j.z
    for i in range(4):
        lx, lz = (0.62 if i % 2 else -0.62), (0.32 if i >= 2 else -0.32)
        nm = "leg%d" % i
        j.box(nm, (lx - 0.05, 0.0, lz - 0.05), (lx + 0.05, 0.84, lz + 0.05), wood(WALNUT, 1, 501 + i))
        j.put(nm, (np.maximum(np.abs(x - lx), np.abs(z - lz)) < 0.063) & ((np.abs(y - 0.10) < 0.03) | (np.abs(y - 0.72) < 0.03)), pack("brass", BRASS))
    j.box("shelf", (-0.56, 0.22, -0.28), (0.56, 0.26, 0.28), wood(OAK, 0, 511))
    planks(j, (-0.42, -0.14, 0.14, 0.42), 0.74, 0.92, ((0.42, 0.24, 0.17), (0.36, 0.20, 0.15), (0.46, 0.27, 0.18)), 521)
    # Under it, jars. On it: the still, with a swan's neck that ends in the green flask.
    for i, (cx, c) in enumerate(((-0.34, RUBY), (0.0, TEAL), (0.34, (0.92, 0.66, 0.20)))):
        lathe(j, "jar%d" % i, (cx, 0.0), [(0, 0.09), (0.1, 0.11), (0.7, 0.11), (0.82, 0.07), (0.86, 0.085), (1, 0.085)], 0.26, 0.54, pack("marble", c))
        j.ink("jar%d" % i, (y > 0.49), pack("wood", (0.62, 0.42, 0.24)))
        j.ink("jar%d" % i, (np.abs(y - 0.36) < 0.05) & (np.abs(x - cx) < 0.05) & (z > 0.05), pack("plaster", CREAM))
    cx, cz = -0.26, -0.08
    for a in (0.5, 2.6, 4.7):
        j.put("retort", j.s.seg_mask((cx + 0.17 * math.cos(a), 0.93, cz + 0.17 * math.sin(a)), (cx + 0.12 * math.cos(a), 1.12, cz + 0.12 * math.sin(a)), 0.018), pack("iron", IRON))
    d, t = lathe(j, "retort", (cx, cz), [(0, 0.10), (0.12, 0.17), (0.34, 0.20), (0.52, 0.17), (0.66, 0.08), (0.74, 0.065), (0.80, 0.10), (0.9, 0.09), (1, 0.03)], 1.08, 1.56, pack("brass", COPPER))
    j.ink("retort", (np.abs(t - 0.70) < 0.035) | (np.abs(t - 0.10) < 0.03) | (t > 0.95), pack("brass", BRASS))
    j.ink("retort", (np.mod(np.floor(np.arctan2(z - cz, x - cx) * 5), 3) == 0) & (np.abs(t - 0.36) < 0.024), pack("brass", BRASS))
    neck = [(cx + 0.06, 1.49), (cx + 0.18, 1.56), (cx + 0.32, 1.54), (cx + 0.44, 1.44), (cx + 0.53, 1.32)]
    for (ax, ay), (bx, by) in zip(neck[:-1], neck[1:]):
        j.put("retort", j.s.seg_mask((ax, ay, cz), (bx, by, cz), 0.032), pack("brass", COPPER))
    flask(j, "flask1", (0.29, -0.08), 0.92, 0.135, (0.30, 0.82, 0.34), 0.10)
    flask(j, "flask0", (0.55, 0.10), 0.92, 0.105, (0.96, 0.52, 0.12))
    flask(j, "flask2", (0.60, -0.24), 0.92, 0.095, (0.16, 0.44, 0.88))
    # A burner under the belly; a rack of vials; a mortar.
    lathe(j, "candle", (cx, cz), [(0, 0.06), (0.6, 0.06), (1, 0.03)], 0.92, 0.98, pack("brass", BRASS))
    j.put("candle", (np.hypot(x - cx, z - cz) < 0.036 - 0.3 * np.abs(y - 1.01)) & (y >= 0.98) & (y < 1.07), pack("lamp", (0.45, 0.80, 1.0)))
    j.box("rack", (-0.16, 0.92, 0.20), (0.22, 0.95, 0.30), wood(HONEY, 0, 531))
    j.box("rack", (-0.16, 1.02, 0.20), (0.22, 1.05, 0.30), wood(HONEY, 0, 533))
    for bx in (-0.15, 0.21):
        j.put("rack", (np.abs(x - bx) < 0.021) & (z >= 0.20) & (z < 0.30) & (y >= 0.92) & (y < 1.07), wood(HONEY, 1, 535))
    for k, c in enumerate(((0.92, 0.20, 0.30), (0.98, 0.78, 0.24), (0.24, 0.80, 0.72), (0.90, 0.46, 0.66))):
        d = np.hypot(x - (-0.09 + 0.08 * k), z - 0.25)
        j.put("rack", (d < 0.025) & (y >= 0.95) & (y < 1.14), pack("marble", (0.72, 0.86, 0.90)))
        j.ink("rack", (d < 0.025) & (y < 1.08) & (y > 0.95), pack("marble", c))
    lathe(j, "mortar", (-0.56, 0.18), [(0, 0.06), (0.2, 0.05), (0.5, 0.09), (1, 0.105)], 0.92, 1.06, pack("stone", (0.62, 0.62, 0.68)))
    j.ink("mortar", (y > 1.04) & (np.hypot(x + 0.56, z - 0.18) < 0.08), pack("leaf", LEAF))
    j.put("mortar", j.s.seg_mask((-0.56, 1.04, 0.18), (-0.46, 1.20, 0.14), 0.024), pack("stone", (0.74, 0.72, 0.74)))
    return j


def plant(j, nm, c, y0, r, kind, seed):
    """A clay pot of radius r, its rim, its soil, and what grows in it."""
    x, y, z = j.x, j.y, j.z
    h = r * 1.7
    lathe(j, nm, c, [(0, r * 0.68), (0.74, r * 0.95), (0.75, r * 1.12), (1, r * 1.12)], y0, y0 + h, pack("terracotta", CLAY))
    d = np.hypot(x - c[0], z - c[1])
    j.ink(nm, (y > y0 + h - 0.021) & (d < r * 0.92), pack("wood", (0.24, 0.15, 0.10)))
    if seed % 2:
        j.ink(nm, (np.abs(y - y0 - h * 0.42) < 0.011) & (np.mod(np.floor(np.arctan2(z - c[1], x - c[0]) * 4), 2) == 0), pack("plaster", CREAM))
    top = y0 + h
    if kind == "bush":
        n = hash3(np.floor(x / 0.04).astype(np.int64), np.floor(y / 0.04).astype(np.int64), np.floor(z / 0.04).astype(np.int64), seed)
        m = ((d / (r * 1.35)) ** 2 + ((y - top - r * 0.95) / (r * 1.15)) ** 2 < 0.72 + 0.5 * n) & (y >= top - 0.02)
        j.put(nm, m & (n > 0.18), lambda ix, iy, iz, X, Y, Z: pack("leaf", tint((0.24, 0.52, 0.24), 0.12, hash3(ix // 2, iy // 2, iz // 2, seed + 1))))
        j.ink(nm, m & (n > 0.90), pack("plaster", [(0.94, 0.42, 0.55), (0.98, 0.84, 0.36), (0.94, 0.94, 0.98)][seed % 3]))
    elif kind == "cactus":
        j.put(nm, ((d / (r * 0.62)) ** 2 + ((y - top - r * 1.1) / (r * 1.5)) ** 2 < 1) & (y >= top - 0.02), pack("leaf", (0.20, 0.50, 0.32)))
        j.ink(nm, (y > top) & (np.mod(np.floor(np.arctan2(z - c[1], x - c[0]) * 3), 2) == 0) & (np.mod(np.floor(y / 0.02), 3) == 0), pack("plaster", CREAM))
        for sd in (-1, 1):
            j.put(nm, j.s.seg_mask((c[0] + sd * r * 0.4, top + r * (0.9 + 0.3 * sd), c[1]), (c[0] + sd * r * 1.2, top + r * (1.0 + 0.3 * sd), c[1]), r * 0.24), pack("leaf", (0.20, 0.50, 0.32)))
            j.put(nm, j.s.seg_mask((c[0] + sd * r * 1.2, top + r * (1.0 + 0.3 * sd), c[1]), (c[0] + sd * r * 1.2, top + r * (1.7 + 0.3 * sd), c[1]), r * 0.24), pack("leaf", (0.20, 0.50, 0.32)))
        j.put(nm, j.s.sphere_mask((c[0], top + r * 2.6, c[1]), r * 0.32), pack("plaster", (0.96, 0.40, 0.56)))


def pots():
    j = Joints((-0.84, 0.0, -0.50), (0.84, 2.06, 0.52))
    x, y, z = j.x, j.y, j.z
    for sd, nm in ((-1, "postl"), (1, "postr")):
        px = sd * 0.68
        j.put(nm, (np.abs(x - px) < 0.045) & (np.abs(z + 0.36) < 0.045) & (y < 1.56), wood(GREY, 1, 601))
        j.put("leg%d" % (sd > 0), (np.abs(x - px) < 0.05) & (np.abs(z - 0.34) < 0.05) & (y < 0.84), wood(GREY, 1, 603))
        j.put(nm, (np.abs(x - px) < 0.03) & (z > -0.32) & (z < 0.28) & (np.abs(y - 0.34) < 0.035), wood(PINE, 2, 605))
        j.put(nm, (np.abs(x - px) < 0.03) & (z >= -0.32) & (z < -0.10) & (np.abs(y - 1.34 - (z + 0.10) * 0.8) < 0.03) & (y < 1.36), wood(PINE, 2, 607))
    for k in range(3):   # slats behind
        j.put("back", (np.abs(x) < 0.64) & (z >= -0.38) & (z < -0.34) & (y >= 0.96 + 0.15 * k) & (y < 1.07 + 0.15 * k), wood([PINE, (0.58, 0.44, 0.30), PINE][k], 0, 611 + k))
    j.put("back", (np.abs(np.abs(x) - 0.30) < 0.03) & (z >= -0.34) & (z < -0.32) & (y >= 0.94) & (y < 1.40), wood(GREY, 1, 615))
    j.box("rail", (-0.76, 1.36, -0.40), (0.76, 1.42, -0.08), wood(HONEY, 0, 621))
    j.box("base", (-0.62, 0.36, -0.30), (0.62, 0.42, 0.30), wood((0.52, 0.40, 0.28), 0, 623))
    planks(j, (-0.42, -0.14, 0.14, 0.42), 0.76, 0.92, (PINE, (0.60, 0.45, 0.30), (0.70, 0.54, 0.36)), 631)
    for i, (cx, cz, r, k) in enumerate(((-0.52, -0.12, 0.125, "bush"), (0.50, -0.10, 0.12, "cactus"), (-0.10, -0.16, 0.10, "bush"))):
        plant(j, "pot%d" % i, (cx, cz), 0.92, r, k, 641 + i)
    for i, (cx, k) in enumerate(((-0.52, "cactus"), (-0.18, "bush"), (0.16, "bush"), (0.54, "bush"))):
        plant(j, "pot%d" % (i + 3), (cx, -0.24), 1.42, 0.085, k, 651 + i)
    # Below: a sack of earth and two empty pots, one inside the other.
    j.put("sack", ((x + 0.28) / 0.22) ** 2 + ((y - 0.54) / 0.17) ** 2 + (z / 0.19) ** 2 < 1, pack("cloth", (0.66, 0.54, 0.36)))
    j.s.c[(j.lab == j.part("sack")) & (y < 0.42)] = 0
    j.lab[(j.lab == j.part("sack")) & (y < 0.42)] = 0
    j.ink("sack", (np.hypot(x + 0.28, y - 0.54) < 0.07) & (z > 0.10), pack("cloth", (0.30, 0.46, 0.26)))
    lathe(j, "nest", (0.30, 0.02), [(0, 0.10), (0.5, 0.12), (0.51, 0.14), (0.66, 0.14), (0.67, 0.125), (0.85, 0.13), (0.86, 0.145), (1, 0.145)], 0.42, 0.66, pack("terracotta", CLAY))
    # The watering can, and the sprout: one stem, two leaves, a bud, in a pot painted for it.
    d, t = lathe(j, "can", (0.18, 0.18), [(0, 0.11), (0.7, 0.10), (0.8, 0.07), (1, 0.07)], 0.92, 1.14, pack("brass", (0.42, 0.62, 0.60)))
    j.ink("can", (np.abs(t - 0.12) < 0.05) | (t > 0.9), pack("brass", BRASS))
    j.put("can", j.s.seg_mask((0.26, 0.98, 0.18), (0.44, 1.16, 0.18), 0.024), pack("brass", (0.42, 0.62, 0.60)))
    j.put("can", j.s.seg_mask((0.42, 1.15, 0.18), (0.47, 1.19, 0.18), 0.046), pack("brass", BRASS))
    ring = np.abs(np.hypot(x - 0.06, y - 1.10) - 0.085)
    j.put("can", (np.hypot(ring, z - 0.18) < 0.017) & (x < 0.12), pack("brass", BRASS))
    c = (-0.26, 0.22)
    lathe(j, "sprout", c, [(0, 0.062), (0.74, 0.086), (0.75, 0.10), (1, 0.10)], 0.92, 1.07, pack("marble", TEAL))
    dd = np.hypot(x - c[0], z - c[1])
    j.ink("sprout", (np.abs(y - 0.98) < 0.016) & (np.mod(np.floor(np.arctan2(z - c[1], x - c[0]) * 4), 2) == 0), pack("marble", CREAM))
    j.ink("sprout", (y > 1.05) & (dd < 0.082), pack("wood", (0.24, 0.15, 0.10)))
    j.put("sprout", (np.hypot(x - c[0] - 0.02 * np.sin((y - 1.05) * 16), z - c[1]) < 0.017) & (y >= 1.05) & (y < 1.34), pack("leaf", (0.36, 0.68, 0.28)))
    for sd in (-1, 1):
        u = (x - c[0]) * sd
        j.put("sprout", (u > 0.0) & (u < 0.13) & (np.abs(y - (1.18 + u * 0.5 - u * u * 3.0)) < 0.013) & (np.abs(z - c[1]) < 0.045 * np.sin(np.clip(u / 0.13, 0, 1) * math.pi) + 0.008), pack("leaf", (0.36, 0.68, 0.28)))
    petal = np.hypot(x - c[0], y - 1.38)
    j.put("sprout", (petal < 0.066 + 0.014 * np.cos(np.arctan2(y - 1.38, x - c[0]) * 6)) & (np.abs(z - c[1]) < 0.022), pack("plaster", (0.98, 0.80, 0.26)))
    j.ink("sprout", (petal < 0.03), pack("plaster", (0.80, 0.34, 0.16)))
    lantern(j, "candle", (0.62, 0.22), 0.92)
    return j


def wedge(x, z, n):
    """Which of `n` equal slices round the vertical a cell lies in."""
    return np.floor((np.arctan2(z, x) / (2 * math.pi) % 1.0) * n).astype(np.int64)


def round_():
    """Seen from every side and turning like a coin: the star says how far it has turned, two battens hold the boards below."""
    j = Joints((-0.80, 0.0, -0.80), (0.80, 0.94, 0.80))
    x, y, z = j.x, j.y, j.z
    r = np.hypot(x, z)
    top, thick, R = 0.90, 0.08, 0.75
    cols = ((0.54, 0.35, 0.20), (0.60, 0.40, 0.23), (0.50, 0.31, 0.17), (0.58, 0.37, 0.21))
    cuts = (-0.76, -0.38, 0.0, 0.38, 0.76)
    star = np.abs(np.mod(np.arctan2(z, x) + math.pi / 8, math.pi / 4) - math.pi / 8)
    long_ = np.mod(np.floor((np.arctan2(z, x) + math.pi / 8) / (math.pi / 4)), 2) == 0
    point = r < np.where(long_, 0.47, 0.30) * (1.0 - star / (math.pi / 8) * 0.74)
    for i, (a, b) in enumerate(zip(cuts[:-1], cuts[1:])):
        run = (z >= a) & (z < b) & (r < R) & (y >= top - thick) & (y < top)
        tooth = 0.12 * (1 if i % 2 else -1) + 0.07 * (hash3(np.floor(z / 0.04).astype(np.int64), 0, 0, 611 + i) - 0.5) + 0.02 * np.mod(np.floor(z / 0.02), 2)
        for h, side in (("a", x < tooth), ("b", x >= tooth)):
            nm = "disc%d%s" % (i, h)
            j.put(nm, run & side, wood(cols[i], 0, 601 + i))
            up = run & (y >= top - 0.02)
            j.ink(nm, up & (np.abs(z - b) < 0.011) & (i < 3), pack("wood", BARK))
            # The rim: a lighter moulding, a dark line within it, and the star: cream and night blue, one point of it ruby.
            j.ink(nm, run & (r > R - 0.07), wood((0.69, 0.48, 0.28), 1, 621))
            j.ink(nm, up & (np.abs(r - (R - 0.085)) < 0.013), pack("wood", BARK))
            j.ink(nm, up & (np.abs(r - 0.52) < 0.012), pack("brass", BRASS))
            lit = np.mod(np.floor(np.arctan2(z, x) / (math.pi / 8)), 2) == 0
            j.ink(nm, up & point & lit, pack("wood", (0.93, 0.83, 0.62)))
            j.ink(nm, up & point & ~lit, pack("wood", (0.16, 0.27, 0.40)))
            j.ink(nm, up & point & long_ & (x > 0.06) & (np.abs(z) < x * 0.5), pack("wood", (0.66, 0.22, 0.18)))
            j.ink(nm, up & (r < 0.05), pack("brass", BRASS))
            for k in range(12):
                q = (k + 0.5) * math.pi / 6
                j.ink(nm, run & (y < top - 0.02) & (y > top - 0.06) & (np.hypot(x - R * math.cos(q), z - R * math.sin(q)) < 0.026), pack("brass", BRASS))
    for f in (-1, 1):   # (two battens under the boards, across them)
        for h, side in (("a", z < 0), ("b", z >= 0)):
            j.put("disc%d%s" % (0 if h == "a" else 3, "a" if f < 0 else "b"), (np.abs(x - 0.34 * f) < 0.05) & (np.abs(z) < 0.58) & side & (y >= top - thick - 0.04) & (y < top - thick), wood(BARK, 2, 631))
    # One turned foot, a brass collar, and three feet that grip the floor.
    lathe(j, "post", (0.0, 0.0), [(0, 0.10), (0.10, 0.12), (0.18, 0.07), (0.30, 0.06), (0.46, 0.095), (0.60, 0.10), (0.74, 0.055), (0.84, 0.05), (0.90, 0.12), (1, 0.15)], 0.12, 0.82, wood(OAK, 1, 641))
    for ry in (0.27, 0.70):
        j.put("post", (r < 0.082) & (np.abs(y - ry) < 0.016), pack("brass", BRASS))
    for k in range(3):
        q = math.pi / 2 + k * 2 * math.pi / 3
        u = x * math.cos(q) + z * math.sin(q)
        w = -x * math.sin(q) + z * math.cos(q)
        arch = 0.26 - 0.24 * np.clip((u - 0.06) / 0.34, 0, 1) ** 0.8
        nm = "foot%d" % k
        j.put(nm, (u > 0.06) & (u < 0.44) & (np.abs(w) < 0.045) & (y < arch + 0.05) & (y >= np.maximum(arch - 0.07, 0.0)) & (r > 0.09), wood(OAK, 0, 651 + k))
        j.put(nm, (u > 0.36) & (u < 0.47) & (np.abs(w) < 0.06) & (y < 0.07), wood(BARK, 0, 655))
        j.ink(nm, (u > 0.43), pack("brass", BRASS))
    return j


def stool():
    j = Joints((-0.26, 0.0, -0.26), (0.26, 0.50, 0.26))
    x, y, z = j.x, j.y, j.z
    r = np.hypot(x, z)
    for k in range(3):
        q = math.pi / 2 + k * 2 * math.pi / 3
        nm = "peg%d" % k
        a, b = (0.19 * math.cos(q), 0.19 * math.sin(q)), (0.11 * math.cos(q), 0.11 * math.sin(q))
        t = y / 0.40
        d = np.hypot(x - (a[0] + (b[0] - a[0]) * t), z - (a[1] + (b[1] - a[1]) * t))
        j.put(nm, (d < 0.026 + 0.012 * np.sin(np.clip(t, 0, 1) * math.pi)) & (y < 0.40), wood(OAK, 1, 701 + k))
        j.ink(nm, (np.abs(y - 0.04) < 0.022), pack("wood", BARK))
        # Each leg keeps its third of the ring that ties them.
        j.put(nm, (np.abs(r - 0.145) < 0.018) & (np.abs(y - 0.15) < 0.018) & (wedge(x * math.cos(q) + z * math.sin(q), -x * math.sin(q) + z * math.cos(q), 6) % 5 == 0), wood(PINE, 0, 711))
    for h, side in (("seata", x < 0.02 * np.mod(np.floor(z / 0.04), 2)), ("seatb", x >= 0.02 * np.mod(np.floor(z / 0.04), 2))):
        j.put(h, side & (r < 0.205 - 0.02 * (y > 0.44)) & (y >= 0.40) & (y < 0.46), wood(HONEY, 2, 721))
        j.ink(h, (r > 0.175) & (y < 0.44), wood((0.60, 0.36, 0.18), 1, 723))
        j.ink(h, (np.abs(r - 0.145) < 0.012) & (y > 0.44), pack("wood", BARK))
        j.ink(h, (np.hypot(np.abs(x) - 0.095, z) < 0.02) & (y > 0.44), pack("brass", BRASS))
    return j


def bucket():
    j = Joints((-0.24, 0.0, -0.24), (0.24, 0.52, 0.24))
    x, y, z = j.x, j.y, j.z
    r = np.hypot(x, z)
    R = 0.145 + 0.045 * np.clip(y / 0.32, 0, 1)
    slat = wedge(x, z, 20)
    for k in range(4):
        nm = "stave%d" % k
        j.put(nm, (wedge(x, z, 4) == k) & (r < R) & (r > R - 0.03) & (y < 0.30 + 0.02 * (slat % 3 == 0)), lambda ix, iy, iz, X, Y, Z: pack("wood", tint(PINE, 0.10, hash3(wedge(X, Z, 20), 0, 0, 801))))
        for yy in (0.07, 0.24):
            j.ink(nm, (np.abs(y - yy) < 0.02) & (r > R - 0.021), pack("iron", IRON))
    j.put("tub", (r < R - 0.03) & (y >= 0.02) & (y < 0.06), wood(OAK, 0, 811))
    for f in (-1, 1):
        j.put("grip", (np.abs(x - f * 0.195) < 0.016) & (np.abs(z) < 0.03) & (y > 0.25) & (y < 0.36), pack("iron", IRON))
    ring = np.abs(np.hypot(x, (y - 0.33) * 1.25) - 0.19)
    j.put("grip", (np.hypot(ring, z) < 0.016) & (y > 0.33), pack("cloth", (0.66, 0.55, 0.36)))
    return j


def look(js, path):
    """What the sculptures look like from the front, a side and above: nearest cell, shaded by its depth. No engine needed."""
    from PIL import Image
    out = []
    for j in js:
        c = j.s.c
        views = []
        for ax, flip in ((2, True), (0, True), (1, True)):
            a = np.moveaxis(c, ax, 0)
            a = a[::-1] if flip else a
            hit = a != 0
            k = hit.argmax(0)
            v = np.take_along_axis(a, k[None], 0)[0]
            rgb = np.stack([(v >> 16) & 255, (v >> 8) & 255, v & 255], -1).astype(np.float32)
            gy, gx = np.gradient(k.astype(np.float32))
            sh = np.clip(1.0 - 0.008 * k - 0.05 * np.clip(np.abs(gx) + np.abs(gy), 0, 6), 0.3, 1.1)
            rgb = np.where(hit.any(0)[..., None], rgb * sh[..., None], 40)
            img = rgb.transpose(1, 0, 2)[::-1] if ax == 2 else (rgb[::-1] if ax == 0 else rgb.transpose(1, 0, 2)[::-1])
            views.append(np.clip(img, 0, 255).astype(np.uint8))
        h = max(v.shape[0] for v in views)
        out.append(np.concatenate([np.pad(v, ((h - v.shape[0], 0), (0, 6), (0, 0)), constant_values=20) for v in views], 1))
    w = max(o.shape[1] for o in out)
    img = np.concatenate([np.pad(o, ((0, 8), (0, w - o.shape[1]), (0, 0)), constant_values=20) for o in out], 0)
    Image.fromarray(img).resize((img.shape[1] * 4, img.shape[0] * 4), 0).save(path)


if __name__ == "__main__":
    args = sys.argv[1:]
    path = args[args.index("--look") + 1] if "--look" in args else ""
    kinds = [k for k in ("catch", "casket", "stall", "still", "pots", "round", "stool", "bucket") if k in args or not [a for a in args if a != path and not a.startswith("--")]]
    made = [(k, globals()[{"round": "round_"}.get(k, k)]()) for k in kinds]
    if path:
        look([m[1] for m in made], path)
    else:
        for kind, sculpture in made:
            export(kind, sculpture)
