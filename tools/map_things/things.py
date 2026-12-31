"""The six things, in voxels (board.py), and what they throw about."""
from board import *

PI = math.pi


def noise(x, y, z, k=1.0, seed=0):
    """A soft lumpy noise in -1..1 out of a few sines (the same every time)."""
    r = np.random.default_rng(seed); v = 0
    for i in range(5):
        a = unit(r.normal(size=3)) * k * (1 + i * 0.7); v = v + np.sin(a[0] * x + a[1] * y + a[2] * z + r.random() * 6.28) / (1 + i * 0.5)
    return v / 2.6


def oct_(x, z, r):
    c = math.cos(PI / 8)
    q = np.maximum(np.maximum(np.abs(x), np.abs(z)), (np.abs(x) + np.abs(z)) / math.sqrt(2))
    return q <= r * c


# ------------------------------------------------------------------------------------------------------- water and dust

WHITE = 'f4fbff'; FOAM = 'd6ecfa'; BLUE = '7fb4dc'; DEEP = '3f74a8'


def streaks(b, P, D, L, w, col=None, glow=0.12, group='solid_nosh', a=1.0):
    """Long drops: at P, along D, L long, w thick."""
    P = np.asarray(P, float).reshape(-1, 3); n = len(P)
    D = np.asarray(D, float).reshape(-1, 3); D = np.broadcast_to(D, P.shape)
    L = np.broadcast_to(L, n); w = np.broadcast_to(w, n)
    R = np.stack([arc((0, 1, 0), d) for d in D]); S = np.stack([w, L, w], 1)
    if col is None:
        t = b.rng.random((n, 1)); C = lin(WHITE) * t + lin(FOAM) * (1 - t); k = b.rng.random(n) < 0.22; C[k] = lin(BLUE)
    else:
        C = np.broadcast_to(lin(col), (n, 3))
    b.cells(P, S, C, R=R, group=group, glow=glow, rough=0.25, jitter=0.04, edge=0.0, a=a)


def fall(b, p0, v0, t0, t1, n, spread=0.05, w=(0.03, 0.06), stretch=0.06, g=9.81, **k):
    """Water thrown from p0 at speed v0, seen between the times t0 and t1 (n streaks, a cone of spread)."""
    t = b.rng.uniform(t0, t1, n); v = V(v0, float) + b.rng.normal(size=(n, 3)) * spread * np.linalg.norm(v0)
    P = V(p0, float) + v * t[:, None]; P[:, 1] -= g / 2 * t * t
    D = v.copy(); D[:, 1] -= g * t
    sp = np.linalg.norm(D, axis=1)
    streaks(b, P, D, np.maximum(w[0], sp * stretch * b.rng.uniform(0.6, 1.4, n)), b.rng.uniform(w[0], w[1], n), **k)


def dust(b, at, size, n, color='b9b3a8', a=0.16, s=(0.12, 0.34), group='clear', glow=0.0):
    P = V(at, float) + b.rng.normal(size=(n, 3)) * V(size, float)
    P[:, 1] = np.abs(P[:, 1])
    b.drops(P, b.rng.uniform(s[0], s[1], (n, 1)) * np.ones(3), color, group=group, a=a, glow=glow, rough=1.0, edge=0.0)


def puddle(b, at, r, seed=1, color='26374f', y=0.012, n=1.0):
    rng = np.random.default_rng(seed)
    s = 0.09; k = int(r / s) + 2
    g = (np.mgrid[-k:k+1, -k:k+1].reshape(2, -1).T) * s
    q = np.hypot(g[:, 0], g[:, 1]); an = np.arctan2(g[:, 1], g[:, 0])
    w = r * (0.75 + 0.18 * np.sin(an * 3 + rng.random() * 6) + 0.12 * np.sin(an * 5 + rng.random() * 6))
    P = g[q < w]
    b.cells(np.stack([P[:, 0] + at[0], np.full(len(P), y + at[1]), P[:, 1] + at[2]], 1), (s, 0.012, s), color, group='solid_nosh', rough=0.06, metal=0.25, edge=0, jitter=0)


def grip_light(b, man, n=26):
    """Telekinesis has him: thin violet lines round the trunk and along the way he came (never air: no white, no swirls)."""
    B = man.B['torso']; o = man.O['torso']
    for i in range(n):
        a = i / n * 2 * PI
    for k, (h, r) in enumerate([(-0.12, 0.33), (0.2, 0.36)]):
        for i in range(16):
            a = i / 16 * 2 * PI
            p = o + B @ V([math.cos(a) * r, h, math.sin(a) * r * 0.8]); t = B @ V([-math.sin(a), 0, math.cos(a) * 0.8])
            b.box(p, (0.022, 0.115, 0.022), 'b06cff', R=arc((0, 1, 0), t), glow=2.6, group='solid_nosh', edge=0)


def flight_lines(b, man, back, n=9, L=(0.5, 1.3), color='c9a4ff', r=0.3, seed=2, gap=0.75):
    rng = np.random.default_rng(seed); back = unit(back); side = unit(np.cross(back, (0, 1, 0))); up = np.cross(side, back)
    for i in range(n):
        a = i / n * 2 * PI + rng.random() * 0.4; l = rng.uniform(*L)
        p = man.O['torso'] + (side * math.cos(a) + up * math.sin(a) * 0.8) * r * rng.uniform(0.7, 1.25) + back * (gap + rng.random() * 0.35)
        b.bar(p, p + back * l, 0.014, color, glow=1.5, group='solid_nosh', edge=0)


# ------------------------------------------------------------------------------------------------------- 1: the fountain

STONE = '8f8d98'; STONE_D = '6c6b78'; STONE_L = 'b3b0b6'; MOSS = '56704f'


def _stone(v, seed, k=6):
    n = noise(v.x, v.y, v.z, k, seed)
    v.shade(1 + 0.13 * n)


def pedestal(b, top=1.18, broken=False, m=None):
    v = Vol((-0.45, 0.06, -0.45), (0.45, 1.24, 0.45), 0.045)
    r = 0.20 + 0.10 * np.exp(-((v.y - 0.12) / 0.12) ** 2) + 0.09 * np.exp(-((v.y - top) / 0.10) ** 2) + 0.05 * np.exp(-((v.y - 0.72) / 0.05) ** 2)
    v.put(oct_(v.x, v.z, r) & (v.y < top), STONE)
    v.paint(np.abs(v.y - 0.72) < 0.03, STONE_L); v.paint(v.y > top - 0.08, STONE_L)
    v.paint((v.y < 0.5) & (noise(v.x, v.y, v.z, 9, 4) > 0.25), MOSS)
    if broken:
        v.cut(v.y > 0.80 + 0.16 * noise(v.x, 0 * v.y, v.z, 9, 8) + 0.35 * v.x)
        v.cut((np.hypot(v.x, v.z) < 0.09) & (v.y > 0.4))
    _stone(v, 11); v.out(b, m)


