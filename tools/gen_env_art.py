"""Ordan's environment art: the Duel Courtyard's dressing pass (docs/maps/courtyard_dressing.md, judged against
docs/style/environment_bar.md). Voxel models written to art/voxel/env_*.glb for scripts/ordan/maps/courtyard_dressing.gd:

    env_floor                  the dressed floor, 20 x 16 m: the calm duel field, its border, the rondels, the strip, the apron
    env_wall_side(_top)        the long walls: the gate and its vestibule, lancet windows, blind arches, pilasters, ivy corners
    env_wall_end(_top)         the end walls: the dark oak door behind each spawn, the calm bays, the corner ivy
    env_statue_carto/_scribe   the two founders on their plinths (bareheaded), votive candles at their feet
    env_bench, env_notice, env_lectern, env_urn  (+ _chunks)   the lived-in props that break (wood, clay)
    env_banner                 the academy livery on its rod (the game sways it)
    env_range_side/_end        the college ranges right behind the walls (near skyline)
    env_mid_hall, env_mid_library, env_mid_tower                the mid skyline (the Great Hall, the Library and its dome)
    env_far                    the far ring of roofs, two far towers and the north ridge (low detail)

All of it is our own code (no generative AI, no bought or ripped assets). Built on Wrecksmith's sculpting kit (tools/voxlib.py,
tools/gen_voxel_art.py, tools/gen_map_art.py); every random choice is seeded. Materials beyond the kit's own (slate, brass,
glass, puddle, leaf, lamp) are named on the surfaces and given their shading by the dressing script.

    python3 tools/gen_env_art.py              # everything
    python3 tools/gen_env_art.py env_floor    # one model (and its chunks)
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, vnoise, pack  # noqa: E402
import gen_voxel_art as G  # noqa: E402
import gen_map_art as M  # noqa: E402

# The environment's own materials: the dressing script (scripts/ordan/maps/courtyard_dressing.gd, ENV_KINDS) shades them.
for _i, _n in ((40, "slate"), (41, "brass"), (42, "glass"), (43, "puddle"), (44, "leaf"), (45, "lamp"), (46, "glassdark"), (47, "warmlit")):
    V.MATS[_i] = _n
    V.MAT_ID[_n] = _i

# ---- palette (sRGB albedo). Night stone a little darker than the old kit's, so the wizards and the magic read first.
STONE = (0.42, 0.42, 0.45)
STONE_DARK = (0.30, 0.30, 0.34)
STONE_WARM = (0.44, 0.42, 0.40)
FIELD = (0.40, 0.40, 0.43)
SETT = (0.36, 0.36, 0.385)
SLATE = (0.22, 0.23, 0.26)
BRASS = (0.55, 0.42, 0.23)
MOSS = (0.26, 0.32, 0.24)
IRON = (0.10, 0.10, 0.11)
OAK = (0.26, 0.17, 0.11)
OAK_DARK = (0.17, 0.11, 0.07)
WALNUT = (0.30, 0.20, 0.13)
LEATHER = (0.30, 0.19, 0.12)
PARCH = (0.72, 0.68, 0.58)
PAPER = (0.70, 0.66, 0.57)
INK = (0.12, 0.11, 0.12)
PLASTER = (0.55, 0.47, 0.38)
GLASS_LIT = (0.95, 0.66, 0.34)
GLASS_DARK = (0.10, 0.09, 0.10)
LIVERY = (0.15, 0.16, 0.25)
STATUE = (0.36, 0.36, 0.37)
LEAVES = [(0.17, 0.23, 0.15), (0.21, 0.27, 0.17), (0.25, 0.30, 0.20)]
ROOF = (0.13, 0.14, 0.18)
FAR = (0.07, 0.08, 0.11)


def F(s, m):
    """A mask over the whole grid (the grids broadcast)."""
    return np.broadcast_to(m, s.c.shape)


def rgb_put(s, mask, mat, fn):
    """Fills `mask` with material `mat` and colours fn(x, y, z, ix, iy, iz) -> (k, 3)."""
    def f(ix, iy, iz, x, y, z):
        c = np.asarray(fn(x, y, z, ix, iy, iz), np.float32)
        if c.ndim == 1:
            c = np.tile(c, (len(x), 1))
        return pack(mat, c)
    s.put(F(s, mask), f)


def shade(base, k):
    """(k,) multipliers -> (k, 3) colours."""
    return np.asarray(base, np.float32)[None, :] * np.asarray(k, np.float32)[:, None]


def ashlar_fn(base, bl, bh, seed, var=0.05, mortar=0.93, along="x", grime=None, moss_h=0.0, damp=0.0):
    """Dressed stone in big blocks: one shade per block (so faces merge into big quads), calm joints (mortar), slow
    weathering patches (per block), grime streaks below `grime` (y) and moss on the plinth up to `moss_h` (in 2+ voxel
    clumps: never single-voxel speckle)."""
    def fn(x, y, z, ix, iy, iz):
        u = x if along == "x" else z
        row = np.floor(y / bh)
        sh = u + np.mod(row, 2) * bl * 0.5
        b = np.floor(sh / bl)
        hb = hash3(b.astype(np.int64), row.astype(np.int64), 0, seed)
        big = vnoise((b + 0.5) * bl, (row + 0.5) * bh, 0.0, 2.3, seed + 1)
        k = (1.0 + var * (hb - 0.5) * 2.0) * (1.0 + 0.06 * (big - 0.5) * 2.0)
        within = sh - b * bl
        jy = y - row * bh
        joint = (within < 0.0499) | (jy < 0.0499)
        k = np.where(joint, k * mortar, k)
        c = shade(base, k)
        if grime is not None:
            # Rain run off the cornice: vertical streaks in 3 steps, in columns 2 voxels wide.
            col = np.floor(u / 0.1)
            st = vnoise(col * 0.37, 0.0, 0.0, 1.0, seed + 5)
            depth = (grime - y) / (0.6 + 1.6 * st)
            g = np.clip(np.where(y > grime - 1.6, 1.0 - np.clip(depth, 0, 1), 0.0) * (st > 0.45), 0, 1)
            g = np.round(g * 3) / 3
            c = c * (1.0 - 0.22 * g)[:, None]
        if damp > 0:
            k2 = np.round(np.clip((0.5 - y) / 0.5, 0, 1) * 3) / 3 * damp
            c = c * (1 - 0.35 * k2)[:, None]
        if moss_h > 0:
            cl = vnoise(np.floor(u / 0.1), np.floor(y / 0.1), 0.0, 2.0, seed + 9)
            mm = (y < moss_h * (0.4 + cl)) & (cl > 0.5)
            c[mm] = np.asarray(MOSS, np.float32) * (0.9 + 0.2 * cl[mm, None])
        return c
    return fn


def plain_fn(base, var=0.04, cell=0.3, seed=1):
    """One material with slow patches (per `cell`-sized block)."""
    def fn(x, y, z, ix, iy, iz):
        n = vnoise(np.floor(x / cell), np.floor(y / cell), np.floor(z / cell), 1.0, seed)
        return shade(base, 1.0 + var * (np.round(n * 4) / 4 - 0.5) * 2.0)
    return fn


def const(c):
    return lambda x, y, z, ix, iy, iz: np.asarray(c, np.float32)


def leaves_fn(seed, dark_inside=None):
    """Voxel leaves in three muted greens, clumped (2-4 voxel clumps), darker inside the mass."""
    pal = np.asarray(LEAVES, np.float32)

    def fn(x, y, z, ix, iy, iz):
        h = hash3((ix // 2).astype(np.int64), (iy // 2).astype(np.int64), (iz // 2).astype(np.int64), seed)
        c = pal[np.minimum((h * 3).astype(int), 2)]
        if dark_inside is not None:
            c = c * dark_inside(x, y, z)[:, None]
        return c
    return fn


def ordan_mark(u, v, r=0.16, w=0.05, stem=0.30, dia=0.06):
    """The Ordan mark in a plane (u across, v up, metres from its centre): a closed ring of radius r, a single stroke
    rising from the centre up through the ring's top to a small diamond above it. Returns a bool mask."""
    d = np.sqrt(u * u + v * v)
    ring = np.abs(d - r) < w * 0.5
    stroke = (np.abs(u) < w * 0.5) & (v >= 0.0) & (v < stem)
    diamond = (np.abs(u) + np.abs(v - stem - dia * 0.6) < dia)
    return ring | stroke | diamond


# ====================================================================== the floor

