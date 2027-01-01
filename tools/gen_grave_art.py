"""The graveyard's stone and bones, sculpted once into voxels: art/voxel/grave_things.json (scripts/ordan/maps/grave_art.gd reads it).
  python3 tools/gen_grave_art.py

The angel and its tomb are the ones of the drawing Guy accepted (31 Dec 2026); the bones are the casket's tenant's
(gen_furniture_more.py), jointed. Every part is solid through and through: what is deep inside is only written in bigger cells.
A part knows the lumps it breaks into (irregular: the nearest of a few uneven seeds) and each lump its hull, so that what flies is
what stood there. Metres, y up. part: {s, lo, n, i: int16 xyz, c: rgb, l: lump, k: 1 or 2 cells wide, w, f: the faces that are
seen of the whole and of a lump alone, lumps: [{c, v, h}]}."""
import base64, json, math, os
import numpy as np

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../art/voxel/grave_things.json')
PI = math.pi
MARBLE, MARBLE_L, MARBLE_D, LICHEN, DARK = '8d94a5', 'b3b9c7', '656c7e', '7d8a6e', '20222c'
SLATE, EDGE, WORN = '5d6178', '8a8b9e', 'b4b2b1'
BONE, BONE_D, INK = 'd9cba6', 'a8946c', '1d1a18'


def rgb(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float) if isinstance(c, str) else np.asarray(c, float)


def noise(x, y, z, k=1.0, seed=0):
    r = np.random.default_rng(seed); v = 0
    for i in range(5):
        a = r.normal(size=3); a = a / np.linalg.norm(a) * k * (1 + i * 0.7)
        v = v + np.sin(a[0] * x + a[1] * y + a[2] * z + r.random() * 6.28) / (1 + i * 0.5)
    return v / 2.6


def oct_(x, z, r):
    q = np.maximum(np.maximum(np.abs(x), np.abs(z)), (np.abs(x) + np.abs(z)) / math.sqrt(2))
    return q <= r * math.cos(PI / 8)


