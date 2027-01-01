#!/usr/bin/env python3
"""The matter of the spellbook: leather, brass, paper, silk, wax and the engraved astrolabe, as pictures under art/book/.

    python3 tools/bake_book_look.py [name ...] [--out art/book]      (needs numpy, scipy and Pillow; about a minute)

Everything is computed: a height field and a few materials under one lamp from the upper left. Nothing is downloaded or drawn by a
picture service. scripts/ordan/book/book_look.gd reads the results; PLATE there must be REGION here.
"""
import json, math, os, sys
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as edt, map_coordinates
from scipy.spatial import cKDTree

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REGION = (-46, -40, 1540, 880)                   # the plate in the page's own units (the sheet is 1440 x 800): x, y, w, h
SCALE = 1.5                                      # its pixels per unit
LAMP = np.array([-0.46, -0.62, 0.64]); LAMP = LAMP / np.linalg.norm(LAMP)
LEATHER = np.array([0.335, 0.135, 0.100])
GOLD = np.array([0.90, 0.66, 0.27])
PAPER = np.array([0.958, 0.880, 0.712])


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def noise(shape, sigma, seed, aspect=(1.0, 1.0)):
    n = blur(np.random.default_rng(seed).standard_normal(shape), (sigma * aspect[0], sigma * aspect[1]), mode="wrap")
    return n / (n.std() + 1e-9)


def cloud(shape, sigma, seed, octaves=4):
    out = np.zeros(shape)
    for o in range(octaves):
        out += noise(shape, max(0.5, sigma / 2 ** o), seed + o) * 0.55 ** o
    return out / out.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    colour = any(np.shape(v)[-1:] == (3,) for v in (a, b))
    return a + (b - a) * (np.asarray(t)[..., None] if colour else t)


def box_sd(x, y, x0, y0, x1, y1, r):
    """Signed distance to a rounded box (negative inside)."""
    qx = np.abs(x - (x0 + x1) / 2) - (x1 - x0) / 2 + r
    qy = np.abs(y - (y0 + y1) / 2) - (y1 - y0) / 2 + r
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r


def grain(shape, cell, seed):
    """Pebbled leather: the walls between warped cells are its creases. 0 in a crease .. 1 on a pebble."""
    h, w = shape
    r = np.random.default_rng(seed)
    gy, gx = np.mgrid[0:h + cell * 2:cell, 0:w + cell * 2:cell]
    pts = np.stack([gy.ravel(), gx.ravel()], 1) - cell / 2 + r.uniform(-0.48, 0.48, (gy.size, 2)) * cell
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    y = y + noise(shape, cell * 1.3, seed + 1) * cell * 0.28
    x = x + noise(shape, cell * 1.3, seed + 2) * cell * 0.28
    d, _ = cKDTree(pts).query(np.stack([y.ravel(), x.ravel()], 1), k=2, workers=2)
    return step(0.02, 0.62, ((d[:, 1] - d[:, 0]) / cell).reshape(shape))


