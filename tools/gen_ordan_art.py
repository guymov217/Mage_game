"""Ordan's courtyard kit: the Duelling Courtyard of the Academy at night (docs/DESIGN.md, "חצר הדו-קרבות": a fountain in the
centre, marble columns and arches). Voxel models for scripts/ordan/courtyard.gd, written to art/voxel/:

    ac_column (+ _chunks)    a fluted marble column, 4.5 m, that breaks (Breakable "marble")
    ac_low_wall (+ _chunks)  a low wall of dressed stone, 3.1 m long, that breaks (Breakable "stone")
    ac_fountain              the octagonal basin with its pedestal and upper bowl (unbreakable; the water is drawn by the game)
    ac_floor                 the flagstones of the courtyard, 20 x 16 m (unbreakable)
    ac_wall_long/_short      the perimeter: a wall of blind arches on pilasters, with a cornice (unbreakable)
    ac_torch                 an iron cup on a bracket with a burning torch (the game puts a light at its flame)
    ac_tower, ac_hall        the Academy beyond the walls: dark towers and halls with candle-lit windows (backdrop only)
    ac_wood_screen (+ _chunks)  a practice screen of dark library oak (Breakable "wood"), 2.4 x 1.8 m, that breaks into boards
    sp_wall_stone (+ _chunks)   one 0.6 m segment of an earth spell's wall, rough conjured stone, 2.4 m (Breakable "stone")
    sp_wall_ice (+ _chunks)     one 0.6 m segment of an ice spell's wall, clear blue ice, 2.4 m (Breakable "ice")

Built on Wrecksmith's sculpting kit (tools/voxlib.py, tools/gen_voxel_art.py, tools/gen_map_art.py). Needs numpy, numba, scipy.

    python3 tools/gen_ordan_art.py              # everything
    python3 tools/gen_ordan_art.py ac_column    # one model (and its chunks)
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, vnoise, tint, pack  # noqa: E402
import gen_voxel_art as G  # noqa: E402
import gen_map_art as M  # noqa: E402

# ---- palette (sRGB): night stone and pale marble; the scene's light makes them blue, the torches warm them.
STONE = (0.50, 0.50, 0.54)
STONE_DARK = (0.36, 0.36, 0.41)
STONE_WARM = (0.52, 0.48, 0.44)
MARBLE = (0.74, 0.72, 0.68)
MARBLE_SHADE = (0.64, 0.63, 0.60)
MOSS = (0.26, 0.32, 0.24)
FLOOR = (0.38, 0.385, 0.42)
IRON = (0.12, 0.12, 0.13)


def _full(s, m):
    return np.broadcast_to(m, s.c.shape)


def ac_column(s):
    """A fluted marble column 4.5 m tall: a square plinth, a torus base, a shaft with 16 flutes and a little entasis,
    an echinus and a square abacus."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    ang = np.arctan2(x, z)
    sq = np.maximum(np.abs(x), np.abs(z))
    r_shaft = 0.30 - 0.035 * (y / 4.5)
    s.put(_full(s, (sq < 0.42) & (y < 0.22)), G.ashlar("marble", MARBLE_SHADE, 0.5, 0.22, 0.05, seed=501, radial=False, vs=0.05))
    s.put(_full(s, (d < 0.37) & (y >= 0.22) & (y < 0.32)), G.plain("marble", MARBLE, 0.03, 0.04, seed=502))
    s.put(_full(s, (d < 0.34) & (y >= 0.32) & (y < 0.38)), G.plain("marble", MARBLE_SHADE, 0.03, 0.04, seed=503))
    shaft = (d < r_shaft) & (y >= 0.38) & (y < 4.0)
    s.put(_full(s, shaft), G.ashlar("marble", MARBLE, 3.0, 0.9, 0.04, seed=504, mortar=0.9, radial=False, vs=0.05))
    flute = np.abs(np.mod(ang * 16 / (2 * math.pi), 1.0) - 0.5) < 0.2
    s.carve(_full(s, shaft & flute & (d > r_shaft - 0.05) & (y > 0.55) & (y < 3.85)))
    s.put(_full(s, (d < 0.34) & (y >= 4.0) & (y < 4.08)), G.plain("marble", MARBLE_SHADE, 0.03, 0.04, seed=505))
    ech = (d < 0.30 + (y - 4.08) * 1.0) & (y >= 4.08) & (y < 4.2)
    s.put(_full(s, ech), G.plain("marble", MARBLE, 0.03, 0.04, seed=506))
    s.put(_full(s, (sq < 0.43) & (y >= 4.2) & (y < 4.5)), G.ashlar("marble", MARBLE_SHADE, 0.45, 0.3, 0.04, seed=507, radial=False, vs=0.05))
    # Old stone: a few chips off the edges, a darker foot.
    chip = (hash3(np.floor(x / 0.05).astype(np.int64), np.floor(y / 0.05).astype(np.int64), np.floor(z / 0.05).astype(np.int64), 508) < 0.05) & (d > r_shaft - 0.06)
    s.carve(_full(s, chip & (y > 0.5) & (y < 3.9)))
    foot = _full(s, (y < 0.6) & (hash3(np.floor(x / 0.05).astype(np.int64), np.floor(y / 0.05).astype(np.int64), np.floor(z / 0.05).astype(np.int64), 509) < 0.5 - y))
    s.recolor(foot, pack("marble", (0.62, 0.62, 0.62)))
    # Grime (env dressing pass): darker toward the foot in steps, a few weather streaks under the abacus (recolour only: the
    # pieces' shapes, and so the physics, do not change).
    _grime(s, x, y, z, d, ang)


