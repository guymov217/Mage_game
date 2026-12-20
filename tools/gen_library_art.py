"""The Great Library's kit (docs/DESIGN.md, "המפות": wooden shelves and paper that burn fast, balconies and ladders, books
that can be animated; docs/maps/great_library.md is the art direction). Voxel models for scripts/ordan/maps/library.gd,
written to art/voxel/lib_*.glb. All of it is our own code: no texture files, no bought or generated assets.

    lib_floor                     the nave and the aisles: limestone slabs, slate bands at the pier lines, the brass
                                  meridian with its diamonds, the two spawn dials (the Ordan mark), the runnels' grates
    lib_wall_side                 an outer side wall (z = -9; the south one is it turned 180 degrees): ashlar, pilasters,
                                  clerestory openings, star-map panels, the downpipe
    lib_wall_end                  an end wall (x = +11; the west one turned): the portal and its door, the round window's
                                  tracery, the calm ashlar behind the spawn
    lib_arcade                    one arcade (z = -6.6): piers, parapet, arches, the gallery floor over the aisle, the
                                  upper piers, the beamed aisle ceiling
    lib_vault                     the north half of the barrel vault: ribs, lunettes over the clerestory, painted stars
    lib_bookcase (+_chunks)       a tall double-sided bookcase, cover (chunks: frame pieces and book rows, tagged _bk)
    lib_table (+_chunks)          a reading table with its desk, chairs pushed under, books, sheets, an unlit lantern
    lib_shelf_wall (+_chunks)     an aisle wall-shelf unit, three sections, a rolling ladder
    lib_shelf_end (+_chunks)      an end-wall shelf with its ladder (calm books: beside the foe's backdrop)
    lib_shelf_gallery (+_chunks)  the wall-shelf unit for the gallery level (calm books, fewer triangles)
    lib_lectern (+_chunks)        the duel register on its lectern (illegible tallies)
    lib_buckets (+_chunks)        a sand bucket and a water bucket by a door
    lib_balustrade (+_chunks)     a gallery balustrade (two bays between upper piers)
    lib_cart, lib_globe, lib_scroll_rack, lib_cabinet (+_chunks)    the aisle props that break
    lib_carrel, lib_desk          drawing only (the gallery's reading places, the librarian's desk)
    lib_cistern                   the stone cistern: curb, buckets on hooks, the dipper, the lead spouts
    lib_basin                     a catch basin with its downpipe
    lib_spiral                    a stone spiral stair with an iron rail and two sand buckets
    lib_chandelier                an iron chandelier of two hoops, 24 candles, its chain to the vault
    lib_sconce, lib_lantern       a brass sconce with two candles; a hanging iron lantern
    lib_book_a .. lib_book_e      closed books (the loose, animatable ones)

Built on Wrecksmith's sculpting kit (tools/voxlib.py, tools/gen_voxel_art.py, tools/gen_map_art.py). Needs numpy, numba, scipy.
Every seed is fixed: two runs write the same files.

    python3 tools/gen_library_art.py                 # everything
    python3 tools/gen_library_art.py lib_bookcase    # one model (and its chunks)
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

OUT = G.OUT

# ---- palette (sRGB albedo; docs/maps/great_library.md "Material language"). Nothing saturated.
LIME = (0.45, 0.42, 0.38)          # warm grey limestone ashlar
LIME_FLOOR = (0.52, 0.49, 0.45)    # (lifted: the lane floor's median reads 0.16-0.20 lit, the bar's band)
LIME_CALM = (0.31, 0.29, 0.265)    # the end-wall backdrop behind a spawn (darker, calmer)
SLATE = (0.24, 0.24, 0.27)
PLASTER = (0.50, 0.48, 0.44)
OAK = (0.34, 0.255, 0.18)          # (wood a little greyer than nature: lit by candles it stays under the bar's saturation 0.45)
WALNUT = (0.24, 0.178, 0.128)
PARCH = (0.78, 0.72, 0.58)
PAGE = (0.70, 0.645, 0.52)
BRASS = (0.53, 0.43, 0.28)
IRON = (0.12, 0.12, 0.13)
LEAD = (0.30, 0.31, 0.33)
LEATHER = (0.30, 0.215, 0.155)
INK = (0.08, 0.08, 0.10)
CANDLE = (0.86, 0.82, 0.70)
FLAME = (1.0, 0.70, 0.34)
FLAME_CORE = (1.0, 0.86, 0.56)
STARPANEL = (0.15, 0.17, 0.22)
SPINES = [(0.34, 0.19, 0.17), (0.22, 0.27, 0.19), (0.18, 0.205, 0.29), (0.50, 0.41, 0.30), (0.30, 0.225, 0.17), (0.58, 0.53, 0.42)]
SPINE_W = [0.22, 0.16, 0.18, 0.16, 0.22, 0.06]
GILT = (0.58, 0.48, 0.30)

# ---- layout (scripts/ordan/maps/library.gd reads the same numbers from data/tuning.json)
HX, HZ = 11.0, 9.0                 # interior half sizes
NAVE = 6.3                         # walkable half width
ARC_Z = 6.6                        # arcade line
GAL_Y = 3.6                        # gallery floor
SPRING = 8.0                       # vault springing at the outer walls
CROWN = 12.0
VR = (HZ * HZ + (CROWN - SPRING) ** 2) / (2 * (CROWN - SPRING))   # the vault's radius (a segment through (+-9, 8) and (0, 12))
VC = CROWN - VR                    # its centre's height
PIERS = [-9.0, -6.0, -3.0, 0.0, 3.0, 6.0, 9.0]
TABLE_Z = 1.8                      # lib.table_z_m: A's table at (-3.4, +z), B's at (3.4, -z)
WINDOWS = [-4.5, -1.5, 1.5, 4.5]
PANELS = [-7.5, 7.5]


def F(s, m):
    return np.broadcast_to(m, s.c.shape)


def vault_y(z):
    return VC + np.sqrt(np.maximum(VR * VR - z * z, 0.0))


def ids(s):
    x, y, z = s.grids()
    vs = s.vs
    return (np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64))


def speck(s, seed):
    """A hash per cell (deterministic), full grid."""
    ix, iy, iz = ids(s)
    return F(s, hash3(ix, iy, iz, seed))


def mark(u, v, R, w):
    """The Ordan mark in a plane (u across, v up): a closed ring of radius R, one stroke rising from its centre up through
    the ring's top, ending above it in a small diamond. Line width w."""
    r = np.sqrt(u * u + v * v)
    ring = np.abs(r - R) < w * 0.5
    stroke = (np.abs(u) < w * 0.5) & (v >= -w * 0.5) & (v < R * 1.42)
    dia = (np.abs(u) + np.abs(v - R * 1.62) * 0.8) < R * 0.3
    return ring | stroke | dia


def shade_rgb(base, k):
    return tuple(np.clip(np.asarray(base) * k, 0, 1))


# ================================================================================================ books

SIMPLE_BOOKS = [False]   # the gallery's shelves (seen from 5 m and more): a set of books one shade, no bands, none pushed in


def book_run(s, x0, x1, y0, hmax, zf, depth, face, rng, folio=False, axis=0, mat="cloth"):
    """A shelf's row of books between x0 and x1 (along `axis`, 0 = x), standing on y0, at most hmax tall, their spines at
    the front plane zf facing `face` (+1: +z), `depth` deep. Sets of 3-12 of one colour and height, gaps, a leaning book,
    now and then a lying stack; spine bands and illegible gilt dots (never letters). Writes cells; returns how many books."""
    vs = s.vs
    lo = s.lo
    ax = axis
    ox = 2 if ax == 0 else 0           # the depth axis
    i0 = int(round((x0 - lo[ax]) / vs))
    i1 = int(round((x1 - lo[ax]) / vs))
    j0 = int(round((y0 - lo[1]) / vs))
    jmax = int(round(hmax / vs))
    kf = int(round((zf - lo[ox]) / vs)) - (1 if face > 0 else 0)
    kd = max(2, int(round(depth / vs)))
    n_books = 0
    i = i0
    shape = s.c.shape

    def put(ii, jj, kk, col):
        idx = [0, 0, 0]
        idx[ax] = ii
        idx[1] = jj
        idx[ox] = kk
        if 0 <= idx[0] < shape[0] and 0 <= idx[1] < shape[1] and 0 <= idx[2] < shape[2]:
            s.c[idx[0], idx[1], idx[2]] = col

    while i < i1:
        ci = rng.choice(len(SPINES), p=np.array(SPINE_W) / sum(SPINE_W))
        base = np.array(SPINES[ci]) * rng.uniform(0.9, 1.08)
        if folio:
            h = int(round(rng.uniform(0.34, 0.42) / vs))
        else:
            h = int(round(rng.uniform(0.21, 0.32) / vs))
        h = min(h, jmax)
        n = int(rng.integers(3, 13))
        banded = rng.random() < 0.55 and not SIMPLE_BOOKS[0]
        gilt = rng.random() < 0.45 and not SIMPLE_BOOKS[0]
        thick = 2 if (folio or rng.random() < 0.25) and vs < 0.06 else 1
        if rng.random() < 0.02 * 3 and i + 6 < i1:
            # A lying stack: 3-4 books flat, each a layer of its own colour.
            w = int(rng.integers(4, 6))
            for L in range(int(rng.integers(2, 4))):
                cc = np.array(SPINES[rng.integers(0, len(SPINES))]) * rng.uniform(0.9, 1.05)
                for ii in range(i, min(i + w - (L % 2), i1)):
                    for kk in range(kd):
                        col = pack(mat, cc if kk < 1 else (PAGE if L >= 0 and kk > 0 and ii not in (i, i + w - 1) else cc * 0.85))
                        put(ii, j0 + L, kf - face * kk, col)
            i += w + 1
            continue
        for b in range(n):
            if i >= i1:
                break
            if rng.random() < 0.06:
                i += 1
                continue
            hb = max(2, h + (0 if rng.random() < 0.8 else int(rng.integers(-1, 2))))
            push = int(rng.random() < 0.3)          # some books pushed in a voxel deeper
            lean = rng.random() < 0.04 and i + thick + 1 < i1
            c = base * (1.0 + 0.05 * (rng.random() - 0.5))
            if SIMPLE_BOOKS[0]:
                push = 0
                c = base
            for t in range(thick):
                for jj in range(hb):
                    sh = 0
                    if lean:
                        sh = int(jj * 0.5)      # its top over the neighbour's gap
                    col = c.copy()
                    rel = jj / max(1, hb - 1)
                    if banded and (abs(rel - 0.14) < 0.08 or abs(rel - 0.86) < 0.08) and hb > 4:
                        col = col * 0.72
                    if gilt and hb > 4 and jj == int(hb * 0.66) and t == 0:
                        col = np.array(GILT) * 0.9
                    for kk in range(kd):
                        k_here = kf - face * (kk + push)
                        if kk == 0:
                            put(i + t + sh, j0 + jj, k_here, pack(mat, col))
                        else:
                            top = jj == hb - 1
                            put(i + t + sh, j0 + jj, k_here, pack("plaster", PAGE) if top else pack(mat, c * 0.8))
            i += thick + (1 if lean else 0)
            n_books += 1
    return n_books


# ================================================================================================ the floor

