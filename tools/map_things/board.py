"""The drawing board of the map things (tests/map_things.gd photographs what this writes; nothing of the game reads it).

Boxes(): coloured boxes and sculpted voxels in groups, written as MultiMesh rows (transform 12, linear colour 4, custom 4:
glow, roughness, metal or how solid at a grazing look, edge light). Man(): one wizard put into a pose joint by joint.
Metres, y up, a man faces +z at yaw 0, his right hand is at -x."""
import json, math, os, struct
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
V = np.array


def unit(v):
    v = np.asarray(v, float)
    n = np.linalg.norm(v)
    return v / n if n > 1e-9 else v


def rx(d):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return V([[1, 0, 0], [0, c, -s], [0, s, c]], float)


def ry(d):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return V([[c, 0, s], [0, 1, 0], [-s, 0, c]], float)


def rz(d):
    a = math.radians(d); c, s = math.cos(a), math.sin(a)
    return V([[c, -s, 0], [s, c, 0], [0, 0, 1]], float)


def axis(ax, d):
    x, y, z = unit(ax); a = math.radians(d); c, s = math.cos(a), math.sin(a); t = 1 - c
    return V([[t*x*x+c, t*x*y-s*z, t*x*z+s*y], [t*x*y+s*z, t*y*y+c, t*y*z-s*x], [t*x*z-s*y, t*y*z+s*x, t*z*z+c]])


def arc(a, b, side=(1, 0, 0)):
    """The shortest turn that takes direction a to direction b."""
    a, b = unit(a), unit(b)
    c = float(np.dot(a, b)); ax = np.cross(a, b)
    if np.linalg.norm(ax) < 1e-6:
        return np.eye(3) if c > 0 else axis(side, 180)
    return axis(ax, math.degrees(math.atan2(np.linalg.norm(ax), c)))


def T(p=(0, 0, 0), R=None):
    m = np.eye(4); m[:3, 3] = p
    if R is not None:
        m[:3, :3] = R
    return m


def about(p, R):
    """A turn R about the point p."""
    return T(p) @ T((0, 0, 0), R) @ T(-V(p, float))


def pt(m, p):
    return (m @ np.append(V(p, float), 1))[:3]


def lin(c):
    """'#rrggbb' (sRGB) -> linear rgb."""
    if isinstance(c, str):
        c = c.lstrip('#')
        c = [int(c[i:i+2], 16) / 255 for i in (0, 2, 4)]
        c = [x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c]
    return V(c[:3], float)


def mix(a, b, t):
    return lin(a) * (1 - t) + lin(b) * t