def _grime(s, x, y, z, d, ang):
    k = np.round(np.clip((1.6 - y) / 1.6, 0, 1) * 3) / 3 * 0.18
    st = np.zeros(np.broadcast_shapes(x.shape, y.shape, z.shape), np.float32)
    for a0 in (0.4, 2.3, 4.4):
        da = np.abs(np.mod(ang - a0 + math.pi, 2 * math.pi) - math.pi)
        st = np.maximum(st, ((da < 0.12) & (y > 2.2) & (y < 4.0)) * (0.10 + 0.08 * ((y - 2.2) / 1.8)))
    m = np.broadcast_to((k + st) > 0, s.c.shape) & (s.c != 0) & ((s.c >> 24) == 9)
    idx = np.nonzero(m)
    v = s.c[idx]
    rgb = np.stack([(v >> 16) & 255, (v >> 8) & 255, v & 255], -1).astype(np.float32) / 255.0
    kk = np.broadcast_to(k + st, s.c.shape)[idx]
    s.c[idx] = pack("marble", rgb * (1.0 - kk)[:, None])


def ac_low_wall(s):
    """A low wall of dressed stone, 3.1 m long, 0.92 m high, with a darker coping."""
    x, y, z = s.grids()
    s.put(_full(s, (np.abs(x) < 1.5) & (np.abs(z) < 0.27) & (y < 0.82)), G.ashlar("stone", STONE, 0.5, 0.2, 0.07, seed=511, radial=False, vs=0.05))
    s.put(_full(s, (np.abs(x) < 1.55) & (np.abs(z) < 0.3) & (y >= 0.82) & (y < 0.92)), G.ashlar("stone", STONE_DARK, 0.7, 0.1, 0.05, seed=512, radial=False, vs=0.05))
    G.chip(s, _full(s, (y > 0.1)), 0.5, 0.2, 513, radial=False)


def _oct(x, z):
    """Octagon 'radius': the distance measure whose level sets are regular octagons."""
    return np.maximum(np.maximum(np.abs(x), np.abs(z)), (np.abs(x) + np.abs(z)) / math.sqrt(2.0))


