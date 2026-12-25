"""Bones for the models whose body is one piece: a soft skeleton inside the voxels, so a body bends instead of turning as a block.

A skeleton names its bones (joint, tip and parent, in the model's own cell coordinates as in the sculpting modules) and its layers.
A layer is a set of cells with the bones they may follow; between two layers the surface is closed on both sides (a jaw opens
onto a mouth, not onto nothing). export_models.py bakes, for every corner of the grid and every layer, the two nearest bones
along the body and how much of the second: neighbouring cells share their corners, so the skin never tears.
"""
import base64, json, zlib
from math import hypot
import numpy as np

SKELETONS = {}

def skeleton(name):
    def keep(fn):
        SKELETONS[name] = fn
        return fn
    return keep

class Rig:
    def __init__(self, root, at):
        self.bones = [dict(id=root, parent=-1, at=at, tip=at, soft=None, free=True)]
        self.layers = []            # (name, test(x,y,z,part), bones)

    def index(self, bone):
        return next(i for i, b in enumerate(self.bones) if b['id'] == bone)

    def bone(self, name, parent, at, tip, soft=None, free=False):
        """soft: how many cells either side of the joint the bend is spread over (None: half the bone). free: it does not grow
        out of its parent's flesh (the first bone of a body), so its root is its own."""
        self.bones.append(dict(id=name, parent=self.index(parent), at=tuple(at), tip=tuple(tip), soft=soft, free=free))

    def chain(self, names, parent, points, soft=None):
        for name, a, b in zip(names, points, points[1:]):
            self.bone(name, parent, a, b, soft)
            parent = name

    def layer(self, name, test, bones):
        self.layers.append((name, test, bones))

    def layer_of(self, x, y, z, part):
        for i, (_, test, _b) in enumerate(self.layers):
            if test(x, y, z, part):
                return i
        return 0

def _smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)

def weights(rig, layer, P):
    """For points P (n,3): the bone, its partner, the partner's share."""
    ids = [rig.index(b) for b in rig.layers[layer][2]]
    best = np.full(len(P), 1e9); owner = np.zeros(len(P), int); along = np.zeros(len(P)); length = np.ones(len(P))
    for i in ids:
        a, b = np.array(rig.bones[i]['at'], float), np.array(rig.bones[i]['tip'], float)
        L = np.linalg.norm(b - a)
        t = np.zeros(len(P)) if L < 1e-6 else np.clip(((P - a) @ (b - a)) / L ** 2, 0, 1)
        d = np.linalg.norm(P - (a + t[:, None] * (b - a)), axis=1)
        near = d < best - 1e-9
        best[near], owner[near], along[near], length[near] = d[near], i, t[near], max(L, 1e-6)
    partner, share = owner.copy(), np.zeros(len(P))
    for i in ids:
        mine = owner == i
        if not mine.any():
            continue
        L = length[mine][0]; t = along[mine] * L
        parent = rig.bones[i]['parent']
        inside = parent in ids
        soft = rig.bones[i]['soft'] or L * .5
        w = np.zeros(mine.sum()); p = np.full(mine.sum(), i)
        here = lambda q: [j for j in ids if j != i and rig.bones[j]['parent'] == i and np.linalg.norm(np.array(rig.bones[j]['at'], float) - q) < 1.5]
        a, b = np.array(rig.bones[i]['at'], float), np.array(rig.bones[i]['tip'], float)
        if inside or here(a):          # it goes on into its parent, or into what hangs from its root
            w, p = .5 * (1 - _smooth(t / soft)), np.full(len(p), parent if inside else here(a)[0])
        elif parent >= 0 and not rig.bones[i]['free']:   # it grows out of another layer: at its root it is that body
            w, p = 1 - _smooth(t / soft), np.full(len(p), parent)
        kids = here(b)
        if kids and L > 1e-3:
            s2 = min(L * .5, rig.bones[kids[0]]['soft'] or L * .5)
            k = .5 * (1 - _smooth((L - t) / s2))
            use = k > w
            w, p = np.where(use, k, w), np.where(use, kids[0], p)
        p = np.where(w > 0, p, i)
        share[mine], partner[mine] = w, p
    return owner, partner, share