class Boxes:
    def __init__(self, seed=7):
        self.g = {}
        self.rng = np.random.default_rng(seed)

    def rows(self, rows, group='solid'):
        self.g.setdefault(group, []).append(np.asarray(rows, np.float32).reshape(-1, 20))

    def box(self, at, size, color, R=None, group='solid', a=1.0, glow=0.0, rough=0.85, metal=0.0, edge=0.25, m=None):
        R = np.eye(3) if R is None else R
        M = T(at, R @ np.diag(V(size, float)))
        if m is not None:
            M = m @ M
        self.rows(np.concatenate([M[:3].ravel(), lin(color), [a, glow, rough, metal, edge]]), group)

    def bar(self, a, b, w, color, d=None, **k):
        """A beam from a to b, w thick (d deep)."""
        a, b = V(a, float), V(b, float)
        self.box((a + b) / 2, (w, np.linalg.norm(b - a), d or w), color, R=arc((0, 1, 0), b - a), **k)

    def cells(self, P, s, color, m=None, group='solid', a=1.0, glow=0.0, rough=0.85, metal=0.0, edge=0.18, R=None, jitter=0.05):
        """Cubes of side s (or a size each) at the points P, a colour for all or one each (linear)."""
        P = np.asarray(P, float).reshape(-1, 3); n = len(P)
        if n == 0:
            return
        C = np.broadcast_to(lin(color) if isinstance(color, str) or np.ndim(color) == 1 else np.asarray(color, float), (n, 3)).copy()
        C *= (1 + jitter * (self.rng.random((n, 1)) * 2 - 1))
        S = np.broadcast_to(np.asarray(s, float).reshape(-1, 1) if np.ndim(s) == 1 and len(np.atleast_1d(s)) == n and n != 3 else np.asarray(s, float), (n, 3))
        m = np.eye(4) if m is None else m
        B = np.broadcast_to(np.eye(3) if R is None else R, (n, 3, 3))
        L = m[:3, :3] @ B * S[:, None, :]
        O = P @ m[:3, :3].T + m[:3, 3]
        rows = np.zeros((n, 20), np.float32)
        rows[:, [0, 1, 2]] = L[:, 0]; rows[:, 3] = O[:, 0]
        rows[:, [4, 5, 6]] = L[:, 1]; rows[:, 7] = O[:, 1]
        rows[:, [8, 9, 10]] = L[:, 2]; rows[:, 11] = O[:, 2]
        rows[:, 12:15] = C; rows[:, 15] = a
        rows[:, 16] = glow; rows[:, 17] = rough; rows[:, 18] = metal; rows[:, 19] = edge
        self.rows(rows, group)

    def drops(self, P, s, color, spin=True, group='solid', **k):
        """Loose little cubes, each turned its own way."""
        P = np.asarray(P, float).reshape(-1, 3)
        n = len(P)
        if n == 0:
            return
        q = self.rng.normal(size=(n, 4)); q /= np.linalg.norm(q, axis=1)[:, None]
        w, x, y, z = q.T
        R = np.stack([1-2*(y*y+z*z), 2*(x*y-z*w), 2*(x*z+y*w), 2*(x*y+z*w), 1-2*(x*x+z*z), 2*(y*z-x*w), 2*(x*z-y*w), 2*(y*z+x*w), 1-2*(x*x+y*y)], 1).reshape(n, 3, 3)
        self.cells(P, np.asarray(s, float), color, R=R if spin else None, group=group, **k)


class Vol:
    """A block of clay on a grid: put(mask, colour), cut(mask), then out(boxes, transform). Only what is seen is written."""
    def __init__(self, lo, hi, s):
        self.s = s; self.lo = V(lo, float)
        n = np.ceil((V(hi, float) - self.lo) / s - 1e-6).astype(int)
        self.x, self.y, self.z = np.meshgrid(*[self.lo[i] + (np.arange(n[i]) + 0.5) * s for i in range(3)], indexing='ij')
        self.on = np.zeros(n, bool)
        self.col = np.zeros((*n, 3), np.float32)
        self.look = np.zeros((*n, 4), np.float32); self.look[...] = (0, 0.85, 0, 0.18)

    def put(self, mask, color, glow=0.0, rough=0.85, metal=0.0, edge=0.18):
        mask = np.broadcast_to(mask, self.on.shape)
        self.on |= mask
        self.paint(mask, color, glow, rough, metal, edge)

    def paint(self, mask, color, glow=0.0, rough=0.85, metal=0.0, edge=0.18):
        mask = np.broadcast_to(mask, self.on.shape) & self.on
        self.col[mask] = lin(color) if isinstance(color, str) or np.ndim(color) == 1 else np.asarray(color)[mask]
        self.look[mask] = (glow, rough, metal, edge)

    def shade(self, k):
        self.col *= np.broadcast_to(k, self.on.shape)[..., None].astype(np.float32)

    def cut(self, mask):
        self.on &= ~np.broadcast_to(mask, self.on.shape)

    def out(self, bx, m=None, only=None, group='solid', jitter=0.06, a=1.0, fill=1.0):
        on = self.on if only is None else self.on & only
        p = np.pad(on, 1)
        hid = p[:-2, 1:-1, 1:-1] & p[2:, 1:-1, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, 1:-1, :-2] & p[1:-1, 1:-1, 2:]
        see = on & ~hid
        P = np.stack([self.x[see], self.y[see], self.z[see]], 1)
        n0 = len(bx.g.get(group, []))
        bx.cells(P, self.s * fill, self.col[see], m=m, group=group, a=a, jitter=jitter)
        if len(P):
            bx.g[group][n0][:, 16:20] = self.look[see]
        return len(P)


# ---------------------------------------------------------------------------------------------------------------- the men