def ac_fountain(s):
    """The fountain in the middle of the courtyard: an octagonal basin (r 1.4, 0.7 m high, a wide rim), a pedestal and an
    upper bowl with a finial. Weathered stone, moss along the water line. The water itself is drawn by the game."""
    x, y, z = s.grids()
    o = _oct(x, z)
    d = np.sqrt(x * x + z * z)
    basin = (o < 1.4) & (y < 0.62) & ((o > 1.2) | (y < 0.12))
    s.put(_full(s, basin), G.ashlar("stone", STONE_WARM, 0.6, 0.2, 0.06, seed=521, radial=True, vs=0.05))
    rim = (o < 1.46) & (o > 1.14) & (y >= 0.62) & (y < 0.72)
    s.put(_full(s, rim), G.plain("marble", MARBLE_SHADE, 0.04, 0.05, seed=522))
    # Moss and wet dark stone on the inside of the basin up to the water line.
    wet = _full(s, (o > 1.15) & (o < 1.22) & (y < 0.5)) | _full(s, (y < 0.14) & (o < 1.2))
    s.recolor(wet & (hash3(*np.indices(s.c.shape), 523) < 0.6), pack("stone", MOSS))
    # The pedestal: a square foot, a round stem, a bowl, a finial.
    s.put(_full(s, (np.maximum(np.abs(x), np.abs(z)) < 0.32) & (y < 0.35)), G.ashlar("stone", STONE, 0.3, 0.35, 0.05, seed=524, radial=False, vs=0.05))
    s.put(_full(s, (d < 0.17) & (y >= 0.35) & (y < 1.25)), G.plain("marble", MARBLE, 0.03, 0.05, seed=525))
    s.put(_full(s, (d < 0.22) & (y >= 0.7) & (y < 0.78)), G.plain("marble", MARBLE_SHADE, 0.03, 0.05, seed=526))
    bowl = (d < 0.2 + (y - 1.2) * 2.2) & (y >= 1.2) & (y < 1.45) & ~((d < 0.08 + (y - 1.2) * 2.2) & (y >= 1.32))
    s.put(_full(s, bowl), G.plain("marble", MARBLE, 0.03, 0.05, seed=527))
    s.put(_full(s, (d < 0.07) & (y >= 1.3) & (y < 1.6)), G.plain("marble", MARBLE_SHADE, 0.03, 0.05, seed=528))
    s.put(_full(s, (np.sqrt(x * x + (y - 1.66) ** 2 + z * z) < 0.09)), G.plain("marble", MARBLE, 0.03, 0.05, seed=529))


def ac_floor(s):
    """The courtyard's flagstones, 20 x 16 m, one voxel thick: big slabs of night stone in rows, each its own shade,
    dark joints between them, and a border of long kerb stones."""
    x, y, z = s.grids()
    X = np.broadcast_to(x[:, 0, :], (s.c.shape[0], s.c.shape[2]))
    Z = np.broadcast_to(z[:, 0, :], (s.c.shape[0], s.c.shape[2]))
    sid, dist, n = M.flagstones(X, Z, 531, w=(1.0, 1.9), d=(0.9, 1.4))
    rng = np.random.default_rng(532)
    shade = rng.uniform(-1.0, 1.0, n + 1).astype(np.float32)
    warm = rng.uniform(-1.0, 1.0, n + 1).astype(np.float32)
    base = np.array(FLOOR, np.float32)
    rgb = base[None, None, :] * (1.0 + 0.08 * shade[sid])[..., None]
    rgb = rgb * (1.0 + 0.04 * np.stack([warm[sid], warm[sid] * 0.3, -warm[sid]], -1))
    # (No per-voxel grain here: the voxel shader adds it, and whole slabs of one colour merge into big quads.)
    joint = dist < 0.05
    rgb[joint] = rgb[joint] * 0.62
    # The kerb: one row of long slabs around the edge, a little darker.
    edge = (np.abs(X) > 9.4) | (np.abs(Z) > 7.4)
    rgb[edge & ~joint] *= 0.85
    cells = pack("stone", rgb.reshape(-1, 3)).reshape(X.shape)
    s.c[:, 0, :] = cells