def bowl(b, m, knob=True, water=True, crack=False):
    """Its foot at the origin."""
    v = Vol((-0.80, 0, -0.80), (0.80, 0.42, 0.80), 0.045)
    q = np.hypot(v.x, v.z)
    outer = 0.24 + 0.50 * np.clip(v.y / 0.30, 0, 1) ** 0.62
    v.put((q < outer) & (v.y < 0.31), STONE)
    v.put((q < 0.79) & (q > 0.60) & (v.y > 0.245) & (v.y < 0.36), STONE_L)
    ang = np.arctan2(v.z, v.x)
    v.paint((v.y < 0.24) & (np.sin(ang * 12) > 0.55), STONE_D)
    v.cut((q < outer - 0.13) & (v.y > 0.12) & (v.y < 0.42) & (q < 0.62))
    if knob:
        v.put((q < 0.11) & (v.y < 0.36), STONE_L)
    if crack:
        v.cut((np.abs(v.z + 0.35 * v.x - 0.06 * np.sin(v.x * 20)) < 0.03) & (v.x > 0.2))
    _stone(v, 12); v.out(b, m)
    if water:
        b.cells([(x, 0.27, z) for x in np.arange(-0.55, 0.56, 0.11) for z in np.arange(-0.55, 0.56, 0.11) if math.hypot(x, z) < 0.6], (0.11, 0.02, 0.11), BLUE, m=m, group='solid_nosh', rough=0.05, metal=0.2, edge=0)


def knob(b, m):
    v = Vol((-0.17, -0.2, -0.17), (0.17, 0.17, 0.17), 0.038)
    v.put(v.x**2 + v.y**2 + v.z**2 < 0.152**2, STONE_L)
    v.put((np.hypot(v.x, v.z) < 0.075) & (v.y < -0.1), STONE)
    _stone(v, 13, 10); v.out(b, m)


def jet(b, y0=1.78, h=1.6):
    """The fountain as it plays: one strong straight jet, and its umbrella."""
    n = 210
    y = b.rng.uniform(y0, y0 + h, n); r = 0.035 + 0.05 * ((y - y0) / h) ** 2
    a = b.rng.random(n) * 6.28; q = np.sqrt(b.rng.random(n)) * r
    streaks(b, np.stack([np.cos(a) * q, y, np.sin(a) * q], 1), (0, 1, 0), b.rng.uniform(0.12, 0.34, n), b.rng.uniform(0.03, 0.05, n), glow=0.28)
    for i in range(20):
        a = i / 20 * 6.28 + 0.1; vh = 0.62 + 0.22 * (i % 3 == 0)
        fall(b, (0, y0 + h, 0), (math.cos(a) * vh, 0.9, math.sin(a) * vh), 0.0, 0.70 if vh < 0.7 else 0.78, 26, 0.05, (0.022, 0.04), 0.035, glow=0.22)


def column(b, h=3.1):
    """The pipe lets go: as thick as a man, torn and white, narrow at the foot, a crown that falls in sheets."""
    n = 2300
    y = h * b.rng.random(n) ** 0.85; t = y / h
    R = 0.17 + 0.27 * t ** 0.7 + 0.05 * np.sin(t * 17)
    a = b.rng.random(n) * 6.28; q = R * np.sqrt(b.rng.uniform(0.25, 1.0, n))
    lean = 0.06 * np.sin(t * 5)
    P = np.stack([np.cos(a) * q + lean, 0.1 + y, np.sin(a) * q], 1)
    D = np.stack([np.cos(a) * 0.12 * t, np.ones(n), np.sin(a) * 0.12 * t], 1)
    streaks(b, P, D, b.rng.uniform(0.14, 0.5, n), b.rng.uniform(0.035, 0.085, n), glow=0.34)
    for i in range(40):                                         # the crown: thrown out, then sheets coming down
        a = i / 46 * 6.28 + b.rng.random() * 0.1; out = b.rng.uniform(0.6, 1.55); up = b.rng.uniform(0.3, 2.0)
        fall(b, (math.cos(a) * 0.25, h - 0.05, math.sin(a) * 0.25), (math.cos(a) * out, up, math.sin(a) * out), 0.03, b.rng.uniform(0.35, 0.80), 34, 0.07, (0.025, 0.055), 0.045, glow=0.24)
    for i in range(16):                                         # ragged jets off its sides
        a = b.rng.random() * 6.28; y0 = b.rng.uniform(0.3, h * 0.8)
        fall(b, (math.cos(a) * 0.3, y0, math.sin(a) * 0.3), (math.cos(a) * 1.5, 1.6, math.sin(a) * 1.5), 0.02, 0.5, 14, 0.12, (0.025, 0.05), 0.045, glow=0.2)
    dust(b, (0, h * 0.95, 0), (0.55, 0.35, 0.55), 46, 'dcecf8', 0.10, (0.14, 0.4), glow=0.15)
    dust(b, (0, 0.5, 0), (0.7, 0.3, 0.7), 40, 'dcecf8', 0.10, (0.14, 0.36), glow=0.12)


def ring_wave(b, r=2.6, h=0.46):
    """A knee-high ring of water running outward: long wet strokes that climb its back, lean over and break white."""
    n = int(2 * PI * r * h / 0.0034); a = b.rng.random(n) * 6.28; f = b.rng.random(n) ** 0.85
    hh = h * (0.82 + 0.16 * np.sin(a * 7) + 0.12 * np.sin(a * 13 + 1))
    d = -0.42 * (1 - f) ** 2 + 0.20 * f ** 3 + b.rng.normal(size=n) * 0.018; y = hh * np.sin(f * PI / 2) + 0.02
    out = np.stack([np.cos(a), 0 * a, np.sin(a)], 1); P = out * (r + d)[:, None]; P[:, 1] = y
    D = out * (0.84 * (1 - f) + 0.60 * f ** 2)[:, None]; D[:, 1] = h * PI / 2 * np.cos(f * PI / 2) + 0.02
    k = np.clip((f - 0.35) / 0.5 + b.rng.normal(size=n) * 0.22, 0, 1)[:, None]
    C = lin('5d97c4') * (1 - k) + lin(WHITE) * k; low = (b.rng.random(n) < 0.3) & (f < 0.6); C[low] = lin(DEEP)
    R = np.stack([arc((0, 1, 0), unit(q)) for q in D]); w = b.rng.uniform(0.04, 0.075, n)
    b.cells(P, np.stack([w, b.rng.uniform(0.10, 0.22, n), w], 1), C, R=R, group='solid_nosh', glow=0.14, rough=0.2, jitter=0.03, edge=0)
    for i in range(int(2 * PI * r / 0.11)):                                    # what the crest throws
        q = b.rng.random() * 6.28; o = V([math.cos(q), 0, math.sin(q)])
        fall(b, o * (r + 0.18) + V([0, h * 0.9, 0]), o * b.rng.uniform(0.8, 1.9) + V([0, b.rng.uniform(0.5, 1.7), 0]), 0.02, 0.28, 4, 0.2, (0.025, 0.05), 0.03, glow=0.2)


