"""The spellbook (scripts/ordan/book/book_model.gd): the small brother of the library's giant book, and the stand it lies on.

    python3 tools/gen_book_art.py

Sculpted with the same tool, the same surfaces and the same paints as the courts' furniture (gen_furniture_art.py, voxlib.py) and
drawn by the same shader (scripts/game/voxel_art.gd). 6 mm cells for the book, 2.5 cm for its stand (as the academy's own lectern).
Model frame: x right, y up the page, z toward the reader; the spine's hinge is the y axis; z = 0 is the top of the open page.
art/voxel/spellbook.glb: left, right (cover and leaves), spine (with the bookmark), leaf (the one that turns), plate_* (see plates())
art/voxel/spellbook_stand.glb
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, pack, tint  # noqa: E402
import gen_env_art  # noqa: E402,F401
from gen_furniture_art import BARK, LEATHER, OAK, WALNUT, wood  # noqa: E402

OUT = os.path.join(os.path.dirname(__file__), "..", "art", "voxel")
VS = 0.006
PAPER = (0.88, 0.765, 0.55)
TRIM = (0.74, 0.55, 0.33)
CLOTH = (0.60, 0.275, 0.205)
YELLOW = (0.88, 0.63, 0.29)
CREAM = (0.93, 0.80, 0.55)
PINK = (0.68, 0.34, 0.41)
BLUE = (0.25, 0.47, 0.70)
W, H = 82, 54            # a leaf: its width, and half its height
CW, CH = 89, 61          # the cover
DEEP = 17                # how thick the leaves of one side are


def wave(seed, base, var, along=0, long=9):
    """Painted cloth or paper: short runs of cells, each run a shade."""
    def f(ix, iy, iz, x, y, z):
        i = [ix, iy, iz]
        across = i[1] if along == 0 else i[0]
        run = (i[along] + (hash3(across, iz, 0, seed) * long).astype(np.int64)) // long
        return pack(f.mat, tint(base, var, np.floor(hash3(run, across, iz, seed + 1) * 4) / 3.0))
    f.mat = "cloth"
    return f


def paper(seed, base=PAPER, var=0.018):
    f = wave(seed, base, var, 0, 14)
    f.mat = "plaster"
    return f


def grid(lo, hi):
    s = V.Sculpt(VS, [v * VS for v in lo], [v * VS for v in hi])
    x, y, z = [np.broadcast_to(np.floor(g / VS + 0.001).astype(int), s.shape) for g in s.grids()]
    return s, x, y, z


def corner(dx, dy):
    """A brass corner: a stepped triangle. dx, dy: cells in from the corner."""
    return (dx // 2 + dy // 2 < 9) & (dx >= 0) & (dy >= 0)


def half(side):
    lo = (-1, -CH - 2, -23) if side > 0 else (-CW - 2, -CH - 2, -23)
    hi = (CW + 2, CH + 2, 2) if side > 0 else (1, CH + 2, 2)
    s, x, y, z = grid(lo, hi)
    ax = x if side > 0 else -1 - x                     # cells out from the spine
    ay = np.where(y >= 0, y, -1 - y)
    # the cover: cloth, two cells, with a cream line sewn round its back and the star of the market's floor
    board = (ax >= 2) & (ax < CW) & (ay < CH) & (z >= -DEEP - 3) & (z < -DEEP)
    s.put(board, wave(7, CLOTH, 0.05))
    back = board & (z == -DEEP - 3)
    dx, dy = CW - 1 - ax, CH - 1 - ay
    s.recolor(board & (z == -DEEP - 1) & (np.minimum(dx, dy) == 2) & (ax > 6), pack("cloth", CREAM))
    s.recolor(back & (np.minimum(np.minimum(dx, dy), ax - 2) == 5), pack("cloth", CREAM))
    cx, cy = ax - CW // 2, y
    d = np.minimum(np.abs(cx) + np.abs(cy), 1000)
    star = (d < 25) & ((np.abs(cx) * 3 + np.abs(cy) < 27) | (np.abs(cx) + np.abs(cy) * 3 < 27)) | (np.abs(cx) + np.abs(cy) < 15)
    s.recolor(back & star, pack("cloth", CREAM))
    s.recolor(back & (np.abs(cx) + np.abs(cy) < 7), pack("cloth", CLOTH))
    # the leaves: steps down into the gutter and off the outer edge, sheets that do not all end at one line
    top = np.select([ax < 3, ax < 6, ax < 9, ax >= W - 1, ax >= W - 3], [-6, -3, -1, -2, -1], 0)
    sheet = np.clip((-z - 1) // 2, 0, 10)
    short = (hash3(sheet, 3, 1 if side > 0 else 2, 21) * 2.4).astype(int)
    block = (ax >= 1) & (ax < W - np.where(z < -2, short, 0)) & (ay < H - np.where(z < -2, short // 2, 0)) & (z < top) & (z >= -DEEP)
    s.put(block, paper(11))
    edge = block & (z < -2)
    s.recolor(edge & (sheet % 2 == 1), paper(12, (0.72, 0.55, 0.36)))
    for deep, k in ((15, 0.96), (12, 0.91), (9, 0.84), (6, 0.74), (3, 0.62)):          # (the soft dark of a book's middle)
        s.recolor(block & (z == top - 1) & (ax < deep), paper(13, tuple(c * k for c in PAPER)))
    # a painted line round the page, open at its corners, stepped as the market's corners are
    face = block & (z == top - 1)
    ex, ey = W - 1 - ax, H - 1 - ay
    line = ((ex == 3) & (ey > 7)) | ((ey == 3) & (ex > 7) & (ax > 15))
    line |= ((ex == 7) & (ey >= 3) & (ey <= 7)) | ((ey == 7) & (ex >= 3) & (ex <= 7))
    s.recolor(face & line, pack("plaster", TRIM))
    # brass corners, one cell proud of the cloth all round
    for down in (False, True):
        ddy = (CH if not down else CH) - np.where(down, -1 - y, y)
        m = corner(CW - ax, ddy) & (z >= -DEEP - 4) & (z < -DEEP + 1) & (ax <= CW) & (ay <= CH)
        s.put(m, wave(31, YELLOW, 0.05, 0, 3))
    return s


def spine():
    s, x, y, z = grid((-7, -CH - 16, -25), (7, CH + 3, 2))
    ax = np.where(x >= 0, x, -1 - x)
    ay = np.where(y >= 0, y, -1 - y)
    s.put((ax < 6) & (ay < CH) & (z >= -DEEP - 5 + ax // 2) & (z < -DEEP), wave(8, (0.50, 0.21, 0.17), 0.05, 1))
    for b in (20, 44):
        s.put((ax < 6) & (np.abs(ay - b) < 2) & (z >= -DEEP - 6 + ax // 2) & (z < -DEEP), pack("cloth", YELLOW))
    s.put((ax < 4) & (ay < H) & (z >= -DEEP) & (z < -8), paper(14, (0.78, 0.64, 0.45)))
    s.put((ax < 5) & (ay >= H - 1) & (ay < H + 2) & (z >= -DEEP) & (z < -7), lambda ix, iy, iz, X, Y, Z: pack("cloth", np.where(((ix // 2) % 2 == 0)[:, None], CREAM, CLOTH)))
    # the bookmark: a pink band of cells that lies in the gutter in slow folds and hangs out below
    fold = np.round(1.6 * np.sin(y * 0.16)).astype(int)
    lean = np.round(1.2 * np.sin(y * 0.16 + 0.8)).astype(int)
    band = (np.abs(x - lean + 0.5) < 2.1) & (y < H - 2) & (y >= -CH - 13)
    tail = (y < -CH - 9) & (np.abs(x - lean + 0.5) < (-CH - 9 - y))
    lit = np.cos(y * 0.16)[...] > 0
    m = band & ~tail & (z == -7 + fold)
    s.put(m, lambda ix, iy, iz, X, Y, Z: pack("cloth", np.where((np.cos(np.floor(Y / VS + 0.001) * 0.16) > 0)[:, None], PINK, (0.53, 0.20, 0.28))))
    return s


def leaf():
    s, x, y, z = grid((0, -H, 0), (W, H, 2))
    s.put((z == 0) & (x > 1), paper(15))
    return s


def stand():
    """A walnut stand as steep as a music stand, so that a reader sees the hall over it: a foot, a post, a board, a ledge, brass bands."""
    vs = 0.025
    s = V.Sculpt(vs, (-0.70, 0.0, -0.55), (0.70, 1.70, 0.55))
    x, y, z = np.broadcast_arrays(*s.grids())
    s.put((np.abs(x) < 0.42) & (np.abs(z) < 0.32) & (y < 0.10), wood(BARK, 0, 1))
    s.put((np.abs(x) < 0.33) & (np.abs(z) < 0.24) & (y >= 0.10) & (y < 0.15), wood(OAK, 0, 2))
    s.put((np.abs(x) < 0.11) & (np.abs(z) < 0.11) & (y >= 0.15) & (y < 1.12), wood(OAK, 1, 3))
    for yy in (0.20, 0.86):
        s.put((np.abs(x) < 0.14) & (np.abs(z) < 0.14) & (np.abs(y - yy) < 0.026), pack("cloth", YELLOW))
    top = 1.15 - z * 1.35
    desk = (np.abs(x) < 0.47) & (np.abs(z) < 0.27) & (y >= top - 0.14) & (y < top)
    s.put(desk, wood(WALNUT, 0, 4))
    s.recolor(desk & (np.abs(x) > 0.42), wood(OAK, 2, 5))
    s.put((np.abs(x) < 0.62) & (z >= 0.22) & (z < 0.38) & (y >= 0.74) & (y < 0.80), wood(OAK, 0, 6))
    s.put((np.abs(x) < 0.62) & (z >= 0.355) & (z < 0.38) & (y >= 0.74) & (y < 0.85), wood(OAK, 0, 7))
    return s, vs


def rack():
    """A leaning board of planks, for a row of books."""
    vs = 0.025
    s = V.Sculpt(vs, (-1.80, -1.35, -0.10), (1.80, 0.90, 0.10))
    x, y, z = np.broadcast_arrays(*s.grids())
    plank = np.floor((y + 0.9 + 1e-6) / 0.15).astype(int)
    for i in range(12):
        s.put((plank == i) & (z < 0.0) & (np.abs(x) < 1.78), wood(WALNUT if i % 2 else BARK, 0, 50 + i))
    s.put((np.abs(x) > 1.72) & (y > -0.9) & (z < 0.03), wood(OAK, 1, 70))
    for yy in (-0.84, 0.02):
        s.put((np.abs(y - yy) < 0.026) & (z >= 0.0) & (np.abs(x) < 1.72), wood(OAK, 0, 71))
    for xx in (-1.3, 1.3):          # two feet
        s.put((np.abs(x - xx) < 0.05) & (y < -0.9) & (np.abs(z + 0.02) < 0.06), wood(OAK, 1, 72))
    return s


def main():
    meshes = {}
    for name, s in (("left", half(-1)), ("right", half(1)), ("spine", spine()), ("leaf", leaf())):
        for (_g, m), arr in V.primitives(V.mesh(s)).items():
            meshes.setdefault(name, {})[m] = arr
        print(name, {k: len(v[3]) // 3 for k, v in meshes[name].items()})
    V.write_glb(os.path.join(OUT, "spellbook.glb"), meshes, VS)
    V.export(rack(), os.path.join(OUT, "spellbook_rack.glb"), "rack")
    s, vs = stand()
    print("stand", V.export(s, os.path.join(OUT, "spellbook_stand.glb"), "stand"))


if __name__ == "__main__":
    main()
