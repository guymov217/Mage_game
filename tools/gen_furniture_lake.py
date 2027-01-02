"""What the ice cutters left on the frozen lake, sculpted joint by joint as in gen_furniture_art.py (whose rules these follow):

    python3 tools/gen_furniture_lake.py [sled bench] [--look out.png]

sled   the ice cutters' sled, loaded with blocks of lake ice; on top the snowman they had time for, a saw, a lantern
bench  where they rest: a bench with a blanket over its back, a kettle, a mug, a pair of skates, a lantern on its pole
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
from voxlib import hash3, pack, tint  # noqa: E402
from gen_furniture_art import (Joints, wood, lathe, export, OAK, HONEY, BARK, WALNUT, BRASS, TEAL, CREAM, RUBY, INK)  # noqa: E402
from gen_furniture_more import planks, lantern, look, PINE, GREY, SNOW, IRON, COPPER  # noqa: E402

ICE = (0.50, 0.77, 0.92)
RIM = (0.80, 0.93, 1.00)
STRAW = (0.86, 0.72, 0.38)
ROPE = (0.70, 0.56, 0.34)


def ice(lo, hi, seed):
    """A sawn block: pale sawn edges, clear blue inside them, a few white cracks and a string of bubbles."""
    def f(ix, iy, iz, x, y, z):
        d = np.stack([np.minimum(x - lo[0], hi[0] - x), np.minimum(y - lo[1], hi[1] - y), np.minimum(z - lo[2], hi[2] - z)])
        d = np.sort(d, 0)
        col = tint(ICE, 0.05, hash3(ix // 5, iy // 4, iz // 5, seed))
        edge = d[1] < 0.025
        vein = np.abs((x - lo[0]) * 0.8 + (y - lo[1]) * (0.5 + hash3(seed, 0, 0, 1)) - (z - lo[2]) * 0.6 - 0.22) < 0.010
        bubble = (np.abs(np.hypot(x - (lo[0] + hi[0]) / 2, z - (lo[2] + hi[2]) / 2) - 0.10) < 0.02) & (hash3(ix, iy, iz, seed + 3) < 0.22)
        col[edge] = RIM
        col[(vein | bubble) & ~edge] = (0.92, 0.98, 1.0)
        return pack("ice", col)
    return f


def sled():
    j = Joints((-0.86, 0.0, -0.50), (0.86, 1.52, 0.50))
    x, y, z = j.x, j.y, j.z
    # Two runners, each one board bent up at the nose and shod with iron, and three feet under the deck.
    for sd, nm in ((-1, "runl"), (1, "runr")):
        side = np.abs(z - sd * 0.34) < 0.03
        bow = np.abs(np.hypot(x - 0.52, y - 0.26) - 0.22)
        run = side & (((y < 0.08) & (x > -0.76) & (x <= 0.52)) | ((bow < 0.041) & (x > 0.52) & (y < 0.44)))
        j.put(nm, run, wood(OAK, 0, 411 + sd))
        j.ink(nm, side & ((y < 0.02) | ((np.hypot(x - 0.52, y - 0.26) > 0.236) & (x > 0.52))), pack("iron", IRON))
        for fx in (-0.56, -0.04, 0.44):
            j.box(nm, (fx - 0.05, 0.08, sd * 0.34 - 0.04), (fx + 0.05, 0.28, sd * 0.34 + 0.04), wood(BARK, 1, 413 + sd))
    planks(j, (-0.40, -0.14, 0.14, 0.40), 0.72, 0.34, (PINE, (0.58, 0.42, 0.28), (0.71, 0.54, 0.35)), 421)
    # Six blocks on the deck with a finger of straw between them, two more on top, not quite square to one another.
    k = 0
    for cx in (-0.46, 0.0, 0.46):
        for cz in (-0.17, 0.17):
            lo = (cx - 0.21, 0.36, cz - 0.15)
            hi = (cx + 0.21, 0.74 + 0.02 * (k % 2), cz + 0.15)
            j.box("block%d" % k, lo, hi, ice(lo, hi, 431 + k))
            k += 1
    for cx, cz, turn in ((-0.42, 0.02, 0.12), (0.03, -0.02, -0.08)):
        u = (x - cx) * math.cos(turn) + (z - cz) * math.sin(turn)
        w = -(x - cx) * math.sin(turn) + (z - cz) * math.cos(turn)
        lo = (cx - 0.20, 0.76, cz - 0.20)
        hi = (cx + 0.20, 1.08, cz + 0.20)
        j.put("block%d" % k, (np.abs(u) < 0.20) & (np.abs(w) < 0.20) & (y >= 0.76) & (y < 1.08), ice(lo, hi, 431 + k))
        k += 1
    for i in range(3):
        for h in "ab":
            nm = "plank%d%s" % (i, h)
            tuft = hash3(np.floor(x / 0.02).astype(np.int64), np.floor(z / 0.02).astype(np.int64), 0, 441 + i)
            at = (z >= (-0.40, -0.14, 0.14)[i]) & (z < (-0.14, 0.14, 0.40)[i]) & ((x < 0.27 * (1 if i % 2 else -1)) == (h == "a"))
            j.put(nm, at & (np.abs(x) < 0.71) & (y >= 0.34) & (y < 0.36 + 0.05 * (tuft > 0.72)), pack("plaster", STRAW))
    # Two turns of rope over the lot.
    for i in range(k):
        for rx in (-0.28, 0.20):
            j.ink("block%d" % i, np.abs(x - rx) < 0.014, pack("cloth", ROPE))
    # A long saw leans on the near side, its teeth down; its cross grip sticks out behind.
    a, b = (-0.66, 0.66), (0.40, 0.44)
    t = (x - a[0]) / (b[0] - a[0])
    line = a[1] + (b[1] - a[1]) * t
    blade = (np.abs(z - 0.355) < 0.011) & (t > 0.10) & (t < 1.0) & (y < line + 0.045) & (y > line - 0.045 - 0.02 * (np.mod(np.floor(x / 0.02), 2)))
    j.put("saw", blade, pack("iron", (0.60, 0.64, 0.72)))
    j.put("saw", (np.abs(z - 0.355) < 0.03) & (t > -0.02) & (t < 0.11) & (np.abs(y - line) < 0.03), wood(HONEY, 0, 451))
    j.put("saw", (np.abs(z - 0.37) < 0.03) & (np.abs(x + 0.66) < 0.03) & (np.abs(y - 0.66) < 0.11), wood(WALNUT, 1, 453))
    # The snowman, two balls and a head under a pail, a carrot, two coals, a scarf; prouder than the blocks are square.
    sx, sz = -0.40, 0.02
    for cy, r in ((1.16, 0.115), (1.30, 0.085)):
        j.put("snowman", (np.hypot(np.hypot(x - sx, z - sz), y - cy) < r) & (y >= 1.08), pack("plaster", SNOW))
    j.put("snowman", (np.hypot(x - sx, z - sz) < 0.098) & (np.abs(y - 1.235) < 0.022), pack("cloth", RUBY))
    j.put("snowman", (np.abs(x - sx - 0.05) < 0.021) & (np.abs(z - sz - 0.10) < 0.021) & (y > 1.13) & (y < 1.24), pack("cloth", RUBY))
    j.put("snowman", (np.hypot(x - sx, y - 1.295) < 0.018) & (z > sz + 0.06) & (z < sz + 0.15), pack("plaster", (0.95, 0.48, 0.14)))
    for f in (-1, 1):
        j.ink("snowman", (np.hypot(x - sx - f * 0.035, y - 1.33) < 0.014) & (z > sz + 0.03), pack("iron", INK))
    for by in (1.12, 1.17):
        j.ink("snowman", (np.hypot(x - sx, y - by) < 0.013) & (z > sz + 0.06), pack("iron", INK))
    lathe(j, "snowman", (sx, sz), [(0, 0.075), (1, 0.055)], 1.37, 1.47, wood(PINE, 1, 461))
    j.ink("snowman", (np.abs(y - 1.39) < 0.011), pack("iron", IRON))
    lantern(j, "candle", (0.50, 0.08), 0.76)
    return j


def bench():
    j = Joints((-0.90, 0.0, -0.42), (0.90, 1.58, 0.42))
    x, y, z = j.x, j.y, j.z
    # Two ends cut from one log each, notched; a board for the seat in two lengths each way; posts and two rails for the back.
    for sd, nm in ((-1, "leg0"), (1, "leg1")):
        cx = 0.60 * sd
        j.put(nm, (np.abs(x - cx) < 0.06) & (np.abs(z) < 0.20 - 0.08 * np.sin(np.clip(y / 0.40, 0, 1) * math.pi)) & (y < 0.40), wood(GREY, 1, 511 + sd))
        j.ink(nm, (np.abs(np.hypot(y - 0.20, z) - 0.05) < 0.011), pack("wood", BARK))
    planks(j, (-0.22, 0.0, 0.22), 0.80, 0.46, (PINE, (0.71, 0.54, 0.35)), 521, off=0.22)
    for sd, nm in ((-1, "postl"), (1, "postr")):
        j.box(nm, (0.64 * sd - 0.04, 0.0, -0.30), (0.64 * sd + 0.04, 1.06, -0.22), wood(BARK, 1, 531 + sd))
        j.put(nm, (np.hypot(x - 0.64 * sd, z + 0.26) < 0.055) & (y >= 1.06) & (y < 1.12), pack("plaster", SNOW))
    wave = 0.985 + 0.025 * np.cos(x * math.pi / 0.37)
    j.put("rail", (np.abs(x) < 0.76) & (y >= 0.80) & (y < wave) & (np.abs(z + 0.20) < 0.021), wood(HONEY, 0, 541))
    j.put("back0", (np.abs(x) < 0.76) & (y >= 0.58) & (y < 0.72) & (np.abs(z + 0.20) < 0.021), wood(PINE, 0, 543))
    # A cut snowflake in the middle of the upper rail, and snow along its top.
    u, v = x, y - 0.895
    arm = np.zeros_like(x, bool)
    for a in (0.0, math.pi / 3, 2 * math.pi / 3):
        arm |= (np.abs(-u * math.sin(a) + v * math.cos(a)) < 0.011) & (np.abs(u * math.cos(a) + v * math.sin(a)) < 0.075)
    j.ink("rail", arm & (z > -0.20), pack("plaster", CREAM))
    j.put("rail", (np.abs(x) < 0.74) & (y >= wave) & (y < wave + 0.035) & (np.abs(z + 0.20) < 0.03) & (hash3(np.floor(x / 0.06).astype(np.int64), 0, 0, 547) > 0.35), pack("plaster", SNOW))
    # A striped blanket thrown over the back, down to the seat.
    bx = np.abs(x + 0.36) < 0.20
    fold = 0.008 * np.cos(x * 42.0)
    cloth = bx & (((np.abs(z + 0.165 - fold) < 0.013) & (y > 0.50) & (y < 1.02)) | ((y >= 1.0) & (y < 1.03) & (z > -0.25) & (z < -0.15)) | ((np.abs(z + 0.245) < 0.013) & (y > 0.72) & (y < 1.02)))
    j.put("blanket", cloth, pack("cloth", TEAL))
    j.ink("blanket", np.mod(np.floor(y / 0.06), 3) == 0, pack("cloth", RUBY))
    j.ink("blanket", np.mod(np.floor(y / 0.06), 3) == 1, pack("cloth", CREAM))
    # The kettle: copper, round, black underneath; a mug beside it.
    kx, kz = 0.02, 0.06
    d, t = lathe(j, "kettle", (kx, kz), [(0, 0.10), (0.1, 0.13), (0.4, 0.145), (0.7, 0.12), (0.8, 0.07), (0.84, 0.08), (0.92, 0.05), (1, 0.02)], 0.46, 0.72, pack("brass", COPPER))
    j.ink("kettle", (t < 0.16), pack("iron", IRON))
    j.ink("kettle", (t > 0.92), pack("wood", WALNUT))
    for (ax, ay, ar), (cx, cy, cr) in zip([(0.11, 0.10, 0.028), (0.17, 0.15, 0.024)], [(0.17, 0.15, 0.024), (0.205, 0.215, 0.020)]):
        j.put("kettle", j.s.seg_mask((kx + ax, 0.46 + ay, kz), (kx + cx, 0.46 + cy, kz), (ar + cr) * 0.5), pack("brass", COPPER))
    hoop = np.abs(np.hypot(x - kx, y - 0.66) - 0.13)
    j.put("kettle", (np.hypot(hoop, z - kz) < 0.014) & (y > 0.66), pack("iron", IRON))
    lathe(j, "cup", (0.26, 0.12), [(0, 0.058), (1, 0.066)], 0.46, 0.58, pack("marble", CREAM))
    j.ink("cup", (np.abs(y - 0.53) < 0.02), pack("marble", RUBY))
    j.ink("cup", (y > 0.56) & (np.hypot(x - 0.26, z - 0.12) < 0.05), pack("marble", (0.36, 0.18, 0.10)))
    loop = np.abs(np.hypot(x - 0.335, y - 0.52) - 0.034)
    j.put("cup", (np.hypot(loop, z - 0.12) < 0.013) & (x > 0.315), pack("marble", CREAM))
    # A pair of skates at the other end: boot, cuff, laces, a blade with a curl before the toe.
    for i, (cx, cz) in enumerate(((-0.66, 0.02), (-0.50, 0.08))):
        nm = ("skatel", "skater")[i]
        col = pack("cloth", (0.55, 0.28, 0.16))
        j.put(nm, (np.abs(x - cx) < 0.045) & (y >= 0.53) & (y < 0.61) & (z > cz - 0.10) & (z < cz + 0.15 - 0.4 * np.maximum(y - 0.57, 0)), col)
        j.put(nm, (np.abs(x - cx) < 0.045) & (y >= 0.61) & (y < 0.75) & (z > cz - 0.10) & (z < cz + 0.02), col)
        j.ink(nm, (y > 0.71), pack("cloth", CREAM))
        j.ink(nm, (np.abs(x - cx) < 0.021) & (np.mod(np.floor(y / 0.02), 2) == 0) & (z > cz), pack("cloth", CREAM))
        j.put(nm, (np.abs(x - cx) < 0.011) & (y >= 0.46) & (y < 0.53) & (z > cz - 0.12) & (z < cz + 0.18) & ((y < 0.49) | (np.abs(np.mod(z - cz + 0.06, 0.14) - 0.07) < 0.02)), pack("iron", (0.70, 0.74, 0.80)))
    # The lantern on its pole, an arm's length over their heads.
    j.put("pole", (np.hypot(x - 0.80, z + 0.26) < 0.026) & (y < 1.50), wood(BARK, 1, 551))
    j.put("pole", (np.abs(z + 0.26) < 0.02) & (np.abs(y - 1.46) < 0.02) & (x > 0.50) & (x < 0.82), wood(BARK, 0, 553))
    j.put("pole", j.s.seg_mask((0.80, 1.28, -0.26), (0.66, 1.46, -0.26), 0.016), wood(BARK, 0, 555))
    lantern(j, "candle", (0.54, -0.26), 1.155)
    return j


if __name__ == "__main__":
    args = sys.argv[1:]
    path = args[args.index("--look") + 1] if "--look" in args else ""
    kinds = [k for k in ("sled", "bench") if k in args or not [a for a in args if a != path and not a.startswith("--")]]
    made = [(k, globals()[k]()) for k in kinds]
    if path:
        look([m[1] for m in made], path)
    else:
        for kind, sculpture in made:
            export(kind, sculpture)