PARTS = {p['name']: p for p in json.load(open(os.path.join(HERE, '../../data/body.json')))['parts']}
KIDS = {'head': 'torso', 'upperArmR': 'torso', 'forearmR': 'upperArmR', 'upperArmL': 'torso', 'forearmL': 'upperArmL',
        'thighR': 'torso', 'shinR': 'thighR', 'thighL': 'torso', 'shinL': 'thighL'}
PA = {k: V(v['pa'], float) for k, v in PARTS.items() if v['pa']}
CA = {k: V(v['ca'], float) for k, v in PARTS.items() if v['ca']}
HAND = V([0, -0.1815, 0.0])
SOLE = V([0, -0.22, 0.0])
ARM = (0.385, 0.374)
LEG = (0.44, 0.44)
BRIM = 0.165


class Man:
    """at: the middle of his trunk. yaw (where he faces), pitch (+ bows forward), roll (+ to his right side down).
    Then arm()/leg() by direction, reach()/step() to a point, look() for the head, drop() to set his lowest point on a height."""
    def __init__(self, at=(0, 1.1825, 0), yaw=0, pitch=0, roll=0, R=None):
        self.yawR = ry(yaw)
        self.B = {'torso': self.yawR @ rx(pitch) @ rz(roll) if R is None else R}
        self.O = {'torso': V(at, float)}
        self.x = {}
        self.head()
        for s in 'RL':
            sg = -1 if s == 'R' else 1
            self.arm(s, (sg * 0.16, -1, 0.02), (sg * 0.06, -1, 0.12))
            self.leg(s, (sg * 0.05, -1, 0), (0, -1, 0))

    def _put(self, name, B):
        par = KIDS[name]
        self.B[name] = B
        self.O[name] = self.O[par] + self.B[par] @ PA[name] - B @ CA[name]

    def joint(self, name):
        return self.O[KIDS[name]] + self.B[KIDS[name]] @ PA[name]

    def _limb(self, a, b, d1, d2, frame, tw1, tw2):
        F = {'body': self.B['torso'], 'face': self.yawR, 'world': np.eye(3)}[frame]
        d1, d2 = F @ unit(d1), F @ unit(d2)
        B0 = self.B['torso']
        B1 = arc(-B0[:, 1], d1, B0[:, 0]) @ B0
        B1 = axis(d1, tw1) @ B1
        self._put(a, B1)
        B2 = arc(-B1[:, 1], d2, B1[:, 0]) @ B1
        self._put(b, axis(d2, tw2) @ B2)

    def arm(self, s, up, fore=None, frame='body', tw=0, twf=0):
        self._limb('upperArm' + s, 'forearm' + s, up, up if fore is None else fore, frame, tw, twf); return self

    def leg(self, s, up, shin=None, frame='body', tw=0, twf=0):
        self._limb('thigh' + s, 'shin' + s, up, up if shin is None else shin, frame, tw, twf); return self

    def _ik(self, root, goal, l1, l2, pole):
        d = V(goal, float) - root; L = np.linalg.norm(d); u = unit(d)
        L = min(max(L, abs(l1 - l2) + 0.02), (l1 + l2) * 0.999)
        c = (l1*l1 + L*L - l2*l2) / (2*l1*L); s = math.sqrt(max(0, 1 - c*c))
        p = V(pole, float); p = unit(p - u * np.dot(p, u))
        k = root + (u * c + p * s) * l1
        return k - root, root + u * L - k

    def reach(self, s, goal, pole=(0, -1, 0), tw=0, twf=0):
        """His hand to a point of the world; pole: where the elbow goes (world)."""
        d1, d2 = self._ik(self.joint('upperArm' + s), goal, *ARM, pole)
        return self.arm(s, d1, d2, 'world', tw, twf)

    def step(self, s, goal, pole=None, tw=0, twf=0):
        """The middle of his sole to a point of the world; pole: where the knee goes (world; his front if not said)."""
        d1, d2 = self._ik(self.joint('thigh' + s), goal, *LEG, self.yawR[:, 2] if pole is None else pole)
        return self.leg(s, d1, d2, 'world', tw, twf)

    def head(self, yaw=0, pitch=0, roll=0):
        self._put('head', self.B['torso'] @ ry(yaw) @ rx(pitch) @ rz(roll)); return self

    def look(self, at, roll=0, most=75):
        """His face to a point, as far as a neck turns."""
        for _ in range(2):
            p = self.O.get('head', self.O['torso'])
            z = unit(V(at, float) - p); z0 = self.B['torso'][:, 2]
            ang = math.degrees(math.acos(max(-1, min(1, float(np.dot(z, z0))))))
            if ang > most:
                z = axis(np.cross(z0, z), most) @ z0
            up = self.B['torso'][:, 1]
            x = unit(np.cross(up, z)); y = np.cross(z, x)
            self._put('head', np.stack([x, y, z], 1) @ rz(roll))
        return self

    def hand(self, s):
        return self.O['forearm' + s] + self.B['forearm' + s] @ HAND

    def sole(self, s):
        return self.O['shin' + s] + self.B['shin' + s] @ SOLE

    def move(self, d):
        for k in self.O:
            self.O[k] = self.O[k] + V(d, float)
        return self

    def turn(self, m):
        """The whole man carried by a transform."""
        for k in self.O:
            self.O[k] = pt(m, self.O[k]); self.B[k] = m[:3, :3] @ self.B[k]
        self.yawR = m[:3, :3] @ self.yawR
        return self

    def low(self):
        lo = 9e9
        for k, B in self.B.items():
            h = V(PARTS[k]['dims'], float) * 0.055 / 2
            lo = min(lo, self.O[k][1] - np.abs(B[1]) @ h)
        return lo

    def drop(self, y=0.0):
        return self.move((0, y - self.low(), 0))

    def xf(self, k):
        return T(self.O[k], self.B[k])

    def say(self, **k):
        """hat: 'on' | 'none' | 4x4 (the hat in the frame of a head), wand: 'hand' | 'none' | 4x4, mood (1 shut, 2 hurt, 4 cry), talk 0-3, face [ids], stands, glow."""
        self.x.update(k); return self

    def data(self):
        d = {'parts': {k: self.xf(k)[:3].ravel().tolist() for k in self.B}}
        for k, v in self.x.items():
            d[k] = v[:3].ravel().tolist() if isinstance(v, np.ndarray) else v
        return d


