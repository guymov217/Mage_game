"""Slices a map's approved art into masonry (docs/tech/destruction.md section 5.2, way 2: "sliced from an existing sculpt";
sections 18-19 for the courtyard and the library). The art director's models stay the art: the tool runs each model's own
sculpt function, cuts its voxels into blocks along a CUT PLAN (courses, staggered joints, tiles along the floor's own
slab joints, sectors for round things, every material its own block: a door, a pane, an iron gate, a patch of ivy), and
writes one structure asset per map that scripts/destruction/masonry.gd places as sleeping Breakables in the map's
Structure (everything in a map breaks).

    python3 tools/slice_map_art.py court      # art/voxel/ac_court_*: the Duel Courtyard (walls, floor, fountain, founders)
    python3 tools/slice_map_art.py library    # art/voxel/lib_hall_*: the Great Library (walls, arcades, vault, floor...)

What it writes (art/voxel/), per element e (one placed model) of the map's asset <A>:
    <A>_e<NN>_blocks.glb   one node per block, "b0042": its whole mesh, in the block's frame (origin: its middle)
    <A>_e<NN>_chunks.glb   its pieces made beforehand, "b0042_c03_l31_g1_n1-2" (scripts/game/breakable.gd's grammar)
    <A>_e<NN>_cells.glb    the intact blocks merged per DRAW CELL ("cell0007", map frame): what is drawn while they sleep
    <A>_blocks.json        the asset (Masonry.place): blocks (model "<A>_e<NN>:b0042"), what each rests on and hangs from,
                           the cells, the elements
    <A>_hulls.json         per block model the convex hull of its whole mesh and of each piece (no hulling at load)
Support links are found from the voxels in one map grid (section 6.2): a block rests on the blocks under it (at least
masonry.rest_min_frac of its footprint); a block held from the side only (an overhang, ivy) hangs from the neighbour it
touches most; the lowest course and the floor's tiles stand on the bedrock. A full flood must hold every block.

Deterministic (every draw of chance is seeded). Built on Wrecksmith's sculpting kit (tools/voxlib.py, gen_voxel_art.py,
gen_map_art.py) and the map art tools (gen_env_art.py, gen_ordan_art.py, gen_library_art.py). Needs numpy, numba, scipy.
"""
import json
import math
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(__file__))
import voxlib as V  # noqa: E402
from voxlib import hash3  # noqa: E402
import gen_voxel_art as G  # noqa: E402
import gen_map_art as M  # noqa: E402
import gen_env_art as ENV  # noqa: E402  (registers the environment's materials: slate, brass, glass...)
import gen_ordan_art as ORD  # noqa: E402
import gen_library_art as LIB  # noqa: E402

OUT = G.OUT
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
TUNING = json.load(open(os.path.join(ROOT, "data", "tuning.json")))
REST_FRAC = TUNING["masonry.rest_min_frac"]["value"]

# A voxel's material -> the block's Breakable kind (scripts/game/breakable.gd KINDS). Each kind is its own block.
KIND_OF = {"stone": "stone", "terracotta": "clay", "gold": "bronze", "marble": "marble", "slate": "slate", "wood": "wood",
           "iron": "iron", "rust": "iron", "bronze": "bronze", "brass": "bronze", "glass": "glass", "glassdark": "glass",
           "lamp": "glass", "plaster": "plaster", "warmlit": "plaster", "cloth": "straw", "straw": "straw", "leaf": "straw",
           "ice": "ice", "ember": "stone", "glow": "stone", "puddle": "stone"}
KINDS = sorted(set(KIND_OF.values()))
FRESH = {"stone": (0.62, 0.58, 0.50), "marble": (0.92, 0.91, 0.88), "slate": (0.36, 0.37, 0.41), "wood": (0.62, 0.46, 0.30),
         "plaster": (0.86, 0.83, 0.78), "clay": (0.72, 0.45, 0.30), "iron": (0.30, 0.30, 0.32), "bronze": (0.55, 0.42, 0.24),
         "glass": (0.80, 0.70, 0.50), "straw": (0.40, 0.42, 0.28), "ice": (0.86, 0.95, 1.0)}
FAMILY_OF = {"stone": "ashlar", "marble": "ashlar", "slate": "tile", "wood": "board_panel", "iron": "grate", "bronze": "grate",
             "glass": "pane", "plaster": "ashlar", "straw": "rider", "clay": "ashlar", "ice": "ashlar"}
GV = 0.1                     # the map grid (m): ownership between elements, support links
CHUNK_VS = 0.1              # the pieces are made at this voxel size (rubble reads chunky; a quarter of the faces)
MIN_LITRES = 1.5             # a smaller lump joins the block it touches most


# ================================================================================================ cut plans
# A cut plan gives every solid voxel of a model a cell key (int64) in the model's frame (x along the element, z its depth,
# y up; world y = model y + the element's height). Cells are then split by material and into connected lumps.

def _key(*parts):
    k = np.zeros_like(parts[0], np.int64)
    for p in parts:
        k = k * 4096 + (np.asarray(p, np.int64) + 2048)
    return k