PAGE = 'e6d8b4'; PAGE_D = 'c0ac80'; LEATHER = '6d2f27'; LEATHER_D = '46201c'; BRASS = 'c49156'; GOLD = 'f0c788'; INK = '14121a'
BW, BD, BH = 1.32, 1.72, 0.20


def _page_y(x):
    """The height of the open page over its cover, x out from the spine: it rises out of the fold and lies down to the edge."""
    return 0.055 + BH * np.clip(x / 0.16, 0, 1) ** 0.5 * (1 - 0.22 * np.clip(x / BW, 0, 1) ** 2)


def half_book(b, m, lines=True, seed=3, stamp=None, ink_wet=True):
    """Half the open folio: the spine along z at the origin, the page out to +x, facing up."""
    s = 0.04
    v = Vol((0, 0, -BD / 2 - 0.08), (BW + 0.08, 0.32, BD / 2 + 0.08), s)
    top = _page_y(v.x)
    v.put((v.y < 0.05), LEATHER)
    v.put((v.y >= 0.04) & (v.y < top) & (v.x < BW) & (np.abs(v.z) < BD / 2), PAGE)
    layer = (np.round(v.y / s).astype(int) % 2 == 0)
    side = (v.x > BW - s) | (np.abs(v.z) > BD / 2 - s)
    v.paint(side & layer & (v.y > 0.05) & (v.y < top - s), PAGE_D)
    cor = (v.x > BW - 0.16) & (np.abs(v.z) > BD / 2 - 0.16)
    v.paint((v.y < 0.05) & (v.x + np.abs(v.z) > BW + BD / 2 - 0.20), BRASS, metal=0.6, rough=0.35)
    v.out(b, m, jitter=0.03)
    # The writing: ruled lines of words, wet and black, no letter among them; a painted square where it begins.
    if lines:
        rng = np.random.default_rng(seed); z0 = -BD / 2 + 0.17
        for i in range(15):
            z = z0 + i * 0.098; x = 0.17
            if i < 3:
                x = 0.17 + 0.32
            while x < BW - 0.14:
                w = rng.uniform(0.05, 0.17); w = min(w, BW - 0.12 - x)
                if w > 0.03:
                    y = float(_page_y(V(x + w / 2)))
                    tl = math.degrees(math.atan2(float(_page_y(V(x + w)) - _page_y(V(x))), w))
                    b.box((x + w / 2, y + 0.006, z), (w, 0.012, 0.030), INK, R=rz(tl), m=m, rough=0.12 if ink_wet else 0.8, edge=0, group='solid_nosh')
                    if rng.random() < 0.4:
                        b.box((x + w * rng.random(), y + 0.006, z - 0.028), (0.016, 0.012, 0.03), INK, m=m, rough=0.12, edge=0, group='solid_nosh')
                x += w + rng.uniform(0.03, 0.05)
        b.box((0.30, float(_page_y(V(0.30))) + 0.006, z0 + 0.09), (0.25, 0.012, 0.25), '9c2f2a', m=m, rough=0.4, edge=0, group='solid_nosh')
        b.box((0.30, float(_page_y(V(0.30))) + 0.012, z0 + 0.09), (0.17, 0.012, 0.17), 'd9a441', m=m, R=ry(45), metal=0.5, rough=0.3, edge=0, group='solid_nosh')
        b.box((0.30, float(_page_y(V(0.30))) + 0.018, z0 + 0.09), (0.08, 0.012, 0.08), '2f5d7c', m=m, rough=0.4, edge=0, group='solid_nosh')
    if stamp is not None and len(stamp):
        s = 0.026
        key = np.unique(np.round(np.asarray(stamp) / s).astype(int), axis=0) * s
        key = key[(key[:, 0] > 0.03) & (key[:, 0] < BW - 0.01) & (np.abs(key[:, 1]) < BD / 2 - 0.01)]
        P = np.stack([key[:, 0], _page_y(key[:, 0]) + 0.016, key[:, 1]], 1)
        b.cells(P, (s, 0.012, s), INK, m=m, rough=0.10, edge=0, group='solid_nosh', jitter=0)


def spine(b, m):
    for z in np.arange(-BD / 2 - 0.04, BD / 2 + 0.05, 0.08):
        band = abs((z + 9.0) % 0.48 - 0.24) < 0.05
        b.box((0, -0.012, z), (0.17 if not band else 0.20, 0.075 if not band else 0.10, 0.082), LEATHER_D if not band else BRASS, m=m, metal=0.5 if band else 0, rough=0.4 if band else 0.8)


def oak_beam(b, m=None, crack=False):
    v = Vol((-0.12, 0, -1.55), (0.12, 0.17, 1.55), 0.04)
    v.put(v.y < 9, '5b3f2b')
    v.shade(1 + 0.16 * np.sin(v.x * 60 + np.sin(v.z * 3) * 2) * 0.6)
    if crack:
        v.cut(np.abs(v.z - 0.3 - 0.05 * np.sin(v.x * 40)) < 0.03)
    v.out(b, m)
    for z in (-1.42, 1.42):
        b.box((0, 0.085, z), (0.27, 0.20, 0.06), '30313d', m=m, metal=0.4, rough=0.5)


def ribbon(b, P, w=0.10):
    for p, q in zip(P[:-1], P[1:]):
        p, q = V(p, float), V(q, float); d = q - p; n = unit(np.cross(unit(d), (0, 0, 1) if abs(unit(d)[2]) < 0.9 else (1, 0, 0)))
        b.box((p + q) / 2, (w, np.linalg.norm(d) + 0.012, 0.012), 'b3202a', R=np.stack([np.cross(unit(d), n), unit(d), n], 1), rough=0.35, edge=0.1)


def leaf(b, at, R, k=1.0, col=PAGE, ink=True):
    m = T(at, R)
    b.box((0, 0, 0), (0.30 * k, 0.006, 0.40 * k), col, m=m, rough=0.9, edge=0.05)
    if ink:
        for i in range(6):
            b.box((-0.015 * k * (i % 3), 0.005, (-0.14 + i * 0.055) * k), ((0.20 + 0.03 * (i % 2)) * k, 0.004, 0.014 * k), INK, m=m, edge=0, group='solid_nosh')


# ------------------------------------------------------------------------------------------------------- 3: the block of ice

ICE = 'a9dcf2'; ICE_D = '4f9cc6'; SNOW = 'e4f1f8'; TIMBER = '6a4a36'


