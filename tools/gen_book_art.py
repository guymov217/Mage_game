"""The spellbook, as the market's sign painter builds his signs (scripts/ordan/maps/relic_models.gd, _sign): boards of walnut, dark
beams with a cream line, corner blocks, square nails; between the boards a thick stack of cream sheets.

    python3 tools/gen_book_art.py

Writes art/voxel/spellbook.glb: `left` and `right` (each half in its hinge's own space: the spine is the Y axis, +Z the reading
side, the page lies at z = 0), `spine`, `leaf` (a page that is being turned), `rest` (what it stands on). One book for the hand and for the lectern. What is
painted on a page (cloth, signs, tabs, ribbons) is cut while the game runs: scripts/ordan/book/book_relief.gd, same cells, same paint.
"""
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, pack, tint  # noqa: E402
import gen_env_art  # noqa: E402,F401  (registers brass)

OUT = os.path.join(os.path.dirname(__file__), "..", "art", "voxel")
VS = 0.005


def hexa(s):
    return tuple(int(s[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


# The sign's own paints.
PLANK = (hexa("98553b"), hexa("793e32"))
BEAM = hexa("473742")
GOLD = hexa("f0c788")
BRASS = hexa("c49156")
PLUM = hexa("7c2647")
PAGE = hexa("e8d0a2")          # (a step darker than the cream of the signs)
SHEETS = (hexa("d8bb88"), hexa("bd9462"))

HALF = 80            # cells from the spine to the board's edge
TALL = 48            # from the middle to its head
RIM = 7              # how much of the board is seen round the pages
PAGE_X, PAGE_Y = HALF - RIM, TALL - RIM
THICK = 7            # the stack
BOARD = 4


def lanes(base, along, seed, var=0.07, width=3, long=18):
    """Painted wood: lanes of one shade each, along the board."""
    def f(ix, iy, iz, x, y, z):
        i = [ix, iy, iz]
        a, b = [k for k in (0, 1, 2) if k != along]
        row = i[a] // width if a == 1 or along == 1 else i[a]
        run = np.floor(i[along] / long + 3.0 * hash3(row, i[b] // 9, 0, seed)).astype(np.int64)
        lane = hash3(row, 0, run, seed + 1)
        c = tint(base, var, lane)
        c[lane < 0.14] *= 0.86
        return pack("wood", c)
    return f


def paper(base, seed, var=0.022):
    def f(ix, iy, iz, x, y, z):
        return pack("plaster", tint(base, var, hash3(ix // 5, iy // 3, iz, seed)))
    return f


def half(side):
    """One board with its sheets, built for x >= 0 and then turned over to its side."""
    zlo = -(THICK + BOARD + 2)
    s = V.Sculpt(VS, (0, -TALL * VS, zlo * VS), (HALF * VS, TALL * VS, 4 * VS))
    nx, ny, nz = s.shape
    X, Y, Z = np.meshgrid(np.arange(nx), np.arange(ny) - TALL, np.arange(nz) + zlo, indexing="ij")
    edge_y = np.where(Y >= 0, TALL - 1 - Y, Y + TALL)          # cells from head or foot
    edge_x = HALF - 1 - X
    seed = 300 if side > 0 else 340
    back = -(THICK + BOARD)
    board = (Z >= back) & (Z < -THICK)
    # Six planks across, like the sign's, a groove between them.
    plank = (Y + TALL) // 16
    for k in range(6):
        s.put(board & (plank == k), lanes(PLANK[k % 2], 0, seed + k))
    s.carve(board & (Z == back) & ((Y + TALL) % 16 == 0) & (edge_y > 3))
    # The dark beams at head, foot and fore-edge, a step prouder on both faces; the cream line on them.
    beam = (edge_y < 6) | (edge_x < 6)
    s.put(beam & (Z >= back - 1) & (Z < -THICK + 1), lanes(BEAM, 0, seed + 9, 0.05))
    line = ((edge_y == 2) & (edge_x >= 2)) | ((edge_x == 2) & (edge_y >= 2))
    s.recolor(line & ((Z == -THICK) | (Z == back - 1)), pack("wood", GOLD))
    # Square nails along the fore-edge, and the corner blocks.
    for y in (-27, -14, 12, 25):
        s.box(((HALF - 5) * VS, y * VS, (back - 2) * VS), ((HALF - 1) * VS, (y + 3) * VS, (-THICK + 2) * VS), pack("wood", GOLD))
    # A stepped brass piece over each corner, let into the beam with a dark joint, a light edge above it and a nail through it.
    a, b = edge_x, edge_y
    reach = np.maximum(a, b) + np.minimum(a, b) // 2
    piece = (reach < 13) & (a < 12) & (b < 12)
    joint = (reach < 15) & (a < 13) & (b < 13) & ~piece
    s.put(joint & (Z >= back - 1) & (Z < -THICK + 1), pack("wood", hexa("2b1f29")))
    s.put(piece & (Z >= back - 2) & (Z < -THICK + 2), lanes(hexa("b8823f"), 1, seed + 11, 0.05))
    inner = piece & (reach < 11) & (a >= 1) & (b >= 1)
    s.put(inner & (Z >= back - 2) & (Z < -THICK + 3), lanes(hexa("cf9a4c"), 1, seed + 12, 0.05))
    from_head = TALL - 1 - Y
    lit = inner & (((Y > 0) & (b == 1)) | ((Y < 0) & (from_head == TALL * 2 - 11)))
    s.recolor(lit & (Z == -THICK + 2), pack("wood", GOLD))
    nail = (a >= 3) & (a < 7) & (b >= 3) & (b < 7)
    s.put(((a >= 2) & (a < 8) & (b >= 2) & (b < 8)) & (Z == -THICK + 2), pack("wood", hexa("6b4526")))
    s.put(nail & (Z >= back - 3) & (Z < -THICK + 4), pack("wood", hexa("e0ae58")))
    top = (from_head == np.where(Y > 0, 3, TALL * 2 - 7))
    s.recolor(nail & top & (Z == -THICK + 3), pack("wood", hexa("ffe2a0")))
    # The back of the board: a field of cloth with the sign painter's diamond.
    mid = np.abs(X - 37) + np.abs(Y)
    s.recolor((Z == back) & (np.abs(X - 37) < 25) & (np.abs(Y) < 34), pack("wood", BRASS))
    s.recolor((Z == back) & (np.abs(X - 37) < 23) & (np.abs(Y) < 32), lambda ix, iy, iz, x, y, z: pack("cloth", tint(PLUM, 0.05, hash3(ix // 3, iy // 5, 0, 71))))
    s.put((Z <= back) & (Z >= back - 1) & (mid < 17), pack("wood", GOLD))
    s.put((Z <= back) & (Z >= back - 2) & (mid < 9), pack("wood", hexa("ffdd79")))
    # The sheets: each a little shorter than the one below, two tones in turn; at the spine they bend down in steps.
    for k in range(THICK):
        z = -THICK + k
        up = THICK - 1 - k                                   # (0: the page that is read)
        give = -(up // 2)
        wave = hash3(Y // 7, k, 0, seed + 21) < 0.16
        reach = PAGE_X - (2 - up // 2 if up < 4 else 0) - (wave & (up > 0))
        m = (Z == z) & (X < reach) & (np.abs(Y + 0.5) < PAGE_Y + give * 0 - (1 if up == 0 else 0))
        bend = {0: 5, 1: 3, 2: 2, 3: 1}.get(up, 0)
        m &= X >= bend
        s.put(m, paper(PAGE if up == 0 else SHEETS[k % 2], seed + 30 + k))
    s.recolor((Z < 0) & (X < 6) & (Z >= -4), paper(tuple(c * 0.93 for c in PAGE), seed + 41))
    if side < 0:
        s.c = s.c[::-1, :, :].copy()
        s.lo = np.array([-HALF * VS, -TALL * VS, zlo * VS])
    return s


def spine():
    w = 9
    lo = -(THICK + BOARD + 5)
    s = V.Sculpt(VS, (-w * VS, -TALL * VS, lo * VS), (w * VS, TALL * VS, 0))
    nx, ny, nz = s.shape
    X, Y, Z = np.meshgrid(np.arange(nx) - w, np.arange(ny) - TALL, np.arange(nz) + lo, indexing="ij")
    ax = np.abs(X + 0.5)
    round_ = Z >= lo + np.maximum(0, np.floor(ax) - 4)
    s.put(round_ & (Z < -THICK) & (np.abs(Y + 0.5) < TALL), lanes(BEAM, 1, 381, 0.05))
    s.put(round_ & (Z < -THICK + 1) & (ax < 6) & (np.abs(Y + 0.5) < PAGE_Y), paper(SHEETS[1], 383))
    for y in (-40, -18, 14, 36):
        s.recolor((Z < -THICK - 1) & (Y >= y) & (Y < y + 4), pack("wood", GOLD))
    return s


def leaf():
    s = V.Sculpt(VS, (0, -PAGE_Y * VS, 0), ((PAGE_X - 3) * VS, PAGE_Y * VS, VS))
    s.put(np.ones(s.shape, bool), paper(PAGE, 391))
    return s


def rest():
    """What it stands on when it is read: two walnut struts behind the boards, and a ledge with two pegs under them. The book leans
    back 28 degrees, its foot on y = 0."""
    s = V.Sculpt(VS, (-0.30, -0.06, -0.30), (0.30, 0.34, 0.10))
    X, Y, Z = np.broadcast_arrays(*s.grids())
    lean = np.tan(np.radians(28.0))
    front = -Y * lean - 0.075
    for cx in (-0.17, 0.17):
        s.put((np.abs(X - cx) < 0.016) & (Y > -0.02) & (Y < 0.33) & (Z < front) & (Z > front - 0.03), lanes(PLANK[1], 1, 401))
        s.put((np.abs(X - cx) < 0.012) & (Y > -0.02) & (Y < 0.24) & (Z < front - 0.02 - (0.24 - Y) * 0.30) & (Z > front - 0.045 - (0.24 - Y) * 0.30), lanes(BEAM, 1, 403))
    s.put((np.abs(X) < 0.29) & (Y > -0.035) & (Y < -0.005) & (Z > -0.12) & (Z < 0.03), lanes(PLANK[0], 0, 405))
    s.put((np.abs(X) < 0.29) & (Y > -0.035) & (Y < 0.005) & (Z >= 0.03) & (Z < 0.045), lanes(BEAM, 0, 407))
    s.recolor((Z > 0.04) & (np.abs(Y + 0.0125) < 0.003), pack("wood", GOLD))
    for cx in (-0.2775, 0.2775):
        s.put((np.abs(X - cx) < 0.0125) & (Y > -0.045) & (Y < 0.015) & (Z >= 0.02) & (Z < 0.055), pack("wood", BRASS))
    return s


def main():
    meshes = {n: {m: a for (_, m), a in V.primitives(V.mesh(s)).items()} for n, s in
              {"left": half(-1), "right": half(1), "spine": spine(), "leaf": leaf(), "rest": rest()}.items()}
    print("triangles", V.write_glb(os.path.join(OUT, "spellbook.glb"), meshes, VS))


if __name__ == "__main__":
    main()