def lib_floor(s):
    """The floor, 22 x 18 m, one 5 cm voxel thick: the nave's limestone slabs (1.2 m, joints barely darker, each slab its
    own shade), slate bands across the nave at the pier lines, a worn lighter path along the meridian and round the
    tables, the brass meridian with diamonds every 1.5 m, the spawn dials, the bow bars, an old ink stain by each table;
    the aisles' smaller, older, darker flags; the runnels' iron grates (open between the bars: the water is drawn below)."""
    x, y, z = s.grids()
    X = np.broadcast_to(x[:, 0, :], (s.c.shape[0], s.c.shape[2]))
    Z = np.broadcast_to(z[:, 0, :], (s.c.shape[0], s.c.shape[2]))
    rng = np.random.default_rng(701)
    # Nave slabs: rows along x, offset half a slab every other row, centred so the meridian runs down a slab middle.
    row = np.floor((Z + 0.6) / 1.2)
    xs = X + np.mod(row, 2) * 0.6
    col = np.floor(xs / 1.2)
    sid = (row.astype(np.int64) * 131 + col.astype(np.int64)).astype(np.int64)
    h = hash3(row.astype(np.int64), col.astype(np.int64), 0, 702)
    h2 = hash3(row.astype(np.int64), col.astype(np.int64), 1, 703)
    base = np.array(LIME_FLOOR, np.float32)
    rgb = base[None, None, :] * (1.0 + 0.065 * (h - 0.5) * 2)[..., None]
    rgb = rgb * (1.0 + 0.025 * np.stack([h2 - 0.5, (h2 - 0.5) * 0.4, -(h2 - 0.5)], -1))
    jx = xs - col * 1.2
    jz = (Z + 0.6) - row * 1.2
    joint = (jx < s.vs * 0.99) | (jz < s.vs * 0.99)
    rgb[joint] *= 0.9
    nave = np.abs(Z) < ARC_Z
    # Worn: lighter and smoother along the meridian and round the tables (soft, in two steps).
    wear = np.clip(1.0 - np.abs(Z) / 0.9, 0, 1) * (np.abs(X) < 5.4)
    for tx in (-3.4, 3.4):
        tz = -np.sign(tx) * TABLE_Z
        d = np.maximum(np.abs(X - tx) - 0.5, 0) + np.maximum(np.abs(Z - tz) - 1.4, 0)
        wear = np.maximum(wear, np.clip(1.0 - d / 0.7, 0, 1) * 0.8)
    wear = np.round(wear * 2) / 2
    rgb = rgb * (1.0 + 0.06 * wear)[..., None]
    # Hairline cracks on some slabs (2 voxels, low contrast).
    crack_slab = hash3(row.astype(np.int64), col.astype(np.int64), 2, 704) < 0.14
    cu = jx - 0.6 + (jz - 0.6) * (hash3(row.astype(np.int64), col.astype(np.int64), 3, 705) - 0.5) * 1.6
    crack = crack_slab & (np.abs(cu + 0.1 * np.sin(jz * 9.0)) < 0.03) & (jz > 0.2) & (jz < 0.95)
    rgb[crack] *= 0.9
    # Slate bands across the nave at the pier lines.
    band = np.zeros(X.shape, bool)
    for px in PIERS:
        band |= np.abs(X - px) < 0.125
    band &= nave
    bsh = hash3(np.floor(Z / 0.6).astype(np.int64), np.floor(X).astype(np.int64), 0, 706)
    rgb[band] = np.array(SLATE) * (1.0 + 0.05 * (bsh[band] - 0.5))[:, None] * 1.25
    # In the lane (|z| <= 3, the calm the bar asks for) the band is only a shade under the slab (within 0.04 luma),
    # fading to the full slate over the next 0.6 m.
    calm = np.clip((np.abs(Z) - 3.0) / 0.6, 0.0, 1.0)
    slab = np.array(LIME_FLOOR) * 0.9
    rgb[band] = rgb[band] * calm[band][:, None] + slab[None, :] * (1.0 - calm[band][:, None])
    mat = np.full(X.shape, V.MAT_ID["stone"], np.uint32)
    # The meridian (brass, 1 voxel) along z = 0, interrupted by the cistern; diamonds every 1.5 m; dials; bow bars.
    brass = np.zeros(X.shape, bool)
    brass |= (np.abs(Z) < s.vs * 0.5 + 1e-4) & (np.abs(X) < 5.3) & (np.abs(X) > 1.45)
    for k in range(-3, 4):
        cx = k * 1.5
        if abs(cx) < 1.4 or abs(cx) > 5.3:
            continue
        brass |= (np.abs(X - cx) + np.abs(Z)) < 0.1
    slate_disc = np.zeros(X.shape, bool)
    for sx in (-1.0, 1.0):
        dx = X - sx * 6.0
        r = np.sqrt(dx * dx + Z * Z)
        slate_disc |= r < 0.7
        brass |= (np.abs(r - 0.64) < 0.035)
        ang = np.arctan2(Z, dx)
        tick = (np.abs(G.dang(ang, math.pi / 4)) * r < 0.03) & (r > 0.48) & (r < 0.6)
        brass |= tick
        # The mark, its stroke pointing at the cistern (the map's centre): u across, v toward the centre.
        u = Z * sx
        v = -dx * sx
        brass |= mark(u, v + 0.05, 0.14, 0.055) & (r < 0.45)
        # Two brass studs in front of the dial (never a bar across the meridian: no '+', a casting glyph).
        for zz in (-0.22, 0.22):
            brass |= np.sqrt((X - sx * 4.85) ** 2 + (Z - zz) ** 2) < 0.05
    # The dial's field: a dressed limestone a step darker than the slabs (a marked rondel, not a hole), its brass bright.
    rgb[slate_disc] = np.array(LIME_FLOOR) * 0.78
    rgb[brass] = np.array(BRASS) * 1.2
    # A repaired slab by each spawn (point-symmetric, behind the dial's left hand): newer stone, a touch paler and
    # cleaner, flush, low contrast (where the duels wear the floor out).
    for sx in (-1.0, 1.0):
        cx, cz = sx * 7.2, sx * 1.2
        rep_ = (np.abs(X - cx) < 0.6) & (np.abs(Z - cz) < 0.6)
        rgb[rep_] = np.array(LIME_FLOOR) * 1.04
        rgb[rep_ & ((np.abs(np.abs(X - cx) - 0.575) < 0.026) | (np.abs(np.abs(Z - cz) - 0.575) < 0.026))] = np.array(LIME_FLOOR) * 0.93
    mat[brass] = V.MAT_ID["bronze"]
    # An old ink stain by each table (point-symmetric), soft edged.
    for sx in (-1.0, 1.0):
        cx, cz = sx * 3.05, -sx * (TABLE_Z + 1.75)
        d = np.sqrt((X - cx) ** 2 + ((Z - cz) * 1.4) ** 2) + 0.05 * vnoise(X, Z, 0, 0.12, 707)
        rgb[d < 0.16] = rgb[d < 0.16] * 0.62
        rgb[(d >= 0.16) & (d < 0.22)] *= 0.8
    # The aisles (behind the parapet): smaller, older, darker flags.
    aisle = np.abs(Z) >= ARC_Z
    sid2, dist2, n2 = M.flagstones(X, Z, 708, w=(0.4, 0.75), d=(0.35, 0.55))
    sh2 = np.random.default_rng(709).uniform(-1, 1, n2 + 1).astype(np.float32)
    a_rgb = np.array(LIME_FLOOR) * 0.8 * (1.0 + 0.08 * sh2[sid2])[..., None]
    a_rgb[dist2 < 0.05] *= 0.8
    rgb[aisle] = a_rgb[aisle]
    # The runnels: x = 0 from z = +-3 (under the floor in the lane: out of the calm) to the catch basins; a limestone
    # kerb, a mid-grey iron grate (bars along x every 10 cm), never a black line across the view.
    keep = np.ones(X.shape, bool)
    run = (np.abs(X) < 0.2) & (np.abs(Z) > 3.0) & (np.abs(Z) < 8.2)
    kerb = run & (np.abs(X) >= 0.15)
    rgb[kerb] = np.array(LIME_FLOOR) * 0.75
    slot = run & (np.abs(X) < 0.15)
    bar = slot & (np.mod(np.floor(np.abs(Z) / s.vs).astype(np.int64), 2) == 0)
    rgb[bar] = (0.33, 0.33, 0.34)
    mat[bar] = V.MAT_ID["iron"]
    keep &= ~(slot & ~bar)
    cells = (mat << 24) | pack("stone", rgb.reshape(-1, 3)).reshape(X.shape) & 0xFFFFFF
    cells = np.where(keep, cells, 0).astype(np.uint32)
    s.c[:, 0, :] = cells


# ================================================================================================ walls

def lib_wall_side(s):
    """The north outer wall: its inner face at z = -9, 0.8 m thick, up to 12.4 m. Limestone ashlar in big blocks, a plinth,
    pilasters at the pier lines (the one at x = 0 carries the downpipe), a string course under the clerestory, four round-
    headed windows cut through (splayed jambs; the game puts the glass in) and two blind panels painted with star maps of
    our own constellations (dots and lines, no letters). Streaks of grime under the sills, damp at the foot."""
    x, y, z = s.grids()
    G.PER_VOX[0] = False
    wall = (z < -HZ) & (z >= -HZ - 0.8) & (np.abs(x) < HX + 0.8)
    s.put(F(s, wall), G.ashlar("stone", LIME, 0.9, 0.45, 0.06, seed=711, radial=False, vs=0.1, streak=0.6, damp=0.5, mortar=0.88))
    for px in PIERS:
        hw = 0.3 if px == 0 else 0.15
        pil = (np.abs(x - px) < hw) & (z >= -HZ) & (z < -HZ + 0.15) & (y < SPRING)
        s.put(F(s, pil), G.ashlar("stone", shade_rgb(LIME, 1.04), 0.45, 0.45, 0.05, seed=712, radial=False, vs=0.1))
    plinth = (z >= -HZ) & (z < -HZ + 0.1) & (y < 0.3) & (np.abs(x) < HX)
    s.put(F(s, plinth), G.ashlar("stone", shade_rgb(LIME, 0.82), 1.0, 0.3, 0.04, seed=713, radial=False, vs=0.1))
    course = (z >= -HZ) & (z < -HZ + 0.2) & (y >= 7.6) & (y < 7.9) & (np.abs(x) < HX)
    s.put(F(s, course), G.plain("stone", shade_rgb(LIME, 0.86), 0.02, 0.03, seed=714))
    # Windows: carve through, splayed (1.4 m at the glass, 1.8 m at the inner face), round heads.
    for wx in WINDOWS:
        u = x - wx
        depth = np.clip((z + HZ + 0.8) / 0.8, 0, 1)      # 0 at the outer face, 1 at the inner
        half = 0.7 + 0.2 * np.clip((depth - 0.5) * 2, 0, 1)
        spring = 10.9
        op = (np.abs(u) < half) & (y >= 8.0) & ((y < spring) | (u * u + (y - spring) ** 2 < half * half))
        s.carve(F(s, op & wall))
        # The sill: a sloped stone, lighter where the moon falls on it.
        sill = (np.abs(u) < 0.95) & (y >= 7.9) & (y < 8.0) & (z >= -HZ - 0.3) & (z < -HZ + 0.12)
        s.put(F(s, sill), G.plain("stone", shade_rgb(LIME, 0.95), 0.02, 0.02, seed=715))
        # Voussoirs round the head.
        rr = np.sqrt(u * u + (y - spring) ** 2)
        vou = (rr >= 0.9) & (rr < 1.15) & (y >= spring) & (z >= -HZ - 0.05) & (z < -HZ + 0.05)
        s.put(F(s, vou), G.plain("stone", shade_rgb(LIME, 0.88), 0.03, 0.03, seed=716))
        # Grime run down from the sill.
        streak = (np.abs(u) < 0.6) & (y < 7.6) & (y > 4.0) & (z >= -HZ - 0.02) & (z < -HZ + 0.15) & (vnoise(x * 4.0, y * 0.4, 0, 1.0, 717 + int(wx * 10)) > 0.62)
        s.recolor(F(s, streak), pack("stone", shade_rgb(LIME, 0.84)))
    for pxl in PANELS:
        u = x - pxl
        spring = 10.9
        pan = (np.abs(u) < 0.75) & (y >= 8.0) & ((y < spring) | (u * u + (y - spring) ** 2 < 0.75 * 0.75)) & (z >= -HZ - 0.1) & (z < -HZ)
        s.carve(F(s, pan))
        back = (np.abs(u) < 0.75) & (y >= 8.0) & ((y < spring) | (u * u + (y - spring) ** 2 < 0.75 * 0.75)) & (z >= -HZ - 0.2) & (z < -HZ - 0.1)
        rng = np.random.default_rng(718 + int(pxl * 10))
        dots = []
        for _ in range(14):
            dots.append((pxl + rng.uniform(-0.6, 0.6), rng.uniform(8.2, 11.3)))
        def starpaint(ix, iy, iz, X, Y, Z, dots=dots):
            c = np.tile(np.array(STARPANEL, np.float32), (len(X), 1))
            for (dx_, dy_) in dots:
                c[(np.abs(X - dx_) < 0.06) & (np.abs(Y - dy_) < 0.06)] = PARCH
            for a, b in zip(dots[:-1:2], dots[1::2]):
                d = M.seg_dist(X, Y, a, b)
                c[(d < 0.035) & (c[:, 0] < 0.3)] = np.array(PARCH) * 0.7
            return pack("plaster", c)
        s.put(F(s, back), starpaint)
        ring = (np.abs(np.sqrt(u * u + (y - spring) ** 2) - 0.8) < 0.08) & (y >= spring) | (np.abs(np.abs(u) - 0.8) < 0.08) & (y >= 8.0) & (y < spring)
        s.put(F(s, ring & (z >= -HZ - 0.1) & (z < -HZ + 0.05)), G.plain("stone", shade_rgb(LIME, 0.88), 0.03, 0.03, seed=719))
    # The downpipe down the pilaster at x = 0 (lead), from the vault to the catch basin.
    pipe = (np.sqrt(x * x + (z + HZ - 0.24) ** 2) < 0.09) & (y < 8.2) & (y > 0.45)
    s.put(F(s, pipe), pack("rust", LEAD))
    for yy in (1.6, 3.0, 5.0, 7.0):
        s.put(F(s, (np.sqrt(x * x + (z + HZ - 0.24) ** 2) < 0.12) & (np.abs(y - yy) < 0.05) & (z < -HZ + 0.36)), pack("iron", IRON))


