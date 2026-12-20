#!/usr/bin/env python3
"""Concept boards for docs/style/spell_vfx_bible.md (lookdev paintovers, not game code).

Paints the six MVP Bolts over real frames of the night academy (screens/stage1_wizard_closeup.png) in four beats
(charged at the wand tip, release, impact on stone, impact on a wizard body), then proves the value ladder: the
same panels through Machado 2009 deutan / protan / tritan and a greyscale, with the rendered effect luminance
measured per school. Deterministic (seeded). Voxel-native: every effect shape is rasterised on a coarse cell grid
(one cell = one effect voxel) and upscaled nearest, then a bounded two-radius glow is added in a screen blend.

Usage: python3 tools/vfx_concept_boards.py <screens dir> <out dir>
Writes vfx_concept_bolts.png, vfx_concept_cvd.png and vfx_concept_ladder.json to <out dir>.
"""
import json, math, os, sys, itertools, random
import numpy as np
from PIL import Image, ImageDraw, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..")

# ---------------------------------------------------------------- palette (the bible's section 2 table)
# Per school: core (hottest), body (the mass the ladder is measured on), edge, accent (tail/decal), light colour,
# light budget (relative energy). Identity hues come from data/schools.json; bodies are shifted along value only
# so the ladder holds: air 96 > ice 84 > fire 73 > TK 60 > water 42 > earth 29 (L*).
PAL = {
    "fire":        dict(core="#fff4c8", body="#ff9a2e", edge="#c2410f", accent="#2b2321", light="#ff8a3a", lb=1.0),
    "water":       dict(core="#e9fbff", body="#143c9e", edge="#0b2f7a", accent="#8fc0ff", light="#4f86ff", lb=0.5),
    "earth":       dict(core="#ffd08a", body="#55402c", edge="#2e2216", accent="#8d8170", light="#c89a5a", lb=0.2),
    "air":         dict(core="#ffffff", body="#e0f9ed", edge="#9fc9bd", accent="#c8d4d0", light="#e0f9ed", lb=0.0),
    "ice":         dict(core="#f4fdff", body="#5de4fa", edge="#1b6f9a", accent="#c9f6ff", light="#8eeaff", lb=0.5),
    "telekinesis": dict(core="#f3dcff", body="#bd6cf2", edge="#5a1d86", accent="#1a1026", light="#b070ff", lb=0.35),
}
# Emission gain per school: the knob that puts the rendered effect on its ladder step (bible 2.3).
EGAIN = {"fire": 0.8, "water": 0.22, "earth": 0.65, "air": 1.0, "ice": 0.4, "telekinesis": 0.42}
# The ladder: target median L* of each school's rendered effect pixels (bible 2.3), +-4.
LADDER = {"fire": 84, "ice": 74, "air": 64, "telekinesis": 54, "water": 42, "earth": 32}
ORDER = ["fire", "water", "earth", "air", "ice", "telekinesis"]
NAMES = {"fire": "FIRE", "water": "WATER", "earth": "EARTH", "air": "AIR", "ice": "ICE", "telekinesis": "TELEKINESIS"}
REFS = {"chalk (unread trace)": "#9aa6ba", "cancel grey": "#6d727a", "night stone": "#4a4862"}

MACHADO = {
    "protan": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "deutan": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
    "tritan": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}

def hexf(h):
    h = h.lstrip("#"); return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)])

def lin(a): return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
def unlin(a):
    a = np.clip(a, 0, 1); return np.where(a <= 0.0031308, 12.92 * a, 1.055 * a ** (1 / 2.4) - 0.055)

def sim(img, kind):
    """img float sRGB HxWx3 -> simulated sRGB."""
    if kind == "normal": return img
    if kind == "grey":
        y = lin(img) @ np.array([0.2126, 0.7152, 0.0722]); g = unlin(y); return np.stack([g, g, g], -1)
    m = np.array(MACHADO[kind]); return unlin(lin(img) @ m.T)

