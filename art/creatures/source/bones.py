"""Bones for the models whose body is one piece: a soft skeleton inside the voxels, so a body bends instead of turning as a block.

A skeleton names its bones (joint, tip and parent, in the model's own cell coordinates as in the sculpting modules) and its layers.
A layer is a set of cells with the bones they may follow; between two layers the surface is closed on both sides (a jaw opens
onto a mouth, not onto nothing). export_models.py bakes, for every corner of the grid and every layer, up to four bones
and how much of each it follows: neighbouring cells share their corners, so the skin never tears.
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

    def layer(self, name, test, bones, near=None):
        """near: for flesh that branches, a cell follows its two nearest bones, blended over that many cells."""
        self.layers.append((name, test, bones, near))

    def layer_of(self, x, y, z, part):
        for i, (_, test, *_b) in enumerate(self.layers):
            if test(x, y, z, part):
                return i
        return 0

def _smooth(t):
    t = np.clip(t, 0, 1)
    return t * t * (3 - 2 * t)

def weights(rig, layer, P):
    """For points P (n,3): the bone, its partner, the partner's share."""
    ids = [rig.index(b) for b in rig.layers[layer][2]]
    near = rig.layers[layer][3]
    if near and len(ids) == 1:
        return np.full(len(P), ids[0]), np.full(len(P), ids[0]), np.zeros(len(P))
    if near:
        D = []
        for i in ids:
            a, b = np.array(rig.bones[i]['at'], float), np.array(rig.bones[i]['tip'], float)
            L = max(((b - a) ** 2).sum(), 1e-9)
            t = np.clip(((P - a) @ (b - a)) / L, 0, 1)
            D.append(np.linalg.norm(P - (a + t[:, None] * (b - a)), axis=1) * rig.bones[i].get('thin', 1))
        D = np.array(D); order = np.argsort(D, axis=0, kind='stable')[:2]
        idx = np.arange(len(P)); d1, d2 = D[order[0], idx], D[order[1], idx]
        w = .5 * (1 - _smooth((d2 - d1) / near))
        o, p = np.array(ids)[order[0]], np.array(ids)[order[1]]
        return o, np.where(w > 0, p, o), w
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
        elif parent >= 0 and not rig.bones[i]['free'] and L > 1e-3:   # it grows out of another layer: at its root it is that body (a bone that is one point, an eye or a pool, is wholly its own)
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

def spread(owner, partner, share, used, turns=14):
    """Flesh that touches moves together: the hold of every bone seeps through the cells it is joined to, then the four strongest
    stay."""
    names = sorted(set(owner) | set(partner))
    total = np.zeros((len(names),) + used.shape, np.float32)
    slot = {b: i for i, b in enumerate(names)}
    where = np.nonzero(used)
    total[(np.array([slot[b] for b in owner]),) + where] += 1 - share
    total[(np.array([slot[b] for b in partner]),) + where] += share
    pad = np.pad(used, 1).astype(np.float32)
    inner = (slice(1, -1),) * 3
    def around(v):
        out = np.zeros(used.shape, np.float32)
        for axis in range(3):
            for step in (0, 2):
                cut = [slice(1, -1)] * 3
                cut[axis] = slice(step, v.shape[axis] - 2 + step)
                out += v[tuple(cut)]
        return out
    ties = around(pad)
    for i in range(len(names)):
        for _ in range(turns):
            total[i] = np.where(used, (total[i] * 2 + around(np.pad(total[i], 1))) / (2 + ties), 0)
    flat = total[(slice(None),) + where]
    order = np.argsort(-flat, axis=0, kind='stable')[:4]
    k = np.arange(flat.shape[1])
    hold = np.stack([flat[o, k] for o in order])
    if len(order) == 4 and len(names) > 4:      # (the fifth fades the fourth out before it takes its place, and so on up)
        fifth = np.sort(flat, axis=0)[-5]
        hold = np.maximum(hold - fifth, 0)
    hold /= np.maximum(hold.sum(0), 1e-6)
    names = np.array(names)
    return names[order], hold