def lib_wall_end(s):
    """The east end wall: its inner face at x = +11, 0.8 m thick, closing the vault. The portal at z = 0: a round-headed
    opening 2.2 x 3.2 m, 0.6 m deep, a moulded surround with the Ordan mark on the keystone (carved, not glowing), and a
    door of dark oak under heavy iron. Above it the round window (y 6.5..10.1): tracery of six petals round a hexagonal
    centre, kept in stone (the game puts the glass behind). The backdrop behind the spawn (|z| <= 3, y < 2.8) is calm:
    darker stone, big blocks, joints barely darker."""
    x, y, z = s.grids()
    G.PER_VOX[0] = False
    top = vault_y(np.minimum(np.abs(z), HZ)) + 0.5
    wall = (x >= HX) & (x < HX + 0.8) & (np.abs(z) < HZ + 0.8) & (y < top)
    s.put(F(s, wall), G.ashlar("stone", LIME, 0.9, 0.45, 0.06, seed=721, radial=False, vs=0.1, streak=0.5, damp=0.4, mortar=0.88))
    calm = wall & (np.abs(z) < 3.3) & (y < 3.0)
    s.put(F(s, calm), G.ashlar("stone", LIME_CALM, 1.2, 0.6, 0.025, seed=722, radial=False, vs=0.1, mortar=0.95))
    # Half-piers where the arcades meet the wall, a plinth.
    for sz in (-1.0, 1.0):
        resp = (np.abs(z - sz * ARC_Z) < 0.3) & (x >= HX - 0.3) & (x < HX) & (y < GAL_Y)
        s.put(F(s, resp), G.ashlar("stone", shade_rgb(LIME, 1.03), 0.45, 0.45, 0.05, seed=723, radial=False, vs=0.1))
    plinth = (x >= HX - 0.1) & (x < HX) & (y < 0.3) & (np.abs(z) < HZ)
    s.put(F(s, plinth), G.ashlar("stone", shade_rgb(LIME_CALM, 0.85), 1.2, 0.3, 0.02, seed=724, radial=False, vs=0.1, mortar=0.95))
    # The portal.
    spring = 2.1
    r_op = 1.1
    op = (np.abs(z) < r_op) & (y < 3.2) & ((y < spring) | (z * z + (y - spring) ** 2 < r_op * r_op))
    rr = np.sqrt(z * z + (y - spring) ** 2)
    surround = ((rr >= r_op) & (rr < r_op + 0.35) & (y >= spring)) | ((np.abs(z) >= r_op) & (np.abs(z) < r_op + 0.35) & (y < spring))
    s.put(F(s, surround & (x >= HX - 0.12) & (x < HX + 0.1)), G.ashlar("stone", shade_rgb(LIME_CALM, 0.92), 0.5, 0.45, 0.03, seed=725, radial=False, vs=0.1))
    s.carve(F(s, op & (x < HX + 0.6)))
    # The keystone, standing proud, with the mark carved into it.
    key = (np.abs(z) < 0.25) & (y >= 3.15) & (y < 3.65) & (x >= HX - 0.18) & (x < HX + 0.1)
    s.put(F(s, key), G.plain("stone", shade_rgb(LIME_CALM, 0.95), 0.02, 0.02, seed=726))
    km = mark(z, y - 3.32, 0.09, 0.05) & (x >= HX - 0.18) & (x < HX - 0.08)
    s.carve(F(s, km & key))
    # The door: vertical oak boards, iron straps and studs, two ring handles; set back 0.6 m.
    door = op & (x >= HX + 0.6) & (x < HX + 0.7)
    s.put(F(s, door), G.planks("wood", WALNUT, along=1, width=0.2, var=0.08, seed=727, vs=0.1))
    strap = door & ((np.abs(y - 0.6) < 0.06) | (np.abs(y - 1.7) < 0.06) | (np.abs(y - 2.7) < 0.06) | (np.abs(z) < 0.05))
    s.put(F(s, strap), pack("iron", IRON))
    ring = (np.abs(np.sqrt((np.abs(z) - 0.25) ** 2 + (y - 1.25) ** 2) - 0.09) < 0.035) & (x >= HX + 0.55) & (x < HX + 0.6)
    s.put(F(s, ring), pack("iron", shade_rgb(IRON, 1.6)))
    # The recess' floor: a worn threshold.
    s.put(F(s, op & (x >= HX) & (x < HX + 0.6) & (y < 0.06)), G.plain("stone", shade_rgb(LIME_CALM, 0.8), 0.02, 0.02, seed=728))
    # The round window: carve the disc, keep the tracery.
    cy = 8.3
    R = 1.8
    dz, dy = z, y - cy
    rr = np.sqrt(dz * dz + dy * dy)
    ang = np.arctan2(dy, dz)
    hexr = 0.42 / np.cos(G.dang(ang, math.pi / 3, math.pi / 6))
    trac = (np.abs(rr - hexr) < 0.07) | (np.abs(rr - (R - 0.06)) < 0.09)
    for k in range(6):
        a = k * math.pi / 3
        pc = np.array([math.cos(a), math.sin(a)]) * 1.08
        pr = np.sqrt((dz - pc[0]) ** 2 + (dy - pc[1]) ** 2)
        trac |= (np.abs(pr - 0.56) < 0.06) & (rr > hexr)
    s.carve(F(s, (rr < R) & ~trac & (x >= HX) & (x < HX + 0.8)))
    mould = (rr >= R) & (rr < R + 0.3) & (x >= HX - 0.08) & (x < HX + 0.05)
    s.put(F(s, mould), G.plain("stone", shade_rgb(LIME, 0.9), 0.03, 0.03, seed=729))


# ================================================================================================ the arcade, gallery and vault

def lib_arcade(s):
    """The north arcade on z = -6.6: piers (0.6 m; 1.2 m at x = 0, with the runnel's little arch through its foot), a
    1.0 m parapet between them, segmental arches springing at 2.6 m, the spandrel wall and a string course, the gallery
    floor (3.3..3.6 m) over the aisle, the upper piers to the vault, and under the gallery a plaster ceiling between oak
    beams. Openings over the spiral stairs in the corners."""
    x, y, z = s.grids()
    G.PER_VOX[0] = False
    zc = -ARC_Z
    inz = np.abs(z - zc) < 0.3
    pier_m = np.zeros(s.c.shape, bool)
    for px in PIERS:
        hw = 0.6 if px == 0 else 0.3
        pier_m |= F(s, (np.abs(x - px) < hw) & inz & (y < GAL_Y))
        base = (np.abs(x - px) < hw + 0.06) & (np.abs(z - zc) < 0.36) & (y < 0.3)
        s.put(F(s, base), G.plain("stone", shade_rgb(LIME, 0.85), 0.02, 0.03, seed=731))
        cap = (np.abs(x - px) < hw + 0.08) & (np.abs(z - zc) < 0.38) & (y >= 2.45) & (y < 2.6)
        s.put(F(s, cap), G.plain("stone", shade_rgb(LIME, 0.92), 0.02, 0.03, seed=732))
        # Upper pier, narrower, to the vault.
        up = (np.abs(x - px) < (0.45 if px == 0 else 0.25)) & (np.abs(z - zc) < 0.25) & (y >= GAL_Y) & (y < vault_y(np.abs(z)) + 0.1)
        s.put(F(s, up), G.ashlar("stone", LIME, 0.5, 0.45, 0.05, seed=733, radial=False, vs=0.1))
    s.put(pier_m, G.ashlar("stone", shade_rgb(LIME, 1.02), 0.6, 0.45, 0.05, seed=734, radial=False, vs=0.1))
    # The end responds (half piers at the end walls).
    # Arches: segmental between neighbouring piers, and between the outer piers and the end walls.
    edges = sorted(set([-HX] + PIERS + [HX]))
    for a, b in zip(edges[:-1], edges[1:]):
        ha = 0.0 if a == -HX else (0.6 if a == 0 else 0.3)
        hb = 0.0 if b == HX else (0.6 if b == 0 else 0.3)
        x0, x1 = a + ha, b - hb
        mid, half = (x0 + x1) / 2, (x1 - x0) / 2
        rise = min(0.65, half * 0.55)
        R = (half * half + rise * rise) / (2 * rise)
        cyy = 2.6 + rise - R
        inside = ((x - mid) ** 2 + (y - cyy) ** 2 < R * R) & (y >= 2.6) | (y < 2.6)
        span = (x >= x0) & (x < x1) & inz & (y >= 2.6) & (y < 3.3) & ~inside
        s.put(F(s, span), G.ashlar("stone", LIME, 0.6, 0.35, 0.05, seed=735, radial=False, vs=0.1))
        ring = (x >= x0) & (x < x1) & inz & (y >= 2.6) & ((x - mid) ** 2 + (y - cyy) ** 2 >= R * R) & ((x - mid) ** 2 + (y - cyy) ** 2 < (R + 0.2) ** 2)
        s.recolor(F(s, ring), pack("stone", shade_rgb(LIME, 0.9)))
        # The parapet: 1.0 m, coped in slate.
        par = (x >= x0) & (x < x1) & (np.abs(z - zc) < 0.15) & (y < 0.92)
        s.put(F(s, par), G.ashlar("stone", shade_rgb(LIME, 0.96), 0.7, 0.3, 0.04, seed=736, radial=False, vs=0.1))
        cope = (x >= x0) & (x < x1) & (np.abs(z - zc) < 0.2) & (y >= 0.92) & (y < 1.0)
        s.put(F(s, cope), G.plain("stone", shade_rgb(SLATE, 1.2), 0.02, 0.03, seed=737))
    # The runnel's arch through the foot of the middle pier.
    s.carve(F(s, (np.abs(x) < 0.2) & (y < 0.3) & inz))
    # String course and the gallery floor over the aisle (its nave edge a moulded cornice).
    gal = (z >= -HZ) & (z < zc + 0.3) & (y >= 3.3) & (y < GAL_Y) & (np.abs(x) < HX)
    s.put(F(s, gal), G.plain("stone", shade_rgb(LIME, 0.9), 0.02, 0.03, seed=738))
    corn = (z >= zc + 0.3) & (z < zc + 0.45) & (y >= 3.3) & (y < 3.5) & (np.abs(x) < HX)
    s.put(F(s, corn), G.plain("stone", shade_rgb(LIME, 0.84), 0.02, 0.03, seed=739))
    # The gallery's walking surface: oak boards would look burnable; it is stone flags, a shade warmer.
    walk = gal & (y >= GAL_Y - 0.1)
    s.recolor(F(s, walk), G.ashlar("stone", shade_rgb(LIME_FLOOR, 0.85), 0.6, 0.6, 0.05, seed=740, radial=False, vs=0.1))
    # The aisle ceiling: plaster between oak beams (out of reach).
    ceil = (z >= -HZ) & (z < zc - 0.3) & (y >= 3.2) & (y < 3.3) & (np.abs(x) < HX)
    s.put(F(s, ceil), G.plain("plaster", shade_rgb(PLASTER, 0.85), 0.03, 0.04, seed=741))
    beam = (z >= -HZ) & (z < zc - 0.3) & (y >= 3.0) & (y < 3.2) & (np.abs(np.mod(x + 0.5, 1.0) - 0.5) < 0.08) & (np.abs(x) < HX)
    s.put(F(s, beam), G.grain("wood", WALNUT, along=2, seed=742))
    # Openings over the spiral stairs (aisle corners).
    for sx in (-1.0, 1.0):
        hole = (np.sqrt((x - sx * 10.05) ** 2 + (z + 7.95) ** 2) < 0.95) & (y >= 2.95) & (y < GAL_Y + 0.01)
        s.carve(F(s, hole))


def lib_vault(s):
    """The north half of the barrel vault (z in [-9, 0]): a plaster shell between stone transverse ribs over the pier
    lines and wall ribs at the end walls, lunettes cut back over the clerestory windows and the star panels (each a
    small vault of its own, so only the window lets the moon in), and faint star maps of our own painted on the plaster
    (parchment dots and lines, never glowing, never a five-point star)."""
    x, y, z = s.grids()
    G.PER_VOX[0] = False
    d = np.sqrt((y - VC) ** 2 + z * z)
    shell = (d >= VR) & (d < VR + 0.45) & (np.abs(x) < HX) & (z <= 0.0) & (y >= SPRING - 0.6)
    rng = np.random.default_rng(751)
    stars = [(rng.uniform(-10.5, 10.5), rng.uniform(-8.5, -0.3)) for _ in range(90)]
    lines = []
    for k in range(0, 60, 3):
        a, b, c = stars[k], stars[k + 1], stars[k + 2]
        b = (a[0] + rng.uniform(-1.2, 1.2), a[1] + rng.uniform(-1.0, 1.0))
        c = (b[0] + rng.uniform(-1.0, 1.0), b[1] + rng.uniform(-0.9, 0.9))
        stars[k + 1], stars[k + 2] = b, c
        lines += [(a, b), (b, c)]

    def paint(ix, iy, iz, X, Y, Z):
        c = tint(PLASTER, 0.03, vnoise(X, Y, Z, 1.3, 752))
        for (sx, sz) in stars:
            c[(np.abs(X - sx) < 0.11) & (np.abs(Z - sz) < 0.11)] = PARCH
        for a, b in lines:
            dd = M.seg_dist(X, Z, a, b)
            c[(dd < 0.05) & (c[:, 0] < 0.6)] = np.array(PARCH) * 0.82
        # Darker toward the springing (soot and age).
        k = np.clip((10.0 - Y) / 2.0, 0, 1) * 0.18
        c = c * (1 - k[:, None])
        return pack("plaster", c)
    s.put(F(s, shell), paint)
    ribs = np.zeros(s.c.shape, bool)
    for px in PIERS:
        ribs |= F(s, (np.abs(x - px) < (0.3 if px == 0 else 0.2)) & (d >= VR - 0.3) & (d < VR + 0.45) & (z <= 0.0) & (y >= SPRING - 0.6))
    for sx in (-1.0, 1.0):
        ribs |= F(s, (np.abs(x - sx * (HX - 0.2)) < 0.2) & (d >= VR - 0.3) & (d < VR + 0.45) & (z <= 0.0))
    s.put(ribs, G.ashlar("stone", shade_rgb(LIME, 0.95), 0.5, 0.6, 0.04, seed=753, radial=False, vs=0.2))
    # Lunettes: over each window and panel a small vault running in from the wall, cut into the big one.
    for wx in WINDOWS + PANELS:
        u = x - wx
        sp = 10.9
        rad = 0.95
        prof = (np.abs(u) < rad) & ((y < sp) | (u * u + (y - sp) ** 2 < rad * rad))
        s.carve(F(s, prof & (d >= VR - 0.31) & (z < -1.0)))
        shell_l = ((np.abs(u) >= rad) & (np.abs(u) < rad + 0.3) & (y < sp)) | ((u * u + (y - sp) ** 2 >= rad * rad) & (u * u + (y - sp) ** 2 < (rad + 0.3) ** 2) & (y >= sp))
        s.put(F(s, shell_l & (d >= VR) & (z < -1.0) & (z >= -HZ) & (y >= SPRING) & (y < sp + rad + 0.3)), G.plain("plaster", shade_rgb(PLASTER, 0.8), 0.03, 0.03, seed=754))