def _wall(s, length):
    """A wall `length` m long along x, 4 m high: its inner face at z = 0 (facing +z), 0.6 m thick behind it. Pilasters every
    2.5 m stand out 0.12 m; between them a blind arch is sunk 0.12 m into the face. A plinth course and a cornice."""
    x, y, z = s.grids()
    body = (z >= -0.6) & (z < 0.0) & (np.abs(x) < length / 2) & (y < 4.0)
    s.put(_full(s, body), G.ashlar("stone", STONE, 0.6, 0.3, 0.07, seed=541, radial=False, vs=0.1))
    bay = 2.5
    u = np.mod(x + length / 2, bay)              # along the bay
    c = u - bay / 2                              # from the middle of the bay
    pil = (np.abs(c) > bay / 2 - 0.25) & (z >= 0.0) & (z < 0.12) & (np.abs(x) < length / 2) & (y < 3.6)
    s.put(_full(s, pil), G.ashlar("stone", STONE_WARM, 0.5, 0.3, 0.06, seed=542, radial=False, vs=0.1))
    # The blind arch: a semicircle on posts, sunk into the face.
    half = bay / 2 - 0.45
    spring = 2.4
    arch = (np.abs(c) < half) & (y > 0.5) & ((y < spring) | (np.sqrt(c * c + (y - spring) ** 2) < half))
    s.carve(_full(s, arch & (z >= -0.12) & (z < 0.0) & (np.abs(x) < length / 2 - 0.3)))
    # Voussoirs: a ring of darker stones around the arch.
    ring = (np.sqrt(c * c + (y - spring) ** 2) >= half) & (np.sqrt(c * c + (y - spring) ** 2) < half + 0.2) & (y >= spring)
    s.recolor(_full(s, ring & (z > -0.15) & (np.abs(x) < length / 2 - 0.3)), pack("stone", STONE_DARK))
    # The back of the niche a little darker (it is in shadow and older).
    s.recolor(_full(s, arch & (z >= -0.22) & (z < -0.12)), pack("stone", (0.40, 0.40, 0.45)))
    s.put(_full(s, (z >= 0.0) & (z < 0.08) & (np.abs(x) < length / 2) & (y < 0.4)), G.ashlar("stone", STONE_DARK, 0.8, 0.4, 0.05, seed=543, radial=False, vs=0.1))
    s.put(_full(s, (z >= -0.6) & (z < 0.2) & (np.abs(x) < length / 2) & (y >= 3.6) & (y < 3.8)), G.plain("stone", STONE_DARK, 0.03, 0.05, seed=544))
    s.put(_full(s, (z >= -0.6) & (z < 0.1) & (np.abs(x) < length / 2) & (y >= 3.8) & (y < 4.1)), G.ashlar("stone", STONE, 0.7, 0.3, 0.05, seed=545, radial=False, vs=0.1))
    # Damp at the foot, streaks down from the cornice.
    damp = _full(s, (y < 0.6) & (z > -0.2)) & (hash3(*np.indices(s.c.shape), 546) < 0.35)
    s.recolor(damp, pack("stone", (0.30, 0.32, 0.33)))


def ac_wall_long(s):
    _wall(s, 21.2)


def ac_wall_short(s):
    _wall(s, 16.0)


def ac_torch(s):
    """A torch in an iron cup on a bracket, for a pilaster: mounted at z = 0 (the wall's face), standing out along +z.
    The flame's middle is at (0, 0.5, 0.25) in the model's frame (scripts/ordan/courtyard.gd puts its light there)."""
    x, y, z = s.grids()
    iron = pack("iron", IRON)
    s.put(_full(s, (np.abs(x) < 0.05) & (z >= 0.0) & (z < 0.04) & (y >= -0.1) & (y < 0.25)), iron)          # the plate on the wall
    s.put(_full(s, (np.abs(x) < 0.025) & (z >= 0.0) & (z < 0.25) & (y >= 0.05) & (y < 0.1)), iron)           # the arm
    cup = (np.sqrt(x * x + (z - 0.25) ** 2) < 0.07 + (y - 0.15) * 0.4) & (y >= 0.15) & (y < 0.3)
    s.put(_full(s, cup), iron)
    s.put(_full(s, (np.sqrt(x * x + (z - 0.25) ** 2) < 0.03) & (y >= 0.05) & (y < 0.15)), iron)
    s.put(_full(s, (np.sqrt(x * x + (z - 0.25) ** 2) < 0.045) & (y >= 0.2) & (y < 0.4)), pack("wood", (0.22, 0.14, 0.08)))
    fl = np.sqrt(x * x + (z - 0.25) ** 2)
    s.put(_full(s, (fl < 0.07 - (y - 0.38) * 0.2) & (y >= 0.36) & (y < 0.55)), pack("ember", (1.0, 0.52, 0.14)))
    s.put(_full(s, (fl < 0.035 - (y - 0.5) * 0.15) & (y >= 0.5) & (y < 0.68)), pack("ember", (1.0, 0.8, 0.38)))