def timber(b, p, q, w=0.2):
    p, q = V(p, float), V(q, float); L = np.linalg.norm(q - p); R = arc((0, 1, 0), q - p); m = T(p, R)
    v = Vol((-w / 2, 0, -w / 2), (w / 2, L, w / 2), 0.05)
    v.put(np.hypot(v.x, v.z) < w * 0.56, TIMBER); v.shade(1 + 0.14 * np.sin(v.x * 70 + np.sin(v.y * 4) * 1.5))
    v.out(b, m)


def snow_on(b, p, q, n=16, w=0.12):
    p, q = V(p, float), V(q, float)
    for t in np.linspace(0.1, 0.97, n):
        if b.rng.random() < 0.8:
            b.box(p + (q - p) * t + V([0, 0.10, 0]), (w * b.rng.uniform(0.7, 1.2), 0.05, 0.17), SNOW, R=arc((0, 0, 1), unit(q - p)), edge=0.05)


def tripod(b, feet=None, top=(0, 4.45, 0)):
    top = V(top, float)
    feet = feet or [V([math.cos(a) * 1.75, 0, math.sin(a) * 1.75]) for a in (math.radians(20), math.radians(160), math.radians(270))]
    for f in feet:
        d = unit(top - f); timber(b, f, top + d * 0.45)
        snow_on(b, f, top)
        b.box(f + V([0, 0.03, 0]), (0.34, 0.10, 0.34), SNOW, edge=0.05)
    for y in (-0.08, 0.0, 0.08):
        for i in range(10):
            a = i / 10 * 6.28
            b.box(top + V([math.cos(a) * 0.17, y, math.sin(a) * 0.17]), (0.06, 0.055, 0.12), 'b59a6a', R=ry(-math.degrees(a)))
    return feet


def chain(b, p, q, w=0.05, col='4a4d5a', step=0.085):
    p, q = V(p, float), V(q, float); n = max(2, int(np.linalg.norm(q - p) / step)); R = arc((0, 1, 0), q - p)
    for i in range(n):
        c = p + (q - p) * (i + 0.5) / n
        s = (w, step * 1.15, w * 0.45) if i % 2 else (w * 0.45, step * 1.15, w)
        b.box(c, s, col, R=R, metal=0.7, rough=0.4)


BLOCK = V([1.2, 1.5, 1.2])


def ice_block(b, m, star=None, light=1.0, pieces=None):
    """Clear lake ice, its middle at the origin of m. star: where the white star sits (a point of the block's own)."""
    h = BLOCK / 2
    b.box((0, 0, 0), BLOCK, 'bfe9fb', m=m, group='clear', a=0.26, rough=0.04, metal=0.55, glow=0.10 * light, edge=0)
    b.box((0, 0, 0), BLOCK * 0.86, '9fdcf6', m=m, group='clear', a=0.10, rough=0.1, metal=0.3, glow=0.16 * light, edge=0)
    for sx in (-1, 1):                                                # frosted edges give it its shape
        for sz in (-1, 1):
            b.box((sx * h[0], 0, sz * h[2]), (0.045, BLOCK[1], 0.045), 'eaf7fd', m=m, glow=0.12 * light, rough=0.3, edge=0, group='solid_nosh')
        for sy in (-1, 1):
            b.box((sx * h[0], sy * h[1], 0), (0.045, 0.045, BLOCK[2]), 'eaf7fd', m=m, glow=0.12 * light, rough=0.3, edge=0, group='solid_nosh')
    for sz in (-1, 1):
        for sy in (-1, 1):
            b.box((0, sy * h[1], sz * h[2]), (BLOCK[0], 0.045, 0.045), 'eaf7fd', m=m, glow=0.12 * light, rough=0.3, edge=0, group='solid_nosh')
    rng = np.random.default_rng(4)
    b.cells(rng.uniform(-0.5, 0.5, (34, 3)) * BLOCK * 0.9, rng.uniform(0.012, 0.03, (34, 1)) * np.ones(3), 'f4fbff', m=m, glow=0.35, edge=0, group='solid_nosh')
    if star is not None:
        ice_star(b, m, V(star, float), 0.62)


def ice_star(b, m, c, R, n=17, seed=5, flat=0.6):
    """The white star of cracks: long arms that branch, and a crushed white heart."""
    rng = np.random.default_rng(seed)
    for i in range(n):
        a = i / n * 2 * PI + rng.uniform(-0.12, 0.12); r = R * rng.uniform(0.75, 1.25)
        d = unit(V([0.0, 0.0, 0.0]) + V([math.cos(a), math.sin(a), rng.uniform(-1, 1) * flat * 0.5]))
        p = c.copy(); w = 0.05; L = 0
        while L < r:
            st = rng.uniform(0.10, 0.2); d2 = unit(d + rng.normal(size=3) * 0.16); q = p + d2 * st
            if np.any(np.abs(q) > BLOCK / 2 * 0.99):
                q = np.clip(q, -BLOCK / 2 * 0.98, BLOCK / 2 * 0.98)
            if np.linalg.norm(q - p) < 0.02:
                break
            b.bar(p, q, w, 'ffffff', d=w * 0.5, m=m, glow=0.5, edge=0, group='solid_nosh')
            if rng.random() < 0.5 and L > 0.12:
                e = np.clip(q + unit(d2 + rng.normal(size=3) * 0.7) * 0.2, -BLOCK / 2 * 0.98, BLOCK / 2 * 0.98)
                b.bar(q, e, w * 0.55, 'ffffff', d=w * 0.3, m=m, glow=0.45, edge=0, group='solid_nosh')
            p = q; L += st; w = max(0.014, w * 0.86)
        for k in range(3):                       # rings, as glass has them
            rr = R * (0.28 + 0.24 * k)
            a2 = a + 2 * PI / n
            p1 = c + V([math.cos(a), math.sin(a), 0]) * rr; p2 = c + V([math.cos(a2), math.sin(a2), 0]) * rr
            if rng.random() < 0.7 and np.all(np.abs(p1) < BLOCK / 2) and np.all(np.abs(p2) < BLOCK / 2):
                b.bar(p1, p2, 0.016, 'ffffff', m=m, glow=0.4, edge=0, group='solid_nosh')
    P = c + rng.normal(size=(70, 3)) * V([0.085, 0.085, 0.05])
    b.drops(np.clip(P, -BLOCK / 2, BLOCK / 2), rng.uniform(0.02, 0.06, (70, 1)) * np.ones(3), 'ffffff', m=m, glow=0.5, edge=0, group='solid_nosh')


def tongs(b, top, gripL, gripR, open_=None):
    """Iron ice tongs from a ring at top to two points; open_: the arm that has slipped hangs to this point."""
    top = V(top, float); piv = top + V([0, -0.32, 0])
    b.box(top, (0.16, 0.05, 0.05), '3b3e4a', metal=0.7, rough=0.4); chain(b, top + V([0, 0.02, 0]), piv, 0.06)
    b.box(piv, (0.13, 0.13, 0.16), '2e303b', metal=0.7, rough=0.4)
    for g, s in ((V(gripL, float), -1), (V(gripR, float), 1)):
        k = V([g[0] + s * 0.20, (piv[1] + g[1]) / 2 + 0.12, g[2]])
        b.bar(piv, k, 0.085, '3b3e4a', metal=0.7, rough=0.4); b.bar(k, g + V([s * 0.16, -0.02, 0]), 0.085, '3b3e4a', metal=0.7, rough=0.4)
        b.bar(g + V([s * 0.18, -0.02, 0]), g - V([s * 0.05, 0.02, 0]), 0.06, '5a5e6c', metal=0.7, rough=0.35)