def bake(rig, cells, limits, scale):
    """cells {(x,y,z): layer}; returns the text the game reads (json) and the packed grid (x fastest, then y, then z, per layer)."""
    lo = np.array([a for a, _ in limits], float)
    dims = np.array([b - a + 1 for a, b in limits]) + 1
    n = int(dims.prod())
    grid = np.zeros((len(rig.layers), n, 8), np.uint8)   # four bones, the share of the last three, and in layer 0 the cell's layer
    for (x, y, z), layer in cells.items():
        i = (x - int(lo[0])) + dims[0] * ((y - int(lo[1])) + dims[1] * (z - int(lo[2])))
        grid[0, i, 7] = layer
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
        if rig.layers[layer][3] and len(rig.layers[layer][2]) > 1:
            who, hold = spread(o, p, w, used.reshape(dims[::-1]))
        else:
            who, hold = np.stack([o, p]), np.stack([1 - w, w])
        for i in range(len(who)):
            grid[layer, used, i] = who[i]
            if i:
                grid[layer, used, 3 + i] = np.round(hold[i] * 255)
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


@skeleton('pot_heart')
def _tree():
    from math import cos, sin, pi
    # A trunk that sways over roots that crawl; two arms, the jar on one of them, a crown in four masses, a face with a jaw.
    r = Rig('ground', (-9, 0, 0))
    r.chain(['trunk_1', 'trunk_2', 'trunk_3'], 'ground', [(-9, 6, 0), (-10, 27, 0), (-10, 46, 1), (-7, 64, -3)])
    for i in range(6):
        a = i * pi / 3 + .32
        at = lambda k, y: (-9 + cos(a) * k, y, sin(a) * k)
        r.bone('root_%d' % (i + 1), 'ground', at(11, 9), at(23, 4))
        r.bone('toe_%d' % (i + 1), 'root_%d' % (i + 1), at(23, 4), at(38, 1))
    r.chain(['arm_r1', 'arm_r2', 'arm_r3'], 'trunk_2', [(-7, 33, 0), (7, 48, -1), (22, 62, 3), (40, 52, 1)])
    r.chain(['arm_l1', 'arm_l2', 'arm_l3'], 'trunk_1', [(-12, 27, -2), (-26, 35, 1), (-38, 33, 6), (-45, 47, 7)])
    r.bone('twig_l', 'arm_l1', (-27, 38, 1), (-32, 54, 3))
    r.bone('jar', 'arm_r2', (26, 62, 5), (26, 26, 5))
    r.bone('face', 'trunk_2', (-8, 40, 4), (-8, 40, 18))
    r.bone('jaw', 'face', (-8, 37, 6), (-8, 27, 13))
    r.bone('crown', 'trunk_3', (-10, 58, 0), (-10, 78, 0))
    r.bone('crown_l', 'crown', (-20, 60, -2), (-36, 62, 0))
    r.bone('crown_r', 'crown', (2, 64, 0), (12, 68, 0))
    r.bone('crown_far', 'arm_r2', (22, 62, 2), (30, 67, 0))
    roots = [k % i for i in range(1, 7) for k in ('root_%d', 'toe_%d')]
    r.layer('wood', lambda x, y, z, p: False, ['ground', 'trunk_1', 'trunk_2', 'trunk_3', 'arm_r1', 'arm_r2', 'arm_r3', 'arm_l1', 'arm_l2', 'arm_l3'], 9)
    r.layer('roots', lambda x, y, z, p: p == 'roots' or p == 'moss' and y < 14, ['ground'] + roots, 24)
    # (the left arm's twig touches the bough above it: they pass each other instead of being stretched between the two)
    r.layer('left arm', lambda x, y, z, p: p in ('trunk', 'bough', 'moss') and x < -17 and 20 < y < 45 - (12 + x) * .5, ['trunk_1', 'trunk_2', 'arm_l1', 'arm_l2', 'arm_l3', 'twig_l'], 9)
    r.layer('face', lambda x, y, z, p: p == 'mask' and y >= 36, ['face'])
    r.layer('jaw', lambda x, y, z, p: p == 'mask', ['jaw'])
    r.layer('crown', lambda x, y, z, p: p == 'canopy', ['crown', 'crown_l', 'crown_r', 'crown_far'], 14)
    r.layer('jar', lambda x, y, z, p: p in ('hanging_chain', 'glass_pot', 'heart'), ['jar'])
    return r

