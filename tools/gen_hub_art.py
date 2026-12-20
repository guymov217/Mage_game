"""The academy hub's kit (docs/style/hud_hub.md part B: the menu is the academy itself). Voxel models for
scripts/ordan/maps/academy_hub.gd, written to art/voxel/hub_*.glb (and hub_*_chunks.glb for everything that breaks).

Everything in the hub breaks (CLAUDE.md "EVERYTHING IN A MAP BREAKS"): the walls, piers, gables, roofs, stairs, the duel
arch and every prop are masonry or prop pieces, each its own Breakable with its pieces made here. Only the floors are
drawn here as the top layer over unbreakable bedrock (until the floor layer of the destruction system lands).

Pieces are modular, so a whole academy is a few dozen models placed many times (copies share their meshes):
    walls      hub_wall, hub_wall_win, hub_wall_lit, hub_wall_top, hub_door_wall, hub_side_arch, hub_wall_forge (4 m bays)
    towers     hub_t8_* / hub_t12_* (trapezoid bays that close an octagon / a 12-gon), hub_troof_* (one roof per family)
    big        hub_portal (the great hall's front), hub_gate (the arrival arch), hub_gable_*, hub_roof_* (slate slabs),
               hub_pier, hub_pier_top, hub_stair, hub_stair_cheek, hub_beam, hub_duel_arch, hub_grille
    props      benches, lamps, braziers, the Waystand, banners per place and per family, the lectern with the spellbook,
               shelves, candelabra, daises with their candle cups, the duel board, the seeing pool, dummies, targets,
               barrels, crates, the staves rack, the trough, a wood screen, the yard's low walls, closed doors, plaques
    floors     hub_floor_court (brass lines and the arrival rondel), hub_floor_hall (the podium), hub_floor_yard,
               hub_floor_vest, hub_floor_pass, hub_grounds (the lawns and gravel walks inside the academy ward)

Model frames: y up, metres; a model's front is +z (the game turns it). Floors are in the game's frame: x east, z = -north
(the plan's (x, y) is the game's (x, -z)); see academy_hub.gd.
Signage has no letters (environment bar gate 8): emblems are filled shapes or dots (never one stroke, never a casting
glyph), writing is illegible marks. The academy mark: a ring, a stroke up through its top, a small diamond.

    python3 tools/gen_hub_art.py                 # everything
    python3 tools/gen_hub_art.py hub_wall hub_dais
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

# ---- palette (sRGB). Night stone (the moon makes it blue, the lamps warm it), dark oak, black iron, dull brass, and the
# academy livery: deep slate-indigo cloth with parchment marks (C* under 20).
STONE = (0.46, 0.46, 0.50)
STONE_DARK = (0.33, 0.33, 0.38)
STONE_WARM = (0.50, 0.47, 0.43)
STONE_PALE = (0.58, 0.57, 0.56)
SLATE = (0.17, 0.18, 0.23)
SLATE_DARK = (0.12, 0.13, 0.17)
OAK = (0.36, 0.25, 0.15)
OAK_DARK = (0.22, 0.15, 0.10)
IRON = (0.12, 0.12, 0.13)
BRASS = (0.56, 0.44, 0.24)
BRASS_DARK = (0.40, 0.31, 0.17)
LIVERY = (0.20, 0.21, 0.31)
PARCH = (0.80, 0.74, 0.60)
INK = (0.18, 0.16, 0.15)
WINDOW = (0.95, 0.62, 0.28)
WINDOW_DIM = (0.74, 0.44, 0.20)
GLASS_DARK = (0.10, 0.12, 0.17)
FORGE = (0.90, 0.40, 0.14)
STRAW = (0.66, 0.55, 0.30)
SACK = (0.50, 0.43, 0.32)
WAX = (0.42, 0.13, 0.10)
CHALK = (0.78, 0.77, 0.72)
SLATE_BOARD = (0.11, 0.12, 0.13)
MOSS = (0.24, 0.29, 0.21)
LAWN = (0.13, 0.17, 0.11)
GRAVEL = (0.36, 0.35, 0.33)
EARTH = (0.33, 0.28, 0.22)
CANDLE = (0.86, 0.82, 0.70)
FLAME = (1.0, 0.72, 0.36)

BAY = 4.0          # one bay of wall (m)
THICK = 0.8        # a wall's thickness


def F(s, m):
    return np.broadcast_to(m, s.c.shape)


def rgb(mat, fn):
    """A fill whose colours come from fn(x, y, z, ix, iy, iz) -> (k, 3)."""
    def f(ix, iy, iz, x, y, z):
        c = np.asarray(fn(x, y, z, ix, iy, iz), np.float32)
        if c.ndim == 1:
            c = np.tile(c, (len(x), 1))
        return pack(mat, c)
    return f


def shade(base, k):
    return np.asarray(base, np.float32)[None, :] * np.asarray(k, np.float32)[:, None]


def stone_fn(base, bl=0.7, bh=0.35, seed=1, var=0.06, mortar=0.8, along="x", damp=0.0, moss=0.0, grime_top=None):
    """Dressed stone in big blocks, one shade per block (faces merge into big quads), calm joints, slow weathering per
    block, damp at the foot, moss in 2+ voxel clumps on the plinth, grime run down from a cornice."""
    def fn(x, y, z, ix, iy, iz):
        u = x if along == "x" else (z if along == "z" else x + z)
        row = np.floor(y / bh)
        sh = u + np.mod(row, 2) * bl * 0.5
        b = np.floor(sh / bl)
        hb = hash3(b.astype(np.int64), row.astype(np.int64), 0, seed)
        big = vnoise((b + 0.5) * bl, (row + 0.5) * bh, 0.0, 2.3, seed + 1)
        k = (1.0 + var * (hb - 0.5) * 2.0) * (1.0 + 0.07 * (big - 0.5) * 2.0)
        within = sh - b * bl
        jy = y - row * bh
        joint = (within < 0.099) | (jy < 0.099)
        k = np.where(joint, k * mortar, k)
        c = shade(base, k)
        if damp > 0:
            k2 = np.round(np.clip((0.6 - y) / 0.6, 0, 1) * 3) / 3 * damp
            c = c * (1 - 0.35 * k2)[:, None]
        if moss > 0:
            cl = vnoise(np.floor(u / 0.2), np.floor(y / 0.2), np.floor(z / 0.2), 2.0, seed + 9)
            mm = (y < moss * (0.3 + cl)) & (cl > 0.55)
            c[mm] = np.asarray(MOSS, np.float32) * (0.9 + 0.2 * cl[mm, None])
        if grime_top is not None:
            col = np.floor(u / 0.2)
            st = vnoise(col * 0.37, 0.0, 0.0, 1.0, seed + 5)
            depth = (grime_top - y) / (0.8 + 2.4 * st)
            g = np.clip(np.where(y > grime_top - 3.0, 1.0 - np.clip(depth, 0, 1), 0.0) * (st > 0.5), 0, 1)
            c = c * (1.0 - 0.2 * np.round(g * 3) / 3)[:, None]
        return c
    return fn


def plain_fn(base, var=0.04, cell=0.4, seed=1):
    def fn(x, y, z, ix, iy, iz):
        n = vnoise(np.floor(x / cell), np.floor(y / cell), np.floor(z / cell), 1.0, seed)
        return shade(base, 1.0 + var * (np.round(n * 4) / 4 - 0.5) * 2.0)
    return fn


def const(c):
    return lambda x, y, z, ix, iy, iz: np.asarray(c, np.float32)


def round_arch(c, y, half, spring):
    """Inside a round-headed opening: |c| < half up to `spring`, then the semicircle."""
    return (np.abs(c) < half) & ((y < spring) | (c * c + (y - spring) ** 2 < half * half))


def pointed_arch(c, y, half, spring):
    """Inside a pointed (equilateral) opening of half-width `half` springing at `spring`."""
    r = 2.0 * half
    arcs = ((c + half) ** 2 + (y - spring) ** 2 < r * r) & ((c - half) ** 2 + (y - spring) ** 2 < r * r)
    return (np.abs(c) < half) & ((y < spring) | arcs)


# ====================================================================== emblems (2D masks in a plane, metres)

def ordan_mark(u, v, r=0.16, w=0.05, stem=0.30, dia=0.06):
    """The academy mark: a closed ring, one stroke rising from its centre up through its top, a small diamond above."""
    d = np.sqrt(u * u + v * v)
    ring = np.abs(d - r) < w * 0.5
    stroke = (np.abs(u) < w * 0.5) & (v >= 0.0) & (v < stem)
    diamond = (np.abs(u) + np.abs(v - stem - dia * 0.6) < dia)
    return ring | stroke | diamond


def emblem(name, u, v, s=0.3):
    """A place's or a family's emblem, filled shapes or dots (never a single stroke: none can read as a casting glyph),
    `s` its half-size."""
    u = u / s
    v = v / s
    if name == "academy":
        return ordan_mark(u, v + 0.25, r=0.5, w=0.2, stem=0.85, dia=0.2)
    if name == "book":     # an open book seen from above: two filled pages, a gap for the spine
        pages = (np.abs(u) < 0.95) & (np.abs(u) > 0.08) & (v > -0.55 - 0.12 * (1 - np.abs(u))) & (v < 0.45 + 0.12 * np.abs(u))
        return pages
    if name == "flask":    # a round-bellied flask, filled
        belly = u * u + (v + 0.35) ** 2 < 0.55 ** 2
        neck = (np.abs(u) < 0.17) & (v > -0.2) & (v < 0.7)
        lip = (np.abs(u) < 0.28) & (v >= 0.7) & (v < 0.86)
        return belly | neck | lip
    if name == "wand":     # a straight shaft with a knob, filled (thick, upright)
        shaft = (np.abs(u - v * 0.18) < 0.13) & (v > -0.8) & (v < 0.85)
        knob = (u + 0.15) ** 2 + (v + 0.82) ** 2 < 0.22 ** 2
        return shaft | knob
    if name == "wands":    # two crossed wands with knobs, filled
        a = (np.abs(u - v) / math.sqrt(2) < 0.13) & (np.abs(u + v) / math.sqrt(2) < 0.95)
        b = (np.abs(u + v) / math.sqrt(2) < 0.13) & (np.abs(u - v) / math.sqrt(2) < 0.95)
        k1 = (u + 0.7) ** 2 + (v + 0.7) ** 2 < 0.2 ** 2
        k2 = (u - 0.7) ** 2 + (v + 0.7) ** 2 < 0.2 ** 2
        return a | b | k1 | k2
    if name == "elements":   # a filled quatrefoil
        q = np.zeros(np.broadcast(u, v).shape, bool)
        for cu, cv in ((0.38, 0), (-0.38, 0), (0, 0.38), (0, -0.38)):
            q |= (u - cu) ** 2 + (v - cv) ** 2 < 0.42 ** 2
        return q
    if name == "forces":     # a large disc with a small disc beside it
        return ((u + 0.2) ** 2 + (v + 0.1) ** 2 < 0.62 ** 2) | ((u - 0.72) ** 2 + (v - 0.62) ** 2 < 0.2 ** 2)
    if name == "mind":       # a 3 x 3 lattice of dots
        d = np.zeros(np.broadcast(u, v).shape, bool)
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                d |= (u - i * 0.6) ** 2 + (v - j * 0.6) ** 2 < 0.2 ** 2
        return d
    if name == "lifedeath":  # a disc split vertically: one half filled, the other an outline
        r = np.sqrt(u * u + v * v)
        return ((r < 0.8) & (u < 0)) | ((np.abs(r - 0.72) < 0.1) & (u >= 0)) | ((np.abs(u) < 0.06) & (r < 0.8))
    if name == "meta":       # a hexagon in a double line with a dot in the centre
        h = np.maximum(np.abs(u) * math.sqrt(3) / 2 + np.abs(v) * 0.5, np.abs(v))
        return (np.abs(h - 0.8) < 0.07) | (np.abs(h - 0.6) < 0.07) | (u * u + v * v < 0.18 ** 2)
    if name == "robe":       # a robe seen from the front, filled: shoulders, sleeves out, the skirt widening to the hem
        body = (np.abs(u) < 0.28 + 0.32 * np.clip((0.35 - v) / 1.2, 0, 1)) & (v > -0.85) & (v < 0.55)
        sleeves = (np.abs(v - 0.28 + 0.35 * (np.abs(u) - 0.3)) < 0.16) & (np.abs(u) < 0.92) & (np.abs(u) > 0.2)
        collar = (u * u + (v - 0.6) ** 2 < 0.13 ** 2)
        return (body | sleeves) & ~collar
    raise ValueError(name)


EMBLEMS = ["academy", "book", "flask", "wand", "wands", "elements", "forces", "mind", "lifedeath", "meta", "robe"]


# ====================================================================== walls (4 m bays, 0.8 m thick, centred on z = 0)

def _bay(s, h, seed, cornice=False, plinth=True, width=BAY):
    x, y, z = s.grids()
    BAY = width  # noqa: N806 (the bay's own width: the robing room's 3 m bays)
    body = (np.abs(x) < BAY / 2) & (np.abs(z) < THICK / 2) & (y < h)
    s.put(F(s, body), rgb("stone", stone_fn(STONE, 0.8, 0.4, seed, damp=0.8 if plinth else 0.0, moss=0.5 if plinth else 0.0,
                                         grime_top=h if cornice else None)))
    if plinth:
        pl = (np.abs(x) < BAY / 2) & (np.abs(z) < THICK / 2 + 0.1) & (y < 0.5)
        s.put(F(s, pl), rgb("stone", stone_fn(STONE_DARK, 1.0, 0.5, seed + 1, damp=1.0, moss=0.4)))
        s.put(F(s, pl & (y >= 0.4)), pack("stone", STONE_DARK))
    if cornice:
        cor = (np.abs(x) < BAY / 2) & (np.abs(z) < THICK / 2 + 0.15) & (y >= h - 0.45) & (y < h - 0.2)
        s.put(F(s, cor), rgb("stone", plain_fn(STONE_DARK, 0.04, 0.6, seed + 2)))
        cap = (np.abs(x) < BAY / 2) & (np.abs(z) < THICK / 2 + 0.05) & (y >= h - 0.2) & (y < h)
        s.put(F(s, cap), rgb("stone", stone_fn(STONE, 1.0, 0.2, seed + 3)))


def hub_wall(s):
    """A plain bay of wall, 4 x 5 m, with a plinth course (damp and moss at its foot)."""
    _bay(s, 5.0, 601)


def hub_wall_top(s):
    """The top bay, 4 x 4 m, finished with a cornice and a coping (rain grime under it)."""
    _bay(s, 4.0, 611, cornice=True, plinth=False)


def _window(s, y0, spring, half, lit, seed):
    """A tall pointed window through the bay: dark leaded glass (or a lit pane) set in the middle of the wall, a stone
    mullion, a sill, a ring of darker voussoirs."""
    x, y, z = s.grids()
    hole = pointed_arch(x, y - y0, half, spring - y0)
    s.carve(F(s, hole & (np.abs(z) < THICK / 2 + 0.2)))
    glass = hole & (np.abs(z) < 0.05)
    if lit:
        def lit_fn(X, Y, Z, i, j, k):
            # the lead cames: a lattice of dark lines over the warm pane
            cam = (np.mod(np.floor(Y / 0.1), 4) == 0) | (np.mod(np.floor((X + 2) / 0.1), 4) == 0)
            c = shade(WINDOW, 0.92 + 0.16 * vnoise(X, Y, 0.0, 0.6, seed))
            c[cam] = np.asarray(WINDOW_DIM, np.float32) * 0.55
            return c
        s.put(F(s, glass), rgb("ember", lit_fn))
    else:
        def dark_fn(X, Y, Z, i, j, k):
            cam = (np.mod(np.floor(Y / 0.1), 4) == 0) | (np.mod(np.floor((X + 2) / 0.1), 4) == 0)
            c = shade(GLASS_DARK, 0.9 + 0.2 * vnoise(X, Y, 0.0, 0.5, seed))
            c[cam] = np.asarray(IRON, np.float32)
            return c
        s.put(F(s, glass), rgb("glow", dark_fn))
    s.put(F(s, hole & (np.abs(x) < 0.06) & (np.abs(z) < 0.12)), pack("stone", STONE_WARM))
    sill = (np.abs(x) < half + 0.15) & (np.abs(z) < THICK / 2 + 0.1) & (y >= y0 - 0.15) & (y < y0)
    s.put(F(s, sill), pack("stone", STONE_DARK))
    rr = 2.0 * half
    ring = ~hole & (np.abs(x) < half + 0.3) & (y >= spring) & (((x + half) ** 2 + (y - spring) ** 2 < (rr + 0.25) ** 2) &
                                                              ((x - half) ** 2 + (y - spring) ** 2 < (rr + 0.25) ** 2))
    s.recolor(F(s, ring & (np.abs(z) < THICK / 2 + 0.01)), pack("stone", STONE_DARK))


def hub_wall_win(s):
    """A bay with a tall pointed window of dark leaded glass (the hall's clerestory: moonlight comes in)."""
    _bay(s, 5.0, 621, plinth=False)
    _window(s, 1.0, 3.4, 0.7, False, 622)


def hub_wall_lit(s):
    """A bay with a tall window lit warm from inside (the library's candle gold, the towers' lantern rooms)."""
    _bay(s, 5.0, 631, plinth=False)
    _window(s, 1.0, 3.4, 0.7, True, 632)


def hub_wall_lit_low(s):
    """The ground bay of a lit building: plinth below, a lit window from 1.4 m."""
    _bay(s, 5.0, 636)
    _window(s, 1.4, 3.5, 0.6, True, 637)


def hub_wall_forge(s):
    """The wand house's bay: a low, wide window with a deep ember-orange glow (the forge inside; no sparks)."""
    _bay(s, 5.0, 641)
    x, y, z = s.grids()
    hole = round_arch(x, y - 1.2, 1.1, 1.0)
    s.carve(F(s, hole & (np.abs(z) < THICK / 2 + 0.2)))
    s.put(F(s, hole & (np.abs(z) < 0.05)), rgb("ember", lambda X, Y, Z, i, j, k: shade(FORGE, 0.55 + 0.25 * np.clip((2.4 - Y), 0, 1))))
    for bx in (-0.55, 0.0, 0.55):
        s.put(F(s, hole & (np.abs(x - bx) < 0.04) & (np.abs(z - 0.1) < 0.04)), pack("iron", IRON))
    s.put(F(s, (np.abs(x) < 1.3) & (np.abs(z) < THICK / 2 + 0.1) & (y >= 1.05) & (y < 1.2)), pack("stone", STONE_DARK))


def _doorway(s, half, spring, seed, ring_c=STONE_DARK):
    x, y, z = s.grids()
    hole = round_arch(x, y, half, spring)
    s.carve(F(s, hole & (np.abs(z) < THICK / 2 + 0.3)))
    ring = ~hole & (x * x + (y - spring) ** 2 < (half + 0.35) ** 2) & (y >= spring)
    jamb = ~hole & (np.abs(x) < half + 0.3) & (y < spring)
    s.recolor(F(s, (ring | jamb) & (np.abs(z) < THICK / 2 + 0.2)), rgb("stone", stone_fn(ring_c, 0.35, 0.35, seed)))
    # the threshold: a worn sill flush with the floor
    s.put(F(s, hole & (y < 0.06) & (np.abs(z) < THICK / 2)), pack("stone", STONE_PALE))


def hub_door_wall(s):
    """A bay with a round-headed doorway 2.4 m wide, 3.4 m tall (doors 2.4-3.2 m: human scale)."""
    _bay(s, 5.0, 651)
    _doorway(s, 1.2, 2.2, 652)


def hub_side_arch(s):
    """A bay with a deep arched recess 2.8 x 4.2 m closed by an iron grille (a mode that is not open yet: dark, no prompt)."""
    _bay(s, 5.0, 661)
    x, y, z = s.grids()
    hole = round_arch(x, y - 0.1, 1.4, 2.8)
    s.carve(F(s, hole & (z > -0.2) & (y >= 0.1)))
    s.recolor(F(s, (np.abs(x) < 1.4) & (np.abs(z + 0.25) < 0.06) & (y < 4.3)), pack("stone", STONE_DARK))
    bars = hole & (y >= 0.1) & (np.abs(z - 0.05) < 0.035) & ((np.abs(np.mod(x + 1.4, 0.28) - 0.14) < 0.03) |
                                                           (np.abs(np.mod(y, 1.0) - 0.5) < 0.035))
    s.put(F(s, bars), rgb("iron", lambda X, Y, Z, i, j, k: shade(IRON, 0.9 + 0.2 * hash3(i, j, k, 663))))
    ring = ~hole & (x * x + (y - 2.9) ** 2 < 1.75 ** 2) & (y >= 2.9)
    s.recolor(F(s, ring & (np.abs(z) < THICK / 2 + 0.01)), pack("stone", STONE_DARK))


def hub_pier(s):
    """A pier 1 x 1 m, 5 m tall (corners, gate piers): darker quoins, a plinth."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.5) & (np.abs(z) < 0.5) & (y < 5.0)), rgb("stone", stone_fn(STONE_WARM, 0.5, 0.5, 671, along="xz", damp=0.8, moss=0.4)))
    s.put(F(s, (np.abs(x) < 0.6) & (np.abs(z) < 0.6) & (y < 0.5)), rgb("stone", stone_fn(STONE_DARK, 0.6, 0.5, 672, along="xz", damp=1.0)))


def hub_pier_top(s):
    """The pier's top, 4 m, with a cap and a stone ball (the academy's finial)."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.5) & (np.abs(z) < 0.5) & (y < 3.4)), rgb("stone", stone_fn(STONE_WARM, 0.5, 0.5, 681, along="xz")))
    s.put(F(s, (np.abs(x) < 0.62) & (np.abs(z) < 0.62) & (y >= 3.4) & (y < 3.65)), pack("stone", STONE_DARK))
    s.put(F(s, (np.abs(x) < 0.3) & (np.abs(z) < 0.3) & (y >= 3.65) & (y < 3.75)), pack("stone", STONE_DARK))
    s.put(s.sphere_mask((0, 3.98, 0), 0.25), pack("stone", STONE_WARM))