# ================================================================================================ cover: the bookcase and the table

CASE_BOARDS = [0.1, 0.55, 0.89, 1.23, 1.57, 1.91, 2.25]


def lib_bookcase(s):
    """A tall double-sided bookcase, 2.4 x 0.6 x 2.7 m (long along x): oak uprights and end panels with the Ordan mark
    carved shallow, a plinth, 7 shelves, a plain cornice; full of books on both faces (seeded sets; folios at the
    bottom)."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    hx, hz = 1.2, 0.3
    ends = (np.abs(x) >= hx - 0.1) & (np.abs(x) < hx) & (np.abs(z) < hz) & (y < 2.55)
    s.put(F(s, ends), G.planks("wood", OAK, along=1, width=0.2, var=0.06, seed=761, vs=0.05))
    mid = (np.abs(x) < 0.05) & (np.abs(z) < hz - 0.04) & (y < 2.55)
    s.put(F(s, mid), G.grain("wood", OAK, along=1, seed=762))
    div = (np.abs(z) < 0.03) & (np.abs(x) < hx) & (y < 2.55)
    s.put(F(s, div), G.planks("wood", shade_rgb(WALNUT, 1.05), along=0, width=0.3, seed=763, vs=0.05))
    plinth = (np.abs(x) < hx) & (np.abs(z) < hz - 0.03) & (y < CASE_BOARDS[0])
    s.put(F(s, plinth), G.grain("wood", WALNUT, along=0, seed=764))
    for by in CASE_BOARDS[1:]:
        board = (np.abs(x) < hx - 0.05) & (np.abs(z) < hz) & (y >= by - 0.05) & (y < by)
        s.put(F(s, board), G.grain("wood", shade_rgb(OAK, 1.06), along=0, seed=765))
    cornice = (np.abs(x) < hx + 0.05) & (np.abs(z) < hz + 0.05) & (y >= 2.5) & (y < 2.7)
    s.put(F(s, cornice), G.grain("wood", WALNUT, along=0, seed=766))
    s.put(F(s, (np.abs(x) < hx + 0.03) & (np.abs(z) < hz + 0.03) & (y >= 2.55) & (y < 2.6)), pack("wood", shade_rgb(OAK, 1.15)))
    # Worn lighter edges on the uprights' fronts (hands).
    wear = ends & (np.abs(z) > hz - 0.06) & (y > 0.8) & (y < 1.7)
    s.recolor(F(s, wear), pack("wood", shade_rgb(OAK, 1.2)))
    # The mark on each end panel's outer face, carved one voxel.
    for sx in (-1.0, 1.0):
        mk = mark(z, y - 1.9, 0.12, 0.05) & (np.abs(x - sx * (hx - 0.025)) < 0.026)
        s.carve(F(s, mk))
    # A duel's old damage on the +x end: two lower boards replaced with paler new oak, and above them the scorch the
    # fire left, faded to a soft brown-black where the old wood was kept (storytelling: duels are fought here).
    endx = ends & (x > 0)
    newp = endx & (y >= 0.25) & (y < 0.85) & (z > -0.05)
    s.recolor(F(s, newp), G.planks("wood", shade_rgb(OAK, 1.32), along=1, width=0.2, var=0.04, seed=769, vs=0.05))
    sc_d = np.sqrt(((z - 0.08) / 0.2) ** 2 + ((y - 1.05) / 0.4) ** 2) + 0.25 * vnoise(z, y, x, 0.1, 768)
    s.recolor(F(s, endx & (sc_d < 0.75) & ~(F(s, (y >= 0.25) & (y < 0.85) & (z > -0.05)))), pack("wood", (0.11, 0.085, 0.07)))
    s.recolor(F(s, endx & (sc_d >= 0.75) & (sc_d < 1.05) & ~(F(s, (y >= 0.25) & (y < 0.85) & (z > -0.05)))), pack("wood", shade_rgb(OAK, 0.6)))
    rng = np.random.default_rng(767)
    for face in (1, -1):
        for k, by in enumerate(CASE_BOARDS[:-1]):
            top = CASE_BOARDS[k + 1] - 0.05
            book_run(s, -hx + 0.1, -0.05, by, top - by - 0.02, face * (hz - 0.05), 0.2, face, rng, folio=(k == 0))
            book_run(s, 0.05, hx - 0.1, by, top - by - 0.02, face * (hz - 0.05), 0.2, face, rng, folio=(k == 0))


def bookcase_labels(s):
    """Chunks for the bookcase: the frame in six pieces (left/right x three heights), the books in rows (per face and
    shelf): 18 pieces; book rows tagged 'bk'."""
    x, y, z = s.grids()
    solid = s.c != 0
    mat = (s.c >> 24)
    isbook = (mat == V.MAT_ID["cloth"]) | (mat == V.MAT_ID["plaster"])
    lab = np.zeros(s.c.shape, np.int32)
    tags = {}
    n = 0
    X, Y, Z = F(s, x), F(s, y), F(s, z)
    for side in (0, 1):
        sm = (X < 0) if side == 0 else (X >= 0)
        for yb, (y0, y1) in enumerate([(-1, 0.9), (0.9, 1.75), (1.75, 9)]):
            n += 1
            lab[solid & ~isbook & sm & (Y >= y0) & (Y < y1)] = n
    for face in (1, -1):
        fm = (Z * face) > 0
        for k in range(len(CASE_BOARDS) - 1):
            n += 1
            lab[solid & isbook & fm & (Y >= CASE_BOARDS[k] - 0.01) & (Y < CASE_BOARDS[k + 1] - 0.04)] = n
            tags[n] = "bk"
    # Any book cell left (a lean over a board): to the nearest labelled neighbour row.
    rest = solid & (lab == 0)
    if rest.any():
        from scipy import ndimage as ndi
        idx = ndi.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
        lab[rest] = lab[tuple(i[rest] for i in idx)]
    return lab, tags


def lib_table(s):
    """A reading table, 1.0 (x) x 2.8 (z) m, top at 0.78 m, a double slanted reading desk along its spine to 1.0 m; four
    chairs pushed fully under; on the desks two open books, a closed inkwell, loose sheets, a reading stone (a glass dome
    on a book), a candle lantern that is NOT lit (the chandeliers light the tables)."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    hx, hz = 0.5, 1.4
    top = (np.abs(x) < hx) & (np.abs(z) < hz) & (y >= 0.73) & (y < 0.78)
    s.put(F(s, top), G.planks("wood", OAK, along=2, width=0.25, var=0.07, seed=771, vs=0.05))
    s.recolor(F(s, top & ((np.abs(x) > hx - 0.06) | (np.abs(z) > hz - 0.06))), pack("wood", shade_rgb(OAK, 1.18)))
    apron = (np.abs(x) < hx - 0.08) & (np.abs(z) < hz - 0.08) & (y >= 0.62) & (y < 0.73) & ((np.abs(x) > hx - 0.14) | (np.abs(z) > hz - 0.14))
    s.put(F(s, apron), G.grain("wood", WALNUT, along=2, seed=772))
    for sx in (-1, 1):
        for sz in (-1, 1):
            leg = (np.abs(x - sx * (hx - 0.12)) < 0.05) & (np.abs(z - sz * (hz - 0.12)) < 0.05) & (y < 0.73)
            s.put(F(s, leg), G.grain("wood", WALNUT, along=1, seed=773))
    # A stretcher along the spine near the floor.
    s.put(F(s, (np.abs(x) < 0.04) & (np.abs(z) < hz - 0.12) & (y >= 0.12) & (y < 0.2)), G.grain("wood", WALNUT, along=2, seed=774))
    # The desk: two slopes meeting at a ridge along z, 0.78 -> 1.0 m, with a lip at the low edge.
    ridge = (np.abs(z) < hz - 0.15) & (y >= 0.78)
    slope = np.abs(x) < 0.4 - (y - 0.78) * 1.6
    desk = ridge & slope & (y < 1.0)
    s.put(F(s, desk), G.planks("wood", shade_rgb(WALNUT, 1.1), along=2, width=0.4, seed=775, vs=0.05))
    lip = (np.abs(np.abs(x) - 0.38) < 0.025) & (np.abs(z) < hz - 0.15) & (y >= 0.78) & (y < 0.84)
    s.put(F(s, lip), pack("wood", shade_rgb(OAK, 1.1)))
    # Chairs, pushed under (inside the footprint): a seat at 0.45, a back to 0.85 that stays under the top's edge.
    for sx in (-1, 1):
        for cz in (-0.7, 0.7):
            cx = sx * 0.22
            seat = (np.abs(x - cx) < 0.2) & (np.abs(z - cz) < 0.2) & (y >= 0.42) & (y < 0.46)
            s.put(F(s, seat), G.planks("wood", OAK, along=2, width=0.1, seed=776, vs=0.05))
            for lx in (-0.16, 0.16):
                for lz in (-0.16, 0.16):
                    s.put(F(s, (np.abs(x - cx - lx) < 0.025) & (np.abs(z - cz - lz) < 0.025) & (y < 0.42)), pack("wood", WALNUT))
            back = (np.abs(x - (cx + sx * 0.2)) < 0.025) & (np.abs(z - cz) < 0.19) & (y >= 0.46) & (y < 0.7)
            s.put(F(s, back), G.grain("wood", WALNUT, along=2, seed=777))
    # On the desks: open books (two page blocks, a spine dip), an inkwell, sheets, the reading stone, the lantern.
    def slope_y(xx):
        return 0.78 + (0.4 - np.abs(xx)) / 1.6
    for (bx, bz, w, l) in [(0.2, -0.55, 0.32, 0.46), (-0.22, 0.6, 0.3, 0.42)]:
        for side, col in ((-1, PARCH), (1, shade_rgb(PARCH, 0.94))):
            zz0 = bz + side * l * 0.25
            pg = (np.abs(x - bx) < w / 2) & (np.abs(z - zz0) < l * 0.24) & (y >= slope_y(x)) & (y < slope_y(x) + 0.05)
            s.put(F(s, pg), pack("plaster", col))
        cov = (np.abs(x - bx) < w / 2 + 0.025) & (np.abs(z - bz) < l / 2 + 0.03) & (y >= slope_y(x) - 0.03) & (y < slope_y(x))
        s.put(F(s, cov), pack("cloth", SPINES[0] if bx > 0 else SPINES[2]))
        # Illegible lines of text: darker dashes (dots and lines, never letters).
        lines = (np.abs(x - bx) < w / 2 - 0.04) & (np.mod(np.floor((z - bz) / 0.05), 2) == 0) & (np.abs(z - bz) < l / 2 - 0.05) & (np.abs(z - bz) > 0.04) & (y >= slope_y(x) + 0.0) & (y < slope_y(x) + 0.05)
        s.recolor(F(s, lines & (hash3(*ids(s), 778) < 0.55)), pack("plaster", shade_rgb(PARCH, 0.72)))
    # Loose sheets on the flat top at the ends.
    for (sxx, szz) in [(0.25, 1.15), (-0.2, -1.2)]:
        sh = (np.abs(x - sxx) < 0.11) & (np.abs(z - szz) < 0.15) & (y >= 0.78) & (y < 0.8)
        s.put(F(s, sh), pack("plaster", PARCH))
    # The inkwell (closed: a dark glass pot with a brass lid) and a quill lying across a sheet.
    s.put(F(s, (np.sqrt((x + 0.3) ** 2 + (z - 1.2) ** 2) < 0.05) & (y >= 0.78) & (y < 0.86)), pack("iron", INK))
    s.put(F(s, (np.sqrt((x + 0.3) ** 2 + (z - 1.2) ** 2) < 0.04) & (y >= 0.86) & (y < 0.89)), pack("bronze", BRASS))
    s.put(F(s, (np.abs(x - 0.25 - (z - 1.15) * 0.4) < 0.015) & (np.abs(z - 1.15) < 0.14) & (y >= 0.8) & (y < 0.82)), pack("cloth", (0.72, 0.70, 0.66)))
    # The reading stone: a clear dome on a closed book (drawn as pale glass, not glowing).
    s.put(F(s, (np.abs(x - 0.25) < 0.08) & (np.abs(z + 1.15) < 0.1) & (y >= 0.78) & (y < 0.82)), pack("cloth", SPINES[1]))
    s.put(F(s, (np.sqrt((x - 0.25) ** 2 + (z + 1.15) ** 2 + (y - 0.82) ** 2) < 0.055) & (y >= 0.82)), pack("glow", (0.55, 0.60, 0.60)))
    # The unlit lantern: an iron frame, a candle stub inside, no flame.
    lx, lz = -0.28, -1.1
    fr = (np.abs(x - lx) < 0.06) & (np.abs(z - lz) < 0.06) & (y >= 0.78) & (y < 1.0)
    edge = (np.abs(np.abs(x - lx) - 0.05) < 0.0126) & (np.abs(np.abs(z - lz) - 0.05) < 0.0126)
    s.put(F(s, fr & (edge | (y < 0.8) | (y >= 0.97))), pack("iron", IRON))
    s.put(F(s, (np.abs(x - lx) < 0.02) & (np.abs(z - lz) < 0.02) & (y >= 0.8) & (y < 0.86)), pack("plaster", CANDLE))
    s.put(F(s, (np.abs(x - lx) < 0.015) & (np.abs(z - lz) < 0.015) & (y >= 1.0) & (y < 1.06)), pack("iron", IRON))