@skeleton('root_lurker')
def _lurker():
    from math import cos, sin, pi
    # A stalk like a snake standing on its roots, a hooked head, and every leaf on its own stem.
    r = Rig('ground', (-7, 0, 0))
    stalk = [(-7, 6, 0), (-3, 15, 0), (6, 20, -1), (13, 29, -4), (11, 39, -3), (3, 44, 0), (-5, 43, 3), (-10, 36, 7)]
    r.chain(['stalk_%d' % (i + 1) for i in range(7)], 'ground', stalk)
    r.bone('hook', 'stalk_7', (-10, 38, 6), (-6, 30, 11))
    for i in range(4):
        a = i * pi / 2 + .5
        r.bone('root_%d' % (i + 1), 'ground', (-7 + cos(a) * 6, 5, sin(a) * 6), (-7 + cos(a) * 18, 0, sin(a) * 18))
    leaves = [((-9, 9, 2), (-8, 8, -3), 1), ((-11, 10, 3), (-9, 2, 3), 1), ((-11, 8, 4), (-7, -3, 6), 1), ((12, 26, 0), (10, 5, 3), 3),
              ((15, 26, 1), (8, -2, 7), 3), ((16, 28, -1), (6, 8, 2), 4), ((9, 40, -1), (7, 7, -4), 5), ((4, 43, 2), (-2, -6, 5), 5),
              ((0, 43, 2), (-5, -2, 6), 6), ((3, 16, 4), (5, -6, 4), 2), ((8, 20, 2), (8, 2, 4), 3), ((-6, 41, 6), (-7, -1, -2), 7)]
    names = []
    for i, (b, v, on) in enumerate(leaves):
        names.append('leaf_%d' % (i + 1))
        r.bone(names[-1], 'stalk_%d' % on, b, tuple(p + q for p, q in zip(b, v)))
    stem = ['stalk_%d' % (i + 1) for i in range(7)] + ['hook']
    r.layer('stalk', lambda x, y, z, p: False, ['ground'] + stem, 7)
    r.layer('roots', lambda x, y, z, p: p == 'root_fan', ['ground'] + ['root_%d' % (i + 1) for i in range(4)], 8)
    r.layer('leaves', lambda x, y, z, p: p == 'shoots', names, .5)
    return r

@skeleton('moth_mother')
def _moths():
    from math import cos, sin
    # The lantern swings from its handle and its glass swells with its breath; round it eight moths, each with two beating wings.
    r = Rig('handle', (0, 78, 0))
    r.bone('lantern', 'handle', (0, 70, 0), (0, 40, 0))
    r.bone('foot', 'lantern', (0, 24, 0), (0, 0, 0))
    r.layer('lantern', lambda x, y, z, p: False, ['handle', 'lantern', 'foot'], 12)
    swarm = [(-24,71,6,.52),(-34,49,16,-.7),(-32,25,6,.39),(-12,17,32,-.58),(25,32,26,.54),(35,43,1,-.25),(29,67,-5,.55),(1,58,-34,-.72)]
    for i, (x, y, z, roll) in enumerate(swarm):
        n = 'moth_%02d' % i
        r.bone(n, 'handle', (x, y, z), (x, y, z + 1))
        for w in 'lr':     # the bone lies along the wing's hinge, so that its roll is the beat
            r.bone('%s_%s' % (n, w), n, (x, y, z), (x + 4 * sin(roll), y + 4 * cos(roll), z))
    def wing(s):
        def test(a, h, d, part):
            if not part.startswith('moth_'):
                return False
            x, y, z, roll = swarm[int(part[5:])]
            return s * ((a - x) * cos(roll) - (h - y) * sin(roll)) > .75
        return test
    r.layer('left wings', wing(-1), ['moth_%02d_l' % i for i in range(8)], .1)
    r.layer('right wings', wing(1), ['moth_%02d_r' % i for i in range(8)], .1)
    r.layer('moths', lambda a, h, d, p: p.startswith('moth_'), ['moth_%02d' % i for i in range(8)], .1)
    return r