def lantern(b, at, k=1.0, glow=5.0):
    at = V(at, float)
    b.box(at, (0.17 * k, 0.24 * k, 0.17 * k), 'ffb964', glow=glow, edge=0, group='solid_nosh')
    for sx in (-1, 1):
        for sz in (-1, 1):
            b.box(at + V([sx, 0, sz]) * 0.095 * k, (0.03 * k, 0.28 * k, 0.03 * k), '2e303b', metal=0.5)
    for y in (-0.15, 0.15):
        b.box(at + V([0, y * k, 0]), (0.25 * k, 0.045 * k, 0.25 * k), '2e303b', metal=0.5)
    b.box(at + V([0, 0.20 * k, 0]), (0.12 * k, 0.07 * k, 0.12 * k), '2e303b', metal=0.5)


def slab(b, foot, yaw, lean, w, h, t=0.2, pour=True, seed=0, sink=0.12):
    """A slab of the lake's own floor on its edge: flat and broad, snow on what was its top, clean blue ice where it broke.
    foot: the middle of the edge it stands on; yaw: where its snowy face looks; lean: degrees back from upright."""
    rng = np.random.default_rng(seed); s = 0.075
    v = Vol((-w / 2 - s, 0, -t / 2), (w / 2 + s, h + s, t / 2 + 0.05), s)
    top = h * (0.90 + 0.10 * noise(v.x, 0 * v.y, 0 * v.z, 7, seed) - 0.16 * np.abs(v.x / w * 2 + rng.uniform(-0.6, 0.6)))
    wide = w / 2 * (1 - 0.10 * v.y / h + 0.05 * noise(0 * v.x, v.y, 0 * v.z, 8, seed + 3))
    body = (v.y < top) & (np.abs(v.x) < wide)
    v.put(body & (v.z < t / 2 - 0.02), ICE_D, glow=0.05, rough=0.18, metal=0.1)
    k = np.clip((v.z + t / 2) / t, 0, 1)[..., None]
    v.col[:] = np.where(v.on[..., None], lin(ICE_D) * (1 - k) + lin(ICE) * k, v.col)
    v.paint(noise(v.x, v.y, v.z, 14, seed + 5) > 0.45, 'd4eefa', glow=0.08, rough=0.2)
    v.put(body & (v.z >= t / 2 - 0.02) & (noise(v.x, v.y, 0 * v.z, 6, seed + 1) > -0.62), SNOW, rough=0.95)
    m = T((foot[0], foot[1] - sink, foot[2]), ry(yaw) @ rx(-lean))
    v.out(b, m, jitter=0.04)
    if pour:
        for i in range(int(15 * w)):
            x = rng.uniform(-w / 2, w / 2) * 0.95; y = h * rng.uniform(0.25, 0.95)
            p = pt(m, (x, y, rng.choice([-1, 1]) * t / 2)); q = V([p[0], 0.0, p[2]]) + rng.normal(size=3) * V([0.05, 0, 0.05])
            L = p[1] - q[1]; n = max(2, int(L / 0.12))
            f = np.linspace(0, 1, n)[:, None]; P = p + (q - p) * f
            streaks(b, P, (0, -1, 0), 0.10 + 0.05 * rng.random(n), rng.uniform(0.02, 0.045, n), glow=0.2)
        P = V([foot[0], 0.05, foot[2]]) + rng.normal(size=(int(26 * w), 3)) * V([w * 0.4, 0.12, w * 0.4]); P[:, 1] = np.abs(P[:, 1])
        b.drops(P, rng.uniform(0.02, 0.06, (len(P), 1)) * np.ones(3), WHITE, glow=0.2, group='solid_nosh', edge=0)
    return m


def crack_line(b, a, c, w=0.05, seed=0, glow=1.0, y=0.016, branch=True, col='f2fbff'):
    """A white crack along the ice, jagged, from a to c (x, z)."""
    rng = np.random.default_rng(seed); a, c = V(a, float), V(c, float); L = np.linalg.norm(c - a); d = (c - a) / L; n = V([-d[1], d[0]]); s = 0; p = a.copy()
    while s < L:
        st = rng.uniform(0.12, 0.3); s += st; q = a + d * min(s, L) + n * rng.uniform(-0.09, 0.09)
        ww = w * (0.35 + 0.65 * (1 - s / L)) + 0.012
        b.bar((p[0], y, p[1]), (q[0], y, q[1]), ww, col, d=0.018, glow=glow, group='solid_nosh', edge=0)
        if branch and rng.random() < 0.45:
            e = q + (d * rng.uniform(0.1, 0.35) + n * rng.choice([-1, 1]) * rng.uniform(0.15, 0.4))
            b.bar((q[0], y, q[1]), (e[0], y, e[1]), ww * 0.5, col, d=0.016, glow=glow * 0.8, group='solid_nosh', edge=0)
        p = q


# ------------------------------------------------------------------------------------------------------- 4: the scales

BRASS_D = '8a5f34'


def turned(b, m, prof, s, color, metal=0.65, rough=0.3, group='solid', paint=None):
    """A turned piece: prof(y) its radius, over [y0, y1]."""
    f, y0, y1, rmax = prof
    v = Vol((-rmax, y0, -rmax), (rmax, y1, rmax), s)
    v.put(np.hypot(v.x, v.z) < np.vectorize(f)(v.y), color, metal=metal, rough=rough, edge=0.3)
    if paint:
        paint(v)
    v.out(b, m, group=group, jitter=0.05)


def post(b, H=3.2):
    turned(b, None, (lambda y: 0.44 if y < 0.10 else 0.33 if y < 0.18 else 0.22 if y < 0.26 else 0.085 + 0.05 * math.exp(-((y - 1.0) / 0.09) ** 2) + 0.05 * math.exp(-((y - 2.0) / 0.07) ** 2) + 0.07 * math.exp(-((y - H) / 0.10) ** 2), 0, H, 0.46), 0.04, '3a3d49', metal=0.45, rough=0.5,
           paint=lambda v: (v.paint((v.y > 0.10) & (v.y < 0.18), BRASS, metal=0.65, rough=0.3), v.paint(np.abs(v.y - 1.0) < 0.08, BRASS, metal=0.65, rough=0.3), v.paint(np.abs(v.y - 2.0) < 0.06, BRASS, metal=0.65, rough=0.3), v.paint(v.y > H - 0.12, BRASS, metal=0.65, rough=0.3)))