# ================================================================================================ wall shelves

def shelf_unit(s, sections, height, depth, seed, ladders, rows_y):
    """Shelves along x, front at z = +depth/2, back at -depth/2: `sections` [(x0, x1)], uprights at the section ends,
    boards at rows_y, a cornice, books; rolling ladders (on a brass rail) at the sections in `ladders` (indices)."""
    x, y, z = s.grids()
    hz = depth / 2
    rng = np.random.default_rng(seed)
    for si, (x0, x1) in enumerate(sections):
        back = (x >= x0) & (x < x1) & (z >= -hz) & (z < -hz + 0.05) & (y < height)
        s.put(F(s, back), G.planks("wood", shade_rgb(WALNUT, 0.9), along=1, width=0.25, seed=seed + 1, vs=0.05))
        for ux in (x0, x1 - 0.1):
            up = (x >= ux) & (x < ux + 0.1) & (z >= -hz) & (z < hz) & (y < height)
            s.put(F(s, up), G.planks("wood", OAK, along=1, width=0.1, seed=seed + 2, vs=0.05))
        for by in rows_y:
            board = (x >= x0 + 0.1) & (x < x1 - 0.1) & (z >= -hz) & (z < hz) & (y >= by - 0.05) & (y < by)
            s.put(F(s, board), G.grain("wood", shade_rgb(OAK, 1.05), along=0, seed=seed + 3))
        corn = (x >= x0 - 0.03) & (x < x1 + 0.03) & (z >= -hz) & (z < hz + 0.06) & (y >= height - 0.15) & (y < height)
        s.put(F(s, corn), G.grain("wood", WALNUT, along=0, seed=seed + 4))
        plinth = (x >= x0) & (x < x1) & (z >= -hz) & (z < hz - 0.03) & (y < rows_y[0] - 0.05)
        s.put(F(s, plinth), G.grain("wood", WALNUT, along=0, seed=seed + 5))
        for k, by in enumerate(rows_y[:-1]):
            book_run(s, x0 + 0.1, x1 - 0.1, by, rows_y[k + 1] - 0.05 - by - 0.02, hz - 0.04, 0.24, 1, rng, folio=(k == 0))
        # A scholar's chalk tally on the upright's front (strokes, not letters).
        if si == 1:
            for t_ in range(4):
                s.put(F(s, (np.abs(x - (x0 + 0.03)) < 0.026) & (z >= hz - 0.05) & (z < hz) & (np.abs(y - (1.1 + t_ * 0.1)) < 0.02)), pack("plaster", (0.62, 0.6, 0.56)))
    # The brass rail along the top, and the ladders hooked to it, leaning out at 76 degrees.
    xa, xb = sections[0][0], sections[-1][1]
    s.put(F(s, (x >= xa) & (x < xb) & (np.abs(z - (hz + 0.06)) < 0.025) & (np.abs(y - (height - 0.3)) < 0.025)), pack("bronze", shade_rgb(BRASS, 1.15)))
    for si in ladders:
        x0, x1 = sections[si]
        lx = (x0 + x1) / 2 - 0.1
        out = height * 0.25
        for side in (-0.22, 0.22):
            a = np.array([lx + side, height - 0.3, hz + 0.08])
            b = np.array([lx + side, 0.02, hz + 0.08 + out])
            s.put(s.seg_mask(a, b, 0.035), G.grain("wood", OAK, along=1, seed=seed + 7))
        for k in range(1, int((height - 0.4) / 0.3) + 1):
            yy = k * 0.3
            zz = hz + 0.08 + out * (1 - (yy - 0.02) / (height - 0.32))
            s.put(s.seg_mask((lx - 0.22, yy, zz), (lx + 0.22, yy, zz), 0.022), pack("wood", shade_rgb(OAK, 1.2)))
        s.put(s.seg_mask((lx - 0.24, height - 0.3, hz + 0.08), (lx + 0.24, height - 0.3, hz + 0.08), 0.03), pack("iron", IRON))
    # A stack of books waiting to be shelved at the foot of the first ladder.
    if ladders:
        x0, x1 = sections[ladders[0]]
        lx = (x0 + x1) / 2 + 0.45
        for L in range(4):
            c = SPINES[(L * 2 + 1) % len(SPINES)]
            s.put(F(s, (np.abs(x - lx - 0.02 * (L % 2)) < 0.12) & (np.abs(z - (hz + 0.2)) < 0.09) & (y >= L * 0.05) & (y < L * 0.05 + 0.05)), pack("cloth", c))


def lib_shelf_wall(s):
    """An aisle wall-shelf unit 8.4 m long (three sections between the wall's pilasters), 2.9 m tall, 0.45 m deep, its
    front +z; one rolling ladder. The same unit stands at the gallery level."""
    G.PER_VOX[0] = True
    rows = [0.18, 0.62, 0.98, 1.34, 1.70, 2.06, 2.42, 2.75]
    shelf_unit(s, [(-4.2, -1.65), (-1.35, 1.35), (1.65, 4.2)], 2.9, 0.45, 781, [0], rows)


def lib_shelf_gallery(s):
    """The same wall-shelf unit for the gallery level (seen from the nave floor, 5 m and more away, mostly through the
    balustrade): each set of books one shade, no spine bands or gilt (a third fewer triangles)."""
    SIMPLE_BOOKS[0] = True
    try:
        lib_shelf_wall(s)
    finally:
        SIMPLE_BOOKS[0] = False


def lib_shelf_end(s):
    """An end-wall shelf 2.9 m long, 3.2 m tall, 0.45 m deep, its front +z, with its ladder. It stands beside the
    foe's backdrop (the end wall behind a spawn), so its books are calm: each set one shade, no bands or gilt."""
    G.PER_VOX[0] = True
    rows = [0.18, 0.62, 0.98, 1.34, 1.70, 2.06, 2.42, 2.78, 3.05]
    SIMPLE_BOOKS[0] = True
    try:
        shelf_unit(s, [(-1.45, 1.45)], 3.2, 0.45, 791, [0], rows)
    finally:
        SIMPLE_BOOKS[0] = False


def shelf_labels(s, nsec_edges, rows):
    """Chunks for a shelf: per section, the frame in two heights and the books in bands of two rows (tagged 'bk'); the
    ladders go with the frame next to them."""
    x, y, z = s.grids()
    solid = s.c != 0
    mat = s.c >> 24
    isbook = (mat == V.MAT_ID["cloth"]) | (mat == V.MAT_ID["plaster"])
    X, Y = F(s, x), F(s, y)
    lab = np.zeros(s.c.shape, np.int32)
    tags = {}
    n = 0
    for (x0, x1) in nsec_edges:
        sm = (X >= x0 - 0.15) & (X < x1 + 0.15)
        for (y0, y1) in [(-1, 1.5), (1.5, 9)]:
            n += 1
            lab[solid & ~isbook & sm & (Y >= y0) & (Y < y1) & (lab == 0)] = n
        for k in range(0, len(rows) - 1, 2):
            n += 1
            y1 = rows[min(k + 2, len(rows) - 1)] - 0.04
            lab[solid & isbook & sm & (Y >= rows[k] - 0.01) & (Y < y1) & (lab == 0)] = n
            tags[n] = "bk"
    rest = solid & (lab == 0)
    if rest.any():
        from scipy import ndimage as ndi
        idx = ndi.distance_transform_edt(lab == 0, return_distances=False, return_indices=True)
        lab[rest] = lab[tuple(i[rest] for i in idx)]
    return lab, tags


def lib_balustrade(s):
    """The gallery balustrade for two bays between upper piers (8.5 m, with gaps for the piers at +-1.5): an oak handrail
    at 1.0 m, a bottom rail, turned balusters every 0.15 m."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    hx = 4.25
    gap = (np.abs(x + 1.5) < 0.26) | (np.abs(x - 1.5) < 0.26)
    rail = (np.abs(x) < hx) & ~gap & (np.abs(z) < 0.08) & (y >= 0.92) & (y < 1.0)
    s.put(F(s, rail), G.grain("wood", OAK, along=0, seed=801))
    s.put(F(s, (np.abs(x) < hx) & ~gap & (np.abs(z) < 0.1) & (y >= 0.96) & (y < 1.0)), pack("wood", shade_rgb(OAK, 1.22)))
    bot = (np.abs(x) < hx) & ~gap & (np.abs(z) < 0.07) & (y < 0.1)
    s.put(F(s, bot), G.grain("wood", WALNUT, along=0, seed=802))
    u = np.mod(x + 0.075, 0.15) - 0.075
    prof = 0.03 + 0.012 * np.sin((y - 0.1) / 0.82 * math.pi * 2) ** 2
    bal = (np.sqrt(u * u + z * z) < prof) & (y >= 0.1) & (y < 0.92) & (np.abs(x) < hx) & ~gap
    s.put(F(s, bal), G.grain("wood", shade_rgb(OAK, 0.95), along=1, seed=803))
    for px in (-hx + 0.05, -1.5 - 0.31, -1.5 + 0.31, 1.5 - 0.31, 1.5 + 0.31, hx - 0.05):
        s.put(F(s, (np.abs(x - px) < 0.05) & (np.abs(z) < 0.06) & (y < 1.0)), G.grain("wood", WALNUT, along=1, seed=804))


# ================================================================================================ aisle props

def lib_cart(s):
    """A book cart: an oak trough on two wheels and a foot, two shelves of books (two of them chained to an iron hasp:
    the rare ones), 1.0 x 0.5 m, 0.95 m tall."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    body = (np.abs(x) < 0.5) & (np.abs(z) < 0.25) & (y >= 0.25) & (y < 0.95) & ((np.abs(z) > 0.2) | (np.abs(x) > 0.45) | (y < 0.3) | ((y >= 0.6) & (y < 0.64)))
    s.put(F(s, body), G.planks("wood", OAK, along=0, width=0.16, seed=811, vs=0.05))
    for sx in (-1, 1):
        wheel = (np.sqrt((x - sx * 0.32) ** 2 + (y - 0.15) ** 2) < 0.15) & (np.abs(z) > 0.22) & (np.abs(z) < 0.28)
        s.put(F(s, wheel), pack("wood", WALNUT))
        s.put(F(s, (np.abs(np.sqrt((x - sx * 0.32) ** 2 + (y - 0.15) ** 2) - 0.14) < 0.02) & (np.abs(z) > 0.22) & (np.abs(z) < 0.29)), pack("iron", IRON))
    s.put(F(s, (np.abs(x) < 0.03) & (np.abs(z) < 0.03) & (y < 0.25)), pack("wood", WALNUT))
    rng = np.random.default_rng(812)
    book_run(s, -0.45, 0.45, 0.3, 0.29, 0.2, 0.18, 1, rng)
    book_run(s, -0.45, 0.45, 0.64, 0.29, 0.2, 0.18, 1, rng)
    # The chained books: an iron chain looped over two spines on the top shelf to a hasp on the end board.
    s.put(s.seg_mask((0.1, 0.9, 0.22), (0.46, 0.8, 0.22), 0.015), pack("iron", IRON))
    s.put(F(s, (np.abs(x - 0.48) < 0.03) & (np.abs(y - 0.8) < 0.04) & (np.abs(z - 0.2) < 0.06)), pack("iron", shade_rgb(IRON, 1.4)))


def lib_globe(s):
    """A celestial globe on an oak stand: a dark painted sphere (r 0.3) with parchment dots and lines of our own
    constellations, a brass meridian ring, a ring table on four legs; 0.9 m tall."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    cy = 0.6
    d = np.sqrt(x * x + (y - cy) ** 2 + z * z)
    rng = np.random.default_rng(821)
    pts = rng.normal(size=(40, 3))
    pts /= np.linalg.norm(pts, axis=1)[:, None]

    def sky(ix, iy, iz, X, Y, Z):
        n = np.stack([X, Y - cy, Z], 1)
        n /= np.linalg.norm(n, axis=1)[:, None] + 1e-6
        c = np.tile(np.array((0.16, 0.18, 0.24), np.float32), (len(X), 1))
        dots = (n @ pts.T).max(axis=1) > 0.992
        c[dots] = PARCH
        band = np.abs(n[:, 1] - 0.0) < 0.03
        c[band] = np.array(PARCH) * 0.6
        return pack("plaster", c)
    s.put(F(s, d < 0.3), sky)
    s.put(F(s, (np.abs(np.sqrt(x * x + (y - cy) ** 2) - 0.34) < 0.025) & (np.abs(z) < 0.025)), pack("bronze", BRASS))
    ring = (np.abs(np.sqrt(x * x + z * z) - 0.36) < 0.04) & (np.abs(y - cy) < 0.03)
    s.put(F(s, ring), G.grain("wood", OAK, along=0, seed=822))
    for k in range(4):
        a = k * math.pi / 2 + math.pi / 4
        s.put(s.seg_mask((0.33 * math.cos(a), cy, 0.33 * math.sin(a)), (0.26 * math.cos(a), 0.0, 0.26 * math.sin(a)), 0.03), pack("wood", WALNUT))
    s.put(F(s, (np.sqrt(x * x + z * z) < 0.04) & (y < cy - 0.29)), pack("wood", WALNUT))
    s.put(F(s, (np.sqrt(x * x + z * z) < 0.24) & (np.abs(y - 0.12) < 0.025)), pack("wood", WALNUT))


def lib_scroll_rack(s):
    """A honeycomb scroll rack, 1.0 x 0.45 x 1.6 m: an oak frame of square cells, most holding a rolled scroll
    (parchment ends with a dark ribbon), some empty."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    hx, hz, H = 0.5, 0.22, 1.6
    frame = (np.abs(x) < hx) & (np.abs(z) < hz) & (y < H)
    cu = np.mod(x + hx, 0.2)
    cv = np.mod(y - 0.1, 0.2)
    web = (cu < 0.05) | (cv < 0.05) | (y < 0.1) | (np.abs(x) > hx - 0.05) | (y > H - 0.08) | (z < -hz + 0.05)
    s.put(F(s, frame & web), G.planks("wood", OAK, along=1, width=0.2, seed=831, vs=0.05))
    cell_i = np.floor((x + hx) / 0.2).astype(np.int64)
    cell_j = np.floor((y - 0.1) / 0.2).astype(np.int64)
    full = hash3(cell_i, cell_j, 0, 832) < 0.82
    scroll = frame & ~web & full & (np.sqrt((cu - 0.125) ** 2 + (cv - 0.125) ** 2) < 0.07) & (z > -hz + 0.05)
    s.put(F(s, scroll), pack("plaster", PARCH))
    tie = scroll & (np.abs(cu - 0.125) < 0.026) & (z > hz - 0.08)
    s.put(F(s, tie & (hash3(cell_i, cell_j, 1, 833) < 0.6)), pack("cloth", SPINES[0]))
    s.put(F(s, scroll & (np.sqrt((cu - 0.125) ** 2 + (cv - 0.125) ** 2) < 0.026) & (z > hz - 0.06)), pack("wood", WALNUT))