# ---- tower bays: trapezoids in plan that close a regular n-gon whose bays are 4 m at their middle radius

def _tbay(s, n, kind, seed):
    x, y, z = s.grids()
    R = BAY / (2.0 * math.tan(math.pi / n))
    t = math.tan(math.pi / n)
    body = (np.abs(x) <= (R + z) * t + 0.001) & (np.abs(z) < THICK / 2) & (y < 5.0)
    s.put(F(s, body), rgb("stone", stone_fn(STONE_DARK if kind != "door" else STONE_DARK, 0.8, 0.4, seed, damp=0.7 if kind in ("wall", "door") else 0.0,
                                         moss=0.4 if kind in ("wall", "door") else 0.0)))
    if kind in ("wall", "door"):
        pl = (np.abs(x) <= (R + z) * t + 0.001) & (z > -THICK / 2) & (z < THICK / 2 + 0.1) & (y < 0.5)
        s.put(F(s, pl), rgb("stone", stone_fn(SLATE, 1.0, 0.5, seed + 1, damp=1.0)))
    if kind == "win":
        _window(s, 1.2, 3.3, 0.45, False, seed + 2)
    elif kind == "lit":
        _window(s, 1.0, 3.4, 0.65, True, seed + 2)
    elif kind == "door":
        _doorway(s, 1.2, 2.2, seed + 3)
    elif kind == "top":
        cor = (np.abs(x) <= (R + z) * t + 0.1) & (z > -THICK / 2) & (z < THICK / 2 + 0.2) & (y >= 4.55) & (y < 5.0)
        s.put(F(s, cor), pack("stone", STONE))


def _tower_models():
    out = {}
    for n in (8, 12):
        R = BAY / (2.0 * math.tan(math.pi / n))
        hw = (R + THICK / 2 + 0.25) * math.tan(math.pi / n) + 0.1
        for kind in ("wall", "win", "lit", "door"):
            name = "hub_t%d_%s" % (n, kind)
            out[name] = ((-hw, 0, -THICK / 2 - 0.2), (hw, 5.0, THICK / 2 + 0.25), (lambda k, nn: (lambda s: _tbay(s, nn, k, 700 + nn * 10 + len(k))))(kind, n), 0.1)
    return out


# ---- the tower roofs: each family's own silhouette (docs/style/hud_hub.md B3)

def _roof_slate(seed):
    def fn(x, y, z, ix, iy, iz):
        row = np.floor(y / 0.3)
        a = np.arctan2(x, z) * np.sqrt(x * x + z * z)
        b = np.floor((a + np.mod(row, 2) * 0.25) / 0.5)
        h = hash3(b.astype(np.int64), row.astype(np.int64), 0, seed)
        k = 0.9 + 0.2 * h
        k = np.where((y - row * 0.3) < 0.1, k * 0.8, k)
        return shade(SLATE, k)
    return fn


def _ring_wall(s, R0, y0, y1, seed, col=STONE_DARK):
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    m = (d < R0) & (d > R0 - 0.8) & (y >= y0) & (y < y1)
    s.put(F(s, m), rgb("stone", stone_fn(col, 0.8, 0.4, seed, along="xz")))


def _hollow(s, inset=0.4):
    """Hollow a solid roof: keep a shell `inset` thick (less to draw, and its pieces are slates, not solid cones)."""
    from scipy import ndimage as ndi
    solid = s.c != 0
    k = max(1, int(round(inset / s.vs)))
    inner = ndi.binary_erosion(solid, iterations=k)
    s.c[inner] = 0


def hub_troof_elements(s):
    """Elements: a flat lead roof behind a stepped crenellation (merlons in two heights)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    s.put(F(s, (d < 5.4) & (y < 0.4)), rgb("stone", plain_fn(STONE_DARK, 0.04, 0.6, 801)))
    s.put(F(s, (d < 5.4) & (d > 4.6) & (y >= 0.4) & (y < 1.3)), rgb("stone", stone_fn(STONE, 0.7, 0.45, 802, along="xz")))
    ang = np.arctan2(x, z)
    k = np.floor(np.mod(ang / (2 * math.pi) * 16.0, 16.0))
    tall = np.mod(k, 2) == 0
    mer = (d < 5.4) & (d > 4.6) & (y >= 1.3) & (((y < 2.4) & tall) | ((y < 1.9) & ~tall)) & \
        (np.abs(np.mod(ang / (2 * math.pi) * 16.0, 1.0) - 0.5) < 0.36)
    s.put(F(s, mer), rgb("stone", stone_fn(STONE, 0.7, 0.45, 803, along="xz")))
    s.put(F(s, (d < 4.6) & (y >= 0.4) & (y < 0.6)), pack("stone", SLATE_DARK))


def hub_troof_forces(s):
    """Forces: a tall octagonal spire with an iron ring two thirds up."""
    x, y, z = s.grids()
    o = np.maximum(np.maximum(np.abs(x), np.abs(z)), (np.abs(x) + np.abs(z)) / math.sqrt(2.0))
    r = 5.5 * (1.0 - y / 11.0)
    s.put(F(s, (o < r) & (y < 11.0)), rgb("stone", _roof_slate(811)))
    ring = (np.abs(o - (r + 0.08)) < 0.14) & (y >= 7.0) & (y < 7.4)
    s.put(F(s, ring), pack("iron", IRON))
    s.put(F(s, (o < 0.12) & (y >= 10.5) & (y < 12.4)), pack("iron", IRON))
    s.put(s.sphere_mask((0, 12.5, 0), 0.22), pack("bronze", BRASS_DARK))


    _hollow(s)

def hub_troof_mind(s):
    """Mind: a low dome of slate on a drum."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    s.put(F(s, (d < 5.3) & (y < 0.8)), rgb("stone", stone_fn(STONE, 0.7, 0.4, 821, along="xz")))
    dome = (d * d / (5.0 ** 2) + ((y - 0.8) / 3.2) ** 2 < 1.0) & (y >= 0.8)
    s.put(F(s, dome), rgb("stone", _roof_slate(822)))
    s.put(F(s, (d < 0.5) & (y >= 3.9) & (y < 4.4)), pack("stone", STONE))
    s.put(s.sphere_mask((0, 4.6, 0), 0.3), pack("stone", STONE))


    _hollow(s)

def hub_troof_lifedeath(s):
    """Life and Death: twin peaks (two steep cones side by side on one ridge)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    s.put(F(s, (d < 5.3) & (y < 0.6)), rgb("stone", stone_fn(STONE, 0.7, 0.4, 831, along="xz")))
    for cx in (-2.2, 2.2):
        dd = np.sqrt((x - cx) ** 2 + z * z)
        s.put(F(s, (dd < 3.0 * (1.0 - (y - 0.6) / 8.0)) & (y >= 0.6) & (y < 8.6)), rgb("stone", _roof_slate(832)))
        s.put(F(s, (dd < 0.1) & (y >= 8.2) & (y < 9.4)), pack("iron", IRON))
    ridge = (np.abs(z) < 2.2 - (y - 0.6) * 0.6) & (np.abs(x) < 2.2) & (y >= 0.6) & (y < 4.0)
    s.put(F(s, ridge & (d < 5.3)), rgb("stone", _roof_slate(833)))


    _hollow(s)

def hub_troof_meta(s):
    """Meta: an open lantern belfry: four posts, a small pyramid roof, a bell inside."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    s.put(F(s, (d < 5.3) & (y < 0.6)), rgb("stone", stone_fn(STONE, 0.7, 0.4, 841, along="xz")))
    s.put(F(s, (np.maximum(np.abs(x), np.abs(z)) < 3.0 * (1.0 - (y - 0.6) / 2.2)) & (y >= 0.6) & (y < 1.4)), rgb("stone", _roof_slate(842)))
    for px in (-1.6, 1.6):
        for pz in (-1.6, 1.6):
            s.put(F(s, (np.abs(x - px) < 0.25) & (np.abs(z - pz) < 0.25) & (y >= 1.0) & (y < 4.4)), rgb("stone", stone_fn(STONE, 0.5, 0.5, 843, along="xz")))
    s.put(F(s, (np.maximum(np.abs(x), np.abs(z)) < 2.4 * (1.0 - (y - 4.4) / 3.0)) & (y >= 4.4) & (y < 7.4)), rgb("stone", _roof_slate(844)))
    bell = (np.sqrt(x * x + z * z) < 0.35 + (4.1 - y) * 0.35) & (y >= 2.9) & (y < 4.1) & ~((np.sqrt(x * x + z * z) < 0.25 + (4.1 - y) * 0.35) & (y < 3.9))
    s.put(F(s, bell), rgb("bronze", lambda X, Y, Z, i, j, k: shade(BRASS_DARK, 0.85 + 0.2 * hash3(i, j, k, 845))))
    s.put(F(s, (d < 0.06) & (y >= 4.1) & (y < 4.4)), pack("iron", IRON))