def normal(height, k):
    gy, gx = np.gradient(height)
    n = np.stack([-gx * k, -gy * k, np.ones_like(height)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def lit(albedo, n, spec=0.0, gloss=24.0, ambient=0.50):
    d = np.clip(n @ LAMP, 0, 1) / LAMP[2]
    half = LAMP + np.array([0, 0, 1.0]); half = half / np.linalg.norm(half)
    s = np.clip(n @ half, 0, 1) ** gloss
    return albedo * (ambient + (1 - ambient) * d)[..., None] + (np.asarray(spec) * s)[..., None] * np.array([1.0, 0.93, 0.80])


def metal(n, tint=GOLD, rough=None):
    """Old brass: it mirrors a warm room with a bright window on the upper left."""
    t = np.clip((n @ LAMP) * 0.80 + n[..., 2] * 0.12 + 0.04, 0, 1)
    if rough is not None:
        t = np.clip(t + rough, 0, 1)
    stops = [0.0, 0.30, 0.52, 0.70, 0.84, 0.95, 1.0]
    cols = np.array([[0.11, 0.055, 0.03], [0.30, 0.165, 0.065], [0.56, 0.35, 0.13], [0.80, 0.56, 0.23], [0.94, 0.74, 0.37], [1.0, 0.90, 0.62], [1.0, 0.97, 0.84]])
    return np.stack([np.interp(t, stops, cols[:, i]) for i in range(3)], -1) * (tint / GOLD)


def save(rgb_, alpha, path, quality=88):
    a = np.clip(rgb_, 0, 1)
    if alpha is not None:
        a = np.concatenate([a, np.clip(alpha, 0, 1)[..., None]], -1)
    dither = np.random.default_rng(1).uniform(-0.5, 0.5, a.shape[:2])[..., None]
    im = Image.fromarray(np.clip(a * 255 + dither * (a > 0) * (a < 1) + 0.5, 0, 255).astype(np.uint8))
    im.save(path, quality=quality, method=6, exact=True)
    print("%-14s %5d x %-5d %4d KB" % (os.path.basename(path), im.width, im.height, os.path.getsize(path) // 1024))
    return im


class Pen:
    """Anti-aliased line drawing in the page's units, for engraving and tooling: returns a 0..1 mask."""
    def __init__(self, shape, scale, origin=(0, 0), over=3):
        self.k, self.o, self.over, self.shape = scale * over, origin, over, shape
        self.im = Image.new("L", (shape[1] * over, shape[0] * over), 0)
        self.d = ImageDraw.Draw(self.im)

    def p(self, pts):
        return [((x - self.o[0]) * self.k, (y - self.o[1]) * self.k) for x, y in pts]

    def line(self, pts, w, v=255):
        q = self.p(pts)
        self.d.line(q, fill=v, width=max(1, round(w * self.k)), joint="curve")
        r = w * self.k / 2
        for x, y in (q[0], q[-1]):
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=v)

    def swell(self, pts, w0, w1, v=255):
        """A stroke that swells in the middle, as a graver cuts it."""
        q = self.p(pts)
        n = len(q) - 1
        for i in range(n + 1):
            t = i / n
            r = (w0 + (w1 - w0) * math.sin(math.pi * t) ** 1.0) * self.k / 2
            x, y = q[i]
            self.d.ellipse([x - r, y - r, x + r, y + r], fill=v)
            if i < n:
                x2, y2 = q[i + 1]
                self.d.line([x, y, x2, y2], fill=v, width=max(1, round(r * 2)))

    def poly(self, pts, v=255):
        self.d.polygon(self.p(pts), fill=v)

    def disc(self, c, r, v=255):
        x, y = self.p([c])[0]
        r *= self.k
        self.d.ellipse([x - r, y - r, x + r, y + r], fill=v)

    def ring(self, c, r, w, v=255, a0=0.0, a1=math.tau):
        n = max(24, int(abs(a1 - a0) * r * 0.8))
        self.line([(c[0] + math.cos(a0 + (a1 - a0) * i / n) * r, c[1] + math.sin(a0 + (a1 - a0) * i / n) * r) for i in range(n + 1)], w, v)

    def star(self, c, r, thin=0.30, points=4, turn=0.0, v=255):
        self.poly([(c[0] + math.cos(turn + math.pi * i / points) * (r if i % 2 == 0 else r * thin),
                    c[1] + math.sin(turn + math.pi * i / points) * (r if i % 2 == 0 else r * thin)) for i in range(points * 2)], v)

    def mask(self):
        return np.asarray(self.im.resize((self.shape[1], self.shape[0]), Image.LANCZOS), np.float64) / 255.0


def curl(c, r0, r1, a0, a1, n=40):
    """A spiral from radius r0 to r1 round c."""
    return [(c[0] + math.cos(a0 + (a1 - a0) * i / n) * (r0 + (r1 - r0) * i / n), c[1] + math.sin(a0 + (a1 - a0) * i / n) * (r0 + (r1 - r0) * i / n)) for i in range(n + 1)]


def bezier(p0, p1, p2, p3, n=30):
    out = []
    for i in range(n + 1):
        t = i / n; u = 1 - t
        out.append(tuple(u ** 3 * a + 3 * u * u * t * b + 3 * u * t * t * c + t ** 3 * d for a, b, c, d in zip(p0, p1, p2, p3)))
    return out


# ------------------------------------------------------------------------------------------------ the open book

def plate(out):
    X0, Y0, W, H = REGION
    h, w = int(H * SCALE), int(W * SCALE)
    shape = (h, w)
    y, x = (np.mgrid[0:h, 0:w] + 0.5) / SCALE
    x, y = x + X0, y + Y0
    U = SCALE
    wob = lambda s, seed, a: noise(shape, s * U, seed) * a
    # --- the leather boards
    cover = box_sd(x, y, -26, -24, 1466, 824, 15) + wob(26, 11, 0.5)
    g = grain(shape, 7, 21)
    fine = noise(shape, 0.8, 31)
    big = cloud(shape, 60, 41)
    dome = 9.0 * (1 - np.clip(1 + cover / 13.0, 0, 1) ** 2) ** 0.5
    height = dome + g * 1.05 + fine * 0.10 + big * 0.25
    # tooling: pressed lines with gold leaf, a chain of small lozenges between them
    lines = np.zeros(shape)
    for at, ww in ((11.0, 1.15), (14.2, 0.6), (35.5, 0.9)):
        lines = np.maximum(lines, 1 - step(ww * 0.55, ww * 0.55 + 0.9, np.abs(cover + at)))
    pen = Pen(shape, U, (X0, Y0))
    def chain(a, b, n):
        for i in range(n):
            t = (i + 0.5) / n
            p = (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t)
            horizontal = a[1] == b[1]
            if i % 2 == 0:
                pen.star(p, 6.6, 0.34)
            else:
                for s in (-1, 1):
                    q = [(-8, 0), (-4.5, -3.4 * s), (0, 0), (4.5, 3.4 * s), (8, 0)]
                    pen.line([(p[0] + (u if horizontal else v), p[1] + (v if horizontal else u)) for u, v in q], 1.0)
                pen.disc(p, 1.7)
    c = 21.0                                     # (how far inside the cover's edge the chain runs: it must miss the leaves)
    chain((90, -24 + c), (1350, -24 + c), 63)
    chain((90, 824 - c), (1350, 824 - c), 63)
    chain((-26 + c, 80), (-26 + c, 720), 33)
    chain((1466 - c, 80), (1466 - c, 720), 33)
    tool = np.maximum(lines, pen.mask())
    height -= blur(tool, 0.9) * 2.4
    worn = np.clip(0.80 + 0.30 * cloud(shape, 26, 51) - 0.35 * step(-9, 0, cover), 0.10, 1)      # gold rubs off where hands were
    # colour: darker in creases, rubbed pale and dry on the rim and the corners
    leather = mix(LEATHER * 0.50, LEATHER * 1.18, 0.20 + 0.80 * g)
    leather = leather * (1 + 0.10 * big + 0.05 * fine)[..., None]
    corner = np.minimum(np.hypot(x + 26, y + 24), np.hypot(x - 1466, y - 824))
    corner = np.minimum(corner, np.minimum(np.hypot(x + 26, y - 824), np.hypot(x - 1466, y + 24)))
    rub = np.clip(step(-7, -0.5, cover) * (0.55 + 0.35 * big) + step(70, 10, corner) * step(-14, -2, cover) * 0.6, 0, 1) * (0.35 + 0.65 * g)
    leather = mix(leather, np.array([0.62, 0.37, 0.22]), rub * 0.60)
    # the spine's two joints
    for s in (-1, 1):
        height -= 2.6 * np.exp(-((x - 720 - s * 30) / 3.2) ** 2)
    nl = normal(height, 0.62 * U)
    col = lit(leather, nl, 0.18 * (0.4 + 0.6 * g), 26, 0.40)
    gold = metal(normal(blur(height, 0.6), 0.5 * U), rough=noise(shape, 1.1, 61) * 0.045)
    col = mix(col, gold, tool * worn)
    alpha = 1 - step(-0.6, 0.6, cover)

    # --- brass corners and the clasp's plates
    brass = np.zeros(shape); bh = np.zeros(shape); cut = Pen(shape, U, (X0, Y0))
    for cx, sx in ((-29, 1), (1469, -1)):
        for cy, sy in ((-27, 1), (827, -1)):
            u, v = (x - cx) * sx, (y - cy) * sy
            arm = 104.0
            edge = np.minimum(u, v)
            far = np.maximum(u, v)
            lobe = 6.5 * np.abs(np.sin(far / arm * math.pi * 3.0)) ** 0.7
            d = np.maximum(np.maximum(-u, -v), np.maximum(edge - (37 - 0.16 * far + lobe - 6), far - arm + 0.045 * (edge - 18) ** 2))
            rr = np.hypot(np.minimum(u - 15, 0), np.minimum(v - 15, 0)) - 15
            d = np.where((u < 15) & (v < 15), np.maximum(d, rr), d)
            brass = np.maximum(brass, 1 - step(-0.5, 0.5, d))
            bh = np.maximum(bh, 5.5 * np.clip(-d / 4.5, 0, 1) ** 0.6 * (d < 0))
            P = lambda a, b: (cx + sx * a, cy + sy * b)
            for (px, py) in ((16, 16), (86, 14), (14, 86)):
                r2 = np.hypot(u - px, v - py)
                bh += np.where(r2 < 5.2, np.sqrt(np.clip(5.2 ** 2 - r2 ** 2, 0, None)) * 0.9, 0) - 1.4 * np.exp(-((r2 - 6.4) / 1.0) ** 2)
            cut.swell([P(*q) for q in bezier((28, 16), (48, 4), (62, 30), (76, 14))], 0.5, 1.8)
            cut.swell([P(*q) for q in bezier((16, 28), (4, 48), (30, 62), (14, 76))], 0.5, 1.8)
            cut.swell([P(*q) for q in curl((47, 12), 8, 1.5, 2.6, -2.5)], 0.4, 1.2)
            cut.swell([P(*q) for q in curl((12, 47), 8, 1.5, -1.0, 4.1)], 0.4, 1.2)
    # the clasp: a hinged brass tongue on the fore-edge of the right board
    def piece(d, rise, soft=3.5):
        nonlocal brass, bh
        brass = np.maximum(brass, 1 - step(-0.5, 0.5, d))
        bh = np.where(d < 0, np.maximum(bh, rise * np.clip(-d / soft, 0, 1) ** 0.6), bh)
    for cy in (400.0,):
        piece(np.maximum(box_sd(x, y, 1427, cy - 46, 1471, cy + 46, 7), -(np.hypot(x - 1427, np.abs(y - cy) - 46) - 15)), 5.0)
        piece(box_sd(x, y, 1461, cy - 30, 1475, cy + 30, 6), 8.0, 7.0)
        piece(np.minimum(box_sd(x, y, 1470, cy - 15, 1484, cy + 15, 5), np.hypot((x - 1483) * 1.05, y - cy) - 12.5), 5.5)
        r2 = np.hypot(x - 1484, y - cy)
        bh = np.where(r2 < 5, 0.5 + r2 * 0.1, bh)
        for dy in (-30, 30):
            r2 = np.hypot(x - 1440, y - cy - dy)
            bh += np.where(r2 < 4.6, np.sqrt(np.clip(4.6 ** 2 - r2 ** 2, 0, None)) * 0.9, 0) - 1.3 * np.exp(-((r2 - 5.6) / 0.9) ** 2)
        for dy in (-10, 0, 10):
            bh -= 2.4 * np.exp(-((y - cy - dy) / 1.0) ** 2) * (x > 1462) * (x < 1474)
        cut.star((1443, cy), 11, 0.3)
    bh -= blur(cut.mask(), 0.7) * 2.6
    bn = normal(blur(bh, 0.8) + noise(shape, 2.2, 71) * 0.07, 0.62 * U)
    scratch = noise(shape, 0.7, 72, (0.7, 7.0)) * 0.018 + cloud(shape, 14, 73) * 0.045
    bcol = metal(bn, rough=scratch)
    dirt = np.clip(blur(bh, 3.5) - bh, 0, 2) / 2
    bcol = mix(bcol, np.array([0.13, 0.085, 0.045]), np.clip(dirt * 0.95 + cut.mask() * 0.75, 0, 0.9))
    shade = np.roll(blur(brass, 3.0 * U), (int(2.5 * U), int(2 * U)), (0, 1))
    col = col * (1 - 0.62 * np.clip(shade - brass, 0, 1))[..., None]
    col = mix(col, bcol, brass)
    alpha = np.maximum(alpha, brass)

    # --- the block of sheets under the open leaves, then the two leaves
    d = np.abs(x - 720)                          # from the spine
    dip = 7.0 * np.exp(-(d / 46.0) ** 1.35)      # the leaf goes down into the gutter: its edges draw in
    sag = 2.2 * np.sin(np.clip(d / 690.0, 0, 1) * math.pi)
    top, bottom = 17.5 + dip - sag * 0.5, 777.0 - dip + sag * 0.3
    sheets = 9
    leaf_x = 694.0                               # the top leaf's outer edge, from the spine
    for k in range(sheets, 0, -1):
        o = k * 1.95
        jit = noise(shape, 30 * U, 100 + k, (1.0, 0.02))[:, :1] * 0.55
        bj = noise(shape, 30 * U, 130 + k, (0.02, 1.0))[:1, :] * 0.35
        sd = np.maximum(d - leaf_x - o - jit, np.maximum(top - o * 0.22 - y, y - bottom - o * 0.62 - bj))
        m = 1 - step(-0.45, 0.45, sd)
        if k == sheets:
            fall = np.roll(blur(m, 5.0 * U), (int(5 * U), int(3 * U)), (0, 1))
            col = col * (1 - 0.72 * np.clip(fall - m, 0, 1) * (1 - brass * 0.35))[..., None]
        tone = (0.60 + 0.045 * (sheets - k)) * (1 + 0.05 * ((k * 7) % 3 - 1))
        side = np.clip(1 + sd / 1.9, 0, 1)
        paper = PAPER * np.array([1.06, 0.93, 0.74]) * tone * (1 - 0.42 * side[..., None])
        paper = paper * (1 + 0.05 * noise(shape, 2.0, 160 + k, (6.0, 0.3)))[..., None]
        col = mix(col, paper, m)
    edge = np.maximum(d - leaf_x - wob(9, 171, 0.45) - wob(2.2, 172, 0.16), np.maximum(top - y, y - bottom) - wob(7, 173, 0.35))
    leaf = 1 - step(-0.5, 0.5, edge)
    under = np.roll(blur(leaf, 1.6 * U), (int(1.5 * U), int(1 * U)), (0, 1))
    col = col * (1 - 0.35 * np.clip(under - leaf, 0, 1))[..., None]
    # the sheet itself: pulp, fibres, laid lines, the years at its rims
    pulp = cloud(shape, 48, 181, 4)
    tooth = noise(shape, 0.9, 191) * 0.55 + noise(shape, 1.9, 192) * 0.45
    fib = Pen(shape, U, (X0, Y0), 2)
    r = np.random.default_rng(7)
    for i in range(5200):
        px, py, a = r.uniform(24, 1416), r.uniform(16, 780), r.uniform(0, math.pi)
        ln, bend = r.uniform(5, 19), r.uniform(-0.7, 0.7)
        fib.line([(px + math.cos(a + bend * t) * ln * t, py + math.sin(a + bend * t) * ln * t) for t in (0, 0.25, 0.5, 0.75, 1)], 0.45, int(r.uniform(60, 230)))
    fibres = fib.mask()
    fibres2 = np.roll(fibres[::-1, ::-1], (37, 91), (0, 1))
    inner = np.maximum(d - leaf_x, np.maximum(top - y, y - bottom))           # 0 at the rim, negative inwards
    ragged = inner + cloud(shape, 26, 201) * 7 - 7
    age = 0.74 * np.exp(-np.logaddexp(0, -ragged / 5.0) * 5.0 / 17.0) + 0.46 * np.exp(-np.logaddexp(0, -(inner + cloud(shape, 70, 211) * 16) / 20.0) * 20.0 / 70.0)
    near = np.hypot(np.minimum(leaf_x - d, 260), np.minimum(np.minimum(y - top, bottom - y), 260))
    age += 0.30 * np.exp(-near / 60.0)
    base = PAPER * (1 + 0.020 * tooth)[..., None]
    base = mix(base, PAPER * np.array([0.965, 0.925, 0.845]), step(-1.2, 2.6, pulp) * 0.75)
    base = mix(base, PAPER * np.array([1.03, 1.035, 1.06]), step(-0.4, -2.2, pulp) * 0.6)
    base = mix(base, np.array([0.80, 0.585, 0.325]), np.clip(age, 0, 1) * 0.78)
    base = mix(base, np.array([0.62, 0.44, 0.26]), fibres * 0.15)
    base = mix(base, np.array([1.0, 0.965, 0.86]), fibres2 * 0.30)
    laid = 0.5 + 0.5 * np.cos(y * math.tau / 4.0 + noise(shape, 90, 221) * 0.8)
    base = base * (1 - 0.010 * laid - 0.012 * np.exp(-((((x - 30) % 92) - 46) / 0.9) ** 2))[..., None]
    # foxing and one old cup's ring, low enough to read over
    for i in range(26):
        px, py = r.choice([r.uniform(30, 150), r.uniform(560, 690), r.uniform(752, 860), r.uniform(1290, 1410)]), r.uniform(30, 770)
        q = np.hypot(x - px, y - py) / r.uniform(2.0, 7.5)
        base = mix(base, np.array([0.66, 0.43, 0.22]), np.exp(-q ** 2) * r.uniform(0.10, 0.30))
    for px, py, pr, k in ((1338, 716, 58, 0.13), (96, 92, 40, 0.08)):
        q = np.hypot(x - px, (y - py) * 1.03) + cloud(shape, 26, 231) * 1.2
        ring = np.exp(-((q - pr) / 2.0) ** 2) * (0.45 + 0.55 * step(-0.6, 1.0, cloud(shape, 50, 241))) + 0.25 * (1 - step(pr - 6, pr, q))
        base = mix(base, np.array([0.58, 0.37, 0.19]), ring * k)
    # the leaf's curve: it climbs steeply out of the gutter, lies almost flat, and bends a little down at the fore-edge
    slope = 2.9 * np.exp(-d / 11.0) + 0.50 * np.exp(-d / 62.0) + 0.05 * np.exp(-d / 190.0) - 0.16 * step(560, 700, d)
    wave = cloud(shape, 120, 251, 2) * 0.9
    gy, gx = np.gradient(wave * 2.0 + tooth * 0.05)
    nx = -slope * np.where(x < 720, -1, 1) * -1                               # (left leaf falls to the right, the right one to the left)
    nx = np.where(x < 720, slope, -slope)
    n = np.stack([nx - gx * 0.9, -gy * 0.9, np.ones(shape)], -1)
    n /= np.linalg.norm(n, axis=-1, keepdims=True)
    light = 0.44 + 0.56 * np.clip(n @ LAMP, 0, 1) / LAMP[2]
    light *= 1 - 0.66 * np.exp(-d / 8.5) - 0.17 * np.exp(-d / 46.0) * np.where(x < 720, 1.0, 1.15)
    light *= 1.03 - 0.07 * step(200, 1500, x + y * 0.55)                      # the lamp's own fall-off
    sheet = base * np.minimum(light, 1.10)[..., None]
    sheet = mix(sheet, sheet * np.array([1.05, 0.80, 0.58]), np.clip(1.15 * (1 - light), 0, 1))
    sheet = mix(sheet, np.array([0.99, 0.94, 0.80]), 0.55 * np.exp(-((edge + 1.2) / 0.8) ** 2) * (d > 300))
    # the printed frame: a thick and a thin rule, and a leaf-scroll in each corner
    orn = Pen(shape, U, (X0, Y0))
    for side in (-1, 1):
        a, b = 720 + side * 46, 720 + side * 673
        lx, rx = min(a, b), max(a, b)
        ty, by = 38, 757
        for inset, ww in ((0, 1.5), (4.6, 0.65)):
            q = 30
            x0, x1, y0, y1 = lx + inset, rx - inset, ty + inset, by - inset
            for px, py, sx, sy in ((x0, y0, 1, 1), (x1, y0, -1, 1)):
                orn.line([(px, py + sy * q), (px + sx * 9, py + sy * q)], ww * 0.8)
                orn.line([(px + sx * q, py), (px + sx * q, py + sy * 9)], ww * 0.8)
            orn.line([(x0 + q, y0), (x1 - q, y0)], ww); orn.line([(x0, y1), (x1, y1)], ww)
            orn.line([(x0, y0 + q), (x0, y1)], ww); orn.line([(x1, y0 + q), (x1, y1)], ww)
        for px, sx in ((lx, 1), (rx, -1)):
            for py, sy in ((ty, 1),):                # (the lower corners are plain: what can be pressed stands there)
                P = lambda a, b: (px + sx * a, py + sy * b)
                F = lambda pts: [P(*q) for q in pts]
                orn.swell(F(bezier((1, 1), (16, 4), (26, 15), (30, 33))), 0.7, 2.7)
                orn.swell(F(bezier((1, 1), (4, 16), (15, 26), (33, 30))), 0.7, 2.7)
                orn.swell(F(curl((37.5, 21.5), 9.5, 2.0, 2.5, -3.9)), 0.6, 1.9)
                orn.swell(F(curl((21.5, 37.5), 9.5, 2.0, -0.95, 5.45)), 0.6, 1.9)
                orn.swell(F(bezier((34, 30), (46, 30), (54, 22), (66, 12))), 0.5, 1.7)
                orn.swell(F(bezier((30, 34), (30, 46), (22, 54), (12, 66))), 0.5, 1.7)
                orn.disc(P(69, 10.5), 1.8); orn.disc(P(10.5, 69), 1.8); orn.disc(P(8, 8), 2.0)
        orn.star(((lx + rx) / 2, ty), 9, 0.28); orn.star(((lx + rx) / 2, by), 9, 0.28)
    ink = np.clip(orn.mask() * (0.78 + 0.16 * pulp + 0.14 * tooth), 0, 1)
    sheet = mix(sheet, sheet * 0.35 + np.array([0.40, 0.235, 0.10]) * 0.52, ink * 0.74)
    col = mix(col, sheet, leaf)
    # the headbands: silk sewn over the spine's ends, half hidden by the leaves
    for by, s in ((15.5, 1), (779.5, -1)):
        u = (x - 720) / 27.0
        bd = np.hypot(u * 7, y - by - s * (1 - u * u) * 3.0) - 5.5
        bd = np.maximum(np.abs(x - 720) - 27, np.abs(y - by - s * 4.0 * np.exp(-(d / 14.0) ** 2)) - 4.2)
        m = 1 - step(-0.5, 0.5, bd)
        stripe = (np.floor((x + y * 0.5) / 4.2) % 2)
        thread = mix(np.tile(np.array([0.50, 0.11, 0.10]), shape + (1,)), np.array([0.90, 0.72, 0.38]), stripe)
        round_ = np.clip(1 - ((y - by - s * 4.0 * np.exp(-(d / 14.0) ** 2)) / 5.0) ** 2, 0, 1) ** 0.5
        col = mix(col, thread * (0.35 + 0.75 * round_)[..., None] * (1 - 0.5 * np.exp(-(d / 5.0) ** 2))[..., None], m)
    alpha = np.maximum(alpha, leaf)
    # --- where ribbons may go: a stitched slit in the fore-edge of the left leaf is drawn by the game (it can be empty or full)
    # the book's own shadow on whatever it lies on
    sh = np.roll(blur(alpha, 10 * U), (int(9 * U), int(4 * U)), (0, 1))
    full = alpha + (1 - alpha) * np.clip(sh, 0, 1) * 0.62
    col = col * (alpha / np.maximum(full, 1e-4))[..., None]
    col = np.clip(col, 0, 1) ** 1.0
    im = save(col, full, os.path.join(out, "open_book.webp"), 86)
    # the same leaves and leather for the book in the hand
    small = im.crop([int((v - o) * SCALE) for v, o in ((-26, X0), (-24, Y0), (1466, X0), (824, Y0))]).resize((1120, 636), Image.LANCZOS)
    small.save(os.path.join(out, "hand_book.webp"), quality=86, method=6)
    print("hand_book.webp", small.size, os.path.getsize(os.path.join(out, "hand_book.webp")) // 1024, "KB")


# ------------------------------------------------------------------------------------------------ the small matter

def field(w, h, scale):
    """A small picture of w x h units: its pixel grid in units, and its shape."""
    shape = (int(round(h * scale)), int(round(w * scale)))
    y, x = (np.mgrid[0:shape[0], 0:shape[1]] + 0.5) / scale
    return x, y, shape


def over(col, alpha, top, m):
    """Lay a colour over what is there (straight alpha)."""
    a = m + alpha * (1 - m)
    return (top * m[..., None] + col * (alpha * (1 - m))[..., None]) / np.maximum(a, 1e-5)[..., None], a


def drop(mask, scale, dx, dy, soft, k):
    return np.roll(blur(mask, soft * scale), (int(dy * scale), int(dx * scale)), (0, 1)) * k


def silk(out):
    """One weave for every ribbon: grey, to be dyed. Warp threads run along it; slubs and a watered sheen keep it from being even."""
    shape = (128, 512)
    y, x = np.mgrid[0:shape[0], 0:shape[1]].astype(float)
    warp = np.cos(y * math.tau / 4.0) ** 2
    weft = np.cos(x * math.tau / 4.0) ** 2
    twill = ((x // 2 + y // 2) % 4) / 3.0
    slub = noise(shape, 1.0, 5, (0.8, 26.0)) * 0.30 + noise(shape, 1.0, 6, (9.0, 0.7)) * 0.12
    water = np.sin(y / 128.0 * math.tau * 3 + noise(shape, 14, 7, (1.0, 2.2)) * 1.5)
    v = 0.60 + 0.085 * (warp * (1 - 0.6 * twill) - 0.35) + 0.05 * (weft - 0.5) + 0.040 * slub + 0.045 * water
    save(np.repeat(v[..., None], 3, 2), None, os.path.join(out, "silk.webp"), 90)


def ink(out):
    """How dense the ink lies along a stroke, and where it gathered."""
    shape = (64, 512)
    a = cloud(shape, 9, 11, 3) * 0.5 + noise(shape, 1.0, 15, (0.6, 9.0)) * 0.35 + noise(shape, 0.8, 16) * 0.22
    v = np.clip(0.55 + 0.17 * a, 0, 1)
    save(np.repeat(v[..., None], 3, 2), None, os.path.join(out, "ink.webp"), 88)


def wash(out):
    """Three blots of thin paint: white with an alpha, tinted by the game. The colour gathers at its dried edge."""
    n = 256
    sheets = []
    for k in range(3):
        y, x = (np.mgrid[0:n, 0:n] + 0.5) / n * 2 - 1
        a = np.arctan2(y, x); rr = np.hypot(x, y)
        r = np.random.default_rng(300 + k)
        edge = 0.80 + sum(r.uniform(0.01, 0.055) * np.cos(a * j + r.uniform(0, 6.28)) for j in (2, 3, 4, 5, 7, 11)) + noise((n, n), 7, 310 + k) * 0.018
        d = rr - edge
        body = 1 - step(-0.035, 0.012, d)
        rim = np.exp(-((d + 0.045) / 0.030) ** 2)
        v = body * (0.50 + 0.11 * cloud((n, n), 26, 320 + k) + 0.05 * noise((n, n), 1.0, 330 + k)) + rim * 0.26 * step(-1.4, 0.8, cloud((n, n), 20, 340 + k))
        for j in range(5):
            p, q = r.uniform(0, 6.28), r.uniform(0.86, 0.96)
            v = np.maximum(v, 0.45 * (1 - step(0.012, 0.030, np.hypot(x - math.cos(p) * q, y - math.sin(p) * q) * r.uniform(0.7, 1.6))))
        sheets.append(v)
    v = np.concatenate(sheets, 1)
    save(np.ones(v.shape + (3,)), v, os.path.join(out, "wash.webp"), 90)


def astrolabe(out):
    """The ring round a spell: an old instrument's limb in gold leaf with the 28 schools' signs cut into it, its scale, its star
    pointers; engraved lines on the paper inside. 340 x 340 units; the clear field inside has a radius of 112."""
    S, half = 2.0, 170.0
    x, y, shape = field(half * 2, half * 2, S)
    x, y = x - half, y - half
    rr, a = np.hypot(x, y), np.arctan2(y, x)
    pen = lambda: Pen(shape, S, (-half, -half))
    col = np.zeros(shape + (3,)); alpha = np.zeros(shape)
    sepia = np.array([0.335, 0.195, 0.085])
    # engraved on the paper: the sky's circles, faint
    e = pen()
    for c, r in (((0, 0), 116), ((0, 0), 112.6)):
        e.ring(c, r, 0.9 if r > 114 else 0.45)
    for i in range(120):
        t = math.tau * i / 120
        r0 = 116.0
        r1 = 121.5 if i % 10 == 0 else (119.6 if i % 5 == 0 else 118.2)
        e.line([(math.cos(t) * r0, math.sin(t) * r0), (math.cos(t) * r1, math.sin(t) * r1)], 0.9 if i % 10 == 0 else 0.55)
    f = pen()
    for c, r in (((0, -26), 74), ((0, 12), 99)):
        f.ring(c, r, 0.7)
    for t in range(0, 180, 30):
        q = math.radians(t + 15)
        for s in (-1, 1):
            f.line([(math.cos(q) * s * 30, math.sin(q) * s * 30), (math.cos(q) * s * 111, math.sin(q) * s * 111)], 0.5)
    col, alpha = over(col, alpha, np.tile(sepia, shape + (1,)), e.mask() * 0.78)
    col, alpha = over(col, alpha, np.tile(sepia, shape + (1,)), f.mask() * 0.13 * (rr < 112))
    # the limb: gold leaf laid a little proud of the paper
    lump = cloud(shape, 12, 401) * 0.5
    d = np.maximum(122.5 - rr, rr - 145.5) + 0.25 * lump
    points = np.full(shape, 99.0)
    for i in range(8):
        t = i * math.pi / 4
        u = x * math.cos(t) + y * math.sin(t); v = -x * math.sin(t) + y * math.cos(t)
        if i % 2 == 0:                               # four long rays outside, each with a flame inside
            ray = np.maximum(np.abs(v) - np.clip((166 - u) * 0.34, 0, 7.5), np.maximum(140 - u, u - 166))
            flame = np.maximum(np.abs(v) - np.clip((u - 101) * 0.24, 0, 4.6), np.maximum(u - 124, 101 - u))
            points = np.minimum(points, np.minimum(ray, flame))
        else:
            points = np.minimum(points, np.hypot(u - 149, v) - 5.2)
            points = np.minimum(points, np.maximum(np.abs(v) - np.clip((160 - u) * 0.30, 0, 3), np.maximum(150 - u, u - 160)))
    d = np.minimum(d, points)
    m = 1 - step(-0.35, 0.35, d)
    height = 2.6 * np.clip(-d / 2.4, 0, 1) ** 0.6 + lump * 0.16
    g = pen()
    g.ring((0, 0), 126.3, 0.8); g.ring((0, 0), 142.0, 0.8)
    glyphs = json.load(open(os.path.join(ROOT, "data", "glyphs.json")))["symbols"]
    signs = [q["symbol"] for q in json.load(open(os.path.join(ROOT, "data", "schools.json")))["schools"]]
    for i, s in enumerate(signs):
        t = math.tau * (i + 0.5) / len(signs) - math.pi / 2
        flat = glyphs[s]["templates"][0]
        q = np.array(flat).reshape(-1, 2); q = (q - (q.max(0) + q.min(0)) / 2) / max(np.ptp(q, 0).max(), 1e-6) * 9.6
        c, sn = math.cos(t + math.pi / 2), math.sin(t + math.pi / 2)
        g.line([(math.cos(t) * 134.2 + u * c - v * sn, math.sin(t) * 134.2 + u * sn + v * c) for u, v in q], 1.15)
        b = math.tau * i / len(signs) - math.pi / 2
        g.disc((math.cos(b) * 134.2, math.sin(b) * 134.2), 0.9)
    cut = g.mask() * m
    height -= blur(cut, 0.7) * 1.5
    gold = metal(normal(blur(height, 0.7), 0.50 * S), rough=noise(shape, 0.9, 402) * 0.02 + cloud(shape, 20, 403) * 0.05)
    gold = mix(gold, np.array([0.235, 0.125, 0.045]), cut * 0.86)
    gold = gold * (1 - 0.55 * np.exp(-(d / 0.55) ** 2))[..., None]
    sh = np.clip(drop(m, S, 1.6, 2.4, 1.9, 0.52) * (1 - m), 0, 1)
    col, alpha = over(col, alpha, np.tile(np.array([0.22, 0.12, 0.05]), shape + (1,)), sh)
    bare = np.clip(1.02 - 0.42 * step(1.2, 2.3, cloud(shape, 7, 404, 3)), 0, 1)     # (leaf that has flaked in places)
    col, alpha = over(col, alpha, gold, m * bare)
    save(col, alpha, os.path.join(out, "astrolabe.webp"), 88)


def plate_button(out):
    """A brass plate with hollow corners, for the one thing a page wants you to do. Nine-patch, 30 units of margin."""
    S = 1.5
    w, h = 190, 66
    x, y, shape = field(w, h, S)
    d = box_sd(x, y, 6, 4, w - 6, h - 8, 3)
    for cx in (6, w - 6):
        for cy in (4, h - 8):
            d = np.maximum(d, 8.5 - np.hypot(x - cx, y - cy))
    m = 1 - step(-0.4, 0.4, d)
    hgt = 4.2 * np.clip(-d / 3.4, 0, 1) ** 0.6
    groove = np.exp(-((d + 7.0) / 0.9) ** 2)
    hgt -= groove * 1.5
    for cx in (19.5, w - 19.5):
        r = np.hypot(x - cx, y - (h - 4) / 2)
        hgt += np.where(r < 3.4, np.sqrt(np.clip(3.4 ** 2 - r ** 2, 0, None)) * 0.95, 0) - 1.2 * np.exp(-((r - 4.4) / 0.8) ** 2)
    n = normal(blur(hgt, 0.7), 0.6 * S)
    brushed = noise(shape, 0.7, 501, (0.6, 30.0)) * 0.020
    col = metal(n, rough=brushed + 0.05 * (0.5 - y / h))
    col = mix(col, np.array([0.17, 0.10, 0.045]), groove * 0.50)
    sh = drop(m, S, 1.2, 3.0, 1.8, 0.58)
    col, a = over(np.tile(np.array([0.16, 0.08, 0.03]), shape + (1,)), sh * (1 - m), col, m)
    save(col, a, os.path.join(out, "button_brass.webp"), 90)


def tab_button(out):
    """A tab of dyed leather glued to a leaf's head: gold line, stitched. Nine-patch; its foot is under the leaf's edge."""
    S = 1.5
    w, h = 170, 70
    x, y, shape = field(w, h, S)
    d = np.maximum(box_sd(x, y, 5, 4, w - 5, h + 30, 11), y - (h - 5))
    m = 1 - step(-0.4, 0.4, d)
    g = grain(shape, 6, 511)
    hgt = 3.2 * np.clip(-box_sd(x, y, 5, 4, w - 5, h + 30, 11) / 4.0, 0, 1) ** 0.5 + g * 0.55
    line = np.exp(-((box_sd(x, y, 5, 4, w - 5, h + 30, 11) + 6.0) / 0.75) ** 2)
    hgt -= blur(line, 0.7) * 1.2
    n = normal(hgt, 0.6 * S)
    teal = np.array([0.085, 0.275, 0.275])
    col = lit(mix(teal * 0.62, teal * 1.16, 0.25 + 0.75 * g), n, 0.13 * g, 24, 0.45)
    col = mix(col, metal(normal(blur(hgt, 0.5), 0.5 * S)), line * 0.92)
    col = col * (1 - 0.45 * step(h - 22, h - 5, y))[..., None]
    sh = drop(m, S, 1.5, 2.0, 2.2, 0.55)
    col, a = over(np.zeros(shape + (3,)), sh * (1 - m) * (y < h - 5), col, m)
    save(col, a, os.path.join(out, "button_tab.webp"), 90)


def slip_button(out):
    """A slip of paler paper pasted on the leaf: torn edges, a thin rule, its own shadow. Nine-patch, 22 units of margin."""
    S = 1.5
    w, h = 170, 66
    x, y, shape = field(w, h, S)
    d = box_sd(x, y, 5, 4, w - 5, h - 8, 2.5) + noise(shape, 2.6, 521) * 0.30 + noise(shape, 1.0, 522) * 0.14
    m = 1 - step(-0.4, 0.4, d)
    base = np.array([0.985, 0.935, 0.800]) * (1 + 0.016 * noise(shape, 0.9, 523) + 0.012 * cloud(shape, 18, 524))[..., None]
    base = mix(base, np.array([0.80, 0.60, 0.35]), 0.50 * np.exp(np.clip(d, -60, 0) / 3.2))
    base = base * (1.02 - 0.06 * y / h)[..., None]
    rule = np.exp(-((box_sd(x, y, 5, 4, w - 5, h - 8, 2.5) + 5.5) / 0.55) ** 2)
    base = mix(base, np.array([0.52, 0.33, 0.15]), rule * 0.72)
    base = mix(base, np.array([1.0, 0.985, 0.92]), 0.7 * np.exp(-((d + 1.0) / 0.6) ** 2) * (y < h / 2))
    sh = drop(m, S, 1.3, 2.6, 1.5, 0.50)
    col, a = over(np.tile(np.array([0.26, 0.14, 0.05]), shape + (1,)), sh * (1 - m), base, m)
    save(col, a, os.path.join(out, "button_slip.webp"), 90)


def focus(out):
    """Where the pad or the keyboard is: a line of light with a star at each corner. Nine-patch, 24 units of margin."""
    S = 1.5
    w, h = 120, 90
    x, y, shape = field(w, h, S)
    d = np.abs(box_sd(x, y, 12, 12, w - 12, h - 12, 4))
    line = np.exp(-(d / 1.15) ** 2)
    glow = 0.50 * np.exp(-d / 4.2)
    p = Pen(shape, S)
    for cx in (12, w - 12):
        for cy in (12, h - 12):
            p.star((cx, cy), 9.5, 0.27)
    st = p.mask()
    glow = np.maximum(glow, blur(st, 3 * S) * 1.1)
    a = np.clip(np.maximum(np.maximum(line, st), glow) * np.minimum(1, np.minimum(np.minimum(x, w - x), np.minimum(y, h - y)) / 3.0), 0, 1)
    col = mix(np.tile(np.array([0.93, 0.50, 0.10]), shape + (1,)), np.array([1.0, 0.86, 0.50]), np.maximum(line, st))
    save(col, a, os.path.join(out, "focus.webp"), 92)


def seal(out):
    """A seal of red wax with the academy's star: this spell is known."""
    S, n = 3.0, 60
    x, y, shape = field(n, n, S)
    x, y = x - n / 2, y - n / 2
    rr, a = np.hypot(x, y), np.arctan2(y, x)
    edge = 23.0 + 1.5 * np.cos(a * 3 + 1) + 1.2 * np.cos(a * 5 + 2.2) + 0.8 * np.cos(a * 8)
    d = rr - edge
    m = 1 - step(-0.4, 0.4, d)
    hgt = 5.6 * np.clip(-d / 5.0, 0, 1) ** 0.55
    press = 1 - step(16.0, 17.6, rr)
    hgt -= press * 2.4
    p = Pen(shape, S, (-n / 2, -n / 2))
    p.star((0, 0), 14.5, 0.33); p.star((0, 0), 9.0, 0.36, turn=math.pi / 4); p.ring((0, 0), 14.8, 0.8)
    hgt += blur(p.mask(), 1.0) * 1.9
    hgt += cloud(shape, 12, 531) * 0.12
    nrm = normal(blur(hgt, 1.1), 0.55 * S)
    wax = np.array([0.60, 0.085, 0.060])
    col = lit(mix(np.tile(wax, shape + (1,)), wax * 0.62, press * 0.35), nrm, 0.62, 30, 0.42)
    col += (np.clip(-nrm[..., 1] - 0.2, 0, 1) * 0.12)[..., None] * np.array([1, 0.55, 0.4])
    sh = drop(m, S, 1.3, 2.2, 1.6, 0.58)
    col, al = over(np.tile(np.array([0.22, 0.08, 0.03]), shape + (1,)), sh * (1 - m), col, m)
    save(col, al, os.path.join(out, "seal.webp"), 90)


def slit(out):
    """A place for a ribbon: a slit in a patch sewn to the leaf's edge. 26 x 76 units, its middle on the edge."""
    S = 2.0
    w, h = 26, 76
    x, y, shape = field(w, h, S)
    d = box_sd(x, y, 5, 4, w - 6, h - 6, 4)
    m = 1 - step(-0.4, 0.4, d)
    g = grain(shape, 6, 541)
    hgt = 2.2 * np.clip(-d / 2.2, 0, 1) ** 0.6 + 0.4 * g
    mid = 12.5
    cut = np.hypot((x - mid) / 1.35, np.maximum(np.abs(y - (h - 2) / 2) - 24, 0) / 2.0) - 1.0
    hgt -= 3.6 * np.exp(-(np.clip(cut, 0, 9) / 1.2) ** 2)
    col = lit(mix(LEATHER * 0.9, LEATHER * 1.7, g), normal(blur(hgt, 0.5), 0.6 * S), 0.16 * g, 24, 0.45)
    th = Pen(shape, S)
    for i in range(9):
        yy = 11 + i * 6.5
        for xx in (7.6, 17.3):
            th.line([(xx - 0.9, yy - 1.9), (xx + 0.9, yy + 1.9)], 1.5)
    tm = th.mask()
    col = col * (1 - 0.55 * np.clip(np.roll(blur(tm, 1.3), (2, 1), (0, 1)) - tm, 0, 1))[..., None]
    col = mix(col, np.array([0.93, 0.76, 0.42]), tm * 0.95)
    col = mix(col, np.array([0.035, 0.016, 0.012]), 1 - step(-0.3, 0.5, cut))
    sh = drop(m, S, 0.9, 1.5, 1.3, 0.55)
    col, a = over(np.tile(np.array([0.2, 0.1, 0.04]), shape + (1,)), sh * (1 - m), col, m)
    save(col, a, os.path.join(out, "slit.webp"), 92)


def back(out):
    """The closed book's board, seen on the back of the book in the hand: 373 x 424 pixels, the same leather, gold and corners."""
    w, h, S = 373.0, 424.0, 1.0
    x, y, shape = field(w, h, S)
    d = box_sd(x, y, 0, 0, w, h, 7)
    g = grain(shape, 6, 551)
    hgt = 5 * np.clip(-d / 6.0, 0, 1) ** 0.5 + g * 0.8
    p = Pen(shape, S)
    for k, ww in ((15, 2.0), (21, 1.0), (62, 1.2)):
        p.line([(k, k), (w - k, k), (w - k, h - k), (k, h - k), (k, k)], ww)
    c = (w / 2, h / 2)
    for r, ww in ((92, 2.0), (86, 1.0), (52, 1.3)):
        p.ring(c, r, ww)
    for i in range(8):
        t = i * math.pi / 4
        p.star((c[0] + math.cos(t) * 69, c[1] + math.sin(t) * 69), 11, 0.3, turn=t)
    for i in range(7):
        for yy in (41, h - 41):
            p.star((88 + i * (w - 176) / 6, yy), 8, 0.3)
    for i in range(8):
        for xx in (41, w - 41):
            p.star((xx, 92 + i * (h - 184) / 7), 8, 0.3)
    tool = p.mask()
    hgt -= blur(tool, 0.8) * 2
    col = lit(mix(LEATHER * 0.55, LEATHER * 1.25, 0.2 + 0.8 * g), normal(hgt, 0.7), 0.18 * g, 24, 0.42)
    col = mix(col, metal(normal(blur(hgt, 0.6), 0.5)), tool)
    bh = np.zeros(shape); bm = np.zeros(shape)
    for cx, sx in ((0, 1), (w, -1)):
        for cy, sy in ((0, 1), (h, -1)):
            u, v = (x - cx) * sx, (y - cy) * sy
            q = np.maximum(u + v - 92 + 6 * np.cos((u - v) * 0.10), np.maximum(-u, -v))
            bm = np.maximum(bm, 1 - step(-0.5, 0.5, q)); bh = np.maximum(bh, 5 * np.clip(-q / 4, 0, 1) ** 0.6)
            r = np.hypot(u - 22, v - 22); bh += np.where(r < 8, np.sqrt(np.clip(64 - r * r, 0, None)), 0) * 0.8
    r = np.hypot(x - c[0], y - c[1])
    sd = np.minimum(r - 30, 99)
    bm = np.maximum(bm, 1 - step(-0.5, 0.5, sd)); bh = np.maximum(bh, 7 * np.clip(-sd / 5, 0, 1) ** 0.6)
    st = Pen(shape, S); st.star(c, 27, 0.32); st.star(c, 17, 0.34, turn=math.pi / 4)
    bh += blur(st.mask(), 1) * 3
    col = mix(col, metal(normal(blur(bh, 0.9), 0.7), rough=noise(shape, 0.8, 552) * 0.02), bm)
    save(col, None, os.path.join(out, "hand_back.webp"), 86)


def brush(out):
    """One pass of a wide wet brush behind a line of the list: white with an alpha. 600 x 96; the ends are not for stretching."""
    w, h = 600, 96
    y, x = np.mgrid[0:h, 0:w].astype(float)
    hair = noise((h, w), 1.0, 601, (1.3, 90.0)); slow = noise((h, w), 26, 602, (0.5, 2.0)) * 2.6
    d = np.maximum(np.abs(y - h / 2 + slow * 0.5) - 39 - noise((h, w), 9, 603) * 1.5, np.maximum(12 + hair * 3.2 + 0.05 * np.abs(y - 48) - x, x - (w - 17) - hair * 7.0))
    body = 1 - step(-2.2, 1.0, d)
    v = body * (0.62 + 0.10 * hair + 0.09 * cloud((h, w), 30, 604)) + 0.30 * np.exp(-((d + 2.5) / 1.7) ** 2)
    save(np.ones((h, w, 3)), v * 0.95, os.path.join(out, "brush.webp"), 88)


def rule(out):
    """A line drawn with a graver: it swells to a small lozenge with two drops. 560 x 20 units."""
    S, w, h = 2.0, 560, 20
    p = Pen((int(h * S), int(w * S)), S)
    for s in (-1, 1):
        p.swell([(w / 2 + s * (16 + i * (w / 2 - 20) / 60), h / 2) for i in range(61)], 0.5, 1.5)
        p.line([(w / 2 + s * 13, h / 2), (w / 2 + s * 90, h / 2)], 1.25)
        p.disc((w / 2 + s * 14, h / 2), 1.9)
    p.star((w / 2, h / 2), 8.5, 0.36)
    m = p.mask()
    save(np.tile(np.array([0.40, 0.235, 0.10]), m.shape + (1,)), m * 0.80, os.path.join(out, "rule.webp"), 90)


ALL = ["plate", "brush", "rule", "silk", "ink", "wash", "astrolabe", "plate_button", "tab_button", "slip_button", "focus", "seal", "slit", "back"]

if __name__ == "__main__":
    out = os.path.join(ROOT, "art", "book")
    os.makedirs(out, exist_ok=True)
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or ALL
    for name in names:
        globals()[name](out)