def lib_cabinet(s):
    """A card-catalogue cabinet, 0.8 x 0.5 x 1.3 m: walnut, 5 x 6 small drawers with brass pulls, one pulled out."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    hx, hz, H = 0.4, 0.25, 1.3
    body = (np.abs(x) < hx) & (np.abs(z) < hz) & (y >= 0.1) & (y < H)
    s.put(F(s, body), G.planks("wood", WALNUT, along=1, width=0.16, seed=841, vs=0.05))
    s.put(F(s, (np.abs(x) < hx + 0.03) & (np.abs(z) < hz + 0.03) & (y >= H) & (y < H + 0.05)), pack("wood", OAK))
    for sx in (-1, 1):
        for sz in (-1, 1):
            s.put(F(s, (np.abs(x - sx * (hx - 0.05)) < 0.05) & (np.abs(z - sz * (hz - 0.05)) < 0.05) & (y < 0.1)), pack("wood", WALNUT))
    face = body & (z >= hz - 0.05)
    du = np.mod(x + hx - 0.05, 0.14)
    dv = np.mod(y - 0.15, 0.19)
    seam = (du < 0.026) | (dv < 0.026)
    s.recolor(F(s, face & seam), pack("wood", shade_rgb(WALNUT, 0.7)))
    pull = face & (np.abs(du - 0.075) < 0.026) & (np.abs(dv - 0.1) < 0.026)
    s.put(F(s, pull), pack("bronze", BRASS))
    s.put(F(s, pull & (z >= hz)), pack("bronze", BRASS))
    # The pulled-out drawer: one cell out 0.25 m, its cards showing.
    di, dj = 2, 3
    x0 = -hx + 0.05 + di * 0.14
    y0 = 0.15 + dj * 0.19
    dr = (x >= x0 + 0.026) & (x < x0 + 0.14) & (y >= y0 + 0.026) & (y < y0 + 0.19) & (z >= hz - 0.05) & (z < hz + 0.25)
    s.carve(F(s, dr & (z < hz)))
    box = dr & ((y < y0 + 0.06) | (z >= hz + 0.2) | (np.abs(x - x0 - 0.083) > 0.04))
    s.put(F(s, box), pack("wood", shade_rgb(WALNUT, 1.1)))
    s.put(F(s, dr & ~box & (y < y0 + 0.15)), pack("plaster", PARCH))


def lib_carrel(s):
    """A reading carrel (drawing only, on the gallery): a desk 1.0 x 0.6 m with a panelled back and sides, a book open
    on it, a stool, a candle stub (unlit)."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    s.put(F(s, (np.abs(x) < 0.5) & (np.abs(z) < 0.3) & (y >= 0.72) & (y < 0.77)), G.planks("wood", OAK, along=0, width=0.2, seed=851, vs=0.05))
    s.put(F(s, (np.abs(x) < 0.5) & (z >= -0.3) & (z < -0.25) & (y < 1.4)), G.planks("wood", WALNUT, along=1, width=0.25, seed=852, vs=0.05))
    for sx in (-1, 1):
        s.put(F(s, (np.abs(x - sx * 0.475) < 0.025) & (np.abs(z) < 0.3) & (y < 1.2 - (z + 0.3) * 0.6)), G.planks("wood", WALNUT, along=1, width=0.25, seed=853, vs=0.05))
    s.put(F(s, (np.abs(x) < 0.4) & (z >= -0.25) & (z < -0.05) & (np.abs(y - 1.1) < 0.025)), pack("wood", OAK))
    rng = np.random.default_rng(854)
    book_run(s, -0.38, 0.38, 1.125, 0.25, -0.05, 0.18, 1, rng)
    s.put(F(s, (np.abs(x + 0.05) < 0.16) & (np.abs(z - 0.05) < 0.11) & (y >= 0.77) & (y < 0.8)), pack("plaster", PARCH))
    s.put(F(s, (np.abs(x - 0.36) < 0.02) & (np.abs(z + 0.1) < 0.02) & (y >= 0.77) & (y < 0.86)), pack("plaster", CANDLE))
    stool = (np.sqrt(x * x + (z - 0.6) ** 2) < 0.17) & (y >= 0.42) & (y < 0.46)
    s.put(F(s, stool), pack("wood", OAK))
    for k in range(3):
        a = k * 2 * math.pi / 3
        s.put(s.seg_mask((0.11 * math.cos(a), 0.42, 0.6 + 0.11 * math.sin(a)), (0.15 * math.cos(a), 0.0, 0.6 + 0.15 * math.sin(a)), 0.02), pack("wood", WALNUT))


def lib_desk(s):
    """The librarian's desk (drawing only): a high walnut desk 1.6 x 0.7 m, 1.05 m, with a returns ledger open on it, a
    brass bell, a stack of returned books, a "quiet" plaque that is only an ornament (a raised finger of our own: no
    letters), a cold cup on a saucer, spectacles folded on a page."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    body = (np.abs(x) < 0.8) & (np.abs(z) < 0.35) & (y < 1.0)
    panel = body & ((z > 0.3) | (np.abs(x) > 0.75) | (y > 0.95))
    s.put(F(s, panel), G.planks("wood", WALNUT, along=1, width=0.2, seed=861, vs=0.05))
    s.put(F(s, (np.abs(x) < 0.85) & (np.abs(z) < 0.4) & (y >= 1.0) & (y < 1.05)), G.planks("wood", OAK, along=0, width=0.25, seed=862, vs=0.05))
    s.put(F(s, (np.abs(x + 0.2) < 0.22) & (np.abs(z) < 0.15) & (y >= 1.05) & (y < 1.09)), pack("plaster", PARCH))
    s.put(F(s, (np.abs(x + 0.2) < 0.012) & (np.abs(z) < 0.15) & (y >= 1.05) & (y < 1.09)), pack("cloth", SPINES[0]))
    s.put(F(s, (np.sqrt((x - 0.55) ** 2 + (z + 0.1) ** 2) < 0.06 - (y - 1.05) * 0.5) & (y >= 1.05) & (y < 1.14)), pack("bronze", shade_rgb(BRASS, 1.1)))
    rng = np.random.default_rng(863)
    for L in range(5):
        c = SPINES[rng.integers(0, len(SPINES))]
        s.put(F(s, (np.abs(x - 0.25 - 0.01 * (L % 2)) < 0.12) & (np.abs(z - 0.1) < 0.09) & (y >= 1.05 + L * 0.045) & (y < 1.095 + L * 0.045)), pack("cloth", c))
    s.put(F(s, (np.sqrt((x + 0.62) ** 2 + (z - 0.15) ** 2) < 0.07) & (y >= 1.05) & (y < 1.07)), pack("plaster", (0.66, 0.64, 0.6)))
    s.put(F(s, (np.sqrt((x + 0.62) ** 2 + (z - 0.15) ** 2) < 0.04) & (y >= 1.07) & (y < 1.13)), pack("plaster", (0.62, 0.6, 0.57)))
    s.put(F(s, (np.abs(x + 0.12) < 0.06) & (np.abs(z + 0.05) < 0.012) & (y >= 1.09) & (y < 1.1)), pack("iron", IRON))
    # The plaque on the front: a raised finger in relief on a dark oval.
    u, v = x, y - 0.6
    plaque = ((u / 0.16) ** 2 + (v / 0.2) ** 2 < 1) & (z >= 0.35) & (z < 0.38)
    s.put(F(s, plaque), pack("wood", shade_rgb(WALNUT, 0.7)))
    finger = ((np.abs(u) < 0.025) & (v > -0.05) & (v < 0.13)) | ((np.abs(u) < 0.07) & (v > -0.14) & (v <= -0.05))
    s.put(F(s, plaque & finger), pack("bronze", BRASS))


# ================================================================================================ water, stairs, lights

def lib_cistern(s):
    """The cistern at the centre: a round curb (r 1.3 out, 1.1 in, 0.5 m) in weathered stone with a moulded lip, dark
    and wet inside down to its floor; four leather fire buckets hung on iron hooks on its outer face, a stone dipper on
    the lip, two lead spouts where the runnels come in (z = +-1.1)."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    d = np.sqrt(x * x + z * z)
    curb = (d < 1.3) & (d >= 1.1) & (y < 0.44)
    s.put(F(s, curb), G.ashlar("stone", LIME, 0.6, 0.22, 0.05, seed=871, radial=True, vs=0.05, damp=0.6))
    lip = (d < 1.36) & (d >= 1.06) & (y >= 0.44) & (y < 0.52)
    s.put(F(s, lip), G.plain("stone", shade_rgb(LIME, 1.05), 0.02, 0.03, seed=872))
    s.recolor(F(s, lip & (d > 1.15) & (d < 1.28)), pack("stone", shade_rgb(LIME, 1.12)))
    inner = (d < 1.1) & (y < 0.05)
    s.put(F(s, inner), pack("stone", (0.18, 0.2, 0.2)))
    wet = (d >= 1.1) & (d < 1.15) & (y < 0.4)
    s.recolor(F(s, wet), pack("stone", (0.22, 0.24, 0.23)))
    # Moss at the foot of the curb outside, in clumps.
    moss = (d >= 1.28) & (d < 1.33) & (y < 0.12) & (vnoise(x, y, z, 0.15, 873) > 0.6)
    s.recolor(F(s, moss), pack("stone", (0.24, 0.29, 0.22)))
    for k in range(4):
        a = math.pi / 4 + k * math.pi / 2
        cx, cz = 1.42 * math.cos(a), 1.42 * math.sin(a)
        bd = np.sqrt((x - cx) ** 2 + (z - cz) ** 2)
        rr = 0.1 + (y - 0.05) * 0.06
        bucket = (bd < rr) & (y >= 0.05) & (y < 0.33) & ((bd > rr - 0.03) | (y < 0.08))
        s.put(F(s, bucket), pack("cloth", LEATHER))
        s.put(F(s, (np.abs(bd - rr) < 0.02) & (np.abs(y - 0.24) < 0.02)), pack("iron", IRON))
        s.put(F(s, bucket & (bd <= rr - 0.03)), pack("cloth", shade_rgb(LEATHER, 0.6)))
        hx_, hz_ = 1.31 * math.cos(a), 1.31 * math.sin(a)
        s.put(s.seg_mask((hx_, 0.4, hz_), (cx * 0.98, 0.36, cz * 0.98), 0.018), pack("iron", IRON))
    for sz in (-1, 1):
        sp = (np.abs(x) < 0.05) & (np.abs(z - sz * 1.17) < 0.13) & (np.abs(y - 0.5) < 0.04)
        s.put(F(s, sp), pack("rust", LEAD))
    s.put(F(s, (np.sqrt((x - 1.2) ** 2 + z * z) < 0.07) & (y >= 0.52) & (y < 0.58)), pack("stone", shade_rgb(LIME, 0.9)))
    s.put(s.seg_mask((1.2, 0.56, 0.0), (1.2, 0.56, 0.25), 0.02), pack("stone", shade_rgb(LIME, 0.9)))