def _joints(u0, u1, lens, rng, offset):
    """Joint positions along [u0, u1]: lengths drawn from `lens`, the first one shifted by `offset` (running bond)."""
    out = []
    u = u0 + offset
    while u < u1 - 0.2:
        out.append(u)
        u += float(rng.choice(lens))
    return np.array(out[1:] if out and out[0] <= u0 + 1e-6 else out, np.float64)


def cut_courses(course=0.5, high_y=4.5, high_course=1.0, lens=(0.5, 0.75, 1.0), high_lens=(1.0, 1.5), depth=(), along=0,
                seed=1, span=(-30.0, 30.0)):
    """Ashlar courses: horizontal joints every `course` m up to `high_y`, then every `high_course`; vertical joints
    staggered course by course along `along` (0: x, 2: z); `depth` cuts across the thickness (z, or x when along z)."""
    def f(X, Y, Z, yw):
        y = Y + yw
        lo = np.floor(np.minimum(y, high_y) / course)
        hi = np.where(y > high_y, np.floor((y - high_y) / high_course) + 1, 0)
        row = (lo + hi).astype(np.int64)
        U = X if along == 0 else Z
        D = Z if along == 0 else X
        col = np.zeros(U.shape, np.int64)
        for r in np.unique(row):
            rng = np.random.default_rng(seed * 1000 + int(r) + 7)
            high = r * course >= high_y - 1e-6
            j = _joints(span[0], span[1], high_lens if high else lens, rng, float(rng.uniform(0.0, 0.5)))
            m = row == r
            col[m] = np.searchsorted(j, U[m])
        dep = np.searchsorted(np.array(sorted(depth), np.float64), D) if len(depth) else np.zeros(U.shape, np.int64)
        return _key(row, col, dep)
    return f


def cut_grid(sx, sy, sz, ox=0.0, oy=0.0, oz=0.0):
    def f(X, Y, Z, yw):
        return _key(np.floor((X - ox) / sx), np.floor((Y + yw - oy) / sy), np.floor((Z - oz) / sz))
    return f


def cut_polar(n, y_cuts, r_cuts=(), turn=0.0):
    """Sectors about the model's axis (n of them), courses at `y_cuts`, rings at `r_cuts` (a fountain, a newel stair)."""
    def f(X, Y, Z, yw):
        th = np.mod(np.arctan2(Z, X) + turn, 2 * math.pi)
        seg = np.floor(th / (2 * math.pi) * n)
        ring = np.searchsorted(np.array(r_cuts, np.float64), np.sqrt(X * X + Z * Z)) if len(r_cuts) else np.zeros(X.shape)
        return _key(seg, np.searchsorted(np.array(y_cuts, np.float64), Y), ring)
    return f


def cut_levels(y_cuts):
    def f(X, Y, Z, yw):
        return _key(np.searchsorted(np.array(y_cuts, np.float64), Y), np.zeros(X.shape), np.zeros(X.shape))
    return f


def cut_court_floor():
    """The courtyard floor's own joints (tools/gen_env_art.py env_floor): the duel field's 1.5 x 1.0 slabs in offset
    courses, the processional strip's 1.2 m slates, the apron's radial stones (16 and 24 a ring), 1.0 m flags elsewhere."""
    def f(X, Y, Z, yw):
        AX, AZ = np.abs(X), np.abs(Z)
        field = (AX < 7.5) & (AZ < 4.5)
        row = np.floor(Z + 4.5)
        off = np.mod(row, 2) * 0.75
        col = np.floor((X + 7.5 - off) / 1.5)
        # (A slab the strip runs into is cut at the strip's ends too: its parts are rectangles, whose boxes never overlap
        # the strip's slates; the joint lies under the strip's end.)
        k = _key(np.full(X.shape, 1), row, col, np.digitize(AX, [2.6, 5.35]) * np.sign(X))
        strip = (AZ < 0.2) & (AX > 2.6) & (AX < 5.35)
        k = np.where(strip, _key(np.full(X.shape, 2), np.sign(X), np.floor((AX - 2.6) / 1.2)), k)
        R = np.sqrt(X * X + Z * Z)
        th = np.arctan2(Z, X)
        ring = np.where(R < 2.0, 0, 1)
        nseg = np.where(ring == 0, 16, 24)
        seg = np.floor(np.mod(th + math.pi / 16, 2 * math.pi) / (2 * math.pi) * nseg)
        apron = (R >= 1.38) & (R < 2.6)
        k = np.where(apron, _key(np.full(X.shape, 3), ring, seg), k)
        inner = R < 1.38
        k = np.where(inner, _key(np.full(X.shape, 4), np.floor(X / 0.7), np.floor(Z / 0.7)), k)
        outside = ~field & ~apron & ~inner & ~strip
        k = np.where(outside, _key(np.full(X.shape, 5), np.floor(X), np.floor(Z + np.mod(np.floor(X), 2) * 0.5)), k)
        return k
    return f


# ================================================================================================ the maps

