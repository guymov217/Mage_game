"""The campaign maps' voxel art (art/voxel/*.glb for scripts/game/arena_maps.gd): the Temple Court of Mars and the Hippodrome.

Built on the arena's own kit (tools/voxlib.py, the helpers of tools/gen_voxel_art.py), but bolder: chunkier voxels on what
stands in the eye (10 cm for the floors and the architecture, 20 cm and more for the giants and the far set pieces, 5 cm
only for small things), a lot more of it, and worn: soot, moss, cracks, chips, stains, rubble, so that each place looks
lived in and fought over, the way a Teardown level does.

    python3 tools/gen_map_art.py              # everything
    python3 tools/gen_map_art.py temple_floor # one model
"""
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3, vnoise, tint, pack  # noqa: E402
import gen_voxel_art as G  # noqa: E402

OUT = G.OUT

# ---- palette (sRGB), richer than the arena's pale travertine
MARBLE_C = [(0.88, 0.84, 0.76), (0.82, 0.76, 0.69), (0.74, 0.74, 0.72), (0.80, 0.69, 0.64), (0.86, 0.80, 0.68)]
BASALT = (0.13, 0.12, 0.13)
CRIMSON = (0.50, 0.08, 0.07)
CRIMSON_DARK = (0.34, 0.05, 0.05)
GOLD = G.GOLD
EARTH = (0.34, 0.25, 0.17)
MOSS = (0.24, 0.36, 0.14)
SOOT = (0.10, 0.09, 0.08)
BONE = (0.90, 0.86, 0.74)


def export(name, s, cull_floor=-1e9, split=None, split_names=None):
    tris = V.export(s, os.path.join(OUT, name + ".glb"), name=name, cull_floor=cull_floor, split=split, split_names=split_names)
    print("%s.glb: %d triangles" % (name, tris))
    return tris


def lerp_c(a, b, k):
    """Colour arrays (k, 3) mixed by k (k,)."""
    return a * (1.0 - k)[:, None] + b * k[:, None]


def put2d(s, layer, mat, rgb, mask):
    """Fills the cells of one horizontal layer (y index `layer`) that are in `mask` (nx, nz) with the colours rgb (nx, nz, 3) of material `mat`."""
    ix, iz = np.nonzero(mask)
    if len(ix) == 0:
        return
    s.c[ix, layer, iz] = pack(mat, rgb[ix, iz])


def clear2d(s, layer, mask):
    ix, iz = np.nonzero(mask)
    s.c[ix, layer, iz] = 0


# ====================================================================== the temple court's floor

def flagstones(X, Z, seed, w=(1.7, 3.2), d=(1.3, 2.1)):
    """Rows of big flagstones over the plan (X, Z): a slab id per cell and its distance (m) to the slab's nearest edge, and the count."""
    rng = np.random.default_rng(seed)
    z_edges = [Z.min() - rng.uniform(0.0, 0.8)]
    while z_edges[-1] < Z.max() + 0.01:
        z_edges.append(z_edges[-1] + rng.uniform(*d))
    sid = np.zeros(X.shape, np.int64)
    dist = np.zeros(X.shape, np.float32)
    n = 0
    for r in range(len(z_edges) - 1):
        z0, z1 = z_edges[r], z_edges[r + 1]
        rows = (Z >= z0) & (Z < z1)
        x_edges = [X.min() - rng.uniform(0.0, 2.8)]
        while x_edges[-1] < X.max() + 0.01:
            x_edges.append(x_edges[-1] + rng.uniform(*w))
        for k in range(len(x_edges) - 1):
            x0, x1 = x_edges[k], x_edges[k + 1]
            m = rows & (X >= x0) & (X < x1)
            if not m.any():
                continue
            sid[m] = n
            dist[m] = np.minimum(np.minimum(X[m] - x0, x1 - X[m]), np.minimum(Z[m] - z0, z1 - Z[m]))
            n += 1
    return sid, dist, n


def seg_dist(X, Z, a, b):
    """Distance from every cell to the segment a-b (x, z)."""
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = np.clip(((X - ax) * dx + (Z - az) * dz) / L2, 0.0, 1.0)
    return np.sqrt((X - (ax + dx * t)) ** 2 + (Z - (az + dz * t)) ** 2)