def lib_lectern(s):
    """The duel register on its lectern (storytelling: duels are fought here, and since long ago): a walnut post on a
    cross foot, a sloped oak desk (high at the back, -z), the register open on it, its two pages filled with illegible
    tally strokes and dots in columns (never letters), a brass reading chain, a second, older volume on the shelf under
    the desk. 0.6 x 0.5 m, 1.15 m tall; the reader stands on its +z side."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    s.put(F(s, (np.abs(x) < 0.04) & (np.abs(z) < 0.04) & (y < 0.95)), G.grain("wood", WALNUT, along=1, seed=891))
    s.put(F(s, ((np.abs(x) < 0.28) & (np.abs(z) < 0.04) | (np.abs(z) < 0.22) & (np.abs(x) < 0.04)) & (y < 0.06)), pack("wood", shade_rgb(WALNUT, 0.9)))
    s.put(F(s, (np.abs(x) < 0.2) & (np.abs(z) < 0.16) & (y >= 0.5) & (y < 0.54)), pack("wood", OAK))
    for k in range(3):
        s.put(F(s, (np.abs(x + 0.1 - 0.06 * k) < 0.025) & (np.abs(z) < 0.12) & (y >= 0.54) & (y < 0.8 - 0.04 * k)), pack("cloth", SPINES[(k * 2) % len(SPINES)]))
    slope = 0.95 + (-z) * 0.55                  # the desk's top, rising toward -z
    desk = (np.abs(x) < 0.3) & (np.abs(z) < 0.22) & (y >= slope - 0.05) & (y < slope)
    s.put(F(s, desk), G.planks("wood", OAK, along=0, width=0.11, seed=892, vs=0.025))
    s.put(F(s, (np.abs(x) < 0.3) & (z > 0.2) & (z < 0.24) & (y >= slope - 0.02) & (y < slope + 0.03)), pack("wood", WALNUT))
    page = (np.abs(x) < 0.25) & (np.abs(z) < 0.17) & (y >= slope) & (y < slope + 0.025) & (np.abs(x) > 0.012)
    s.put(F(s, page), pack("plaster", PAGE))
    # The entries: short strokes in two columns per page, a dot after each (illegible, our own marks).
    ix, iy, iz = ids(s)
    row = np.floor((z + 0.15) / 0.035)
    col = np.floor((np.abs(x) - 0.03) / 0.1)
    h = hash3(row.astype(np.int64), (col + 7 * (x > 0)).astype(np.int64), 0, 893)
    stroke = page & (np.mod((z + 0.15), 0.035) < 0.012) & (np.mod(np.abs(x) - 0.03, 0.1) < 0.05 + 0.03 * h) & (z < 0.14) & (z > -0.15)
    s.recolor(F(s, stroke), pack("plaster", INK))
    s.recolor(F(s, page & (np.abs(np.mod(np.abs(x) - 0.03, 0.1) - 0.085) < 0.0125) & (np.mod((z + 0.15), 0.035) < 0.012) & (z < 0.14)), pack("plaster", shade_rgb(INK, 2.5)))
    s.put(F(s, (np.abs(x) < 0.012) & (np.abs(z) < 0.18) & (y >= slope) & (y < slope + 0.03)), pack("cloth", LEATHER))
    s.put(s.seg_mask((0.29, slope_at(-0.15), -0.15), (0.32, 0.6, -0.05), 0.008), pack("bronze", BRASS))


def slope_at(zz):
    return 0.95 + (-zz) * 0.55


def lib_buckets(s):
    """By a door: the fire buckets (storytelling: duels burn things): an oak sand bucket with iron hoops, its sand
    pale and dimpled, and a leather water bucket, darker, the water a black disc; a scoop leaning on them. 0.9 x 0.45 m,
    0.45 m tall."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    for cx, leather in ((-0.22, False), (0.22, True)):
        r = np.sqrt((x - cx) ** 2 + z ** 2)
        rr = 0.17 + 0.02 * (y / 0.42)
        wall = (r < rr) & (r >= rr - 0.035) & (y < 0.42)
        bottom = (r < rr) & (y < 0.04)
        if leather:
            s.put(F(s, wall | bottom), pack("cloth", shade_rgb(LEATHER, 0.85)))
            s.put(F(s, (r < rr - 0.03) & (y >= 0.33) & (y < 0.36)), pack("stone", (0.05, 0.07, 0.08)))
        else:
            s.put(F(s, wall | bottom), G.planks("wood", OAK, along=1, width=0.07, seed=901, vs=0.025))
            s.put(F(s, (r < rr - 0.03) & (y >= 0.3) & (y < 0.36 - 0.03 * (np.sin(x * 40) * np.cos(z * 37) > 0.4))), pack("plaster", (0.62, 0.58, 0.5)))
        for hy in (0.08, 0.34):
            s.put(F(s, (r < rr + 0.012) & (r >= rr - 0.01) & (np.abs(y - hy) < 0.018)), pack("iron", IRON))
        s.put(s.seg_mask((cx - 0.19, 0.42, 0.0), (cx + 0.19, 0.43, 0.12), 0.008), pack("iron", IRON))   # the bail, laid down
    s.put(s.seg_mask((0.42, 0.02, 0.12), (0.3, 0.43, 0.14), 0.018), G.grain("wood", shade_rgb(OAK, 1.1), along=1, seed=902))


def lib_basin(s):
    """A catch basin (in an aisle, against the outer wall): a stone trough 0.5 x 0.4 m, 0.4 m high, its water dark."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    tr = (np.abs(x) < 0.25) & (np.abs(z) < 0.2) & (y < 0.4) & ((np.abs(x) > 0.2) | (np.abs(z) > 0.15) | (y < 0.06))
    s.put(F(s, tr), G.ashlar("stone", LIME, 0.5, 0.2, 0.04, seed=881, radial=False, vs=0.05, damp=0.7))
    s.put(F(s, (np.abs(x) < 0.2) & (np.abs(z) < 0.15) & (y >= 0.3) & (y < 0.32)), pack("stone", (0.06, 0.12, 0.14)))


def lib_spiral(s):
    """A stone spiral stair (decoration in this pass): a newel, 20 wedge steps of 0.18 m round it through 300 degrees up
    to the gallery at 3.6 m, an iron rail on its outer edge, and two sand buckets at its foot (fire safety)."""
    x, y, z = s.grids()
    G.PER_VOX[0] = False
    d = np.sqrt(x * x + z * z)
    ang = np.mod(np.arctan2(z, x), 2 * math.pi)
    step_a = (300.0 / 20.0) * math.pi / 180.0
    k = np.floor(ang / step_a)
    top = (k + 1) * 0.18
    st = (d < 0.9) & (d >= 0.12) & (y < top) & (y >= top - 0.22) & (k < 20)
    s.put(F(s, st), G.ashlar("stone", shade_rgb(LIME, 0.95), 0.4, 0.18, 0.05, seed=891, radial=True, vs=0.05))
    s.recolor(F(s, st & (y >= top - 0.05)), pack("stone", shade_rgb(LIME, 1.05)))
    s.put(F(s, (d < 0.14) & (y < GAL_Y + 1.0)), G.plain("stone", LIME, 0.02, 0.03, seed=892))
    rail_y = top + 0.9 - (ang - k * step_a) / step_a * -0.18
    rail = (np.abs(d - 0.86) < 0.03) & (np.abs(y - rail_y) < 0.03) & (k < 20)
    s.put(F(s, rail), pack("iron", IRON))
    posts = (np.abs(d - 0.86) < 0.025) & (np.abs(G.dang(ang, step_a * 2)) * 0.86 < 0.025) & (y < rail_y) & (y > top - 0.05) & (k < 20)
    s.put(F(s, posts), pack("iron", IRON))
    for bx in (-0.55, -0.3):
        bd = np.sqrt((x - bx) ** 2 + (z + 0.75) ** 2)
        b = (bd < 0.11) & (y < 0.3) & ((bd > 0.08) | (y < 0.03))
        s.put(F(s, b), pack("iron", (0.26, 0.2, 0.15)))
        s.put(F(s, (bd < 0.08) & (y >= 0.03) & (y < 0.24)), pack("straw", (0.55, 0.48, 0.36)))


def candle(s, cx, cy, cz, h=0.12, r=0.02):
    """A candle standing on (cx, cy, cz): wax, a wick, a small flame of two values (ember: it glows and flickers)."""
    x, y, z = s.grids()
    d = np.sqrt((x - cx) ** 2 + (z - cz) ** 2)
    s.put(F(s, (d < r) & (y >= cy) & (y < cy + h)), pack("plaster", CANDLE))
    fl = (d < r * 0.9 - (y - cy - h) * 0.25) & (y >= cy + h + 0.005) & (y < cy + h + 0.06)
    s.put(F(s, fl), pack("ember", FLAME))
    s.put(F(s, (d < r * 0.5) & (y >= cy + h + 0.015) & (y < cy + h + 0.04)), pack("ember", FLAME_CORE))


def lib_chandelier(s):
    """An iron chandelier: two hoops (r 0.9 at the bottom, r 0.5 above) on arms from a central shaft with a finial below,
    16 + 8 candles, a chain of links up to the vault (4.8 m). Its origin is the outer hoop's centre."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    d = np.sqrt(x * x + z * z)
    iron = pack("iron", IRON)
    s.put(F(s, (np.abs(d - 0.9) < 0.035) & (np.abs(y) < 0.035)), iron)
    s.put(F(s, (np.abs(d - 0.5) < 0.03) & (np.abs(y - 0.35) < 0.03)), iron)
    s.put(F(s, (d < 0.04) & (y >= -0.35) & (y < 0.9)), iron)
    s.put(F(s, (np.sqrt(x * x + (y + 0.38) ** 2 + z * z) < 0.07)), pack("iron", shade_rgb(IRON, 1.3)))
    for k in range(8):
        a = k * math.pi / 4
        s.put(s.seg_mask((0, 0.1, 0), (0.9 * math.cos(a), 0.0, 0.9 * math.sin(a)), 0.02), iron)
        s.put(s.seg_mask((0, 0.5, 0), (0.5 * math.cos(a), 0.35, 0.5 * math.sin(a)), 0.018), iron)
        s.put(s.seg_mask((0, 0.9, 0), (0.5 * math.cos(a), 0.35, 0.5 * math.sin(a)), 0.012), iron)
    for k in range(16):
        a = k * math.pi / 8 + math.pi / 16
        cx, cz = 0.9 * math.cos(a), 0.9 * math.sin(a)
        s.put(F(s, (np.sqrt((x - cx) ** 2 + (z - cz) ** 2) < 0.045) & (np.abs(y - 0.045) < 0.015)), pack("iron", shade_rgb(IRON, 1.3)))
        candle(s, cx, 0.06, cz, h=0.1 + 0.03 * ((k * 7) % 3) / 2)
    for k in range(8):
        a = k * math.pi / 4 + math.pi / 8
        cx, cz = 0.5 * math.cos(a), 0.5 * math.sin(a)
        candle(s, cx, 0.39, cz, h=0.09 + 0.02 * (k % 2))
    # Wax drips under the outer hoop (a few short pale strings).
    for k in range(0, 16, 3):
        a = k * math.pi / 8 + math.pi / 16
        s.put(F(s, (np.abs(x - 0.9 * math.cos(a)) < 0.013) & (np.abs(z - 0.9 * math.sin(a)) < 0.013) & (y < -0.03) & (y > -0.09 - 0.03 * (k % 2))), pack("plaster", CANDLE))
    # Three chains from the outer hoop to a ring over the shaft, then one chain up.
    for k in range(3):
        a = k * 2 * math.pi / 3
        s.put(s.seg_mask((0.9 * math.cos(a), 0.03, 0.9 * math.sin(a)), (0.0, 1.2, 0.0), 0.012), iron)
    s.put(F(s, (np.abs(np.sqrt(x * x + (y - 1.25) ** 2) - 0.06) < 0.015) & (np.abs(z) < 0.015)), iron)
    link = (y > 1.3) & (y < 4.9)
    li = np.floor((y - 1.3) / 0.1).astype(np.int64)
    even = np.mod(li, 2) == 0
    lu = np.mod(y - 1.3, 0.1) - 0.05
    ring_a = (np.abs(np.sqrt(x * x + lu * lu * 0.5) - 0.03) < 0.013) & (np.abs(z) < 0.013)
    ring_b = (np.abs(np.sqrt(z * z + lu * lu * 0.5) - 0.03) < 0.013) & (np.abs(x) < 0.013)
    s.put(F(s, link & ((even & ring_a) | (~even & ring_b))), iron)


def lib_sconce(s):
    """A brass sconce for a pier's face (mounted at z = 0, standing out along +z): an oval back-plate with the Ordan mark
    raised on it, two arms, two candles. The light is the game's, between the flames."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    plate = ((x / 0.11) ** 2 + ((y - 0.05) / 0.2) ** 2 < 1) & (z >= 0.0) & (z < 0.02)
    s.put(F(s, plate), pack("bronze", shade_rgb(BRASS, 0.85)))
    s.put(F(s, plate & mark(x, y - 0.0, 0.04, 0.0126)), pack("bronze", shade_rgb(BRASS, 1.2)))
    for sx in (-1, 1):
        s.put(s.seg_mask((0, -0.1, 0.02), (sx * 0.11, -0.05, 0.13), 0.012), pack("bronze", BRASS))
        s.put(F(s, (np.sqrt((x - sx * 0.11) ** 2 + (z - 0.13) ** 2) < 0.03) & (np.abs(y + 0.05) < 0.01)), pack("bronze", BRASS))
        candle(s, sx * 0.11, -0.04, 0.13, h=0.12, r=0.018)


def lib_lantern(s):
    """A hanging iron lantern (origin at its hook): a short chain, a pierced cap, four glass sides (pale, the game lights
    the candle inside), a candle."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    iron = pack("iron", IRON)
    s.put(F(s, (np.abs(x) < 0.0126) & (np.abs(z) < 0.0126) & (y > -0.2) & (y <= 0.0)), iron)
    cap = (np.abs(x) + np.abs(z) < 0.16 - (y + 0.22) * 0.0) & (y > -0.3) & (y <= -0.2) & (np.maximum(np.abs(x), np.abs(z)) < 0.03 + (-0.2 - y) * 1.2)
    s.put(F(s, cap), iron)
    box = (np.maximum(np.abs(x), np.abs(z)) < 0.11) & (y > -0.62) & (y <= -0.3)
    edges = (np.abs(np.abs(x) - 0.1) < 0.0126) & (np.abs(np.abs(z) - 0.1) < 0.0126)
    s.put(F(s, box & (edges | (y < -0.6) | (y > -0.32))), iron)
    glass = box & ~edges & (np.maximum(np.abs(x), np.abs(z)) >= 0.0875) & (y >= -0.6) & (y <= -0.32)
    s.put(F(s, glass), pack("glow", (0.78, 0.66, 0.48)))
    candle(s, 0.0, -0.6, 0.0, h=0.1, r=0.025)