def _court():
    sx, sz = 10.0, 8.0
    walls = []
    for nm, pos, yaw, model in (("north", (0, 0, -sz), 0.0, "env_wall_side"), ("south", (0, 0, sz), math.pi, "env_wall_side"),
                                ("east", (sx, 0, 0), -math.pi / 2, "env_wall_end"), ("west", (-sx, 0, 0), math.pi / 2, "env_wall_end")):
        walls.append(dict(tag=nm + "_wall", src=(ENV, model), pos=pos, yaw=yaw, cut=cut_courses(depth=(-0.62,), seed=len(walls) + 1),
                          cell=(2.0, 2.0)))
        walls.append(dict(tag=nm + "_wall_top", src=(ENV, model + "_top"), pos=pos, yaw=yaw,
                          cut=cut_courses(course=0.5, lens=(1.0, 1.5), seed=len(walls) + 11), cell=(4.0, 4.0)))
    el = [dict(tag="floor", src=(ENV, "env_floor"), pos=(0, 0, 0), yaw=0.0, cut=cut_court_floor(), cell=(4.0, 4.0), floor=True)]
    el += walls
    el.append(dict(tag="fountain", src=(ORD, "ac_fountain"), pos=(0, 0, 0), yaw=0.0, cut=cut_polar(8, (0.35, 0.75, 1.2), (0.55,), math.pi / 8),
                   cell=(4.0, 4.0)))
    for nm, pos, yaw in (("founder_carto", (5.0, 0, -7.68), 0.0), ("founder_scribe", (-5.0, 0, 7.68), math.pi)):
        el.append(dict(tag=nm, src=(ENV, "env_statue_" + nm.split("_")[1]), pos=pos, yaw=yaw, cut=cut_levels((0.22, 0.55, 1.25, 1.85)),
                       cell=(4.0, 4.0)))
    return dict(name="ac_court", grid_lo=(-11.5, -0.2, -10.5), grid_hi=(11.5, 5.0, 10.5), bedrock_y=-0.1, elements=el,
                ward=dict(x0=-11.0, x1=11.0, z0=-10.2, z1=10.2, lid=TUNING["ward.lid_m"]["value"]))


def _library():
    HX, HZ = LIB.HX, LIB.HZ
    el = [dict(tag="floor", src=(LIB, "lib_floor"), pos=(0, 0, 0), yaw=0.0, cut=cut_grid(1.2, 1.0, 1.2, ox=0.0, oz=0.0), cell=(4.0, 4.0), floor=True)]
    for nm, yaw in (("north", 0.0), ("south", math.pi)):
        el.append(dict(tag=nm + "_wall", src=(LIB, "lib_wall_side"), pos=(0, 0, 0), yaw=yaw,
                       cut=cut_courses(lens=(1.0, 1.25, 1.5), high_course=1.5, high_lens=(2.0, 2.5, 3.0), seed=21 + int(yaw)), cell=(3.0, 3.0)))
    for nm, yaw in (("east", 0.0), ("west", math.pi)):
        el.append(dict(tag=nm + "_wall", src=(LIB, "lib_wall_end"), pos=(0, 0, 0), yaw=yaw,
                       cut=cut_courses(lens=(1.0, 1.25, 1.5), high_course=1.5, high_lens=(2.0, 2.5, 3.0), along=2, seed=31 + int(yaw)), cell=(3.0, 3.0)))
    for nm, yaw in (("north", 0.0), ("south", math.pi)):
        el.append(dict(tag=nm + "_arcade", src=(LIB, "lib_arcade"), pos=(0, 0, 0), yaw=yaw,
                       cut=cut_courses(lens=(1.0, 1.4), high_course=1.5, high_lens=(2.0, 2.5), depth=(-LIB.ARC_Z - 0.3, -LIB.ARC_Z + 0.3), seed=41 + int(yaw)),
                       cell=(3.0, 3.0)))
        el.append(dict(tag=nm + "_vault", src=(LIB, "lib_vault"), pos=(0, 0, 0), yaw=yaw, cut=cut_grid(3.0, 2.0, 3.0, oy=0.0), cell=(4.0, 4.0)))
    el.append(dict(tag="cistern", src=(LIB, "lib_cistern"), pos=(0, 0, 0), yaw=0.0, cut=cut_polar(8, (0.25,), (), math.pi / 8), cell=(4.0, 4.0)))
    for i, p in enumerate(((10.05, 0, -7.95), (-10.05, 0, 7.95), (-10.05, 0, -7.95), (10.05, 0, 7.95))):
        el.append(dict(tag="spiral_%d" % i, src=(LIB, "lib_spiral"), pos=p, yaw=math.atan2(-p[0], -p[2]),
                       cut=cut_polar(4, (0.9, 1.8, 2.7, 3.6), (0.2,)), cell=(4.0, 4.0)))
    return dict(name="lib_hall", grid_lo=(-HX - 1.5, -0.2, -HZ - 1.5), grid_hi=(HX + 1.5, 13.5, HZ + 1.5), bedrock_y=-0.05, elements=el,
                ward=dict(x0=-HX - 1.6, x1=HX + 1.6, z0=-HZ - 1.6, z1=HZ + 1.6, lid=13.5), chunk_vs=0.2, min_litres=8.0)