ARM_L = 1.75


def beam(b, m, half=ARM_L):
    """The beam along x, its pin at the origin, hooks at both ends, a tall needle and a crown."""
    v = Vol((-half - 0.12, -0.2, -0.08), (half + 0.12, 0.62, 0.08), 0.04)
    t = np.abs(v.x) / half
    t = np.clip(t, 0, 1); mid = 0.10 * (1 - t) ** 1.0 + 0.06 * np.sin(t * PI) - 0.0; th = 0.055 + 0.085 * (1 - t) ** 1.4
    v.put((np.abs(v.y - mid) < th) & (np.abs(v.z) < 0.055), BRASS, metal=0.65, rough=0.28, edge=0.3)
    v.put((np.abs(v.x) < 0.028) & (v.y > 0) & (v.y < 0.55) & (np.abs(v.z) < 0.04), GOLD, metal=0.6, rough=0.25)
    v.put((np.hypot(v.x, v.y) < 0.13), BRASS_D, metal=0.65, rough=0.35)
    v.put((np.hypot(np.abs(v.x) - half, v.y + 0.02) < 0.085), GOLD, metal=0.6, rough=0.25)
    v.out(b, m, jitter=0.05)


def pan(b, c, hook, R=None, r=0.75, chains=True):
    """A round pan, the middle of its floor at c, hung from hook by three chains."""
    m = T(c, R)
    v = Vol((-r - 0.06, -0.12, -r - 0.06), (r + 0.06, 0.14, r + 0.06), 0.045); q = np.hypot(v.x, v.z)
    dish = -0.10 + 0.16 * (q / r) ** 3
    v.put((q < r) & (np.abs(v.y - dish) < 0.038), BRASS, metal=0.65, rough=0.28)
    v.put((q < r + 0.05) & (q > r - 0.05) & (v.y > 0.02) & (v.y < 0.13), GOLD, metal=0.6, rough=0.25)
    v.paint((np.abs(q - r * 0.62) < 0.03) & (v.y < 0.02), BRASS_D, metal=0.65, rough=0.35)
    v.out(b, m, jitter=0.05)
    if chains:
        for a in (90, 210, 330):
            chain(b, pt(m, (math.cos(math.radians(a)) * r, 0.1, math.sin(math.radians(a)) * r)), hook, 0.045, 'a87a45')


WEIGHTS = [0.25, 0.20, 0.16, 0.125, 0.095, 0.07, 0.045]


def weight(b, m, r, warm=0.0):
    """One brass weight, r its radius, standing on the origin of m: a squat barrel with a neck and a knob."""
    s = max(0.014, r / 6.5); h = r * 2.0
    f = lambda y: r if y < h * 0.62 else r * 0.78 if y < h * 0.70 else r * 0.30 if y < h * 0.80 else r * 0.46 * math.sqrt(max(0, 1 - ((y - h * 0.93) / (h * 0.16)) ** 2))
    turned(b, m, (f, 0, h * 1.1, r * 1.05), s, BRASS, metal=0.65, rough=0.22, paint=lambda v: (v.paint((np.abs(v.y - h * 0.12) < h * 0.04) | (np.abs(v.y - h * 0.5) < h * 0.04), BRASS_D, metal=0.65, rough=0.3), v.paint(v.y > h * 0.7, GOLD, metal=0.6, rough=0.2)))


# ------------------------------------------------------------------------------------------------------- 5: the cactus

GREEN = '4f8f4a'; GREEN_D = '2f6338'; GREEN_L = '86bd63'; SPINE = 'f2e6bd'; CLAY = 'b5653f'


class Bend:
    """The stem's bend: upright below y0, then an even curve towards `to` up to `deg` at the top H."""
    def __init__(self, deg=0, to=(1, 0, 0), y0=0.55, H=3.9, tilt=0, edge=0.42):
        self.k = math.radians(deg) / (H - y0); self.to = unit(to); self.y0 = y0; self.ax = np.cross((0, 1, 0), self.to)
        self.m = about(self.to * edge, axis(self.ax, tilt)) if tilt else np.eye(4)

    def at(self, y):
        """The frame of the stem at height y (4x4)."""
        s = max(0.0, y - self.y0); a = self.k * s
        if abs(self.k) < 1e-6:
            c = V([0, y, 0.0])
        else:
            c = V([0, self.y0, 0]) + self.to * (1 - math.cos(a)) / self.k + V([0, math.sin(a) / self.k, 0]) if y > self.y0 else V([0, y, 0.0])
        return self.m @ T(c, axis(self.ax, math.degrees(a)))

    def carry(self, P, N=None):
        out = []; Rs = []; memo = {}
        for p in P:
            k = round(float(p[1]), 3)
            if k not in memo:
                memo[k] = self.at(p[1])
            m = memo[k]; out.append(pt(m, (p[0], 0, p[2]))); Rs.append(m[:3, :3])
        return V(out).reshape(-1, 3), np.stack(Rs) if Rs else np.zeros((0, 3, 3))