def temple_floor(s):
    """The court's floor, 31 m by 23, three layers of 10 cm: big flagstones of polished marble, each its own shade and vein, laid in rows with joints a
    voxel wide and deep, cracked, chipped at the corners, a few lost and the earth showing, sooted round the fire pits, sand and damp along the walls, old dark
    stains by the altar, moss in the joints; and the mosaic: a sunburst of crimson and cream round the altar, gold-edged, a black and white band, gold
    lines running out to the gates and to the temple."""
    nx, ny, nz = s.shape
    X = np.broadcast_to(s.axis(0)[:, None], (nx, nz)).astype(np.float32)
    Z = np.broadcast_to(s.axis(2)[None, :], (nx, nz)).astype(np.float32)
    ix = np.broadcast_to(np.arange(nx)[:, None], (nx, nz))
    iz = np.broadcast_to(np.arange(nz)[None, :], (nx, nz))
    sid, edge, n_slabs = flagstones(X, Z, 11)
    rng = np.random.default_rng(12)
    pal = np.array(MARBLE_C, np.float32)
    pick = rng.integers(0, len(pal), n_slabs)
    shade = rng.uniform(0.92, 1.06, n_slabs).astype(np.float32)
    slab_c = pal[pick] * shade[:, None]
    col = slab_c[sid]
    # Veins: long soft streaks across each slab, a darker and a lighter set.
    vein = vnoise(X * 0.9 + Z * 0.35, 0 * X, Z * 0.2 - X * 0.12, 0.55, 21)
    col = col * (1.0 + 0.10 * (np.clip((vein - 0.58) * 5.0, 0, 1) - np.clip((0.35 - vein) * 5.0, 0, 1)))[..., None]
    col = col * (1.0 + 0.06 * (vnoise(X, 0 * X, Z, 3.0, 22) - 0.5))[..., None]
    # The lost slabs: the earth shows, a few of them, away from the middle.
    r = np.sqrt(X * X + Z * Z)
    lost_ids = set(int(i) for i in rng.choice(n_slabs, size=max(3, n_slabs // 28), replace=False))
    lost = np.isin(sid, list(lost_ids)) & (r > 7.5)
    # Cracks: a few long ones across slabs, wandering a little.
    crack = np.zeros(X.shape, bool)
    for k in range(34):
        a = (rng.uniform(-14, 14), rng.uniform(-10, 10))
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(1.2, 4.2)
        b = (a[0] + math.cos(ang) * ln, a[1] + math.sin(ang) * ln)
        mid = ((a[0] + b[0]) * 0.5 + rng.uniform(-0.25, 0.25), (a[1] + b[1]) * 0.5 + rng.uniform(-0.25, 0.25))
        crack |= (seg_dist(X, Z, a, mid) < 0.052) | (seg_dist(X, Z, mid, b) < 0.052)
    # Chips at the slabs' corners (a voxel or two) and the odd bite out of an edge.
    h = hash3(ix, 0, iz, 31)
    chip = (edge < 0.16) & (h < 0.07) | (edge < 0.3) & (hash3(ix // 2, 1, iz // 2, 32) < 0.025)
    joint = edge < 0.05
    # The mosaic.
    th = np.arctan2(Z, X)
    mosaic = r < 6.7
    wedge = np.floor(np.mod(th, math.tau) / (math.tau / 24.0)).astype(np.int64)
    wedge_edge = np.abs(np.mod(th, math.tau / 24.0) - (math.tau / 48.0)) * np.maximum(r, 0.01)
    mcol = np.zeros(X.shape + (3,), np.float32)
    mcol[...] = np.array(BASALT, np.float32)
    # Field B: crimson and cream wedges, thin gold between, 3.0 to 5.6.
    fb = (r >= 3.0) & (r < 5.6)
    wc = np.where((wedge % 2 == 0)[..., None], np.array(CRIMSON, np.float32), np.array((0.91, 0.86, 0.72), np.float32))
    mcol = np.where(fb[..., None], wc, mcol)
    # (A black lozenge in each cream wedge's middle, a gold dot in each crimson one's.)
    lozenge = fb & (wedge % 2 == 1) & (np.abs(r - 4.3) + wedge_edge * 1.6 < 0.45)
    mcol = np.where(lozenge[..., None], np.array((0.15, 0.13, 0.12), np.float32), mcol)
    dot = fb & (wedge % 2 == 0) & ((r - 4.3) ** 2 + (wedge_edge * 0 + (np.abs(np.mod(th, math.tau / 24.0) - math.tau / 48.0) * r)) ** 2 < 0.2 ** 2)
    mcol = np.where(dot[..., None], np.array(GOLD, np.float32), mcol)
    gold_line = (np.abs(wedge_edge - 0.0) < 0.0)  # (none: the wedges meet; the gold is the rings)
    ring_gold = ((np.abs(r - 2.95) < 0.1) | (np.abs(r - 5.7) < 0.1) | (np.abs(r - 6.7) < 0.1) | (np.abs(r - 3.15) < 0.04))
    band = (r >= 5.8) & (r < 6.6)
    chk = (np.floor((r - 5.8) / 0.4).astype(np.int64) + np.floor(np.mod(th, math.tau) * 6.2 / 0.4).astype(np.int64)) % 2 == 0
    mcol = np.where((band & chk)[..., None], np.array((0.24, 0.10, 0.09), np.float32), np.where(band[..., None], np.array((0.88, 0.8, 0.66), np.float32), mcol))
    mcol = np.where(ring_gold[..., None], np.array(GOLD, np.float32), mcol)
    # The star inside (under the altar): gold rays on black.
    star = (r < 2.9) & (np.abs(np.mod(th, math.tau / 8.0) - math.tau / 16.0) * r < 0.45 * (1.0 - r / 3.4))
    mcol = np.where((star)[..., None], np.array(GOLD, np.float32), mcol)
    # Gold lines out from the mosaic along the court's two axes.
    axis_line = ((np.abs(Z) < 0.1) & (r >= 3.0)) | ((np.abs(X) < 0.1) & (r >= 3.0))
    # Wear: the old dark stains by the altar, the soot round the pits, the sand and damp along the walls.
    pits = [(-4.6, 0.0), (4.6, 0.0)]
    soot = np.zeros(X.shape, np.float32)
    for p in pits:
        d = np.sqrt((X - p[0]) ** 2 + (Z - p[1]) ** 2)
        soot = np.maximum(soot, np.clip((2.2 - d) / 1.4, 0, 1) * (0.7 + 0.5 * vnoise(X, 0 * X, Z, 0.5, 41)))
    stain = np.clip((vnoise(X, 0 * X, Z, 0.9, 42) * vnoise(X + 5, 0 * X, Z - 3, 2.4, 43) - 0.30) * 7.0, 0, 1) * np.clip(1.4 - r / 9.0, 0, 1)
    wall_d = np.minimum(15.0 - np.abs(X), 11.0 - np.abs(Z))
    dirt = np.clip((1.4 - wall_d) / 1.4, 0, 1) * (0.55 + 0.6 * vnoise(X, 0 * X, Z, 0.7, 44))
    # The top layer (y index 2): the marble, the mosaic over it, the joints cut.
    top = col.copy()
    top = np.where(mosaic[..., None], mcol * (1.0 + 0.05 * (hash3(ix, 3, iz, 45) - 0.5))[..., None], top)
    top = np.where(axis_line[..., None], np.array(GOLD, np.float32), top)
    top = top * (1.0 - 0.55 * np.clip(soot, 0, 1))[..., None] + np.array(SOOT, np.float32) * (0.2 * np.clip(soot, 0, 1))[..., None]
    top = top * (1.0 - 0.45 * stain)[..., None] + np.array((0.22, 0.07, 0.05), np.float32) * (0.45 * stain)[..., None]
    top = top * (1.0 - 0.5 * dirt)[..., None] + np.array((0.55, 0.43, 0.30), np.float32) * (0.5 * dirt)[..., None]
    gold_mask = ((mosaic & (np.all(np.abs(mcol - np.array(GOLD, np.float32)) < 0.01, axis=-1))) | axis_line)
    cut = (joint & ~mosaic) | crack | (chip & ~mosaic) | lost
    # (In the mosaic the joints are only the cracks: the tesserae are laid close.)
    cut = cut | (joint & mosaic & (hash3(ix, 5, iz, 46) < 0.25) & (r > 6.0))
    # Layer 1: the mortar bed: dark, damp, mossy in places.
    bed = np.broadcast_to(np.array((0.20, 0.17, 0.14), np.float32), X.shape + (3,)).copy()
    mossy = (vnoise(X, 0 * X, Z, 0.45, 47) > 0.62) | ((hash3(ix, 6, iz, 48) < 0.12) & (dirt > 0.2))
    bed = np.where(mossy[..., None], np.array(MOSS, np.float32) * (0.8 + 0.5 * hash3(ix, 7, iz, 49))[..., None], bed)
    earth = np.broadcast_to(np.array(EARTH, np.float32), X.shape + (3,)) * (0.8 + 0.4 * hash3(ix, 8, iz, 50))[..., None]
    layer1 = np.where(lost[..., None], earth, bed)
    # A few weeds and pebbles on the lost slabs.
    weed = lost & (hash3(ix, 9, iz, 51) < 0.16)
    layer1 = np.where(weed[..., None], np.array((0.30, 0.46, 0.16), np.float32) * (0.8 + 0.5 * hash3(ix, 10, iz, 52))[..., None], layer1)
    # Fill: layer 0 (the bedrock) everywhere, layer 1 the bed (the lost slabs' earth), layer 2 the slab except where cut.
    allm = np.ones(X.shape, bool)
    put2d(s, 0, "stone", np.broadcast_to(np.array((0.14, 0.12, 0.10), np.float32), X.shape + (3,)), allm)
    put2d(s, 1, "stone", layer1, allm)
    put2d(s, 2, "marble", top, ~cut & ~gold_mask)
    put2d(s, 2, "gold", top, ~cut & gold_mask)
    # Rubble on the lost slabs and about: a few loose chunks of marble lying proud (one voxel up is not possible in the plane: they are in the props).



# ====================================================================== the figures

G.FONT.update({
    "T": ["111", "010", "010", "010", "010"], "I": ["111", "010", "010", "010", "111"],
    "L": ["100", "100", "100", "100", "111"], "O": ["111", "101", "101", "101", "111"],
})


def bronze_fn(seed, amount=0.16, scale=0.3):
    return G.patina((0.60, 0.40, 0.20), seed=seed, amount=amount, scale=scale)


def figure(s, ox, oy, oz, H, pose="spear", seed=0, marble=False, face=1.0):
    """A standing warrior H metres tall, his feet at (ox, oy, oz), facing +z (or -z with face=-1): legs in greaves, the kilt of leather
    strips, the muscled cuirass with a gorgon's head on it, a cloak behind, the crested helmet; `pose`: "spear" (the right hand up on a
    spear planted at his side, the left on a round shield stood by his knee), "sword" (a sword point down, the shield), "torch" (a torch held
    up), "idle" (arms down). `marble`: the whole of white marble with a few gilt things, a statue; else bronze gone green in places, gold, crimson."""
    x, y, z = s.grids()
    vs = s.vs
    k = H
    f = face

    def X(v):
        return ox + v * k

    def Y(v):
        return oy + v * k

    def Z(v):
        return oz + f * v * k
    if marble:
        body = G.plain("marble", (0.90, 0.88, 0.82), 0.03, 0.07, seed=seed + 1)
        limb = G.plain("marble", (0.88, 0.85, 0.79), 0.03, 0.07, seed=seed + 2)
        cuir = G.plain("marble", (0.84, 0.81, 0.75), 0.03, 0.07, seed=seed + 3)
        cloth = G.plain("marble", (0.80, 0.77, 0.70), 0.04, 0.08, seed=seed + 4)
        kilt_a, kilt_b = G.plain("marble", (0.86, 0.83, 0.77), 0.03, 0.06, seed=seed + 5), G.plain("marble", (0.78, 0.75, 0.68), 0.03, 0.06, seed=seed + 6)
        gold = pack("marble", (0.76, 0.72, 0.65))
        crest = G.plain("marble", (0.78, 0.75, 0.68), 0.03, 0.06, seed=seed + 7)
        shield_a, shield_b = pack("marble", (0.80, 0.77, 0.70)), pack("gold", GOLD)
    else:
        body = bronze_fn(seed + 1, 0.16, 0.3 * k / 8.8 + 0.05)
        limb = bronze_fn(seed + 2, 0.14, 0.3 * k / 8.8 + 0.05)
        cuir = bronze_fn(seed + 3, 0.12, 0.3 * k / 8.8 + 0.05)
        cloth = G.plain("cloth", CRIMSON, 0.06, 0.12, seed=seed + 4)
        kilt_a, kilt_b = G.plain("cloth", CRIMSON, 0.05, 0.08, seed=seed + 5), bronze_fn(seed + 6, 0.1)
        gold = pack("gold", GOLD)
        crest = G.plain("cloth", (0.62, 0.08, 0.07), 0.08, 0.1, seed=seed + 7)
        shield_a, shield_b = pack("bronze", (0.62, 0.42, 0.22)), pack("gold", GOLD)
    dark = pack("stone", (0.10, 0.09, 0.09))
    # Legs: the right (+x) bears the weight, the left is a step out and forward.
    legs = (((1.0, (0.062, 0.50, 0.0), (0.066, 0.27, 0.012), (0.062, 0.052, 0.0)),
             (-1.0, (-0.062, 0.50, 0.0), (-0.078, 0.27, 0.05), (-0.098, 0.052, 0.07))))
    for sx, hip, knee, ankle in legs:
        h = (X(hip[0]), Y(hip[1]), Z(hip[2]))
        kn = (X(knee[0]), Y(knee[1]), Z(knee[2]))
        an = (X(ankle[0]), Y(ankle[1]), Z(ankle[2]))
        s.put(s.seg_mask(h, kn, 0.064 * k), limb)
        s.put(s.seg_mask(kn, an, 0.048 * k), limb)
        s.put(s.sphere_mask(kn, 0.058 * k), limb)
        # The greave: gold over the shin, a ridge down it.
        s.put(s.seg_mask((kn[0], kn[1] - 0.02 * k, kn[2]), (an[0], an[1] + 0.012 * k, an[2]), 0.052 * k) & ~s.seg_mask(kn, an, 0.04 * k) | (s.seg_mask((kn[0], kn[1] - 0.02 * k, kn[2]), (an[0], an[1] + 0.012 * k, an[2]), 0.051 * k) & (f * (z - an[2]) > 0.0)), gold)
        # The foot in its sandal.
        s.box((an[0] - 0.036 * k, oy, an[2] - 0.03 * k * f if f > 0 else an[2] - 0.095 * k), (an[0] + 0.036 * k, oy + 0.04 * k, an[2] + 0.095 * k * f if f > 0 else an[2] + 0.03 * k), limb)
        s.box((an[0] - 0.038 * k, oy + 0.012 * k, an[2] - 0.01 * k * f if f > 0 else an[2] - 0.05 * k), (an[0] + 0.038 * k, oy + 0.022 * k, an[2] + 0.05 * k * f if f > 0 else an[2] + 0.01 * k), gold)
    # The kilt: strips of leather, crimson and bronze by turns, hanging from the belt, notched at the hem.
    kc = (X(0.0), Y(0.0), Z(0.0))
    d = np.sqrt((x - X(0)) ** 2 + (z - Z(0)) ** 2)
    ang = np.arctan2(x - X(0), f * (z - Z(0)))
    belt_y, hem_y = Y(0.535), Y(0.405)
    rad = 0.1 * k + 0.06 * k * np.clip((belt_y - y) / (belt_y - hem_y), 0, 1)
    kilt = (d < rad) & (d > rad - max(0.022 * k, vs * 1.2)) & (y >= hem_y) & (y < belt_y)
    strip = np.floor(np.mod(ang, math.tau) / (math.tau / 16.0)).astype(np.int64)
    notch = (np.abs(np.mod(ang, math.tau / 16.0) - math.tau / 32.0) < 0.07) & (y < hem_y + 0.025 * k)
    kilt &= ~notch
    s.put(kilt & (strip % 2 == 0), kilt_a)
    s.put(kilt & (strip % 2 == 1), kilt_b)
    # The belt.
    s.put((d < 0.108 * k) & (d > 0.08 * k) & (y >= belt_y - 0.02 * k) & (y < belt_y + 0.012 * k), gold)
    # The torso: the cuirass, an ellipsoid broader at the chest, its muscles cut in, the gorgon's head on it.
    tc = (X(0.0), Y(0.66), Z(0.0))
    chest = s.sphere_mask(tc, 1.0, (0.17 * k, 0.15 * k, 0.1 * k))
    waist = s.sphere_mask((X(0.0), Y(0.585), Z(0.0)), 1.0, (0.115 * k, 0.1 * k, 0.08 * k))
    torso = chest | waist
    s.put(torso, cuir)
    front = (f * (z - Z(0)) > 0.035 * k)
    for yy in (0.575, 0.615, 0.655):
        s.carve(torso & front & (np.abs(y - Y(yy)) < vs * 0.55) & (np.abs(x - X(0)) < 0.1 * k) & (f * (z - Z(0)) > 0.052 * k))
    s.carve(torso & front & (np.abs(x - X(0)) < vs * 0.55) & (y > Y(0.55)) & (y < Y(0.78)) & (f * (z - Z(0)) > 0.06 * k))
    for sx in (-1, 1):
        s.carve(torso & front & (np.abs(np.sqrt((x - X(sx * 0.07)) ** 2 + (y - Y(0.735)) ** 2) - 0.062 * k) < vs * 0.55) & (y < Y(0.735)) & (f * (z - Z(0)) > 0.06 * k))
    medal = (np.sqrt((x - X(0.0)) ** 2 + (y - Y(0.70)) ** 2) < 0.034 * k) & (f * (z - Z(0)) > 0.062 * k) & (f * (z - Z(0)) < 0.098 * k)
    s.put(medal, gold)
    # The neck and the head.
    s.put(s.cyl_mask((X(0.0), 0, Z(0.0)), 0.036 * k, Y(0.80), Y(0.86)), body)
    hc = (X(0.0), Y(0.905), Z(0.006))
    head = s.sphere_mask(hc, 0.078 * k, (0.92, 1.1, 1.0))
    s.put(head, body)
    helm = s.sphere_mask((hc[0], hc[1] + 0.01 * k, hc[2]), 0.09 * k, (1.0, 1.0, 1.05)) & (y > hc[1] - 0.002 * k)
    face_window = (np.abs(x - hc[0]) < 0.05 * k) & (f * (z - hc[2]) > 0.036 * k) & (y < hc[1] + 0.035 * k)
    s.put(helm & ~face_window, G.plain("bronze", (0.66, 0.46, 0.24), 0.05, 0.1, seed=seed + 8) if not marble else cuir)
    s.put(s.sphere_mask(hc, 0.083 * k, (1.0, 1.1, 1.0)) & (np.abs(x - hc[0]) > 0.062 * k) & (f * (z - hc[2]) > -0.03 * k) & (y < hc[1]) & (y > hc[1] - 0.08 * k), cuir)   # the cheek pieces
    s.put((np.abs(x - hc[0]) < 0.012 * k + vs * 0.4) & (f * (z - hc[2]) > 0.06 * k) & (f * (z - hc[2]) < 0.096 * k) & (y > hc[1] - 0.046 * k) & (y < hc[1] + 0.03 * k), cuir)   # the nose guard
    for sx in (-1, 1):
        s.put((np.abs(x - X(sx * 0.03)) < vs * 0.6) & (np.abs(y - (hc[1] + 0.004 * k)) < vs * 0.6) & (f * (z - hc[2]) > 0.06 * k) & (f * (z - hc[2]) < 0.09 * k) & ~((np.abs(x - hc[0]) < 0.014 * k)), dark)   # the eyes
    # The crest: a fan of crimson horsehair over the helmet from front to back, the plume hanging down behind.
    for t in np.linspace(-0.085, 0.1, 30):
        cy = hc[1] + 0.01 * k + 0.108 * k * math.cos(t * 8.2)
        cz = hc[2] - f * t * k
        s.put(s.sphere_mask((hc[0], cy, cz), 0.024 * k + vs * 0.4), crest)
    s.put(s.seg_mask((hc[0], hc[1] + 0.08 * k, hc[2] - f * 0.09 * k), (hc[0], Y(0.80), Z(-0.13)), 0.018 * k + vs * 0.4), crest)
    # The shoulders (pauldrons), the arms and what they hold.
    for sx in (-1, 1):
        sh = (X(sx * 0.172), Y(0.765), Z(0.0))
        s.put(s.sphere_mask(sh, 0.06 * k, (1.0, 0.8, 1.0)), gold if sx == 1 else cuir)
    # The right arm (+x).
    sh_r = (X(0.172), Y(0.765), Z(0.0))
    if pose == "spear":
        el_r = (X(0.23), Y(0.70), Z(0.02))
        hd_r = (X(0.22), Y(0.775), Z(0.08))
    elif pose == "torch":
        el_r = (X(0.2), Y(0.72), Z(0.06))
        hd_r = (X(0.20), Y(0.84), Z(0.11))
    elif pose == "sword":
        el_r = (X(0.19), Y(0.68), Z(0.03))
        hd_r = (X(0.17), Y(0.60), Z(0.09))
    else:
        el_r = (X(0.17), Y(0.66), Z(0.01))
        hd_r = (X(0.17), Y(0.55), Z(0.02))
    s.put(s.seg_mask(sh_r, el_r, 0.046 * k), limb)
    s.put(s.seg_mask(el_r, hd_r, 0.038 * k), limb)
    s.put(s.seg_mask(el_r, hd_r, 0.04 * k) & (np.sqrt((x - el_r[0]) ** 2 + (y - el_r[1]) ** 2 + (z - el_r[2]) ** 2) > 0.045 * k) & ~s.seg_mask(el_r, hd_r, 0.034 * k), gold)   # the bracer
    s.put(s.sphere_mask(hd_r, 0.037 * k), limb)
    if pose == "spear":
        s.put(s.seg_mask((hd_r[0], oy, hd_r[2]), (hd_r[0], Y(1.28), hd_r[2]), 0.009 * k + vs * 0.5), G.grain("wood", (0.46, 0.30, 0.17), along=1, seed=seed + 9))
        s.put(s.lathe_mask((hd_r[0], 0, hd_r[2]), lambda t: 0.03 * k * np.sin(np.clip(t, 0, 1) * math.pi * 0.85) + 0.004 * k, Y(1.28), Y(1.40)), pack("gold", GOLD) if not marble else pack("bronze", G.BRONZE))
        s.put(s.cyl_mask((hd_r[0], 0, hd_r[2]), 0.016 * k + vs * 0.4, Y(1.265), Y(1.285)), gold)
    elif pose == "torch":
        s.put(s.seg_mask(hd_r, (hd_r[0], hd_r[1] + 0.13 * k, hd_r[2]), 0.012 * k + vs * 0.4), G.grain("wood", (0.4, 0.26, 0.15), along=1, seed=seed + 9))
        s.put(s.sphere_mask((hd_r[0], hd_r[1] + 0.16 * k, hd_r[2]), 0.032 * k, (0.8, 1.6, 0.8)), pack("ember", (1.0, 0.55, 0.12)))
    elif pose == "sword":
        s.put(s.seg_mask(hd_r, (hd_r[0] + 0.01 * k, oy + 0.03 * k, hd_r[2] + f * 0.05 * k), 0.008 * k + vs * 0.5), pack("iron", (0.62, 0.62, 0.66)) if not marble else pack("marble", (0.82, 0.8, 0.74)))
        s.put((np.abs(x - hd_r[0]) < 0.04 * k) & (np.abs(y - (hd_r[1] - 0.012 * k)) < vs * 0.6) & (np.abs(z - hd_r[2]) < vs * 0.8), gold)
    # The left arm (-x) down, the hand on the rim of the round shield stood on the ground by his knee.
    sh_l = (X(-0.172), Y(0.765), Z(0.0))
    el_l = (X(-0.225), Y(0.66), Z(0.03))
    hd_l = (X(-0.225), Y(0.55), Z(0.08))
    s.put(s.seg_mask(sh_l, el_l, 0.046 * k), limb)
    s.put(s.seg_mask(el_l, hd_l, 0.038 * k), limb)
    s.put(s.sphere_mask(hd_l, 0.037 * k), limb)
    sc_c = (X(-0.27), Y(0.25), Z(0.105))
    r_sh = 0.2 * k
    disc = s.cyl_mask(sc_c, r_sh, sc_c[2] - 0.018 * k, sc_c[2] + 0.018 * k, axis=2)
    rr = np.sqrt((x - sc_c[0]) ** 2 + (y - sc_c[1]) ** 2)
    s.put(disc, shield_a)
    s.put(disc & (rr > r_sh * 0.82), shield_b)
    s.put(disc & (rr > r_sh * 0.55) & (rr < r_sh * 0.62), shield_b)
    s.put(disc & (rr < r_sh * 0.12), shield_b)
    s.put(disc & (rr > r_sh * 0.66) & (rr < r_sh * 0.8) & (np.mod(np.floor(np.arctan2(y - sc_c[1], x - sc_c[0]) / (math.tau / 24.0)), 2) == 0), G.plain("cloth", CRIMSON, 0.04, 0.05, seed=seed + 10) if not marble else shield_a)
    # The cloak: a long cloth hung from the shoulders behind him, in folds.
    cx0, cx1 = X(-0.16), X(0.16)
    fold = 0.016 * k * np.sin((x - X(0)) / (0.03 * k + 1e-6)) + 0.01 * k * np.sin((x - X(0)) / (0.07 * k + 1e-6) + 1.3)
    cz = Z(-0.085) + f * fold
    top = Y(0.78)
    bot = Y(0.12) + 0.012 * k * np.sin((x - X(0)) / (0.05 * k + 1e-6))
    cloak = (x > cx0) & (x < cx1) & (np.abs(z - cz) < max(0.012 * k, vs * 0.9)) & (y > bot) & (y < top - np.abs(x - X(0)) * 0.55)
    s.put(cloak, cloth)
    s.put(cloak & (y < bot + max(0.012 * k, vs)), gold)
    if not marble:
        # Weather: bird-lime on the head and the shoulders, soot at the hem of the cloak.
        lime = (hash3(np.floor(x / vs).astype(np.int64), np.floor(y / vs).astype(np.int64), np.floor(z / vs).astype(np.int64), seed + 11) < 0.33) & (((y > hc[1] + 0.04 * k) & (np.sqrt((x - hc[0]) ** 2 + (z - hc[2]) ** 2) < 0.06 * k)) | ((y > Y(0.77)) & (np.abs(np.abs(x - X(0)) - 0.152 * k) < 0.045 * k) & (np.abs(z - Z(0)) < 0.05 * k)))
        s.recolor(lime & (s.c != 0), pack("plaster", (0.88, 0.86, 0.8)))


def plinth(s, hx, hz, h, seed, steps=1, frieze=True):
    """A stepped marble plinth (half sizes hx, hz; height h) with a gilt band and a frieze of round shields on its faces."""
    x, y, z = s.grids()
    mb = G.ashlar("marble", (0.86, 0.83, 0.77), 0.8, 0.3, 0.05, seed=seed, mortar=0.88, radial=False, vs=s.vs, dirt=0.4, streak=0.35, damp=0.3)
    base_h = h * 0.28
    s.put((np.abs(x) < hx) & (np.abs(z) < hz) & (y < base_h), mb)
    s.put((np.abs(x) < hx - 0.35) & (np.abs(z) < hz - 0.35) & (y >= base_h) & (y < h), mb)
    s.put((np.abs(x) < hx - 0.2) & (np.abs(z) < hz - 0.2) & (y >= h - 0.14) & (y < h), pack("marble", (0.92, 0.89, 0.83)))
    s.put((np.abs(x) < hx - 0.3) & (np.abs(z) < hz - 0.3) & (y >= base_h + 0.1) & (y < base_h + 0.2), pack("gold", GOLD))
    if frieze:
        for sgn in (-1, 1):
            n = int((2 * (hx - 0.9)) // 0.9)
            for i in range(n):
                cx = -(hx - 0.9) + (i + 0.5) * (2 * (hx - 0.9)) / n
                for faces in ((cx, sgn * (hz - 0.35)),):
                    d = np.sqrt((x - faces[0]) ** 2 + (y - (base_h + h * 0.38)) ** 2)
                    m = (d < 0.26) & (np.abs(z - faces[1]) < 0.06)
                    s.put(m, pack("gold", GOLD))
                    s.put(m & (d < 0.2), pack("plaster", CRIMSON))
                    s.put(m & (d < 0.07), pack("gold", GOLD))


def colossus(s):
    """A colossal Mars of bronze, 8.8 m on a plinth 1.6 high: the gilt greaves and cuirass, the helmet with its crimson crest, the spear in his right hand
    reaching 14 m, the round shield at his knee, the cloak behind him."""
    plinth(s, 2.9, 2.4, 1.6, 700)
    figure(s, 0.0, 1.6, 0.0, 8.8, pose="spear", seed=21)


def statue_marble(s):
    plinth(s, 0.62, 0.62, 0.55, 710, frieze=False)
    figure(s, 0.0, 0.55, 0.0, 2.5, pose="sword", seed=3, marble=True)



# ====================================================================== main

FLOORS = {
    "temple_floor": ((-15.5, -0.3, -11.5), (15.5, 0.0, 11.5), temple_floor, 0.1),
}

BIG = {"temple_front2", "stoa", "tower", "obelisk", "colossus", "temple_floor", "circus_floor", "circus_carceres", "circus_east", "circus_stand_red", "circus_stand_white",
       "circus_stand_blue", "circus_stand_green", "palace", "aqueduct", "sol_colossus", "insula_a", "insula_b", "insula_c", "spina2"}

# name: (lo, hi, builder, voxel size, cull_floor)
MODELS = {
    "colossus": ((-4.5, 0.0, -3.0), (4.5, 14.4, 3.0), colossus, 0.1, 0.001),
    "statue_marble": ((-1.1, 0.0, -0.9), (1.1, 3.3, 0.9), statue_marble, 0.05, 0.001),
}


def build_floor(name, lo, hi, fn, vs):
    s = V.Sculpt(vs, lo, hi)
    fn(s)
    export(name, s, cull_floor=0.001)


# ====================================================================== breaking: the same model, made in pieces beforehand

FRESH_MATS = (1, 2, 8, 9, 10, 11)   # stone, wood, plaster, marble, terracotta, straw: what is bare inside is a lighter, cleaner colour than the weathered skin


def fracture(sc, k, seed, warp=0.06, min_frac=0.3):
    """The solid cells of a Sculpt broken into about `k` irregular pieces (labels 1..n, 0 where there is no cell): the nearest of k scattered seeds
    after the space is bent a little by noise (so the breaks are ragged, not planes), each piece one lump (a seed's cells that fall apart are two pieces), and a
    piece much smaller than the rest (a sliver) joined to the neighbour it shares most faces with."""
    from scipy import ndimage as ndi
    from scipy.spatial import cKDTree
    solid = sc.c != 0
    idx = np.argwhere(solid)
    n = len(idx)
    lab = np.zeros(sc.c.shape, np.int32)
    if n == 0:
        return lab, 0
    P = sc.lo + (idx + 0.5) * sc.vs
    rng = np.random.default_rng(seed)
    k = int(max(1, min(k, n // 6)))
    seeds = [P[rng.integers(0, n)]]
    for _ in range(k - 1):
        cand = P[rng.integers(0, n, 14)]
        d = np.min(np.linalg.norm(cand[:, None, :] - np.array(seeds)[None], axis=2), axis=1)
        seeds.append(cand[int(np.argmax(d))])
    bend = np.stack([vnoise(P[:, 0], P[:, 1], P[:, 2], 0.5, seed * 7 + i) for i in range(3)], 1) - 0.5
    cid = cKDTree(np.array(seeds)).query(P + bend * 2.0 * warp)[1]
    tmp = np.zeros(sc.c.shape, np.int32)
    tmp[tuple(idx.T)] = cid + 1
    nxt = 1
    for c in range(1, k + 1):
        m = tmp == c
        if not m.any():
            continue
        comp, cnt = ndi.label(m)
        for j in range(1, cnt + 1):
            lab[comp == j] = nxt
            nxt += 1
    # Slivers join a neighbour; a speck with no neighbour at all (a crumb on a table) goes with the nearest piece.
    skip = set()
    while True:
        cnt = np.bincount(lab.ravel(), minlength=nxt + 1).astype(np.int64)
        live = [i for i in range(1, len(cnt)) if cnt[i] > 0]
        floor_n = max(6, int(min_frac * np.mean([cnt[i] for i in live if i not in skip])))
        small = [i for i in live if cnt[i] < floor_n and i not in skip]
        if not small:
            break
        i = min(small, key=lambda j: cnt[j])
        m = lab == i
        ring = ndi.binary_dilation(m) & ~m
        nb = lab[ring]
        nb = nb[nb > 0]
        if len(nb) == 0:
            skip.add(i)
            continue
        lab[m] = np.bincount(nb).argmax()
    big = [i for i in np.unique(lab) if i > 0 and i not in skip]
    for i in skip:
        m = lab == i
        if not m.any() or not big:
            continue
        rest = np.argwhere((lab > 0) & ~np.isin(lab, list(skip)))
        here = np.argwhere(m).mean(axis=0)
        j = rest[int(np.argmin(np.linalg.norm(rest - here, axis=1)))]
        lab[m] = lab[tuple(j)]
    ids = [i for i in np.unique(lab) if i > 0]
    remap = np.zeros(lab.max() + 2, np.int32)
    for j, i in enumerate(ids):
        remap[i] = j + 1
    return remap[lab], len(ids)


def _fresh(sc, lab, fresh, amount, seed):
    """The cells that are inside the model (all six neighbours solid): where a break will show them, a lighter, cleaner colour with a little grain."""
    from scipy import ndimage as ndi
    solid = sc.c != 0
    inner = ndi.binary_erosion(solid)
    c = sc.c.copy()
    sel = inner & np.isin(c >> 24, FRESH_MATS)
    ix = np.nonzero(sel)
    v = c[ix]
    mid = (v >> 24).astype(np.uint32)
    rgb = np.stack([(v >> 16) & 255, (v >> 8) & 255, v & 255], -1).astype(np.float32) / 255.0
    g = (hash3(ix[0], ix[1], ix[2], seed) - 0.5) * 0.14
    rgb = (rgb * (1.0 - amount) + np.array(fresh, np.float32) * amount) * (1.0 + g)[:, None]
    b = np.round(np.clip(rgb, 0.0, 1.0) * 255).astype(np.uint32)
    c[ix] = (mid << 24) | (b[:, 0] << 16) | (b[:, 1] << 8) | b[:, 2]
    return c


def export_chunks(name, sc, k=12, seed=1, fresh=(0.9, 0.87, 0.8), amount=0.5, warp=0.06):
    """art/voxel/<name>.glb: the model in pieces, one node per piece in the model's own frame (so that the pieces laid together are the model). The node's name
    carries what the game needs (scripts/game/breakable.gd): `c07_l42_g1_n3-5-9` is piece 7, 42 litres of material, touching the ground (g1), next to pieces 3, 5 and 9."""
    lab, n = fracture(sc, k, seed, warp)
    colored = _fresh(sc, lab, fresh, amount, seed + 91)
    # Who touches whom (by a shared face), and who stands on the ground.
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
        node = "c%02d_l%d_g%d_n%s" % (i - 1, litres, grounded, nb)
        meshes[node] = {mat: arr for (g, mat), arr in prims.items()}
        tris += sum(len(a[3]) // 3 for a in meshes[node].values())
    V.write_glb(os.path.join(OUT, name + ".glb"), meshes, sc.vs)
    print("%s.glb: %d pieces, %d triangles" % (name, n, tris))
    return n


# What breaks (scripts/game/breakable.gd), and into how many pieces: model -> export_chunks' arguments. The piece models are named <model>_chunks.
CHUNKS = {
    "offering_table": dict(k=16, seed=3, fresh=(0.95, 0.92, 0.85)),
    "fallen_column": dict(k=18, seed=5, fresh=(0.93, 0.9, 0.82)),
    "stele": dict(k=11, seed=7, fresh=(0.9, 0.88, 0.82)),
    "statue_marble": dict(k=28, seed=9, fresh=(0.96, 0.94, 0.9)),
    "amphora_stack": dict(k=22, seed=11, fresh=(0.86, 0.5, 0.34), amount=0.45),
    "water_trough": dict(k=14, seed=13, fresh=(0.78, 0.58, 0.34)),
    "hay_bale": dict(k=16, seed=15, fresh=(0.95, 0.82, 0.4), amount=0.35),
    "chariot_wreck": dict(k=20, seed=17, fresh=(0.78, 0.56, 0.32)),
    "low_wall": dict(k=16, seed=19, fresh=(0.9, 0.84, 0.72)),
    "column_broken": dict(k=14, seed=21, fresh=(0.93, 0.9, 0.82)),
}


def main():
    os.makedirs(OUT, exist_ok=True)
    only = set(sys.argv[1:])
    for name, spec in FLOORS.items():
        if not only or name in only:
            build_floor(name, *spec)
    models = dict(MODELS)
    for modname in ("gen_temple_art", "gen_circus_art"):
        try:
            mod = __import__(modname)
        except ImportError as e:
            if modname not in str(e):
                raise
            continue
        models.update(mod.MODELS)
    for name, (lo, hi, fn, vs, cf) in models.items():
        want = not only or name in only
        pieces = name in CHUNKS and (not only or name + "_chunks" in only)
        if want or pieces:
            sc = V.Sculpt(vs, lo, hi)
            G.PER_VOX[0] = name not in BIG   # (the big ones keep their colour per block: the shader's grain is enough there, and the quads merge)
            fn(sc)
            if want:
                export(name, sc, cull_floor=cf)
            if pieces:
                export_chunks(name + "_chunks", sc, **CHUNKS[name])
    # The older models of the arena's own kit that the maps use too.
    for name in CHUNKS:
        if name in G.PROPS and (not only or name in only or name + "_chunks" in only):
            spec = G.PROPS[name]
            lo, hi, fn = spec[0], spec[1], spec[2]
            vs = spec[3] if len(spec) > 3 else 0.05
            sc = V.Sculpt(vs, lo, hi)
            G.PER_VOX[0] = True
            fn(sc)
            export_chunks(name + "_chunks", sc, **CHUNKS[name])


if __name__ == "__main__":
    main()