MAPS = {"court": _court, "library": _library}


# ================================================================================================ the slicing

def sculpt(src):
    mod, name = src
    lo, hi, fn, vs = mod.MODELS[name]
    sc = V.Sculpt(vs, lo, hi)
    G.PER_VOX[0] = mod is not ENV
    fn(sc)
    if mod is LIB:
        LIB.quantize(sc)
    return sc


def rot(yaw):
    c, s = math.cos(yaw), math.sin(yaw)
    return c, s


def to_world(el, x, y, z):
    c, s = rot(el["yaw"])
    p = el["pos"]
    return x * c + z * s + p[0], y + p[1], -x * s + z * c + p[2]


def _tile_box(el, wx, wy, wz, corners, ylo, yhi, sub=None):
    """A flagstone's collider: its box (the floor stays one flat, gapless plane a wizard stands on, as cheap as boxes;
    the hull of the sculpt's relief would catch feet on the joints). Floors are never turned (yaw 0). A tile whose
    footprint does not fill its box (the apron's ring stones) is a flat-topped prism over its footprint's hull instead:
    two tiles' colliders never lie over the same spot (a foot on both stood on whichever the solver met first)."""
    assert abs(el["yaw"]) < 1e-6
    x0, x1 = float(corners[:, 0].min()), float(corners[:, 0].max())
    z0, z1 = float(corners[:, 2].min()), float(corners[:, 2].max())
    if sub is not None:
        foot = (sub.c != 0).any(axis=1)
        if foot.mean() < 0.97:
            from scipy.spatial import ConvexHull
            ix, iz = np.nonzero(foot)
            vs = sub.vs
            # The footprint's cells, shrunk by a hair (a shared edge is a seam, not an overlap).
            e = 0.002
            px = np.concatenate([ix * vs + e, ix * vs + vs - e, ix * vs + e, ix * vs + vs - e]) + sub.lo[0] + el["pos"][0] - float(wx)
            pz = np.concatenate([iz * vs + e, iz * vs + e, iz * vs + vs - e, iz * vs + vs - e]) + sub.lo[2] + el["pos"][2] - float(wz)
            pts2 = np.unique(np.round(np.stack([px, pz], 1), 4), axis=0)
            h = ConvexHull(pts2)
            ring = pts2[h.vertices]
            y0, y1 = float(ylo) - float(wy), float(yhi) - float(wy)
            pts = []
            for (qx, qz) in ring:
                pts += [round(float(qx), 4), round(y0, 4), round(float(qz), 4), round(float(qx), 4), round(y1, 4), round(float(qz), 4)]
            return {"type": "prism", "points": pts}
    return {"type": "box", "size": [round(x1 - x0, 4), round(float(yhi - ylo), 4), round(z1 - z0, 4)],
            "at": [round((x0 + x1) * 0.5 - float(wx), 4), round(float(ylo + yhi) * 0.5 - float(wy), 4), round((z0 + z1) * 0.5 - float(wz), 4)]}


def label(el, sc, min_litres=MIN_LITRES):
    """Blocks of one element: (lab int32 grid, 1..n; 0 empty), n, and each block's kind."""
    from scipy import ndimage as ndi
    solid = sc.c != 0
    idx = np.nonzero(solid)
    x = sc.lo[0] + (idx[0] + 0.5) * sc.vs
    y = sc.lo[1] + (idx[1] + 0.5) * sc.vs
    z = sc.lo[2] + (idx[2] + 0.5) * sc.vs
    key = el["cut"](x, y, z, el["pos"][1])
    mats = (sc.c[idx] >> 24).astype(np.int64)
    kind_i = np.array([KINDS.index(KIND_OF.get(V.MATS.get(int(m), "stone"), "stone")) for m in range(64)], np.int64)[mats]
    # (A floor's tile is one block whatever its materials: an inlay or a worn top of another stone split off as a block of
    # its own gave two colliders on one spot, a thin one over the slab's box, and a foot on them stood on whichever the
    # solver met first. The tile's kind is its voxels' most common.)
    key = key * 16 + (0 if el.get("floor") else kind_i)
    uk, inv = np.unique(key, return_inverse=True)
    cellg = np.zeros(sc.c.shape, np.int32)
    cellg[idx] = inv + 1
    lab = np.zeros(sc.c.shape, np.int32)
    n = 0
    # Each cut cell of one kind, split into its connected lumps (a block never straddles a window).
    objs = ndi.find_objects(cellg)
    for ci, sl in enumerate(objs):
        if sl is None:
            continue
        m = cellg[sl] == ci + 1
        comp, cnt = ndi.label(m)
        sub = lab[sl]
        for j in range(1, cnt + 1):
            n += 1
            sub[comp == j] = n
    # Small lumps join the neighbour they touch most (of any kind); a lump touching nothing stays (it is reported).
    vol = sc.vs ** 3 * 1000.0
    cnt = np.bincount(lab.ravel(), minlength=n + 1)
    small = [i for i in range(1, n + 1) if 0 < cnt[i] * vol < min_litres]
    small.sort(key=lambda i: cnt[i])
    objs = ndi.find_objects(lab)
    for i in small:
        sl = objs[i - 1]
        if sl is None:
            continue
        sl2 = tuple(slice(max(0, s.start - 1), s.stop + 1) for s in sl)
        sub = lab[sl2]
        m = sub == i
        if not m.any():
            continue
        ring = ndi.binary_dilation(m) & ~m
        nb = sub[ring]
        nb = nb[(nb > 0) & (nb != i)]
        if len(nb):
            sub[m] = np.bincount(nb).argmax()
    ids = np.unique(lab)
    ids = ids[ids > 0]
    remap = np.zeros(n + 2, np.int32)
    remap[ids] = np.arange(1, len(ids) + 1, dtype=np.int32)
    lab = remap[lab]
    n = len(ids)
    # Each block's kind: its voxels' most common.
    kinds = []
    mats_all = (sc.c >> 24).astype(np.int64)
    flat_lab = lab.ravel()
    flat_kind = kind_i_full = np.array([KINDS.index(KIND_OF.get(V.MATS.get(int(m), "stone"), "stone")) for m in range(64)], np.int64)[mats_all.ravel()]
    sel = flat_lab > 0
    hist = np.zeros((n + 1, len(KINDS)), np.int64)
    np.add.at(hist, (flat_lab[sel], flat_kind[sel]), 1)
    for i in range(1, n + 1):
        kinds.append(KINDS[int(hist[i].argmax())])
    del kind_i_full
    return lab, n, kinds