def cactus(b, bend, top=3.95, cut=None, flower=True, only=None, needles=True, m=None, bare=None, seed=6):
    """The cactus on its tub; cut: the height it is snapped at; only: 'top' or 'foot' of a snapped one (then m carries it)."""
    s = 0.055
    v = Vol((-1.35, 0.45, -0.62), (1.35, top + 0.1, 0.62), s)
    ang = np.arctan2(v.z, v.x); q = np.hypot(v.x, v.z)
    R0 = 0.40 * np.clip((top - v.y) / 0.42, 0, 1) ** 0.5 * (0.90 + 0.10 * np.sin(np.clip((v.y - 0.5) / 2.6, 0, 1) * PI))
    ribs = np.abs(np.sin(ang * 6)); trunk = q < R0 * (0.86 + 0.14 * ribs)
    v.put(trunk, GREEN); v.paint(trunk & (ribs < 0.42), GREEN_D); v.paint(trunk & (ribs > 0.93), GREEN_L)
    def tube(ax, y0, y1, side):
        cx = side * ax
        up = (v.y > y0) & (v.y < y1); qa = np.hypot(v.x - cx, v.z); an = np.arctan2(v.z, v.x - cx); rb = np.abs(np.sin(an * 4))
        ra = 0.20 * np.clip((y1 - v.y) / 0.2, 0, 1) ** 0.5
        A = up & (qa < ra * (0.86 + 0.14 * rb))
        yb = y0 + 0.02; el = (np.hypot(v.y - yb, v.z) < 0.17) & (v.x * side > 0.25) & (v.x * side < ax) | (np.sqrt((v.x - cx) ** 2 + (v.y - yb) ** 2 + v.z ** 2) < 0.20)
        v.put(el & ~trunk, GREEN); v.put(A, GREEN); v.paint(A & (rb < 0.4), GREEN_D); v.paint(A & (rb > 0.94), GREEN_L)
    tube(0.80, 2.30, 3.15, 1); tube(0.84, 1.75, 2.80, -1)
    if cut is not None:
        jag = cut + 0.10 * noise(v.x, 0 * v.y, v.z, 12, 3)
        v.cut(v.y > jag if only == 'foot' else v.y < jag)
        v.paint(trunk & (np.abs(v.y - jag) < 0.07) & (q < R0 * 0.8), 'c9dd8d', rough=0.25)
    on = v.on; p = np.pad(on, 1)
    see = on & ~(p[:-2, 1:-1, 1:-1] & p[2:, 1:-1, 1:-1] & p[1:-1, :-2, 1:-1] & p[1:-1, 2:, 1:-1] & p[1:-1, 1:-1, :-2] & p[1:-1, 1:-1, 2:])
    P = np.stack([v.x[see], v.y[see], v.z[see]], 1); C = v.col[see]
    Q, Rs = bend.carry(P)
    b.cells(Q, s * 1.06, C, R=Rs, m=m, rough=0.42, edge=0.16)
    if needles:
        rng = np.random.default_rng(seed); rows = []
        for y in np.arange(0.72, top - 0.12, 0.17):
            r = 0.40 * min(1, (top - y) / 0.42) ** 0.5
            for i in range(12):
                a = (i + 0.5) / 12 * 2 * PI
                rows.append((V([math.cos(a) * r, y, math.sin(a) * r]), V([math.cos(a), 0.25, math.sin(a)])))
        for side, ax, y0, y1 in ((1, 0.80, 2.30, 3.15), (-1, 0.84, 1.75, 2.80)):
            for y in np.arange(y0, y1 - 0.05, 0.17):
                r = 0.20 * min(1, (y1 - y) / 0.2) ** 0.5
                for i in range(8):
                    a = (i + 0.5) / 8 * 2 * PI
                    rows.append((V([side * ax + math.cos(a) * r, y, math.sin(a) * r]), V([math.cos(a), 0.2, math.sin(a)])))
        for p0, d in rows:
            if cut is not None and ((p0[1] > cut - 0.05) if only == 'foot' else (p0[1] < cut + 0.05)):
                continue
            if bare is not None and bare(p0):
                continue
            f = bend.at(p0[1]); base = pt(f, (p0[0], 0, p0[2]))
            for k in range(3):
                e = f[:3, :3] @ unit(d + rng.normal(size=3) * 0.32); a = base; z = base + e * rng.uniform(0.10, 0.17)
                if m is not None:
                    a, z = pt(m, a), pt(m, z)
                b.bar(a, z, 0.012, SPINE, glow=0.05, edge=0)
    if flower and only != 'foot':
        f = bend.at(top); f = f if m is None else m @ f
        bloom(b, f @ T((0, 0.0, 0)))


def bloom(b, m, k=1.0):
    """The one red flower: its foot at the origin of m."""
    for i in range(9):
        a = i * 40
        R = ry(a) @ rx(52)
        b.box(R @ V([0, 0.12 * k, 0]) + V([0, 0.02, 0]), (0.085 * k, 0.20 * k, 0.03 * k), 'e0262e', R=R, m=m, glow=0.22, rough=0.5, edge=0.1)
        R = ry(a + 20) @ rx(25)
        b.box(R @ V([0, 0.11 * k, 0]) + V([0, 0.03, 0]), (0.075 * k, 0.18 * k, 0.03 * k), 'ff4a48', R=R, m=m, glow=0.28, rough=0.5, edge=0.1)
    b.box((0, 0.10 * k, 0), (0.09 * k, 0.12 * k, 0.09 * k), 'ffd45c', m=m, glow=0.5, edge=0)


def tub(b, m=None, split=0):
    v = Vol((-0.62, 0, -0.62), (0.62, 0.66, 0.62), 0.05); q = np.hypot(v.x, v.z)
    r = 0.42 + 0.13 * v.y / 0.6
    v.put((q < r) & (v.y < 0.6), CLAY); v.put((q < 0.61) & (v.y > 0.46) & (v.y < 0.62), 'c97a50')
    v.cut((q < r - 0.07) & (v.y > 0.52)); v.put((q < r - 0.05) & (v.y < 0.55) & (v.y > 0.4), '4a3527')
    v.cut((np.abs(np.arctan2(v.z, v.x) - 1.1 - 0.12 * np.sin(v.y * 22)) < 0.045) & (q > 0.36) & (v.y > 0.12))
    v.shade(1 + 0.1 * noise(v.x, v.y, v.z, 7, 2))
    v.out(b, m)


# ------------------------------------------------------------------------------------------------------- 6: the angel

MARBLE = 'aab0bd'; MARBLE_L = 'd3d7df'; MARBLE_D = '7a8192'; LICHEN = '7d8a6e'


def _weather(v, seed=0):
    n = noise(v.x, v.y, v.z, 5, seed); v.shade(1 + 0.10 * n)
    v.paint((noise(v.x, v.y, v.z, 7, seed + 7) > 0.66), LICHEN)


def tomb(b, hole=None, lid=True, lid_m=None, seed=2):
    """Eight thin slabs between posts, chest high, and a lid. hole: the side (degrees) somebody went through."""
    H = 1.30; R = 1.12
    for i in range(8):
        a = i * 45; m = T((0, 0, 0), ry(a))
        w = 2 * R * math.tan(PI / 8) * 0.96
        v = Vol((-w / 2, 0.14, R * 0.955 - 0.10), (w / 2, H - 0.12, R * 0.955 + 0.03), 0.045)
        v.put(v.z < 99, MARBLE)
        fr = (np.abs(v.x) > w / 2 - 0.09) | (v.y < 0.24) | (v.y > H - 0.24)
        v.cut(~fr & (v.z > R * 0.955 - 0.01))
        v.paint(~fr & (np.hypot(v.x, v.y - 0.72) < 0.17) & (np.hypot(v.x - 0.05, v.y - 0.74) > 0.14), MARBLE_L)       # a worn moon
        if hole is not None and abs((a - hole + 180) % 360 - 180) < 1:
            rr = np.hypot((v.x + 0.02) * 1.0, (v.y - 0.66) * 0.92); jag = 0.335 + 0.05 * noise(v.x, v.y, 0 * v.z, 16, 5)
            v.cut(rr < jag); v.paint((rr < jag + 0.06), MARBLE_L)
        _weather(v, seed + i); v.out(b, m)
        v = Vol((-0.09, 0.0, R + 0.0), (0.09, H, R + 0.17), 0.045)
        v.put(v.y < 99, MARBLE_L); v.cut((np.abs(v.x) > 0.05) & (v.y > 0.3) & (v.y < H - 0.3)); _weather(v, seed + i); v.out(b, T((0, 0, 0), ry(a + 22.5)))
    v = Vol((-R - 0.35, 0, -R - 0.35), (R + 0.35, 0.16, R + 0.35), 0.05)
    v.put(oct_(v.x, v.z, R + 0.34), MARBLE_D); _weather(v, 3); v.out(b)
    v = Vol((-R - 0.2, 0.15, -R - 0.2), (R + 0.2, 0.19, R + 0.2), 0.05); v.put(oct_(v.x, v.z, R), '20222c'); v.out(b)      # dark inside
    if lid:
        v = Vol((-R - 0.25, H - 0.13, -R - 0.25), (R + 0.25, H + 0.06, R + 0.25), 0.05)
        v.put(oct_(v.x, v.z, R + 0.20), MARBLE_L); v.cut(oct_(v.x, v.z, R - 0.10) & (v.y < H - 0.02)); v.paint(v.y < H - 0.06, MARBLE)
        _weather(v, 4); v.out(b, lid_m)


