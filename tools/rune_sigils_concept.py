#!/usr/bin/env python3
"""Concept board for docs/style/rune_sigils.md: one painted rune sigil per school, in voxel style.

Each panel is the waiting sigil seen from above (one 2 cm floor voxel = one cell, stepped edges), painted as the doc's
layers: the carved relief (a height map, shaded by the moon from the top left), the emissive inlay in the cut, the
school's matter on top, and a bounded glow. Under it a strip shows the same sigil at its true on-screen size from the
foe's magister camera at 4 m, 12 m and 25 m (bible 6.9: 48.6 px/m at 12 m, 900p), foreshortened by the view pitch;
the 25 m view uses the far LOD of the doc (lines thickened, matter dropped).

Concept only: the numbers are the doc's, the colours are data/vfx.json's palettes (blades: the doc's proposal).
Run: python3 tools/rune_sigils_concept.py  ->  shots/rune_sigils_concept.png
"""
import json
import math
import os

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "shots", "rune_sigils_concept.png")
N = 140          # cells per panel side (2.8 m)
PX = 3           # pixels per cell
C = N / 2.0
R = 50.0         # the sigil's outer radius in cells (small rune: 1.0 m)
RNG = np.random.default_rng(7)


def hx(h):
    h = h.lstrip("#")
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)])


def pal():
    d = json.load(open(os.path.join(ROOT, "data", "vfx.json")))
    out = {}
    for s in ["fire", "water", "earth", "air", "ice", "telekinesis"]:
        out[s] = {k: hx(v) for k, v in d["vfx.school.%s.palette" % s]["value"].items()}
    # blades: no vfx palette yet; the doc's proposal (schools.json #fff096 is the glint)
    out["blades"] = {k: hx(v) for k, v in {"core": "#ffffff", "body": "#c9ced6", "edge": "#3a3f47",
                                           "accent": "#fff096", "matter": "#7d848f", "light": "#fff6c0"}.items()}
    return out


P = pal()
GLYPHS = json.load(open(os.path.join(ROOT, "data", "glyphs.json")))["symbols"]
SYMBOL = {"fire": "M", "water": "wave", "earth": "square", "air": "spiral", "ice": "triangle",
          "telekinesis": "C", "blades": "barb"}

ys, xs = np.mgrid[0:N, 0:N]
X = xs - C + 0.5
Y = ys - C + 0.5
RR = np.hypot(X, Y)
TH = np.arctan2(X, -Y) % (2 * math.pi)   # 0 = up (away from the caster), clockwise


# ------------------------------------------------------------------ masks

def seg_dist(ax, ay, bx, by):
    dx, dy = bx - ax, by - ay
    L2 = dx * dx + dy * dy
    if L2 < 1e-9:
        return np.hypot(X - ax, Y - ay)
    t = np.clip(((X - ax) * dx + (Y - ay) * dy) / L2, 0, 1)
    return np.hypot(X - (ax + t * dx), Y - (ay + t * dy))


def poly(pts, w, closed=False):
    d = np.full((N, N), 1e9)
    pp = list(pts) + ([pts[0]] if closed else [])
    for (ax, ay), (bx, by) in zip(pp[:-1], pp[1:]):
        d = np.minimum(d, seg_dist(ax, ay, bx, by))
    return d <= w / 2.0


def ring(r0, r1, arcs=None):
    m = (RR >= r0) & (RR < r1)
    if arcs:
        a = np.zeros_like(m)
        for t0, t1 in arcs:
            t0, t1 = math.radians(t0) % (2 * math.pi), math.radians(t1) % (2 * math.pi)
            a |= ((TH >= t0) & (TH < t1)) if t0 < t1 else ((TH >= t0) | (TH < t1))
        m &= a
    return m


def ngon(n, r, rot=0.0):
    return [(r * math.sin(rot + 2 * math.pi * i / n), -r * math.cos(rot + 2 * math.pi * i / n)) for i in range(n)]


def glyph_pts(school, size, rot=0.0):
    t = GLYPHS[SYMBOL[school]]["templates"][0]
    pts = [(t[i], t[i + 1]) for i in range(0, len(t), 2)]
    lo = np.min(pts, axis=0)
    hi = np.max(pts, axis=0)
    k = size / max(hi[0] - lo[0], hi[1] - lo[1])
    mid = (lo + hi) / 2
    out = []
    for x, y in pts:
        u, v = (x - mid[0]) * k, (y - mid[1]) * k
        out.append((u * math.cos(rot) - v * math.sin(rot), u * math.sin(rot) + v * math.cos(rot)))
    return out