def env_floor(s):
    x, y, z = s.grids()
    nx, ny, nz = s.c.shape
    X = np.broadcast_to(x[:, 0, :], (nx, nz))
    Z = np.broadcast_to(z[:, 0, :], (nx, nz))
    ix2 = np.broadcast_to(np.arange(nx)[:, None], (nx, nz))
    iz2 = np.broadcast_to(np.arange(nz)[None, :], (nx, nz))
    rgb = np.zeros((nx, nz, 3), np.float32)
    mat = np.full((nx, nz), V.MAT_ID["stone"], np.uint32)
    sunk = np.zeros((nx, nz), bool)
    AX, AZ = np.abs(X), np.abs(Z)
    field = (AX < 7.5) & (AZ < 4.5)
    # ---- the duel field: big dressed slabs 1.5 (x) by 1.0 (z), courses offset by half a slab; point-symmetric layout.
    row = np.floor(Z + 4.5)                     # 0..8
    off = np.mod(row, 2) * 0.75
    col = np.floor((X + 7.5 - off) / 1.5)
    within_x = (X + 7.5 - off) - col * 1.5
    within_z = (Z + 4.5) - row
    # A slab's twin under the half turn: row' = 8 - row, col' from -x. Shade by the canonical pair so twins match.
    xc = -7.5 + off + (col + 0.5) * 1.5
    zc = -4.5 + row + 0.5
    key_a = np.round(xc * 4).astype(np.int64) * 1000 + np.round(zc * 4).astype(np.int64)
    key_b = np.round(-xc * 4).astype(np.int64) * 1000 + np.round(-zc * 4).astype(np.int64)
    key = np.minimum(key_a, key_b)
    hs = hash3(key, 0, 0, 601)
    k = 1.0 + 0.075 * (hs - 0.5) * 2.0          # +-0.03 albedo around 0.40
    warm = (hash3(key, 1, 0, 601) - 0.5) * 0.03
    c = shade(FIELD, k.ravel()).reshape(nx, nz, 3)
    c[..., 0] += warm
    c[..., 2] -= warm
    # Worn path: smoother and a touch lighter from each rondel to the fountain and round the low walls.
    worn = (AZ < 0.9) & (AX > 1.6) & (AX < 6.8)
    worn |= (np.abs(AX - 3.5) < 0.75) & (AZ < 2.2)
    c[worn] *= 1.06
    # Repairs after duels: 4 slabs and their twins, cleaner and warmer.
    rep_keys = np.unique(key[field & (hash3(key, 2, 0, 603) < 0.05)])[:4]
    rep = np.isin(key, rep_keys)
    c[rep] = np.asarray((0.45, 0.43, 0.42), np.float32)
    # Hairline cracks on ~15 % of slabs: a wandering 2-voxel line, only a little darker.
    crk = (hash3(key, 3, 0, 605) < 0.15) & ~rep
    ang = hash3(key, 4, 0, 605) * math.pi
    lx = within_x - 0.75
    lz = within_z - 0.5
    lx = np.where(key == key_a, lx, -lx)
    lz = np.where(key == key_a, lz, -lz)
    dist = np.abs(lx * np.sin(ang) - lz * np.cos(ang)) + 0.04 * (vnoise(lx * 3, lz * 3, key * 0.1, 0.4, 606) - 0.5)
    seglen = np.abs(lx * np.cos(ang) + lz * np.sin(ang)) < 0.25 + 0.4 * hash3(key, 5, 0, 605)
    crack = crk & (dist < 0.05) & seglen
    c[crack] *= 0.89
    joint = (within_x < 0.05) | (within_z < 0.05)
    c[joint] *= 0.86                              # joints 0.05-0.06 darker than the slab, never black
    rgb[field] = c[field]
    # ---- the processional strip: polished dark slate 0.4 m wide on z = 0, from the rondel to the fountain's apron.
    strip = (AZ < 0.2) & (AX > 2.6) & (AX < 5.35)
    rgb[strip] = np.asarray(SLATE, np.float32) * (1.0 + 0.04 * (hash3(np.floor(X[strip] / 1.2).astype(np.int64), 0, 0, 607) - 0.5))[:, None]
    mat[strip] = V.MAT_ID["slate"]
    sj = strip & (np.mod(AX - 2.6, 1.2) < 0.05)
    rgb[sj] *= 0.85
    # ---- the fountain's apron: radial-cut stones r 1.4..2.6, darker where wet (r < 1.9).
    R = np.sqrt(X * X + Z * Z)
    th = np.arctan2(Z, X)
    apron = (R >= 1.38) & (R < 2.6)
    ring_i = np.where(R < 2.0, 0, 1)
    nseg = np.where(ring_i == 0, 16, 24)
    seg = np.floor(np.mod(th + math.pi / 16, 2 * math.pi) / (2 * math.pi) * nseg).astype(np.int64)
    seg_tw = np.mod(seg + nseg // 2, nseg)
    sk = np.minimum(seg, seg_tw) * 10 + ring_i
    ka = 1.0 + 0.06 * (hash3(sk, 7, 0, 609) - 0.5) * 2.0
    ac = shade(FIELD, ka.ravel()).reshape(nx, nz, 3) * 0.97
    frac = np.mod(np.mod(th + math.pi / 16, 2 * math.pi) / (2 * math.pi) * nseg, 1.0)
    aj = (np.abs(R - 2.0) < 0.025) | (np.abs(R - 2.575) < 0.025) | (frac * R * 2 * math.pi / nseg < 0.05)
    ac[aj] *= 0.86
    wet = R < 1.9
    ac[wet] *= 0.85
    rgb[apron] = ac[apron]
    # Two bronze drain grates on the ring, at the two ends of the cross axis (z), each the other's twin.
    for sgn in (-1, 1):
        g = (np.abs(X) < 0.16) & (np.abs(Z - sgn * 2.25) < 0.16)
        rgb[g] = np.asarray((0.30, 0.24, 0.16), np.float32)
        mat[g] = V.MAT_ID["bronze"]
        slot = g & (np.mod(ix2, 2) == 0) & (np.abs(X) < 0.12) & (np.abs(Z - sgn * 2.25) < 0.12)
        rgb[slot] = np.asarray((0.04, 0.04, 0.05), np.float32)
    # Four puddles on the apron (point-symmetric), glossy dark.
    for (px, pz, pr, sd) in ((1.55, 1.35, 0.3, 611), (-0.9, 2.15, 0.22, 612)):
        for sgn in (-1, 1):
            qx, qz = X - sgn * px, Z - sgn * pz
            wob = 1.0 + 0.35 * (vnoise(qx * sgn, qz * sgn, 0.0, 0.25, sd) - 0.5)
            pd = np.sqrt(qx * qx + (qz * 1.3) ** 2) < pr * wob
            pd &= ~(R < 1.42)
            rgb[pd] = np.asarray((0.18, 0.19, 0.21), np.float32)
            mat[pd] = V.MAT_ID["puddle"]
    # ---- the spawn rondels: slate disc r 0.7, brass ring at 0.66, the Ordan mark in brass (its stroke toward the foe), the bow bar.
    for sgn in (-1, 1):
        qx, qz = X - sgn * 6.0, Z
        d = np.sqrt(qx * qx + qz * qz)
        disc = d < 0.72
        rgb[disc] = np.asarray(SLATE, np.float32) * 0.95
        mat[disc] = V.MAT_ID["slate"]
        ringm = np.abs(d - 0.655) < 0.03
        mk = ordan_mark(qz * sgn, -qx * sgn, r=0.17, w=0.05, stem=0.27, dia=0.07)   # (v points at the fountain)
        b = (ringm | mk) & disc
        rgb[b] = np.asarray(BRASS, np.float32)
        mat[b] = V.MAT_ID["brass"]
        bow = (np.abs(X - sgn * 5.1) < 0.03) & (AZ < 0.3)
        rgb[bow] = np.asarray(BRASS, np.float32) * 0.95
        mat[bow] = V.MAT_ID["brass"]
    # ---- the field border: 0.2 m of dark slate with a brass edge on the inner side.
    inner = (AX < 7.5) & (AZ < 4.5)
    outer = (AX < 7.7) & (AZ < 4.7)
    band = outer & ~inner
    rgb[band] = np.asarray(SLATE, np.float32) * (1.0 + 0.05 * (hash3(np.floor((X[band] + Z[band]) / 0.8).astype(np.int64), 0, 0, 613) - 0.5))[:, None]
    mat[band] = V.MAT_ID["slate"]
    edge = band & ((AX < 7.55) & (AZ < 4.55))
    rgb[edge] = np.asarray(BRASS, np.float32) * 0.9
    mat[edge] = V.MAT_ID["brass"]
    # ---- outside the field: smaller, older setts, darker, cracked, moss in the joints by the walls and in the corners.
    out = ~outer
    sid, dist2, n = M.flagstones(X, Z, 615, w=(0.42, 0.62), d=(0.42, 0.58))
    hs2 = hash3(sid, 0, 0, 616)
    ks = 0.34 + 0.04 * hs2
    oc = np.stack([ks, ks, ks * 1.06], -1).astype(np.float32)
    ocr = (hash3(sid, 1, 0, 616) < 0.35)
    cang = hash3(sid, 2, 0, 616) * math.pi
    cd = np.abs((X - np.round(X / 0.5) * 0.5) * np.sin(cang) - (Z - np.round(Z / 0.5) * 0.5) * np.cos(cang))
    oc[ocr & (cd < 0.04)] *= 0.88
    sj2 = dist2 < 0.05
    oc[sj2] *= 0.84
    near_wall = np.minimum(10.0 - AX, 8.0 - AZ)
    corner = (AX > 8.6) & (AZ > 6.6)
    mclump = vnoise(np.floor(X / 0.1), np.floor(Z / 0.1), 0.0, 1.5, 617)
    moss = (sj2 | (dist2 < 0.1)) & ((near_wall < 1.0) | corner) & (mclump > 0.42)
    moss |= corner & (mclump > 0.62)
    moss |= (near_wall < 0.25) & (mclump > 0.5)
    oc[moss] = np.asarray(MOSS, np.float32) * (0.85 + 0.3 * mclump[moss, None])
    rgb[out] = oc[out]
    sunk = out & (hash3(sid, 3, 0, 616) < 0.025) & (dist2 >= 0.05)
    # Ink spilled by the register (north wall, x = -7.5) and its twin on the south.
    for sgn in (-1, 1):
        ink = np.sqrt((X - sgn * -6.95) ** 2 + ((Z - sgn * -7.2) * 1.4) ** 2) < 0.12 + 0.05 * vnoise(X * 4, Z * 4, 0.0, 0.3, 619)
        rgb[ink] *= 0.55
    # ---- write: the top layer (y -0.05..0), one layer under it (so sunken setts show a floor).
    top = ny - 1
    s.c[:, top, :] = pack("stone", np.zeros((nx * nz, 3), np.float32)).reshape(nx, nz)
    vals = (mat.ravel() << 24) | (np.round(np.clip(rgb.reshape(-1, 3), 0, 1) * 255).astype(np.uint32) * np.array([1 << 16, 1 << 8, 1], np.uint32)).sum(1).astype(np.uint32)
    s.c[:, top, :] = vals.reshape(nx, nz)
    s.c[:, top - 1, :] = pack("stone", (0.25, 0.25, 0.27))
    s.c[:, top, :][sunk] = 0
    s.c[:, top - 1, :][sunk] = pack("stone", (0.27, 0.27, 0.29))


# ====================================================================== the walls

SIDE_PIL = (-8.75, -6.25, -3.75, -1.25, 1.25, 3.75, 6.25, 8.75)
END_PIL = (-6.25, -3.75, -1.25, 1.25, 3.75, 6.25)
SIDE_BAYS = {0.0: "gate", 2.5: "window", -2.5: "window", -5.0: "window", 5.0: "blind", 7.5: "blind", -7.5: "blind"}
END_BAYS = {0.0: "door", 2.5: "plain", -2.5: "plain", 5.0: "blind", -5.0: "blind"}
FACE_TOP = 3.6        # the detailed (5 cm) part of a wall stops here; the cornice above is 10 cm


def _arch_round(c, y, half, spring):
    return (np.abs(c) < half) & ((y < spring) | (c * c + (y - spring) ** 2 < half * half))


def _arch_lancet(c, y, half, spring):
    """A pointed arch: two arcs of radius half + e meeting above the middle."""
    e = 0.05
    r = half + e
    return (np.abs(c) < half) & ((y < spring) | ((np.abs(c) + e) ** 2 + (y - spring) ** 2 < r * r))


def _wall_lower(s, length, pils, bays, seed, gate_pil=()):
    """The detailed lower 3.6 m of a wall `length` m long along x: the inner face at z = 0 facing +z, 0.6 m thick."""
    x, y, z = s.grids()
    L2 = length / 2
    along = np.abs(x) < L2
    body = along & (z >= -0.6) & (z < 0.0) & (y >= 0.0) & (y < FACE_TOP)
    rgb_put(s, body, "stone", ashlar_fn(STONE, 1.05, 0.45, seed, var=0.05, mortar=0.92, grime=FACE_TOP, damp=0.6))
    # The plinth course, standing out 8 cm, darker, mossy at the foot.
    pl = along & (z >= 0.0) & (z < 0.08) & (y >= 0.0) & (y < 0.45)
    rgb_put(s, pl, "stone", ashlar_fn(STONE_DARK, 1.3, 0.45, seed + 1, var=0.05, mortar=0.9, moss_h=0.35))
    # Pilasters (the gate's frame ones stand out only 6 cm).
    for p in pils:
        out = 0.06 if p in gate_pil else 0.12
        pm = (np.abs(x - p) < 0.25) & (z >= 0.0) & (z < out) & (y >= 0.0) & (y < FACE_TOP)
        rgb_put(s, pm, "stone", ashlar_fn(STONE_WARM, 0.5, 0.45, seed + 2 + int(p * 4), var=0.04, mortar=0.93, grime=FACE_TOP, along="x"))
        cap = (np.abs(x - p) < 0.3) & (z >= 0.0) & (z < out + 0.04) & (y >= 3.3) & (y < 3.42)
        rgb_put(s, cap, "stone", const(STONE_DARK))
    for cx, kind in bays.items():
        c = x - cx
        if kind == "blind":
            arch = _arch_round(c, y, 0.8, 2.4) & (y >= 0.45)
            ring = (c * c + (y - 2.4) ** 2 >= 0.64) & (c * c + (y - 2.4) ** 2 < 1.0) & (y >= 2.4) & (z > -0.13) & (z < 0.0)
            s.recolor(F(s, ring), pack("stone", STONE_DARK))
            s.carve(F(s, arch & (z >= -0.12) & (z < 0.0)))
            s.recolor(F(s, arch & (z >= -0.17) & (z < -0.12)), pack("stone", (0.34, 0.34, 0.38)))
        elif kind == "window":
            _window(s, c, x, y, z, seed + int(cx * 10) + 50, cx)
        elif kind == "gate":
            _gate(s, c, x, y, z, seed + 70)
        elif kind == "door":
            _door(s, c, x, y, z, seed + 80)


def _window(s, c, x, y, z, seed, cx):
    """A lancet window recessed 0.2 m: sill at 1.6 m, top 3.5 m, leaded diamond panes (about half curtained, seeded), a
    deep stone sill with something on it."""
    half, spring = 0.5, 2.95
    op = _arch_lancet(c, y, half, spring) & (y >= 1.6)
    surround = _arch_lancet(c, y, half + 0.15, spring + 0.02) & (y >= 1.45) & ~op
    s.recolor(F(s, surround & (z > -0.1) & (z < 0.0)), pack("stone", (0.47, 0.46, 0.47)))
    s.carve(F(s, op & (z >= -0.2) & (z < 0.0)))
    # The reveal, a little darker inside.
    s.recolor(F(s, op & (z >= -0.3) & (z < -0.2)), pack("stone", (0.30, 0.30, 0.33)))
    glass = op & (z >= -0.25) & (z < -0.2) & (np.abs(c) < half - 0.05) & (y >= 1.65)
    u = c
    v = y - 1.6
    a = (u + v) / 0.3
    b = (u - v) / 0.3
    lead = (np.mod(a, 1.0) < 0.17) | (np.mod(b, 1.0) < 0.17)
    # Curtains drawn from the sides (seeded per window): the lit glass is the gap between them, never a shape of its own.
    rng = np.random.default_rng(seed)
    w1, w2 = rng.uniform(0.05, 0.4), rng.uniform(0.05, 0.4)
    top = rng.uniform(2.6, 3.6)
    lit = (c > -half + w1) & (c < half - w2) & (y < top)
    s.put(F(s, glass & lead), pack("iron", (0.09, 0.08, 0.08)))
    rgb_put(s, glass & ~lead & lit, "glass", lambda X, Y, Z, i, j, k: shade(GLASS_LIT, 0.8 + 0.2 * hash3(np.floor(((X - cx) + (Y - 1.6)) / 0.3).astype(np.int64), np.floor(((X - cx) - (Y - 1.6)) / 0.3).astype(np.int64), 1, seed)))
    s.put(F(s, glass & ~lead & ~lit), pack("glassdark", (0.16, 0.11, 0.09)))
    s.put(F(s, op & (z >= -0.25) & (z < -0.2) & ~glass), pack("iron", (0.07, 0.07, 0.08)))   # the frame
    # The deep sill.
    sill = (np.abs(c) < half + 0.12) & (y >= 1.5) & (y < 1.6) & (z >= -0.2) & (z < 0.1)
    rgb_put(s, sill, "stone", const((0.46, 0.45, 0.45)))
    # Something left on the sill (one per window, by where it is).
    zc = -0.08
    if abs(cx - 2.5) < 0.01:          # a candle stub with its wax pool
        d = np.sqrt((x - (cx + 0.2)) ** 2 + (z - zc) ** 2)
        s.put(F(s, (d < 0.035) & (y >= 1.6) & (y < 1.7)), pack("plaster", (0.80, 0.76, 0.66)))
        s.put(F(s, (d < 0.07) & (y >= 1.6) & (y < 1.625)), pack("plaster", (0.76, 0.72, 0.62)))
        s.put(F(s, (d < 0.02) & (y >= 1.7) & (y < 1.76)), pack("ember", (1.0, 0.7, 0.32)))
    elif abs(cx + 2.5) < 0.01:        # two books, stacked
        b1 = (np.abs(x - (cx - 0.15)) < 0.12) & (np.abs(z - zc) < 0.09) & (y >= 1.6) & (y < 1.65)
        b2 = (np.abs(x - (cx - 0.12)) < 0.1) & (np.abs(z - zc) < 0.075) & (y >= 1.65) & (y < 1.7)
        s.put(F(s, b1), pack("cloth", (0.30, 0.16, 0.13)))
        s.put(F(s, b2), pack("cloth", (0.18, 0.22, 0.20)))
        s.put(F(s, b1 & (z > zc + 0.06)), pack("plaster", PAPER))
    else:                             # a pot of herbs
        d = np.sqrt((x - (cx + 0.15)) ** 2 + (z - zc) ** 2)
        s.put(F(s, (d < 0.07) & (y >= 1.6) & (y < 1.72)), pack("terracotta", (0.42, 0.28, 0.21)))
        hb = (np.sqrt((x - (cx + 0.15)) ** 2 + ((y - 1.8) * 1.3) ** 2 + (z - zc) ** 2) < 0.1)
        rgb_put(s, hb & (y >= 1.72), "leaf", leaves_fn(seed + 3))


def _gate(s, c, x, y, z, seed):
    """The gate: an arched opening 1.8 x 2.9 m closed by a wrought-iron gate; behind it the vestibule (flagstones, a warm
    plaster wall, the first steps of a stair going up to the left, a lantern on a chain, a cloak on a peg); the keystone
    carved with the Ordan mark; three leather fire buckets on the left jamb."""
    half, spring = 0.9, 2.0
    op = _arch_round(c, y, half, spring) & (y >= 0.0)
    ring = (c * c + (y - spring) ** 2 >= half * half) & (c * c + (y - spring) ** 2 < (half + 0.25) ** 2) & (y >= spring) & (z >= -0.6) & (z < 0.04)
    rgb_put(s, ring, "stone", lambda X, Y, Z, i, j, k: shade(STONE_WARM, 0.92 + 0.08 * hash3(np.floor(np.arctan2(Y - spring, X) / (math.pi / 9)).astype(np.int64), 0, 0, seed)))
    jamb = (np.abs(c) >= half) & (np.abs(c) < half + 0.1) & (y < spring) & (z >= -0.6) & (z < 0.04)
    rgb_put(s, jamb, "stone", const(STONE_WARM))
    s.carve(F(s, op & (z >= -0.6) & (z < 0.12)))
    # Keystone with the mark carved (not glowing).
    ks = (np.abs(c) < 0.16) & (y >= spring + half - 0.05) & (y < spring + half + 0.38) & (z >= -0.6) & (z < 0.06)
    rgb_put(s, ks, "stone", const((0.46, 0.44, 0.42)))
    mk = ordan_mark(c, y - (spring + half + 0.12), r=0.07, w=0.05, stem=0.14, dia=0.04)
    s.carve(F(s, ks & mk & (z >= 0.01)))
    # The vestibule (drawing only: beyond the collider's face).
    vx = np.abs(c) < 1.3
    shell = vx & (z >= -1.95) & (z < -0.6) & (y >= -0.05) & (y < 3.4)
    rgb_put(s, shell, "stone", ashlar_fn(STONE_DARK, 0.9, 0.45, seed + 1))
    inner = (np.abs(c) < 1.2) & (z >= -1.85) & (z < -0.6) & (y >= 0.0) & (y < 3.3)
    s.carve(F(s, inner))
    back = (np.abs(c) < 1.2) & (z >= -1.88) & (z < -1.83) & (y >= 0.0) & (y < 3.3)
    rgb_put(s, back, "warmlit", lambda X, Y, Z, i, j, k: shade(PLASTER, _lamp_fall(X, Y, Z)))
    flags = (np.abs(c) < 1.2) & (z >= -1.85) & (z < -0.6) & (y >= -0.05) & (y < 0.0)
    rgb_put(s, flags, "warmlit", lambda X, Y, Z, i, j, k: shade((0.40, 0.36, 0.32), (0.92 + 0.1 * hash3(np.floor(X / 0.5).astype(np.int64), np.floor(Z / 0.4).astype(np.int64), 0, seed + 3)) * _lamp_fall(X, Y, Z)))
    # The vestibule's side walls and ceiling take the lantern's light too (baked: no light of its own).
    s.recolor(F(s, (np.abs(c) >= 1.2) & (np.abs(c) < 1.25) & (z >= -1.85) & (z < -0.6) & (y < 3.3)), pack("warmlit", (0.22, 0.19, 0.16)))
    thr = (np.abs(c) < half + 0.05) & (z >= -0.6) & (z < 0.0) & (y >= -0.05) & (y < 0.0)
    s.put(F(s, thr), pack("stone", (0.46, 0.45, 0.44)))
    # The stair going up to the left (toward -x), against the back wall.
    for i in range(5):
        st = (c < -0.25 - 0.28 * i) & (c > -1.2) & (z >= -1.83) & (z < -1.2) & (y >= 0.0) & (y < 0.17 * (i + 1))
        rgb_put(s, st, "warmlit", lambda X, Y, Z, i_, j, k, i=i: shade((0.40, 0.37, 0.33), (1.0 - 0.06 * i) * _lamp_fall(X, Y, Z)))
    # A lantern on a chain, a cloak on a peg.
    lc = (0.45, -1.25)
    chain = (np.abs(c - lc[0]) < 0.025) & (np.abs(z - lc[1]) < 0.025) & (y >= 2.55) & (y < 3.3)
    s.put(F(s, chain & (np.mod(np.floor(y / 0.05), 2) == 0)), pack("iron", IRON))
    lant = (np.abs(c - lc[0]) < 0.1) & (np.abs(z - lc[1]) < 0.1) & (y >= 2.25) & (y < 2.55)
    lframe = lant & ((np.abs(c - lc[0]) > 0.06) & (np.abs(z - lc[1]) > 0.06) | (y < 2.3) | (y >= 2.5))
    s.put(F(s, lant & ~lframe), pack("lamp", (1.0, 0.72, 0.4)))
    s.put(F(s, lframe), pack("iron", IRON))
    s.put(F(s, (np.abs(c - lc[0]) < 0.05) & (np.abs(z - lc[1]) < 0.05) & (y >= 2.55) & (y < 2.6)), pack("iron", IRON))
    peg = (np.abs(c - 0.75) < 0.025) & (z >= -1.83) & (z < -1.73) & (np.abs(y - 1.85) < 0.025)
    s.put(F(s, peg), pack("wood", OAK))
    t = np.clip((1.85 - y) / 1.1, 0, 1)
    cloak = (np.abs(c - 0.75) < 0.06 + 0.2 * t) & (z >= -1.83) & (z < -1.73 + 0.04 * t) & (y >= 0.75) & (y < 1.85)
    rgb_put(s, cloak, "cloth", lambda X, Y, Z, i, j, k: shade((0.20, 0.22, 0.21), 0.85 + 0.15 * (np.mod(np.floor((X - 0.75) / 0.1), 2))))
    # The gate itself: bars every 0.15 m, three rails, scrolls in the arch, a ring handle.
    gz = (z >= -0.15) & (z < -0.1)
    bars = op & gz & (np.mod(np.floor((c + 0.9) / 0.05), 3) == 1)
    rails = op & gz & ((np.abs(y - 0.15) < 0.025) | (np.abs(y - 1.05) < 0.025) | (np.abs(y - 1.95) < 0.025))
    edge = op & gz & ~_arch_round(c, y, half - 0.05, spring)
    scroll = np.zeros_like(bars)
    for (sx, sy, r) in ((-0.45, 2.3, 0.13), (0.45, 2.3, 0.13), (0.0, 2.55, 0.12), (-0.25, 1.55, 0.1), (0.25, 1.55, 0.1)):
        dd = np.sqrt((c - sx) ** 2 + (y - sy) ** 2)
        scroll = scroll | (np.abs(dd - r) < 0.03)
    scroll = scroll & op & gz
    s.put(F(s, bars | rails | edge | scroll), pack("iron", (0.09, 0.09, 0.1)))
    split = op & gz & (np.abs(c) < 0.025)
    s.put(F(s, split), pack("iron", (0.07, 0.07, 0.08)))
    hd = np.sqrt((c - 0.13) ** 2 + (y - 1.0) ** 2)
    s.put(F(s, (np.abs(hd - 0.06) < 0.025) & (z >= -0.1) & (z < -0.05)), pack("iron", (0.16, 0.15, 0.14)))
    # Three leather fire buckets on iron hooks, on the left jamb's pilaster (x = -1.25 stands out 6 cm).
    for (bx, by) in ((-1.37, 1.05), (-1.13, 1.05), (-1.25, 1.5)):
        d = np.sqrt((x - bx) ** 2 + (z - 0.16) ** 2)
        tb = np.clip((y - (by - 0.22)) / 0.22, 0, 1)
        bk = (d < 0.065 + 0.015 * tb) & (y >= by - 0.22) & (y < by) & ~((d < 0.05 + 0.015 * tb) & (y > by - 0.04))
        s.put(F(s, bk), pack("cloth", LEATHER))
        s.put(F(s, bk & ((np.abs(y - (by - 0.03)) < 0.02) | (np.abs(y - (by - 0.19)) < 0.02))), pack("iron", IRON))
        hook = (np.abs(x - bx) < 0.02) & (z >= 0.06) & (z < 0.1) & (y >= by - 0.02) & (y < by + 0.08)
        s.put(F(s, hook), pack("iron", IRON))
        s.put(F(s, (np.abs(x - bx) < 0.02) & (z >= 0.06) & (z < 0.2) & (y >= by + 0.04) & (y < by + 0.08)), pack("iron", IRON))


def _lamp_fall(X, Y, Z):
    """The vestibule lantern's light baked into its walls: bright near the lantern (at x 0.45, y 2.4, z -1.25 of the gate),
    falling off with distance, in 4 steps (flat runs merge)."""
    d = np.sqrt((X - 0.45) ** 2 + (Y - 2.4) ** 2 + (Z + 1.25) ** 2)
    return 0.45 + 0.55 * np.round(np.clip(1.4 - d * 0.55, 0, 1) * 4) / 4


def _door(s, c, x, y, z, seed):
    """The end wall's door: a recessed oak double door 2.0 x 3.0 m in a stone portal (0.45 m deep), iron strap hinges and
    dark studs, a threshold, a plain lintel with the mark carved shallow. It reads dark: the calm field behind the foe."""
    op = (np.abs(c) < 1.0) & (y >= 0.0) & (y < 3.0)
    s.carve(F(s, op & (z >= -0.45) & (z < 0.0)))
    reveal = op & (z >= -0.6) & (z < -0.45)
    s.recolor(F(s, reveal), pack("stone", (0.22, 0.22, 0.25)))
    s.recolor(F(s, (np.abs(c) >= 1.0) & (np.abs(c) < 1.05) & (y < 3.0) & (z > -0.46) & (z < 0.0)), pack("stone", (0.24, 0.24, 0.27)))
    leaf = op & (z >= -0.47) & (z < -0.42)
    plank = np.floor((c + 1.0) / 0.18)
    rgb_put(s, leaf, "wood", lambda X, Y, Z, i, j, k: shade(OAK_DARK, 0.9 + 0.2 * hash3(np.floor((X + 1.0) / 0.18).astype(np.int64), 0, 0, seed)) * np.where(np.mod(X + 1.0, 0.18) < 0.05, 0.8, 1.0)[:, None])
    split = leaf & (np.abs(c) < 0.025)
    s.put(F(s, split), pack("wood", (0.07, 0.05, 0.04)))
    straps = leaf & (np.abs(c) > 0.3) & ((np.abs(y - 0.45) < 0.04) | (np.abs(y - 1.5) < 0.04) | (np.abs(y - 2.55) < 0.04))
    s.put(F(s, straps), pack("iron", (0.07, 0.07, 0.075)))
    studs = op & (z >= -0.42) & (z < -0.37) & (np.mod(np.floor(c / 0.05), 4) == 1) & (np.mod(np.floor(y / 0.05), 8) == 3) & (np.abs(c) > 0.1)
    s.put(F(s, studs), pack("iron", (0.06, 0.06, 0.065)))
    for sx in (-0.15, 0.15):
        hd = np.sqrt((c - sx) ** 2 + (y - 1.25) ** 2)
        s.put(F(s, (np.abs(hd - 0.06) < 0.025) & (z >= -0.42) & (z < -0.37)), pack("iron", (0.1, 0.1, 0.1)))
    thr = op & (z >= -0.45) & (z < 0.0) & (y < 0.05)
    s.put(F(s, thr), pack("stone", (0.30, 0.30, 0.31)))
    lin = (np.abs(c) < 1.25) & (y >= 3.0) & (y < 3.4) & (z >= 0.0) & (z < 0.05)
    rgb_put(s, lin, "stone", const((0.38, 0.38, 0.40)))
    s.recolor(F(s, (np.abs(c) < 1.25) & (y >= 3.0) & (y < 3.4) & (z >= -0.6) & (z < 0.0)), pack("stone", (0.36, 0.36, 0.38)))
    mk = ordan_mark(c, y - 3.12, r=0.06, w=0.05, stem=0.12, dia=0.035)
    s.carve(F(s, lin & mk))


def _ivy(s, x, y, z, x0, x1, ytop, seed, z0=0.0, depth=0.16):
    """Ivy over [x0, x1] of the face from the plinth to `ytop`: voxel leaves in clumps, thinning toward the open side,
    stems at the foot."""
    w = x1 - x0
    t = np.clip((x - x0) / w, 0, 1)          # 0 at the open side, 1 at the corner
    n = vnoise(np.floor(x / 0.1), np.floor(y / 0.1), 0.0, 3.0, seed)
    n2 = vnoise(np.floor(x / 0.1), np.floor(y / 0.1), np.floor(z / 0.1), 1.2, seed + 1)
    cover = n * 0.6 + n2 * 0.4 + 0.45 * t - 0.12 * (y / max(ytop, 0.1))
    m = (x >= x0) & (x < x1) & (y >= 0.25) & (y < ytop) & (z >= z0) & (z < z0 + depth * (0.4 + 0.6 * n2)) & (cover > 0.62)
    rgb_put(s, m, "leaf", leaves_fn(seed + 2, dark_inside=lambda X, Y, Z: 0.75 + 0.25 * np.clip((Z - z0) / depth * 2.0, 0, 1)))
    stem = (x >= x0) & (x < x1) & (y >= 0.0) & (y < 0.8) & (z >= z0) & (z < z0 + 0.05) & (np.abs(np.mod(x + 0.3 * np.sin(y * 6.0), 0.35) - 0.1) < 0.026)
    s.put(F(s, stem & (s.c == 0)), pack("wood", (0.20, 0.16, 0.11)))


def env_wall_side(s):
    x, y, z = s.grids()
    _wall_lower(s, 21.2, SIDE_PIL, SIDE_BAYS, 621, gate_pil=(-1.25, 1.25))
    # A chalk tally on the pilaster by the notice board (x = -6.25): short strokes in groups, no letters.
    face = (z >= 0.07) & (z < 0.12)
    for g in range(3):
        for k in range(4 if g < 2 else 2):
            sx = -6.4 + g * 0.11 + k * 0.025
            s.recolor(F(s, face & (np.abs(x - sx) < 0.012) & (y >= 1.25 - 0.0 * g) & (y < 1.42)), pack("plaster", (0.56, 0.56, 0.55)))
    for sgn in (-1, 1):
        _ivy(s, sgn * x, y, z, 9.0, 10.0, FACE_TOP, 631 if sgn > 0 else 632, z0=0.0)


def env_wall_end(s):
    x, y, z = s.grids()
    _wall_lower(s, 16.0, END_PIL, END_BAYS, 641)
    # An old scorch fan, grey (a duel long ago), low on the bay at +2.5; its twin comes with the other wall's half turn.
    face = (z >= -0.06) & (z < 0.0)
    u, v = x - 2.6, y - 0.05
    ang = np.arctan2(u, v)
    rad = np.sqrt(u * u + v * v)
    fan = (np.abs(ang) < 0.75) & (rad < 1.25 * (0.75 + 0.25 * vnoise(ang * 3.0, 0.0, 0.0, 0.5, 643)))
    k = np.clip(1.0 - rad / 1.3, 0, 1)
    k = np.round(k * 3) / 3
    sc = F(s, fan & face & (y > 0.45))
    idx = np.nonzero(sc & (s.c != 0))
    if len(idx[0]):
        v_ = s.c[idx]
        rgb = np.stack([(v_ >> 16) & 255, (v_ >> 8) & 255, v_ & 255], -1).astype(np.float32) / 255.0
        kk = np.broadcast_to(k, s.c.shape)[idx]
        rgb = rgb * (1.0 - 0.28 * kk)[:, None]
        s.c[idx] = pack("stone", rgb)
    for sgn in (-1, 1):
        _ivy(s, sgn * x, y, z, 6.55, 8.0, FACE_TOP, 651 if sgn > 0 else 652, z0=0.0)


def _wall_top(s, length, pils, seed, ivy_x0):
    """The cornice above 3.6 m (10 cm voxels): string course, the last of the wall, the pilasters' caps, the cornice and
    coping; ivy spilling over it at the corners."""
    x, y, z = s.grids()
    L2 = length / 2
    along = np.abs(x) < L2
    body = along & (z >= -0.6) & (z < 0.0) & (y >= FACE_TOP) & (y < 3.95)
    rgb_put(s, body, "stone", ashlar_fn((0.36, 0.36, 0.39), 1.1, 0.35, seed, var=0.04, mortar=0.94))
    for p in pils:
        pm = (np.abs(x - p) < 0.25) & (z >= 0.0) & (z < 0.1) & (y >= FACE_TOP) & (y < 3.9)
        s.put(F(s, pm), pack("stone", STONE_WARM))
    cor = along & (z >= -0.6) & (z < 0.2) & (y >= 3.95) & (y < 4.15)
    rgb_put(s, cor, "stone", ashlar_fn((0.33, 0.33, 0.36), 1.4, 0.2, seed + 1, var=0.04, mortar=0.94))
    s.put(F(s, along & (z >= -0.6) & (z < 0.1) & (y >= 4.15) & (y < 4.3)), pack("stone", (0.30, 0.30, 0.33)))
    for sgn in (-1, 1):
        X = sgn * x
        n = vnoise(np.floor(X / 0.1), np.floor(y / 0.1), np.floor(z / 0.1), 0.8, seed + 5 + sgn)
        spill = (X >= ivy_x0 + 0.2) & (X < L2 - 0.6 + 0.6) & (y >= FACE_TOP) & (y < 4.6) & (z >= -0.6) & (z < 0.32)
        shape_ = n + 0.35 * np.clip((X - ivy_x0) / 1.0, 0, 1) - 0.25 * np.clip((y - 4.2) / 0.4, 0, 1) - 0.4 * np.clip((z - 0.15) / 0.2, 0, 1)
        m = spill & (shape_ > 0.68) & ((s.c == 0) | (z > 0.0))
        rgb_put(s, m, "leaf", leaves_fn(seed + 9))


def env_wall_side_top(s):
    _wall_top(s, 21.2, SIDE_PIL, 661, 9.0)


def env_wall_end_top(s):
    _wall_top(s, 16.0, END_PIL, 671, 6.55)


# ====================================================================== the founders

def _stone_fn(base, seed):
    """Weathered statue stone: slow patches, darker streaks running down, never white."""
    def fn(x, y, z, ix, iy, iz):
        n = vnoise(x, y, z, 0.35, seed)
        st = vnoise(np.floor(x / 0.05) * 0.5, 0.0, np.floor(z / 0.05) * 0.5, 1.0, seed + 1)
        k = 0.92 + 0.1 * np.round(n * 3) / 3 - 0.08 * (st > 0.62)
        return shade(base, k)
    return fn


def _ell(x, y, z, c, r):
    return ((x - c[0]) / r[0]) ** 2 + ((y - c[1]) / r[1]) ** 2 + ((z - c[2]) / r[2]) ** 2 < 1.0


def _plinth(s, x, y, z, seed):
    """The plinth 0.8 x 0.6 x 0.5 m with a moulding, a votive step in front, moss at its foot; candles and dried flowers."""
    st = (0.33, 0.32, 0.32)
    body = (np.abs(x) < 0.4) & (np.abs(z) < 0.3) & (y < 0.5)
    rgb_put(s, body, "stone", ashlar_fn(st, 0.8, 0.25, seed, var=0.04, mortar=0.94, moss_h=0.18))
    rgb_put(s, (np.abs(x) < 0.43) & (np.abs(z) < 0.33) & (y >= 0.42) & (y < 0.5), "stone", const((0.36, 0.35, 0.35)))
    rgb_put(s, (np.abs(x) < 0.43) & (np.abs(z) < 0.33) & (y < 0.07), "stone", const((0.29, 0.29, 0.29)))
    panel = (np.abs(x) < 0.28) & (y >= 0.14) & (y < 0.36) & (z >= 0.275) & (z < 0.3)
    s.carve(F(s, panel))
    # Illegible ornament in the panel: a row of small diamonds (never letters).
    for k in range(5):
        dx = x - (-0.2 + k * 0.1)
        dm = (np.abs(dx) + np.abs(y - 0.25) < 0.035) & (z >= 0.25) & (z < 0.29)
        s.put(F(s, dm), pack("stone", (0.37, 0.36, 0.36)))
    step = (np.abs(x) < 0.42) & (z >= 0.3) & (z < 0.5) & (y < 0.14)
    rgb_put(s, step, "stone", ashlar_fn((0.31, 0.31, 0.31), 0.84, 0.14, seed + 1, var=0.03, mortar=0.95))
    rng = np.random.default_rng(seed)
    for i in range(7):
        cx = -0.36 + i * 0.12 + rng.uniform(-0.03, 0.03)
        cz = 0.4 + rng.uniform(-0.05, 0.05)
        r = rng.uniform(0.016, 0.028)
        h = rng.uniform(0.03, 0.11)
        d = np.sqrt((x - cx) ** 2 + (z - cz) ** 2)
        s.put(F(s, (d < r * 2.2) & (y >= 0.14) & (y < 0.155)), pack("plaster", (0.74, 0.70, 0.60)))
        s.put(F(s, (d < r) & (y >= 0.14) & (y < 0.14 + h)), pack("plaster", (0.80, 0.76, 0.66)))
        if i % 3 != 2:
            s.put(F(s, (d < 0.0125) & (y >= 0.14 + h) & (y < 0.14 + h + 0.035)), pack("ember", (1.0, 0.68, 0.30)))
    for (fx, fdir) in ((-0.15, 1), (0.22, -1)):
        stem = (np.abs(z - 0.34 - 0.08 * (x - fx) * fdir) < 0.0125) & (np.abs(x - fx) < 0.12) & (y >= 0.14) & (y < 0.165)
        s.put(F(s, stem), pack("straw", (0.36, 0.30, 0.20)))
        head = _ell(x, y, z, (fx + 0.12 * fdir, 0.16, 0.35 + 0.01 * fdir), (0.04, 0.025, 0.04))
        s.put(F(s, head & (y >= 0.14)), pack("cloth", (0.33, 0.24, 0.22)))


def _robed(s, x, y, z, seed, y0=0.5):
    """A robed founder, 2.0 m from `y0`: a long robe with folds, a mantle over the shoulders, the head bare."""
    stn = _stone_fn(STATUE, seed)
    ang = np.arctan2(x, z)
    t = np.clip((y - y0) / 1.15, 0, 1)
    rx = 0.27 - 0.09 * t + 0.012 * np.sin(ang * 9.0)
    rz = rx * 0.72
    skirt = ((x / rx) ** 2 + (z / rz) ** 2 < 1.0) & (y >= y0) & (y < y0 + 1.15)
    rgb_put(s, skirt, "stone", stn)
    torso = _ell(x, y, z, (0, y0 + 1.33, 0.0), (0.19, 0.27, 0.13))
    rgb_put(s, torso, "stone", stn)
    mantle = _ell(x, y, z, (0, y0 + 1.47, -0.01), (0.25, 0.12, 0.16)) & (y > y0 + 1.38)
    rgb_put(s, mantle, "stone", _stone_fn((0.33, 0.33, 0.34), seed + 1))
    neck = (x * x + z * z < 0.05 ** 2) & (y >= y0 + 1.5) & (y < y0 + 1.66)
    rgb_put(s, neck, "stone", stn)
    head = _ell(x, y, z, (0, y0 + 1.77, 0.0), (0.095, 0.12, 0.105))
    rgb_put(s, head, "stone", _stone_fn((0.37, 0.37, 0.38), seed + 2))
    nose = (np.abs(x) < 0.015) & (z >= 0.09) & (z < 0.125) & (y >= y0 + 1.73) & (y < y0 + 1.79)
    rgb_put(s, nose, "stone", const((0.37, 0.37, 0.38)))
    brow = _ell(x, y, z, (0, y0 + 1.805, 0.085), (0.075, 0.018, 0.03))
    rgb_put(s, brow, "stone", const((0.36, 0.36, 0.37)))
    eyes = ((np.abs(np.abs(x) - 0.038) < 0.014) & (np.abs(y - (y0 + 1.785)) < 0.0125) & (z > 0.08))
    s.carve(F(s, eyes & _ell(x, y, z, (0, y0 + 1.77, 0.0), (0.095, 0.12, 0.105))))
    return stn


def _arm(s, pts, r, fn):
    for a, b in zip(pts[:-1], pts[1:]):
        m = s.seg_mask(a, b, r)
        rgb_put(s, m, "stone", fn)


def env_statue_carto(s):
    """"The Cartographer": an old woman, bareheaded, her hair in a bun, holding up an open ring instrument of three
    nested hoops; a rolled chart under her left arm."""
    x, y, z = s.grids()
    _plinth(s, x, y, z, 681)
    y0 = 0.5
    stn = _robed(s, x, y, z, 683, y0)
    hair = _ell(x, y, z, (0, y0 + 1.8, -0.015), (0.1, 0.11, 0.1)) & ((z < 0.02) | (y > y0 + 1.86))
    rgb_put(s, hair, "stone", const((0.32, 0.32, 0.33)))
    bun = _ell(x, y, z, (0, y0 + 1.82, -0.12), (0.055, 0.05, 0.045))
    rgb_put(s, bun, "stone", const((0.31, 0.31, 0.32)))
    sleeve = _stone_fn((0.34, 0.34, 0.35), 684)
    # Right arm raised forward, the instrument held up before her.
    sh, el, ha = (0.2, y0 + 1.46, 0.0), (0.27, y0 + 1.2, 0.14), (0.17, y0 + 1.42, 0.3)
    _arm(s, [sh, el], 0.07, sleeve)
    _arm(s, [el, ha], 0.05, sleeve)
    rgb_put(s, _ell(x, y, z, ha, (0.04, 0.045, 0.04)), "stone", stn)
    ic = np.array([0.13, y0 + 1.62, 0.33])
    q = np.stack(np.broadcast_arrays(x - ic[0], y - ic[1], z - ic[2]), 0)
    for (nrm, r) in (((0, 0, 1), 0.17), ((1, 0, 0), 0.135), ((0.7, 0.0, 0.7), 0.1)):
        n = np.asarray(nrm, float) / np.linalg.norm(nrm)
        dn = q[0] * n[0] + q[1] * n[1] + q[2] * n[2]
        dd = np.sqrt(np.maximum(q[0] ** 2 + q[1] ** 2 + q[2] ** 2 - dn ** 2, 0))
        hoop = (np.abs(dn) < 0.014) & (np.abs(dd - r) < 0.016)
        rgb_put(s, hoop, "stone", const((0.38, 0.38, 0.39)))
    rgb_put(s, s.sphere_mask(ic, 0.025), "stone", const((0.38, 0.38, 0.39)))
    rgb_put(s, s.seg_mask(ha, ic - np.array([0, 0.17, 0]), 0.016), "stone", stn)
    # Left arm down, a rolled chart pinned under it.
    sh2, el2, ha2 = (-0.21, y0 + 1.46, 0.0), (-0.25, y0 + 1.18, 0.04), (-0.17, y0 + 1.0, 0.12)
    _arm(s, [sh2, el2], 0.07, sleeve)
    _arm(s, [el2, ha2], 0.05, sleeve)
    chart = s.seg_mask((-0.25, y0 + 1.22, -0.2), (-0.22, y0 + 1.08, 0.28), 0.045)
    rgb_put(s, chart, "stone", const((0.40, 0.39, 0.38)))


def env_statue_scribe(s):
    """"The Scribe": a bearded man, bareheaded, a long scroll unrolling over his left forearm, a quill in his right hand."""
    x, y, z = s.grids()
    _plinth(s, x, y, z, 691)
    y0 = 0.5
    stn = _robed(s, x, y, z, 693, y0)
    hair = _ell(x, y, z, (0, y0 + 1.79, -0.02), (0.1, 0.105, 0.1)) & ((z < -0.01) | (y > y0 + 1.86))
    rgb_put(s, hair, "stone", const((0.31, 0.31, 0.32)))
    beard = _ell(x, y, z, (0, y0 + 1.62, 0.07), (0.08, 0.13, 0.06)) & (y < y0 + 1.735)
    rgb_put(s, beard, "stone", _stone_fn((0.32, 0.32, 0.33), 694))
    sleeve = _stone_fn((0.34, 0.34, 0.35), 695)
    # Left forearm held level before him, the scroll over it and falling to his knee, rolled at its end.
    sh, el, ha = (-0.21, y0 + 1.46, 0.0), (-0.24, y0 + 1.18, 0.08), (-0.1, y0 + 1.18, 0.3)
    _arm(s, [sh, el], 0.07, sleeve)
    _arm(s, [el, ha], 0.055, sleeve)
    sheet = (np.abs(x + 0.13) < 0.11) & (y >= y0 + 0.62) & (y < y0 + 1.24) & (np.abs(z - (0.36 - 0.14 * np.clip((y0 + 1.22 - y) / 0.6, 0, 1) ** 2)) < 0.0125)
    rgb_put(s, sheet, "stone", const((0.40, 0.40, 0.40)))
    roll = s.seg_mask((-0.25, y0 + 0.62, 0.23), (-0.01, y0 + 0.62, 0.23), 0.035)
    rgb_put(s, roll, "stone", const((0.39, 0.39, 0.39)))
    top = s.seg_mask((-0.25, y0 + 1.25, 0.3), (-0.01, y0 + 1.25, 0.3), 0.03)
    rgb_put(s, top, "stone", const((0.39, 0.39, 0.39)))
    # Right hand raised before his chest with the quill.
    sh2, el2, ha2 = (0.21, y0 + 1.46, 0.0), (0.26, y0 + 1.18, 0.1), (0.16, y0 + 1.33, 0.24)
    _arm(s, [sh2, el2], 0.07, sleeve)
    _arm(s, [el2, ha2], 0.05, sleeve)
    rgb_put(s, _ell(x, y, z, ha2, (0.04, 0.045, 0.04)), "stone", stn)
    quill = s.seg_mask(ha2, (0.24, y0 + 1.62, 0.32), 0.012)
    vane = s.seg_mask((0.2, y0 + 1.47, 0.28), (0.25, y0 + 1.64, 0.33), 0.025)
    rgb_put(s, quill | vane, "stone", const((0.39, 0.39, 0.40)))


# ====================================================================== the props that break

def env_bench(s):
    """An oak bench 1.6 x 0.42 m, seat 0.45 m, against the wall; on it three books, an open book face down, a scroll case and
    a satchel; under it a box of practice wands. (Breakable "wood".)"""
    x, y, z = s.grids()
    seat = (np.abs(x) < 0.8) & (np.abs(z) < 0.21) & (y >= 0.41) & (y < 0.45)
    s.put(F(s, seat), G.planks("wood", OAK, along=0, width=0.14, var=0.08, seed=701, vs=0.025))
    for sx in (-0.62, 0.62):
        leg = (np.abs(x - sx) < 0.04) & (np.abs(z) < 0.18) & (y < 0.41) & ~((np.abs(z) < 0.1) & (y < 0.12))
        s.put(F(s, leg), G.grain("wood", OAK_DARK, along=1, seed=702))
    s.put(F(s, (np.abs(x) < 0.62) & (np.abs(z) < 0.025) & (y >= 0.18) & (y < 0.23)), G.grain("wood", OAK_DARK, along=0, seed=703))
    # Three books, stacked.
    cols = [(0.28, 0.14, 0.12), (0.17, 0.19, 0.22), (0.24, 0.22, 0.14)]
    for i, cc in enumerate(cols):
        bx, bz = -0.5 + 0.01 * i, -0.02 + 0.015 * i
        bk = (np.abs(x - bx) < 0.12 - 0.01 * i) & (np.abs(z - bz) < 0.085) & (y >= 0.45 + 0.05 * i) & (y < 0.5 + 0.05 * i)
        s.put(F(s, bk), pack("cloth", cc))
        s.put(F(s, bk & (z > bz + 0.06)), pack("plaster", PAPER))
    # An open book lying face down (a low tent).
    u = np.abs(x + 0.1)
    tent = (u < 0.16) & (np.abs(z) < 0.1) & (y >= 0.45) & (y < 0.45 + 0.07 - u * 0.35) & (y >= 0.45 + 0.07 - u * 0.35 - 0.025)
    s.put(F(s, tent), pack("cloth", (0.22, 0.13, 0.10)))
    # A scroll case and a satchel.
    case = s.seg_mask((0.12, 0.495, 0.0), (0.42, 0.495, 0.02), 0.045)
    s.put(case, pack("cloth", LEATHER))
    for ex in (0.12, 0.42):
        s.put(s.seg_mask((ex - 0.012, 0.495, 0.0), (ex + 0.012, 0.495, 0.0), 0.05), pack("bronze", (0.42, 0.33, 0.20)))
    sat = _ell(x, y, z, (0.62, 0.52, 0.0), (0.14, 0.08, 0.1)) & (y >= 0.45)
    s.put(F(s, sat), pack("cloth", (0.33, 0.22, 0.14)))
    flap = _ell(x, y, z, (0.62, 0.55, 0.06), (0.135, 0.06, 0.06)) & (y >= 0.48) & (z > 0.06)
    s.put(F(s, flap), pack("cloth", (0.28, 0.18, 0.11)))
    strap = (np.abs(x - 0.72) < 0.0125) & (z > 0.19) & (z < 0.215) & (y >= 0.2) & (y < 0.45)
    s.put(F(s, strap), pack("cloth", (0.25, 0.16, 0.10)))
    # Under it: a box of practice wands.
    box = (np.abs(x - 0.05) < 0.2) & (np.abs(z) < 0.12) & (y < 0.14) & ~((np.abs(x - 0.05) < 0.175) & (np.abs(z) < 0.095) & (y >= 0.025))
    s.put(F(s, box), G.planks("wood", WALNUT, along=0, width=0.07, seed=705, vs=0.025))
    for k in range(6):
        wz = -0.07 + k * 0.028
        wand = s.seg_mask((-0.12, 0.03 + 0.01 * (k % 2), wz), (0.27, 0.13 + 0.01 * (k % 3), wz + 0.01), 0.011)
        s.put(wand & (s.c == 0), pack("wood", (0.45, 0.34, 0.22)))


def env_notice(s):
    """A wooden notice board 1.4 x 1.0 m on two posts (top 1.9 m) under a little pitched roof; pinned papers with
    illegible marks only (rows of strokes, dots, one sketch of a duel stance), a torn corner, pins. (Breakable "wood".)"""
    x, y, z = s.grids()
    for sx in (-0.66, 0.66):
        s.put(F(s, (np.abs(x - sx) < 0.04) & (np.abs(z) < 0.04) & (y < 2.0)), G.grain("wood", OAK_DARK, along=1, seed=711))
    board = (np.abs(x) < 0.7) & (z >= -0.03) & (z < 0.01) & (y >= 0.9) & (y < 1.9)
    s.put(F(s, board), G.planks("wood", WALNUT, along=0, width=0.12, var=0.06, seed=712, vs=0.025))
    frame = (np.abs(x) < 0.72) & (z >= -0.03) & (z < 0.035) & (y >= 0.88) & (y < 1.92) & ~((np.abs(x) < 0.68) & (y >= 0.92) & (y < 1.88))
    s.put(F(s, frame), G.grain("wood", OAK_DARK, along=0, seed=713))
    roof_y = 2.0 + 0.18 - np.abs(z) * 0.9
    roof = (np.abs(x) < 0.8) & (np.abs(z) < 0.2) & (y >= roof_y - 0.04) & (y < roof_y)
    s.put(F(s, roof), G.planks("wood", (0.20, 0.13, 0.08), along=0, width=0.06, seed=714, vs=0.025))
    # The papers.
    rng = np.random.default_rng(715)
    sheets = [(-0.45, 1.6, 0.17, 0.2), (-0.12, 1.65, 0.14, 0.17), (0.2, 1.58, 0.2, 0.24), (0.5, 1.67, 0.13, 0.15),
              (-0.4, 1.17, 0.19, 0.17), (-0.02, 1.2, 0.16, 0.2), (0.32, 1.15, 0.15, 0.16), (0.55, 1.3, 0.1, 0.14)]
    for i, (px, py, hw, hh) in enumerate(sheets):
        tone = np.asarray(PAPER, np.float32) * rng.uniform(0.88, 1.05)
        sh = (np.abs(x - px) < hw * 0.5) & (np.abs(y - py) < hh * 0.5) & (z >= 0.01) & (z < 0.035)
        if i == 2:   # a torn corner
            sh &= ~(((x - px) + (y - py)) > hw * 0.5 + hh * 0.5 - 0.07)
        s.put(F(s, sh), pack("plaster", tone))
        if i == 5:   # a sketch of a duel stance: a figure of strokes (a body, a leaning leg, an arm out), not a letter
            fig = s.seg_mask((px, py + 0.06, 0.03), (px, py - 0.02, 0.03), 0.009) | s.seg_mask((px, py - 0.02, 0.03), (px - 0.04, py - 0.08, 0.03), 0.009) | \
                s.seg_mask((px, py - 0.02, 0.03), (px + 0.05, py - 0.08, 0.03), 0.009) | s.seg_mask((px, py + 0.04, 0.03), (px + 0.06, py + 0.06, 0.03), 0.009)
            s.put(fig & F(s, sh), pack("plaster", INK))
            s.put(F(s, sh) & s.sphere_mask((px, py + 0.085, 0.03), 0.018), pack("plaster", INK))
        else:        # illegible rows of strokes and dots
            row = np.floor((py + hh * 0.5 - 0.03 - y) / 0.025)
            ink = (np.mod(np.floor((py + hh * 0.5 - 0.03 - y) / 0.0125), 2) == 0) & (row >= 0) & (row < int(hh / 0.025) - 1) & \
                (hash3(row.astype(np.int64), np.floor((x - px) / 0.05).astype(np.int64), i, 716) < 0.6) & (np.abs(x - px) < hw * 0.5 - 0.025)
            s.put(F(s, sh & ink), pack("plaster", (0.20, 0.18, 0.17)))
        pin = (np.abs(x - px) < 0.0125) & (np.abs(y - (py + hh * 0.5 - 0.02)) < 0.0125) & (z >= 0.035) & (z < 0.06)
        s.put(F(s, pin), pack("iron", (0.3, 0.28, 0.25)))


def env_lectern(s):
    """The duel register: a slanted lectern 1.1 m with a chained open ledger, a quill in an ink pot. (Breakable "wood".)"""
    x, y, z = s.grids()
    s.put(F(s, (np.abs(x) < 0.2) & (np.abs(z) < 0.18) & (y < 0.07)), G.grain("wood", OAK_DARK, along=0, seed=721))
    s.put(F(s, (np.abs(x) < 0.05) & (np.abs(z) < 0.05) & (y < 0.98)), G.grain("wood", OAK, along=1, seed=722))
    ytop = 1.02 + (0.2 - z) * 0.36
    desk = (np.abs(x) < 0.3) & (np.abs(z) < 0.2) & (y >= ytop - 0.1) & (y < ytop) & (y < 1.12)
    s.put(F(s, desk), G.planks("wood", OAK, along=0, width=0.1, seed=723, vs=0.025))
    page = (np.abs(x) < 0.26) & (np.abs(x) > 0.012) & (np.abs(z) < 0.16) & (y >= ytop) & (y < ytop + 0.025)
    s.put(F(s, page), pack("plaster", PARCH))
    lines = page & (np.mod(np.floor((z + 0.16) / 0.025), 2) == 1) & (np.abs(x) > 0.04) & (np.abs(x) < 0.23) & \
        (hash3(np.floor((z + 0.16) / 0.025).astype(np.int64), np.floor(x / 0.05).astype(np.int64), 0, 724) < 0.7)
    s.put(F(s, lines), pack("plaster", (0.28, 0.25, 0.22)))
    s.put(F(s, (np.abs(x) < 0.0125) & (np.abs(z) < 0.17) & (y >= ytop) & (y < ytop + 0.035)), pack("cloth", (0.25, 0.12, 0.1)))
    for k in range(10):
        ly = 0.75 + k * 0.025
        s.put(F(s, (np.abs(x - 0.06) < 0.0125) & (np.abs(z - 0.065) < 0.0125) & (np.abs(y - ly) < 0.0125) & (k % 2 == 0)), pack("iron", IRON))
        s.put(F(s, (np.abs(x - 0.075) < 0.0125) & (np.abs(z - 0.07) < 0.0125) & (np.abs(y - ly) < 0.0125) & (k % 2 == 1)), pack("iron", IRON))
    # A little shelf at its side with the ink pot and the quill.
    s.put(F(s, (x >= 0.3) & (x < 0.42) & (np.abs(z) < 0.07) & (y >= 1.0) & (y < 1.025)), G.grain("wood", OAK, along=0, seed=725))
    s.put(F(s, (np.sqrt((x - 0.36) ** 2 + z ** 2) < 0.03) & (y >= 1.025) & (y < 1.075)), pack("iron", (0.05, 0.05, 0.07)))
    s.put(s.seg_mask((0.36, 1.06, 0.0), (0.43, 1.25, -0.03), 0.008), pack("plaster", (0.70, 0.68, 0.62)))
    s.put(s.seg_mask((0.39, 1.14, -0.012), (0.43, 1.26, -0.03), 0.017), pack("plaster", (0.66, 0.64, 0.6)))


def env_urn(s):
    """A stone urn with a small bay tree. (Breakable "clay": shards, soil, the little tree falls.)"""
    x, y, z = s.grids()

    def prof(t):
        return 0.16 + 0.14 * np.sin(np.clip(t, 0, 1) * math.pi * 0.85) + 0.06 * np.clip((t - 0.85) / 0.15, 0, 1)
    urn = s.lathe_mask((0, 0, 0), prof, 0.0, 0.62)
    s.put(F(s, urn), G.plain("terracotta", (0.36, 0.31, 0.28), 0.04, 0.06, seed=731))
    band = urn & F(s, (np.abs(y - 0.42) < 0.03))
    s.put(band, pack("terracotta", (0.31, 0.27, 0.25)))
    soil = F(s, (np.sqrt(x * x + z * z) < 0.24) & (y >= 0.55) & (y < 0.6))
    s.put(soil, pack("terracotta", (0.16, 0.12, 0.09)))
    s.put(s.seg_mask((0, 0.55, 0), (0.02, 1.15, 0.01), 0.035), pack("wood", (0.24, 0.18, 0.12)))
    crown = s.sphere_mask((0.01, 1.38, 0.0), 0.34, (1.0, 1.15, 1.0))
    n = vnoise(x, y, z, 0.12, 733)
    rgb_put(s, crown & F(s, n > 0.32), "leaf", leaves_fn(734, dark_inside=lambda X, Y, Z: 0.7 + 0.3 * np.clip(np.sqrt(X ** 2 + (Y - 1.38) ** 2 + Z ** 2) / 0.34, 0, 1)))


def env_banner(s):
    """The academy livery on an iron rod at 3.8 m, hanging to 1.3 m: deep slate-indigo, the Ordan mark in parchment, the
    bottom cut in three tails. Its frame: the wall's face at z = 0, the floor at y = 0 (the game sways the cloth)."""
    x, y, z = s.grids()
    rod = (np.abs(x) < 0.55) & (np.abs(y - 3.8) < 0.05) & (z >= 0.1) & (z < 0.2)
    s.put(F(s, rod), pack("iron", IRON))
    for sx in (-0.5, 0.5):
        s.put(F(s, (np.abs(x - sx) < 0.05) & (np.abs(y - 3.8) < 0.05) & (z >= 0.0) & (z < 0.15)), pack("iron", IRON))
        s.put(s.sphere_mask((sx * 1.12, 3.8, 0.15), 0.06), pack("iron", IRON))
    u = x
    tail = 1.3 + 0.3 * np.clip(1.0 - np.abs(np.mod(u + 0.45, 0.3) - 0.15) / 0.15, 0, 1)
    cloth = (np.abs(u) < 0.45) & (y >= tail) & (y < 3.75) & (z >= 0.15) & (z < 0.2)
    fold = 0.93 + 0.07 * np.cos(u * 22.0)

    def col(X, Y, Z, i, j, k):
        c = shade(LIVERY, (0.93 + 0.07 * np.cos(X * 22.0)))
        border = (np.abs(X) > 0.38) | (Y > 3.62)
        c[border] *= 0.75
        mk = ordan_mark(X, Y - 2.6, r=0.17, w=0.075, stem=0.44, dia=0.13)
        c[mk] = np.asarray(PARCH, np.float32) * 0.9
        return c
    rgb_put(s, cloth, "cloth", col)


# ====================================================================== the skyline (near ranges, mid towers and halls, far roofs)

def _idx(s, a, b):
    """Index slices of the box a..b (metres), clipped to the grid."""
    lo = np.floor((np.asarray(a, float) - s.lo) / s.vs + 1e-6).astype(int)
    hi = np.ceil((np.asarray(b, float) - s.lo) / s.vs - 1e-6).astype(int)
    lo = np.clip(lo, 0, np.asarray(s.c.shape))
    hi = np.clip(hi, 0, np.asarray(s.c.shape))
    return tuple(slice(lo[i], hi[i]) for i in range(3))


def fill(s, a, b, val):
    s.c[_idx(s, a, b)] = val


def carve_box(s, a, b):
    s.c[_idx(s, a, b)] = 0


def gable(s, x0, x1, z0, z1, y0, h, val, along="x", eave=0.0):
    """A gable roof over the box (its ridge along `along`), from y0 up h metres, overhanging by `eave`."""
    n = max(1, int(round(h / s.vs)))
    for k in range(n):
        y = y0 + k * s.vs
        f = 1.0 - (k + 0.5) / n
        if along == "x":
            mid, half = (z0 + z1) / 2, (z1 - z0) / 2 + eave
            fill(s, (x0 - eave, y, mid - half * f), (x1 + eave, y + s.vs, mid + half * f), val)
        else:
            mid, half = (x0 + x1) / 2, (x1 - x0) / 2 + eave
            fill(s, (mid - half * f, y, z0 - eave), (mid + half * f, y + s.vs, z1 + eave), val)


def windows_row(s, x0, x1, step, w, y0, y1, zf, depth, seed, lit_p, along="x", face=1):
    """A row of small deep windows on a face at z = zf (along x) or x = zf (along z), about lit_p of them lit."""
    n = 0
    u = x0 + step / 2
    while u < x1 - w / 2:
        lit = hash3(int(round(u * 10)), int(round(y0 * 10)), int(round(zf * 10)), seed) < lit_p
        val = pack("glass", GLASS_LIT) if lit else pack("glassdark", (0.12, 0.13, 0.17))
        if along == "x":
            a, b = (u - w / 2, y0, zf - depth if face > 0 else zf), (u + w / 2, y1, zf if face > 0 else zf + depth)
        else:
            a, b = (zf - depth if face > 0 else zf, y0, u - w / 2), (zf if face > 0 else zf + depth, y1, u + w / 2)
        carve_box(s, a, b)
        if along == "x":
            fill(s, (a[0], a[1], (a[2] if face > 0 else b[2] - s.vs)), (b[0], b[1], (a[2] + s.vs if face > 0 else b[2])), val)
        else:
            fill(s, ((a[0] if face > 0 else b[0] - s.vs), a[1], a[2]), ((a[0] + s.vs if face > 0 else b[0]), b[1], b[2]), val)
        n += 1
        u += step


def _tint_layers(s, base, seed, var=0.06):
    """Recolours the stone cells of a coarse model in courses (one shade per 1 m course and 2 m block), so it reads as
    masonry at a distance without speckle."""
    x, y, z = s.grids()
    m = (s.c >> 24) == V.MAT_ID["stone"]
    idx = np.nonzero(m)
    X = s.lo[0] + (idx[0] + 0.5) * s.vs
    Y = s.lo[1] + (idx[1] + 0.5) * s.vs
    Z = s.lo[2] + (idx[2] + 0.5) * s.vs
    v = s.c[idx]
    rgb = np.stack([(v >> 16) & 255, (v >> 8) & 255, v & 255], -1).astype(np.float32) / 255.0
    h = hash3(np.floor((X + Z) / 2.0).astype(np.int64), np.floor(Y / 1.0).astype(np.int64), 0, seed)
    rgb *= (1.0 + var * (h - 0.5) * 2.0)[:, None]
    s.c[idx] = pack("stone", rgb)


def env_range_side(s):
    """The college range right behind a long wall (its front on z = 0, facing +z): two storeys over the courtyard wall to
    9 m, slate roofs to 11.5 m with a cross gable, dormers, four chimneys, small deep windows (about 1 in 6 lit)."""
    st = pack("stone", (0.16, 0.16, 0.19))
    roof = pack("slate", ROOF)
    secs = [(-11.6, -4.2, 9.0, 2.5), (-4.2, 3.4, 9.6, 2.7), (3.4, 11.6, 8.7, 2.4)]
    for (x0, x1, h, rh) in secs:
        fill(s, (x0, 0, -3.4), (x1, h, 0), st)
        gable(s, x0, x1, -3.4, 0.0, h, rh, roof, eave=0.25)
        fill(s, (x0 - 0.25, h - 0.25, -0.25), (x1 + 0.25, h, 0.25), pack("stone", (0.20, 0.20, 0.23)))
    # A cross gable over the middle section, facing the courtyard.
    fill(s, (-1.6, 0, -1.0), (1.6, 10.2, 0.5), st)
    gable(s, -1.6, 1.6, -3.2, 0.5, 10.2, 2.6, roof, along="z", eave=0.25)
    # Windows: two rows on the faces above the courtyard wall.
    windows_row(s, -11.4, -1.8, 1.9, 0.5, 5.0, 6.25, 0.0, 0.5, 801, 1 / 6)
    windows_row(s, 1.8, 11.4, 1.9, 0.5, 5.0, 6.25, 0.0, 0.5, 802, 1 / 6)
    windows_row(s, -11.4, -1.8, 1.9, 0.5, 7.0, 8.0, 0.0, 0.5, 803, 1 / 6)
    windows_row(s, 1.8, 11.4, 1.9, 0.5, 7.0, 8.0, 0.0, 0.5, 804, 1 / 6)
    windows_row(s, -1.2, 1.2, 0.8, 0.5, 7.0, 8.25, 0.5, 0.5, 805, 0.34)
    fill(s, (-11.6, 4.5, 0.0), (11.6, 4.75, 0.25), pack("stone", (0.19, 0.19, 0.22)))
    # Dormers on the front slopes.
    for dx in (-9.0, -6.3, 5.4, 8.6):
        sec = [q for q in secs if q[0] <= dx < q[1]][0]
        yb = sec[2] + 0.3
        fill(s, (dx - 0.55, yb, -1.4), (dx + 0.55, yb + 1.1, -0.3), st)
        gable(s, dx - 0.55, dx + 0.55, -1.6, -0.3, yb + 1.1, 0.6, roof, along="z", eave=0.1)
        lit = hash3(int(dx * 10), 0, 0, 806) < 0.25
        fill(s, (dx - 0.25, yb + 0.25, -0.3), (dx + 0.25, yb + 0.9, -0.05), pack("glass", GLASS_LIT) if lit else pack("glassdark", (0.12, 0.13, 0.17)))
    # Chimneys.
    for (cx, top) in ((-8.0, 13.3), (-2.5, 13.8), (3.0, 13.0), (8.6, 12.6)):
        fill(s, (cx - 0.4, 6.0, -2.1), (cx + 0.4, top, -1.3), pack("stone", (0.15, 0.145, 0.16)))
        fill(s, (cx - 0.5, top - 0.25, -2.2), (cx + 0.5, top, -1.2), pack("stone", (0.19, 0.18, 0.20)))
    _tint_layers(s, None, 807)


def env_range_end(s):
    """The low range behind an end wall (front on z = 0): a parapet to 6 m, a flat roof, a few small windows. Simple, so
    the foe's backdrop stays calm."""
    st = pack("stone", (0.22, 0.22, 0.25))
    fill(s, (-8.6, 0, -2.6), (8.6, 5.4, 0), st)
    fill(s, (-8.6, 5.4, -2.6), (8.6, 5.6, 0.15), pack("stone", (0.26, 0.26, 0.29)))
    for k in range(-8, 9):
        if k % 2 == 0:
            fill(s, (k - 0.3, 5.6, -0.3), (k + 0.3, 6.0, 0.15), pack("stone", (0.25, 0.25, 0.28)))
    fill(s, (-8.6, 5.4, -2.4), (8.6, 5.5, -0.3), pack("slate", ROOF))
    windows_row(s, -8.2, -3.5, 1.6, 0.4, 4.6, 5.2, 0.0, 0.5, 811, 0.15)
    windows_row(s, 3.5, 8.2, 1.6, 0.4, 4.6, 5.2, 0.0, 0.5, 812, 0.15)
    _tint_layers(s, None, 813)


def env_mid_hall(s):
    """The Great Hall (mid distance, its front on z = 0): a long gabled hall, buttresses, five tall arched windows (two
    lit), a small bell cote on the ridge."""
    st = pack("stone", (0.20, 0.20, 0.23))
    fill(s, (-11, 0, -9), (11, 12, 0), st)
    gable(s, -11, 11, -9, 0, 12, 6.5, pack("slate", (0.11, 0.12, 0.15)), eave=0.5)
    for bx in (-11.0, -6.6, -2.2, 2.2, 6.6, 11.0):
        fill(s, (bx - 0.5, 0, 0), (bx + 0.5, 10.5, 1.0), pack("stone", (0.22, 0.22, 0.25)))
    lit = {-4.4: True, 4.4: False, 0.0: True}
    x, y, z = s.grids()
    for wx in (-8.8, -4.4, 0.0, 4.4, 8.8):
        c = x - wx
        win = F(s, _arch_lancet(c, y, 0.9, 8.5) & (y >= 4.0) & (z >= -0.5) & (z < 0.0))
        s.carve(win)
        isl = lit.get(wx, False) and wx != 0.0 or wx == -4.4 or wx == 8.8
        pane = F(s, _arch_lancet(c, y, 0.9, 8.5) & (y >= 4.0) & (z >= -1.0) & (z < -0.5))
        s.put(pane, pack("glass", GLASS_LIT) if wx in (-4.4, 8.8) else pack("glassdark", (0.11, 0.12, 0.16)))
        mull = pane & F(s, (np.abs(c) < 0.25) | (np.abs(np.mod(y, 1.5) - 0.75) < 0.25))
        s.put(mull, pack("stone", (0.18, 0.18, 0.21)))
    # The bell cote: an open arch on the ridge.
    fill(s, (-0.8, 17.5, -5.2), (0.8, 21.0, -3.8), pack("stone", (0.24, 0.24, 0.27)))
    carve_box(s, (-0.5, 18.0, -5.3), (0.5, 20.0, -3.7))
    fill(s, (-0.2, 18.6, -4.7), (0.2, 19.6, -4.3), pack("bronze", (0.22, 0.18, 0.12)))
    gable(s, -0.8, 0.8, -5.4, -3.6, 21.0, 1.5, pack("slate", (0.11, 0.12, 0.15)), along="z", eave=0.2)
    _tint_layers(s, None, 821)


def env_mid_library(s):
    """The Library (mid distance, front on z = 0): a long roof with a row of warm clerestory windows, and at its end a
    square tower with a shallow dome (the observatory)."""
    st = pack("stone", (0.20, 0.20, 0.23))
    fill(s, (-13, 0, -8), (9, 10, 0), st)
    fill(s, (-11, 10, -6.5), (7, 12.5, -1.5), st)
    gable(s, -13, 9, -8, 0, 10, 2.0, pack("slate", (0.11, 0.12, 0.15)), eave=0.4)
    windows_row(s, -11, 7, 1.5, 0.6, 10.6, 12.0, -1.5, 0.5, 831, 0.7)
    gable(s, -11, 7, -6.5, -1.5, 12.5, 2.5, pack("slate", (0.11, 0.12, 0.15)), eave=0.3)
    windows_row(s, -12, 8, 2.2, 0.7, 3.5, 7.5, 0.0, 0.5, 832, 0.25)
    # The observatory tower and its dome.
    fill(s, (9, 0, -7.5), (15, 21, -1.5), pack("stone", (0.21, 0.21, 0.24)))
    fill(s, (8.7, 20.5, -7.8), (15.3, 21.2, -1.2), pack("stone", (0.25, 0.25, 0.28)))
    x, y, z = s.grids()
    dome = F(s, ((x - 12) ** 2 + (z + 4.5) ** 2) / 9.0 + ((y - 21.2) / 2.6) ** 2 < 1.0) & F(s, y >= 21.2)
    s.put(dome, pack("bronze", (0.16, 0.17, 0.16)))
    slit = dome & F(s, (np.abs(x - 12) < 0.3) & (z > -4.5))
    s.put(slit, pack("glassdark", (0.05, 0.05, 0.07)))
    windows_row(s, 9.5, 14.5, 2.5, 0.6, 15.0, 17.0, -1.5, 0.5, 833, 0.5)
    _tint_layers(s, None, 834)


def env_mid_tower(s):
    """A flat-topped tower with a crenellated parapet (mid distance)."""
    st = pack("stone", (0.20, 0.20, 0.23))
    fill(s, (-2.5, 0, -2.5), (2.5, 19, 2.5), st)
    fill(s, (-2.8, 19, -2.8), (2.8, 19.5, 2.8), pack("stone", (0.24, 0.24, 0.27)))
    for k in range(-2, 3):
        for (a, b) in (((k * 1.1 - 0.3, 19.5, -2.8), (k * 1.1 + 0.3, 20.3, -2.3)), ((k * 1.1 - 0.3, 19.5, 2.3), (k * 1.1 + 0.3, 20.3, 2.8)),
                       ((-2.8, 19.5, k * 1.1 - 0.3), (-2.3, 20.3, k * 1.1 + 0.3)), ((2.3, 19.5, k * 1.1 - 0.3), (2.8, 20.3, k * 1.1 + 0.3))):
            fill(s, a, b, pack("stone", (0.24, 0.24, 0.27)))
    for face in (1, -1):
        windows_row(s, -2.0, 2.0, 2.0, 0.5, 9.0, 10.5, 2.5 * face, 0.5, 841 + face, 0.3, face=1 if face > 0 else -1)
        windows_row(s, -2.0, 2.0, 2.0, 0.5, 14.0, 15.5, 2.5 * face, 0.5, 843 + face, 0.3, face=1 if face > 0 else -1)
    _tint_layers(s, None, 845)


def env_far(s):
    """The far ring (45-80 m): rooftops of the academy town as low-detail silhouettes, two far towers, a faint ridge on
    the north. Dark, sinking toward the sky's colour."""
    rng = np.random.default_rng(851)
    wall = pack("stone", FAR)
    roofv = pack("slate", (0.06, 0.065, 0.09))
    n = 0
    while n < 70:
        ang = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(46, 74)
        cx, cz = r * math.cos(ang), r * math.sin(ang)
        w, d = rng.uniform(5, 11), rng.uniform(4, 7)
        h = rng.uniform(7, 15) + max(0.0, (r - 55) * 0.15)
        along = "x" if abs(math.sin(ang)) > abs(math.cos(ang)) else "z"
        if along == "z":
            w, d = d, w
        fill(s, (cx - w / 2, 0, cz - d / 2), (cx + w / 2, h, cz + d / 2), wall)
        gable(s, cx - w / 2, cx + w / 2, cz - d / 2, cz + d / 2, h, rng.uniform(2.5, 4.5), roofv, along=along, eave=0.5)
        # One lit window in about seven houses, on the face toward the courtyard.
        if rng.uniform() < 1 / 7:
            fx = cx - math.copysign(w / 2, cx) if along == "z" else cx
            fz = cz - math.copysign(d / 2, cz) if along == "x" else cz
            fill(s, (fx - 0.5, h * 0.55, fz - 0.5), (fx + 0.5, h * 0.55 + 1.0, fz + 0.5), pack("glass", GLASS_LIT))
        if rng.uniform() < 0.4:
            fill(s, (cx - 0.5, h, cz - 0.5), (cx + 0.5, h + rng.uniform(3, 5), cz + 0.5), wall)
        n += 1
    # Two far towers: a square one with a low pyramid, a round one with a shallow cone (never clustered spires).
    fill(s, (-38, 0, 58), (-33, 30, 63), wall)
    for k in range(8):
        fill(s, (-38 + k * 0.3, 30 + k * 0.5, 58 + k * 0.3), (-33 - k * 0.3, 30.5 + k * 0.5, 63 - k * 0.3), roofv)
    x, y, z = s.grids()
    d = np.sqrt((x - 52) ** 2 + (z + 40) ** 2)
    s.put(F(s, (d < 3.2) & (y < 26)), wall)
    s.put(F(s, (d < 3.6 * (1 - (y - 26) / 4.0)) & (y >= 26) & (y < 30)), roofv)
    fill(s, (51.6, 20, -43.4), (52.4, 21.5, -43.0), pack("glass", GLASS_LIT))
    # The north ridge: low hills behind everything.
    ridge_h = 10 + 7 * vnoise(x, 0 * x, 0 * x + 3.0, 22.0, 853) + 3 * vnoise(x, 0 * x, 0 * x, 7.0, 854)
    s.put(F(s, (z < -76) & (y < ridge_h)), pack("stone", (0.045, 0.05, 0.07)))


MODELS = {
    # name: (lo, hi, builder, voxel size)
    "env_floor": ((-10.0, -0.1, -8.0), (10.0, 0.0, 8.0), env_floor, 0.05),
    "env_wall_side": ((-10.6, -0.05, -1.95), (10.6, FACE_TOP, 0.45), env_wall_side, 0.05),
    "env_wall_side_top": ((-10.6, FACE_TOP, -0.7), (10.6, 4.6, 0.4), env_wall_side_top, 0.1),
    "env_wall_end": ((-8.0, -0.05, -0.65), (8.0, FACE_TOP, 0.45), env_wall_end, 0.05),
    "env_wall_end_top": ((-8.0, FACE_TOP, -0.7), (8.0, 4.6, 0.4), env_wall_end_top, 0.1),
    "env_statue_carto": ((-0.46, 0.0, -0.34), (0.46, 2.56, 0.54), env_statue_carto, 0.025),
    "env_statue_scribe": ((-0.46, 0.0, -0.34), (0.46, 2.56, 0.54), env_statue_scribe, 0.025),
    "env_bench": ((-0.82, 0.0, -0.23), (0.82, 0.62, 0.23), env_bench, 0.025),
    "env_notice": ((-0.82, 0.0, -0.22), (0.82, 2.22, 0.22), env_notice, 0.025),
    "env_lectern": ((-0.32, 0.0, -0.22), (0.46, 1.3, 0.22), env_lectern, 0.025),
    "env_urn": ((-0.4, 0.0, -0.4), (0.4, 1.8, 0.4), env_urn, 0.05),
    "env_banner": ((-0.65, 1.25, 0.0), (0.65, 3.9, 0.25), env_banner, 0.05),
    "env_range_side": ((-12.0, 0.0, -3.75), (12.0, 14.0, 0.75), env_range_side, 0.25),
    "env_range_end": ((-8.75, 0.0, -2.75), (8.75, 6.25, 0.25), env_range_end, 0.25),
    "env_mid_hall": ((-12.0, 0.0, -10.0), (12.0, 23.0, 1.5), env_mid_hall, 0.5),
    "env_mid_library": ((-13.5, 0.0, -8.5), (15.5, 24.5, 0.5), env_mid_library, 0.5),
    "env_mid_tower": ((-3.0, 0.0, -3.0), (3.0, 20.5, 3.0), env_mid_tower, 0.5),
    "env_far": ((-82.0, 0.0, -82.0), (82.0, 36.0, 82.0), env_far, 0.5),
}
CHUNKS = {
    "env_bench": dict(k=8, seed=31, fresh=(0.62, 0.46, 0.30)),
    "env_notice": dict(k=6, seed=33, fresh=(0.62, 0.46, 0.30)),
    "env_lectern": dict(k=6, seed=35, fresh=(0.62, 0.46, 0.30)),
    "env_urn": dict(k=8, seed=37, fresh=(0.55, 0.42, 0.34)),
}


def build(name):
    lo, hi, fn, vs = MODELS[name]
    sc = V.Sculpt(vs, lo, hi)
    G.PER_VOX[0] = False
    fn(sc)
    cull = 0.001 if name in ("env_floor",) else -1e9
    M.export(name, sc, cull_floor=-0.099 if name == "env_floor" else -1e9)
    if name in CHUNKS:
        M.export_chunks(name + "_chunks", sc, **CHUNKS[name])


if __name__ == "__main__":
    names = sys.argv[1:] or list(MODELS)
    for nm in names:
        build(nm)