def lab(rgb):
    r, g, b = lin(np.asarray(rgb, float)).T if np.ndim(rgb) > 1 else lin(np.asarray(rgb, float))
    x = (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
    y = 0.2126 * r + 0.7152 * g + 0.0722 * b
    z = (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
    f = lambda t: np.where(t > 216 / 24389, np.cbrt(t), (24389 / 27 * t + 16) / 116)
    return np.stack([116 * f(y) - 16, 500 * (f(x) - f(y)), 200 * (f(y) - f(z))], -1)

def de2000(a, b):
    L1, a1, b1 = a; L2, a2, b2 = b
    C1, C2 = math.hypot(a1, b1), math.hypot(a2, b2); Cb = (C1 + C2) / 2
    G = 0.5 * (1 - math.sqrt(Cb ** 7 / (Cb ** 7 + 25 ** 7)))
    a1p, a2p = (1 + G) * a1, (1 + G) * a2
    C1p, C2p = math.hypot(a1p, b1), math.hypot(a2p, b2)
    h1p = math.degrees(math.atan2(b1, a1p)) % 360; h2p = math.degrees(math.atan2(b2, a2p)) % 360
    dLp, dCp = L2 - L1, C2p - C1p
    dh = h2p - h1p
    if C1p * C2p == 0: dh = 0
    elif dh > 180: dh -= 360
    elif dh < -180: dh += 360
    dHp = 2 * math.sqrt(C1p * C2p) * math.sin(math.radians(dh / 2))
    Lbp, Cbp = (L1 + L2) / 2, (C1p + C2p) / 2
    if C1p * C2p == 0: hbp = h1p + h2p
    elif abs(h1p - h2p) <= 180: hbp = (h1p + h2p) / 2
    else: hbp = (h1p + h2p + 360) / 2 if h1p + h2p < 360 else (h1p + h2p - 360) / 2
    T = 1 - 0.17 * math.cos(math.radians(hbp - 30)) + 0.24 * math.cos(math.radians(2 * hbp)) + 0.32 * math.cos(math.radians(3 * hbp + 6)) - 0.20 * math.cos(math.radians(4 * hbp - 63))
    dth = 30 * math.exp(-((hbp - 275) / 25) ** 2)
    Rc = 2 * math.sqrt(Cbp ** 7 / (Cbp ** 7 + 25 ** 7))
    Sl = 1 + 0.015 * (Lbp - 50) ** 2 / math.sqrt(20 + (Lbp - 50) ** 2); Sc = 1 + 0.045 * Cbp; Sh = 1 + 0.015 * Cbp * T
    Rt = -math.sin(math.radians(2 * dth)) * Rc
    return math.sqrt((dLp / Sl) ** 2 + (dCp / Sc) ** 2 + (dHp / Sh) ** 2 + Rt * (dCp / Sc) * (dHp / Sh))

# ---------------------------------------------------------------- the painter
CELL = 5            # px per effect voxel (about 3 cm at the board's ~170 px/m)

class Panel:
    def __init__(self, bg, seed):
        self.bg = np.asarray(bg.convert("RGB"), float) / 255
        self.H, self.W = self.bg.shape[:2]
        self.h, self.w = self.H // CELL, self.W // CELL
        self.emit = np.zeros((self.h, self.w, 3))
        self.mat = np.zeros((self.h, self.w, 3)); self.mat_a = np.zeros((self.h, self.w))
        self.dark = np.ones((self.h, self.w))
        self.decal = np.zeros((self.h, self.w, 3)); self.decal_a = np.zeros((self.h, self.w))
        self.lights = []; self.warps = []; self.flash = []
        self.rng = random.Random(seed)

    # masks are drawn on the cell grid (crisp voxels)
    def _mask(self, fn):
        m = Image.new("L", (self.w, self.h), 0); fn(ImageDraw.Draw(m)); return np.asarray(m, float) / 255
    def _c(self, pts): return [(x / CELL, y / CELL) for x, y in pts]

    def emit_mask(self, m, col, k): self.emit += m[..., None] * hexf(col) * k
    def e_poly(self, pts, col, k): self.emit_mask(self._mask(lambda d: d.polygon(self._c(pts), fill=255)), col, k)
    def e_ell(self, x, y, rx, ry, col, k, width=0):
        box = [(x - rx) / CELL, (y - ry) / CELL, (x + rx) / CELL, (y + ry) / CELL]
        if width: m = self._mask(lambda d: d.ellipse(box, outline=255, width=width))
        else: m = self._mask(lambda d: d.ellipse(box, fill=255))
        self.emit_mask(m, col, k)
    def e_line(self, pts, col, k, width=1): self.emit_mask(self._mask(lambda d: d.line(self._c(pts), fill=255, width=width)), col, k)
    def e_cell(self, x, y, col, k, s=1):
        cx, cy = int(x / CELL), int(y / CELL)
        self.emit[max(cy, 0):max(cy + s, 0), max(cx, 0):max(cx + s, 0)] += hexf(col) * k

    def m_mask(self, m, col, a=1.0):
        c = hexf(col) if isinstance(col, str) else np.asarray(col)
        self.mat = self.mat * (1 - m[..., None] * a) + c * m[..., None] * a; self.mat_a = np.maximum(self.mat_a, m * a)
    def m_poly(self, pts, col, a=1.0): self.m_mask(self._mask(lambda d: d.polygon(self._c(pts), fill=255)), col, a)
    def m_cell(self, x, y, col, s=1, a=1.0):
        cx, cy = int(x / CELL), int(y / CELL)
        if 0 <= cy < self.h and 0 <= cx < self.w:
            self.mat[cy:cy + s, cx:cx + s] = hexf(col) if isinstance(col, str) else col
            self.mat_a[cy:cy + s, cx:cx + s] = a
    def m_line(self, pts, col, width=1, a=1.0): self.m_mask(self._mask(lambda d: d.line(self._c(pts), fill=255, width=width)), col, a)

    def d_mask(self, m, mult): self.dark *= 1 - m * (1 - mult)
    def d_ell(self, x, y, rx, ry, mult):
        box = [(x - rx) / CELL, (y - ry) / CELL, (x + rx) / CELL, (y + ry) / CELL]
        self.d_mask(self._mask(lambda d: d.ellipse(box, fill=255)), mult)
    def dec_mask(self, m, col, a):
        self.decal = self.decal * (1 - m[..., None] * a) + hexf(col) * m[..., None] * a; self.decal_a = np.maximum(self.decal_a, m * a)
    def dec_ell(self, x, y, rx, ry, col, a):
        box = [(x - rx) / CELL, (y - ry) / CELL, (x + rx) / CELL, (y + ry) / CELL]
        self.dec_mask(self._mask(lambda d: d.ellipse(box, fill=255)), col, a)
    def dec_line(self, pts, col, a, width=1): self.dec_mask(self._mask(lambda d: d.line(self._c(pts), fill=255, width=width)), col, a)

    def light(self, x, y, r, col, k): self.lights.append((x, y, r, hexf(col), k))
    def warp(self, x, y, r, kind, s): self.warps.append((x, y, r, kind, s))
    def hitflash(self, x, y, r, k): self.flash.append((x, y, r, k))

    def render(self):
        # The engine capture checks use the colour functions without painting a board.
        from scipy.ndimage import gaussian_filter, map_coordinates
        up = lambda a: np.repeat(np.repeat(a, CELL, 0), CELL, 1)[:self.H, :self.W]
        img = self.bg.copy()
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(float)
        for x, y, r, kind, s in self.warps:          # refraction: air = ring shear, TK = lens pull + swirl
            dx, dy = xx - x, yy - y; d = np.hypot(dx, dy) + 1e-6; f = np.clip(1 - d / r, 0, 1)
            if kind == "lens":
                ang = s * 0.9 * f * f; ca, sa = np.cos(ang), np.sin(ang); k = 1 - s * 0.35 * f
                sx, sy = x + (dx * ca - dy * sa) * k, y + (dx * sa + dy * ca) * k
            else:
                ring = np.sin(d / r * math.pi * 3) * f * s * 6; sx, sy = xx + dx / d * ring, yy + dy / d * ring
            img = np.stack([map_coordinates(img[..., c], [sy, sx], order=1, mode="nearest") for c in range(3)], -1)
        da = up(self.decal_a)[..., None]; img = img * (1 - da) + up(self.decal) * da
        img *= up(self.dark)[..., None]
        for x, y, r, col, k in self.lights:           # bounded pool: smooth falloff to zero at r, lights albedo
            f = np.clip(1 - np.hypot(xx - x, yy - y) / r, 0, 1) ** 2
            img = img * (1 + (f * k)[..., None] * col * 1.6) + (f * k * 0.04)[..., None] * col
        ma = up(self.mat_a)[..., None]; mc = up(self.mat)
        # voxel bevel: the top/left pixel row of every matter cell lighter, the bottom/right darker
        bev = np.ones((self.H, self.W)); bev[0::CELL, :] *= 1.22; bev[:, 0::CELL] *= 1.12
        bev[CELL - 1::CELL, :] *= 0.72; bev[:, CELL - 1::CELL] *= 0.82
        img = img * (1 - ma) + np.clip(mc * bev[..., None], 0, 1) * ma
        for x, y, r, k in self.flash:                 # body hit flash: a white lift that also desaturates
            f = np.clip(1 - np.hypot(xx - x, yy - y) / r, 0, 1) ** 1.5 * k
            img = img + (1 - img) * f[..., None] * 0.55
        E = up(self.emit)
        # the effect's own pixels (emitters and effect matter; not the light pools, decals or shade it casts)
        self.fxmask = (E.max(-1) > 0.35) | (ma[..., 0] > 0.35)
        glow = gaussian_filter(E, (CELL * 1.0, CELL * 1.0, 0)) * 0.55 + gaussian_filter(E, (CELL * 3.5, CELL * 3.5, 0)) * 0.22
        e = 1 - np.exp(-(E + glow) * 1.1)               # soft knee: saturated mid, white only where it is hot
        img = 1 - (1 - np.clip(img, 0, 1)) * (1 - e)
        return np.clip(img, 0, 1)

# ---------------------------------------------------------------- shared pieces
def rot(vx, vy, a): return vx * math.cos(a) - vy * math.sin(a), vx * math.sin(a) + vy * math.cos(a)

def muzzle(p, x, y, s, dirx=1.0, diry=0.15, ring=True, star=False):
    pal = PAL[s]; n = math.hypot(dirx, diry); dx, dy = dirx / n, diry / n
    p.e_ell(x, y, 7, 7, "#ffffff", 3.2)                         # white-hot pinpoint (frame 0)
    if ring:
        nx, ny = -dy, dx
        p.e_ell(x + dx * 24, y + dy * 24, 9, 26, pal["body"], 1.4, width=1)  # the release ring, facing the aim
    if star:
        for a in (0, math.pi / 2):
            vx, vy = rot(26, 0, a); p.e_line([(x - vx, y - vy), (x + vx, y + vy)], "#ffffff", 2.0)

def streak(p, x0, y0, x1, y1, col, k, w0=3, w1=1):
    n = 6
    for i in range(n):
        t0, t1 = i / n, (i + 1) / n
        w = max(1, round(w0 + (w1 - w0) * t0))
        p.e_line([(x0 + (x1 - x0) * t0, y0 + (y1 - y0) * t0), (x0 + (x1 - x0) * t1, y0 + (y1 - y0) * t1)], col, k * (1 - 0.7 * t0), width=w)

def wand_glow(p, x, y, s, k=0.8): p.light(x, y, 120, PAL[s]["light"], 0.35 * k * max(PAL[s]["lb"], 0.15))

def fuse_ring(p, x, y, r, frac, col):
    """The auto-fire timer: a ring of voxels that closes around the charged orb (frac = elapsed / 1.5 s)."""
    n = 24
    for i in range(int(n * frac)):
        a = -math.pi / 2 + i / n * 2 * math.pi
        p.e_cell(x + math.cos(a) * r, y + math.sin(a) * r, col, 0.9)

# ---------------------------------------------------------------- per school: charge, release, impact (stone / body)
def fire(p, beat, x, y):
    pal = PAL["fire"]; R = p.rng
    if beat == "charge":
        p.e_ell(x, y, 14, 14, pal["body"], 1.6); p.e_ell(x, y + 2, 8, 8, pal["core"], 2.6)
        for i in range(5):                                          # tongues lick UP off the orb
            bx = x - 12 + i * 6 + R.uniform(-2, 2); h = R.uniform(18, 34)
            p.e_poly([(bx - 5, y - 4), (bx + 5, y - 4), (bx + R.uniform(-6, 6), y - 4 - h)], pal["body"], 1.3)
            p.e_poly([(bx - 2, y - 4), (bx + 2, y - 4), (bx + R.uniform(-3, 3), y - 4 - h * 0.55)], pal["core"], 1.4)
        for i in range(9):
            p.e_cell(x + R.uniform(-22, 22), y - R.uniform(30, 90), R.choice([pal["body"], pal["edge"], "#ffd27a"]), R.uniform(0.8, 1.6), s=R.choice([1, 1, 2]))
        for i in range(4): p.d_ell(x + R.uniform(-15, 15), y - R.uniform(60, 110), 10, 7, 0.7)
        fuse_ring(p, x, y, 26, 0.7, pal["core"]); p.light(x, y, 150, pal["light"], 0.9)
    elif beat == "release":
        muzzle(p, x, y, "fire"); tx, ty = x + 150, y + 22
        streak(p, x, y, tx, ty, pal["body"], 1.4)
        p.e_ell(tx, ty, 17, 14, pal["body"], 1.7); p.e_ell(tx + 4, ty, 9, 8, pal["core"], 3.0)
        for i in range(7):                                          # trailing tongues bend UP and back
            bx = tx - 10 - i * 11; h = 16 + i * 4
            p.e_poly([(bx, ty - 12 + i), (bx + 12, ty + 8), (bx - 14 - i * 2, ty - h)], pal["body"], 1.2 - i * 0.1)
            p.e_poly([(bx + 3, ty - 6), (bx + 8, ty + 4), (bx - 6, ty - h * 0.6)], pal["core"], 1.0 - i * 0.1)
        for i in range(14):
            p.e_cell(tx - R.uniform(10, 120), ty - R.uniform(10, 70), R.choice([pal["body"], "#ffd27a", pal["edge"]]), R.uniform(0.7, 1.8), s=R.choice([1, 1, 1, 2]))
        for i in range(6): p.d_ell(tx - 60 - i * 18, ty - 40 - i * 6, 12, 8, 0.72)
        p.light(tx, ty, 170, pal["light"], 1.0); p.light(x, y, 90, pal["light"], 0.6)
    else:  # impact
        body = beat == "body"
        if not body:                                                 # scorch decal with ember specks
            p.dec_ell(x, y + 6, 56, 48, "#161210", 0.85); p.dec_ell(x, y + 6, 74, 62, "#221a18", 0.45)
        else:                                                        # the robe burns open onto flesh and bone
            p.dec_ell(x, y, 34, 30, "#140f0d", 0.95); p.dec_ell(x, y + 2, 22, 19, "#7a2018", 1.0)
            p.dec_ell(x - 3, y + 2, 14, 11, "#a8392c", 1.0); p.dec_line([(x - 9, y + 4), (x + 8, y + 1)], "#e6d9c0", 1.0, 1)
            for a in range(10):
                ang = a / 10 * 2 * math.pi; p.e_cell(x + math.cos(ang) * 31, y + math.sin(ang) * 27, pal["body"], 1.5)
            p.hitflash(x, y, 70, 0.6)
        if body: x, y = x + 6, y - 34                                # peak + 2: the flame has climbed off the wound
        p.e_ell(x, y, 26, 22, pal["body"], 1.6 if not body else 1.0); p.e_ell(x, y, 14, 12, pal["core"], 3.4 if not body else 1.6)
        for i in range(9):                                          # petals splash out, then climb the wall
            a = -math.pi / 2 + (i - 4) * 0.42; L = R.uniform(40, 70) * (1.25 if abs(i - 4) < 2 else 1)
            vx, vy = rot(L, 0, a)
            p.e_poly([(x + rot(0, 9, a)[0], y + rot(0, 9, a)[1]), (x - rot(0, 9, a)[0], y - rot(0, 9, a)[1]), (x + vx, y + vy)], pal["body"], 1.3)
        for i in range(26):
            a = R.uniform(-math.pi, 0.3); d = R.uniform(30, 120)
            p.e_cell(x + math.cos(a) * d, y + math.sin(a) * d, R.choice([pal["body"], "#ffd27a", pal["edge"], pal["core"]]), R.uniform(0.7, 2.0), s=R.choice([1, 1, 1, 2]))
        for i in range(7): p.d_ell(x + R.uniform(-40, 40), y - R.uniform(60, 120), 16, 10, 0.68)
        if not body:
            for i in range(6):
                a = R.uniform(-2.6, -0.5); d = R.uniform(40, 90)
                p.m_cell(x + math.cos(a) * d, y + math.sin(a) * d, "#6a6578", s=R.choice([1, 2]))
        p.light(x, y, 200, pal["light"], 1.1)

def water(p, beat, x, y):
    pal = PAL["water"]; R = p.rng
    if beat == "charge":
        p.m_poly([(x + 16 * math.cos(a / 12 * 2 * math.pi) * (1 + 0.08 * math.sin(a * 3)), y + 14 * math.sin(a / 12 * 2 * math.pi)) for a in range(12)], pal["body"], 0.92)
        p.e_ell(x, y, 16, 14, pal["body"], 0.5)
        p.e_line([(x - 12, y - 9), (x - 2, y - 14), (x + 9, y - 11)], pal["core"], 1.6)   # the foam rim catches the light
        for i in range(4):                                          # heavy drops fall off the bottom
            p.m_cell(x - 6 + i * 4, y + 22 + i * 9, pal["body"]); p.e_cell(x - 6 + i * 4, y + 22 + i * 9, pal["accent"], 0.6)
        fuse_ring(p, x, y, 26, 0.7, pal["accent"]); p.light(x, y, 120, pal["light"], 0.5)
    elif beat == "release":
        muzzle(p, x, y, "water"); tx, ty = x + 145, y + 24
        for i in range(10):                                          # the splash ring at the tip throws droplets
            a = i / 10 * 2 * math.pi; p.m_cell(x + 20 + math.cos(a) * 8, y + math.sin(a) * 24, pal["body"]); p.e_cell(x + 20 + math.cos(a) * 8, y + math.sin(a) * 24, pal["accent"], 0.7)
        # a heavy slug: dark body, white crest on the leading upper edge, a sheet tearing into falling drops
        p.m_poly([(tx + 22, ty), (tx + 10, ty - 15), (tx - 30, ty - 13), (tx - 60, ty - 4), (tx - 30, ty + 12), (tx + 10, ty + 15)], pal["body"])
        p.m_poly([(tx - 30, ty + 2), (tx - 10, ty + 12), (tx - 40, ty + 8)], pal["edge"])
        p.e_line([(tx - 26, ty - 13), (tx + 8, ty - 15), (tx + 21, ty - 3)], pal["core"], 9.0, width=1)
        p.e_line([(tx - 50, ty - 5), (tx - 30, ty - 12)], pal["core"], 5.0, width=1)
        p.e_ell(tx, ty, 26, 16, pal["body"], 0.35)
        for i in range(16):
            t = R.uniform(0, 1); px_ = tx - 60 - t * 80; py_ = ty + 4 + (t * 9) ** 2 * 0.9 + R.uniform(-6, 6)
            p.m_cell(px_, py_, pal["body"]); p.e_cell(px_, py_, pal["accent"], 0.5 + R.uniform(0, 0.5))
        p.light(tx, ty, 140, pal["light"], 0.45)
    else:
        body = beat == "body"
        if body:                                                     # robe soaks dark, no wound (blunt, weak)
            p.dec_ell(x, y + 10, 46, 52, "#0c1424", 0.55)
            for i in range(5): p.dec_line([(x - 30 + i * 14, y + 30), (x - 30 + i * 14, y + 80 + R.uniform(0, 40))], "#0c1424", 0.5)
            p.hitflash(x, y, 60, 0.35)
        else:
            p.dec_ell(x, y, 60, 46, "#141a30", 0.6)
            for i in range(9): p.dec_line([(x - 50 + i * 12, y + 20), (x - 50 + i * 12, y + 70 + R.uniform(0, 70))], "#141a30", 0.55)
        for side in (-1, 1):                                         # crown splash: two heavy sheets fanning sideways
            for k in range(3):
                a0 = -math.pi / 2 + side * (0.6 + k * 0.38)
                pts = [(x + math.cos(a0 + side * u * 0.5) * (14 + 70 * u), y + math.sin(a0 + side * u * 0.5) * (14 + 70 * u) + 26 * u * u) for u in np.linspace(0, 1, 7)]
                p.m_line(pts, pal["body"], width=2 - (k > 0)); p.e_line(pts[:4], pal["core"], 4.5 - k * 1.2)
        p.m_poly([(x - 22, y), (x, y - 16), (x + 22, y), (x, y + 12)], pal["body"]); p.e_ell(x, y, 12, 8, pal["core"], 1.8)
        for i in range(34):                                          # droplets on ballistic arcs (they fall)
            a = R.uniform(-math.pi, 0); v = R.uniform(30, 110); t = R.uniform(0.3, 1)
            px_ = x + math.cos(a) * v * t; py_ = y + math.sin(a) * v * t + 70 * t * t
            p.m_cell(px_, py_, pal["body"]); p.e_cell(px_, py_, pal["accent"] if R.random() < 0.6 else pal["core"], R.uniform(0.4, 1.1))
        p.light(x, y, 150, pal["light"], 0.4)

def earth(p, beat, x, y):
    pal = PAL["earth"]; R = p.rng
    def block(cx, cy, n, seam=True, rotq=0):
        s = CELL * 2
        for i in range(n):
            for j in range(n):
                if n > 3 and (i, j) in ((0, 0), (n - 1, n - 1), (n - 1, 0)): continue
                shade = [pal["body"], "#614a33", "#4b3825"][(i + j * 2 + rotq) % 3]
                p.m_poly([(cx + (i - n / 2) * s, cy + (j - n / 2) * s), (cx + (i - n / 2 + 1) * s - 1, cy + (j - n / 2) * s), (cx + (i - n / 2 + 1) * s - 1, cy + (j - n / 2 + 1) * s - 1), (cx + (i - n / 2) * s, cy + (j - n / 2 + 1) * s - 1)], shade)
        if seam:                                                     # bound by glowing seams (the magic is in the cracks)
            p.e_line([(cx - n * s / 2 + 4, cy + 2), (cx + n * s / 2 - 4, cy - 3)], pal["core"], 1.8)
            p.e_line([(cx + 3, cy - n * s / 2 + 4), (cx - 2, cy + n * s / 2 - 4)], pal["core"], 1.5)
    if beat == "charge":
        block(x, y, 3, rotq=1)
        for i in range(8): p.m_cell(x + R.uniform(-14, 14), y + R.uniform(22, 80), R.choice(["#4b3825", "#6d6658"]))
        p.d_ell(x, y + 26, 20, 6, 0.8); fuse_ring(p, x, y, 28, 0.7, pal["core"]); p.light(x, y, 80, pal["light"], 0.3)
    elif beat == "release":
        muzzle(p, x, y, "earth", ring=False)
        for i in range(8):                                           # a dry dust puff at the tip, shaded not glowing
            p.m_cell(x + 14 + R.uniform(0, 26), y + R.uniform(-16, 16), R.choice(["#5e5848", "#6d6658", "#4e4a40"]), s=2, a=0.6)
        tx, ty = x + 150, y + 26
        block(tx, ty, 4, rotq=2)
        for i in range(18):                                          # grit falls out of the travel line
            t = R.uniform(0, 1); p.m_cell(tx - 30 - t * 100, ty + 10 + t * t * 40 + R.uniform(-4, 4), R.choice(["#4b3825", "#6d6658", "#3a2c1d"]))
        for i in range(5): p.m_cell(tx - 40 - i * 18, ty - 4 + R.uniform(-8, 8), "#7d7668", s=2, a=0.45)
        p.light(tx, ty, 70, pal["light"], 0.25)
    else:
        body = beat == "body"
        if not body:                                                 # radial stepped cracks + a shallow crater
            p.dec_ell(x, y, 30, 26, "#1e1c26", 0.8)
            for k in range(7):
                a = k / 7 * 2 * math.pi + 0.3; pts = [(x, y)]; cx_, cy_ = x, y
                for st in range(5):
                    cx_ += math.cos(a) * 14 + R.uniform(-5, 5); cy_ += math.sin(a) * 14 + R.uniform(-5, 5); pts.append((cx_, cy_))
                p.dec_line(pts, "#0f0e14", 0.95)
        else:                                                        # crush: dented robe, dark bruise, white of cracked bone
            p.dec_ell(x, y, 30, 28, "#2a1418", 0.8); p.dec_ell(x + 2, y, 16, 14, "#5a1a1c", 0.9)
            p.dec_line([(x - 8, y - 3), (x - 1, y + 2), (x + 9, y - 2)], "#e6d9c0", 1.0, 1)
            p.hitflash(x, y, 70, 0.7)
        for i in range(44):                                          # the block bursts into chunks of every size
            a = R.uniform(-math.pi, math.pi); d = R.uniform(14, 110); s = R.choice([1, 2, 2, 3, 3, 4])
            p.m_cell(x + math.cos(a) * d, y + math.sin(a) * d * 0.8 - d * 0.2, R.choice(["#55402c", "#614a33", "#4e4a5c", "#4b3825", "#3a2c1d"]), s=s)
        for i in range(26):                                          # dust: shaded grey, moonlit top, NOT emissive
            a = R.uniform(-math.pi, 0.6); d = R.uniform(10, 95)
            p.m_cell(x + math.cos(a) * d, y + math.sin(a) * d * 0.5 + 18, R.choice(["#5e5848", "#6d6658", "#4e4a40", "#7d7668"]), s=R.choice([3, 4]), a=0.5)
        block(x + 2, y - 2, 2, rotq=1)                                # the core block still whole for 2 frames
        p.e_line([(x - 26, y - 6), (x + 24, y + 8)], pal["core"], 1.6); p.e_cell(x - 3, y - 3, pal["core"], 2.0, s=2)
        p.light(x, y, 90, pal["light"], 0.3)

def air(p, beat, x, y):
    pal = PAL["air"]; R = p.rng
    def spiral(cx, cy, r, turns, col, k, phase=0, stretch=1.0):
        pts = [(cx + math.cos(phase + t * turns * 2 * math.pi) * r * (0.25 + 0.75 * t) * stretch, cy + math.sin(phase + t * turns * 2 * math.pi) * r * (0.25 + 0.75 * t)) for t in np.linspace(0, 1, 30)]
        p.e_line(pts, col, k)
    if beat == "charge":
        p.warp(x, y, 34, "ring", 0.6)
        spiral(x, y, 18, 1.6, pal["body"], 1.2); spiral(x, y, 18, 1.6, pal["edge"], 0.8, phase=math.pi)
        p.e_ell(x, y, 26, 26, pal["body"], 0.55, width=1)
        for i in range(5): p.e_line([(x - 40 + i * 4, y - 20 + i * 9), (x - 26 + i * 4, y - 20 + i * 9)], pal["edge"], 0.6)
        fuse_ring(p, x, y, 32, 0.7, pal["core"])
    elif beat == "release":
        p.e_ell(x, y, 5, 5, "#ffffff", 2.0)                          # the smallest pinpoint of all schools
        for k, rr in enumerate((16, 26, 36)): p.e_ell(x + 14 + k * 12, y + 2 + k * 2, rr * 0.35, rr, pal["body"], 0.8 - k * 0.22, width=1)
        tx, ty = x + 150, y + 22
        p.warp(tx, ty, 40, "ring", 0.9)
        for strand in (0, math.pi):                                  # a corkscrew of two thin ribbons around nothing
            pts = [(tx - 110 + u * 120, ty - 2 + u * 2 + math.sin(u * 12 + strand) * (4 + 12 * u)) for u in np.linspace(0, 1, 40)]
            p.e_line(pts, pal["body"], 0.9 if strand == 0 else 0.55)
        for i in range(7):                                           # broken dashes, fast
            yy = ty + R.uniform(-26, 26); x0 = tx - R.uniform(40, 150); p.e_line([(x0, yy), (x0 + R.uniform(14, 30), yy)], pal["edge"], 0.8)
        p.e_ell(tx + 8, ty, 8, 18, pal["core"], 1.1, width=1)
    else:
        body = beat == "body"
        p.warp(x, y, 70, "ring", 1.0)
        for k, rr in enumerate((22, 40, 62)):                        # pressure rings flatten on the surface
            p.e_ell(x, y, rr, rr * 0.8, pal["body"], 0.8 - k * 0.22, width=1)
        for i in range(10):                                          # radial blow-out streaks
            a = i / 16 * 2 * math.pi + R.uniform(-0.1, 0.1); r0 = R.uniform(30, 50); r1 = r0 + R.uniform(30, 70)
            p.e_line([(x + math.cos(a) * r0, y + math.sin(a) * r0 * 0.8), (x + math.cos(a) * r1, y + math.sin(a) * r1 * 0.8)], pal["edge"], 0.45)
        for i in range(20):
            a = R.uniform(-math.pi, math.pi); d = R.uniform(50, 120)
            p.m_cell(x + math.cos(a) * d, y + math.sin(a) * d * 0.8, R.choice(["#8d8a9a", "#a7a3b4", "#6a6578"]), a=0.7)
        if body:                                                     # air blade: one thin clean cut opening to red
            p.dec_line([(x - 26, y - 14), (x + 24, y + 12)], "#16101a", 1.0, 2); p.dec_line([(x - 22, y - 12), (x + 20, y + 10)], "#b0362c", 1.0, 1)
            p.hitflash(x, y, 55, 0.3)
        else:                                                        # swept ring: pale clean disc, dust heaped at its rim
            p.dec_ell(x, y, 58, 46, "#3a384a", 0.35); p.dec_ell(x, y, 40, 32, "#7a7890", 0.25)

def ice(p, beat, x, y):
    pal = PAL["ice"]; R = p.rng
    def shard(cx, cy, L, W, ang, k=1.0):
        fwd = rot(L, 0, ang); back = rot(-L * 0.45, 0, ang); side = rot(0, W, ang)
        tip = (cx + fwd[0], cy + fwd[1]); tail = (cx + back[0], cy + back[1])
        up = (cx + side[0], cy + side[1]); dn = (cx - side[0], cy - side[1])
        p.m_poly([tip, up, tail], pal["accent"]); p.m_poly([tip, dn, tail], pal["body"])   # two-tone facets
        p.m_line([tip, up, tail, dn, tip], pal["edge"]); p.m_line([tip, tail], pal["edge"])  # hard dark edges
        p.e_line([tip, up], pal["core"], 0.9 * k)
        p.e_poly([tip, up, tail], pal["body"], 0.25 * k)
    def glint(gx, gy, k=1.6):
        p.e_cell(gx, gy, "#ffffff", k); p.e_cell(gx - CELL, gy, pal["core"], k * 0.4); p.e_cell(gx + CELL, gy, pal["core"], k * 0.4)
        p.e_cell(gx, gy - CELL, pal["core"], k * 0.4); p.e_cell(gx, gy + CELL, pal["core"], k * 0.4)
    if beat == "charge":
        p.m_poly([(x, y - 22), (x + 15, y), (x, y + 22), (x - 15, y)], pal["body"]); p.m_poly([(x, y - 22), (x + 15, y), (x, y)], pal["accent"])
        p.m_line([(x, y - 22), (x + 15, y), (x, y + 22), (x - 15, y), (x, y - 22)], pal["edge"])
        glint(x + 6, y - 10); glint(x - 20, y - 26, 1.0)
        for i in range(7): p.m_cell(x + R.uniform(-16, 16), y + R.uniform(26, 70), pal["accent"], a=0.4)   # cold vapour SINKS
        fuse_ring(p, x, y, 30, 0.7, pal["core"]); p.light(x, y, 100, pal["light"], 0.4)
    elif beat == "release":
        muzzle(p, x, y, "ice", ring=False, star=True)
        for k in range(6):                                           # a hexagonal ring of facets instead of a round ring
            a = k / 6 * 2 * math.pi; p.e_line([(x + 22 + math.cos(a) * 7, y + math.sin(a) * 22), (x + 22 + math.cos(a + 1.047) * 7, y + math.sin(a + 1.047) * 22)], pal["body"], 1.3)
        tx, ty = x + 155, y + 22; ang = math.atan2(22, 155)
        shard(tx, ty, 46, 9, ang)
        for i in range(10):                                          # frost glints hang where it passed
            t = R.uniform(0.1, 1); glint(x + 30 + (tx - x - 60) * t + R.uniform(-4, 4), y + 4 + (ty - y) * t + R.uniform(-8, 8), R.uniform(0.6, 1.4))
        p.light(tx, ty, 110, pal["light"], 0.45)
    else:
        body = beat == "body"
        if body:                                                     # the shard stays in: cut skin, red, rime creeping
            shard(x - 18, y - 10, 34, 7, math.atan2(10, 40)); p.dec_ell(x + 10, y + 2, 10, 7, "#8a1f1c", 1.0)
            p.hitflash(x, y, 60, 0.45)
        for k in range(9):                                           # frost creep: branching, stepped, crystalline
            a = k / 9 * 2 * math.pi; pts = [(x, y)]; cx_, cy_ = x, y
            for st in range(4):
                cx_ += math.cos(a) * 12; cy_ += math.sin(a) * 12; pts.append((cx_, cy_))
                b = a + R.choice([-0.8, 0.8]); p.dec_line([(cx_, cy_), (cx_ + math.cos(b) * 10, cy_ + math.sin(b) * 10)], pal["accent"], 0.85)
            p.dec_line(pts, pal["accent"], 0.9)
        p.dec_ell(x, y, 20, 18, "#d8f6ff", 0.8)
        if not body:
            for k in range(5): shard(x + R.uniform(-20, 20), y + R.uniform(-14, 14), R.uniform(14, 24), 5, R.uniform(-math.pi, math.pi), 0.6)
        for i in range(22):                                          # shatter: crisp triangles, not round particles
            a = R.uniform(-math.pi, math.pi); d = R.uniform(30, 110); cx_, cy_ = x + math.cos(a) * d, y + math.sin(a) * d * 0.85
            sz = R.uniform(5, 12); b = R.uniform(0, 6.28)
            p.m_poly([(cx_ + math.cos(b) * sz, cy_ + math.sin(b) * sz), (cx_ + math.cos(b + 2.4) * sz * 0.5, cy_ + math.sin(b + 2.4) * sz * 0.5), (cx_ + math.cos(b + 3.9) * sz * 0.6, cy_ + math.sin(b + 3.9) * sz * 0.6)], R.choice([pal["body"], "#2f9fc8", pal["accent"]]))
        for i in range(9): glint(x + R.uniform(-80, 80), y + R.uniform(-70, 60), R.uniform(0.8, 1.8))
        p.e_ell(x, y, 10, 10, pal["core"], 2.2); p.light(x, y, 140, pal["light"], 0.5)

def tk(p, beat, x, y):
    pal = PAL["telekinesis"]; R = p.rng
    def lens(cx, cy, r, k=1.0):
        p.warp(cx, cy, r * 1.8, "lens", 1.0 * k); p.d_ell(cx, cy, r * 0.7, r * 0.7, 0.45)   # the only school with a DARK heart
        p.e_ell(cx, cy, r, r, pal["body"], 1.5 * k, width=1); p.e_ell(cx, cy, r + 6, r + 6, pal["core"], 0.5 * k, width=1)
    if beat == "charge":
        lens(x, y, 16)
        for i in range(3):                                           # three pebbles orbit, lifted
            a = i / 3 * 2 * math.pi + 0.4; p.m_cell(x + math.cos(a) * 30, y + math.sin(a) * 14, R.choice(["#6a6578", "#7a7488"]), s=2)
            p.e_cell(x + math.cos(a) * 30 - CELL, y + math.sin(a) * 14, pal["body"], 0.5)
        fuse_ring(p, x, y, 36, 0.7, pal["core"]); p.light(x, y, 100, pal["light"], 0.35)
    elif beat == "release":
        muzzle(p, x, y, "telekinesis", ring=False)
        for k in range(2): p.e_ell(x + 20 + k * 14, y + 2, 8 + k * 3, 22 + k * 10, pal["body"], 1.1 - k * 0.4, width=1)
        tx, ty = x + 150, y + 22
        lens(tx, ty, 20)
        for k in range(3): p.e_ell(tx - 34 - k * 30, ty - 2 - k * 2, 8, 18 - k * 3, pal["body"], 0.8 - k * 0.22, width=1)   # ripples left behind
        for i in range(5):
            p.m_cell(tx - R.uniform(20, 120), ty + R.uniform(-30, 30), R.choice(["#6a6578", "#7a7488", "#55402c"]), s=R.choice([1, 2]))
        p.light(tx, ty, 120, pal["light"], 0.35)
    else:
        body = beat == "body"
        lens(x, y, 26, 1.2)
        for k, rr in enumerate((40, 58)): p.e_ell(x, y, rr, rr * 0.9, pal["body"], 0.9 - k * 0.35, width=1)
        if not body:                                                 # a round dent: concentric crush ring + pulled stones hanging
            p.dec_ell(x, y, 48, 44, "#1b1826", 0.55); p.dec_ell(x, y, 30, 28, "#2a2638", 0.45)
            for i in range(12):
                a = R.uniform(-math.pi, math.pi); d = R.uniform(40, 95)
                cx_, cy_ = x + math.cos(a) * d, y + math.sin(a) * d * 0.8
                p.m_cell(cx_, cy_, R.choice(["#6a6578", "#7a7488", "#5c5870"]), s=R.choice([2, 2, 3]))
                p.e_line([(cx_ - CELL, cy_ + CELL * 2), (cx_ + CELL * 3, cy_ + CELL * 2)], pal["body"], 0.5)   # violet underglow: held
        else:                                                        # the body is squeezed: bruise ring, robe bits lifted
            p.dec_ell(x, y, 26, 26, "#3a1830", 0.6); p.hitflash(x, y, 60, 0.4)
            for i in range(7):
                a = R.uniform(-math.pi, 0); d = R.uniform(40, 80); p.m_cell(x + math.cos(a) * d, y + math.sin(a) * d, "#26305a", s=2)
        p.light(x, y, 140, pal["light"], 0.4)

PAINT = {"fire": fire, "water": water, "earth": earth, "air": air, "ice": ice, "telekinesis": tk}

# ---------------------------------------------------------------- boards
PW, PH = 380, 330
CROPS = {"charge": (760, 400, 1140, 730), "release": (760, 400, 1140, 730), "stone": (200, 100, 580, 430), "body": (590, 250, 970, 580)}
SPOT = {"charge": (186, 140), "release": (186, 145), "stone": (190, 170), "body": (165, 118)}
ROWS = [("charge", "CHARGED AT THE WAND TIP (aim phase, 1.0 s of 1.5 s: the fuse ring 70% closed)"),
        ("release", "RELEASE  (frame N: pinpoint + school ring; N+6 shown: the body 0.9 m out)"),
        ("stone", "IMPACT ON STONE  (peak frame + 2: core, school body, debris, light, decal)"),
        ("body", "IMPACT ON A WIZARD  (peak + 2: hit flash, the robe opens onto flesh and bone)")]

def font(sz, bold=True):
    f = os.path.join(ROOT, "art/fonts", "AlegreyaSans-Bold.ttf" if bold else "AlegreyaSans-Medium.ttf")
    return ImageFont.truetype(f, sz)

def paint_panel(src, school, beat, seed):
    bg = src.crop(CROPS[beat])
    p = Panel(bg, seed)
    x, y = SPOT[beat]
    if beat in ("charge", "release"):
        p.e_ell(x, y, 5, 5, "#000000", 0)
    PAINT[school](p, "impact" if beat == "stone" else beat, x, y) if beat != "body" else PAINT[school](p, "body", x, y)
    p.emit *= EGAIN[school]
    img = p.render()
    return img, p.fxmask

def bolts_board(src, out):
    head, lab_w = 86, 0
    W = PW * 6; H = head + len(ROWS) * (PH + 28) + 40
    board = Image.new("RGB", (W, H), (12, 14, 24)); d = ImageDraw.Draw(board)
    d.text((18, 14), "ORDAN  SPELL VFX CONCEPT 01  -  the six MVP Bolts", font=font(34), fill=(243, 234, 210))
    d.text((18, 54), "Paintover on real frames (stage1_wizard_closeup). One cell = one effect voxel (~3 cm). Lookdev target for docs/style/spell_vfx_bible.md, not final art.", font=font(18, False), fill=(154, 149, 138))
    panels = {}
    for r, (beat, title) in enumerate(ROWS):
        y0 = head + r * (PH + 28)
        d.text((18, y0 + 2), title, font=font(19), fill=(255, 196, 107))
        for c, s in enumerate(ORDER):
            img, fxm = paint_panel(src, s, beat, 1000 + r * 10 + c)
            panels[(beat, s)] = (img, fxm)
            board.paste(Image.fromarray((img * 255).astype(np.uint8)), (c * PW, y0 + 26))
            if r == 0:
                d.text((c * PW + 10, y0 + 30), NAMES[s], font=font(22), fill=(236, 230, 214))
    d.text((18, H - 30), "Read at a glance: fire = tongues UP + embers + smoke, water = dark heavy slug + white crest + falling drops, earth = dark blocks + glowing seams + grey dust, "
           "air = thin twin spiral + refraction, ice = two-tone facets + hard edges + glints, TK = dark lens + violet rim + lifted stones.", font=font(16, False), fill=(154, 149, 138))
    board.save(os.path.join(out, "vfx_concept_bolts.png"))
    return panels

def effect_lab(img, m, mode):
    """The rendered body of an effect: the per-channel MEDIAN in CIELAB of the effect's own pixels (emitters and
    effect matter, after glow and blending) through the vision simulation. A median, not a mean, so a white core or
    a few dark smoke cells do not drag it: it is what most of the effect looks like."""
    px = sim(img[m][None], mode)[0] if m.any() else sim(img.reshape(1, -1, 3), mode)[0]
    return np.median(lab(px), 0), int(m.sum())

def cvd_board(panels, out):
    modes = ["normal", "deutan", "protan", "tritan", "grey"]
    tw, th = 190, 165; lw = 120; head = 118
    beats = ["release", "stone"]
    W = lw + tw * 6 * 2 + 30 + 700; H = head + len(modes) * (th + 6) + 40 + 360
    board = Image.new("RGB", (W, H), (12, 14, 24)); d = ImageDraw.Draw(board)
    d.text((18, 14), "ORDAN  SPELL VFX CONCEPT 02  -  value ladder and colour-vision proof", font=font(34), fill=(243, 234, 210))
    d.text((18, 54), "Left: the release and stone-impact panels of concept 01 through Machado 2009 (severity 1.0) and greyscale. Right: the ladder, measured on the rendered pixels.", font=font(18, False), fill=(154, 149, 138))
    for bi, beat in enumerate(beats):
        x0 = lw + bi * (tw * 6 + 15)
        d.text((x0, head - 24), "RELEASE" if beat == "release" else "IMPACT ON STONE", font=font(18), fill=(255, 196, 107))
        for mi, mode in enumerate(modes):
            y0 = head + mi * (th + 6)
            if bi == 0: d.text((12, y0 + th // 2 - 10), mode.upper(), font=font(18), fill=(207, 200, 184))
            for c, s in enumerate(ORDER):
                img = sim(panels[(beat, s)][0], mode)
                t = Image.fromarray((img * 255).astype(np.uint8)).resize((tw, th), Image.LANCZOS)
                board.paste(t, (x0 + c * tw, y0))
                if mi == 0: d.text((x0 + c * tw + 6, y0 + 4), NAMES[s][:5], font=font(15), fill=(236, 230, 214))
    # ---- the ladder, measured
    rx = lw + tw * 12 + 45; ry = head - 24
    d.text((rx, ry), "LADDER (L*, CIELAB)", font=font(20), fill=(255, 196, 107))
    def rl(s, mode): return np.mean([effect_lab(*panels[(b, s)], mode)[0] for b in ("release", "stone")], 0)
    sw = {s: lab(hexf(PAL[s]["body"]))[0] for s in ORDER}
    rlab = {s: rl(s, "normal") for s in ORDER}
    rend = {s: rlab[s][0] for s in ORDER}
    def lab2rgb(L):
        y = ((L + 16) / 116) ** 3 if L > 8 else L / 903.3; return np.array([unlin(np.array(y))] * 3).ravel()
    stats = {s: lab2rgb(rend[s]) for s in ORDER}
    order = sorted(ORDER, key=lambda s: -LADDER[s])
    bar_x = rx + 150; bar_w = 360
    for i, s in enumerate(order):
        y = ry + 34 + i * 46
        d.text((rx, y + 6), f"{NAMES[s][:11]}  ({LADDER[s]})", font=font(17), fill=(236, 230, 214))
        for k, (val, colr) in enumerate(((sw[s], PAL[s]["body"]), (rend[s], None))):
            yy = y + k * 18
            fillc = tuple(int(v * 255) for v in (hexf(colr) if colr else stats[s]))
            d.rectangle([bar_x, yy, bar_x + int(bar_w * val / 100), yy + 14], fill=fillc)
            g = int(unlin(np.array([((val + 16) / 116) ** 3 if val > 8 else val / 903.3]))[0] * 255)
            d.rectangle([bar_x - 24, yy, bar_x - 8, yy + 14], fill=(g, g, g))
            d.text((bar_x + int(bar_w * val / 100) + 6, yy - 2), f"{val:4.0f} {'body swatch' if k == 0 else 'rendered effect median'}", font=font(13, False), fill=(154, 149, 138))
    # ---- pairwise minimum dE2000 per mode (body swatches and rendered means), refs included for the swatches
    y = ry + 34 + 6 * 46 + 10
    d.text((rx, y), "closest pair per vision mode (CIEDE2000)", font=font(17), fill=(255, 196, 107)); y += 26
    report = {"ladder_swatch_Lstar": {s: round(float(sw[s]), 1) for s in ORDER}, "ladder_rendered_Lstar": {s: round(float(rend[s]), 1) for s in ORDER}, "modes": {}}
    for mode in ["normal", "deutan", "protan", "tritan", "grey"]:
        sws = {s: lab(sim(hexf(PAL[s]["body"])[None, None], mode)[0, 0]) for s in ORDER}
        rds = {s: rl(s, mode) for s in ORDER}
        a = min(((de2000(sws[p], sws[q]), p, q) for p, q in itertools.combinations(ORDER, 2)))
        b = min(((de2000(rds[p], rds[q]), p, q) for p, q in itertools.combinations(ORDER, 2)))
        refs = dict(sws); refs.update({k: lab(sim(hexf(v)[None, None], mode)[0, 0]) for k, v in REFS.items() if k != "night stone"})
        c = min(((de2000(refs[p], refs[q]), p, q) for p, q in itertools.combinations(refs, 2)))
        report["modes"][mode] = {"swatch_min": [round(a[0], 1), a[1], a[2]], "rendered_min": [round(b[0], 1), b[1], b[2]], "with_refs_min": [round(c[0], 1), c[1], c[2]]}
        d.text((rx, y), f"{mode:7s}  swatch {a[0]:5.1f} {a[1][:4]}/{a[2][:4]}   rendered {b[0]:5.1f} {b[1][:4]}/{b[2][:4]}", font=font(15, False), fill=(207, 200, 184)); y += 22
    y += 8
    for t in ("Gate (bible 2.3): body swatch min dE >= 12 and rendered min dE >= 10 in normal,",
              "deutan, protan, tritan; rendered medians within +-4 L* of the ladder target and >= 8 L*",
              "apart (grey row); the pattern column carries the rest.", "Ladder order by target: fire 84, ice 74, air 64, TK 54, water 42, earth 32."):
        d.text((rx, y), t, font=font(15, False), fill=(154, 149, 138)); y += 20
    y += 10
    # ---- pattern key (the second, non-colour channel)
    keys = [("fire", "tongues rise + embers + dark smoke above"), ("water", "dark mass, white crest, drops FALL"),
            ("earth", "square blocks, bright seams, grey dust"), ("air", "two thin spiral lines, see-through"),
            ("ice", "triangles, hard dark edges, star glints"), ("telekinesis", "dark centre, bright ring, ripples")]
    d.text((rx, y), "PATTERN (survives greyscale)", font=font(17), fill=(255, 196, 107)); y += 24
    for s, t in keys:
        d.text((rx, y), f"{NAMES[s][:11]:12s} {t}", font=font(15, False), fill=(207, 200, 184)); y += 20
    # ---- swatch strip with references, all modes (bottom)
    y0 = head + len(modes) * (th + 6) + 24
    d.text((18, y0), "LAYER SWATCHES (core / body / edge / accent / light) and references, per vision mode", font=font(18), fill=(255, 196, 107))
    y0 += 30
    for mi, mode in enumerate(modes):
        yy = y0 + mi * 60
        d.text((12, yy + 18), mode.upper(), font=font(16), fill=(207, 200, 184))
        x = lw
        for s in ORDER:
            for key in ("core", "body", "edge", "accent", "light"):
                c = sim(hexf(PAL[s][key])[None, None], mode)[0, 0]
                d.rectangle([x, yy, x + 34, yy + 50], fill=tuple(int(v * 255) for v in c)); x += 36
            x += 14
        for k, v in REFS.items():
            c = sim(hexf(v)[None, None], mode)[0, 0]; d.rectangle([x, yy, x + 50, yy + 50], fill=tuple(int(t * 255) for t in c)); x += 54
            if mi == 0: d.text((x - 54, yy - 18), k.split(" ")[0], font=font(13, False), fill=(154, 149, 138))
    board.save(os.path.join(out, "vfx_concept_cvd.png"))
    with open(os.path.join(out, "vfx_concept_ladder.json"), "w") as f: json.dump(report, f, indent=1)
    return report

def measure(src):
    for s in ORDER:
        ls = []
        for i, b in enumerate(("release", "stone")):
            img, m = paint_panel(src, s, b, 1000 + (i + 1) * 10 + ORDER.index(s))
            ls.append(effect_lab(img, m, "normal")[0][0])
        print(f"{s:12s} target {LADDER[s]:3d}  rendered {np.mean(ls):5.1f}  ({ls[0]:.1f} / {ls[1]:.1f})")

def main():
    screens, out = sys.argv[1], sys.argv[2]
    if out == "--measure":
        measure(Image.open(os.path.join(screens, "stage1_wizard_closeup.png")).convert("RGB")); return
    src = Image.open(os.path.join(screens, "stage1_wizard_closeup.png")).convert("RGB")
    panels = bolts_board(src, out)
    rep = cvd_board(panels, out)
    print(json.dumps(rep, indent=1))

if __name__ == "__main__":
    main()