def script_band(r0, r1, seed, arcs=None, cw=3, gap=2, rows=5, density=0.55):
    """The micro-script: tiny stepped glyphs laid round the band (polar raster, so each glyph stands on the circle)."""
    rng = np.random.default_rng(seed)
    alphabet = [(rng.random((rows, cw)) < density) for _ in range(9)]
    for g in alphabet:   # every glyph has a spine so it reads as a letter, never noise
        g[:, rng.integers(0, cw)] = True
    m = ring(r0, r1, arcs)
    v = np.clip(((RR - r0) / (r1 - r0) * rows).astype(int), 0, rows - 1)
    s = TH * (r0 + r1) / 2.0
    slot = (s // (cw + gap)).astype(int)
    u = (s % (cw + gap)).astype(int)
    order = rng.integers(0, len(alphabet), 400)
    bits = np.zeros((N, N), bool)
    for gi, g in enumerate(alphabet):
        sel = m & (order[slot % 400] == gi) & (u < cw)
        bits[sel] = g[v[sel], np.clip(u[sel], 0, cw - 1)]
    return bits


# ------------------------------------------------------------------ the panel painter

class Panel:
    def __init__(self, school):
        self.s = school
        self.p = P[school]
        # night flagstones: 0.5 m slabs, mortar, per-cell value noise (moonlit cool grey)
        base = hx("#353b47")
        n = RNG.normal(0, 0.035, (N, N))
        slab = ((xs // 25 + (ys // 25) * 3) % 5) * 0.012
        A = base[None, None, :] * (1 + n + slab)[..., None]
        mortar = (xs % 25 == 0) | (ys % 25 == 0)
        A[mortar] *= 0.62
        self.A = A
        self.H = np.zeros((N, N), int)
        self.E = np.zeros((N, N, 3))
        self.cubes = []       # (cx, cy, size_cells, colour, height_cells, emissive)

    def cut(self, m, depth=1, dark=0.35, rim=None):
        """Carve: the cut goes down `depth` voxels; its floor is the dark groove; the floor round it scorches to rim."""
        self.H[m] = np.minimum(self.H[m], -depth)
        g = hx("#100e0d")
        self.A[m] = self.A[m] * dark + g * (1 - dark)
        if rim is not None:
            k, col = rim
            near = dilate(m, 2) & ~m
            self.A[near] = self.A[near] * (1 - k) + col * k

    def raise_(self, m, h, col, var=0.08):
        self.H[m] = np.maximum(self.H[m], h)
        self.A[m] = col * (1 + RNG.normal(0, var, (int(m.sum()), 1)))

    def inlay(self, m, col, e):
        self.E[m] += col * e

    def tint(self, m, col, k):
        self.A[m] = self.A[m] * (1 - k) + col * k

    def cube(self, x, y, size, col, h=1, emissive=0.0):
        self.cubes.append((x, y, size, np.array(col), h, emissive))

    def render(self, far=False):
        H = self.H.astype(float)
        ul = np.roll(np.roll(H, 1, 0), 1, 1)
        diff = np.clip(H - ul, -2, 2)
        shade = np.where(diff > 0, 1 + 0.32 * diff, 1 + 0.22 * diff)
        img = self.A * shade[..., None]
        E = self.E.copy()
        if far:   # the far LOD: the inlay thickened by one cell each side, matter dropped, energy kept
            E = np.maximum(E, np.stack([dilate_f(E[..., i], 1) for i in range(3)], -1) * 0.8)
        up = lambda a: np.kron(a, np.ones((PX, PX, 1)))
        I = up(img)
        Eu = up(E)
        if not far:
            I, Eu = self._cubes(I, Eu)
        glow1 = blur(Eu, PX * 1.0)
        glow2 = blur(Eu, PX * 3.5)
        out = I + Eu + 0.55 * glow1 + 0.22 * glow2
        out = 1 - np.exp(-1.25 * np.clip(out, 0, None)) if False else np.clip(out, 0, 1)
        return out

    def _cubes(self, I, Eu):
        for (x, y, size, col, h, em) in self.cubes:
            px0 = int((x + C - size / 2) * PX)
            py0 = int((y + C - size / 2) * PX)
            sp = max(PX, int(size * PX))
            off = int(h * PX * 0.9)
            # cast shadow toward the bottom right (moon top left)
            sx, sy = px0 + off, py0 + off
            I[sy:sy + sp, sx:sx + sp] *= 0.45
            blk = np.ones((sp, sp, 3)) * col
            e = max(1, sp // 4)
            blk[:e, :] *= 1.3
            blk[:, :e] *= 1.18
            blk[-e:, :] *= 0.62
            blk[:, -e:] *= 0.72
            if em > 0:
                Eu[py0:py0 + sp, px0:px0 + sp] += np.clip(blk, 0, 1) * em
                I[py0:py0 + sp, px0:px0 + sp] = I[py0:py0 + sp, px0:px0 + sp] * 0.2
            else:
                I[py0:py0 + sp, px0:px0 + sp] = np.clip(blk, 0, 1)
        return I, Eu


def dilate(m, r):
    out = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            if dx * dx + dy * dy <= r * r:
                out |= np.roll(np.roll(m, dy, 0), dx, 1)
    return out


def dilate_f(a, r):
    out = a.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            out = np.maximum(out, np.roll(np.roll(a, dy, 0), dx, 1))
    return out


def blur(a, sigma):
    im = Image.fromarray((np.clip(a, 0, 4) / 4 * 255).astype(np.uint8))
    im = im.filter(ImageFilter.GaussianBlur(sigma))
    return np.asarray(im).astype(float) / 255 * 4


# ------------------------------------------------------------------ the seven sigils

def outer_band(pn, seed, arcs=None, r_in=41, r_out=49, script_col=None, e=0.55, ring_e=0.35, depth=1, rim=None):
    """Layer 1: two bounding cuts with the micro-script band between them."""
    p = pn.p
    b1 = ring(r_out, r_out + 2, arcs)
    b0 = ring(r_in - 1, r_in + 1, arcs)
    sc = script_band(r_in + 2, r_out - 1, seed, arcs)
    for m in (b1, b0):
        pn.cut(m, depth, rim=rim)
        pn.inlay(erode_line(m), p["edge"] if script_col is None else script_col, ring_e)
    pn.cut(sc, 1)
    pn.inlay(sc, p["body"] if script_col is None else script_col, e)
    return b1 | b0 | sc


def erode_line(m):
    return m & np.roll(m, 1, 0) & np.roll(m, -1, 0) | (m & np.roll(m, 1, 1) & np.roll(m, -1, 1))


def sig_fire(pn):
    p = pn.p
    soot = p["matter"]
    # scorch: soot licks outward from the band, darker toward the cut
    sootm = (RR > 44) & (RR < 62) & (np.sin(TH * 9 + RR * 0.25) > 0.15 + (RR - 44) / 30)
    pn.tint(sootm, soot, 0.55)
    pn.tint((RR < 50), soot, 0.18)
    outer_band(pn, 11, script_col=p["edge"], e=0.9, ring_e=0.55, rim=(0.5, soot))
    # Layer 2: the up-triangle (fire rises) and six tongue spokes leaning clockwise, each tapering to a point
    tri = poly(ngon(3, 39), 3, closed=True)
    pn.cut(tri, 1)
    pn.inlay(tri, p["edge"], 0.75)
    for i in range(6):
        a0 = 2 * math.pi * i / 6 + math.pi / 6
        pts = []
        for j in range(9):
            t = j / 8
            r = 15 + t * 22
            a = a0 + 0.55 * t * t
            pts.append((r * math.sin(a), -r * math.cos(a)))
        for j in range(8):
            w = 4.0 - 3.0 * j / 8
            m = poly(pts[j:j + 2], w)
            pn.cut(m, 1)
            pn.inlay(m, p["body"] if j < 6 else p["accent"], 0.85 + 0.25 * (j / 8))
    # Layer 3, the focal point: the M, white-hot core over the body orange
    g = glyph_pts("fire", 20)
    gm = poly(g, 4)
    pn.cut(gm, 2, rim=(0.6, soot))
    pn.inlay(gm, p["body"], 1.0)
    pn.inlay(poly(g, 1.6), p["core"], 1.1)
    # Layer 4, matter: embers lodged in the cut (stepped flicker), a few rising
    lines = np.argwhere((pn.E.sum(-1) > 0.3) & (RR > 14))
    for k in RNG.choice(len(lines), 38, replace=False):
        y, x = lines[k]
        pn.cube(x - C + 0.5, y - C + 0.5, 1, p["accent"] if k % 3 else p["core"], 0, 1.2)
    for k in range(10):
        a = RNG.random() * 2 * math.pi
        r = 8 + RNG.random() * 34
        pn.cube(r * math.sin(a), -r * math.cos(a), 1, p["body"], 3 + RNG.integers(0, 4), 1.0)


def sig_water(pn):
    p = pn.p
    wet = hx("#1a2333")
    pn.tint((RR < 56), wet, 0.35)                  # the wet halo: the stone darkened by seep
    band = outer_band(pn, 23, script_col=p["accent"], e=0.45, ring_e=0.3)
    # Layer 2: three wavy channels (the cut is full of water: dark glassy blue, a crest where the wave peaks)
    for k, (r, ph) in enumerate([(35, 0.0), (27, 0.6), (19, 1.2)]):
        pts = []
        for j in range(97):
            a = 2 * math.pi * j / 96
            rr = r + 2.2 * math.sin(8 * a + ph)
            pts.append((rr * math.sin(a), -rr * math.cos(a)))
        m = poly(pts, 4)
        pn.cut(m, 2)
        pn.tint(m, p["body"], 0.85)
        crest = m & (np.sin(8 * TH + ph) > 0.45) & (RR > r)
        pn.inlay(crest, p["core"], 0.85)
        pn.inlay(m & ~crest, p["accent"], 0.18)
    # four conduits that feed the rings inward
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        m = poly([(18 * math.sin(a), -18 * math.cos(a)), (40 * math.sin(a), -40 * math.cos(a))], 3)
        pn.cut(m, 2)
        pn.tint(m, p["body"], 0.85)
        pn.inlay(m, p["accent"], 0.22)
    # Layer 3, focal: the wave, crest white over deep blue
    g = glyph_pts("water", 20)
    gm = poly(g, 4.5)
    pn.cut(gm, 2)
    pn.tint(gm, p["body"], 0.9)
    pn.inlay(gm, p["accent"], 0.35)
    pn.inlay(poly([(x, y - 1) for x, y in g], 1.6), p["core"], 1.05)
    # Layer 4, matter: droplets climbing up out of the channels (shaded blue, a white highlight)
    for k in range(22):
        a = RNG.random() * 2 * math.pi
        r = [19, 27, 35][k % 3] + RNG.normal(0, 1)
        pn.cube(r * math.sin(a), -r * math.cos(a), 1, p["accent"] * 0.9, 1 + (k % 4), 0.0)
    for k in range(6):
        a = RNG.random() * 2 * math.pi
        pn.cube(27 * math.sin(a), -27 * math.cos(a), 1, p["core"], 3, 0.6)


def sig_earth(pn):
    p = pn.p
    dust = p["matter"]
    # cracks: stepped zig-zags out past the band, seam gold low in them
    for i in range(8):
        a = 2 * math.pi * i / 8 + math.pi / 8 + RNG.normal(0, 0.08)
        pts = []
        r = 24
        while r < 64:
            pts.append((r * math.sin(a), -r * math.cos(a)))
            r += 4 + RNG.random() * 3
            a += RNG.normal(0, 0.09)
        m = poly(pts, 1.6)
        pn.cut(m, 1, dark=0.5)
        pn.inlay(m & (RR < 52), p["core"], 0.35)
    outer_band(pn, 37, script_col=p["core"], e=0.55, ring_e=0.45, depth=2)
    # Layer 2: the diamond and the square: an eight-point stone star, deep grooves, the seam glowing at the bottom
    for rot in (0.0, math.pi / 4):
        m = poly(ngon(4, 37, rot), 4, closed=True)
        pn.cut(m, 2)
        pn.inlay(poly(ngon(4, 37, rot), 1.4, closed=True), p["core"], 0.95)
    # Layer 3, focal: the square glyph as a raised stone block bound by gold seams
    blk = (np.abs(X) < 9) & (np.abs(Y) < 9)
    pn.raise_(blk, 2, p["body"] * 1.25, 0.1)
    sm = poly(glyph_pts("earth", 20), 2.2)
    pn.cut(sm, 1)
    pn.inlay(sm, p["core"], 1.15)
    # Layer 4, matter: seven stepped stone teeth on the band (the roots of the burst's seven spikes, rune.earth.spikes)
    for i in range(7):
        a = 2 * math.pi * i / 7
        cx, cy = 45 * math.sin(a), -45 * math.cos(a)
        for (w, h) in [(6, 1), (4, 2), (2, 3)]:
            pn.cube(cx, cy, w, np.clip(p["body"] * (1.45 + 0.3 * h), 0, 1), h, 0.0)
        pn.cube(cx, cy + 3, 2, p["core"], 0, 0.5)             # the seam glowing at the tooth's foot
        for k in range(4):
            pn.cube(cx + RNG.normal(0, 3), cy + RNG.normal(0, 3), 1, dust, 0, 0.0)


def sig_air(pn):
    p = pn.p
    dust = p["matter"]
    # the swept disc: cleaner, slightly paler floor inside, the dust heaped at its rim in open arcs
    pn.tint(RR < 47, hx("#4a515c"), 0.35)
    heap = ring(48, 54) & (np.sin(TH * 3 + RR * 0.12) > -0.2)
    pn.tint(heap, dust, 0.6)
    arcs = [(10, 95), (130, 215), (250, 335)]   # three open arcs: never a closed ring
    outer_band(pn, 41, arcs=arcs, script_col=p["edge"], e=0.28, ring_e=0.22)
    # each arc curls inward at its trailing end (the gust arm)
    for t0, t1 in arcs:
        pts = []
        for j in range(12):
            t = j / 11
            a = math.radians(t1) + 0.5 * t
            r = 49 - 14 * t
            pts.append((r * math.sin(a), -r * math.cos(a)))
        m = poly(pts, 2.2)
        pn.cut(m, 1, dark=0.55)
        pn.inlay(m, p["edge"], 0.22)
    # Layer 2: the triskele, three open spiral arms, dashed
    for i in range(3):
        a0 = 2 * math.pi * i / 3
        for j in range(18):
            if j % 3 == 2:
                continue
            t0, t1 = j / 18, (j + 1) / 18
            def pt(t):
                r = 8 + 28 * t
                a = a0 + 2.4 * t
                return (r * math.sin(a), -r * math.cos(a))
            m = poly([pt(t0), pt(t1)], 2.2 - 1.0 * t0)
            pn.cut(m, 1, dark=0.55)
            pn.inlay(m, p["body"], 0.28)
    # Layer 3, focal: the spiral glyph, pale and thin round the empty, swept eye (never dark: that is telekinesis)
    g = glyph_pts("air", 15)
    gm = poly(g, 2.2)
    pn.cut(gm, 1, dark=0.6)
    pn.inlay(gm, p["body"], 0.42)
    # Layer 4, matter: dust and grit drawn inward along the arms (shaded, no glow)
    for k in range(40):
        i = k % 3
        t = RNG.random()
        r = 10 + 40 * t
        a = 2 * math.pi * i / 3 + 2.4 * (r - 8) / 28 + RNG.normal(0, 0.12)
        pn.cube(r * math.sin(a), -r * math.cos(a), 1, dust * (0.9 + 0.3 * RNG.random()), 1 + (k % 2), 0.0)


def sig_ice(pn):
    p = pn.p
    rime = p["accent"]
    pn.tint((RR < 58) & (RNG.random((N, N)) < 0.18), rime * 0.75, 0.45)   # rime speckle round the seal
    # Layer 1: the hexagonal band (ice is straight lines), micro-script between two hexagons
    h_out = poly(ngon(6, 51), 2, closed=True)
    h_in = poly(ngon(6, 42), 2, closed=True)
    sc = script_band(44, 49, 53) & ~dilate(h_out, 1)
    for m in (h_out, h_in):
        pn.cut(m, 1)
        pn.inlay(m, p["edge"], 0.5)
    pn.cut(sc, 1)
    pn.inlay(sc, p["body"], 0.5)
    # Layer 2: six spokes with frost feathers growing off them at 60 degrees, stepped
    for i in range(6):
        a = 2 * math.pi * i / 6
        ux, uy = math.sin(a), -math.cos(a)
        m = poly([(12 * ux, 12 * uy), (42 * ux, 42 * uy)], 2.4)
        pn.cut(m, 1)
        pn.inlay(m, p["body"], 0.8)
        for r, L in [(20, 7), (28, 8), (35, 6)]:
            for sgn in (-1, 1):
                b = a + sgn * math.pi / 3
                f = poly([(r * ux, r * uy), (r * ux + L * math.sin(b), r * uy - L * math.cos(b))], 1.4)
                pn.cut(f, 1, dark=0.6)
                pn.inlay(f, p["accent"], 0.55)
    # Layer 3, focal: the triangle, two-tone facets, a star glint at its top vertex
    tri = ngon(3, 13)
    inside = np.ones((N, N), bool)
    for (ax, ay), (bx, by) in zip(tri, tri[1:] + tri[:1]):
        inside &= ((bx - ax) * (Y - ay) - (by - ay) * (X - ax)) >= 0
    pn.raise_(inside & (X < 0), 1, p["accent"], 0.03)
    pn.raise_(inside & (X >= 0), 1, p["body"] * 0.8, 0.03)
    tm = poly(tri, 1.6, closed=True)
    pn.inlay(tm, p["edge"], 0.2)
    pn.A[tm] *= 0.4
    for (vx, vy) in tri + ngon(6, 51):
        for dx, dy, s in [(0, 0, 1.3), (1, 0, .7), (-1, 0, .7), (0, 1, .7), (0, -1, .7), (2, 0, .4), (-2, 0, .4),
                          (0, 2, .4), (0, -2, .4)]:
            pn.cube(vx + dx, vy + dy, 1, p["core"], 1, 0.9 * s)
    # Layer 4, matter: frost crystals grown along the lines (shaded pale cubes, 1-2 voxels tall)
    lines = np.argwhere(pn.E.sum(-1) > 0.4)
    for k in RNG.choice(len(lines), 45, replace=False):
        y, x = lines[k]
        pn.cube(x - C + 0.5 + RNG.integers(-1, 2), y - C + 0.5 + RNG.integers(-1, 2), 1, rime * 0.95, 1 + k % 2, 0.0)


def sig_tk(pn):
    p = pn.p
    outer_band(pn, 67, script_col=p["body"], e=0.42, ring_e=0.42)
    # Layer 2: two closed lens rings floating a hand above the floor (their shadow offset), counter-rotating,
    # a near-white voxel every third
    for r in (31, 23):
        m = ring(r, r + 1.4)
        sh = np.roll(np.roll(m, 3, 0), 3, 1)
        pn.A[sh] *= 0.55
        pn.inlay(m, p["body"], 0.75)
        hot = m & ((TH * r).astype(int) % 9 == 0)
        pn.inlay(hot, p["core"], 0.6)
    # Layer 3, focal: the dark warped heart: the floor inside pulled toward the centre and darkened to 45%, a bright rim
    heart = RR < 12
    src_r = RR * (0.55 + 0.45 * (RR / 12) ** 2)
    sx = np.clip((C + X / np.maximum(RR, 1e-6) * src_r).astype(int), 0, N - 1)
    sy = np.clip((C + Y / np.maximum(RR, 1e-6) * src_r).astype(int), 0, N - 1)
    warped = pn.A[sy, sx]
    pn.A[heart] = warped[heart] * 0.45
    rim = ring(12, 14)
    pn.cut(rim, 1)
    pn.inlay(rim, p["body"], 1.0)
    pn.inlay(ring(12.4, 13.2) & ((TH * 12).astype(int) % 3 == 0), p["core"], 0.8)
    g = glyph_pts("telekinesis", 12)
    gm = poly(g, 1.4)
    pn.inlay(gm, p["edge"], 0.6)
    # Layer 4, matter: floor chips lifted out of the band, orbiting, violet under-rim; their sockets left dark
    for k in range(9):
        a = 2 * math.pi * k / 9 + 0.2
        r = 38 + (k % 2) * 2
        sx_, sy_ = 45 * math.sin(a + 0.35), -45 * math.cos(a + 0.35)
        pn.H[(np.abs(X - sx_) < 1.6) & (np.abs(Y - sy_) < 1.6)] = -1
        pn.A[(np.abs(X - sx_) < 1.6) & (np.abs(Y - sy_) < 1.6)] *= 0.3
        cx, cy = r * math.sin(a), -r * math.cos(a)
        pn.cube(cx, cy + 0.6, 3, p["body"], 0, 0.55)          # the violet rim under it
        pn.cube(cx, cy, 3 if k % 3 else 2, hx("#4a505c"), 4 + k % 3, 0.0)


def sig_blades(pn):
    p = pn.p
    # Layer 2 first (under the ring): fine tangential scratches, bright where they catch the moon
    for k in range(34):
        a = RNG.random() * 2 * math.pi
        r = 20 + RNG.random() * 18
        L = 4 + RNG.random() * 7
        ax, ay = r * math.sin(a), -r * math.cos(a)
        bx, by = ax + L * math.cos(a), ay + L * math.sin(a)
        m = poly([(ax, ay), (bx, by)], 1.0)
        pn.cut(m, 1, dark=0.75)
        pn.tint(m, hx("#aab2bd"), 0.45)
    hair = ring(29, 30.2)
    pn.cut(hair, 1)
    pn.inlay(hair, p["body"], 0.25)
    # Layer 1: the ring of edges: sixteen raised steel blades, each a wedge leaning clockwise, polished top, dark edge
    pn.cut(ring(39, 41), 1)
    pn.cut(ring(50, 51.5), 1)
    for i in range(16):
        a0 = 2 * math.pi * i / 16
        for j in range(10):
            t = j / 9
            r = 41 + 8.5 * (1 - t) * 0.2 + 0.0
            a = a0 + 0.30 * t
            rr = 42 + 7 * t
            w = 3.2 * (1 - t) + 0.8
            cx, cy = rr * math.sin(a), -rr * math.cos(a)
            m = (np.hypot(X - cx, Y - cy) <= w / 2 + 0.3)
            pn.raise_(m, 1, p["body"] * (0.95 + 0.15 * (1 - t)), 0.02)
        # the edge line: the blade's cutting side, dark steel
        pts = [((42 + 7 * t) * math.sin(a0 + 0.30 * t) + 1.2 * math.cos(a0), -(42 + 7 * t) * math.cos(a0 + 0.30 * t)
                + 1.2 * math.sin(a0)) for t in np.linspace(0, 1, 6)]
        pn.A[poly(pts, 1.0)] = p["edge"]
    # Layer 3, focal: the barb in polished steel inlay, one hot glint on its tip
    g = glyph_pts("blades", 26)
    gm = poly(g, 6)
    pn.cut(gm, 1)
    pn.raise_(poly(g, 4.2), 1, p["body"] * 1.05, 0.02)
    pn.A[poly([(x + 1, y + 1) for x, y in g], 1.2) & poly(g, 4.2)] = p["edge"]
    pn.A[poly([(x - 1, y - 1) for x, y in g], 1.2) & poly(g, 4.2)] = np.clip(p["body"] * 1.25, 0, 1)
    # Layer 4: glints (the school's pale gold, emissive, small): one travelling the ring, three on blade tips
    for (gx, gy, s) in [(g[-1][0], g[-1][1], 1.2), (0, -49, 1.0)] + \
            [(49 * math.sin(a), -49 * math.cos(a), 0.6) for a in (1.7, 3.6, 5.1)]:
        for dx, dy, k in [(0, 0, 1.0), (1, 0, .6), (-1, 0, .6), (0, 1, .6), (0, -1, .6), (2, 0, .3), (-2, 0, .3),
                          (0, 2, .3), (0, -2, .3)]:
            pn.cube(gx + dx, gy + dy, 1, p["accent"] if (dx or dy) else p["core"], 1, 1.1 * s * k)
    # steel slivers shed from the cut
    for k in range(14):
        a = RNG.random() * 2 * math.pi
        r = 52 + RNG.random() * 6
        pn.cube(r * math.sin(a), -r * math.cos(a), 1, p["body"] * 0.9, 0, 0.0)


SIGILS = [("fire", sig_fire, "FIRE: the crown of tongues"), ("water", sig_water, "WATER: the drowned wave"),
          ("earth", sig_earth, "STONE: the toothed seal"), ("air", sig_air, "AIR: the open gust (never closed)"),
          ("ice", sig_ice, "ICE: the hexagonal frost seal"), ("telekinesis", sig_tk, "TELEKINESIS: the lens seal"),
          ("blades", sig_blades, "BLADES: the ring of edges")]


# ------------------------------------------------------------------ range strip

def view(top, dist_px_per_m, pitch_sin, bg):
    """The top-down render foreshortened by the view pitch and shrunk to its true size on a 900p screen."""
    k = int((N - 112) / 2) * PX            # crop to the central 2.24 m (the sigil and its scar)
    top = top[k:-k, k:-k]
    w = max(4, int(2.24 * dist_px_per_m))
    h = max(2, int(2.24 * dist_px_per_m * pitch_sin))
    im = Image.fromarray((top * 255).astype(np.uint8)).resize((w, h), Image.LANCZOS)
    return im


def font(sz, bold=False):
    f = "Cinzel.ttf" if bold else "AlegreyaSans-Medium.ttf"
    try:
        return ImageFont.truetype(os.path.join(ROOT, "art", "fonts", f), sz)
    except OSError:
        return ImageFont.load_default()


def anatomy_panel(W, Hh):
    im = Image.new("RGB", (W, Hh), (22, 24, 30))
    d = ImageDraw.Draw(im)
    d.text((18, 14), "ANATOMY OF A SIGIL", font=font(24, True), fill=(230, 225, 210))
    lines = [
        "1  Outer band: two bounding cuts, the school's",
        "   micro-script stamped between them",
        "2  School geometry: triangle, waves, diamond-square,",
        "   triskele (open), hexagon, lens rings, blade ring",
        "3  Focal glyph: the drawn symbol, brightest point",
        "4  Matter on top: embers, water, stone teeth, dust,",
        "   frost, lifted chips, steel glints",
        "",
        "Carved relief: 1-2 voxel steps down (2 cm each),",
        "moon-lit lip top-left, shadowed wall; inlay glows",
        "at the bottom of the cut; matter is shaded.",
        "",
        "Strip under each panel: true size on a 900p screen",
        "from the foe's magister camera at 4 m / 12 m / 25 m",
        "(25 m = far LOD: inlay 1 cell thicker, no matter).",
    ]
    y = 60
    for ln in lines:
        d.text((22, y), ln, font=font(17), fill=(200, 205, 215))
        y += 22
    # the cross-section of a cut
    y0 = y + 20
    fl = (70, 76, 90)
    cell = 14
    prof = [0, 0, 0, 0, -1, -2, -2, -2, -1, 0, 0, 1, 2, 2, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
    for i, h in enumerate(prof):
        x = 30 + i * cell
        top = y0 + 60 - h * cell
        d.rectangle([x, top, x + cell - 1, y0 + 130], fill=fl if h >= 0 else (48, 52, 62))
        d.rectangle([x, top, x + cell - 1, top + 2], fill=(150, 160, 180) if h >= 0 else (40, 40, 44))
        if h == -2:
            d.rectangle([x + 2, top - 4, x + cell - 3, top], fill=(255, 170, 70))
    d.text((30 + 5 * cell, y0 + 140), "inlay in the cut", font=font(15), fill=(255, 190, 120))
    d.text((30 + 11 * cell, y0 + 20), "raised tooth / matter", font=font(15), fill=(190, 195, 205))
    return im


def main():
    cols, rows = 4, 2
    pw = N * PX                  # 420
    strip_h = 150
    title_h = 40
    ph = title_h + pw + strip_h
    W, Hh = cols * pw + (cols + 1) * 12, rows * ph + (rows + 1) * 12 + 50
    board = Image.new("RGB", (W, Hh), (14, 15, 19))
    d = ImageDraw.Draw(board)
    d.text((14, 12), "ORDAN  rune sigils  lookdev concept  (waiting state, small size, top view)", font=font(26, True),
           fill=(235, 228, 210))
    bg = (int(0.21 * 255), int(0.23 * 255), int(0.28 * 255))
    for i, (s, fn, title) in enumerate(SIGILS):
        pn = Panel(s)
        fn(pn)
        top = pn.render()
        far = pn.render(far=True)
        cx = 12 + (i % cols) * (pw + 12)
        cy = 50 + 12 + (i // cols) * (ph + 12)
        d.rectangle([cx, cy, cx + pw - 1, cy + ph - 1], fill=(22, 24, 30))
        d.text((cx + 10, cy + 8), title, font=font(19, True), fill=tuple(int(v * 255) for v in
                                                                         np.clip(P[s]["body"] * 0.5 + 0.5, 0, 1)))
        board.paste(Image.fromarray((top * 255).astype(np.uint8)), (cx, cy + title_h))
        # the range strip on the night floor colour
        sy = cy + title_h + pw
        d.rectangle([cx, sy, cx + pw - 1, sy + strip_h - 1], fill=bg)
        x = cx + 8
        for lab, ppm, ps, src in [("4 m", 100.0, 0.36, top), ("12 m", 48.6, 0.18, top), ("25 m", 26.0, 0.11, far)]:
            v = view(src, ppm, ps, bg)
            vy = sy + 26 + (strip_h - 26 - v.size[1]) // 2
            board.paste(v, (x, vy))
            d.text((x, sy + 5), lab, font=font(15), fill=(220, 220, 225))
            x += v.size[0] + 14
    ax = 12 + 3 * (pw + 12)
    ay = 50 + 12 + (ph + 12)
    board.paste(anatomy_panel(pw, ph), (ax, ay))
    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    board.save(OUT, optimize=True)
    print(OUT, board.size)


if __name__ == "__main__":
    main()