ROOF = (0.16, 0.17, 0.22)
WINDOW = (0.95, 0.62, 0.28)
WINDOW_DARK = (0.08, 0.09, 0.13)


def ac_tower(s):
    """A round tower of the Academy beyond the walls (backdrop only): 12 m of dark stone, a conical slate roof to 18 m,
    narrow windows, some of them lit by candles."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    ang = np.arctan2(x, z)
    s.put(_full(s, (d < 2.4) & (y < 12.0)), G.ashlar("stone", STONE_DARK, 1.0, 0.5, 0.06, seed=561, radial=True, vs=0.25))
    s.put(_full(s, (d < 2.7) & (y >= 11.5) & (y < 12.25)), pack("stone", STONE))
    s.put(_full(s, (d < 2.7 * (1.0 - (y - 12.25) / 6.0)) & (y >= 12.25) & (y < 18.25)), G.plain("stone", ROOF, 0.04, 0.05, seed=562))
    sector = np.floor(np.mod(ang / (2 * math.pi) * 8.0, 8.0))
    win = (np.abs(np.mod(ang / (2 * math.pi) * 8.0, 1.0) - 0.5) < 0.09) & (d > 2.1)
    for k, (y0, y1) in enumerate([(3.0, 4.5), (6.5, 8.0), (9.5, 10.75)]):
        band = _full(s, win & (y >= y0) & (y < y1))
        lit = _full(s, (hash3(sector.astype(np.int64), np.full_like(sector, k, dtype=np.int64), 0, 563 + k) < 0.45) & np.ones_like(y, dtype=bool))
        s.put(band & lit, pack("ember", WINDOW))
        s.put(band & ~lit, pack("stone", WINDOW_DARK))


def ac_hall(s):
    """A hall of the Academy beyond the walls (backdrop only), 16 m long: dark stone walls, a steep slate roof, tall
    arched windows, a few lit. Its front (the windows) faces -z, toward the courtyard when it stands behind +z."""
    x, y, z = s.grids()
    s.put(_full(s, (np.abs(x) < 8.0) & (np.abs(z) < 3.0) & (y < 7.0)), G.ashlar("stone", STONE_DARK, 1.0, 0.5, 0.06, seed=571, radial=False, vs=0.25))
    roof = (np.abs(z) < 3.4 - (y - 7.0) * 0.8) & (y >= 7.0) & (np.abs(x) < 8.2)
    s.put(_full(s, roof), G.plain("stone", ROOF, 0.04, 0.05, seed=572))
    u = np.mod(x + 1.0, 2.0) - 1.0
    bay = np.floor((x + 1.0) / 2.0)
    arch = (np.abs(u) < 0.38) & (((y >= 2.0) & (y < 4.5)) | ((y >= 4.5) & (np.sqrt(u * u + (y - 4.5) ** 2) < 0.38)))
    front = (z < -2.7) & (np.abs(x) < 7.0)
    lit = hash3(bay.astype(np.int64), np.zeros_like(bay, dtype=np.int64), 0, 573) < 0.5
    s.put(_full(s, arch & front & lit), pack("ember", WINDOW))
    s.put(_full(s, arch & front & ~lit), pack("stone", WINDOW_DARK))


# ---- phase 3: the training screen and the spell walls (docs/style: library oak #5a3c24, brass; spells the only saturated colour)
OAK = (0.353, 0.235, 0.141)
OAK_DARK = (0.24, 0.155, 0.09)
BRASS = (0.72, 0.56, 0.28)
PAINT_PALE = (0.74, 0.68, 0.52)
PAINT_RED = (0.46, 0.14, 0.11)
EARTH = (0.58, 0.48, 0.37)
EARTH_DARK = (0.34, 0.27, 0.2)
ICE = (0.70, 0.88, 0.97)
ICE_DEEP = (0.36, 0.62, 0.86)

SCREEN_BOARD = 0.24     # the screen's boards, metres wide


def _boards(base, seed):
    """Vertical oak boards SCREEN_BOARD wide across x: each its own shade, the grain running up them in lanes that wander,
    a dark seam between boards."""
    def f(ix, iy, iz, x, y, z):
        b = np.floor((x + 1.2) / SCREEN_BOARD)
        bi = b.astype(np.int64)
        c = tint(base, 0.12, hash3(bi, 0, 0, seed))
        lane = ix + np.floor(vnoise(x * 0, y, b * 3.1, 0.3, seed + 3) * 2.0).astype(np.int64)
        g = hash3(lane, 0, bi, seed + 1)
        c = c * (1.0 - 0.16 * (g < 0.3) + 0.07 * (g > 0.85))[:, None]
        c = c * tint((1, 1, 1), 0.03, hash3(ix, iy, iz, seed + 2))
        seam = np.mod(x + 1.2, SCREEN_BOARD) < 0.035
        c[seam] *= 0.55
        return pack("wood", c)
    return f


def ac_wood_screen(s):
    """A practice screen of the Academy's training yard: vertical boards of dark library oak in a frame of posts and rails
    on two feet, two cross battens and a brace nailed with brass studs, and a faded painted target on its face (front +z).
    2.4 m wide, 1.8 m high, 0.12 m thick; it stands on its own."""
    x, y, z = s.grids()
    ax = np.abs(x)
    panel = (ax < 1.1) & (y >= 0.18) & (y < 1.72) & (np.abs(z) < 0.04)
    s.put(_full(s, panel), _boards(OAK, 601))
    frame = G.grain("wood", OAK_DARK, along=1, var=0.06, seed=602)
    s.put(_full(s, (ax >= 1.1) & (ax < 1.2) & (y < 1.82) & (np.abs(z) < 0.06)), frame)                      # the posts
    s.put(_full(s, (ax < 1.2) & (y >= 1.72) & (y < 1.82) & (np.abs(z) < 0.06)), G.grain("wood", OAK_DARK, along=0, var=0.06, seed=603))
    s.put(_full(s, (ax < 1.1) & (y >= 0.1) & (y < 0.18) & (np.abs(z) < 0.05)), G.grain("wood", OAK_DARK, along=0, var=0.06, seed=604))
    s.put(_full(s, (np.abs(ax - 1.15) < 0.07) & (y < 0.1) & (np.abs(z) < 0.22)), G.grain("wood", OAK_DARK, along=2, var=0.06, seed=605))  # the feet
    # The battens across the face, and a brace between them (front, z 0.04..0.08).
    front = (z >= 0.04) & (z < 0.08) & (ax < 1.1)
    bat = front & ((np.abs(y - 0.5) < 0.05) | (np.abs(y - 1.4) < 0.05))
    # (Two short braces in the outer bays, rising toward the middle: the painted target between them stays clear.)
    brace = front & (np.abs(y - (0.55 + (1.0 - ax) * (1.35 - 0.55) / 0.5)) < 0.05) & (ax < 1.0) & (ax > 0.5)
    s.put(_full(s, bat | brace), G.grain("wood", OAK_DARK, along=0, var=0.05, seed=606))
    # The painted target: faded cream and crimson rings on the boards' face, centred between the battens.
    r = np.sqrt(x * x + (y - 0.95) ** 2)
    face = panel & (z > 0.0)
    rings = (r < 0.38) & ~(bat | brace)
    pale = rings & ((r < 0.09) | ((r >= 0.18) & (r < 0.27)))
    red = rings & ~pale
    wear = hash3(*np.indices(s.c.shape), 607) < 0.08
    s.recolor(_full(s, face) & red & ~wear, pack("wood", PAINT_RED))
    s.recolor(_full(s, face) & pale & ~wear, pack("wood", PAINT_PALE))
    # Brass studs where the battens and the brace cross each board.
    bc = (np.floor((x + 1.2) / SCREEN_BOARD) + 0.5) * SCREEN_BOARD - 1.2
    stud = (np.abs(x - bc) < 0.03) & (z >= 0.08) & (z < 0.1) & (ax < 1.1)
    stud = stud & ((np.abs(y - 0.5) < 0.025) | (np.abs(y - 1.4) < 0.025))
    s.put(_full(s, stud), pack("bronze", BRASS))
    s.put(_full(s, (ax >= 1.12) & (ax < 1.18) & (z >= 0.06) & (z < 0.08) & ((np.abs(y - 1.77) < 0.03) | (np.abs(y - 0.14) < 0.03))), pack("bronze", BRASS))


def sp_wall_stone(s):
    """One segment (0.6 m) of an earth spell's wall: rough stone heaved up out of the floor, rugged blocks of earthy brown
    stone with dark cracks between them, a ragged top, a little wider at the foot. 2.4 m high (a lower wall stands sunk)."""
    x, y, z = s.grids()
    top = 2.4 - 0.16 * vnoise(x, 0 * x, z, 0.18, 611) - 0.06 * (np.abs(x) > 0.24)
    half = 0.2 + 0.05 * (1.0 - y / 2.4) + 0.025 * (vnoise(x, y, z * 0, 0.2, 612) - 0.5)
    body = (np.abs(x) < 0.3) & (np.abs(z) < half) & (y < top)
    s.put(_full(s, body), G.ashlar("stone", EARTH, 0.3, 0.22, 0.2, seed=613, radial=False, vs=0.05, mortar=0.66))
    crack = _full(s, body) & (hash3(*np.indices(s.c.shape), 614) < 0.04)
    s.recolor(crack, pack("stone", EARTH_DARK))
    # Rough-hewn: some blocks stand proud of the face and some are sunk (the outer voxel layer of a sunk block is gone).
    within, jy, b, row = G.ashlar_joints(np.broadcast_to(x, s.c.shape), np.broadcast_to(y, s.c.shape), np.broadcast_to(z, s.c.shape) * 0, 0.3, 0.22, radial=False)
    sunk = hash3(b.astype(np.int64), row.astype(np.int64), 0, 616) < 0.35
    face = np.abs(np.broadcast_to(z, s.c.shape)) > np.broadcast_to(half, s.c.shape) - s.vs
    s.carve(sunk & face & _full(s, body))
    G.chip(s, _full(s, body & (y > 0.1)), 0.32, 0.26, 615, radial=False)


def sp_wall_ice(s):
    """One segment (0.6 m) of an ice spell's wall: a slab of clear blue ice, deeper blue inside and at its foot, pale at its
    faces, its top broken into crystal points. 2.4 m high, 0.4 m thick."""
    x, y, z = s.grids()
    spike = 0.25 * np.abs(np.sin((x + 0.3) / 0.6 * math.pi * 2.0 + 0.7)) + 0.08 * vnoise(x, 0 * x, z, 0.08, 621)
    body = (np.abs(x) < 0.3) & (np.abs(z) < 0.2 - 0.03 * (y / 2.4)) & (y < 2.15 + spike)
    def col(ix, iy, iz, xx, yy, zz):
        depth = np.minimum(0.3 - np.abs(xx), 0.2 - np.abs(zz)) / 0.2
        k = np.clip(depth * 1.2 + 0.25 * (yy < 0.3), 0.0, 1.0)
        c = np.asarray(ICE, np.float32)[None, :] * (1.0 - k[:, None]) + np.asarray(ICE_DEEP, np.float32)[None, :] * k[:, None]
        c = c * tint((1, 1, 1), 0.05, hash3(ix, iy, iz, 622))
        streak = hash3(ix, np.floor(yy / 0.3).astype(np.int64), iz, 623) < 0.06
        c[streak] = np.minimum(c[streak] * 1.25, 1.0)
        return pack("ice", c)
    s.put(_full(s, body), col)


def _screen_labels(sc):
    """The screen broken along its boards: each board in two at a ragged height of its own, the battens and the paint with
    the board behind them, each post with its foot, each rail in halves. (labels 1..n as gen_map_art.fracture's)"""
    solid = sc.c != 0
    x, y, z = sc.grids()
    X = np.broadcast_to(x, sc.c.shape)
    Y = np.broadcast_to(y, sc.c.shape)
    lab = np.zeros(sc.c.shape, np.int32)
    board = np.floor((X + 1.2) / SCREEN_BOARD).astype(np.int64)
    nb = int(np.ceil(2.2 / SCREEN_BOARD)) + 1
    rng = np.random.default_rng(631)
    brk = rng.uniform(0.6, 1.25, nb + 2)
    rag = (vnoise(X, Y * 0, X * 0, 0.06, 632) - 0.5) * 0.12
    upper = Y > brk[np.clip(board, 0, nb + 1)] + rag
    inner = np.abs(X) < 1.1
    rail = (Y >= 1.72) | (Y < 0.18)
    nxt = 1
    for b in range(nb + 1):
        for u in (False, True):
            m = solid & inner & ~rail & (board == b) & (upper == u)
            if m.any():
                lab[m] = nxt
                nxt += 1
    for side in (-1.0, 1.0):
        m = solid & ~inner & (X * side > 0)
        lab[m] = nxt
        nxt += 1
    for top in (True, False):
        for side in (-1.0, 1.0):
            m = solid & inner & rail & ((Y >= 1.72) == top) & (X * side >= 0) & (lab == 0)
            if m.any():
                lab[m] = nxt
                nxt += 1
    return lab, nxt - 1


MODELS = {
    # name: (lo, hi, builder, voxel size)
    "ac_column": ((-0.45, 0, -0.45), (0.45, 4.5, 0.45), ac_column, 0.05),
    "ac_low_wall": ((-1.58, 0, -0.33), (1.58, 0.95, 0.33), ac_low_wall, 0.05),
    "ac_fountain": ((-1.5, 0, -1.5), (1.5, 1.8, 1.5), ac_fountain, 0.05),
    "ac_floor": ((-10.0, -0.1, -8.0), (10.0, 0.0, 8.0), ac_floor, 0.1),
    "ac_wall_long": ((-10.6, 0, -0.6), (10.6, 4.1, 0.2), ac_wall_long, 0.1),
    "ac_wall_short": ((-8.0, 0, -0.6), (8.0, 4.1, 0.2), ac_wall_short, 0.1),
    "ac_torch": ((-0.1, -0.1, 0.0), (0.1, 0.7, 0.35), ac_torch, 0.025),
    "ac_tower": ((-2.75, 0, -2.75), (2.75, 18.5, 2.75), ac_tower, 0.25),
    "ac_hall": ((-8.25, 0, -3.5), (8.25, 10.0, 3.5), ac_hall, 0.25),
    "ac_wood_screen": ((-1.24, 0, -0.24), (1.24, 1.84, 0.24), ac_wood_screen, 0.02),
    "sp_wall_stone": ((-0.32, 0, -0.27), (0.32, 2.45, 0.27), sp_wall_stone, 0.05),
    "sp_wall_ice": ((-0.32, 0, -0.22), (0.32, 2.45, 0.22), sp_wall_ice, 0.05),
}
CHUNKS = {
    "ac_column": dict(k=16, seed=23, fresh=(0.92, 0.91, 0.88)),
    "ac_low_wall": dict(k=14, seed=25, fresh=(0.72, 0.72, 0.74)),
    "ac_wood_screen": dict(k=22, seed=27, fresh=(0.62, 0.45, 0.28), labels=_screen_labels),
    "sp_wall_stone": dict(k=8, seed=29, fresh=(0.62, 0.55, 0.46)),
    "sp_wall_ice": dict(k=8, seed=31, fresh=(0.86, 0.95, 1.0), amount=0.3),
}


def build(name):
    lo, hi, fn, vs = MODELS[name]
    sc = V.Sculpt(vs, lo, hi)
    G.PER_VOX[0] = True
    fn(sc)
    M.export(name, sc)
    if name in CHUNKS:
        spec = dict(CHUNKS[name])
        labels = spec.pop("labels", None)
        if labels is None:
            M.export_chunks(name + "_chunks", sc, **spec)
        else:
            # (Broken along its own lines, not at random: gen_map_art.fracture stood in for while the pieces are written.)
            orig = M.fracture
            M.fracture = lambda sc_, k, seed, warp=0.06: labels(sc_)
            try:
                M.export_chunks(name + "_chunks", sc, **spec)
            finally:
                M.fracture = orig


if __name__ == "__main__":
    names = sys.argv[1:] or list(MODELS)
    for nm in names:
        build(nm)
