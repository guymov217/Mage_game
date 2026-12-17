"""Masonry for the destruction system (docs/tech/destruction.md sections 4-6 and 17): block families by material, each
block a voxel model with its chunks made beforehand, and the DESTRUCTION TEST ROOM laid out as blocks with the support
links between them found from the voxels.

    python3 tools/gen_masonry_art.py            # the room: art/voxel/dr_room_blocks.json + every block model it needs
    python3 tools/gen_masonry_art.py --force    # remake every model (else a model whose .glb exists is kept)
    python3 tools/gen_masonry_art.py --json     # the layout json only (no models)

What it writes (art/voxel/):
    ms_<family>_<kind>_<LxHxD cm>_v<n>.glb (+ _chunks.glb)   a shared block model (ashlar, tiles, footings...): the room
                                                             uses each many times (drawn as one MultiMesh per model)
    dr_<name>.glb (+ _chunks.glb)                            a block of its own (a voussoir, a statue part, a spandrel...)
    dr_ward_post.glb                                         the academy ward's line stones (drawing only)
    dr_room_blocks.json                                      the room: one entry per block (model, kind, family, place,
                                                             collision, litres, rests_on, need, group, stack, hangs_from,
                                                             grounded, through, gameplay, hp_mul, element tag), the arch
                                                             groups, the riders (torches, lights), the water and the ward

Chunk node names follow scripts/game/breakable.gd's grammar (`c03_l31_g1_n1-2`): piece, litres, on the block's bottom
(g1), neighbours. Every model's origin is the middle of its block (or, for the fountain's ring pieces, the fountain's axis
at floor level, turned to its place by `yaw`). Deterministic: every draw of chance is seeded.

Support links (section 6.2): every block is drawn into one 5 cm label grid of the whole room (no two blocks may share a
cell); A rests on B where A's bottom cells lie on B's top cells over at least masonry.rest_min_frac of A's footprint (or 2
columns for a slender block). Links the voxels cannot see (a raking rail on its balusters, a corbel bonded into a wall,
a chain on a joist) are declared here. A full flood from the grounded blocks must reach every block (the validator).

Built on Wrecksmith's sculpting kit (tools/voxlib.py, tools/gen_voxel_art.py, tools/gen_map_art.py). Needs numpy, numba, scipy.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, vnoise, tint, pack  # noqa: E402
import gen_voxel_art as G  # noqa: E402
import gen_map_art as M  # noqa: E402

OUT = G.OUT
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
FAMILIES = json.load(open(os.path.join(ROOT, "data", "masonry.json")))["families"]
TUNING = json.load(open(os.path.join(ROOT, "data", "tuning.json")))

# ---- palette (sRGB): the courtyard's night stone and pale marble (tools/gen_ordan_art.py), dark library oak.
STONE = (0.50, 0.50, 0.54)
STONE_WARM = (0.53, 0.49, 0.45)
STONE_DARK = (0.38, 0.38, 0.43)
FLOOR = (0.40, 0.405, 0.44)
SLATE = (0.24, 0.25, 0.30)
MARBLE = (0.84, 0.83, 0.80)
MARBLE_SHADE = (0.74, 0.73, 0.71)
STATUE = (0.30, 0.30, 0.33)
EARTH = (0.33, 0.24, 0.16)
EARTH_DARK = (0.22, 0.16, 0.11)
ROOT_C = (0.17, 0.12, 0.08)
OAK = (0.34, 0.22, 0.13)
OAK_DARK = (0.22, 0.14, 0.08)
OAK_END = (0.46, 0.33, 0.20)
IRON = (0.12, 0.12, 0.13)
LEAD = (0.10, 0.10, 0.11)
GLASS_WARM = (0.86, 0.64, 0.36)
GLASS_PALE = (0.62, 0.70, 0.66)
FLAME = (1.0, 0.62, 0.22)
BRASS = (0.72, 0.58, 0.32)

FRESH = {"stone": (0.66, 0.64, 0.61), "marble": (0.96, 0.95, 0.92), "slate": (0.33, 0.35, 0.42), "wood": (0.66, 0.48, 0.30),
         "earth": (0.27, 0.19, 0.12), "glass": (0.9, 0.85, 0.7), "iron": (0.3, 0.3, 0.32)}
MAT = {"stone": "stone", "marble": "marble", "slate": "stone", "wood": "wood", "earth": "stone", "glass": "ice", "iron": "iron"}

GRID_LO = np.array([-10.0, -0.2, -10.5])
GRID_HI = np.array([10.0, 6.0, 8.0])
GV = 0.05                     # the label grid's cell (m)
BED = -0.2                    # the bedrock's top (floor.tile_t_m below the floor)


def tun(key):
    return TUNING[key]["value"]


def full(s, m):
    return np.broadcast_to(m, s.c.shape)


def cm(v):
    return int(round(v * 100))


# ================================================================================================ blocks

class Block:
    """One block: its family and kind, where its model's origin stands (pos, yaw), its solid (mask, in the model's frame),
    its collision, and what the graph needs. `key` names its model: blocks with the same key share one."""

    def __init__(self, family, kind, pos, half, tag, yaw=0.0, mask=None, key=None, sculpt=None, shape=None, need=None,
                 group=-1, stack=-1, hp_mul=1.0, through=False, variant=0, vs=None, k=None, aabb_local=None):
        self.family = family
        self.kind = kind
        self.pos = np.asarray(pos, np.float64)
        self.half = np.asarray(half, np.float64)        # half size of the box the mask lives in (model frame)
        self.aabb_local = aabb_local                     # (lo, hi) of the model frame's box when not centred
        self.tag = tag
        self.yaw = yaw
        self.mask = mask or (lambda x, y, z, h=self.half: (np.abs(x) < h[0]) & (np.abs(y) < h[1]) & (np.abs(z) < h[2]))
        self.sculpt = sculpt
        self.shape = shape or {"type": "box", "size": [round(2 * float(v), 4) for v in self.half], "at": [0, 0, 0]}
        fam = FAMILIES[family]
        self.need = need if need is not None else fam["need"]
        self.group = group
        self.stack = stack
        self.hp_mul = hp_mul
        self.through = through
        self.variant = variant
        self.vs = vs or fam["voxel"]
        self.k = k or fam["k"]
        self.key = key or "ms_%s_%s_%dx%dx%d_v%d" % (family, kind, cm(2 * self.half[0]), cm(2 * self.half[1]), cm(2 * self.half[2]), variant)
        self.rests_extra = []      # declared rests_on (ids)
        self.hangs = []            # declared hangs_from (ids)
        self.riders = []
        self.id = -1

    def box(self):
        if self.aabb_local is not None:
            return np.asarray(self.aabb_local[0], np.float64), np.asarray(self.aabb_local[1], np.float64)
        return -self.half, self.half

    def world_aabb(self):
        lo, hi = self.box()
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        pts = []
        for xx in (lo[0], hi[0]):
            for zz in (lo[2], hi[2]):
                pts.append((xx * c + zz * s, -xx * s + zz * c))
        pts = np.array(pts)
        return (np.array([pts[:, 0].min(), lo[1], pts[:, 1].min()]) + self.pos,
                np.array([pts[:, 0].max(), hi[1], pts[:, 1].max()]) + self.pos)

    def to_local(self, X, Y, Z):
        c, s = math.cos(self.yaw), math.sin(self.yaw)
        dx, dz = X - self.pos[0], Z - self.pos[2]
        return dx * c - dz * s, Y - self.pos[1], dx * s + dz * c


BLOCKS = []
RIDERS = []
GROUPS = {}
ELEMENTS = {}


def add(b):
    b.id = len(BLOCKS)
    BLOCKS.append(b)
    ELEMENTS.setdefault(b.tag, []).append(b.id)
    return b


def vhash(*a):
    h = 2166136261
    for v in a:
        h = ((h ^ (int(round(v * 1000)) & 0xffffffff)) * 16777619) & 0xffffffff
    return h % 10007


def box_block(family, kind, lo, hi, tag, variants=3, **kw):
    """An axis-aligned box block from world corners. A block longer along z than along x is the along-x model turned
    a quarter (shared models are made along x)."""
    lo = np.asarray(lo, np.float64)
    hi = np.asarray(hi, np.float64)
    size = hi - lo
    centre = (lo + hi) * 0.5
    yaw = 0.0
    half = size * 0.5
    if size[2] > size[0] + 1e-6 and kw.get("key") is None and family not in ("tile", "slab", "board_panel", "pier", "base", "capital", "plinth", "footing_sq"):
        yaw = math.pi / 2
        half = np.array([size[2], size[1], size[0]]) * 0.5
    var = vhash(*centre) % variants if variants > 1 else 0
    return add(Block(family, kind, centre, half, tag, yaw=yaw, variant=var, **kw))


# ================================================================================================ sculpting

def _edges(solid):
    """Per solid cell: how many axes it touches air on (0-3)."""
    p = np.pad(solid, 1)
    n = np.zeros(solid.shape, np.int8)
    for ax in range(3):
        a = np.moveaxis(p, ax, 0)
        lo = ~a[:-2] if True else None
        hi = ~a[2:]
        open_ax = np.moveaxis(lo | hi, 0, ax)
        sl = [slice(1, -1)] * 3
        sl[ax] = slice(None)
        n += open_ax[tuple(sl)].astype(np.int8)
    return n


def dressed(s, solid, base, mat, seed, var=0.07, chamfer=0.55, pits=0.012, edge_dark=0.86, tool=0.0):
    """Dressed stone (or marble): the block's own shade, a weathering blotch (in a few steps, so flat runs of one colour
    merge into big quads: the voxel shader adds the per-voxel grain), darker arrises, worn (chamfered) edges, all corners
    knocked off, a few pits in the faces."""
    def col(ix, iy, iz, x, y, z):
        c = tint(base, var, np.full(len(ix), (seed % 97) / 97.0))
        c = c * tint((1, 1, 1), 0.06, np.round(vnoise(x, y, z, 0.35, seed + 3) * 3) / 3)
        if tool > 0:
            c = c * tint((1, 1, 1), tool, hash3(ix, iy, iz, seed + 7))
        return pack(mat, c)
    s.put(solid, col)
    e = _edges(solid)
    h = hash3(*np.indices(s.c.shape), seed + 11)
    s.carve(solid & (e >= 3))
    s.carve(solid & (e == 2) & (h < chamfer))
    surf = (s.c != 0) & (_edges(s.c != 0) >= 1)
    s.carve(surf & (h > 1.0 - pits))
    edge = (s.c != 0) & (_edges(s.c != 0) >= 2)
    _shade(s, edge, edge_dark)


def _shade(s, m, k):
    idx = np.nonzero(m)
    v = s.c[idx]
    mid = (v >> 24).astype(np.uint32)
    rgb = np.stack([(v >> 16) & 255, (v >> 8) & 255, v & 255], -1).astype(np.float32) * k
    b = np.round(np.clip(rgb, 0, 255)).astype(np.uint32)
    s.c[idx] = (mid << 24) | (b[:, 0] << 16) | (b[:, 1] << 8) | b[:, 2]


def sc_dressed(base, mat=None, **kw):
    def f(s, b):
        x, y, z = s.grids()
        solid = full(s, b.mask(x, y, z)).copy()
        dressed(s, solid, base, mat or MAT[b.kind], 1000 + b.variant * 37 + vhash(*b.half), **kw)
    return f


def sc_tile(base):
    def f(s, b):
        x, y, z = s.grids()
        solid = full(s, b.mask(x, y, z)).copy()
        seed = 2000 + b.variant * 41 + vhash(*b.half)
        dressed(s, solid, base, MAT[b.kind], seed, var=0.09, chamfer=0.7, pits=0.02, edge_dark=0.8)
        # Worn: the top a touch lighter in the middle where feet went.
        top = (s.c != 0) & full(s, y > b.half[1] - s.vs)
        mid = top & full(s, (np.abs(x) < b.half[0] * 0.6) & (np.abs(z) < b.half[2] * 0.6))
        _shade(s, mid, 1.06)
        if b.kind == "marble":
            # A thin dark vein across the marble.
            vein = top & full(s, np.abs((x * 0.8 + z * 0.6) - 0.15 * np.sin(z * 9 + b.variant) - 0.1 * b.variant) < 0.02)
            _shade(s, vein, 0.72)
    return f


def sc_earth(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    seed = 3000 + vhash(*b.pos)

    def col(ix, iy, iz, xx, yy, zz):
        c = tint(EARTH, 0.12, vnoise(xx, yy, zz, 0.3, seed)) * tint((1, 1, 1), 0.1, hash3(ix, iy, iz, seed + 1))
        stone = hash3(ix, iy, iz, seed + 2) < 0.05
        c[stone] = np.array(STONE_WARM) * (0.8 + 0.3 * hash3(ix[stone], iy[stone], iz[stone], seed + 3))[:, None]
        return pack("stone", c)
    s.put(solid, col)
    # Roots: dark threads wandering down.
    r = np.abs(vnoise(x * 0 + np.floor(x / 0.3), y * 0.3, z, 0.15, seed + 4) - 0.5) < 0.025
    s.recolor(solid & full(s, r), pack("stone", ROOT_C))
    e = _edges(solid)
    h = hash3(*np.indices(s.c.shape), seed + 5)
    s.carve(solid & (e >= 1) & (h < 0.25))
    s.carve(solid & (e >= 2) & (h < 0.6))


def sc_wood_planks(along, width, gap=True, ends_dark=True):
    """Boards along axis `along` (0 x, 2 z), `width` m each, a dark gap between them, the grain in lanes, the end grain
    a lighter, warmer band (the through-layer's marker: it reads as cut wood from below and at a break)."""
    def f(s, b):
        x, y, z = s.grids()
        solid = full(s, b.mask(x, y, z)).copy()
        seed = 4000 + vhash(*b.half) + b.variant
        X = np.broadcast_to(x, s.c.shape)
        Y = np.broadcast_to(y, s.c.shape)
        Z = np.broadcast_to(z, s.c.shape)
        across = Z if along == 0 else X
        lane = np.floor((across + 10.0) / width)

        def col(ix, iy, iz, xx, yy, zz):
            acr = zz if along == 0 else xx
            ln = np.floor((acr + 10.0) / width).astype(np.int64)
            alo = xx if along == 0 else zz
            c = tint(OAK, 0.14, hash3(ln, ln * 0, ln * 0, seed)) * tint((1, 1, 1), 0.08, hash3(ln, np.floor(alo / 0.12).astype(np.int64), iy, seed + 1))
            grain = np.abs(np.sin(acr * 90.0 + 3.0 * np.sin(alo * 4.0 + ln))) < 0.18
            c[grain] *= 0.85
            return pack("wood", c)
        s.put(solid, col)
        if gap:
            edge = np.abs(across + 10.0 - (lane + 1) * width) < s.vs * 0.6
            s.carve(solid & edge & (np.abs(Y) > -1))
        if ends_dark:
            alo = X if along == 0 else Z
            hl = b.half[0] if along == 0 else b.half[2]
            end = (s.c != 0) & (np.abs(alo) > hl - s.vs * 1.01)
            s.recolor(end, pack("wood", OAK_END))
    return f


def sc_joist(s, b):
    sc_wood_planks(0, 0.2, gap=False)(s, b)
    x, y, z = s.grids()
    e = _edges(s.c != 0)
    s.carve((s.c != 0) & (e >= 2) & (hash3(*np.indices(s.c.shape), 4101) < 0.7))


def sc_drum(s, b):
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    ang = np.arctan2(x, z)
    r = b.half[0]
    solid = full(s, (d < r) & (np.abs(y) < b.half[1])).copy()
    s.put(solid, G.plain("marble", MARBLE, 0.03, 0.04, seed=5000 + b.variant))
    flute = np.abs(np.mod(ang * 16 / (2 * math.pi), 1.0) - 0.5) < 0.2
    s.carve(full(s, flute & (d > r - 0.04) & (np.abs(y) < b.half[1] - 0.03)))
    band = full(s, np.abs(y) > b.half[1] - s.vs * 1.01) & (s.c != 0)
    _shade(s, band, 0.9)


def sc_capital(s, b):
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    sq = np.maximum(np.abs(x), np.abs(z))
    h = b.half[1]
    aba = (sq < b.half[0]) & (y > h - 0.1)
    ech = (d < 0.25 + (y + h) / (2 * h - 0.1) * 0.12) & (y <= h - 0.1)
    neck = (d < 0.27) & (y < -h + 0.05)
    s.put(full(s, aba), G.plain("marble", MARBLE_SHADE, 0.03, 0.04, seed=5101))
    s.put(full(s, ech | neck), G.plain("marble", MARBLE, 0.03, 0.04, seed=5102))
    s.carve((s.c != 0) & (_edges(s.c != 0) >= 3))


def sc_base(s, b):
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    sq = np.maximum(np.abs(x), np.abs(z))
    h = b.half[1]
    plinth = (sq < b.half[0]) & (y < -h + 0.3)
    torus = (d < 0.34 - 0.06 * np.abs((y - (-h + 0.36)) / 0.06)) & (y >= -h + 0.3) & (y < -h + 0.42)
    fillet = (d < 0.27) & (y >= -h + 0.42)
    s.put(full(s, plinth), G.plain("marble", MARBLE_SHADE, 0.03, 0.04, seed=5201))
    s.put(full(s, torus | fillet), G.plain("marble", MARBLE, 0.03, 0.04, seed=5202))
    s.carve((s.c != 0) & (_edges(s.c != 0) >= 3))


def sc_lintel(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    dressed(s, solid, MARBLE if b.kind == "marble" else STONE_WARM, MAT[b.kind], 5300, var=0.03, chamfer=0.3, pits=0.005)
    # Two fasciae on the faces (a step back of one cell) and a dark line between them.
    face = full(s, np.abs(z) > b.half[2] - s.vs * 1.01) & (s.c != 0)
    low = face & full(s, y < -b.half[1] + 0.2) & full(s, np.abs(x) < b.half[0] - 0.05)
    s.carve(low)
    line = full(s, np.abs(y - (-b.half[1] + 0.32)) < s.vs * 0.6) & full(s, np.abs(z) > b.half[2] - 2.01 * s.vs) & (s.c != 0)
    _shade(s, line, 0.75)


def sc_frieze(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    dressed(s, solid, MARBLE, "marble", 5400, var=0.03, chamfer=0.35, pits=0.004)
    # A running key pattern (an original stepped meander) sunk one cell into both faces.
    u = np.mod(x + 10.0, 0.2) / 0.2
    v = (y + b.half[1]) / (2 * b.half[1])
    key = ((u < 0.25) & (v > 0.25) & (v < 0.8)) | ((v > 0.65) & (v < 0.8) & (u < 0.75)) | ((u > 0.5) & (u < 0.75) & (v > 0.4) & (v < 0.8)) | ((v > 0.25) & (v < 0.38))
    sunk = full(s, key & (np.abs(z) > b.half[2] - s.vs * 1.01) & (np.abs(x) < b.half[0] - 0.04) & (v > 0.2) & (v < 0.85)) & (s.c != 0)
    s.carve(sunk)


def sc_baluster(s, b):
    x, y, z = s.grids()
    h = b.half[1]
    t = (y + h) / (2 * h)
    r = 0.045 + 0.025 * np.sin(np.clip((t - 0.15) / 0.7, 0, 1) * math.pi) ** 1.5
    d = np.sqrt(x * x + z * z)
    body = (d < r) & (t > 0.08) & (t < 0.92)
    caps = (np.maximum(np.abs(x), np.abs(z)) < b.half[0]) & ((t <= 0.08) | (t >= 0.92))
    s.put(full(s, body | caps), G.plain("stone", STONE_WARM, 0.04, 0.04, seed=5500 + b.id))


def sc_rail(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    dressed(s, solid, STONE_WARM, "stone", 5600 + b.id, var=0.03, chamfer=0.8, pits=0.0)


def sc_voussoir(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    dressed(s, solid, STONE_DARK if b.family == "voussoir" else STONE, "stone", 5700 + b.id, var=0.05, chamfer=0.5)
    if b.family == "keystone":
        # The academy's mark: an eight-armed star cut one cell deep into both faces.
        cy = 0.05
        rr = np.sqrt(x * x + (y - cy) ** 2)
        a = np.arctan2(y - cy, x)
        arm = (np.abs(np.mod(a * 8 / (2 * math.pi), 1.0) - 0.5) > 0.38) & (rr < 0.13)
        ring = np.abs(rr - 0.15) < 0.018
        cut = full(s, (arm | ring) & (np.abs(z) > b.half[2] - s.vs * 1.01)) & (s.c != 0)
        s.carve(cut)


def sc_statue(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()

    def col(ix, iy, iz, xx, yy, zz):
        c = tint(STATUE, 0.05, hash3(ix, iy, iz, 5801)) * tint((1, 1, 1), 0.08, vnoise(xx, yy, zz, 0.3, 5802))
        return pack("stone", c)
    s.put(solid, col)
    # Folds: lighter ridges down the robe.
    yy = np.broadcast_to(y, s.c.shape) + b.pos[1] - STATUE_Y0
    ang = np.broadcast_to(np.arctan2(x, z), s.c.shape)
    ridge = (np.abs(np.mod(ang * 7 / math.pi, 1.0) - 0.5) < 0.12) & (yy < 1.1)
    _shade(s, (s.c != 0) & ridge, 1.18)
    book = (s.c != 0) & full(s, BOOK(x, y + b.pos[1] - STATUE_Y0, z))
    s.recolor(book, pack("stone", (0.24, 0.22, 0.24)))


def sc_basin(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    dressed(s, solid, STONE_WARM, "stone", 5900 + b.variant, var=0.04, chamfer=0.4, pits=0.01)
    d = np.sqrt(x * x + z * z)
    rim = (s.c != 0) & full(s, (y > 0.37))
    _shade(s, rim, 1.08)
    wet = (s.c != 0) & full(s, (d < 0.84) & (y < 0.36))
    _shade(s, wet, 0.7)


def sc_bowl(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    s.put(solid, G.plain("marble", MARBLE, 0.03, 0.04, seed=6000))
    d = np.sqrt(x * x + z * z)
    _shade(s, (s.c != 0) & full(s, d < 0.5), 0.8)


def sc_pane(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    u = (x + y) / 0.14
    v = (x - y) / 0.14
    lead = (np.abs(np.mod(u, 1.0) - 0.5) > 0.42) | (np.abs(np.mod(v, 1.0) - 0.5) > 0.42)
    frame = (np.abs(x) > b.half[0] - 0.03) | (np.abs(y) > b.half[1] - 0.03)
    warm = (np.mod(np.floor(u) + np.floor(v), 2) == 0)

    def col(ix, iy, iz, xx, yy, zz):
        uu = np.floor((xx + yy) / 0.14)
        vv = np.floor((xx - yy) / 0.14)
        w = np.mod(uu + vv, 2) == 0
        c = np.where(w[:, None], np.array(GLASS_WARM)[None, :], np.array(GLASS_PALE)[None, :]) * tint((1, 1, 1), 0.08, hash3(uu.astype(np.int64), vv.astype(np.int64), 0, 6101))
        return pack("ice", c)
    s.put(solid, col)
    s.recolor(full(s, lead | frame) & solid, pack("iron", LEAD))


def sc_door(s, b):
    sc_wood_planks(2, 0.2, gap=False, ends_dark=False)(s, b) if False else None
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    plank = np.floor((x + 10.0) / 0.2)

    def col(ix, iy, iz, xx, yy, zz):
        pl = np.floor((xx + 10.0) / 0.2).astype(np.int64)
        c = tint(OAK_DARK, 0.15, hash3(pl, pl * 0, pl * 0, 6201))
        return pack("wood", c)
    s.put(solid, col)
    gap = full(s, np.abs(np.mod(x + 10.0, 0.2)) < s.vs * 0.9) & solid
    _shade(s, gap, 0.6)
    strap = full(s, ((np.abs(y - 0.6) < 0.04) | (np.abs(y + 0.6) < 0.04)) & (np.abs(z) > b.half[2] - s.vs * 1.01)) & solid
    s.recolor(strap, pack("iron", IRON))
    ring = full(s, (np.abs(np.sqrt((x - 0.3) ** 2 + y * y) - 0.06) < 0.015) & (z > b.half[2] - s.vs * 1.01)) & solid
    s.recolor(ring, pack("iron", BRASS))


def sc_iron(s, b):
    x, y, z = s.grids()
    solid = full(s, b.mask(x, y, z)).copy()
    s.put(solid, G.plain("iron", IRON, 0.05, 0.05, seed=6300))


def sc_lantern(s, b):
    x, y, z = s.grids()
    h = b.half
    sq = np.maximum(np.abs(x), np.abs(z))
    posts = (np.abs(np.abs(x) - (h[0] - 0.02)) < 0.02) & (np.abs(np.abs(z) - (h[2] - 0.02)) < 0.02) & (np.abs(y) < h[1] - 0.06)
    cap = (sq < h[0] - (y - (h[1] - 0.08)) * 1.2) & (y > h[1] - 0.08) & (y < h[1])
    floor_ = (sq < h[0]) & (y < -h[1] + 0.03)
    glass = (sq < h[0] - 0.03) & (sq > h[0] - 0.05) & (np.abs(y) < h[1] - 0.08)
    candle = (np.sqrt(x * x + z * z) < 0.03) & (y > -h[1] + 0.03) & (y < -h[1] + 0.12)
    flame = (np.sqrt(x * x + z * z) < 0.025 - (y - (-h[1] + 0.12)) * 0.15) & (y >= -h[1] + 0.12) & (y < -h[1] + 0.2)
    s.put(full(s, posts | cap | floor_), pack("iron", IRON))
    s.put(full(s, glass), pack("ice", GLASS_WARM))
    s.put(full(s, candle), pack("plaster", (0.92, 0.88, 0.78)))
    s.put(full(s, flame), pack("ember", FLAME))


def sc_bench(s, b):
    x, y, z = s.grids()
    h = b.half
    seat = (np.abs(x) < h[0]) & (y > h[1] - 0.07) & (np.abs(z) < h[2])
    legs = (np.abs(np.abs(x) - (h[0] - 0.15)) < 0.04) & (y <= h[1] - 0.07) & (np.abs(z) < h[2] - 0.05)
    stretch = (np.abs(x) < h[0] - 0.15) & (np.abs(y + 0.05) < 0.03) & (np.abs(z) < 0.03)
    sc_wood_planks(0, 0.12, gap=True)(s, b) if False else None

    def col(ix, iy, iz, xx, yy, zz):
        return pack("wood", tint(OAK, 0.08, hash3(ix, iy * 0, iz, 6401)))
    s.put(full(s, seat | legs | stretch), col)


def sc_corbel(s, b):
    x, y, z = s.grids()
    h = b.half
    # Projecting along +x: the underside curves up toward the outer end (an ogee cut in profile).
    t = (x + h[0]) / (2 * h[0])
    under = y < -h[1] + (2 * h[1]) * 0.75 * t ** 2
    solid = full(s, (np.abs(x) < h[0]) & (np.abs(y) < h[1]) & (np.abs(z) < h[2]) & ~under).copy()
    dressed(s, solid, STONE_WARM, "stone", 6500, var=0.03, chamfer=0.5, pits=0.0)


def sc_ward_post(s, b):
    x, y, z = s.grids()
    post = (np.abs(x) < 0.09) & (np.abs(z) < 0.09) & (y < 0.5)
    cap = (np.abs(x) < 0.12) & (np.abs(z) < 0.12) & (y >= 0.5) & (y < 0.58)
    s.put(full(s, post | cap), G.plain("stone", STONE_DARK, 0.04, 0.05, seed=6600))
    groove = full(s, (np.abs(y - 0.3) < 0.02) | ((np.abs(x) < 0.015) & (y > 0.12) & (y < 0.45))) & (s.c != 0) & full(s, (np.abs(x) > 0.07) | (np.abs(z) > 0.07))
    s.recolor(groove, pack("bronze", BRASS))


def sc_chain(s, b):
    """Links of iron, turned alternately (a 2-cell bar with a hole every third layer)."""
    x, y, z = s.grids()
    layer = np.floor((y + 10.0) / s.vs).astype(np.int64)
    turn = np.mod(np.floor((y + 10.0) / (3 * s.vs)), 2) == 0
    bar = np.where(turn, (np.abs(x) < b.half[0]) & (np.abs(z) < s.vs * 0.6), (np.abs(z) < b.half[2]) & (np.abs(x) < s.vs * 0.6))
    hole = (np.mod(layer, 3) == 1) & (np.abs(x) < s.vs * 0.6) & (np.abs(z) < s.vs * 0.6)
    s.put(full(s, bar & ~hole & (np.abs(y) < b.half[1])), pack("iron", IRON))


SCULPT = {
    "ashlar": sc_dressed(STONE), "ashlar_big": sc_dressed(STONE_DARK, var=0.06), "footing": sc_dressed(STONE_DARK),
    "fill": sc_dressed(STONE_DARK), "sill": sc_dressed(STONE_WARM), "lintel": sc_lintel, "spandrel": sc_dressed(STONE),
    "voussoir": sc_voussoir, "keystone": sc_voussoir, "base": sc_base, "drum": sc_drum, "capital": sc_capital,
    "frieze": sc_frieze, "step": sc_dressed(STONE_WARM, chamfer=0.4), "slab": sc_dressed(STONE_DARK, chamfer=0.3),
    "pier": sc_dressed(STONE_DARK), "baluster": sc_baluster, "rail": sc_rail, "newel": sc_dressed(STONE_WARM),
    "plinth": sc_dressed(STONE_WARM, chamfer=0.4), "statue_part": sc_statue, "basin_seg": sc_basin, "bowl": sc_bowl,
    "tile": None, "board_panel": sc_wood_planks(2, 0.13), "joist": sc_joist, "corbel": sc_corbel, "pane": sc_pane,
    "door": sc_door, "chain": sc_chain, "lantern": sc_lantern, "bench": sc_bench, "earth": sc_earth,
}


def sculpt_of(b):
    if b.sculpt is not None:
        return b.sculpt
    if b.family == "tile":
        return sc_tile({"stone": FLOOR, "marble": MARBLE, "slate": SLATE}[b.kind])
    if b.family == "ashlar" and b.kind == "slate":
        return sc_dressed(SLATE)
    if b.family == "base" and b.kind == "stone":
        return sc_dressed(STONE_WARM)
    return SCULPT[b.family]


# ================================================================================================ the room's layout

def course_lengths(total, lens, rng, first_half, u_start=0.0, avoid=()):
    """Block lengths filling `total` m exactly in steps of 0.25: random lengths from `lens`, never leaving a remainder
    under the smallest; a course starting with a half-length block when `first_half` (running bond). A length whose
    end would fall on a head joint of the course below (`avoid`, absolute positions from `u_start`) is taken only when
    no other fits: the joints break over the blocks below."""
    out = []
    rem = round(total * 4) / 4
    u = u_start
    if first_half and rem >= 0.5 + min(lens):
        out.append(0.5)
        rem -= 0.5
        u += 0.5

    def on_joint(x):
        return any(abs(x - a) < 0.2 for a in avoid)

    while rem > 1e-6:
        if rem <= max(lens) + 1e-6 and min(abs(rem - L) for L in lens) < 1e-6:
            out.append(rem)
            break
        ok = [L for L in lens if L < rem - 1e-6 and (rem - L) >= min(lens) - 1e-6]
        if not ok:
            out.append(rem)
            break
        good = [L for L in ok if not on_joint(u + L)]
        pick = good if good else ok
        L = pick[int(rng.integers(0, len(pick)))]
        out.append(L)
        u += L
        rem = round((rem - L) * 4) / 4
    return out


def wall(tag, axis, u0, u1, v0, v1, height, kind="stone", openings=(), seed=1, big=False, footing=True, top_h=None):
    """A wall along `axis` ('x' or 'z') from u0 to u1, its thickness v0..v1 (the other horizontal axis), from the
    bedrock (a footing course 0.2 m) to `height` above the floor, in running bond. Openings: dicts with kind 'window',
    'door' or 'arch', u0, u1, y0, y1 (an arch's y1 is its springing; radius = half its width). A window and a door get
    a lintel over them (and a window a sill under it); an arch gets 9 voussoirs (the middle one the keystone) in one
    group springing from the jambs, and the courses over it are cut around its ring (spandrels)."""
    rng = np.random.default_rng(seed)
    fam = "ashlar_big" if big else "ashlar"
    course_h = 1.0 if big else 0.5
    lens = [1.0] if big else [0.5, 0.75, 1.0]
    out = {"blocks": [], "lintels": [], "arch": None}

    def put(u_lo, u_hi, y_lo, y_hi, family, mask=None, key=None, sculpt=None, shape=None, need=None, k=None):
        if axis == "x":
            lo, hi = (u_lo, y_lo, v0), (u_hi, y_hi, v1)
        else:
            lo, hi = (v0, y_lo, u_lo), (v1, y_hi, u_hi)
        if mask is None:
            b = box_block(family, kind, lo, hi, tag)
        else:
            centre = (np.asarray(lo) + np.asarray(hi)) * 0.5
            half = (np.asarray(hi) - np.asarray(lo)) * 0.5
            yaw = 0.0
            if axis == "z":
                yaw = math.pi / 2
                half = np.array([half[2], half[1], half[0]])
            b = add(Block(family, kind, centre, half, tag, yaw=yaw, mask=mask, key=key, sculpt=sculpt, shape=shape, need=need, k=k))
        out["blocks"].append(b.id)
        return b

    if footing:
        u = u0
        for L in course_lengths(u1 - u0, [1.0, 0.75, 0.5], np.random.default_rng(seed + 1), False):
            put(u, u + L, BED, 0.0, "footing")
            u += L
    arch = None
    for o in openings:
        if o["kind"] == "arch":
            r = (o["u1"] - o["u0"]) * 0.5
            arch = dict(o, uc=(o["u0"] + o["u1"]) * 0.5, r=r, ro=r + 0.5)
    y = 0.0
    row = 0
    prev_joints = []
    while y < height - 1e-6:
        h = min(course_h, height - y)
        # The spans of this course free of openings (and of the arch's ring): solid segments.
        cuts = []
        for o in openings:
            if o["kind"] == "arch":
                if y < o["y1"] - 1e-6:
                    cuts.append((o["u0"], o["u1"]))
            elif y >= o["y0"] - 1e-6 and y < o["y1"] - 1e-6:
                cuts.append((o["u0"], o["u1"]))
        # Lintels (over windows and doors) and sills (under windows) take their place in the course.
        specials = []
        for o in openings:
            if o["kind"] in ("window", "door") and abs(y - o["y1"]) < 1e-6:
                specials.append((o["u0"] - 0.25, o["u1"] + 0.25, "lintel"))
            if o["kind"] == "window" and abs(y + h - o["y0"]) < 1e-6:
                specials.append((o["u0"], o["u1"], "sill"))
        if arch is not None and y + h > arch["y1"] + 1e-6 and y < arch["y1"] + arch["ro"] - 1e-6:
            specials.append((max(u0, math.floor((arch["uc"] - arch["ro"]) * 4 + 1e-6) / 4), min(u1, math.ceil((arch["uc"] + arch["ro"]) * 4 - 1e-6) / 4), "spandrel"))
        segs = [(u0, u1)]
        for a, b_ in cuts + [(s0, s1) for s0, s1, _ in specials]:
            nxt = []
            for s0, s1 in segs:
                if b_ <= s0 + 1e-6 or a >= s1 - 1e-6:
                    nxt.append((s0, s1))
                    continue
                if a > s0 + 1e-6:
                    nxt.append((s0, a))
                if b_ < s1 - 1e-6:
                    nxt.append((b_, s1))
            segs = nxt
        joints = []
        for s0, s1 in segs:
            u = s0
            ls = course_lengths(s1 - s0, lens, rng, row % 2 == 1 and s0 == u0, s0, prev_joints)
            for L in ls:
                fam_here = fam
                put(u, u + L, y, y + h, fam_here)
                u += L
                joints.append(u)
        prev_joints = joints
        for s0, s1, what in specials:
            if what == "lintel":
                b = put(s0, s1, y, y + h, "lintel", need="ends")
                out["lintels"].append(b.id)
            elif what == "sill":
                put(s0, s1, y, y + h, "sill")
            else:
                # Spandrels: the course over the arch cut around its ring (the box minus the extrados' disc), in pieces of
                # 0.5-0.75 m, each a model of its own. (Model x runs along the wall; a z wall's model is turned a quarter,
                # so its +x is the world's -z: sg.)
                ac = arch
                sg = 1.0 if axis == "x" else -1.0
                u = s0
                for L in course_lengths(s1 - s0, [0.5, 0.75], rng, False):
                    a, b_ = u, u + L
                    u += L
                    cu = (a + b_) * 0.5
                    cy = y + h * 0.5
                    hu, hy = (b_ - a) * 0.5, h * 0.5
                    ro = ac["ro"]
                    ax_ = sg * (ac["uc"] - cu)
                    ay_ = ac["y1"] - cy

                    def m(xx, yy, zz, hu=hu, hy=hy, ax_=ax_, ay_=ay_, ro=ro):
                        return (np.abs(xx) < hu) & (np.abs(yy) < hy) & (np.abs(zz) < 0.25) & ((xx - ax_) ** 2 + (yy - ay_) ** 2 >= ro * ro)
                    gx, gy = np.meshgrid(np.linspace(-hu, hu, 24), np.linspace(-hy, hy, 24), indexing="ij")
                    if float(m(gx, gy, gx * 0).mean()) < 0.12:
                        continue   # (nothing of the box outside the ring worth a block)
                    # Its collision: the convex hull of its voxels (it bulges a few cm into the ring, which never meets it
                    # while both stand: static bodies do not touch).
                    shape = {"type": "convex"}
                    put(a, b_, y, y + h, "spandrel", mask=m, key="dr_%s_sp%d" % (tag, len(BLOCKS)), shape=shape)
        y += h
        row += 1
    if arch is not None:
        gid = len(GROUPS)
        members = []
        n = 9
        for i in range(n):
            a0 = math.pi - i * math.pi / n
            a1 = math.pi - (i + 1) * math.pi / n
            am = (a0 + a1) * 0.5
            rm = (arch["r"] + arch["ro"]) * 0.5
            cu = arch["uc"] + rm * math.cos(am)
            cy = arch["y1"] + rm * math.sin(am)
            fam = "keystone" if i == n // 2 else "voussoir"
            # The wedge in the model's frame (x along the wall from the block's middle).
            r_in, r_out = arch["r"], arch["ro"]
            lo_a, hi_a = min(a0, a1), max(a0, a1)
            sg = 1.0 if axis == "x" else -1.0
            ox, oy = cu - arch["uc"], cy - arch["y1"]

            def m(xx, yy, zz, ox=ox, oy=oy, r_in=r_in, r_out=r_out, lo_a=lo_a, hi_a=hi_a, sg=sg):
                rx = sg * xx + ox
                ry = yy + oy
                rr = np.sqrt(rx * rx + ry * ry)
                ang = np.arctan2(ry, rx)
                return (rr >= r_in) & (rr < r_out) & (ang >= lo_a - 1e-9) & (ang < hi_a) & (np.abs(zz) < 0.25)
            half = np.array([0.45, 0.45, 0.25])
            if axis == "x":
                pos = (cu, cy, (v0 + v1) * 0.5)
                yaw = 0.0
            else:
                pos = ((v0 + v1) * 0.5, cy, cu)
                yaw = math.pi / 2
            b = add(Block(fam, kind, pos, half, tag, yaw=yaw, mask=m, key="dr_%s_v%d" % (tag, i), shape={"type": "convex"}, group=gid))
            out["blocks"].append(b.id)
            members.append(b.id)
        GROUPS[gid] = {"members": members, "tag": tag + "_arch"}
        ELEMENTS[tag + "_arch"] = members
        out["arch"] = gid
    return out


STATUE_Y0 = 0.75


def BOOK(x, y, z):
    return (np.abs(x) < 0.12) & (np.abs(y - 1.22) < 0.14) & (z > 0.13) & (z < 0.2)


def statue_mask(x, y, z):
    """A robed scholar holding a closed book before him, bareheaded, short-haired: y from 0 (his feet) to 1.9."""
    t = np.clip(y / 1.0, 0, 1)
    rx = 0.3 - 0.1 * t
    rz = 0.24 - 0.08 * t
    robe = ((x / rx) ** 2 + (z / rz) ** 2 < 1.0) & (y >= 0) & (y < 1.0)
    t2 = np.clip((y - 1.0) / 0.45, 0, 1)
    tx = 0.2 + 0.05 * t2
    tz = 0.15
    torso = ((x / tx) ** 2 + (z / tz) ** 2 < 1.0) & (y >= 1.0) & (y < 1.45)
    shoulders = ((x / 0.25) ** 2 + ((y - 1.45) / 0.08) ** 2 + (z / 0.15) ** 2 < 1.0)
    neck = (x * x + z * z < 0.055 ** 2) & (y >= 1.45) & (y < 1.62)
    head = (x / 0.1) ** 2 + ((y - 1.72) / 0.13) ** 2 + ((z - 0.01) / 0.115) ** 2 < 1.0
    nose = (np.abs(x) < 0.015) & (np.abs(y - 1.71) < 0.03) & (z > 0.1) & (z < 0.135)
    # Sleeves: wide, from the shoulders down and forward to the book.
    arms = np.zeros_like(robe)
    for sg in (-1.0, 1.0):
        a = np.array([0.22 * sg, 1.42, 0.0])
        bb = np.array([0.13 * sg, 1.18, 0.15])
        p = np.stack(np.broadcast_arrays(x, y, z), -1)
        ab = bb - a
        tt = np.clip(((p - a) @ ab) / (ab @ ab), 0, 1)
        d = np.linalg.norm(p - (a + tt[..., None] * ab), axis=-1)
        arms |= d < 0.07 + 0.03 * tt
    book = BOOK(x, y, z)
    return robe | torso | shoulders | neck | head | nose | arms | book


def build_room():
    S = 7  # seeds
    # ---- the outer walls (0.5 m thick ashlar on footings), then what is behind each.
    north = wall("north_wall", "x", -7.5, 7.5, -5.5, -5.0, 4.0, openings=[
        {"kind": "window", "u0": -1.5, "u1": -0.5, "y0": 1.0, "y1": 2.0},
        {"kind": "door", "u0": 2.5, "u1": 3.5, "y0": 0.0, "y1": 2.0}], seed=11)
    south = wall("south_wall", "x", -7.5, 7.5, 5.0, 5.5, 3.5, seed=13)
    west = wall("west_wall", "z", -5.0, 5.0, -7.5, -7.0, 3.5, seed=17)
    east = wall("east_wall", "z", -5.0, 5.0, 7.0, 7.5, 3.5, seed=19)
    # ---- the corridor behind the north wall: a back wall of big ashlar, a cross wall at x = 0, ceiling slabs.
    back = wall("corridor", "x", -7.5, 7.5, -8.5, -8.0, 4.0, big=True, seed=23)
    cross = wall("corridor", "z", -8.0, -5.5, -0.25, 0.25, 4.0, seed=29)
    for i in range(15):
        x0 = -7.5 + i
        box_block("slab", "stone", (x0, 4.0, -8.5), (x0 + 1.0, 4.2, -5.0), "corridor_ceiling", variants=1, need="ends")
    # ---- earth banks to the ward line (the west and east ones also close the corridor's ends).
    for (x0, x1, z0, z1) in [(-9.0, -7.5, -8.5, 5.5), (7.5, 9.0, -8.5, 5.5), (-9.0, 9.0, 5.5, 7.0), (-9.0, 9.0, -9.5, -8.5)]:
        for yc in range(3):
            y0 = BED + yc * 1.0
            if (x1 - x0) < (z1 - z0):
                for zi in range(int(round(z1 - z0))):
                    for xs in np.arange(x0, x1 - 1e-6, 0.75):
                        box_block("earth", "earth", (xs, y0, z0 + zi), (xs + 0.75, y0 + 1.0, z0 + zi + 1.0), "earth", variants=1)
            else:
                dz = 0.75 if (z1 - z0) > 1.2 else 1.0
                for xi in range(int(round(x1 - x0))):
                    for zs in np.arange(z0, z1 - 1e-6, dz):
                        box_block("earth", "earth", (x0 + xi, y0, zs), (x0 + xi + 1.0, y0 + 1.0, zs + dz), "earth", variants=1)
    # ---- the load-bearing wall L: a window with a stone lintel and an arch, the gallery's joists on corbels.
    wl = wall("wall_L", "z", -5.0, 1.0, -3.75, -3.25, 3.5, openings=[
        {"kind": "window", "u0": -3.25, "u1": -2.25, "y0": 1.0, "y1": 2.0},
        {"kind": "arch", "u0": -1.25, "u1": 0.25, "y0": 0.0, "y1": 2.0}], seed=31)
    # ---- two marble columns and a lintel with a frieze.
    cols = {}
    for name, cx in (("C1", 0.0), ("C2", 2.5)):
        sid = len(STACKS)
        STACKS.append(name)
        ids = []
        b = add(Block("base", "marble", (cx, 0.05, -3.0), (0.5, 0.25, 0.5), name, key="ms_base_marble_100x50x100_v0", shape={"type": "convex"}, stack=sid))
        ids.append(b.id)
        for i in range(4):
            y0 = 0.3 + i * 0.6
            b = add(Block("drum", "marble", (cx, y0 + 0.3, -3.0), (0.25, 0.3, 0.25), name, key="ms_drum_marble_50x60x50_v%d" % (i % 2), variant=i % 2,
                          mask=lambda x, y, z: (x * x + z * z < 0.25 ** 2) & (np.abs(y) < 0.3), shape={"type": "cyl", "r": 0.25, "h": 0.6},
                          stack=sid, hp_mul=tun("masonry.drum_hp_mul")))
            ids.append(b.id)
        b = add(Block("capital", "marble", (cx, 2.85, -3.0), (0.35, 0.15, 0.35), name, key="ms_capital_marble_70x30x70_v0", shape={"type": "convex"}, stack=sid))
        ids.append(b.id)
        cols[name] = ids
    box_block("lintel", "marble", (-0.35, 3.0, -3.25), (2.85, 3.5, -2.75), "lintel", variants=1, need="ends", key="ms_lintel_marble_320x50x50_v0")
    for i in range(4):
        x0 = -0.35 + i * 0.8
        box_block("frieze", "marble", (x0, 3.5, -3.25), (x0 + 0.8, 3.9, -2.75), "frieze", variants=1)
    # ---- the stair (8 steps of 0.25 x 0.5 from z = 3 up toward -z), its fill, the landing on two piers, the balustrade.
    for k in range(8):
        z1 = 3.0 - 0.5 * k
        z0 = z1 - 0.5
        ytop = 0.25 * (k + 1)
        for xs in (4.5, 5.5):
            if ytop - 0.25 - BED > 0.01:
                box_block("fill", "stone", (xs, BED, z0), (xs + 1.0, ytop - 0.25, z1), "stair_fill", variants=1)
        box_block("step", "stone", (4.5, ytop - 0.25, z0), (6.5, ytop, z1), "stair_steps", variants=2)
    for xs in (4.5, 6.0):
        for zs in (-3.0, -2.0):
            box_block("pier", "stone", (xs, BED, zs), (xs + 0.5, 0.0, zs + 1.0), "stair_piers", variants=1)
            for yc in range(3):
                box_block("pier", "stone", (xs, yc * 0.5, zs), (xs + 0.5, yc * 0.5 + 0.5, zs + 1.0), "stair_piers", variants=2)
            box_block("pier", "stone", (xs, 1.5, zs), (xs + 0.5, 1.8, zs + 1.0), "stair_piers", variants=1)
    box_block("slab", "stone", (4.5, 1.8, -3.0), (6.5, 2.0, -1.0), "stair_landing", variants=1, need="ends", key="ms_slab_stone_200x20x200_v0")
    # Balusters on the steps' open side (x 4.56-4.70), two a step, the rail raking over them; a newel at the foot.
    rake = 0.25 / 0.5
    rail_h = 0.15
    bal_ids = []
    for k in range(8):
        z1 = 3.0 - 0.5 * k
        ytop = 0.25 * (k + 1)
        for zc in (z1 - 0.125, z1 - 0.375):
            # The rail's underside over this baluster: 0.85 m over the stair's pitch line.
            pitch_y = (3.0 - zc) * rake
            top = pitch_y + 0.85 - 0.11   # (under the raking rail at the baluster's low side: never into it)
            b = add(Block("baluster", "stone", (4.63, (ytop + top) * 0.5, zc), (0.07, (top - ytop) * 0.5, 0.07), "balusters",
                          key="dr_bal_%d" % len(bal_ids), need=1))
            bal_ids.append((b.id, zc))
    rail_ids = []
    for seg in range(4):
        za = 3.0 - seg * 1.0
        zb = za - 1.0
        zm = (za + zb) * 0.5
        ym = (3.0 - zm) * rake + 0.85 + rail_h * 0.5 - 0.07 + 0.01
        ang = math.atan(rake)
        L = 1.0 / math.cos(ang)

        def m(x, y, z, L=L, ang=ang):
            # A box rail_h x 0.14 x L turned about x so it rises toward -z.
            c, s_ = math.cos(-ang), math.sin(-ang)
            yy = y * c - z * s_
            zz = y * s_ + z * c
            return (np.abs(x) < 0.08) & (np.abs(yy) < rail_h * 0.5) & (np.abs(zz) < L * 0.5 - 0.005)
        b = add(Block("rail", "stone", (4.63, ym, zm), (0.08, 0.32, 0.5), "rails", mask=m, key="dr_rail_%d" % seg, shape={"type": "convex"}, need=2))
        for bid, zc in bal_ids:
            if zb - 1e-6 <= zc <= za + 1e-6:
                b.rests_extra.append(bid)
        rail_ids.append(b.id)
    # ---- the statue on its plinth.
    sid = len(STACKS)
    STACKS.append("statue")
    pb = box_block("plinth", "stone", (-6.0, BED, 2.5), (-5.0, 0.1, 3.5), "plinth", variants=1, stack=sid)
    pd = box_block("plinth", "stone", (-5.9, 0.1, 2.6), (-5.1, 0.55, 3.4), "plinth_die", variants=1, stack=sid)
    pc = box_block("plinth", "stone", (-6.0, 0.55, 2.5), (-5.0, 0.75, 3.5), "plinth_cap", variants=1, stack=sid)
    for i, (y0, y1) in enumerate(((0.0, 0.7), (0.7, 1.4), (1.4, 1.9))):
        yc = (y0 + y1) * 0.5
        h = (y1 - y0) * 0.5

        def m(x, y, z, yc=yc, h=h):
            return statue_mask(x, y + yc, z) & (np.abs(y) < h)
        add(Block("statue_part", "stone", (-5.5, STATUE_Y0 + yc, 3.0), (0.4, h, 0.35), "statue", yaw=math.pi, mask=m, key="dr_statue_%d" % i,
                  shape={"type": "convex"}, stack=sid))
    # ---- the fountain: a square platform, a ring of 8 basin segments, a basin floor, a pedestal of 2 drums, a bowl.
    fc = np.array([1.25, 0.0, 2.5])
    for dx in (0.0, 1.25):
        for dz in (0.0, 1.25):
            box_block("tile", "stone", (dx, BED, 1.25 + dz), (dx + 1.25, 0.0, 2.5 + dz), "fountain_platform", variants=1)

    def seg_mask(x, y, z):
        d = np.sqrt(x * x + z * z)
        a = np.arctan2(z, x)
        lip = (d >= 0.8) & (d < 1.04) & (y >= 0.38) & (y < 0.45)
        wall_ = (d >= 0.8) & (d < 1.0) & (y >= 0.0) & (y < 0.45)
        return (wall_ | lip) & (a >= -math.pi / 8) & (a < math.pi / 8)
    for i in range(8):
        add(Block("basin_seg", "stone", fc, (0.5, 0.25, 0.5), "fountain_basin", yaw=i * math.pi / 4, mask=seg_mask, key="ms_basin_seg_stone_v0",
                  aabb_local=((0.7, 0.0, -0.45), (1.1, 0.45, 0.45)), shape={"type": "convex"}))

    def floor_mask(x, y, z):
        d = np.sqrt(x * x + z * z)
        a = np.arctan2(z, x)
        return (d < 0.8) & (y >= 0.0) & (y < 0.1) & (a >= 0) & (a < math.pi / 2)
    for i in range(4):
        add(Block("tile", "stone", fc, (0.4, 0.05, 0.4), "fountain_floor", yaw=i * math.pi / 2, mask=floor_mask, key="ms_basin_floor_stone_v0",
                  aabb_local=((0.0, 0.0, 0.0), (0.8, 0.1, 0.8)), shape={"type": "convex"}))
    for i in range(2):
        add(Block("drum", "stone", fc + np.array([0, 0.1 + 0.25 + i * 0.5, 0]), (0.18, 0.25, 0.18), "fountain_pedestal",
                  mask=lambda x, y, z: (x * x + z * z < 0.18 ** 2) & (np.abs(y) < 0.25), key="ms_pedestal_stone_v0",
                  sculpt=sc_dressed(STONE_WARM, chamfer=0.2), shape={"type": "cyl", "r": 0.18, "h": 0.5}))

    def bowl_mask(x, y, z):
        d = np.sqrt(x * x + z * z)
        yy = y - 1.1
        outer = d < 0.2 + 0.35 * np.clip(yy / 0.25, 0, 1) ** 0.6
        inner = (d < 0.48) & (yy > 0.06)
        return outer & ~inner & (yy >= 0) & (yy < 0.25) & (x >= 0)
    for i in range(2):
        add(Block("bowl", "marble", fc, (0.3, 0.15, 0.55), "fountain_bowl", yaw=i * math.pi, mask=bowl_mask, key="ms_bowl_marble_v0",
                  aabb_local=((0.0, 1.1, -0.55), (0.55, 1.35, 0.55)), shape={"type": "convex"}))
    # ---- the wooden gallery (through-layer): corbels in the west wall and in wall L, 3 joists, board panels, a bench, a
    # lantern hanging under it by a chain.
    joists = []
    for zj in (-4.5, -3.5, -2.5):
        cw = add(Block("corbel", "stone", (-6.85, 2.575, zj), (0.15, 0.125, 0.15), "gallery_corbels", key="ms_corbel_stone_v0"))
        ce = add(Block("corbel", "stone", (-3.9, 2.575, zj), (0.15, 0.125, 0.15), "gallery_corbels", yaw=math.pi, key="ms_corbel_stone_v0"))
        CORBEL_HANG.append((cw.id, (-7.25, 2.575, zj)))
        CORBEL_HANG.append((ce.id, (-3.5, 2.575, zj)))
        j = box_block("joist", "wood", (-7.0, 2.7, zj - 0.075), (-3.75, 2.95, zj + 0.075), "gallery_joists", variants=1, need="ends", through=True)
        joists.append(j)
    for zi in range(3):
        for xi in range(5):
            x0 = -7.0 + xi * 0.65
            box_block("board_panel", "wood", (x0, 2.95, -5.0 + zi), (x0 + 0.65, 3.0, -4.0 + zi), "gallery_boards", variants=2, through=True)
    add(Block("bench", "wood", (-5.6, 3.225, -4.2), (0.6, 0.225, 0.2), "bench", key="ms_bench_wood_v0"))
    ch = add(Block("chain", "iron", (-5.4, 2.5, -3.5), (0.025, 0.2, 0.025), "lantern_chain", key="ms_chain_iron_v0"))
    ln = add(Block("lantern", "iron", (-5.4, 2.125, -3.5), (0.125, 0.175, 0.125), "lantern", key="ms_lantern_iron_v0"))
    HANG.append((ch.id, (-5.4, 2.8, -3.5)))
    ln.hangs.append(ch.id)
    ln.riders.append({"kind": "lantern_light", "at": [0, 0, 0]})
    # ---- the north wall's door (oak, hanging from its jamb) and the two windows' panes (hanging from theirs).
    door = add(Block("door", "wood", (3.0, 1.0, -5.25), (0.5, 1.0, 0.05), "door", key="ms_door_wood_v0"))
    HANG.append((door.id, (2.25, 1.0, -5.25)))
    pn = add(Block("pane", "glass", (-1.0, 1.5, -5.25), (0.5, 0.5, 0.025), "panes", key="ms_pane_glass_v0"))
    HANG.append((pn.id, (-1.75, 1.25, -5.25)))
    HANG.append((pn.id, (-0.25, 1.25, -5.25)))
    pl = add(Block("pane", "glass", (-3.5, 1.5, -2.75), (0.5, 0.5, 0.025), "panes", yaw=math.pi / 2, key="ms_pane_glass_v0"))
    HANG.append((pl.id, (-3.5, 1.25, -3.5)))
    HANG.append((pl.id, (-3.5, 1.25, -2.0)))
    # ---- the floor's top layer: 1 m tiles over the room (a 3 x 2 m patch of marble), and the corridor's; cut around
    # what stands on the bedrock.
    feet = []
    for b in BLOCKS:
        lo, hi = b.world_aabb()
        if lo[1] <= BED + 1e-6 and b.family != "tile":
            feet.append((lo[0], hi[0], lo[2], hi[2]))
    feet.append((0.0, 2.5, 1.25, 3.75))   # the fountain's platform
    tiles(-7.0, 7.0, -5.0, 5.0, feet, "floor")
    tiles(-7.5, 7.5, -8.0, -5.5, feet, "corridor_floor")
    # ---- riders: torches on wall L's east face and on the north wall, a dim lantern in the corridor.
    RIDER_AT.append(("torch", (-3.25, 2.25, -4.2), math.pi / 2))
    RIDER_AT.append(("torch", (-3.25, 2.25, 0.75), math.pi / 2))
    RIDER_AT.append(("torch", (5.0, 2.25, -5.0), 0.0))
    RIDER_AT.append(("torch", (-5.2, 2.25, 5.0), math.pi))
    RIDER_AT.append(("fill_light", (-4.0, 3.6, -6.75), 0.0))
    RIDER_AT.append(("fill_light", (4.0, 3.6, -6.75), 0.0))


STACKS = []
CORBEL_HANG = []
HANG = []
RIDER_AT = []


def tiles(x0, x1, z0, z1, feet, tag):
    """1 m tiles over [x0,x1] x [z0,z1], each cell cut around the footprints in `feet` on a 0.25 m grid (the free part of a
    cell is split into as few rectangles as can be). The marble patch (x -2..1, z 3..5) is marble."""
    q = 0.25
    for xi in range(int(round(x1 - x0))):
        for zi in range(int(round(z1 - z0))):
            cx0, cz0 = x0 + xi, z0 + zi
            free = np.ones((4, 4), bool)
            for a in range(4):
                for c in range(4):
                    px, pz = cx0 + (a + 0.5) * q, cz0 + (c + 0.5) * q
                    for (fx0, fx1, fz0, fz1) in feet:
                        if fx0 - 1e-6 <= px <= fx1 + 1e-6 and fz0 - 1e-6 <= pz <= fz1 + 1e-6:
                            free[a, c] = False
            used = np.zeros((4, 4), bool)
            for a in range(4):
                for c in range(4):
                    if not free[a, c] or used[a, c]:
                        continue
                    # Grow a rectangle: along z, then along x.
                    c2 = c
                    while c2 + 1 < 4 and free[a, c2 + 1] and not used[a, c2 + 1]:
                        c2 += 1
                    a2 = a
                    while a2 + 1 < 4 and all(free[a2 + 1, cc] and not used[a2 + 1, cc] for cc in range(c, c2 + 1)):
                        a2 += 1
                    used[a:a2 + 1, c:c2 + 1] = True
                    lo = (cx0 + a * q, BED, cz0 + c * q)
                    hi = (cx0 + (a2 + 1) * q, 0.0, cz0 + (c2 + 1) * q)
                    kind = "marble" if (tag == "floor" and -2.0 <= lo[0] < 1.0 and 3.0 <= lo[2] < 5.0) else "stone"
                    box_block("tile", kind, lo, hi, tag if kind == "stone" else "marble_patch", variants=3 if (a2 - a == 3 and c2 - c == 3) else 1)


# ================================================================================================ the label grid and the links

def rasterize():
    shape = np.ceil((GRID_HI - GRID_LO) / GV - 1e-6).astype(int)
    grid = np.zeros(tuple(shape), np.int16)
    overlaps = []
    cols = {}
    for b in BLOCKS:
        lo, hi = b.world_aabb()
        i0 = np.maximum(np.floor((lo - GRID_LO) / GV + 1e-6).astype(int) - 1, 0)
        i1 = np.minimum(np.ceil((hi - GRID_LO) / GV - 1e-6).astype(int) + 1, shape)
        xs = GRID_LO[0] + (np.arange(i0[0], i1[0]) + 0.5) * GV
        ys = GRID_LO[1] + (np.arange(i0[1], i1[1]) + 0.5) * GV
        zs = GRID_LO[2] + (np.arange(i0[2], i1[2]) + 0.5) * GV
        X, Y, Z = np.meshgrid(xs, ys, zs, indexing="ij")
        lx, ly, lz = b.to_local(X, Y, Z)
        m = b.mask(lx, ly, lz)
        sub = grid[i0[0]:i1[0], i0[1]:i1[1], i0[2]:i1[2]]
        clash = m & (sub != 0)
        if clash.any():
            others = np.unique(sub[clash])
            overlaps.append((b.id, [int(o) - 1 for o in others], int(clash.sum())))
        sub[m & (sub == 0)] = b.id + 1
        b.cells = int(m.sum())
        cols[b.id] = int(np.count_nonzero(m.any(axis=1)))
    return grid, overlaps, cols


def links(grid, cols):
    A = grid[:, 1:, :].astype(np.int64)
    B = grid[:, :-1, :].astype(np.int64)
    m = (A > 0) & (B > 0) & (A != B)
    key = (A[m] - 1) * 65536 + (B[m] - 1)
    ix, iy, iz = np.nonzero(m)
    xs = GRID_LO[0] + (ix + 0.5) * GV
    zs = GRID_LO[2] + (iz + 0.5) * GV
    uk, inv, cnt = np.unique(key, return_inverse=True, return_counts=True)
    sx = np.bincount(inv, weights=xs)
    sz = np.bincount(inv, weights=zs)
    frac_min = tun("masonry.rest_min_frac")
    out = {}
    for j, k in enumerate(uk):
        a, b = int(k // 65536), int(k % 65536)
        n = int(cnt[j])
        if n >= 2 and (n >= frac_min * cols[a] - 1e-6 or BLOCKS[a].family in SLENDER or BLOCKS[a].need in ("ends", "all")):
            out.setdefault(a, []).append((b, n, sx[j] / n, sz[j] / n))
    return out


SLENDER = ("baluster", "board_panel", "rail", "chain", "lantern", "bench", "door", "pane")


def lookup(grid, p):
    i = np.floor((np.asarray(p) - GRID_LO) / GV).astype(int)
    v = int(grid[tuple(i)])
    return v - 1


def side_of(b, cx, cz, axis):
    d = np.array([cx - b.pos[0], cz - b.pos[2]])
    return 0 if float(d @ axis) < 0 else 1


def long_axis(b):
    lo, hi = b.world_aabb()
    return np.array([1.0, 0.0]) if (hi[0] - lo[0]) >= (hi[2] - lo[2]) else np.array([0.0, 1.0])


def validate(rests, need, sides, grounded, groups, hangs):
    """A full flood from the grounded blocks (the semantics of scripts/destruction/structure_graph.gd)."""
    n = len(BLOCKS)
    held = [bool(g) for g in grounded]
    member = {}
    for gid, g in groups.items():
        for mm in g["members"]:
            member[mm] = gid
    changed = True
    while changed:
        changed = False
        gh = {}
        for gid, g in groups.items():
            sup = g["supports"]
            s0 = any(held[s] for s, sd in zip(sup, g["sides"]) if sd == 0)
            s1 = any(held[s] for s, sd in zip(sup, g["sides"]) if sd == 1)
            gh[gid] = s0 and s1
        for i in range(n):
            if held[i]:
                continue
            ok = False
            if i in member:
                ok = gh[member[i]]
            else:
                rs = [r for r in rests[i]]
                hs = [held[r] for r in rs]
                nd = need[i]
                if nd == "all":
                    ok = len(rs) > 0 and all(hs)
                elif nd == "ends":
                    ok = any(h for h, sd in zip(hs, sides[i]) if sd == 0) and any(h for h, sd in zip(hs, sides[i]) if sd == 1)
                else:
                    ok = sum(hs) >= int(nd)
                if not ok and hangs[i]:
                    ok = all(held[h] for h in hangs[i])
            if ok:
                held[i] = True
                changed = True
    return [i for i in range(n) if not held[i]]


# ================================================================================================ models

def export_chunks_local(name, sc, k, seed, fresh, amount=0.5, warp=0.06):
    """gen_map_art.export_chunks with the ground flag on the block's own bottom layer (its model is centred)."""
    lab, n = M.fracture(sc, k, seed, warp)
    colored = M._fresh(sc, lab, fresh, amount, seed + 91)
    nbrs = [set() for _ in range(n + 1)]
    for ax in range(3):
        a = np.moveaxis(lab, ax, 0)
        x, y = a[:-1], a[1:]
        m = (x > 0) & (y > 0) & (x != y)
        for u, w in set(zip(x[m].tolist(), y[m].tolist())):
            nbrs[u].add(w)
            nbrs[w].add(u)
    solid = sc.c != 0
    ys = np.nonzero(solid.any(axis=(0, 2)))[0]
    bottom = int(ys.min()) if len(ys) else 0
    meshes = {}
    for i in range(1, n + 1):
        m = lab == i
        ix = np.nonzero(m)
        lo_i = [int(a.min()) for a in ix]
        hi_i = [int(a.max()) + 1 for a in ix]
        sl = tuple(slice(lo_i[a], hi_i[a]) for a in range(3))
        sub = V.Sculpt(sc.vs, sc.lo + np.array(lo_i) * sc.vs, sc.lo + np.array(hi_i) * sc.vs)
        sub.c[...] = np.where(m[sl], colored[sl], 0)
        prims = V.primitives(V.mesh(sub))
        litres = int(round(m.sum() * (sc.vs ** 3) * 1000.0))
        grounded = int(ix[1].min() <= bottom)
        nb = "-".join(str(j - 1) for j in sorted(nbrs[i])) or "x"
        node = "c%02d_l%d_g%d_n%s" % (i - 1, litres, grounded, nb)
        meshes[node] = {mat: arr for (g, mat), arr in prims.items()}
    V.write_glb(os.path.join(OUT, name + ".glb"), meshes, sc.vs)
    return n


def make_model(b, force):
    path = os.path.join(OUT, b.key + ".glb")
    if not force and os.path.exists(path) and os.path.exists(os.path.join(OUT, b.key + "_chunks.glb")):
        return
    lo, hi = b.box()
    pad = b.vs * 1.0
    sc = V.Sculpt(b.vs, lo - pad, hi + pad)
    G.PER_VOX[0] = False
    sculpt_of(b)(sc, b)
    if not (sc.c != 0).any():
        raise RuntimeError("empty model " + b.key)
    V.export(sc, path, name=b.key)
    n = export_chunks_local(b.key + "_chunks", sc, b.k, 17 + vhash(*b.half) % 1000, FRESH.get(b.kind, (0.8, 0.8, 0.8)),
                            amount=0.3 if b.kind == "glass" else 0.5)
    print("%s: %d chunks" % (b.key, n))


def make_ward_post(force):
    path = os.path.join(OUT, "dr_ward_post.glb")
    if not force and os.path.exists(path):
        return
    sc = V.Sculpt(0.025, (-0.15, 0.0, -0.15), (0.15, 0.6, 0.15))
    sc_ward_post(sc, None)
    V.export(sc, path, name="dr_ward_post")


# ================================================================================================ main

def _glb_meshes(path):
    """{node name: (n,3) float32 positions of its mesh} of a glb (every primitive of the node's mesh)."""
    import struct
    with open(path, "rb") as fh:
        data = fh.read()
    jl = struct.unpack("<I", data[12:16])[0]
    doc = json.loads(data[20:20 + jl])
    bo = 20 + jl
    bl = struct.unpack("<I", data[bo:bo + 4])[0]
    binc = data[bo + 8:bo + 8 + bl]
    out = {}
    for nd in doc["nodes"]:
        if "mesh" not in nd:
            continue
        pts = []
        for prim in doc["meshes"][nd["mesh"]]["primitives"]:
            acc = doc["accessors"][prim["attributes"]["POSITION"]]
            bv = doc["bufferViews"][acc["bufferView"]]
            off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
            stride = bv.get("byteStride", 12)
            raw = np.frombuffer(binc, dtype=np.uint8, count=acc["count"] * stride, offset=off).reshape(-1, stride)[:, :12]
            pts.append(np.frombuffer(raw.tobytes(), dtype=np.float32).reshape(-1, 3))
        out[nd.get("name", "")] = np.concatenate(pts) if pts else np.zeros((0, 3), np.float32)
    return out


def _hull(p):
    from scipy.spatial import ConvexHull
    p = np.unique(np.round(p.astype(np.float64), 4), axis=0)
    if len(p) < 4:
        return [round(float(v), 4) for v in p.reshape(-1)]
    try:
        h = ConvexHull(p)
        v = p[h.vertices]
    except Exception:
        v = p
    return [round(float(x), 4) for x in v.reshape(-1)]


def write_hulls(name, models):
    """art/voxel/<name>_hulls.json: per model the convex hull points of its whole mesh and of each of its pieces (by the
    pieces' sorted node names, Breakable.template's order). The game makes its collision shapes from these points
    (ConvexPolygonShape3D) instead of hulling thousands of voxel faces at load (that was 50 s for the test room)."""
    out = {}
    for key in sorted(models):
        whole = _glb_meshes(os.path.join(OUT, key + ".glb"))
        allp = np.concatenate(list(whole.values())) if whole else np.zeros((0, 3), np.float32)
        ch = {}
        cp = os.path.join(OUT, key + "_chunks.glb")
        if os.path.exists(cp):
            for nm, pts in _glb_meshes(cp).items():
                ch[nm] = _hull(pts)
        out[key] = {"whole": _hull(allp), "chunks": [ch[k] for k in sorted(ch)]}
    with open(os.path.join(OUT, name + "_hulls.json"), "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    return out


def main():
    force = "--force" in sys.argv
    only_json = "--json" in sys.argv
    build_room()
    grid, overlaps, cols = rasterize()
    if overlaps:
        for o in overlaps[:20]:
            print("OVERLAP block %d (%s) with %s: %d cells" % (o[0], BLOCKS[o[0]].tag, o[1], o[2]))
        if any(o[2] > 4 for o in overlaps):
            raise SystemExit("blocks overlap")
    found = links(grid, cols)
    rests = []
    sides = []
    need = []
    hangs = [list(b.hangs) for b in BLOCKS]
    for bid, at in CORBEL_HANG + HANG:
        t = lookup(grid, at)
        if t < 0:
            raise SystemExit("hangs_from: nothing at %s for block %d" % (at, bid))
        hangs[bid].append(t)
    grounded = []
    for b in BLOCKS:
        lo, hi = b.world_aabb()
        lst = sorted(set([r[0] for r in found.get(b.id, [])] + b.rests_extra))
        ax = long_axis(b)
        cen = {r[0]: (r[2], r[3]) for r in found.get(b.id, [])}
        sd = []
        for r in lst:
            if r in cen:
                sd.append(side_of(b, cen[r][0], cen[r][1], ax))
            else:
                ob = BLOCKS[r]
                sd.append(side_of(b, ob.pos[0], ob.pos[2], ax))
        rests.append(lst)
        sides.append(sd)
        need.append(b.need)
        grounded.append(bool(lo[1] <= BED + 1e-6 and b.family not in ("chain", "lantern")))
    groups = {}
    for gid, g in GROUPS.items():
        mem = set(g["members"])
        sup = []
        for mm in g["members"]:
            for r in rests[mm]:
                if r not in mem and r not in sup:
                    sup.append(r)
        cen = np.mean([BLOCKS[mm].pos for mm in g["members"]], axis=0)
        span = np.array([BLOCKS[g["members"][-1]].pos[0] - BLOCKS[g["members"][0]].pos[0], BLOCKS[g["members"][-1]].pos[2] - BLOCKS[g["members"][0]].pos[2]])
        span = span / max(np.linalg.norm(span), 1e-6)
        sds = [0 if float(np.array([BLOCKS[s].pos[0] - cen[0], BLOCKS[s].pos[2] - cen[2]]) @ span) < 0 else 1 for s in sup]
        groups[gid] = {"members": g["members"], "supports": sup, "sides": sds, "tag": g["tag"]}
    floating = validate(rests, need, sides, grounded, groups, hangs)
    if floating:
        for f in floating[:30]:
            print("FLOATS %d %s %s rests=%s" % (f, BLOCKS[f].tag, BLOCKS[f].key, rests[f]))
        raise SystemExit("%d blocks are not held at build" % len(floating))
    # Models.
    models = {}
    for b in BLOCKS:
        if b.key not in models:
            models[b.key] = b
    if not only_json:
        for key, b in sorted(models.items()):
            make_model(b, force)
        make_ward_post(force)
    out = {"v": 1, "name": "dr_room", "voxel": GV, "bedrock_y": BED, "seed": 7,
           "blocks": [], "groups": {str(k): v for k, v in groups.items()}, "stacks": STACKS, "elements": ELEMENTS,
           "riders": [], "models": {k: {"family": b.family, "kind": b.kind, "k": b.k} for k, b in models.items()},
           "water": {"centre": [1.25, 0.0, 2.5], "basin_r": 0.8, "basin_y": 0.35, "bowl_r": 0.46, "bowl_y": 1.3},
           "ward": {"x0": -9.3, "x1": 9.3, "z0": -9.8, "z1": 7.3, "lid": tun("ward.lid_room_m")},
           "spawns": [[-1.5, 0.0, 4.0], [3.0, 0.0, 4.0]]}
    for b in BLOCKS:
        lo, hi = b.world_aabb()
        litres = round(b.cells * GV ** 3 * 1000.0, 1)
        out["blocks"].append({
            "id": b.id, "model": b.key, "family": b.family, "kind": b.kind, "tag": b.tag,
            "pos": [round(float(v), 4) for v in b.pos], "yaw": round(b.yaw, 6), "shape": b.shape,
            "aabb": [round(float(v), 4) for v in list(lo) + list(hi)], "litres": litres,
            "rests_on": rests[b.id], "sides": sides[b.id], "need": need[b.id], "group": b.group, "stack": b.stack,
            "hangs_from": hangs[b.id], "grounded": grounded[b.id], "through": b.through,
            "gameplay": bool(FAMILIES[b.family]["gameplay"]), "hp_mul": b.hp_mul, "riders": b.riders})
    for kind, at, yaw in RIDER_AT:
        probe = np.asarray(at, np.float64) - np.array([math.sin(yaw) * 0.1, 0, math.cos(yaw) * 0.1]) if kind == "torch" else np.asarray(at, np.float64) + np.array([0, 0.5, 0])
        t = lookup(grid, probe)
        out["riders"].append({"kind": kind, "at": list(at), "yaw": yaw, "block": t})
    with open(os.path.join(OUT, "dr_room_blocks.json"), "w") as fh:
        json.dump(out, fh, separators=(",", ":"))
    write_hulls("dr_room", models)
    fams = {}
    for b in BLOCKS:
        fams[b.family] = fams.get(b.family, 0) + 1
    print("dr_room: %d blocks, %d models, %d groups; %s" % (len(BLOCKS), len(models), len(groups), fams))


if __name__ == "__main__":
    main()