def main(which):
    spec = MAPS[which]()
    A = spec["name"]
    glo = np.array(spec["grid_lo"], np.float64)
    ghi = np.array(spec["grid_hi"], np.float64)
    gshape = tuple(np.ceil((ghi - glo) / GV).astype(int))
    grid = np.zeros(gshape, np.int32)                  # global block id + 1
    blocks = []                                        # per block: dict
    elements = {}
    parts = []                                         # (el, sc, lab, base)
    for ei, el in enumerate(spec["elements"]):
        sc = sculpt(el["src"])
        lab, n, kinds = label(el, sc, spec.get("min_litres", MIN_LITRES))
        base = len(blocks)
        # Into the map grid (an earlier element owns a cell: this one's voxels there are dropped).
        idx = np.nonzero(lab)
        x = sc.lo[0] + (idx[0] + 0.5) * sc.vs
        y = sc.lo[1] + (idx[1] + 0.5) * sc.vs
        z = sc.lo[2] + (idx[2] + 0.5) * sc.vs
        wx, wy, wz = to_world(el, x, y, z)
        gi = np.floor((np.stack([wx, wy, wz], 1) - glo) / GV).astype(np.int64)
        inside = np.all((gi >= 0) & (gi < np.array(gshape)), axis=1)
        owner = np.zeros(len(x), np.int32)
        owner[inside] = grid[tuple(gi[inside].T)]
        gid = lab[idx] + base
        clash = inside & (owner != 0) & (owner != gid + 0) & (owner != gid)
        drop = clash & (owner <= base)        # owned by an earlier element
        if drop.any():
            lab[tuple(np.array(idx)[:, drop])] = 0
            sc.c[tuple(np.array(idx)[:, drop])] = 0
        keep = inside & ~drop
        g2 = gi[keep]
        cur = grid[tuple(g2.T)]
        free = cur == 0
        grid[tuple(g2[free].T)] = gid[keep][free]
        cnt = np.bincount(lab.ravel(), minlength=n + 1)
        for i in range(1, n + 1):
            blocks.append({"el": ei, "local": i, "kind": kinds[i - 1], "vox": int(cnt[i])})
        elements[el["tag"]] = list(range(base, base + n))
        parts.append((el, sc, lab, base, n))
        print("%s: %d blocks (%d voxels dropped where an earlier element stands)" % (el["tag"], n, int(drop.sum())))
    N = len(blocks)
    # ---- what rests on what (the cell above another block's cell), side contacts, the grounded
    A_ = grid[:, 1:, :].astype(np.int64)
    B_ = grid[:, :-1, :].astype(np.int64)
    m = (A_ > 0) & (B_ > 0) & (A_ != B_)
    pairs, pc = np.unique((A_[m] - 1) * 65536 + (B_[m] - 1), return_counts=True)
    occ = grid > 0
    cols = np.zeros(N + 1, np.int64)
    colid = np.where(occ.any(axis=1), 0, 0)
    for gidv in range(1, N + 1):
        pass
    # footprint columns per block: unique (x, z) per block id
    ix, iy, iz = np.nonzero(occ)
    bid = grid[ix, iy, iz] - 1
    fk = np.unique(bid.astype(np.int64) * (gshape[0] * gshape[2]) + ix.astype(np.int64) * gshape[2] + iz)
    cols = np.bincount(fk // (gshape[0] * gshape[2]), minlength=N)
    miny = np.full(N, 1 << 30, np.int64)
    np.minimum.at(miny, bid, iy)
    rests = [[] for _ in range(N)]
    for k, c in zip(pairs, pc):
        a, b = int(k // 65536), int(k % 65536)
        if c >= max(1, REST_FRAC * cols[a]) or c >= 6:
            rests[a].append(b)
    ground_j = int(math.floor((0.02 - glo[1]) / GV))
    grounded = [bool(miny[i] <= ground_j) for i in range(N)]
    side = {}
    for ax in (0, 2):
        a2 = np.moveaxis(grid, ax, 0)
        x0, x1 = a2[:-1].astype(np.int64), a2[1:].astype(np.int64)
        mm = (x0 > 0) & (x1 > 0) & (x0 != x1)
        for u, w in ((x0, x1), (x1, x0)):
            kk, cc = np.unique((u[mm] - 1) * 65536 + (w[mm] - 1), return_counts=True)
            for k, c in zip(kk, cc):
                a, b = int(k // 65536), int(k % 65536)
                side.setdefault(a, {})
                side[a][b] = side[a].get(b, 0) + int(c)
    above = {}
    for k, c in zip(pairs, pc):
        a, b = int(k // 65536), int(k % 65536)
        above.setdefault(b, {})[a] = int(c)    # b is under a: b may hang from a
    hangs = [[] for _ in range(N)]

    def flood():
        held = list(grounded)
        changed = True
        while changed:
            changed = False
            for i in range(N):
                if held[i]:
                    continue
                if any(held[r] for r in rests[i]) or (hangs[i] and all(held[h] for h in hangs[i])):
                    held[i] = True
                    changed = True
        return held

    held = flood()
    for _round in range(6):
        loose = [i for i in range(N) if not held[i]]
        if not loose:
            break
        for i in loose:
            best = None
            for d in (side.get(i, {}), above.get(i, {})):
                cand = sorted(d.items(), key=lambda kv: (-(1 if held[kv[0]] else 0), -kv[1], kv[0]))
                if cand:
                    best = cand[0][0]
                    break
            if best is not None and best not in hangs[i]:
                hangs[i] = [best]
        held = flood()
    stuck = [i for i in range(N) if not held[i]]
    for i in stuck:
        grounded[i] = True
    print("links: %d blocks, %d rest links, %d hang, %d held by nothing found (grounded)" %
          (N, sum(len(r) for r in rests), sum(1 for h in hangs if h), len(stuck)))
    # ---- per element: the blocks' meshes, pieces, hulls and the draw cells
    out_blocks = [None] * N
    hulls = {}
    cells = []
    models = {}
    for (el, sc, lab, base, n) in parts:
        ei = spec["elements"].index(el)
        stem = "%s_e%02d" % (A, ei)
        from scipy import ndimage as ndi
        objs = ndi.find_objects(lab)
        whole_meshes, chunk_meshes = {}, {}
        centres = {}
        c_, s_ = rot(el["yaw"])
        for i in range(1, n + 1):
            sl = objs[i - 1] if i - 1 < len(objs) else None
            gidx = base + i - 1
            bk = blocks[gidx]
            if sl is None:
                continue
            m = lab[sl] == i
            lo_i = np.array([s.start for s in sl])
            hi_i = np.array([s.stop for s in sl])
            sub = V.Sculpt(sc.vs, sc.lo + lo_i * sc.vs, sc.lo + hi_i * sc.vs)
            sub.c[...] = np.where(m, sc.c[sl], 0)
            ctr = sc.lo + (lo_i + hi_i) * 0.5 * sc.vs
            centres[i] = ctr
            node = "b%04d" % i
            prims = V.primitives(V.mesh(sub))
            whole = {}
            pts = []
            for (g, mat), (P, Nn, C, I) in prims.items():
                P2 = (P - ctr).astype(np.float32)
                whole[mat] = (P2, Nn, C, I)
                pts.append(P2)
            if not whole:
                continue
            whole_meshes[node] = whole
            litres = float(m.sum()) * sc.vs ** 3 * 1000.0
            kind = bk["kind"]
            k = 2 if litres < 8 else 3 if litres < 40 else 4 if litres < 160 else 5
            if kind in ("glass", "straw"):
                k = 2
            if el.get("floor"):
                k = 2 if litres >= 40 else 1      # a thin tile breaks in two (its craters' rubble is mostly Fx)
            csub = _coarse(sub, max(1, int(round(spec.get("chunk_vs", CHUNK_VS) / sc.vs))) if litres >= 60 else max(1, int(round(CHUNK_VS / sc.vs))))
            try:
                lab_c, nc = M.fracture(csub, k, 17 + (gidx * 7919) % 100000, 0.06)
            except ValueError:
                lab_c, nc = (csub.c != 0).astype(np.int32), 1
            colored = _fresh_flat(csub, FRESH.get(kind, (0.6, 0.6, 0.6)), 0.3 if kind == "glass" else 0.5)
            nbrs = [set() for _ in range(nc + 1)]
            for ax in range(3):
                a2 = np.moveaxis(lab_c, ax, 0)
                u, w = a2[:-1], a2[1:]
                mm = (u > 0) & (w > 0) & (u != w)
                for p, q in set(zip(u[mm].tolist(), w[mm].tolist())):
                    nbrs[p].add(q)
                    nbrs[q].add(p)
            ys = np.nonzero((csub.c != 0).any(axis=(0, 2)))[0]
            bottom = int(ys.min()) if len(ys) else 0
            ch_names = []
            ch_pts = {}
            for j in range(1, nc + 1):
                mj = lab_c == j
                jx = np.nonzero(mj)
                if len(jx[0]) == 0:
                    continue
                l2 = [int(a.min()) for a in jx]
                h2 = [int(a.max()) + 1 for a in jx]
                s2 = tuple(slice(l2[a], h2[a]) for a in range(3))
                sub2 = V.Sculpt(csub.vs, csub.lo + np.array(l2) * csub.vs, csub.lo + np.array(h2) * csub.vs)
                sub2.c[...] = np.where(mj[s2], colored[s2], 0)
                pr = V.primitives(V.mesh(sub2))
                lit = max(1, int(round(mj.sum() * csub.vs ** 3 * 1000.0)))
                nb = "-".join(str(q - 1) for q in sorted(nbrs[j])) or "x"
                cname = "c%02d_l%d_g%d_n%s" % (j - 1, lit, int(jx[1].min() <= bottom), nb)
                d = {}
                pp = []
                for (g, mat), (P, Nn, C, I) in pr.items():
                    P2 = (P - ctr).astype(np.float32)
                    d[mat] = (P2, Nn, C, I)
                    pp.append(P2)
                if d:
                    chunk_meshes[node + "_" + cname] = d
                    ch_names.append(cname)
                    ch_pts[cname] = np.concatenate(pp)
            model = "%s:%s" % (stem, node)
            hulls[model] = {"whole": _hull(np.concatenate(pts)), "chunks": [_hull(ch_pts[cn]) for cn in sorted(ch_names)]}
            models[model] = {"kind": kind}
            wx, wy, wz = to_world(el, ctr[0], ctr[1], ctr[2])
            # world AABB of the block's voxels
            corners = []
            for xx in (sub.lo[0], sub.lo[0] + sub.c.shape[0] * sc.vs):
                for zz in (sub.lo[2], sub.lo[2] + sub.c.shape[2] * sc.vs):
                    corners.append(to_world(el, xx, 0.0, zz))
            corners = np.array(corners)
            ylo = sub.lo[1] + el["pos"][1]
            yhi = ylo + sub.c.shape[1] * sc.vs
            out_blocks[gidx] = {
                "id": gidx, "model": model, "family": "tile" if el.get("floor") else FAMILY_OF.get(kind, "ashlar"), "kind": kind,
                "tag": el["tag"], "pos": [round(float(wx), 4), round(float(wy), 4), round(float(wz), 4)], "yaw": round(el["yaw"], 6),
                "shape": _tile_box(el, wx, wy, wz, corners, ylo, yhi, sub) if el.get("floor") else {"type": "convex"},
                "aabb": [round(float(corners[:, 0].min()), 4), round(float(ylo), 4), round(float(corners[:, 2].min()), 4),
                         round(float(corners[:, 0].max()), 4), round(float(yhi), 4), round(float(corners[:, 2].max()), 4)],
                "litres": round(litres, 1), "rests_on": sorted(rests[gidx]), "sides": [], "need": 1, "group": -1, "stack": -1,
                "hangs_from": hangs[gidx], "grounded": grounded[gidx], "through": False, "gameplay": litres >= 10.0,
                "hp_mul": 1.0, "riders": []}
        # Draw cells: the element's blocks grouped by where their middles stand (world x, y, z in cell-size steps).
        cs = el.get("cell", (2.0, 2.0))
        groups = {}
        for i, ctr in centres.items():
            wx, wy, wz = to_world(el, ctr[0], ctr[1], ctr[2])
            key = (int(math.floor(wx / cs[0])), int(math.floor(wy / cs[1])), int(math.floor(wz / cs[0])))
            groups.setdefault(key, []).append(i)
        cell_meshes = {}
        for key in sorted(groups):
            ids = groups[key]
            m = np.isin(lab, ids)
            nz = np.nonzero(m)
            l3 = [int(a.min()) for a in nz]
            h3 = [int(a.max()) + 1 for a in nz]
            s3 = tuple(slice(l3[a], h3[a]) for a in range(3))
            sub = V.Sculpt(sc.vs, sc.lo + np.array(l3) * sc.vs, sc.lo + np.array(h3) * sc.vs)
            sub.c[...] = np.where(m[s3], sc.c[s3], 0)
            pr = V.primitives(V.mesh(sub))
            d = {}
            for (g, mat), (P, Nn, C, I) in pr.items():
                X, Y, Z = to_world(el, P[:, 0].astype(np.float64), P[:, 1].astype(np.float64), P[:, 2].astype(np.float64))
                NX = Nn[:, 0] * c_ + Nn[:, 2] * s_
                NZ = -Nn[:, 0] * s_ + Nn[:, 2] * c_
                d[mat] = (np.stack([X, Y, Z], 1).astype(np.float32), np.stack([NX, Nn[:, 1], NZ], 1).astype(np.float32), C, I)
            if d:
                cname = "cell%04d" % len(cells)
                cell_meshes[cname] = d
                cells.append({"id": len(cells), "model": "%s:%s" % (stem, cname), "blocks": [base + i - 1 for i in ids]})
        V.write_glb(os.path.join(OUT, stem + "_blocks.glb"), whole_meshes, sc.vs)
        V.write_glb(os.path.join(OUT, stem + "_chunks.glb"), chunk_meshes, sc.vs)
        V.write_glb(os.path.join(OUT, stem + "_cells.glb"), cell_meshes, sc.vs)
        print("%s: %d blocks, %d pieces, %d cells written" % (stem, len(whole_meshes), len(chunk_meshes), len(cell_meshes)))
        del whole_meshes, chunk_meshes, cell_meshes
    # Ids made dense (an emptied block is dropped; links renumbered).
    keep = [b for b in out_blocks if b is not None]
    remap = {b["id"]: j for j, b in enumerate(keep)}
    for b in keep:
        b["id"] = remap[b["id"]]
        b["rests_on"] = sorted({remap[r] for r in b["rests_on"] if r in remap})
        b["hangs_from"] = [remap[h] for h in b["hangs_from"] if h in remap]
    for c in cells:
        c["blocks"] = [remap[i] for i in c["blocks"] if i in remap]
    els = {k: [remap[i] for i in v if i in remap] for k, v in elements.items()}
    asset = {"v": 1, "name": A, "voxel": 0.05, "bedrock_y": spec["bedrock_y"], "seed": 1, "blocks": keep, "groups": {},
             "stacks": [], "elements": els, "riders": [], "models": models, "cells": cells, "ward": spec["ward"]}
    with open(os.path.join(OUT, A + "_blocks.json"), "w") as fh:
        json.dump(asset, fh, separators=(",", ":"))
    with open(os.path.join(OUT, A + "_hulls.json"), "w") as fh:
        json.dump(hulls, fh, separators=(",", ":"))
    print("%s: %d blocks, %d cells, %d models" % (A, len(keep), len(cells), len(models)))


def _coarse(sc, f):
    """A Sculpt at f times the voxel size: a coarse cell is solid where most of its fine cells are (at least one for a
    thin block), coloured by its first solid fine cell."""
    if f <= 1:
        return sc
    n = np.array(sc.c.shape)
    m = -(-n // f) * f
    c = np.zeros(tuple(m), sc.c.dtype)
    c[:n[0], :n[1], :n[2]] = sc.c
    c = c.reshape(m[0] // f, f, m[1] // f, f, m[2] // f, f).transpose(0, 2, 4, 1, 3, 5).reshape(m[0] // f, m[1] // f, m[2] // f, f ** 3)
    solid = c != 0
    cnt = solid.sum(-1)
    first = np.argmax(solid, axis=-1)
    col = np.take_along_axis(c, first[..., None], -1)[..., 0]
    thin = min(n) <= f
    keep = cnt >= (1 if thin else (f ** 3) // 2)
    out = V.Sculpt(sc.vs * f, sc.lo, sc.lo + m * sc.vs)
    out.c[...] = np.where(keep, col, 0)
    return out


def _fresh_flat(sc, fresh, amount):
    """The block's inside (all six neighbours solid), where a break shows it: one lighter, cleaner colour per material
    (flat: the mesher merges the broken faces into few quads; the grain comes from the voxel shader), the skin kept;
    the skin's shades snapped to steps so the pieces stay light."""
    from scipy import ndimage as ndi
    c = sc.c.copy()
    inner = ndi.binary_erosion(c != 0)
    sel = inner & np.isin(c >> 24, M.FRESH_MATS)
    if sel.any():
        mats = (c[sel] >> 24).astype(np.uint32)
        rgb = np.array(fresh, np.float32) * amount + np.array((0.5, 0.5, 0.5), np.float32) * (1.0 - amount) * 0.9
        q = np.clip(np.round(rgb * 255), 0, 255).astype(np.uint32)
        c[sel] = (mats << 24) | (q[0] << 16) | (q[1] << 8) | q[2]
    return _quant(c, 16)


def _quant(c, q=12):
    m = c >> 24
    f = lambda v: np.clip(np.round(v.astype(np.float32) / q) * q, 0, 255).astype(np.uint32)
    r, g, b = f((c >> 16) & 255), f((c >> 8) & 255), f(c & 255)
    return np.where(c != 0, (m.astype(np.uint32) << 24) | (r << 16) | (g << 8) | b, c).astype(c.dtype)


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


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "court")