def hub_troof_lab(s):
    """The lab tower's roof: a 12-sided cone and an open lantern at its apex (the game lights a cool-white lamp in it)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    r = 8.3 * (1.0 - y / 9.0)
    s.put(F(s, (d < r) & (y < 7.4)), rgb("stone", _roof_slate(851)))
    for k in range(6):
        a = k * math.pi / 3
        px, pz = math.sin(a) * 1.1, math.cos(a) * 1.1
        s.put(F(s, (np.abs(x - px) < 0.12) & (np.abs(z - pz) < 0.12) & (y >= 7.4) & (y < 9.0)), pack("iron", IRON))
    s.put(F(s, (d < 1.5 * (1.0 - (y - 9.0) / 1.8)) & (y >= 9.0) & (y < 10.8)), pack("stone", SLATE_DARK))
    s.put(F(s, (d < 1.3) & (y >= 7.3) & (y < 7.45)), pack("iron", IRON))


# ---- big masonry

    _hollow(s)

def hub_portal(s):
    """The great hall's front, 12 m wide, 10 m tall: a deep round-headed doorway 4 x 6 m (always open: the brightest warm
    area seen from the spawn), framed by twin buttresses, three lancets above it and the academy mark in relief."""
    x, y, z = s.grids()
    W = 6.0
    s.put(F(s, (np.abs(x) < W) & (np.abs(z) < 0.6) & (y < 10.0)), rgb("stone", stone_fn(STONE, 0.8, 0.4, 901, damp=0.8, moss=0.4, grime_top=10.0)))
    for bx in (-3.6, 3.6):
        but = (np.abs(x - bx) < 0.7) & (z > -0.6) & (z < 0.6 + 0.6 * np.clip((6.0 - y) / 6.0, 0, 1)) & (y < 9.0)
        s.put(F(s, but), rgb("stone", stone_fn(STONE_WARM, 0.5, 0.5, 902, along="xz", damp=0.8)))
        s.put(F(s, (np.abs(x - bx) < 0.85) & (np.abs(z) < 0.85) & (y >= 9.0) & (y < 9.4)), pack("stone", STONE_DARK))
    hole = round_arch(x, y, 2.0, 4.0)
    s.carve(F(s, hole & (np.abs(z) < 1.5)))
    # the archivolt: three receding rings
    for i, (r0, c) in enumerate(((2.0, STONE_DARK), (2.3, STONE_WARM), (2.6, STONE_DARK))):
        ring = ~hole & (x * x + (y - 4.0) ** 2 < (r0 + 0.3) ** 2) & (y >= 4.0) & (z > 0.6 - 0.25 * (i + 1)) & (z < 0.7)
        jamb = ~hole & (np.abs(x) < r0 + 0.3) & (np.abs(x) >= r0) & (y < 4.0) & (z > 0.6 - 0.25 * (i + 1)) & (z < 0.7)
        s.recolor(F(s, ring | jamb), rgb("stone", stone_fn(c, 0.35, 0.35, 903 + i)))
    s.carve(F(s, (x * x + (y - 4.0) ** 2 < 2.9 ** 2) & ~(x * x + (y - 4.0) ** 2 < 2.0 ** 2) & (y >= 4.0) & (z >= 0.55)))
    s.put(F(s, hole & (y < 0.06) & (np.abs(z) < 0.6)), pack("stone", STONE_PALE))
    # three lancets of dark glass above the door
    for lx, h0 in ((-1.4, 7.4), (0.0, 7.8), (1.4, 7.4)):
        lan = pointed_arch(x - lx, y, 0.32, h0 - 0.3) & (y > 6.9 + (0.4 if lx else 0.0)) & (y < h0 + 0.5)
        s.carve(F(s, lan & (np.abs(z) < 0.7)))
        s.put(F(s, lan & (np.abs(z) < 0.05)), rgb("glow", lambda X, Y, Z, i, j, k: shade(GLASS_DARK, 0.9 + 0.2 * hash3(i // 2, j // 2, k, 905))))
    # the academy mark in relief over the door, parchment-pale stone (never glowing)
    mk = ordan_mark(x, y - 7.0 + 0.9, r=0.38, w=0.13, stem=0.62, dia=0.16) & (z >= 0.6) & (z < 0.72)
    s.put(F(s, mk & (y > 5.6)), pack("stone", STONE_PALE))
    s.put(F(s, (np.abs(x) < W) & (z > -0.7) & (z < 0.75) & (y >= 9.6) & (y < 10.0)), pack("stone", STONE_DARK))


def hub_gate(s):
    """The arrival arch: 6 m wide, 6.5 m tall, a round opening 4 m wide (the academy ward's lattice shimmers in it
    when you arrive)."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 3.0) & (np.abs(z) < 0.5) & (y < 6.0)), rgb("stone", stone_fn(STONE_WARM, 0.7, 0.35, 911, damp=0.8, moss=0.4)))
    hole = round_arch(x, y, 2.0, 3.4)
    s.carve(F(s, hole & (np.abs(z) < 0.8)))
    ring = ~hole & (x * x + (y - 3.4) ** 2 < 2.45 ** 2) & (y >= 3.4)
    s.recolor(F(s, ring), rgb("stone", stone_fn(STONE_DARK, 0.35, 0.35, 912)))
    s.put(F(s, (np.abs(x) < 3.2) & (np.abs(z) < 0.62) & (y >= 6.0) & (y < 6.5)), pack("stone", STONE_DARK))
    key = (np.abs(x) < 0.3 - (y - 5.4) * 0.05) & (y >= 5.4) & (y < 6.0) & (np.abs(z) < 0.58)
    s.put(F(s, key), pack("stone", STONE_PALE))
    s.put(F(s, hole & (y < 0.06) & (np.abs(z) < 0.5)), pack("stone", STONE_PALE))


def _gable(s, base, h, seed):
    x, y, z = s.grids()
    tri = (np.abs(x) < base / 2 * (1.0 - y / h)) & (np.abs(z) < THICK / 2) & (y < h)
    s.put(F(s, tri), rgb("stone", stone_fn(STONE, 0.8, 0.4, seed, grime_top=h)))
    edge = tri & (np.abs(x) > base / 2 * (1.0 - y / h) - 0.4)
    s.recolor(F(s, edge), pack("stone", STONE_DARK))
    # a row of small dark lancets (a loft's vents)
    for lx in np.arange(-base / 2 + base / 4, base / 2 - base / 4 + 0.01, base / 4 if base > 14 else base / 3):
        hv = h * 0.35
        if abs(lx) > base / 2 * (1 - (hv + 1.0) / h) - 0.6:
            continue
        lan = pointed_arch(x - lx, y - hv, 0.22, 0.6) & (y > hv) & (y < hv + 1.2)
        s.carve(F(s, lan & (np.abs(z) < 0.5)))
        s.put(F(s, lan & (np.abs(z) < 0.05)), pack("glow", GLASS_DARK))


def hub_gable_l(s):
    _gable(s, 30.0, 8.66, 921)


def hub_gable_m(s):
    _gable(s, 24.0, 6.93, 922)


def hub_gable_s(s):
    _gable(s, 12.0, 4.2, 923)