def hat_at(p, R=None):
    """A hat off its head: the middle of its brim at p."""
    return T(p, R) @ T((0, -BRIM, 0))


# ---------------------------------------------------------------------------------------------------------------- a picture

class Shot:
    def __init__(self, name, map_, cam, to, fov=40, players=2, **cam_more):
        self.name = name; self.map = map_; self.players = players
        self.cam = dict(at=[float(x) for x in cam], to=[float(x) for x in to], fov=fov, **cam_more)
        self.b = Boxes(sum(map(ord, name)))
        self.men = [None] * players
        self.lights = []; self.hide = []; self.hide_named = []; self.frames = 6

    def light(self, at, color, energy, rng=6.0, to=None, **k):
        self.lights.append(dict(type='spot' if to is not None else 'omni', at=[float(x) for x in at], color=color, energy=energy, range=rng,
                                **({'to': [float(x) for x in to]} if to is not None else {}), **k))

    def save(self, out):
        order = [g for g in self.b.g if not g.startswith('clear')] + [g for g in self.b.g if g.startswith('clear')]
        blob = b''; groups = []
        for g in order:
            rows = np.concatenate(self.b.g[g]).astype(np.float32)
            if g.startswith('clear'):          # far ones first
                eye = V(self.cam['at'])
                d = np.linalg.norm(rows[:, [3, 7, 11]] - eye, axis=1)
                rows = rows[np.argsort(-d)]
            groups.append(dict(n=len(rows), clear=g.startswith('clear'), shadow='nosh' not in g))
            blob += rows.tobytes()
        d = dict(name=self.name, map=self.map, players=self.players, cam=self.cam, frames=self.frames, groups=groups, lights=self.lights,
                 hide=self.hide, hide_named=self.hide_named, wiz=[m.data() if m else None for m in self.men])
        json.dump(d, open(os.path.join(out, self.name + '.json'), 'w'))
        open(os.path.join(out, self.name + '.bin'), 'wb').write(blob)
        return sum(g['n'] for g in groups)