def bake(rig, cells, limits, scale):
    """cells {(x,y,z): layer}; returns the text the game reads (json) and the packed grid (x fastest, then y, then z, per layer)."""
    lo = np.array([a for a, _ in limits], float)
    dims = np.array([b - a + 1 for a, b in limits]) + 1
    n = int(dims.prod())
    grid = np.zeros((len(rig.layers), n, 4), np.uint8)
    for (x, y, z), layer in cells.items():
        i = (x - int(lo[0])) + dims[0] * ((y - int(lo[1])) + dims[1] * (z - int(lo[2])))
        grid[0, i, 3] = layer
    zz, yy, xx = np.meshgrid(*[np.arange(d) for d in dims[::-1]], indexing='ij')
    P = np.stack([xx.ravel(), yy.ravel(), zz.ravel()], 1) + lo - .5
    for layer in range(len(rig.layers)):
        used = np.zeros(n, bool)
        for (x, y, z), l in cells.items():
            if l == layer:
                a = np.array([x, y, z]) - lo.astype(int)
                for c in range(8):
                    q = a + [c & 1, c >> 1 & 1, c >> 2]
                    used[q[0] + dims[0] * (q[1] + dims[1] * q[2])] = True
        o, p, w = weights(rig, layer, P[used])
        grid[layer, used, 0], grid[layer, used, 1], grid[layer, used, 2] = o, p, np.round(w * 255)
    size = np.array([b - a + 1 for a, b in limits]) * scale
    metres = lambda v: [round(float(k), 5) for k in (np.array(v, float) - lo + .5) * scale - size * .5]
    rows = [dict(id=b['id'], parent=b['parent'], at=metres(b['at']), tip=metres(b['tip'])) for b in rig.bones]
    raw = zlib.compress(grid.tobytes(), 9)
    return dict(dims=[int(d) for d in dims], layers=[l[0] for l in rig.layers], bones=rows,
                bytes=int(grid.size), grid=base64.b64encode(raw).decode('ascii'))


# ------------------------------------------------------------------------------------------------ the skeletons

@skeleton('ink_whale')
def _whale():
    def at(t):
        v = 1 - t
        return (-10*v**3 - 132*t*v*v + 12*t*t*v + 44*t**3, 3*v**3 + 108*t*v*v + 180*t*t*v + 82*t**3, 0)
    spine = [at(i / 220) for i in range(221)]
    # the chest is what the body carries; the tail hangs from it one way, the head rises the other
    r = Rig('ground', (-7, 0, 0))
    r.bone('chest', 'ground', at(.56), at(.68), free=True)
    r.chain(['neck', 'head'], 'chest', [at(.68), at(.81), at(1)])
    r.chain(['back', 'loin', 'tail', 'stock', 'fluke'], 'chest', [at(.56), at(.45), at(.35), at(.25), at(.14), at(0)])
    hinge = at(.815)
    r.bone('jaw', 'head', hinge, (at(1)[0] + 1, at(1)[1] - 6, 0), 8.0)
    r.chain(['fin_far_1', 'fin_far_2', 'fin_far_3'], 'chest', [(9, 58, -9), (13, 51, -20), (17, 41, -25), (18, 34, -27)])
    r.chain(['fin_near_1', 'fin_near_2', 'fin_near_3'], 'chest', [(9, 58, 9), (8, 50, 22), (6, 42, 27), (4, 31, 31)])
    r.chain(['dorsal_1', 'dorsal_2', 'dorsal_3'], 'back', [(-5, 59, 0), (-23, 69, 0), (-36, 70, 4), (-47, 67, 9)])
    r.bone('eye_near', 'head', (20, 67, 13), (20, 67, 13))
    r.bone('eye_far', 'head', (20, 67, -13), (20, 67, -13))
    r.bone('pool', 'ground', (0, 0, 0), (0, 0, 0))
    from sky import _lerp
    depth = [(0,3.7),(.18,3.9),(.39,6),(.53,9),(.65,12.3),(.76,13.6),(.82,13),(.87,12.3),(.93,10),(.97,6.4),(.993,3.5),(1,1)]
    def under_lip(x, y, z, part):
        if part != 'whale':
            return False
        i = min(range(221), key=lambda k: (spine[k][0] - x) ** 2 + (spine[k][1] - y) ** 2)
        t = i / 220
        if t < .80:
            return False
        a, b = spine[max(i - 1, 0)], spine[min(i + 1, 220)]
        u, v = spine[i][:2]
        s = hypot(x - u, y - v) / _lerp(depth, t) * (1 if (y - v) * (b[0] - a[0]) > (x - u) * (b[1] - a[1]) else -1)
        return s < -.24 + max(0, t - .80) * 1.5
    trunk = ['chest', 'neck', 'head', 'back', 'loin', 'tail', 'stock', 'fluke']
    r.layer('trunk', lambda x, y, z, p: False, trunk)
    r.layer('jaw', under_lip, ['jaw'])
    r.layer('fin_far', lambda x, y, z, p: p == 'fin_far' or p == 'drips' and z < -15, ['fin_far_1', 'fin_far_2', 'fin_far_3'])
    r.layer('fin_near', lambda x, y, z, p: p == 'fin_near' or p == 'drips' and z > 15, ['fin_near_1', 'fin_near_2', 'fin_near_3'])
    r.layer('dorsal', lambda x, y, z, p: p == 'dorsal' or p == 'drips' and x < -15, ['dorsal_1', 'dorsal_2', 'dorsal_3'])
    r.layer('eye_near', lambda x, y, z, p: p == 'eye_near', ['eye_near'])
    r.layer('eye_far', lambda x, y, z, p: p == 'eye_far', ['eye_far'])
    r.layer('pool', lambda x, y, z, p: p in ('ink_pool', 'splash'), ['pool'])
    return r