def _roof(s, L, seed):
    """A slab of slate roof, 4 m along the ridge (x), L down the slope (+z from the ridge), 0.35 thick: slate courses on
    top, timber boards underneath (what the hall shows from inside), a ridge roll at z = 0."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 2.0) & (z >= 0.0) & (z < L) & (y >= 0.1) & (y < 0.35)), rgb("stone", lambda X, Y, Z, i, j, k: shade(
        SLATE, np.where(np.mod(Z, 0.4) < 0.1, 0.78, 0.92 + 0.16 * hash3(np.floor((X + np.mod(np.floor(Z / 0.4), 2) * 0.25) / 0.5).astype(np.int64),
                                                                      np.floor(Z / 0.4).astype(np.int64), 0, seed)))))
    s.put(F(s, (np.abs(x) < 2.0) & (z >= 0.0) & (z < L) & (y < 0.1)), G.planks("wood", OAK_DARK, along=2, width=0.3, var=0.08, seed=seed + 1, vs=0.1))
    s.put(F(s, (np.abs(x) < 2.0) & (z < 0.3) & (y >= 0.35) & (y < 0.5)), pack("stone", SLATE_DARK))
    # moss and lichen near the eaves
    s.recolor(F(s, (np.abs(x) < 2.0) & (z > L - 1.2) & (y >= 0.3) & (vnoise(x, 0.0, z, 0.6, seed + 2) > 0.62)), pack("stone", (0.20, 0.23, 0.18)))


def hub_roof_l(s):
    _roof(s, 18.3, 931)


def hub_roof_m(s):
    _roof(s, 14.9, 932)


def hub_roof_s(s):
    _roof(s, 8.1, 933)


def hub_ceiling(s):
    """A flat 4 x 4 m slab of timber-and-lead roof (the vestibule's)."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 2.0) & (np.abs(z) < 2.0) & (y < 0.12)), G.planks("wood", OAK_DARK, along=2, width=0.25, seed=941, vs=0.1))
    s.put(F(s, (np.abs(x) < 2.0) & (np.abs(z) < 2.0) & (y >= 0.12) & (y < 0.3)), pack("stone", SLATE_DARK))
    for bx in (-1.0, 1.0):
        s.put(F(s, (np.abs(x - bx) < 0.12) & (np.abs(z) < 2.0) & (y >= -0.25) & (y < 0.0)), G.grain("wood", OAK_DARK, along=2, seed=942))


def hub_stair(s):
    """A 4 m section of the hall's steps: 6 risers of 0.16 m, treads 1 m, climbing toward -z (north) to 0.96 m; worn
    paler in the middle of each tread."""
    x, y, z = s.grids()
    idx = np.floor(-z)
    top = (idx + 1) * 0.16
    body = (np.abs(x) < 2.0) & (z < 0.0) & (z >= -6.0) & (y < top)
    s.put(F(s, body), rgb("stone", lambda X, Y, Z, i, j, k: shade(STONE_WARM, (0.92 + 0.12 * hash3(np.floor((X + 2) / 1.0).astype(np.int64), np.floor(-Z).astype(np.int64), 0, 951))
                                                                 * np.where(np.mod(-Z, 1.0) < 0.1, 0.8, 1.0) * np.where((np.abs(X) < 1.2) & (Y > (np.floor(-Z) + 1) * 0.16 - 0.06), 1.08, 1.0))))


def hub_stair_cheek(s):
    """A cheek wall beside the steps: a sloping parapet 1 m wide from the court up to the hall's podium, a block at its
    foot that carries a brazier."""
    x, y, z = s.grids()
    t = np.clip(-z / 6.0, 0, 1)
    top = 0.96 * t + 0.9
    body = (np.abs(x) < 0.5) & (z < 0.0) & (z >= -6.0) & (y < top)
    s.put(F(s, body), rgb("stone", stone_fn(STONE, 0.7, 0.35, 961, along="z", damp=0.8, moss=0.4)))
    s.put(F(s, body & (y >= top - 0.15)), pack("stone", STONE_DARK))
    blk = (np.abs(x) < 0.6) & (z < 0.6) & (z >= -0.6) & (y < 1.2)
    s.put(F(s, blk), rgb("stone", stone_fn(STONE_WARM, 0.6, 0.4, 962, along="z", damp=0.8)))
    s.put(F(s, blk & (y >= 1.1)), pack("stone", STONE_DARK))


def hub_beam(s):
    """A tie beam of dark oak across the great hall (30 m) with carved brackets at its ends."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 15.0) & (np.abs(z) < 0.25) & (np.abs(y) < 0.25)), G.grain("wood", OAK_DARK, along=0, seed=971))
    for sx in (-1, 1):
        br = (np.abs(z) < 0.2) & (sx * x > 13.4) & (sx * x < 15.0) & (y < -0.25) & (y > -0.25 - (sx * x - 13.4) * 0.9)
        s.put(F(s, br), G.grain("wood", OAK_DARK, along=1, seed=972))
    for k in range(-6, 7, 2):
        s.put(F(s, (np.abs(x - k * 2.0) < 0.06) & (np.abs(z) < 0.27) & (np.abs(y) < 0.27)), pack("iron", IRON))


def hub_duel_arch(s):
    """The duel arch: free-standing, 7 m wide, 9 m tall, two piers and a round arch 4.2 m wide; the academy mark on the
    keystone. Its grille (hub_grille) closes it until a duel is found; then the academy's lattice light fills it."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 3.5) & (np.abs(z) < 0.7) & (y < 8.4)), rgb("stone", stone_fn(STONE_WARM, 0.7, 0.35, 981, damp=0.6)))
    hole = round_arch(x, y, 2.1, 4.9)
    s.carve(F(s, hole & (np.abs(z) < 1.0)))
    ring = ~hole & (x * x + (y - 4.9) ** 2 < 2.7 ** 2) & (y >= 4.9)
    s.recolor(F(s, ring), rgb("stone", stone_fn(STONE_DARK, 0.3, 0.3, 982)))
    s.put(F(s, (np.abs(x) < 3.75) & (np.abs(z) < 0.85) & (y >= 8.4) & (y < 9.0)), pack("stone", STONE_DARK))
    s.put(F(s, (np.abs(x) < 3.75) & (np.abs(z) < 0.85) & (y < 0.4)), pack("stone", STONE_DARK))
    key = (np.abs(x) < 0.42) & (y >= 7.0) & (y < 7.75) & (np.abs(z) < 0.78)
    s.put(F(s, key), pack("stone", STONE_PALE))
    mk = ordan_mark(x, y - 7.2, r=0.16, w=0.06, stem=0.3, dia=0.07) & (np.abs(z) >= 0.78) & (np.abs(z) < 0.84)
    s.put(F(s, mk), pack("bronze", BRASS))
    # brass bands on the piers at hand height: "you can use this"
    for sx in (-1, 1):
        band = (np.abs(x - sx * 2.8) < 0.72) & (np.abs(z) < 0.74) & (y >= 1.3) & (y < 1.42)
        s.put(F(s, band), pack("bronze", BRASS))


def hub_grille(s):
    """The iron grille in the duel arch (4.2 m wide, to 7 m): bars and two cross rails, a brass boss in the middle."""
    x, y, z = s.grids()
    hole = round_arch(x, y, 2.1, 4.9) & (y >= 0.4)
    bars = hole & (np.abs(z) < 0.04) & ((np.abs(np.mod(x + 2.1, 0.3) - 0.15) < 0.035) | (np.abs(y - 2.2) < 0.05) | (np.abs(y - 4.6) < 0.05))
    s.put(F(s, bars), rgb("iron", lambda X, Y, Z, i, j, k: shade(IRON, 0.85 + 0.3 * hash3(i, j // 3, k, 991))))
    s.put(F(s, (x * x + (y - 2.2) ** 2 < 0.22 ** 2) & (np.abs(z) < 0.08)), pack("bronze", BRASS))


# ====================================================================== props

def hub_bench(s):
    """A bench: an oak seat (0.45 m) on two stone supports, 2 m long."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 1.0) & (np.abs(z) < 0.22) & (y >= 0.38) & (y < 0.46)), G.planks("wood", OAK, along=0, width=0.14, seed=1001, vs=0.05))
    for sx in (-0.75, 0.75):
        s.put(F(s, (np.abs(x - sx) < 0.12) & (np.abs(z) < 0.2) & (y < 0.38)), rgb("stone", plain_fn(STONE, 0.05, 0.2, 1002)))


def hub_lamp(s):
    """A lamp post: a black iron post 3.1 m on a stone foot, a lantern cage with warm glass at the top (the game puts the
    light in it)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    s.put(F(s, (np.maximum(np.abs(x), np.abs(z)) < 0.2) & (y < 0.3)), rgb("stone", plain_fn(STONE_DARK, 0.05, 0.2, 1011)))
    s.put(F(s, (d < 0.06) & (y >= 0.3) & (y < 2.75)), pack("iron", IRON))
    s.put(F(s, (d < 0.1) & (y >= 0.3) & (y < 0.5)), pack("iron", IRON))
    cage = (np.maximum(np.abs(x), np.abs(z)) < 0.16) & (y >= 2.75) & (y < 3.15)
    post = cage & (np.abs(np.abs(x) - 0.14) < 0.025) & (np.abs(np.abs(z) - 0.14) < 0.025)
    s.put(F(s, cage & ~post & (np.maximum(np.abs(x), np.abs(z)) > 0.12)), pack("ember", WINDOW_DIM))
    s.put(F(s, post), pack("iron", IRON))
    s.put(F(s, (np.maximum(np.abs(x), np.abs(z)) < 0.22 - (y - 3.15) * 0.6) & (y >= 3.15) & (y < 3.4)), pack("iron", IRON))
    s.put(F(s, (np.maximum(np.abs(x), np.abs(z)) < 0.2) & (y >= 2.72) & (y < 2.77)), pack("iron", IRON))
    s.put(F(s, (d < 0.035) & (y >= 2.82) & (y < 3.0)), pack("ember", FLAME))


def hub_brazier(s):
    """A brazier on a stone block: an iron bowl on three legs, a bed of embers (the game adds the flame and its light;
    no sparks: environment bar gate 7)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    for k in range(3):
        a = k * 2 * math.pi / 3
        s.put(s.seg_mask((math.sin(a) * 0.38, 0.0, math.cos(a) * 0.38), (math.sin(a) * 0.22, 0.75, math.cos(a) * 0.22), 0.04), pack("iron", IRON))
    bowl = (d < 0.22 + (y - 0.7) * 0.9) & (y >= 0.7) & (y < 1.05) & ~((d < 0.17 + (y - 0.75) * 0.9) & (y >= 0.75))
    s.put(F(s, bowl), rgb("iron", lambda X, Y, Z, i, j, k: shade(IRON, 0.85 + 0.3 * hash3(i, j, k, 1021))))
    s.put(F(s, (d < 0.17 + (y - 0.75) * 0.9) & (y >= 0.75) & (y < 0.95)), rgb("ember", lambda X, Y, Z, i, j, k: np.where(
        (hash3(i // 2, j, k // 2, 1022) > 0.5)[:, None], np.asarray(FORGE, np.float32)[None, :], np.asarray((0.25, 0.08, 0.04), np.float32)[None, :])))


def hub_waystand(s):
    """The Waystand: an iron post 3.4 m with five arms, each pointing at a place's door (in the game's frame: placed at
    plan (-4.5, 6.5) with no turn), each carrying a small hooded lamp and a little banner with the place's emblem."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    s.put(F(s, (np.maximum(np.abs(x), np.abs(z)) < 0.35) & (y < 0.35)), rgb("stone", plain_fn(STONE_DARK, 0.05, 0.2, 1031)))
    s.put(F(s, (d < 0.08) & (y >= 0.35) & (y < 3.4)), pack("iron", IRON))
    s.put(s.sphere_mask((0, 3.45, 0), 0.12), pack("bronze", BRASS))
    here = np.array([-4.5, 6.5])
    for k, (name, tgt) in enumerate((("book", (-13, 8)), ("flask", (13, 8)), ("academy", (0, 19)), ("wands", (-10, -3)), ("wand", (10, -3)))):
        dv = np.array(tgt, float) - here
        dv /= np.linalg.norm(dv)
        gx, gz = dv[0], -dv[1]           # plan -> game frame
        ay = 2.4 + 0.22 * k
        L = 0.85
        s.put(s.seg_mask((0, ay, 0), (gx * L, ay, gz * L), 0.035), pack("iron", IRON))
        # the hooded lamp at the arm's end
        lx, lz = gx * L, gz * L
        s.put(s.sphere_mask((lx, ay - 0.12, lz), 0.07), pack("ember", WINDOW_DIM))
        s.put(F(s, (np.sqrt((x - lx) ** 2 + (z - lz) ** 2) < 0.11 - (y - ay + 0.04) * 0.5) & (y >= ay - 0.06) & (y < ay + 0.08)), pack("iron", IRON))
        # the little banner hanging under the arm, its face across the arm
        px, pz = -gz, gx                   # across
        u = (x - gx * 0.45) * px + (z - gz * 0.45) * pz
        w = (x - gx * 0.45) * gx + (z - gz * 0.45) * gz
        ban = (np.abs(w) < 0.22) & (np.abs(u) < 0.015) & (y < ay - 0.05) & (y >= ay - 0.62)
        emb = emblem(name, w, y - (ay - 0.33), 0.12)
        s.put(F(s, ban & ~emb), pack("cloth", LIVERY))
        s.put(F(s, ban & emb), pack("cloth", PARCH))


def _banner(name):
    def fn(s):
        """A banner on an iron rod with a wall bracket: slate-indigo cloth, the emblem in parchment, three tails. The wall's
        face at z = 0; the rod at 4.2 m, the cloth to 1.6 m."""
        x, y, z = s.grids()
        s.put(F(s, (np.abs(x) < 0.65) & (np.abs(y - 4.2) < 0.05) & (z >= 0.12) & (z < 0.22)), pack("iron", IRON))
        for sx in (-0.6, 0.6):
            s.put(F(s, (np.abs(x - sx) < 0.05) & (np.abs(y - 4.2) < 0.05) & (z >= 0.0) & (z < 0.17)), pack("iron", IRON))
        tail = 1.6 + 0.3 * np.clip(1.0 - np.abs(np.mod(x + 0.5, 1.0 / 3.0) - 1.0 / 6.0) / (1.0 / 6.0), 0, 1)
        cloth = (np.abs(x) < 0.5) & (y >= tail) & (y < 4.15) & (z >= 0.15) & (z < 0.2)

        def col(X, Y, Z, i, j, k):
            c = shade(LIVERY, 0.93 + 0.07 * np.cos(X * 20.0))
            c[(np.abs(X) > 0.42) | (Y > 4.0)] *= 0.72
            mk = emblem(name, X, Y - 3.0, 0.3)
            c[mk] = np.asarray(PARCH, np.float32) * (0.92 + 0.06 * np.cos(X[mk] * 20.0))[:, None]
            return c
        s.put(F(s, cloth), rgb("cloth", col))
    return fn


def hub_lectern(s):
    """The spellbook's lectern: a heavy oak lectern 1.15 m with brass fittings (it can be used), the great book open on
    it: thick parchment pages with illegible lines and a drawn glyph-like sketch of nothing in particular, brass corners
    and clasps, a ribbon."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.32) & (np.abs(z) < 0.28) & (y < 0.1)), G.grain("wood", OAK_DARK, along=0, seed=1041))
    s.put(F(s, (np.abs(x) < 0.09) & (np.abs(z) < 0.09) & (y < 1.0)), G.grain("wood", OAK, along=1, seed=1042))
    for yy in (0.25, 0.85):
        s.put(F(s, (np.abs(x) < 0.11) & (np.abs(z) < 0.11) & (np.abs(y - yy) < 0.03)), pack("bronze", BRASS))
    ytop = 1.05 + (0.25 - z) * 0.35
    desk = (np.abs(x) < 0.42) & (np.abs(z) < 0.27) & (y >= ytop - 0.1) & (y < ytop) & (y < 1.25)
    s.put(F(s, desk), G.planks("wood", OAK, along=0, width=0.12, seed=1043, vs=0.025))
    s.put(F(s, desk & ((np.abs(x) > 0.38) | (np.abs(z) > 0.23))), pack("bronze", BRASS_DARK))
    # the book: a leather cover a little bigger than its pages, the pages thick and curved up from the spine
    cov = (np.abs(x) < 0.4) & (np.abs(z) < 0.24) & (y >= ytop) & (y < ytop + 0.025)
    s.put(F(s, cov), pack("cloth", (0.28, 0.16, 0.12)))
    bulge = 0.05 * np.clip(1.0 - np.abs(np.abs(x) - 0.2) / 0.2, 0, 1)
    page = (np.abs(x) < 0.37) & (np.abs(x) > 0.015) & (np.abs(z) < 0.21) & (y >= ytop + 0.025) & (y < ytop + 0.05 + bulge)
    s.put(F(s, page), pack("plaster", PARCH))
    row = np.floor((z + 0.21) / 0.03)
    lines = page & (y >= ytop + 0.03 + bulge) & (np.mod(row, 2) == 1) & (np.abs(x) > 0.05) & (np.abs(x) < 0.34) & \
        (hash3(row.astype(np.int64), np.floor(x / 0.04).astype(np.int64), 0, 1044) < 0.72)
    s.put(F(s, lines), pack("plaster", INK))
    for cx in (-0.4, 0.4):
        for cz in (-0.24, 0.24):
            s.put(F(s, (np.abs(x - cx) < 0.04) & (np.abs(z - cz) < 0.04) & (y >= ytop) & (y < ytop + 0.04)), pack("bronze", BRASS))
    s.put(F(s, (np.abs(x) < 0.012) & (z > 0.0) & (z < 0.32) & (y >= ytop + 0.03) & (y < ytop + 0.06)), pack("cloth", (0.35, 0.12, 0.10)))


def hub_shelf(s):
    """A bookcase 3 m wide, 3.2 m tall, 0.45 deep, against a wall (back at z = 0): five shelves of books with illegible
    spines (bands and dots, no letters), some leaning, a gap, a scroll bundle."""
    x, y, z = s.grids()
    frame = (np.abs(x) < 1.5) & (z >= 0.0) & (z < 0.45) & (y < 3.2)
    inner = (np.abs(x) < 1.42) & (z >= 0.03) & (y >= 0.12) & (y < 3.1)
    s.put(F(s, frame & ~inner), G.grain("wood", OAK_DARK, along=1, seed=1051))
    rng = np.random.default_rng(1052)
    pal = [(0.30, 0.14, 0.11), (0.17, 0.20, 0.24), (0.28, 0.24, 0.15), (0.20, 0.24, 0.18), (0.33, 0.27, 0.22), (0.15, 0.13, 0.12)]
    for k in range(5):
        y0 = 0.12 + k * 0.6
        s.put(F(s, (np.abs(x) < 1.42) & (z >= 0.03) & (z < 0.45) & (y >= y0 - 0.04) & (y < y0)), G.grain("wood", OAK_DARK, along=0, seed=1053 + k))
        bx = -1.4
        while bx < 1.38:
            w = rng.uniform(0.04, 0.09)
            if rng.random() < 0.06:
                bx += 0.2
                continue
            h = rng.uniform(0.3, 0.5)
            d = rng.uniform(0.25, 0.38)
            c = np.asarray(pal[rng.integers(0, len(pal))], np.float32) * rng.uniform(0.85, 1.15)
            bk = (x >= bx) & (x < min(bx + w, 1.4)) & (z >= 0.45 - d) & (z < 0.43) & (y >= y0) & (y < y0 + h)
            s.put(F(s, bk), pack("cloth", c))
            s.put(F(s, bk & (np.abs(y - (y0 + h * 0.75)) < 0.012) & (z > 0.41)), pack("bronze", BRASS_DARK))
            bx += w + 0.004
    s.put(s.seg_mask((-1.2, 2.55, 0.3), (-0.8, 2.55, 0.3), 0.05), pack("plaster", PARCH))


def hub_candelabrum(s):
    """A standing iron candelabrum 2.1 m: a tripod foot, a shaft, three branches with cream candles (the game lights
    them)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    for k in range(3):
        a = k * 2 * math.pi / 3
        s.put(s.seg_mask((math.sin(a) * 0.3, 0.0, math.cos(a) * 0.3), (0, 0.25, 0), 0.03), pack("iron", IRON))
    s.put(F(s, (d < 0.035) & (y >= 0.2) & (y < 1.75)), pack("iron", IRON))
    for sx in (-0.3, 0.0, 0.3):
        s.put(s.seg_mask((0, 1.6, 0), (sx, 1.78, 0), 0.025), pack("iron", IRON))
        s.put(F(s, (np.sqrt((x - sx) ** 2 + z * z) < 0.06) & (y >= 1.76) & (y < 1.8)), pack("iron", IRON))
        s.put(F(s, (np.sqrt((x - sx) ** 2 + z * z) < 0.03) & (y >= 1.8) & (y < 2.0)), pack("plaster", CANDLE))
        s.put(F(s, (np.sqrt((x - sx) ** 2 + z * z) < 0.016) & (y >= 2.0) & (y < 2.06)), pack("ember", FLAME))


def hub_dais(s):
    """A queue dais: a stone circle 3 m across, 0.14 m high, a brass ring inlaid near its edge and twelve rune grooves; a
    ring of twelve iron candle cups on short stone posts round it (the game lights one as each second of the wait goes:
    a slow clock, never an hourglass)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    ang = np.arctan2(x, z)
    s.put(F(s, (d < 1.5) & (y < 0.14)), rgb("stone", lambda X, Y, Z, i, j, k: shade(STONE_PALE, 0.9 + 0.1 * vnoise(X, 0, Z, 0.5, 1061))))
    s.put(F(s, (np.abs(d - 1.3) < 0.04) & (y >= 0.1) & (y < 0.14)), pack("bronze", BRASS))
    groove = (np.abs(np.mod(ang / (2 * math.pi) * 12.0, 1.0) - 0.5) < 0.06) & (d > 0.55) & (d < 1.15) & (y >= 0.11)
    s.carve(F(s, groove & (y < 0.14)))
    s.put(F(s, (d < 0.35) & (y >= 0.1) & (y < 0.14)), pack("stone", STONE_DARK))
    for k in range(12):
        a = k * 2 * math.pi / 12
        px, pz = math.sin(a) * 1.75, math.cos(a) * 1.75
        dd = np.sqrt((x - px) ** 2 + (z - pz) ** 2)
        s.put(F(s, (dd < 0.07) & (y < 0.5)), pack("stone", STONE_DARK))
        cup = (dd < 0.09) & (y >= 0.5) & (y < 0.58) & ~((dd < 0.06) & (y >= 0.53))
        s.put(F(s, cup), pack("iron", IRON))
        s.put(F(s, (dd < 0.04) & (y >= 0.53) & (y < 0.6)), pack("plaster", CANDLE))


def hub_seal(s):
    """The wax seal on the ranked dais (until it opens): a dark red disc with the academy mark pressed in it."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    disc = (d < 0.34 + 0.02 * np.sin(np.arctan2(x, z) * 9)) & (y < 0.06)
    s.put(F(s, disc), pack("cloth", WAX))
    mk = ordan_mark(x, -z + 0.05, r=0.12, w=0.04, stem=0.2, dia=0.05) & (y >= 0.04)
    s.carve(F(s, mk & disc))


def hub_board(s):
    """The duel board: a slate 6 x 3.2 m in an oak frame with brass corners, on the wall (face at z = 0). Every live duel
    is a pair of chalk sigils (filled emblems, never letters), with chalk ticks between them."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 3.0) & (y >= 1.0) & (y < 4.2) & (z >= 0.0) & (z < 0.08)), rgb("stone", plain_fn(SLATE_BOARD, 0.06, 0.4, 1071)))
    fr = (np.abs(x) < 3.15) & (y >= 0.85) & (y < 4.35) & (z >= 0.0) & (z < 0.14) & ~((np.abs(x) < 3.0) & (y >= 1.0) & (y < 4.2))
    s.put(F(s, fr), G.grain("wood", OAK_DARK, along=0, seed=1072))
    for cx in (-3.08, 3.08):
        for cy in (0.92, 4.28):
            s.put(F(s, (np.abs(x - cx) < 0.12) & (np.abs(y - cy) < 0.12) & (z >= 0.1) & (z < 0.16)), pack("bronze", BRASS))
    names = ["elements", "forces", "mind", "lifedeath", "meta", "book", "flask", "wands"]
    rng = np.random.default_rng(1073)
    for r in range(4):
        for c in range(2):
            cy = 3.7 - r * 0.78
            cx = -1.6 + c * 3.2
            a, b = rng.choice(len(names), 2, replace=False)
            for k, nm in ((0, names[a]), (1, names[b])):
                m = emblem(nm, x - (cx - 0.55 + 1.1 * k), y - cy, 0.2) & (z >= 0.08) & (z < 0.1)
                s.put(F(s, m), pack("plaster", CHALK))
            ticks = (np.abs(y - cy) < 0.03) & (np.abs(x - cx) < 0.22) & (np.mod(np.floor((x - cx) / 0.05), 2) == 0) & (z >= 0.08) & (z < 0.1)
            s.put(F(s, ticks), pack("plaster", CHALK))
    s.put(F(s, (np.abs(x) < 2.6) & (np.abs(y - 0.92) < 0.04) & (z >= 0.12) & (z < 0.22)), G.grain("wood", OAK, along=0, seed=1074))


def hub_pool(s):
    """The seeing pool: a round basin of dark stone 5 m across, its rim 0.55 m high, the water drawn by the game."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    rim = (d < 2.5) & (y < 0.55) & ((d > 2.1) | (y < 0.12))
    s.put(F(s, rim), rgb("stone", stone_fn(STONE_DARK, 0.6, 0.3, 1081, along="xz")))
    s.put(F(s, (d < 2.55) & (d > 2.05) & (y >= 0.48) & (y < 0.55)), pack("marble", (0.55, 0.55, 0.56)))
    s.put(F(s, (d < 2.1) & (y >= 0.12) & (y < 0.16)), pack("stone", (0.06, 0.07, 0.09)))
    for k in range(8):
        a = k * math.pi / 4
        px, pz = math.sin(a) * 2.3, math.cos(a) * 2.3
        s.put(F(s, (np.sqrt((x - px) ** 2 + (z - pz) ** 2) < 0.08) & (y >= 0.55) & (y < 0.58)), pack("bronze", BRASS))


def hub_dummy(s):
    """A practice dummy: a sack body stuffed with straw on a stout post, a cross-arm, a round sack head (bareheaded:
    never a wizard's silhouette), patched and scorched."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.07) & (np.abs(z) < 0.07) & (y < 1.85)), G.grain("wood", OAK, along=1, seed=1091))
    s.put(F(s, (np.abs(x) < 0.35) & (np.abs(z) < 0.35) & (y < 0.08)), G.planks("wood", OAK_DARK, along=0, width=0.14, seed=1092, vs=0.05))
    s.put(s.seg_mask((-0.55, 1.35, 0), (0.55, 1.35, 0), 0.05), G.grain("wood", OAK, along=0, seed=1093))
    body = (x * x / 0.24 ** 2 + z * z / 0.17 ** 2 + ((y - 1.15) / 0.42) ** 2 < 1.0)

    def sack(X, Y, Z, i, j, k):
        c = shade(SACK, 0.9 + 0.15 * vnoise(X, Y, Z, 0.15, 1094))
        st = (np.abs(np.mod(Y, 0.2) - 0.1) < 0.02) & (hash3(i // 2, 0, k // 2, 1095) < 0.5)
        c[st] *= 0.75
        burn = vnoise(X, Y, Z, 0.2, 1096) > 0.7
        c[burn] = np.asarray((0.15, 0.12, 0.1), np.float32)
        return c
    s.put(F(s, body), rgb("cloth", sack))
    s.put(s.sphere_mask((0, 1.72, 0), 0.16), rgb("cloth", sack))
    s.put(F(s, (np.abs(y - 1.53) < 0.03) & (np.sqrt(x * x + z * z) < 0.1)), pack("cloth", (0.3, 0.24, 0.16)))
    straw = (np.abs(y - 0.73) < 0.05) & (np.sqrt(x * x + z * z) < 0.18) & (hash3(np.floor(x / 0.05).astype(np.int64), 0, np.floor(z / 0.05).astype(np.int64), 1097) < 0.6)
    s.put(F(s, straw), pack("straw", STRAW))


def hub_target(s):
    """A straw target: a round boss of bound straw 1.2 m across on a wooden easel, a cloth patch pinned at its middle
    (no painted rings)."""
    x, y, z = s.grids()
    cy = 1.25
    d = np.sqrt(x * x + (y - cy) ** 2)
    boss = (d < 0.6) & (np.abs(z) < 0.16 * np.sqrt(np.clip(1 - (d / 0.62) ** 2, 0, 1)) + 0.04)
    s.put(F(s, boss), rgb("straw", lambda X, Y, Z, i, j, k: shade(STRAW, 0.82 + 0.28 * hash3(i, j // 3, k, 1101))))
    bands = boss & (np.abs(np.sqrt(x * x + (y - cy) ** 2) - np.array(0.3)) < 0.02)
    s.put(F(s, bands), pack("straw", (0.45, 0.36, 0.2)))
    s.put(F(s, (np.abs(x) < 0.16) & (np.abs(y - cy) < 0.16) & (z > 0.16) & (z < 0.22)), pack("cloth", (0.42, 0.30, 0.22)))
    for sx in (-0.45, 0.45):
        s.put(s.seg_mask((sx, 0.0, -0.3), (sx * 0.6, 1.9, -0.05), 0.045), G.grain("wood", OAK, along=1, seed=1102))
    s.put(s.seg_mask((0, 0.0, -0.75), (0, 1.5, -0.2), 0.04), G.grain("wood", OAK, along=1, seed=1103))


def hub_barrel(s):
    """A barrel 0.9 m with iron hoops (water for the yard; wood that breaks into staves)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    r = 0.3 + 0.05 * np.sin(np.clip(y / 0.9, 0, 1) * math.pi)
    body = (d < r) & (y < 0.9)
    ang = np.arctan2(x, z)
    s.put(F(s, body), rgb("wood", lambda X, Y, Z, i, j, k: shade(OAK, 0.85 + 0.25 * hash3(np.floor((np.arctan2(X, Z) + math.pi) / 0.35).astype(np.int64), 0, 0, 1111)) *
                                                          np.where(np.mod((np.arctan2(X, Z) + math.pi), 0.35) < 0.05, 0.7, 1.0)[:, None]))
    for hy in (0.12, 0.78):
        s.put(F(s, body & (np.abs(y - hy) < 0.035) & (d > r - 0.03)), pack("iron", IRON))
    s.put(F(s, (d < r - 0.04) & (y >= 0.86)), pack("wood", OAK_DARK))
    _ = ang


def hub_crate(s):
    """A crate 0.8 m of oak boards with darker battens."""
    x, y, z = s.grids()
    box = (np.abs(x) < 0.4) & (np.abs(z) < 0.4) & (y < 0.8)
    s.put(F(s, box), G.planks("wood", OAK, along=0, width=0.13, seed=1121, vs=0.05))
    bat = box & ((np.abs(x) > 0.33) | (np.abs(z) > 0.33)) & ((y < 0.07) | (y > 0.73) | (np.abs(np.abs(x) - np.abs(z)) < 0.05))
    s.put(F(s, bat), pack("wood", OAK_DARK))


def hub_staves(s):
    """A rack of practice staves: an oak A-frame 2 m long with eight staves leaning in it."""
    x, y, z = s.grids()
    for sx in (-0.95, 0.95):
        s.put(s.seg_mask((sx, 0, -0.3), (sx, 1.3, 0), 0.04), G.grain("wood", OAK_DARK, along=1, seed=1131))
        s.put(s.seg_mask((sx, 0, 0.3), (sx, 1.3, 0), 0.04), G.grain("wood", OAK_DARK, along=1, seed=1132))
    s.put(s.seg_mask((-1.0, 1.25, 0), (1.0, 1.25, 0), 0.04), G.grain("wood", OAK_DARK, along=0, seed=1133))
    s.put(s.seg_mask((-1.0, 0.25, 0), (1.0, 0.25, 0), 0.035), G.grain("wood", OAK_DARK, along=0, seed=1134))
    for k in range(8):
        sx = -0.8 + k * 0.23
        s.put(s.seg_mask((sx, 0.05, 0.25), (sx + 0.05, 1.7, 0.02), 0.025), pack("wood", (0.46, 0.35, 0.22)))


def hub_trough(s):
    """A stone water trough 1.8 m (the yard's water; the game draws the water)."""
    x, y, z = s.grids()
    outer = (np.abs(x) < 0.9) & (np.abs(z) < 0.35) & (y < 0.6)
    inner = (np.abs(x) < 0.78) & (np.abs(z) < 0.23) & (y >= 0.12)
    s.put(F(s, outer & ~inner), rgb("stone", stone_fn(STONE, 0.6, 0.3, 1141, damp=1.0, moss=0.5)))


def hub_screen(s):
    """A wooden screen 2 m wide, 1.8 m tall on two feet (light cover; it splinters)."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 1.0) & (np.abs(z) < 0.04) & (y >= 0.15) & (y < 1.8)), G.planks("wood", OAK, along=1, width=0.2, seed=1151, vs=0.05))
    for sx in (-0.85, 0.85):
        s.put(F(s, (np.abs(x - sx) < 0.06) & (np.abs(z) < 0.35) & (y < 0.12)), G.grain("wood", OAK_DARK, along=2, seed=1152))
        s.put(F(s, (np.abs(x - sx) < 0.06) & (np.abs(z) < 0.07) & (y < 1.8)), G.grain("wood", OAK_DARK, along=1, seed=1153))
    s.put(F(s, (np.abs(x) < 1.0) & (np.abs(z) < 0.06) & (np.abs(y - 1.0) < 0.05)), G.grain("wood", OAK_DARK, along=0, seed=1154))


def hub_yard_wall(s):
    """The practice yard's wall: a bay 4 m long, 1.8 m tall, 0.5 thick, rough stone with a flat coping, old scorch marks."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 2.0) & (np.abs(z) < 0.25) & (y < 1.8)), rgb("stone", stone_fn(STONE_WARM, 0.5, 0.3, 1161, damp=1.0, moss=0.6)))
    s.put(F(s, (np.abs(x) < 2.0) & (np.abs(z) < 0.32) & (y >= 1.65) & (y < 1.8)), pack("stone", STONE_DARK))
    scorch = (vnoise(x, y, z, 0.35, 1162) > 0.72) & (y > 0.4) & (y < 1.6)
    s.recolor(F(s, scorch & (np.abs(x) < 2.0)), pack("stone", (0.16, 0.15, 0.15)))


def hub_door_leaf(s):
    """A closed oak door 2.4 x 3.4 m (round head), iron straps, a brass ring pull (brass: you can use this): the doors
    of places that are not open yet."""
    x, y, z = s.grids()
    leaf = round_arch(x, y, 1.18, 2.2) & (np.abs(z) < 0.06)
    s.put(F(s, leaf), G.planks("wood", OAK_DARK, along=1, width=0.2, seed=1171, vs=0.05))
    for yy in (0.5, 1.7, 2.8):
        s.put(F(s, leaf & (np.abs(y - yy) < 0.04) & (z > 0.0) & (np.abs(x) < 1.1)), pack("iron", IRON))
    s.put(F(s, leaf & (np.abs(x) < 0.02) & (z > 0.0)), pack("wood", (0.12, 0.08, 0.05)))
    ring = (np.abs(np.sqrt((x - 0.45) ** 2 + (y - 1.15) ** 2) - 0.09) < 0.02) & (z >= 0.06) & (z < 0.1)
    s.put(F(s, ring), pack("bronze", BRASS))
    s.put(F(s, (np.abs(x - 0.45) < 0.04) & (np.abs(y - 1.26) < 0.04) & (z >= 0.0) & (z < 0.08)), pack("bronze", BRASS))


def hub_plaque(s):
    """A plaque: a small slate 0.42 x 0.54 m in a brass rim on a wall bracket (face at +z), the academy mark and rows of
    illegible marks (the words come as a card on screen when you stop and look)."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.21) & (np.abs(y - 1.5) < 0.27) & (z >= 0.0) & (z < 0.05)), pack("bronze", BRASS))
    s.put(F(s, (np.abs(x) < 0.18) & (np.abs(y - 1.5) < 0.24) & (z >= 0.0) & (z < 0.06)), pack("stone", SLATE_BOARD))
    mk = ordan_mark(x, y - 1.62, r=0.05, w=0.02, stem=0.08, dia=0.025) & (z >= 0.06) & (z < 0.075)
    s.put(F(s, mk), pack("bronze", BRASS))
    row = np.floor((1.48 - y) / 0.04)
    marks = (row >= 0) & (row < 4) & (np.mod(np.floor((1.48 - y) / 0.02), 2) == 0) & (np.abs(x) < 0.13) & \
        (hash3(row.astype(np.int64), np.floor(x / 0.03).astype(np.int64), 0, 1181) < 0.65) & (z >= 0.06) & (z < 0.07)
    s.put(F(s, marks), pack("plaster", (0.55, 0.52, 0.45)))


def hub_bell(s):
    """The hall bell in a small iron frame (it rings for you when your duel is found)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    bell = (d < 0.22 + (0.55 - y) * 0.35) & (y >= 0.0) & (y < 0.55) & ~((d < 0.16 + (0.55 - y) * 0.35) & (y < 0.5))
    s.put(F(s, bell), rgb("bronze", lambda X, Y, Z, i, j, k: shade(BRASS_DARK, 0.85 + 0.25 * hash3(i, j, k, 1191))))
    s.put(F(s, (np.abs(x) < 0.4) & (np.abs(z) < 0.04) & (y >= 0.6) & (y < 0.66)), pack("iron", IRON))
    for sx in (-0.38, 0.38):
        s.put(F(s, (np.abs(x - sx) < 0.03) & (np.abs(z) < 0.03) & (y >= 0.6) & (y < 1.0)), pack("iron", IRON))


# ====================================================================== floors (the game's frame: x east, z = -north)

def _paving(X, Z, seed, base, w=(1.0, 1.9), d=(0.9, 1.4)):
    sid, dist, n = M.flagstones(X, Z, seed, w=w, d=d)
    rng = np.random.default_rng(seed + 1)
    sh = rng.uniform(-1.0, 1.0, n + 1).astype(np.float32)
    warm = rng.uniform(-1.0, 1.0, n + 1).astype(np.float32)
    c = np.asarray(base, np.float32)[None, None, :] * (1.0 + 0.07 * sh[sid])[..., None]
    c = c * (1.0 + 0.035 * np.stack([warm[sid], warm[sid] * 0.3, -warm[sid]], -1))
    c[dist < 0.05] *= 0.7
    return c


def _plan_grid(s):
    x, y, z = s.grids()
    X = np.broadcast_to(x[:, 0, :], (s.c.shape[0], s.c.shape[2]))
    Z = np.broadcast_to(z[:, 0, :], (s.c.shape[0], s.c.shape[2]))
    return X, Z, X, -Z      # game x, game z, plan x, plan y


def _inlay(c, mat_mask, col, out_mat, key):
    c[mat_mask] = np.asarray(col, np.float32)
    out_mat[mat_mask] = key


def _floor_put(s, layer, c, mat_of, keep=None):
    """One layer of cells: colours c (nx, nz, 3) and a material index per cell (0 stone, 1 bronze, 2 plaster), keep: mask."""
    mats = ["stone", "bronze", "plaster", "wood", "cloth"]
    for i, m in enumerate(mats):
        sel = (mat_of == i) if keep is None else ((mat_of == i) & keep)
        M.put2d(s, layer, m, c, sel)


# The court's doors as the brass lines see them (plan metres): the arrival rondel at (0, 0) to each threshold.
COURT_LINES = [((0, 0), (0, 19.0), "academy"), ((0, 0), (-13.0, 8.0), "book"), ((0, 0), (13.0, 8.0), "flask"),
               ((0, 0), (-10.0, -3.0), "wands"), ((0, 0), (10.0, -3.0), "wand"), ((0, 0), (12.6, 0.4), "robe")]


def hub_floor_court(s):
    """The entrance court's paving, 26 x 22 m (plan x -13..13, y -3..19): big night flagstones, a calm field; brass lines
    inlaid from the arrival rondel to each door, each ending in its place's emblem at the threshold; the rondel itself a
    brass ring with the academy mark."""
    X, Z, PX, PY = _plan_grid(s)
    c = _paving(X, Z, 1201, (0.37, 0.375, 0.41))
    mat = np.zeros(X.shape, np.int32)
    for a, b, name in COURT_LINES:
        dd = M.seg_dist(PX, PY, a, b)
        line = (dd < 0.05) & (np.sqrt(PX ** 2 + PY ** 2) > 1.0)
        _inlay(c, line, BRASS, mat, 1)
        v = np.array(b, float) - np.array(a, float)
        v /= np.linalg.norm(v)
        ex, ey = b[0] - v[0] * 1.1, b[1] - v[1] * 1.1
        # the emblem upright toward the door: u across the line, w along it
        u = (PX - ex) * v[1] - (PY - ey) * v[0]
        w = (PX - ex) * v[0] + (PY - ey) * v[1]
        em = emblem(name, -u, w, 0.42)
        disc = np.sqrt(u * u + w * w) < 0.62
        _inlay(c, disc & ~em, (0.22, 0.22, 0.26), mat, 0)
        _inlay(c, em & disc, BRASS, mat, 1)
        dd2 = np.abs(np.sqrt(u * u + w * w) - 0.62)
        _inlay(c, dd2 < 0.05, BRASS_DARK, mat, 1)
    r = np.sqrt(PX ** 2 + PY ** 2)
    _inlay(c, r < 0.95, (0.20, 0.21, 0.25), mat, 0)
    _inlay(c, np.abs(r - 0.95) < 0.06, BRASS, mat, 1)
    _inlay(c, np.abs(r - 0.78) < 0.03, BRASS_DARK, mat, 1)
    mk = ordan_mark(PX, PY + 0.12, r=0.3, w=0.1, stem=0.48, dia=0.12)
    _inlay(c, mk & (r < 0.75), BRASS, mat, 1)
    # a kerb of long dark slabs round the court, worn paths paler toward the doors
    edge = (np.abs(PX) > 12.6) | (PY < -2.6) | (PY > 18.6)
    c[edge & (mat == 0)] *= 0.86
    for a, b, _ in COURT_LINES:
        dd = M.seg_dist(PX, PY, a, b)
        worn = (dd > 0.2) & (dd < 1.0) & (mat == 0)
        c[worn] *= 1.04
    _floor_put(s, 0, c, mat)


def hub_floor_hall(s):
    """The great hall's podium (0.96 m) and its floor, 30 x 34 m: dressed stone sides; on top, big pale-grey flags, a
    long darker runner from the doors to the duel arch, dashed brass lines to the daises, the board and the pool."""
    X, Z, PX, PY = _plan_grid(s)
    x, y, z = s.grids()
    ny = s.c.shape[1]
    side = F(s, (np.abs(x) < 15.0) & (z > -59.0) & (z < -25.0))
    s.put(side, rgb("stone", stone_fn(STONE_DARK, 0.9, 0.32, 1211, along="xz", damp=1.0, moss=0.4)))
    c = _paving(X, Z, 1212, (0.40, 0.40, 0.43), w=(1.2, 2.2), d=(1.0, 1.6))
    mat = np.zeros(X.shape, np.int32)
    run = (np.abs(PX) < 2.2) & (PY < 48.0)
    c[run] = c[run] * np.asarray((0.62, 0.62, 0.68), np.float32)
    _inlay(c, run & (np.abs(np.abs(PX) - 2.2) < 0.05), BRASS_DARK, mat, 1)
    for tgt in ((-4.5, 44.0), (4.5, 44.0), (11.0, 34.0), (-13.5, 38.0), (0.0, 34.0)):
        dd = M.seg_dist(PX, PY, (0.0 if abs(tgt[0]) < 6 else np.sign(tgt[0]) * 2.2, 26.5 if abs(tgt[0]) > 6 else 30.0), tgt)
        t = np.sqrt((PX - tgt[0]) ** 2 + (PY - tgt[1]) ** 2)
        dash = (dd < 0.05) & (np.mod(PY * 2.0 + PX * 0.7, 1.0) < 0.6) & (t > 1.8)
        _inlay(c, dash, BRASS_DARK, mat, 1)
    _floor_put(s, ny - 1, c, mat)


def hub_floor_yard(s):
    """The practice yard's ground, 25 x 25 m: packed earth and sand, a few old flags, scorch rings where spells landed,
    a worn ring where friendly duels stand."""
    X, Z, PX, PY = _plan_grid(s)
    n = vnoise(X, 0.0, Z, 2.0, 1221)
    n2 = vnoise(X, 0.0, Z, 0.6, 1222)
    k = 0.85 + 0.2 * np.round(n * 4) / 4 + 0.06 * (n2 > 0.6)
    c = np.asarray(EARTH, np.float32)[None, None, :] * k[..., None]
    flags = _paving(X, Z, 1223, (0.36, 0.36, 0.38))
    fm = (vnoise(X, 0.0, Z, 3.0, 1224) > 0.62)
    c[fm] = flags[fm]
    for cx, cy, r in ((-27.0, -15.0, 1.4), (-22.0, -21.0, 1.0), (-33.0, -11.0, 1.2), (-31.0, -24.0, 0.9)):
        d = np.sqrt((PX - cx) ** 2 + (PY - cy) ** 2)
        c[(d < r) & (vnoise(X, 0.0, Z, 0.3, 1225) > 0.35)] *= 0.55
    d = np.sqrt((PX + 27.5) ** 2 + (PY + 17.5) ** 2)
    c[np.abs(d - 6.0) < 0.35] *= 1.08
    mat = np.zeros(X.shape, np.int32)
    _floor_put(s, 0, c, mat)


def hub_floor_vest(s):
    """The library vestibule's floor (8 x 12 m): oak boards and a long faded rug toward the lectern."""
    X, Z, PX, PY = _plan_grid(s)
    b = np.floor(X / 0.25)
    h = hash3(b.astype(np.int64), np.floor(Z / 2.4 + np.mod(b, 3) * 0.33).astype(np.int64), 0, 1231)
    c = np.asarray(OAK_DARK, np.float32)[None, None, :] * (0.9 + 0.22 * h)[..., None]
    c[np.mod(X, 0.25) < 0.05] *= 0.7
    mat = np.full(X.shape, 3, np.int32)
    rug = (np.abs(PY - 8.0) < 1.1) & (PX > -20.0) & (PX < -14.0)
    rc = np.asarray((0.26, 0.20, 0.24), np.float32)[None, None, :] * (0.92 + 0.12 * vnoise(X, 0, Z, 0.5, 1232))[..., None]
    border = rug & ((np.abs(np.abs(PY - 8.0) - 0.95) < 0.07) | (np.abs(PX + 14.15) < 0.07) | (np.abs(PX + 19.85) < 0.07))
    c[rug] = rc[rug]
    c[border] = np.asarray((0.45, 0.38, 0.26), np.float32)
    mat[rug] = 4
    _floor_put(s, 0, c, mat)


def hub_floor_pass(s):
    """The passage floor (4 x 4 m flags) between the court and the lab tower."""
    X, Z, PX, PY = _plan_grid(s)
    c = _paving(X, Z, 1241, (0.36, 0.36, 0.40))
    mat = np.zeros(X.shape, np.int32)
    _floor_put(s, 0, c, mat)


# Areas with their own floors (plan rectangles x0, x1, y0, y1): the grounds leave them out.
OWN_FLOORS = [(-13, 13, -3, 19), (-15, 15, 25, 59), (-40, -15, -30, -5), (-21, -13, 2, 14), (13, 17, 6, 10), (-6, 6, 19, 25)]
WALKS = [((-10, -3), (-15, -7), 3.0), ((10, -3), (16, -4), 3.0), ((15, 48), (27.5, 46.5), 3.0), ((-15, 48), (-27.5, 46.5), 3.0),
         ((0, 59), (0, 73), 3.0), ((-32, 46), (-24, 70), 3.0), ((-24, 70), (0, 78), 3.0), ((0, 78), (24, 70), 3.0),
         ((24, 70), (32, 46), 3.0), ((15, 30), (21, 22), 2.4), ((-15, 30), (-21, 24), 2.4)]


def hub_grounds(s):
    """The academy's grounds inside the ward (plan x -48..36, y -34..84) at 25 cm: dark lawn in soft clumps (2+ cells),
    gravel walks to the yard, the wand house and round the back of the hall to the five towers, bare earth under walls."""
    X, Z, PX, PY = _plan_grid(s)
    n = vnoise(X, 0.0, Z, 3.0, 1251)
    tuft = hash3(np.floor(X / 0.5).astype(np.int64), 0, np.floor(Z / 0.5).astype(np.int64), 1252)
    k = 0.85 + 0.2 * np.round(n * 3) / 3 + 0.08 * (tuft > 0.85)
    c = np.asarray(LAWN, np.float32)[None, None, :] * k[..., None]
    mat = np.zeros(X.shape, np.int32)
    for a, b, w in WALKS:
        dd = M.seg_dist(PX, PY, a, b)
        g = dd < w / 2
        gc = np.asarray(GRAVEL, np.float32)[None, None, :] * (0.9 + 0.15 * hash3(np.floor(X / 0.5).astype(np.int64), 1, np.floor(Z / 0.5).astype(np.int64), 1253))[..., None]
        c[g] = gc[g]
        edge = (dd >= w / 2) & (dd < w / 2 + 0.25)
        c[edge] = np.asarray((0.22, 0.22, 0.22), np.float32)
    keep = np.ones(X.shape, bool)
    for x0, x1, y0, y1 in OWN_FLOORS:
        keep &= ~((PX > x0 + 0.13) & (PX < x1 - 0.13) & (PY > y0 + 0.13) & (PY < y1 - 0.13))
    _floor_put(s, 0, c, mat, keep)


# ====================================================================== the list



# ====================================================================== the robing room (docs/style/title_and_maker.md 3)
# A small stone room off the court's east wall (door at plan (12.5, 0.4)): 3 m bays, a pitched roof, a plank floor; a
# three-leaf mirror with brass fittings, a round robing dais, the cloth wall (bolts in the maker's actual robe swatches),
# a robe rack, a hat stand, a wand rack, a cutting table. Every piece a Breakable (the academy repairs it).

ROOM_BAY = 3.0


def _options():
    import json
    return json.load(open(os.path.join(os.path.dirname(__file__), "..", "data", "wizard_options.json")))


def _hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def hub_wall_r3(s):
    """A plain 3 m bay of the robing room (5 m, a plinth course)."""
    _bay(s, 5.0, 2601, width=ROOM_BAY)


def hub_wall_r3_lit(s):
    """A 3 m bay of the robing room with its tall window lit warm from inside (the cloth bolts' colours against it)."""
    _bay(s, 5.0, 2611, width=ROOM_BAY)
    _window(s, 1.3, 3.5, 0.55, True, 2612)


def hub_robing_roof(s):
    """The robing room's roof: two slate slopes (35 degrees) over a 6.2 x 4.6 m plan, ridge along x, an east gable of
    stone; dark oak tie beams under it (seen from inside)."""
    x, y, z = s.grids()
    pitch = math.tan(math.radians(35.0))
    half = 2.35
    ridge = half * pitch
    top = ridge - np.abs(z) * pitch
    slope = (np.abs(x) < 3.15) & (np.abs(z) < half + 0.25) & (y < top + 0.3) & (y >= top - 0.05)
    s.put(F(s, slope), rgb("stone", lambda X, Y, Z, i, j, k: shade(SLATE, 0.9 + 0.2 * hash3(np.floor(X / 0.3).astype(np.int64), np.floor(np.abs(Z) / 0.22).astype(np.int64), 0, 2621))))
    gable = (np.abs(x - 2.9) < 0.25) & (y < top) & (y >= 0.0)
    s.put(F(s, gable), rgb("stone", stone_fn(STONE, 0.8, 0.4, 2622, along="z")))
    for bx in (-1.6, 0.0, 1.6):
        s.put(F(s, (np.abs(x - bx) < 0.09) & (np.abs(z) < half) & (np.abs(y - 0.1) < 0.1)), G.grain("wood", OAK_DARK, along=2, seed=2623))
        s.put(F(s, (np.abs(x - bx) < 0.07) & (np.abs(z) < 0.07) & (y >= 0.1) & (y < ridge)), G.grain("wood", OAK_DARK, along=1, seed=2624))


def hub_floor_robing(s):
    """The robing room's floor (game frame: plan x 12.9..19, y -1.6..1.7): warm oak planks, a worn round patch where the
    dais turns, a dark rug before the mirror."""
    X, Z, PX, PY = _plan_grid(s)
    ny = s.c.shape[1]
    plank = np.floor(PY / 0.22)
    seam = np.mod(PY, 0.22) < 0.02
    hb = hash3(plank.astype(np.int64), np.floor((PX + hash3(plank.astype(np.int64), 0, 0, 2631) * 2.0) / 1.8).astype(np.int64), 0, 2632)
    c = np.asarray(OAK, np.float32)[None, None, :] * (0.85 + 0.3 * hb)[..., None]
    c[seam] *= 0.55
    mat = np.full(X.shape, 3, np.int32)
    rug = (np.abs(PX - 16.4) < 1.5) & (np.abs(PY) < 1.0)
    rc = np.asarray((0.30, 0.13, 0.11), np.float32)
    c[rug] = rc * (0.9 + 0.1 * np.cos(PX[rug] * 30.0))[:, None]
    border = rug & ((np.abs(np.abs(PX - 16.4) - 1.35) < 0.06) | (np.abs(np.abs(PY) - 0.85) < 0.06))
    c[border] = np.asarray(PARCH, np.float32) * 0.7
    mat[rug] = 4
    _floor_put(s, ny - 1, c, mat)


def hub_mirror(s):
    """The tall three-leaf mirror (2.4 m), facing +z: a carved dark-oak frame round each leaf, the side leaves turned in
    20 degrees, silvered glass with age spots, brass hinges, brass corner plates and a brass crest (brass: it can be used).
    The glass itself is drawn by the game over these cells (a dim reflection)."""
    x, y, z = s.grids()
    for k, (cx, ang) in enumerate(((0.0, 0.0), (-0.86, 20.0), (0.86, -20.0))):
        a = math.radians(ang)
        u = (x - cx) * math.cos(a) - z * math.sin(a)
        w = (x - cx) * math.sin(a) + z * math.cos(a)
        hw = 0.42 if k == 0 else 0.4
        h = 2.4 if k == 0 else 2.15
        arch = h - 0.18 + 0.18 * np.sqrt(np.clip(1.0 - (u / hw) ** 2, 0, 1))
        leaf = (np.abs(u) < hw) & (y >= 0.08) & (y < arch) & (np.abs(w) < 0.05)
        inner = (np.abs(u) < hw - 0.07) & (y >= 0.2) & (y < arch - 0.08)
        s.put(F(s, leaf & ~inner), G.grain("wood", OAK_DARK, along=1, seed=2641 + k))
        carve = leaf & ~inner & (np.mod(np.floor(y / 0.05) + np.floor(u / 0.05), 3) == 0) & (w > 0.03)
        s.recolor(F(s, carve), pack("wood", np.asarray(OAK_DARK, np.float32) * 0.7))

        def glass(X, Y, Z, i, j, kk, cx=cx):
            spot = vnoise(X * 3.0, Y * 3.0, 0.0, 1.0, 2650 + k)
            c = shade((0.42, 0.45, 0.48), 0.9 + 0.12 * np.cos(Y * 5.0 + X * 2.0))
            c[spot > 0.78] = np.asarray((0.30, 0.29, 0.25), np.float32)
            return c
        s.put(F(s, inner & (np.abs(w) < 0.02)), rgb("iron", glass))
        for cy in (0.25, h - 0.35):
            for su in (-1, 1):
                s.put(F(s, (np.abs(u - su * (hw - 0.05)) < 0.05) & (np.abs(y - cy) < 0.05) & (w > 0.0) & (w < 0.07)), pack("bronze", BRASS))
        s.put(F(s, (np.abs(u) < hw + 0.02) & (y < 0.1) & (np.abs(w) < 0.1)), G.grain("wood", OAK_DARK, along=0, seed=2660 + k))
    for su in (-1, 1):
        for hy in (0.5, 1.2, 1.9):
            s.put(F(s, (np.abs(x - su * 0.44) < 0.03) & (np.abs(y - hy) < 0.07) & (np.abs(z) < 0.05)), pack("bronze", BRASS))
    crest = (x * x + (y - 2.5) ** 2 < 0.11 ** 2) & (np.abs(z) < 0.04)
    s.put(F(s, crest), pack("bronze", BRASS))
    mk = ordan_mark(x, y - 2.5, r=0.06, w=0.02, stem=0.09, dia=0.025) & (z >= 0.02) & (z < 0.05)
    s.recolor(F(s, mk & crest), pack("bronze", BRASS_DARK))


def hub_robing_dais(s):
    """The robing dais: a low round oak turntable 1.6 m across, 0.12 m high, on a stone step; a brass ring at its edge and
    a brass compass of eight dots (it turns with the preview)."""
    x, y, z = s.grids()
    d = np.sqrt(x * x + z * z)
    ang = np.arctan2(x, z)
    s.put(F(s, (d < 0.86) & (y < 0.04)), pack("stone", STONE_DARK))
    top = (d < 0.8) & (y >= 0.04) & (y < 0.12)
    s.put(F(s, top), rgb("wood", lambda X, Y, Z, i, j, k: shade(OAK, 0.86 + 0.28 * hash3(np.floor((X + 1.0) / 0.16).astype(np.int64), 0, 0, 2671))))
    s.put(F(s, top & (np.abs(d - 0.74) < 0.035)), pack("bronze", BRASS))
    for kk in range(8):
        a = kk * math.pi / 4
        s.put(F(s, ((x - math.sin(a) * 0.6) ** 2 + (z - math.cos(a) * 0.6) ** 2 < 0.03 ** 2) & (y >= 0.1) & (y < 0.125)), pack("bronze", BRASS_DARK))


def hub_cloth_shelf(s):
    """The cloth wall: an oak shelving 2.8 m wide, 2.4 m tall, 0.45 deep (back at z = 0), four shelves of folded cloth
    bolts in the maker's robe swatches (data/wizard_options.json: the choices are on the shelves), a few in trim and
    lining colours on top, a spool rack of threads."""
    x, y, z = s.grids()
    frame = (np.abs(x) < 1.4) & (z >= 0.0) & (z < 0.45) & (y < 2.4)
    inner = (np.abs(x) < 1.33) & (z >= 0.03) & (y >= 0.1) & (y < 2.32)
    s.put(F(s, frame & ~inner), G.grain("wood", OAK_DARK, along=1, seed=2681))
    opt = _options()
    robes = [_hexc(e["hex"]) for e in opt["swatches"]["robe"]]
    lin = [_hexc(e["hex"]) for e in opt["swatches"]["lining"] + opt["swatches"]["trim"]]
    rng = np.random.default_rng(2682)
    for k in range(4):
        y0 = 0.1 + k * 0.56
        s.put(F(s, (np.abs(x) < 1.33) & (z >= 0.03) & (z < 0.45) & (y >= y0 - 0.035) & (y < y0)), G.grain("wood", OAK_DARK, along=0, seed=2683 + k))
        cols = robes[k * 6:(k + 1) * 6] if k < 4 else lin
        bx = -1.28
        for c in cols:
            w = 0.38
            stack = rng.integers(2, 4)
            for j in range(stack):
                h = 0.1
                yb = y0 + j * h
                bolt = (x >= bx) & (x < bx + w) & (z >= 0.06) & (z < 0.41) & (y >= yb) & (y < yb + h - 0.008)
                cc = np.asarray(c, np.float32) * (0.92 + 0.08 * j)

                def fold(X, Y, Z, i, jj, kk, cc=cc, yb=yb):
                    lip = np.mod(Y - yb, 0.05) < 0.008
                    out = np.tile(cc, (len(X), 1))
                    out[lip] *= 0.72
                    return out
                s.put(F(s, bolt), rgb("cloth", fold))
            bx += w + 0.045
    for k in range(10):
        c = lin[k % len(lin)]
        sx = -1.2 + k * 0.26
        s.put(F(s, (np.sqrt((x - sx) ** 2 + (z - 0.24) ** 2) < 0.06) & (y >= 2.4) & (y < 2.52)), pack("cloth", c))
        s.put(F(s, (np.sqrt((x - sx) ** 2 + (z - 0.24) ** 2) < 0.075) & ((np.abs(y - 2.4) < 0.01) | (np.abs(y - 2.52) < 0.01))), G.grain("wood", OAK, along=0, seed=2690))


def hub_robe_rack(s):
    """A robe rack: an oak rail on two feet, three robes hanging from wooden hangers (slate, brick and moss: three of the
    swatches), their sleeves falling, hems at 0.35 m. The game sways them a little."""
    x, y, z = s.grids()
    for sx in (-0.95, 0.95):
        s.put(s.seg_mask((sx, 0.0, -0.25), (sx, 0.0, 0.25), 0.03), G.grain("wood", OAK_DARK, along=2, seed=2701))
        s.put(s.seg_mask((sx, 0.0, 0.0), (sx, 1.85, 0.0), 0.03), G.grain("wood", OAK_DARK, along=1, seed=2702))
    s.put(s.seg_mask((-0.98, 1.85, 0.0), (0.98, 1.85, 0.0), 0.025), G.grain("wood", OAK_DARK, along=0, seed=2703))
    opt = {e["id"]: _hexc(e["hex"]) for e in _options()["swatches"]["robe"]}
    for k, (cx, rid) in enumerate(((-0.55, "slate"), (0.0, "brick"), (0.55, "moss"))):
        col = np.asarray(opt[rid], np.float32)
        s.put(s.seg_mask((cx - 0.2, 1.72, 0.0), (cx + 0.2, 1.72, 0.0), 0.015), G.grain("wood", OAK, along=0, seed=2704))
        s.put(s.seg_mask((cx, 1.72, 0.0), (cx, 1.85, 0.0), 0.008), pack("iron", IRON))
        yy = y
        wdt = 0.17 + 0.12 * np.clip((1.7 - yy) / 1.35, 0, 1)
        body = (np.abs(x - cx) < wdt) & (yy >= 0.35) & (yy < 1.72) & (np.abs(z) < 0.06 + 0.02 * np.clip((1.7 - yy) / 1.35, 0, 1))
        fold = np.cos((x - cx) * 40.0)
        s.put(F(s, body), rgb("cloth", lambda X, Y, Z, i, j, kk, col=col, cx=cx: shade(col, 0.86 + 0.12 * np.cos((X - cx) * 40.0))))
        for sx in (-1, 1):
            s.put(s.seg_mask((cx + sx * 0.16, 1.62, 0.0), (cx + sx * 0.24, 1.0, 0.0), 0.06), pack("cloth", col * 0.92))
        s.put(F(s, body & (yy < 0.4)), pack("cloth", col * 0.75))
        s.put(F(s, (np.abs(x - cx) < 0.2) & (np.abs(yy - 1.02) < 0.03) & (np.abs(z) < 0.09)), pack("cloth", (0.18, 0.19, 0.25)))


def hub_hat_stand(s):
    """A hat stand: a turned oak post 1.9 m on a tripod, five pegs, three tall pointed hats hung on them (cone, folded
    tip, crooked: the maker's hat shapes) in dark felts."""
    x, y, z = s.grids()
    for kk in range(3):
        a = kk * 2 * math.pi / 3
        s.put(s.seg_mask((math.sin(a) * 0.3, 0.0, math.cos(a) * 0.3), (0, 0.2, 0), 0.025), G.grain("wood", OAK_DARK, along=1, seed=2711))
    s.put(F(s, (np.sqrt(x * x + z * z) < 0.035 + 0.01 * np.cos(y * 12.0)) & (y < 1.9)), G.grain("wood", OAK_DARK, along=1, seed=2712))
    felts = [(0.21, 0.22, 0.26), (0.26, 0.2, 0.16), (0.17, 0.23, 0.19)]
    for kk, (a, h, bend) in enumerate(((0.3, 0.5, 0.03), (2.4, 0.45, 0.14), (4.4, 0.58, 0.2))):
        px, pz = math.sin(a) * 0.12, math.cos(a) * 0.12
        s.put(s.seg_mask((0, 1.5 + 0.1 * kk, 0), (px * 1.6, 1.55 + 0.1 * kk, pz * 1.6), 0.015), G.grain("wood", OAK, along=1, seed=2713))
        bx, by, bz = px * 2.3, 1.42 + 0.1 * kk, pz * 2.3
        d = np.sqrt((x - bx) ** 2 + (z - bz) ** 2)
        brim = (d < 0.2) & (np.abs(y - by) < 0.012)
        t = np.clip((y - by) / h, 0, 1)
        ax = bx - bend * t * t * math.sin(a)
        az = bz - bend * t * t * math.cos(a)
        cone = (np.sqrt((x - ax) ** 2 + (z - az) ** 2) < 0.11 * (1.0 - t) ** 0.85 + 0.008) & (y >= by) & (y < by + h)
        s.put(F(s, brim | cone), pack("cloth", felts[kk]))
        s.put(F(s, cone & (y < by + 0.05)), pack("cloth", (0.56, 0.54, 0.46)))


def hub_wand_rack(s):
    """A wand rack on the wall (back at z = 0): an oak board with six wands in pegs, one of each wood the maker offers
    (ash, oak, walnut, yew, blackthorn, birch), each with a brass ferrule; a small drawer under them."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.5) & (y >= 1.1) & (y < 1.55) & (z >= 0.0) & (z < 0.04)), G.grain("wood", OAK_DARK, along=0, seed=2721))
    woods = [_hexc(e["hex"]) for e in _options()["swatches"]["wood"]]
    for kk, c in enumerate(woods):
        wy = 1.18 + kk * 0.065
        s.put(s.seg_mask((-0.42, wy, 0.07), (0.38, wy, 0.07), 0.009), pack("wood", c))
        s.put(s.seg_mask((0.38, wy, 0.07), (0.42, wy, 0.07), 0.011), pack("bronze", BRASS))
        for px in (-0.3, 0.25):
            s.put(F(s, (np.abs(x - px) < 0.012) & (np.abs(y - (wy - 0.02)) < 0.008) & (z >= 0.0) & (z < 0.09)), pack("wood", OAK_DARK))
    s.put(F(s, (np.abs(x) < 0.5) & (y >= 0.95) & (y < 1.1) & (z >= 0.0) & (z < 0.22)), G.grain("wood", OAK_DARK, along=0, seed=2722))
    s.put(F(s, (np.abs(x) < 0.05) & (np.abs(y - 1.02) < 0.015) & (z >= 0.22) & (z < 0.24)), pack("bronze", BRASS))


def hub_cutting_table(s):
    """The cutting table (1.8 x 0.8 m): oak top on turned legs; a half-cut length of cloth with a chalk line, shears, a
    pin cushion, a measuring tape hanging off its edge, a candle lamp in a brass dish (the game lights it)."""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.9) & (np.abs(z) < 0.4) & (y >= 0.82) & (y < 0.88)), G.grain("wood", OAK, along=0, seed=2731))
    for sx in (-0.8, 0.8):
        for sz in (-0.3, 0.3):
            s.put(F(s, (np.sqrt((x - sx) ** 2 + (z - sz) ** 2) < 0.045 + 0.01 * np.cos(y * 18.0)) & (y < 0.82)), G.grain("wood", OAK_DARK, along=1, seed=2732))
    s.put(F(s, (np.abs(x) < 0.85) & (np.abs(z) < 0.38) & (y >= 0.78) & (y < 0.82) & ((np.abs(np.abs(x) - 0.82) < 0.03) | (np.abs(np.abs(z) - 0.35) < 0.03))), G.grain("wood", OAK_DARK, along=0, seed=2733))
    cloth = (x > -0.55) & (x < 0.35) & (np.abs(z + 0.02 * np.sin(x * 6)) < 0.3) & (y >= 0.88) & (y < 0.9)
    s.put(F(s, cloth), pack("cloth", _hexc("#30574f")))
    s.put(F(s, cloth & (np.abs(z - 0.1 - 0.15 * x) < 0.008)), pack("plaster", CHALK))
    for blade in ((0.45, 0.05, 0.7, 0.12), (0.45, 0.05, 0.7, -0.02)):
        s.put(s.seg_mask((blade[0], 0.895, blade[1]), (blade[2], 0.895, blade[3]), 0.008), pack("iron", (0.55, 0.56, 0.58)))
    for ring in ((0.4, 0.13), (0.4, -0.03)):
        s.put(F(s, (np.abs(np.sqrt((x - ring[0]) ** 2 + (z - ring[1]) ** 2) - 0.03) < 0.008) & (np.abs(y - 0.895) < 0.008)), pack("iron", IRON))
    s.put(F(s, ((x + 0.7) ** 2 + (z + 0.25) ** 2 + ((y - 0.9) * 1.6) ** 2 < 0.06 ** 2) & (y >= 0.88)), pack("cloth", (0.42, 0.13, 0.12)))
    tape = (np.abs(x - 0.2) < 0.012) & (np.abs(z - 0.4) < 0.006) & (y >= 0.45) & (y < 0.88)
    s.put(F(s, tape), rgb("plaster", lambda X, Y, Z, i, j, k: np.where((np.mod(np.floor(Y / 0.02), 2) == 0)[:, None], np.asarray((0.85, 0.75, 0.45), np.float32), np.asarray((0.2, 0.17, 0.12), np.float32))))
    dish = (np.sqrt((x + 0.7) ** 2 + (z - 0.2) ** 2) < 0.07) & (y >= 0.88) & (y < 0.9)
    s.put(F(s, dish), pack("bronze", BRASS))
    s.put(F(s, (np.sqrt((x + 0.7) ** 2 + (z - 0.2) ** 2) < 0.022) & (y >= 0.9) & (y < 1.02)), pack("plaster", CANDLE))


def _w(h=5.0, half=BAY / 2 + 0.05, d=THICK / 2 + 0.2):
    return ((-half, 0, -d), (half, h, d))


MODELS = {
    "hub_wall": (*_w(), hub_wall, 0.1),
    "hub_wall_top": (*_w(4.0), hub_wall_top, 0.1),
    "hub_wall_win": (*_w(), hub_wall_win, 0.1),
    "hub_wall_lit": (*_w(), hub_wall_lit, 0.1),
    "hub_wall_lit_low": (*_w(), hub_wall_lit_low, 0.1),
    "hub_wall_forge": (*_w(), hub_wall_forge, 0.1),
    "hub_door_wall": (*_w(), hub_door_wall, 0.1),
    "hub_side_arch": (*_w(), hub_side_arch, 0.1),
    "hub_pier": ((-0.65, 0, -0.65), (0.65, 5.0, 0.65), hub_pier, 0.1),
    "hub_pier_top": ((-0.65, 0, -0.65), (0.65, 4.3, 0.65), hub_pier_top, 0.1),
    "hub_troof_elements": ((-5.5, 0, -5.5), (5.5, 2.5, 5.5), hub_troof_elements, 0.2),
    "hub_troof_forces": ((-5.6, 0, -5.6), (5.6, 12.8, 5.6), hub_troof_forces, 0.2),
    "hub_troof_mind": ((-5.4, 0, -5.4), (5.4, 5.0, 5.4), hub_troof_mind, 0.2),
    "hub_troof_lifedeath": ((-5.4, 0, -5.4), (5.4, 9.5, 5.4), hub_troof_lifedeath, 0.2),
    "hub_troof_meta": ((-5.4, 0, -5.4), (5.4, 7.5, 5.4), hub_troof_meta, 0.2),
    "hub_troof_lab": ((-8.4, 0, -8.4), (8.4, 10.9, 8.4), hub_troof_lab, 0.2),
    "hub_portal": ((-6.1, 0, -1.0), (6.1, 10.0, 1.5), hub_portal, 0.1),
    "hub_gate": ((-3.3, 0, -0.7), (3.3, 6.5, 0.7), hub_gate, 0.1),
    "hub_gable_l": ((-15.1, 0, -0.5), (15.1, 8.7, 0.5), hub_gable_l, 0.2),
    "hub_gable_m": ((-12.1, 0, -0.5), (12.1, 7.0, 0.5), hub_gable_m, 0.2),
    "hub_gable_s": ((-6.1, 0, -0.5), (6.1, 4.3, 0.5), hub_gable_s, 0.1),
    "hub_roof_l": ((-2.0, 0, 0.0), (2.0, 0.5, 18.3), hub_roof_l, 0.1),
    "hub_roof_m": ((-2.0, 0, 0.0), (2.0, 0.5, 14.9), hub_roof_m, 0.1),
    "hub_roof_s": ((-2.0, 0, 0.0), (2.0, 0.5, 8.1), hub_roof_s, 0.1),
    "hub_ceiling": ((-2.0, -0.3, -2.0), (2.0, 0.3, 2.0), hub_ceiling, 0.1),
    "hub_stair": ((-2.0, 0, -6.0), (2.0, 1.0, 0.0), hub_stair, 0.1),
    "hub_stair_cheek": ((-0.6, 0, -6.0), (0.6, 1.9, 0.6), hub_stair_cheek, 0.1),
    "hub_beam": ((-15.0, -2.0, -0.3), (15.0, 0.3, 0.3), hub_beam, 0.1),
    "hub_duel_arch": ((-3.8, 0, -0.9), (3.8, 9.0, 0.9), hub_duel_arch, 0.1),
    "hub_grille": ((-2.15, 0, -0.1), (2.15, 7.1, 0.1), hub_grille, 0.05),
    "hub_bench": ((-1.05, 0, -0.25), (1.05, 0.5, 0.25), hub_bench, 0.05),
    "hub_lamp": ((-0.25, 0, -0.25), (0.25, 3.45, 0.25), hub_lamp, 0.025),
    "hub_brazier": ((-0.45, 0, -0.45), (0.45, 1.1, 0.45), hub_brazier, 0.025),
    "hub_waystand": ((-1.0, 0, -1.0), (1.0, 3.6, 1.0), hub_waystand, 0.025),
    "hub_lectern": ((-0.45, 0, -0.35), (0.45, 1.35, 0.35), hub_lectern, 0.025),
    "hub_shelf": ((-1.55, 0, 0.0), (1.55, 3.25, 0.5), hub_shelf, 0.05),
    "hub_candelabrum": ((-0.4, 0, -0.4), (0.4, 2.1, 0.4), hub_candelabrum, 0.025),
    "hub_dais": ((-1.9, 0, -1.9), (1.9, 0.62, 1.9), hub_dais, 0.025),
    "hub_seal": ((-0.4, 0, -0.4), (0.4, 0.07, 0.4), hub_seal, 0.02),
    "hub_board": ((-3.2, 0.8, 0.0), (3.2, 4.4, 0.25), hub_board, 0.05),
    "hub_pool": ((-2.6, 0, -2.6), (2.6, 0.6, 2.6), hub_pool, 0.05),
    "hub_dummy": ((-0.6, 0, -0.4), (0.6, 1.9, 0.4), hub_dummy, 0.05),
    "hub_target": ((-0.65, 0, -0.8), (0.65, 1.95, 0.3), hub_target, 0.05),
    "hub_barrel": ((-0.36, 0, -0.36), (0.36, 0.92, 0.36), hub_barrel, 0.05),
    "hub_crate": ((-0.42, 0, -0.42), (0.42, 0.82, 0.42), hub_crate, 0.05),
    "hub_staves": ((-1.05, 0, -0.35), (1.05, 1.75, 0.35), hub_staves, 0.05),
    "hub_trough": ((-0.95, 0, -0.4), (0.95, 0.62, 0.4), hub_trough, 0.05),
    "hub_screen": ((-1.05, 0, -0.4), (1.05, 1.85, 0.4), hub_screen, 0.05),
    "hub_yard_wall": ((-2.0, 0, -0.35), (2.0, 1.85, 0.35), hub_yard_wall, 0.1),
    "hub_door_leaf": ((-1.2, 0, -0.08), (1.2, 3.4, 0.12), hub_door_leaf, 0.05),
    "hub_plaque": ((-0.23, 1.2, 0.0), (0.23, 1.8, 0.08), hub_plaque, 0.01),
    "hub_bell": ((-0.45, 0, -0.1), (0.45, 1.0, 0.1), hub_bell, 0.025),
    "hub_floor_court": ((-13.0, -0.1, -19.0), (13.0, 0.0, 3.0), hub_floor_court, 0.1),
    "hub_floor_hall": ((-15.0, -1.0, -59.0), (15.0, 0.0, -25.0), hub_floor_hall, 0.1),
    "hub_floor_yard": ((-40.0, -0.1, 5.0), (-15.0, 0.0, 30.0), hub_floor_yard, 0.1),
    "hub_floor_vest": ((-21.0, -0.1, -14.0), (-13.0, 0.0, -2.0), hub_floor_vest, 0.05),
    "hub_floor_pass": ((13.0, -0.1, -10.0), (17.0, 0.0, -6.0), hub_floor_pass, 0.1),
    "hub_grounds": ((-48.0, -0.27, -84.0), (36.0, -0.02, 34.0), hub_grounds, 0.25),
    "hub_wall_r3": (*_w(half=ROOM_BAY / 2 + 0.05), hub_wall_r3, 0.1),
    "hub_wall_r3_lit": (*_w(half=ROOM_BAY / 2 + 0.05), hub_wall_r3_lit, 0.1),
    "hub_robing_roof": ((-3.4, -0.1, -2.7), (3.4, 2.1, 2.7), hub_robing_roof, 0.1),
    "hub_floor_robing": ((12.9, -0.1, -1.7), (19.0, 0.0, 1.6), hub_floor_robing, 0.05),
    "hub_mirror": ((-1.3, 0, -0.5), (1.3, 2.65, 0.5), hub_mirror, 0.02),
    "hub_robing_dais": ((-0.9, 0, -0.9), (0.9, 0.13, 0.9), hub_robing_dais, 0.02),
    "hub_cloth_shelf": ((-1.45, 0, 0.0), (1.45, 2.55, 0.5), hub_cloth_shelf, 0.025),
    "hub_robe_rack": ((-1.05, 0, -0.35), (1.05, 1.9, 0.35), hub_robe_rack, 0.025),
    "hub_hat_stand": ((-0.45, 0, -0.45), (0.45, 2.25, 0.45), hub_hat_stand, 0.02),
    "hub_wand_rack": ((-0.55, 0.9, 0.0), (0.55, 1.6, 0.25), hub_wand_rack, 0.01),
    "hub_cutting_table": ((-0.95, 0, -0.45), (0.95, 1.05, 0.45), hub_cutting_table, 0.02),
}
MODELS.update(_tower_models())
for _e in EMBLEMS:
    MODELS["hub_banner_" + _e] = ((-0.7, 1.5, -0.05), (0.7, 4.3, 0.25), _banner(_e), 0.05)

_WALL_CHUNKS = dict(k=10, fresh=(0.72, 0.72, 0.74), amount=0.4)
CHUNKS = {name: dict(_WALL_CHUNKS, seed=11 + i) for i, name in enumerate(
    ["hub_wall", "hub_wall_top", "hub_wall_win", "hub_wall_lit", "hub_wall_lit_low", "hub_wall_forge", "hub_door_wall", "hub_side_arch",
     "hub_t8_wall", "hub_t8_win", "hub_t8_lit", "hub_t8_door", "hub_t12_wall", "hub_t12_win", "hub_t12_lit", "hub_t12_door"])}
CHUNKS.update({
    "hub_pier": dict(k=6, seed=41, fresh=(0.72, 0.72, 0.74)),
    "hub_pier_top": dict(k=6, seed=42, fresh=(0.72, 0.72, 0.74)),
    "hub_portal": dict(k=16, seed=43, fresh=(0.72, 0.72, 0.74)),
    "hub_gate": dict(k=14, seed=44, fresh=(0.72, 0.72, 0.74)),
    "hub_gable_l": dict(k=20, seed=45, fresh=(0.72, 0.72, 0.74)),
    "hub_gable_m": dict(k=16, seed=46, fresh=(0.72, 0.72, 0.74)),
    "hub_gable_s": dict(k=10, seed=47, fresh=(0.72, 0.72, 0.74)),
    "hub_roof_l": dict(k=14, seed=48, fresh=(0.3, 0.3, 0.34)),
    "hub_roof_m": dict(k=12, seed=49, fresh=(0.3, 0.3, 0.34)),
    "hub_roof_s": dict(k=8, seed=50, fresh=(0.3, 0.3, 0.34)),
    "hub_ceiling": dict(k=6, seed=51, fresh=(0.6, 0.45, 0.3)),
    "hub_stair": dict(k=10, seed=52, fresh=(0.72, 0.72, 0.74)),
    "hub_stair_cheek": dict(k=6, seed=53, fresh=(0.72, 0.72, 0.74)),
    "hub_beam": dict(k=8, seed=54, fresh=(0.6, 0.45, 0.3)),
    "hub_duel_arch": dict(k=14, seed=55, fresh=(0.78, 0.76, 0.74)),
    "hub_grille": dict(k=8, seed=56, fresh=(0.3, 0.3, 0.3)),
    "hub_troof_elements": dict(k=12, seed=57, fresh=(0.72, 0.72, 0.74)),
    "hub_troof_forces": dict(k=12, seed=58, fresh=(0.3, 0.3, 0.34)),
    "hub_troof_mind": dict(k=12, seed=59, fresh=(0.3, 0.3, 0.34)),
    "hub_troof_lifedeath": dict(k=12, seed=60, fresh=(0.3, 0.3, 0.34)),
    "hub_troof_meta": dict(k=10, seed=61, fresh=(0.3, 0.3, 0.34)),
    "hub_troof_lab": dict(k=16, seed=62, fresh=(0.3, 0.3, 0.34)),
    "hub_bench": dict(k=6, seed=63, fresh=(0.7, 0.55, 0.38)),
    "hub_lamp": dict(k=5, seed=64, fresh=(0.3, 0.3, 0.3)),
    "hub_brazier": dict(k=6, seed=65, fresh=(0.3, 0.3, 0.3)),
    "hub_waystand": dict(k=8, seed=66, fresh=(0.3, 0.3, 0.3)),
    "hub_lectern": dict(k=8, seed=67, fresh=(0.7, 0.55, 0.38)),
    "hub_shelf": dict(k=12, seed=68, fresh=(0.7, 0.55, 0.38)),
    "hub_candelabrum": dict(k=5, seed=69, fresh=(0.3, 0.3, 0.3)),
    "hub_dais": dict(k=8, seed=70, fresh=(0.8, 0.79, 0.77)),
    "hub_board": dict(k=10, seed=71, fresh=(0.3, 0.3, 0.32)),
    "hub_pool": dict(k=12, seed=72, fresh=(0.72, 0.72, 0.74)),
    "hub_dummy": dict(k=9, seed=73, fresh=(0.85, 0.72, 0.4), amount=0.35),
    "hub_target": dict(k=10, seed=74, fresh=(0.85, 0.72, 0.4), amount=0.35),
    "hub_barrel": dict(k=8, seed=75, fresh=(0.7, 0.55, 0.38)),
    "hub_crate": dict(k=7, seed=76, fresh=(0.7, 0.55, 0.38)),
    "hub_staves": dict(k=8, seed=77, fresh=(0.7, 0.55, 0.38)),
    "hub_trough": dict(k=8, seed=78, fresh=(0.72, 0.72, 0.74)),
    "hub_screen": dict(k=8, seed=79, fresh=(0.7, 0.55, 0.38)),
    "hub_yard_wall": dict(k=8, seed=80, fresh=(0.72, 0.72, 0.74)),
    "hub_door_leaf": dict(k=8, seed=81, fresh=(0.7, 0.55, 0.38)),
    "hub_plaque": dict(k=4, seed=82, fresh=(0.3, 0.3, 0.32)),
    "hub_bell": dict(k=4, seed=83, fresh=(0.5, 0.4, 0.25)),
    "hub_seal": dict(k=3, seed=84, fresh=(0.6, 0.2, 0.15)),
    "hub_wall_r3": dict(_WALL_CHUNKS, seed=2801),
    "hub_wall_r3_lit": dict(_WALL_CHUNKS, seed=2802),
    "hub_robing_roof": dict(k=10, seed=2803, fresh=(0.3, 0.3, 0.34)),
    "hub_mirror": dict(k=10, seed=2804, fresh=(0.7, 0.55, 0.38)),
    "hub_robing_dais": dict(k=6, seed=2805, fresh=(0.7, 0.55, 0.38)),
    "hub_cloth_shelf": dict(k=10, seed=2806, fresh=(0.7, 0.55, 0.38)),
    "hub_robe_rack": dict(k=8, seed=2807, fresh=(0.7, 0.55, 0.38), amount=0.3),
    "hub_hat_stand": dict(k=6, seed=2808, fresh=(0.7, 0.55, 0.38)),
    "hub_wand_rack": dict(k=6, seed=2809, fresh=(0.7, 0.55, 0.38)),
    "hub_cutting_table": dict(k=8, seed=2810, fresh=(0.7, 0.55, 0.38)),
})
for _e in EMBLEMS:
    CHUNKS["hub_banner_" + _e] = dict(k=6, seed=90 + EMBLEMS.index(_e), fresh=(0.3, 0.3, 0.4), amount=0.2)
FLOORS = {"hub_floor_robing", "hub_floor_court", "hub_floor_hall", "hub_floor_yard", "hub_floor_vest", "hub_floor_pass", "hub_grounds"}


def build(name):
    lo, hi, fn, vs = MODELS[name]
    sc = V.Sculpt(vs, lo, hi)
    G.PER_VOX[0] = False
    fn(sc)
    M.export(name, sc)
    if name in CHUNKS:
        M.export_chunks(name + "_chunks", sc, **CHUNKS[name])


if __name__ == "__main__":
    names = sys.argv[1:] or list(MODELS)
    for nm in names:
        build(nm)