@skeleton('open_tome')
def _tome():
    from math import sin, pi
    # A book that breathes: boards that flex, pages that roll outward in waves, two loose leaves that turn, a tongue of ribbon.
    def P(x, t, d):
        s = abs(x) * .36 + 2 * sin(abs(x) * pi / 33)
        return (x, 22 + .73 * t + .68 * (d + s), 15 - .68 * t + .73 * (d + s))
    r = Rig('spine', P(0, 24, -11))
    for s, w in ((-1, 'l'), (1, 'r')):
        r.chain(['board_%s1' % w, 'board_%s2' % w], 'spine', [P(s * 3, 24, -11), P(s * 22, 24, -11), P(s * 42, 24, -11)])
        r.chain(['page_%s%d' % (w, i) for i in (1, 2, 3)], 'board_%s1' % w, [P(s * 2, 24, -4), P(s * 14, 24, -4), P(s * 27, 24, -4), P(s * 40, 24, -4)])
        def leaf(q):
            u = 1 + q * (3 if s < 0 else 18)
            return P(s * (u - .8 * sin(q * pi) - 1.2 * q), 24, (15 if s < 0 else 23) * q + 2.2 * sin(q * pi) + 2 * q)
        r.chain(['leaf_%s%d' % (w, i) for i in (1, 2, 3)], 'spine', [leaf(0), leaf(.33), leaf(.67), leaf(1)])
    r.chain(['mark_1', 'mark_2', 'mark_3'], 'spine', [(7, 21, 21), (10, 17, 25), (14, 10, 29), (10, 0, 31)])
    r.bone('sparks', 'spine', P(0, 31, 10), P(0, 31, 10))
    r.layer('boards', lambda x, y, z, p: False, ['spine', 'board_l1', 'board_l2', 'board_r1', 'board_r2'], 12)
    for w, n in (('l', 'left'), ('r', 'right')):
        r.layer(n + ' pages', lambda x, y, z, p, n=n: p == n + '_pages', ['page_%s%d' % (w, i) for i in (1, 2, 3)], 10)
        r.layer(n + ' leaf', lambda x, y, z, p, n=n: p == n + '_turning_leaf', ['leaf_%s%d' % (w, i) for i in (1, 2, 3)], 6)
    r.layer('ribbon', lambda x, y, z, p: p == 'bookmark', ['spine', 'mark_1', 'mark_2', 'mark_3'], 6)
    r.layer('sparks', lambda x, y, z, p: p == 'cast_sparks', ['sparks'], 1)
    return r