def lib_book(s, seed):
    """A closed book lying flat (the loose, animatable ones): a cover in one of the spine leathers, the page block
    showing on three edges, bands on the spine."""
    x, y, z = s.grids()
    G.PER_VOX[0] = True
    rng = np.random.default_rng(seed)
    w, l, t = rng.uniform(0.15, 0.2), rng.uniform(0.21, 0.28), rng.uniform(0.04, 0.07)
    if seed % 5 == 4:
        w, l, t = 0.27, 0.38, 0.07          # a folio
    c = np.array(SPINES[seed % len(SPINES)])
    if seed % len(SPINES) == 5:
        c = np.array(SPINES[0])
    cover = (np.abs(x) < w / 2) & (np.abs(z) < l / 2) & (y < t)
    s.put(F(s, cover), pack("cloth", c))
    pages = (np.abs(x) < w / 2 - 0.01) & (np.abs(z) < l / 2 - 0.01) & (x > -w / 2 + 0.02) & (y >= 0.01) & (y < t - 0.01)
    s.put(F(s, pages), pack("plaster", PAGE))
    s.put(F(s, cover & (x < -w / 2 + 0.02) & ((np.abs(z - l * 0.3) < 0.012) | (np.abs(z + l * 0.3) < 0.012))), pack("cloth", c * 0.7))


def lib_book_a(s):
    lib_book(s, 0)


def lib_book_b(s):
    lib_book(s, 1)


def lib_book_c(s):
    lib_book(s, 2)


def lib_book_d(s):
    lib_book(s, 3)


def lib_book_e(s):
    lib_book(s, 4)


# ================================================================================================ export

MODELS = {
    # name: (lo, hi, builder, voxel size)
    "lib_floor": ((-HX, -0.05, -HZ), (HX, 0.0, HZ), lib_floor, 0.05),
    "lib_wall_side": ((-HX - 0.8, 0.0, -HZ - 0.8), (HX + 0.8, 12.4, -HZ + 0.4), lib_wall_side, 0.1),
    "lib_wall_end": ((HX - 0.4, 0.0, -HZ - 0.8), (HX + 0.8, 12.6, HZ + 0.8), lib_wall_end, 0.1),
    "lib_arcade": ((-HX, 0.0, -HZ), (HX, 10.4, -ARC_Z + 0.5), lib_arcade, 0.1),
    "lib_vault": ((-HX, SPRING - 0.6, -HZ), (HX, CROWN + 0.6, 0.0), lib_vault, 0.2),
    "lib_bookcase": ((-1.3, 0.0, -0.4), (1.3, 2.75, 0.4), lib_bookcase, 0.05),
    "lib_table": ((-0.55, 0.0, -1.45), (0.55, 1.1, 1.45), lib_table, 0.025),
    "lib_shelf_wall": ((-4.25, 0.0, -0.25), (4.25, 2.95, 1.25), lib_shelf_wall, 0.05),
    "lib_shelf_end": ((-1.5, 0.0, -0.25), (1.5, 3.25, 1.25), lib_shelf_end, 0.05),
    "lib_shelf_gallery": ((-4.25, 0.0, -0.25), (4.25, 2.95, 1.25), lib_shelf_gallery, 0.05),
    "lib_balustrade": ((-4.3, 0.0, -0.15), (4.3, 1.0, 0.15), lib_balustrade, 0.05),
    "lib_cart": ((-0.55, 0.0, -0.3), (0.55, 1.0, 0.3), lib_cart, 0.025),
    "lib_globe": ((-0.42, 0.0, -0.42), (0.42, 0.95, 0.42), lib_globe, 0.025),
    "lib_scroll_rack": ((-0.55, 0.0, -0.25), (0.55, 1.65, 0.25), lib_scroll_rack, 0.05),
    "lib_cabinet": ((-0.45, 0.0, -0.3), (0.45, 1.4, 0.55), lib_cabinet, 0.025),
    "lib_carrel": ((-0.55, 0.0, -0.35), (0.55, 1.45, 0.85), lib_carrel, 0.025),
    "lib_desk": ((-0.9, 0.0, -0.45), (0.9, 1.35, 0.45), lib_desk, 0.025),
    "lib_cistern": ((-1.6, 0.0, -1.6), (1.6, 0.6, 1.6), lib_cistern, 0.05),
    "lib_basin": ((-0.3, 0.0, -0.25), (0.3, 0.45, 0.25), lib_basin, 0.05),
    "lib_lectern": ((-0.35, 0.0, -0.3), (0.35, 1.2, 0.3), lib_lectern, 0.0125),
    "lib_buckets": ((-0.45, 0.0, -0.25), (0.45, 0.45, 0.25), lib_buckets, 0.025),
    "lib_spiral": ((-0.95, 0.0, -0.95), (0.95, 4.6, 0.95), lib_spiral, 0.05),
    "lib_chandelier": ((-1.0, -0.45, -1.0), (1.0, 4.9, 1.0), lib_chandelier, 0.025),
    "lib_sconce": ((-0.16, -0.2, 0.0), (0.16, 0.26, 0.18), lib_sconce, 0.0125),
    "lib_lantern": ((-0.13, -0.65, -0.13), (0.13, 0.0, 0.13), lib_lantern, 0.0125),
    "lib_book_a": ((-0.15, 0.0, -0.2), (0.15, 0.08, 0.2), lib_book_a, 0.0125),
    "lib_book_b": ((-0.15, 0.0, -0.2), (0.15, 0.08, 0.2), lib_book_b, 0.0125),
    "lib_book_c": ((-0.15, 0.0, -0.2), (0.15, 0.08, 0.2), lib_book_c, 0.0125),
    "lib_book_d": ((-0.15, 0.0, -0.2), (0.15, 0.08, 0.2), lib_book_d, 0.0125),
    "lib_book_e": ((-0.15, 0.0, -0.2), (0.15, 0.08, 0.2), lib_book_e, 0.0125),
}
# What breaks, and how: model -> ("labels", label function) for structured chunks, or export_chunks' arguments.
SHELF_ROWS = [0.18, 0.62, 0.98, 1.34, 1.70, 2.06, 2.42, 2.75]
END_ROWS = [0.18, 0.62, 0.98, 1.34, 1.70, 2.06, 2.42, 2.78, 3.05]
CHUNKS = {
    "lib_bookcase": dict(labels=bookcase_labels, fresh=(0.62, 0.46, 0.30)),
    "lib_shelf_wall": dict(labels=lambda s: shelf_labels(s, [(-4.2, -1.65), (-1.35, 1.35), (1.65, 4.2)], SHELF_ROWS), fresh=(0.62, 0.46, 0.30)),
    "lib_shelf_end": dict(labels=lambda s: shelf_labels(s, [(-1.45, 1.45)], END_ROWS), fresh=(0.62, 0.46, 0.30)),
    "lib_shelf_gallery": dict(labels=lambda s: shelf_labels(s, [(-4.2, -1.65), (-1.35, 1.35), (1.65, 4.2)], SHELF_ROWS), fresh=(0.62, 0.46, 0.30)),
    "lib_table": dict(k=12, seed=31, fresh=(0.66, 0.5, 0.33)),
    "lib_balustrade": dict(labels=lambda s: bins_labels(s, 0, [-4.3, -3.0, -1.75, -0.6, 0.6, 1.75, 3.0, 4.3]), fresh=(0.66, 0.5, 0.33)),
    "lib_cart": dict(k=8, seed=35, fresh=(0.66, 0.5, 0.33)),
    "lib_globe": dict(k=7, seed=37, fresh=(0.66, 0.5, 0.33)),
    "lib_scroll_rack": dict(k=9, seed=39, fresh=(0.66, 0.5, 0.33)),
    "lib_cabinet": dict(k=8, seed=41, fresh=(0.66, 0.5, 0.33)),
    "lib_lectern": dict(k=6, seed=43, fresh=(0.66, 0.5, 0.33)),
    "lib_buckets": dict(k=6, seed=47, fresh=(0.66, 0.5, 0.33)),
}


def bins_labels(s, axis, edges):
    """Chunks as slabs along one axis (a long thin thing: a balustrade): every cell between two edges is one piece."""
    g = F(s, s.grids()[axis])
    lab = np.zeros(s.c.shape, np.int32)
    for k in range(len(edges) - 1):
        lab[(s.c != 0) & (g >= edges[k]) & (g < edges[k + 1])] = k + 1
    return lab, {}


def export_labeled(name, sc, lab, tags, fresh, amount=0.5, seed=1):
    """export_chunks with the pieces given (lab: 1..n per cell), not a random fracture: the same node names
    (`c07_l42_g1_n3-5-9`), plus `_bk` on a piece of books (the animation school finds what fell by it)."""
    from scipy import ndimage as ndi
    ids_ = [i for i in np.unique(lab) if i > 0]
    remap = np.zeros(lab.max() + 2, np.int32)
    tg = {}
    for j, i in enumerate(ids_):
        remap[i] = j + 1
        if i in tags:
            tg[j + 1] = tags[i]
    lab = remap[lab]
    n = len(ids_)
    colored = M._fresh(sc, lab, fresh, amount, seed + 91)
    nbrs = [set() for _ in range(n + 1)]
    for ax in range(3):
        a = np.moveaxis(lab, ax, 0)
        x, y = a[:-1], a[1:]
        m = (x > 0) & (y > 0) & (x != y)
        for u, w in set(zip(x[m].tolist(), y[m].tolist())):
            nbrs[u].add(w)
            nbrs[w].add(u)
    ground_iy = int(np.floor((0.06 - sc.lo[1]) / sc.vs))
    meshes = {}
    tris = 0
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
        grounded = int(ix[1].min() <= ground_iy)
        nb = "-".join(str(j - 1) for j in sorted(nbrs[i])) or "x"
        node = "c%02d_l%d_g%d_n%s" % (i - 1, max(1, litres), grounded, nb)
        if tg.get(i):
            node += "_" + tg[i]
        meshes[node] = {mat: arr for (g, mat), arr in prims.items()}
        tris += sum(len(a[3]) // 3 for a in meshes[node].values())
    V.write_glb(os.path.join(OUT, name + ".glb"), meshes, sc.vs)
    print("%s.glb: %d pieces (%d of books), %d triangles" % (name, n, len(tg), tris))
    return n


# Faces no camera inside the hall ever sees, dropped at export: (axis, sign, plane) culls a face whose normal is
# `sign` along `axis` when sign * its plane >= sign * plane (the backs of the wall shelves against the wall, the
# outer faces of the outer walls, everything facing up above the vault's springing).
CULL = {
    "lib_shelf_wall": [(2, -1, -0.2)],
    "lib_shelf_end": [(2, -1, -0.2)],
    "lib_shelf_gallery": [(2, -1, -0.2)],
    "lib_wall_side": [(2, -1, -HZ - 0.7), (1, 1, 8.5)],
    "lib_wall_end": [(0, 1, HX + 0.7), (1, 1, 8.5)],
    "lib_vault": [(1, 1, 8.5)],
    "lib_arcade": [(1, 1, 8.5)],
}
# The per-voxel shading of stone, wood, iron and brass is snapped to steps of QUANT/255 per channel before meshing: the
# grain and the weathering stay, and the greedy mesher merges the runs the snapping makes equal (about half the
# triangles of a shelf). Book cloth and flames keep every shade.
QUANT = 10


def quantize(sc):
    c = sc.c
    m = c >> 24
    sel = (c != 0) & (m != V.MAT_ID["cloth"]) & (m != V.MAT_ID["ember"])
    q = lambda v: np.clip(np.round(v.astype(np.float32) / QUANT) * QUANT, 0, 255).astype(np.uint32)
    r, g, b = q((c >> 16) & 255), q((c >> 8) & 255), q(c & 255)
    sc.c[...] = np.where(sel, (m.astype(np.uint32) << 24) | (r << 16) | (g << 8) | b, c).astype(c.dtype)


def export_culled(name, sc):
    pos, nrm, col, ao = V.mesh(sc)
    keep = np.ones(len(pos), bool)
    for ax, sg, pl in CULL.get(name, []):
        plane = pos[:, 0, ax]
        keep &= ~((nrm[:, 0] == ax) & (nrm[:, 1] == sg) & (sg * plane >= sg * pl - 1e-4))
    prims = V.primitives((pos[keep], nrm[keep], col[keep], ao[keep]))
    meshes = {name: {m: arr for (g, m), arr in prims.items()}}
    tris = V.write_glb(os.path.join(OUT, name + ".glb"), meshes, sc.vs)
    print("%s.glb: %d triangles (%d faces culled)" % (name, tris, int((~keep).sum())))


def build(name):
    lo, hi, fn, vs = MODELS[name]
    sc = V.Sculpt(vs, lo, hi)
    G.PER_VOX[0] = True
    fn(sc)
    quantize(sc)
    export_culled(name, sc)
    if name in CHUNKS:
        spec = dict(CHUNKS[name])
        if "labels" in spec:
            lab, tags = spec["labels"](sc)
            export_labeled(name + "_chunks", sc, lab, tags, spec["fresh"])
        else:
            M.export_chunks(name + "_chunks", sc, **spec)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    names = sys.argv[1:] or list(MODELS)
    for nm in names:
        build(nm)