def angel_vol(s=0.05):
    """The stone angel, its feet at the origin, facing +z: head bowed, hands folded, wings open."""
    v = Vol((-2.25, 0, -0.75), (2.25, 3.75, 0.75), s); x, y, z = v.x, v.y, v.z; ang = np.arctan2(z, x)
    ell = lambda cx, cy, cz, rx_, ry_, rz_: ((x - cx) / rx_) ** 2 + ((y - cy) / ry_) ** 2 + ((z - cz) / rz_) ** 2 < 1
    def seg(a, c, r0, r1):
        a, c = V(a, float), V(c, float); d = c - a; t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1] + (z - a[2]) * d[2]) / np.dot(d, d), 0, 1)
        return np.sqrt((x - a[0] - d[0] * t) ** 2 + (y - a[1] - d[1] * t) ** 2 + (z - a[2] - d[2] * t) ** 2) < r0 + (r1 - r0) * t
    # Wings first: a long shoulder, three rows of feathers under it.
    for sg in (-1, 1):
        u = sg * x                                             # out from the back
        rise = 2.35 + 1.05 * np.sin(np.clip(u / 2.1, 0, 1) * PI * 0.62)      # the wing's upper edge
        zc = -0.30 - 0.16 * np.clip(u / 2.1, 0, 1)
        for row, (ln, back, colr) in enumerate([(1.95, 0.06, MARBLE_D), (1.25, 0.0, MARBLE), (0.62, -0.06, MARBLE_L)]):
            n = (4, 4, 3)[row]; fw = n * s; iu = np.floor(u / s + 0.01); k = np.floor(iu / n); f = (iu - k * n + 0.5) / n; uc = (k + 0.5) * fw
            top_ = 2.35 + 1.05 * np.sin(np.clip(uc / 2.1, 0, 1) * PI * 0.62)
            L = ln * (0.62 + 0.38 * np.sin(np.clip(uc / 2.1, 0, 1) * PI * 0.85 + 0.35)) + 0.10 * (k % 2)
            tip = np.abs(f - 0.5) * 0.30
            m = (u > 0.10) & (u < 2.1) & (y < rise) & (y > top_ - L + tip) & (np.abs(z - zc + back * 1.0) < 0.055)
            v.put(m, colr); v.paint(m & (iu - k * n == 0), '6a7082' if row == 0 else MARBLE_D)
        v.put((u > 0.05) & (u < 2.12) & (np.abs(y - rise) < 0.085) & (np.abs(z - zc) < 0.12), MARBLE_L)
    # The gown: folds that run down it, then the trunk, the arms and the folded hands.
    rad = 0.30 + 0.24 * np.clip((1.5 - y) / 1.5, 0, 1) ** 1.3; fold = 0.055 * np.sin(ang * 9 + 0.7 * np.sin(y * 2))
    gown = (np.hypot(x, z * 1.12) < rad + fold * np.clip((1.75 - y) / 1.2, 0, 1)) & (y < 1.95)
    v.put(gown, MARBLE); v.paint(gown & (np.sin(ang * 9 + 0.7 * np.sin(y * 2)) < -0.45) & (y < 1.7), MARBLE_D); v.paint(gown & (np.sin(ang * 9 + 0.7 * np.sin(y * 2)) > 0.75) & (y < 1.7), MARBLE_L)
    v.put(ell(0, 2.15, 0, 0.37, 0.50, 0.25), MARBLE); v.put((np.abs(y - 1.66) < 0.05) & (np.hypot(x, z * 1.12) < 0.36), MARBLE_L)
    for sg in (-1, 1):
        v.put(seg((sg * 0.38, 2.42, 0), (sg * 0.43, 1.92, 0.16), 0.13, 0.13), MARBLE); v.put(seg((sg * 0.43, 1.92, 0.16), (sg * 0.05, 2.12, 0.38), 0.14, 0.09), MARBLE)
        v.put((np.abs(x - sg * 0.38) < 0.13) & (y > 1.45) & (y < 1.95) & (np.abs(z - 0.18) < 0.10), MARBLE_D)
        v.put(seg((sg * 0.035, 2.08, 0.40), (sg * 0.03, 2.32, 0.43), 0.055, 0.035), MARBLE_L)
    v.put(seg((0, 2.5, 0), (0, 2.72, 0.02), 0.12, 0.11), MARBLE)
    head(v, V([0, 2.94, 0.06]))
    return v


def head(v, c, k=1.0):
    """Her head (or alone on the floor): an oval, long hair, brow, nose, shut eyes, mouth."""
    x, y, z = (v.x - c[0]) / k, (v.y - c[1]) / k, (v.z - c[2]) / k
    e = lambda cx, cy, cz, a, b_, d: ((x - cx) / a) ** 2 + ((y - cy) / b_) ** 2 + ((z - cz) / d) ** 2 < 1
    v.put(e(0, 0.03, -0.05, 0.26, 0.29, 0.26), MARBLE_D); v.put((np.abs(np.abs(x) - 0.20) < 0.07) & (y < 0.05) & (y > -0.38) & (np.abs(z + 0.06) < 0.13), MARBLE_D)
    v.put(e(0, 0, 0.04, 0.195, 0.255, 0.20), MARBLE_L)
    v.put(e(0, -0.02, 0.245, 0.036, 0.075, 0.055), MARBLE_L)                       # nose
    v.put((np.abs(y - 0.075) < 0.022) & (np.abs(np.abs(x) - 0.095) < 0.06) & (z > 0.14) & (z < 0.235), MARBLE)    # brow
    v.paint((np.abs(y - 0.03) < 0.022) & (np.abs(np.abs(x) - 0.095) < 0.05) & (z > 0.13), '4c5262')            # shut eyes
    v.paint((np.abs(y + 0.115) < 0.02) & (np.abs(x) < 0.07) & (z > 0.12), '5b6172')                          # mouth
    v.put((np.abs(y - 0.20) < 0.028) & (np.hypot(x, z + 0.03) < 0.275) & (np.hypot(x, z + 0.03) > 0.18), MARBLE_L)     # a band