@skeleton('forgotten_lecturer')
def _lecturer():
    # The ghost: a robe that trails away into tails, two sleeves, a head with its beard and board. His slate rocks on its easel.
    r = Rig('stand', (5, 2, -15))
    r.bone('easel', 'stand', (5, 4, -15), (5, 14, -15))
    r.bone('slate', 'easel', (5, 15, -14), (5, 65, -14))
    r.bone('books', 'slate', (27, 16, -7), (27, 28, -7))
    r.bone('hover', 'stand', (-14, 28, 4), (-14, 30, 4))
    r.bone('chest', 'hover', (-14, 29, 4), (-14, 47, 4))
    r.chain(['skirt_1', 'skirt_2', 'tail_1', 'tail_2'], 'hover', [(-14, 29, 4), (-17, 18, 4), (-23, 10, 4), (-33, 6, 4), (-44, 4, 4)])
    r.bone('head', 'chest', (-13, 46, 4), (-14, 60, 4))
    r.bone('beard', 'head', (-12, 49, 9), (-10, 37, 16))
    r.bone('hat', 'head', (-14, 60, 5), (-14, 68, 5))
    r.bone('tassel', 'hat', (-28, 64, 5), (-29, 50, 5))
    r.chain(['arm_l1', 'arm_l2'], 'chest', [(-22, 43, 4), (-29, 30, 7), (-20, 29, 16)])
    r.bone('notes', 'arm_l2', (-20, 28, 15), (-10, 28, 15))
    r.chain(['arm_r1', 'arm_r2'], 'chest', [(-7, 43, 3), (0, 35, 7), (9, 41, 7)])
    r.bone('pointer', 'arm_r2', (8, 38, 9), (18, 48, -7))
    r.layer('robe', lambda x, y, z, p: False, ['hover', 'chest', 'skirt_1', 'skirt_2', 'tail_1', 'tail_2'], 10)
    r.layer('easel', lambda x, y, z, p: p == 'easel', ['stand', 'easel', 'slate'], 14)
    r.layer('slate', lambda x, y, z, p: p in ('slate', 'proof'), ['slate'], 1)
    r.layer('books', lambda x, y, z, p: p == 'desk', ['books'], 1)
    r.layer('hat', lambda x, y, z, p: p == 'mortarboard' and not (x < -27 and y < 63), ['hat'], 1)
    r.layer('tassel', lambda x, y, z, p: p == 'mortarboard', ['tassel'], 1)
    r.layer('head', lambda x, y, z, p: p == 'head', ['head'], 1)
    r.layer('beard', lambda x, y, z, p: p == 'beard', ['beard'], 1)
    r.layer('left sleeve', lambda x, y, z, p: p == 'sleeve_left', ['arm_l1', 'arm_l2'], 8)
    r.layer('notes', lambda x, y, z, p: p == 'notes', ['notes'], 1)
    r.layer('right sleeve', lambda x, y, z, p: p == 'sleeve_right', ['arm_r1', 'arm_r2'], 8)
    r.layer('pointer', lambda x, y, z, p: p == 'pointer', ['pointer'], 1)
    return r

@skeleton('mirror_double')
def _double():
    # A wizard: legs, a robe that swings in four panels, two arms, a head under a tall soft hat, a wand; round him four slivers.
    r = Rig('ground', (0, 0, 0))
    r.bone('hips', 'ground', (0, 26, 0), (0, 33, 0))
    r.bone('chest', 'hips', (0, 33, 0), (0, 47, 0))
    r.bone('head', 'chest', (0, 47, 0), (0, 59, 0))
    r.chain(['hat_1', 'hat_2', 'hat_3'], 'head', [(0, 60, 0), (1, 70, 0), (6, 79, 0), (16, 74, 0)])
    for n, x, z in (('front', 0, 1), ('back', 0, -1), ('left', -1, 0), ('right', 1, 0)):
        r.bone('robe_' + n, 'hips', (x * 7, 30, z * 5), (x * 17, 6, z * 9))
    for s, w in ((-1, 'l'), (1, 'r')):
        r.bone('leg_' + w, 'hips', (s * 4, 25, 0), (s * 7, 2, 1))
        r.chain(['arm_%s1' % w, 'arm_%s2' % w], 'chest', [(s * 9, 45, 0), (s * 15, 34, 2), (s * 24, 41 if s > 0 else 34, 10)])
    r.bone('wand', 'arm_r2', (24, 41, 11), (31, 55, 13))
    echo = [('echo_1', -31, 49, 10), ('echo_2', -25, 65, -3), ('echo_3', 26, 18, 0)]
    for n, x, y, z in echo:
        r.bone(n, 'ground', (x, y, z), (x, y + 5, z))
    r.bone('glints', 'ground', (0, 40, 0), (0, 41, 0))
    r.layer('robe', lambda x, y, z, p: False, ['hips', 'chest', 'robe_front', 'robe_back', 'robe_left', 'robe_right'], 9)
    r.layer('left arm', lambda x, y, z, p: p in ('arm_l', 'pauldron_l'), ['arm_l1', 'arm_l2'], 8)
    r.layer('right arm', lambda x, y, z, p: p in ('arm_r', 'pauldron_r'), ['arm_r1', 'arm_r2'], 8)
    r.layer('wand', lambda x, y, z, p: p in ('staff', 'staff_gem'), ['wand'], 1)
    r.layer('head', lambda x, y, z, p: p in ('mask', 'brim', 'crown', 'hat_gem'), ['head', 'hat_1', 'hat_2', 'hat_3'], 7)
    r.layer('left leg', lambda x, y, z, p: p == 'boot_l', ['leg_l'], 1)
    r.layer('right leg', lambda x, y, z, p: p == 'boot_r', ['leg_r'], 1)
    for n, *_ in echo:
        r.layer(n, lambda x, y, z, p, n=n: p == n, [n], 1)
    r.layer('glints', lambda x, y, z, p: p == 'glints', ['glints'], 1)
    return r