class Vol:
    def __init__(self, lo, hi, s):
        self.s = s; self.lo = np.array(lo, float)
        n = np.ceil((np.array(hi, float) - self.lo) / s - 1e-6).astype(int)
        self.x, self.y, self.z = np.meshgrid(*[self.lo[i] + (np.arange(n[i]) + 0.5) * s for i in range(3)], indexing='ij')
        self.on = np.zeros(n, bool); self.col = np.zeros((*n, 3)); self.lump = np.zeros(n, int)

    def put(self, m, c):
        m = np.broadcast_to(m, self.on.shape); self.on |= m; self.col[m] = rgb(c)

    def paint(self, m, c):
        self.col[np.broadcast_to(m, self.on.shape) & self.on] = rgb(c)

    def cut(self, m):
        self.on &= ~np.broadcast_to(m, self.on.shape)

    def seg(self, a, c, r0, r1):
        a, c = np.array(a, float), np.array(c, float); d = c - a
        t = np.clip(((self.x - a[0]) * d[0] + (self.y - a[1]) * d[1] + (self.z - a[2]) * d[2]) / np.dot(d, d), 0, 1)
        return np.sqrt((self.x - a[0] - d[0] * t) ** 2 + (self.y - a[1] - d[1] * t) ** 2 + (self.z - a[2] - d[2] * t) ** 2) < r0 + (r1 - r0) * t

    def ell(self, c, r):
        return ((self.x - c[0]) / r[0]) ** 2 + ((self.y - c[1]) / r[1]) ** 2 + ((self.z - c[2]) / r[2]) ** 2 < 1

    def weather(self, seed=0, moss=0.66):
        n = noise(self.x, self.y, self.z, 5, seed)
        self.col *= (1 + 0.10 * n)[..., None]
        self.paint(noise(self.x, self.y, self.z, 7, seed + 7) > moss, LICHEN)

    def split(self, where, seeds, base=0, squash=(1, 1, 1), rough=0.05, rs=3):
        """The cells of `where` go each to the nearest seed, along an uneven edge."""
        where = where & self.on; best = np.full(self.on.shape, 1e9)
        for i, p in enumerate(seeds):
            w = p[3] if len(p) > 3 else 0.0
            d = np.sqrt(((self.x - p[0]) * squash[0]) ** 2 + ((self.y - p[1]) * squash[1]) ** 2 + ((self.z - p[2]) * squash[2]) ** 2) - w
            d = d + rough * noise(self.x, self.y, self.z, 14, rs + i)
            m = where & (d < best); best[m] = d[m]; self.lump[m] = base + i

    def whole(self, c):
        """What touches nothing of the rest, not even by a corner (a fingertip between two rows of cells), is joined to it."""
        todo = {tuple(q) for q in np.argwhere(self.on).tolist()}; lots = []
        while todo:
            lot = [todo.pop()]
            for i, j, k in lot:
                near = {(i + a, j + b, k + d) for a in (-1, 0, 1) for b in (-1, 0, 1) for d in (-1, 0, 1)} & todo
                todo -= near; lot += near
            lots.append(np.array(lot))
        lots.sort(key=len); body = lots.pop()
        for lot in reversed(lots):
            d = ((lot[:, None] - body[None]) ** 2).sum(-1); a, b = np.unravel_index(d.argmin(), d.shape); a, b = lot[a], body[b]
            n = int(np.abs(b - a).max())
            for t in range(1, n):
                q = tuple(np.round(a + (b - a) * t / n).astype(int)); self.on[q] = True; self.col[q] = rgb(c)
            body = np.concatenate([body, lot])

    def part(self, only=None, jitter=0.05, seed=1):
        on = self.on if only is None else self.on & only
        near = lambda a: np.pad(a, 1)
        def eroded(a):
            p = near(a)
            return a & p[:-2, 1:-1, 1:-1] & p[2:, 1:-1, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, 1:-1, :-2] & p[1:-1, 1:-1, 2:]
        deep = eroded(on); r = np.random.default_rng(seed); one = on.copy(); I, C, L, K = [], [], [], []
        nx, ny, nz = [n // 2 * 2 for n in on.shape]
        blk = lambda a: a[:nx, :ny, :nz].reshape(nx // 2, 2, ny // 2, 2, nz // 2, 2)
        full = blk(deep).all(axis=(1, 3, 5)); lm = blk(self.lump); same = (lm.max(axis=(1, 3, 5)) == lm.min(axis=(1, 3, 5)))
        for i, j, k in np.argwhere(full & same):
            i, j, k = i * 2, j * 2, k * 2; one[i:i + 2, j:j + 2, k:k + 2] = False
            I.append((i, j, k)); C.append(self.col[i, j, k]); L.append(self.lump[i, j, k]); K.append(2)
        for i, j, k in np.argwhere(one):
            I.append((i, j, k)); C.append(self.col[i, j, k]); L.append(self.lump[i, j, k]); K.append(1)
        # Which of a cell's six faces are seen: in the whole part (bits 0-5 of w), and once its lump lies alone (of f).
        big = np.pad(np.where(on, self.lump, -1), 1, constant_values=-1); W, F = [], []
        for (i, j, k), w in zip(I, K):
            a, b_, c = i + 1, j + 1, k + 1; me = big[a, b_, c]; whole = alone = 0
            for n, side in enumerate((big[a - 1, b_:b_ + w, c:c + w], big[a + w, b_:b_ + w, c:c + w], big[a:a + w, b_ - 1, c:c + w], big[a:a + w, b_ + w, c:c + w], big[a:a + w, b_:b_ + w, c - 1], big[a:a + w, b_:b_ + w, c + w])):
                whole |= int((side < 0).any()) << n; alone |= int((side != me).any()) << n
            W.append(whole); F.append(alone)
        W, F = np.array(W, np.uint8), np.array(F, np.uint8)
        I = np.array(I, np.int16); C = np.clip(np.array(C) * (1 + jitter * (r.random((len(I), 1)) * 2 - 1)), 0, 255).astype(np.uint8); L = np.array(L); K = np.array(K, np.uint8)
        names = sorted(set(L.tolist())); back = {n: i for i, n in enumerate(names)}
        dirs = np.array([(a, b, c) for a in (-1, 0, 1) for b in (-1, 0, 1) for c in (-1, 0, 1) if (a, b, c) != (0, 0, 0)], float)
        lumps = []
        for n in names:
            sel = L == n; lo = self.lo + I[sel] * self.s; w = K[sel][:, None] * self.s
            vol = float((w[:, 0] ** 3).sum()); mid = ((lo + w / 2) * (w ** 3)).sum(0) / vol
            pts = []
            for d in dirs:
                corner = lo + w * (d > 0); q = corner[np.argmax(corner @ d)]
                if not any(np.allclose(q, p, atol=1e-6) for p in pts):
                    pts.append(q)
            lumps.append({'n': int(n), 'c': [round(float(v), 4) for v in mid], 'v': round(vol * 1000, 2), 'h': [round(float(v), 3) for p in pts for v in p]})
        b = lambda a: base64.b64encode(a.tobytes()).decode()
        return {'s': self.s, 'lo': [round(float(v), 4) for v in self.lo], 'n': len(I), 'i': b(I.astype('<i2')), 'c': b(C), 'l': b(np.array([back[v] for v in L.tolist()], np.uint8)), 'k': b(K), 'w': b(W), 'f': b(F), 'lumps': lumps}


# ------------------------------------------------------------------------------------------------ the angel on its tomb

H = 1.30; R = 1.12; W = 2 * R * math.tan(PI / 8) * 0.96


def tomb():
    out = {}
    z0 = R * 0.955
    v = Vol((-W / 2, 0.08, z0 - 0.11), (W / 2, H - 0.12, z0 + 0.03), 0.045)
    v.put(v.z < 99, MARBLE); v.paint(v.z < z0 - 0.06, '4b5061')
    fr = (np.abs(v.x) > W / 2 - 0.09) | (v.y < 0.20) | (v.y > H - 0.24)
    v.cut(~fr & (v.z > z0 - 0.01))
    v.paint(~fr & (np.hypot(v.x, v.y - 0.72) < 0.17) & (np.hypot(v.x - 0.05, v.y - 0.74) > 0.14) & (v.z > z0 - 0.06), MARBLE_L)
    v.weather(2)
    # The hole somebody makes: ragged, as wide as a man. Its stone is the first ten lumps; the frame left standing the others.
    hole = np.hypot(v.x * 1.02, (v.y - 0.66) * 0.86) < 0.385 + 0.05 * noise(v.x, v.y, 0 * v.z, 16, 5)
    v.split(~hole, [(-0.4, 0.3, z0), (0.4, 0.25, z0), (-0.4, 1.0, z0), (0.38, 1.05, z0)], 10)
    v.split(hole, [(0.02, 0.70, z0, 0.05), (-0.22, 0.55, z0), (0.24, 0.50, z0, 0.03), (-0.19, 0.88, z0, 0.02), (0.2, 0.86, z0), (0.0, 0.40, z0), (0.04, 1.01, z0), (-0.31, 0.72, z0), (0.33, 0.70, z0), (-0.09, 0.63, z0)], 0, rough=0.035)
    out['slab'] = v.part()
    v = Vol((-0.09, 0.0, R), (0.09, H, R + 0.17), 0.045)
    v.put(v.y < 99, MARBLE_L); v.cut((np.abs(v.x) > 0.05) & (v.y > 0.3) & (v.y < H - 0.3)); v.weather(3); out['post'] = v.part()
    v = Vol((-R - 0.35, 0, -R - 0.35), (R + 0.35, 0.10, R + 0.35), 0.05)
    v.put(oct_(v.x, v.z, R + 0.34), MARBLE_D); v.weather(3); v.cut(oct_(v.x, v.z, R - 0.04) & (v.y > 0.05)); v.paint(oct_(v.x, v.z, R - 0.04), DARK); out['base'] = v.part()
    v = Vol((-R - 0.25, -0.13, -R - 0.25), (R + 0.25, 0.06, R + 0.25), 0.05)
    v.put(oct_(v.x, v.z, R + 0.20), MARBLE_L); v.cut(oct_(v.x, v.z, R - 0.10) & (v.y < -0.02)); v.paint(v.y < -0.06, MARBLE); v.weather(4)
    v.split(v.y < 99, [(-0.7, 0, -0.6), (0.6, 0, -0.7), (0.1, 0, 0.1, 0.1), (-0.8, 0, 0.6), (0.7, 0, 0.7)]); out['lid'] = v.part()
    return out


def angel():
    s = 0.05
    v = Vol((-2.25, 0, -0.75), (2.25, 3.75, 0.75), s); x, y, z = v.x, v.y, v.z; ang = np.arctan2(z, x)
    wing = np.zeros(v.on.shape, bool)
    for sg in (-1, 1):
        u = sg * x; rise = 2.35 + 1.05 * np.sin(np.clip(u / 2.1, 0, 1) * PI * 0.62); zc = -0.30 - 0.16 * np.clip(u / 2.1, 0, 1)
        for row, (ln, back, colr) in enumerate([(1.95, 0.06, MARBLE_D), (1.25, 0.0, MARBLE), (0.62, -0.06, MARBLE_L)]):
            n = (4, 4, 3)[row]; fw = n * s; iu = np.floor(u / s + 0.01); k = np.floor(iu / n); f = (iu - k * n + 0.5) / n; uc = (k + 0.5) * fw
            top_ = 2.35 + 1.05 * np.sin(np.clip(uc / 2.1, 0, 1) * PI * 0.62)
            L = ln * (0.62 + 0.38 * np.sin(np.clip(uc / 2.1, 0, 1) * PI * 0.85 + 0.35)) + 0.10 * (k % 2); tip = np.abs(f - 0.5) * 0.30
            m = (u > 0.10) & (u < 2.1) & (y < rise) & (y > top_ - L + tip) & (np.abs(z - zc + back) < 0.055)
            v.put(m, colr); v.paint(m & (iu - k * n == 0), '6a7082' if row == 0 else MARBLE_D); wing |= m
        m = (u > 0.05) & (u < 2.12) & (np.abs(y - rise) < 0.085) & (np.abs(z - zc) < 0.12); v.put(m, MARBLE_L); wing |= m
    rad = 0.30 + 0.24 * np.clip((1.5 - y) / 1.5, 0, 1) ** 1.3; wave = np.sin(ang * 9 + 0.7 * np.sin(y * 2)); fold = 0.055 * wave
    gown = (np.hypot(x, z * 1.12) < rad + fold * np.clip((1.75 - y) / 1.2, 0, 1)) & (y < 1.95)
    body = gown.copy(); v.put(gown, MARBLE); v.paint(gown & (wave < -0.45) & (y < 1.7), MARBLE_D); v.paint(gown & (wave > 0.75) & (y < 1.7), MARBLE_L)
    def add(m, c):
        nonlocal body
        v.put(m, c); body |= m
    add(v.ell((0, 2.15, 0), (0.37, 0.50, 0.25)), MARBLE); add((np.abs(y - 1.66) < 0.05) & (np.hypot(x, z * 1.12) < 0.36), MARBLE_L)
    for sg in (-1, 1):
        add(v.seg((sg * 0.38, 2.42, 0), (sg * 0.43, 1.92, 0.16), 0.13, 0.13), MARBLE); add(v.seg((sg * 0.43, 1.92, 0.16), (sg * 0.05, 2.12, 0.38), 0.14, 0.09), MARBLE)
        add((np.abs(x - sg * 0.38) < 0.13) & (y > 1.45) & (y < 1.95) & (np.abs(z - 0.18) < 0.10), MARBLE_D)
        add(v.seg((sg * 0.035, 2.08, 0.40), (sg * 0.03, 2.32, 0.43), 0.055, 0.035), MARBLE_L)
    add(v.seg((0, 2.5, 0), (0, 2.72, 0.02), 0.12, 0.11), MARBLE)
    v.weather(21)
    waist = 1.62 + 0.05 * noise(x, y, z, 9, 4)
    v.split(body & (y < waist), [(0, 0.5, 0.1), (0.05, 1.15, 0), (-0.35, 0.2, -0.2), (0.35, 0.25, -0.1)], 0, rough=0.09)
    v.split(body & (y >= waist), [(0.05, 1.8, 0), (-0.35, 2.2, 0.05), (0.33, 2.3, 0.05), (0, 2.35, 0.3, 0.05)], 10, rough=0.08)
    for sg, base in ((-1, 20), (1, 30)):
        v.split(wing & ~body & (x * sg > 0), [(sg * 0.35, 2.3, -.3), (sg * 0.55, 1.45, -.3), (sg * 1.0, 2.9, -.3, 0.05), (sg * 1.05, 2.1, -.3), (sg * 1.1, 1.3, -.3), (sg * 1.65, 3.0, -.3), (sg * 1.7, 2.2, -.3, 0.05), (sg * 1.65, 1.5, -.3), (sg * 0.3, 2.75, -.3)], base, rough=0.10)
    out = {'gown': v.part(body & (y < waist)), 'chest': v.part(body & (y >= waist)), 'wingl': v.part(wing & ~body & (x < 0)), 'wingr': v.part(wing & ~body & (x > 0))}
    v = Vol((-0.35, -0.45, -0.40), (0.35, 0.50, 0.35), 0.025); x, y, z = v.x, v.y, v.z
    e = lambda c, r: v.ell(c, r)
    # Her hair, parted in the middle, and a knot of it on the crown: whole from above too, when she comes down head first.
    v.put(e((0, 0.04, -0.05), (0.26, 0.31, 0.26)), '8189a0')
    v.put(e((0, 0.345, -0.10), (0.115, 0.095, 0.115)), '8189a0')
    lock = np.sin(np.arctan2(z + 0.10, np.abs(x) + 0.02) * 11 + 9 * y) > 0.35
    v.paint(lock, MARBLE); v.paint((np.abs(x) < 0.0126) & (y > 0.1) & (z > -0.02), MARBLE_D)
    v.put((np.abs(np.abs(x) - 0.20) < 0.07) & (y < 0.05) & (y > -0.36) & (np.abs(z + 0.06) < 0.12), MARBLE_D)
    v.put(e((0, 0, 0.04), (0.195, 0.255, 0.20)), MARBLE_L)
    v.put(v.seg((0, 0.07, 0.225), (0, -0.05, 0.285), 0.022, 0.038), MARBLE_L)
    v.put((np.abs(y - 0.085 + 0.25 * np.abs(np.abs(x) - 0.09)) < 0.018) & (np.abs(np.abs(x) - 0.095) < 0.065) & (z > 0.14) & (z < 0.232), MARBLE)
    v.put(e((0.09, 0.03, 0.19), (0.05, 0.03, 0.045)) | e((-0.09, 0.03, 0.19), (0.05, 0.03, 0.045)), MARBLE_L)
    v.paint((np.abs(y - 0.017) < 0.013) & (np.abs(np.abs(x) - 0.09) < 0.05) & (z > 0.13), '4c5262')
    v.put(e((0, -0.115, 0.205), (0.06, 0.026, 0.035)), MARBLE_L); v.paint((np.abs(y + 0.115) < 0.0126) & (np.abs(x) < 0.06) & (z > 0.12), '4c5262')
    v.put(e((0, -0.20, 0.17), (0.06, 0.05, 0.05)), MARBLE_L)
    v.put((np.abs(y - 0.20 - 0.12 * (0.1 - z)) < 0.022) & e((0, 0.04, -0.05), (0.285, 0.335, 0.285)), MARBLE_L)      # (a band in it, no ring that stands off)
    v.put(v.seg((0, -0.22, 0.0), (0, -0.40, -0.02), 0.10, 0.12), MARBLE)
    v.weather(9, 0.74); out['head'] = v.part()          # (its middle where the angel's head is: 0, 2.94, 0.06)
    return out


# --------------------------------------------------------------------------------------------------- the other tombs

def grave():
    """A founder's upright tomb, two metres high: a niche behind two thin panels, where somebody may stand."""
    s = 0.05
    v = Vol((-0.80, 0.0, -0.40), (0.80, 2.15, 0.40), s); x, y, z = v.x, v.y, v.z; ax = np.abs(x)
    v.put((y < 0.15) & (ax < 0.78) & (np.abs(z) < 0.40), SLATE); v.put((y >= 0.15) & (y < 0.25) & (ax < 0.72) & (np.abs(z) < 0.35), EDGE)
    v.put((y >= 0.25) & (y < 1.60) & (ax < 0.65) & (np.abs(z) < 0.30), '757a8f')
    v.put((ax > 0.50) & (ax < 0.70) & (y >= 0.25) & (y < 1.60) & (np.abs(z) < 0.35), EDGE)
    v.paint((ax > 0.50) & (np.abs(z) > 0.30) & (np.mod(np.floor(ax / s), 2) == 0) & (y > 0.40) & (y < 1.45), '666b81')
    v.put((ax > 0.47) & (ax < 0.74) & (np.abs(z) < 0.38) & ((np.abs(y - 0.325) < 0.075) | (np.abs(y - 1.50) < 0.075)), WORN)
    v.put((y >= 1.60) & (y < 1.72) & (ax < 0.76) & (np.abs(z) < 0.39), EDGE)
    top = (y >= 1.72) & (y < 2.12 - 0.50 * ax) & (ax < 0.68) & (np.abs(z) < 0.32); v.put(top, '7d8296')
    v.put(top & (y > 2.03 - 0.50 * ax), EDGE)
    v.put((ax < 0.46) & (y > 0.35) & (y < 1.52) & (np.abs(np.abs(z) - 0.30) < 0.04), '626780')
    face = np.abs(z) > 0.29
    v.put(((ax > 0.40) & (ax < 0.46) | (np.abs(np.abs(y - 0.93) - 0.56) < 0.03)) & (ax < 0.46) & (y > 0.33) & (y < 1.53) & (np.abs(np.abs(z) - 0.33) < 0.04), EDGE)
    moon = (np.hypot(x, y - 1.12) < 0.20) & (np.hypot(x - 0.07, y - 1.15) > 0.155); v.put(moon & (np.abs(np.abs(z) - 0.345) < 0.03), WORN)
    for sg in (-1, 1):
        for k in range(3):
            v.put((np.abs(y - 0.74 + 0.10 * k - 0.35 * (sg * x - 0.18)) < 0.028) & (sg * x > 0.03) & (sg * x < 0.32 - 0.07 * k) & (np.abs(np.abs(z) - 0.345) < 0.03), WORN)
    v.weather(31, 0.60); v.paint((noise(x, y, z, 6, 77) > 0.45) & (y < 0.55), '5f7057')
    niche = (ax < 0.45) & (y > 0.25) & (y < 1.68 + 0.10 * (ax < 0.25)) & (np.abs(z) < 0.20)
    v.cut(niche); v.paint((ax < 0.52) & (y > 0.2) & (y < 1.85) & (np.abs(z) < 0.26), '363a4a')
    # 0-7 the front, 8-15 the back, 16-21 the two jambs, 22-25 what was over his head, 26 the foot that stays.
    foot = y < 0.36 + 0.10 * noise(x, y, z, 9, 6)
    v.split(foot, [(0, 0.1, 0)], 26)
    panel = [(-0.02, 1.15, 0, 0.06), (-0.26, 0.86, 0), (0.24, 0.80, 0, 0.03), (-0.24, 1.42, 0), (0.25, 1.40, 0), (0.0, 0.52, 0, 0.02), (-0.32, 0.50, 0), (0.33, 0.52, 0)]
    for b, sg in ((0, 1), (8, -1)):
        v.split(~foot & (y < 1.60) & (ax < 0.50) & (z * sg > 0), [(p[0] * sg, p[1], 0.3 * sg) + tuple(p[3:]) for p in panel], b, squash=(1, 1, 0.3))
    for b, sg in ((16, -1), (19, 1)):
        v.split(~foot & (y < 1.60) & (ax >= 0.50) & (x * sg > 0), [(sg * 0.6, 0.6, 0), (sg * 0.6, 1.02, 0), (sg * 0.6, 1.45, 0)], b, squash=(0.6, 1, 0.6))
    v.split(y >= 1.60, [(-0.55, 1.7, 0), (0.55, 1.72, 0), (-0.08, 1.95, 0, 0.04), (0.12, 1.66, 0)], 22, squash=(1, 0.8, 0.5))
    return {'grave': v.part()}


# ----------------------------------------------------------------------------------------------------------- the bones

def bones():
    """As he stood: his feet at 0, his face to +z. Every long bone is two lumps: it snaps in the middle."""
    s = 0.022; out = {}
    def done(name, v, cut=None):
        v.whole(BONE)
        n = noise(v.x, v.y, v.z, 18, 3); v.col *= (1 + 0.09 * n)[..., None]; v.paint(noise(v.x, v.y, v.z, 11, 8) > 0.62, BONE_D)
        if cut is not None:
            v.split(v.y < 99, cut, rough=0.02)
        out[name] = v.part()
    for sg, sd in ((-1, 'l'), (1, 'r')):
        cx = sg * 0.12
        v = Vol((cx - 0.09, 0.44, -0.09), (cx + 0.09, 0.96, 0.09), s)
        v.put(v.seg((cx, 0.50, 0), (cx, 0.90, 0), 0.030, 0.030), BONE); v.put(v.ell((cx - 0.026, 0.49, 0), (0.036, 0.04, 0.042)) | v.ell((cx + 0.026, 0.49, 0), (0.036, 0.04, 0.042)), BONE)
        v.put(v.ell((cx - sg * 0.02, 0.90, 0), (0.044, 0.044, 0.044)), BONE); done('thigh' + sd, v, [(cx, 0.58, 0), (cx, 0.84, 0)])
        v = Vol((cx - 0.09, 0.0, -0.11), (cx + 0.09, 0.48, 0.20), s)
        v.put(v.seg((cx - 0.02, 0.10, 0), (cx - 0.02, 0.42, 0), 0.024, 0.028), BONE); v.put(v.seg((cx + 0.034, 0.10, -0.01), (cx + 0.034, 0.40, -0.01), 0.015, 0.015), BONE)
        v.put(v.ell((cx, 0.425, 0), (0.055, 0.03, 0.045)), BONE); v.put(v.ell((cx, 0.05, -0.035), (0.045, 0.045, 0.055)), BONE)
        for k in range(3):
            v.put(v.seg((cx + (k - 1) * 0.026, 0.045, 0.0), (cx + (k - 1) * 0.036, 0.018, 0.16), 0.016, 0.013), BONE)
        done('shin' + sd, v, [(cx, 0.1, 0.05), (cx, 0.36, 0)])
        v = Vol((min(sg * 0.18, sg * 0.36), 1.02, -0.08), (max(sg * 0.18, sg * 0.36), 1.48, 0.08), s)
        v.put(v.seg((sg * 0.24, 1.41, 0), (sg * 0.29, 1.10, 0), 0.026, 0.023), BONE); v.put(v.ell((sg * 0.235, 1.42, 0), (0.044, 0.044, 0.044)), BONE); v.put(v.ell((sg * 0.29, 1.09, 0), (0.046, 0.034, 0.034)), BONE)
        done('upper' + sd, v, [(sg * 0.24, 1.38, 0), (sg * 0.29, 1.12, 0)])
        v = Vol((min(sg * 0.22, sg * 0.40), 0.62, -0.06), (max(sg * 0.22, sg * 0.40), 1.10, 0.08), s)
        v.put(v.seg((sg * 0.285, 1.05, 0), (sg * 0.290, 0.85, 0.01), 0.020, 0.017), BONE); v.put(v.seg((sg * 0.325, 1.05, 0), (sg * 0.320, 0.85, 0.01), 0.016, 0.018), BONE)
        v.put(v.ell((sg * 0.305, 0.815, 0.01), (0.044, 0.035, 0.026)), BONE)
        for k in range(4):
            v.put(v.seg((sg * (0.278 + 0.018 * k), 0.80, 0.01), (sg * (0.262 + 0.029 * k), 0.655 + 0.012 * abs(k - 1.6), 0.03), 0.013, 0.011), BONE)
        v.put(v.seg((sg * 0.27, 0.81, 0.02), (sg * 0.235, 0.735, 0.045), 0.013, 0.011), BONE)
        done('fore' + sd, v, [(sg * 0.3, 0.74, 0), (sg * 0.3, 1.0, 0)])
    v = Vol((-0.22, 0.84, -0.12), (0.22, 1.06, 0.12), s); ax = np.abs(v.x)
    v.put(v.ell((0.10, 0.96, -0.01), (0.10, 0.09, 0.055)) | v.ell((-0.10, 0.96, -0.01), (0.10, 0.09, 0.055)), BONE); v.put(v.ell((0, 0.96, -0.05), (0.06, 0.09, 0.04)), BONE)
    v.cut(np.hypot(ax - 0.085, v.y - 0.905) < 0.026); v.put(v.seg((-0.07, 0.885, 0.035), (0.07, 0.885, 0.035), 0.018, 0.018), BONE); done('hips', v)
    v = Vol((-0.24, 1.02, -0.13), (0.24, 1.56, 0.14), s); ax = np.abs(v.x)
    v.put((np.hypot(v.x, v.z + 0.05) < 0.030 + 0.010 * (np.mod(np.floor(v.y / s), 2) == 0)) & (v.y < 1.55), BONE)
    q = lambda k: (v.x / (0.185 * k)) ** 2 + ((v.y - 1.31) / 0.20) ** 2 + (v.z / (0.118 * k)) ** 2
    lay = np.mod(np.floor((v.y + 0.28 * ax - 0.10 * v.z) / s), 3) != 0
    v.put((q(1.0) < 1) & (q(0.80) >= 1) & lay & (v.y > 1.12), BONE); v.put((ax < 0.024) & (v.z > 0.075) & (v.z < 0.125) & (v.y > 1.19) & (v.y < 1.46), BONE)
    v.put(v.seg((-0.20, 1.45, 0.01), (0.20, 1.45, 0.01), 0.017, 0.017), BONE)
    v.paint((q(0.80) < 1) & (np.hypot(v.x, v.z + 0.05) > 0.042), BONE_D); done('ribs', v, [(0, 1.18, 0), (0, 1.42, 0)])
    v = Vol((-0.14, -0.15, -0.15), (0.14, 0.14, 0.15), 0.0155); x, y, z = v.x, v.y, v.z; ax = np.abs(x)
    v.put(v.ell((0, 0.02, -0.015), (0.106, 0.105, 0.128)), BONE); v.put((ax < 0.078 - 0.12 * np.clip(-0.05 - y, 0, 1)) & (y > -0.085) & (y < 0) & (z > -0.03) & (z < 0.098), BONE)
    v.put((ax < 0.092) & (ax > 0.045) & (np.abs(y + 0.018) < 0.017) & (z > 0) & (z < 0.105), BONE)
    v.cut((ax < 0.05) & (y < -0.085) & (z < 0.03))
    jaw = (y > -0.135) & (y < -0.093) & (ax < 0.066 - 0.5 * np.clip(-0.11 - y, 0, 1)) & (z > -0.03) & (z < 0.094) & ((ax > 0.034) | (z > 0.05)); v.put(jaw, BONE)
    v.put((ax > 0.05) & (ax < 0.07) & (y > -0.11) & (y < -0.02) & (np.abs(z + 0.015) < 0.017), BONE)
    eye = (np.hypot((ax - 0.042) * 1.0, (y + 0.003) * 1.1) < 0.029) & (z > 0.055); v.cut(eye & (z > 0.078)); v.paint(np.hypot(ax - 0.042, y + 0.003) < 0.036, 'b09c74')
    v.paint((np.hypot(ax - 0.042, y + 0.003) < 0.031) & (z > 0.04), INK)
    nose = (ax < 0.017 - 0.25 * (y + 0.05)) & (y > -0.062) & (y < -0.026) & (z > 0.07); v.cut(nose & (z > 0.088)); v.paint(nose, INK)
    v.paint((np.abs(y + 0.088) < 0.009) & (z > 0.06), INK); v.paint((y > -0.115) & (y < -0.062) & (z > 0.076) & (np.mod(np.floor(x / 0.0155), 3) == 0) & (ax < 0.06), '8d7a55')
    n = noise(x, y, z, 18, 3); v.col *= (1 + 0.07 * n)[..., None]; v.split(y < 99, [(0, 0.03, 0), (0, -0.14, 0.05)], rough=0.0); out['skull'] = v.part()     # (its own frame: the middle of the head, 1.62 up)
    return out


def main():
    parts = {**tomb(), **angel(), **grave(), **bones()}
    # The angel's outline from the front, 0.1 m a square (its shadow on the floor before it falls there).
    dark = np.zeros((38, 46), np.uint8)
    for k in ('gown', 'chest', 'wingl', 'wingr', 'head'):
        q = parts[k]; at = np.array(q['lo']) + (np.frombuffer(base64.b64decode(q['i']), '<i2').reshape(-1, 3) + 0.5) * q['s'] + (np.array([0, 2.94, 0.06]) if k == 'head' else 0)
        dark[np.clip((at[:, 1] / 0.1).astype(int), 0, 37), np.clip((at[:, 0] / 0.1 + 23).astype(int), 0, 45)] = 255
    parts['_shade'] = {'w': 46, 'h': 38, 'at': 0.1, 'px': base64.b64encode(dark.tobytes()).decode()}
    json.dump(parts, open(OUT, 'w'), separators=(',', ':'))
    for k, p in parts.items():
        if k[0] == '_':
            continue
        print('%-8s %6d cells %2d lumps %7.0f l' % (k, p['n'], len(p['lumps']), sum(l['v'] for l in p['lumps'])))
    print(sum(p.get('n', 0) for p in parts.values()), 'cells,', os.path.getsize(OUT) // 1024, 'KB')


if __name__ == '__main__':
    main()