@skeleton('wandering_echo')
def _wave():
    # A curl of sound: the wave runs along it without end, and its two fainter copies run after it.
    from spirits import _orient
    r = Rig('heart', _orient(8, 2, 1))
    r.chain(['foot_1', 'foot_2'], 'heart', [_orient(*q) for q in ((8, 2, 1), (2, -13, 0), (-18, -21, 0))])
    r.chain(['curl_1', 'curl_2', 'curl_3', 'curl_4'], 'heart', [_orient(*q) for q in ((8, 2, 1), (-1, 14, 3), (-15, 13, 4), (-17, -3, 4), (-8, 2, 9))])
    r.chain(['after_1', 'after_2'], 'heart', [_orient(*q) for q in ((10, -10, -14), (28, 4, -15), (16, 9, -13))])
    r.chain(['again_1', 'again_2'], 'heart', [_orient(*q) for q in ((2, -12, -5), (20, -4, -4), (25, -12, -3))])
    r.bone('lights', 'heart', _orient(-5, 0, 3), _orient(-5, 0, 5))
    r.layer('wave', lambda x, y, z, p: False, ['heart', 'foot_1', 'foot_2', 'curl_1', 'curl_2', 'curl_3', 'curl_4'], 9)
    r.layer('after', lambda x, y, z, p: p == 'afterimage', ['after_1', 'after_2'], 8)
    r.layer('again', lambda x, y, z, p: p == 'rebound', ['again_1', 'again_2'], 8)
    r.layer('lights', lambda x, y, z, p: p == 'suspended_light', ['lights'], 1)
    return r

@skeleton('devouring_cloud')
def _storm():
    # A cloud boils: eight heads round a core swell and roll one after another, the eye breathes, the lightning whips under it.
    r = Rig('core', (0, 53, 0))
    r.bones[0]['thin'] = .5        # (the middle belongs to the core, not to eight heads at once)
    lobes = [(0, 74, -2), (16, 67, -3), (29, 57, 0), (21, 41, 0), (-2, 33, 0), (-22, 40, 0), (-31, 55, 0), (-18, 67, -2)]
    names = ['lobe_%d' % (i + 1) for i in range(8)]
    for n, (x, y, z) in zip(names, lobes):
        r.bone(n, 'core', (x * .55, 53 + (y - 53) * .55, z), (x * 1.1, 53 + (y - 53) * 1.1, z))
    r.bone('eye', 'core', (7, 52, 0), (7, 52, 18))
    r.chain(['bolt_1', 'bolt_2', 'bolt_3'], 'core', [(5, 38, 28), (-4, 27, 18), (-12, 15, 12), (-23, 1, 4)])
    r.bone('fork_l', 'core', (-27, 38, 8), (-40, 20, 6))
    r.bone('fork_r', 'core', (30, 42, 13), (28, 24, 16))
    r.layer('cloud', lambda x, y, z, p: False, ['core'] + names, 20)
    r.layer('eye', lambda x, y, z, p: p == 'vortex', ['eye'], 1)
    r.layer('bolt', lambda x, y, z, p: p == 'bolt', ['bolt_1', 'bolt_2', 'bolt_3', 'fork_l', 'fork_r'], 6)
    return r
