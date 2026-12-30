#!/usr/bin/env python3
"""The people of the academy (docs/tech/academy_people.md): each one of data/academy_people.json "people" sculpted whole,
standing, in the wizards' own fine voxels (the body's 1.4 cm, the head's 0.9 cm), with their faces (gen_wizard_head.py) and
a robe, hair, hat and things of their own, then skinned as FineSmooth skins a wizard: every fine voxel a tile whose corners
lie on the shape. One mesh a person with coarser levels for the distance; a corner knows its colour slot, how far it goes
with the free arm, the forearm, the head and the skirt, so one shader (shaders/academy_person.gdshader) poses and paints it.
Scenery only: nobody here is ever hit, cut or cast at.

    python3 tools/gen_academy_people.py OUT_DIR [id ...]      -> OUT_DIR/<id>.bin
    godot --headless --path . --script res://tools/bake_academy_people.gd -- OUT_DIR     -> art/people/<id>.res

Lengths in metres on a grown person 1.78 m tall (`tall` scales the body); a head's in its own fine cells. numpy, scipy."""
import json, math, os, sys
import numpy as np
from scipy import ndimage as nd

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_wizard_head as H
from gen_wizard_head import smin, smax, e3, c3, chain

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
CELL = 0.01375            # the body's fine voxel
HF = H.HF                 # the head's
LODS = (1, 2, 4, 7)       # voxels of a level, in fine voxels
SKIN, LIP, HAIR, BEARD, BROW, IRIS, WHITE, DARK, ROBE, LINING, TRIM, SASH, TUNIC, BOOT, FELT, BAND, EXTRA, EXTRA2, LEATHER, METAL, GLOW, WOOD, BLUSH = range(23)
FAR = 1e3


def V(*a):
    return np.array(a, float)


def ell(P, c, r):
    return e3(P[0], P[1], P[2], c, r)


def cap(P, a, b, ra, rb=None):
    return c3(P[0], P[1], P[2], a, b, ra, rb)


def box(P, c, h, r=0.0, yaw=0.0):
    x, y, z = P[0] - c[0], P[1] - c[1], P[2] - c[2]
    if yaw:
        x, z = x * math.cos(yaw) - z * math.sin(yaw), x * math.sin(yaw) + z * math.cos(yaw)
    q = [np.abs(x) - h[0] + r, np.abs(y) - h[1] + r, np.abs(z) - h[2] + r]
    return np.sqrt(sum(np.clip(a, 0, None) ** 2 for a in q)) + np.minimum(np.maximum(np.maximum(q[0], q[1]), q[2]), 0) - r


def ring(P, c, rx, rz, r, lift=0.0):
    q = np.sqrt(((P[0] - c[0]) / rx) ** 2 + ((P[2] - c[2]) / rz) ** 2)
    y = c[1] + lift * np.clip(-(P[2] - c[2]) / rz, -1, 1)
    return np.sqrt(((q - 1) * min(rx, rz)) ** 2 + (P[1] - y) ** 2) - r


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


class Layers:
    """The shape so far, and the colour slot and shade of whatever is outermost at each point."""

    def __init__(self, shape):
        self.d = np.full(shape, FAR)
        self.slot = np.full(shape, ROBE, np.uint8)
        self.shade = np.ones(shape)

    def add(self, d, slot, shade=1.0, k=0.0):
        near = d < self.d
        self.slot = np.where(near, slot, self.slot).astype(np.uint8)
        self.shade = np.where(near, shade, self.shade)
        self.d = smin(self.d, d, k) if k > 0 else np.minimum(self.d, d)

    def paint(self, where, slot=None, shade=None):
        if slot is not None:
            self.slot[where] = slot
        if shade is not None:
            self.shade[where] = np.broadcast_to(shade, self.shade.shape)[where]


# --- the body and its clothes ------------------------------------------------------------------------------------
# Where the arms are: shoulder, elbow, wrist of the +x side (the arm that waves); the other side mirrored or its own.
POSES = {
    "read": {"R": ((0.178, 1.405, -0.008), (0.238, 1.165, 0.02), (0.135, 1.13, 0.235)), "L": None},
    "ease": {"R": ((0.178, 1.405, -0.008), (0.245, 1.155, -0.015), (0.215, 0.95, 0.105)), "L": None},
    "staff": {"R": ((0.178, 1.405, -0.008), (0.245, 1.155, -0.015), (0.215, 0.95, 0.105)),
              "L": ((-0.178, 1.405, -0.008), (-0.285, 1.185, -0.02), (-0.385, 1.17, 0.175))},
    "clasp": {"R": ((0.178, 1.405, -0.008), (0.25, 1.17, 0.03), (0.055, 1.09, 0.205)),
              "L": ((-0.178, 1.405, -0.008), (-0.25, 1.17, 0.03), (-0.03, 1.07, 0.215))},
}


def arms_of(p):
    A = POSES[p.get("pose", "read")]
    R = [V(*q) for q in A["R"]]
    L = [q * V(-1, 1, 1) for q in R] if A["L"] is None else [V(*q) for q in A["L"]]
    w = p["build"].get("shoulders", 1.0)
    for a in (R, L):
        shift = V((w - 1.0) * abs(a[0][0]) * np.sign(a[0][0]), 0, 0)
        for i in range(3):
            a[i] = a[i] + shift
    return {1: R, -1: L}


def hand(P, W, f, sx, grip):
    """A palm, four fingers and a thumb: open and a little curled, or closed round a staff."""
    up = V(0, 1, 0) if abs(f[1]) < 0.8 else V(0, 0, 1)
    side = np.cross(f, up)
    side = side / np.linalg.norm(side) * sx           # away from the body
    n = np.cross(side, f) * sx                         # the back of the hand
    n = n if n[1] > 0 else -n
    pc = W + f * 0.045
    d = cap(P, W, W + f * 0.075, 0.02, 0.027)
    d = smin(d, ell(P, pc, (0.034, 0.024, 0.036)), 0.01)
    for i, z in enumerate((-0.024, -0.008, 0.008, 0.024)):
        a = pc + f * 0.034 + side * z
        if grip:
            b = a + f * 0.022 - n * 0.026
            d = np.minimum(d, np.minimum(cap(P, a, b, 0.0095), cap(P, b, b - f * 0.03 - n * 0.008, 0.009)))
        else:
            b = a + f * (0.034 - 0.004 * abs(i - 1.4)) + n * 0.004
            d = np.minimum(d, np.minimum(cap(P, a, b, 0.0095, 0.0088), cap(P, b, b + f * 0.022 + n * 0.012, 0.0088, 0.0075)))
    t = pc - side * 0.03
    return np.minimum(d, cap(P, t - f * 0.01, t + f * 0.034 + n * 0.008 - side * 0.006, 0.011, 0.0085))


def body(P0, p):
    b, r = p["build"], p["robe"]
    # An old back bends forward from the hips: the point is taken back to where it was on a straight one.
    st = b.get("stoop", 0.0)
    X, Y, Z = P0
    Z = Z - st * np.clip(Y - 0.95, 0, None) ** 2
    P = (X, Y, Z)
    L = Layers(X.shape)
    A = arms_of(p)
    sh = b.get("shoulders", 1.0)
    cw, cd = b.get("chest", [0.15, 0.108])
    ww, wd = b.get("waist", [0.125, 0.1])
    hw, hd = b.get("hips", [0.15, 0.115])
    belly = b.get("belly", 0.0)
    bust = b.get("bust", 0.0)
    ang = np.arctan2(Z, X)
    hy, top = r.get("hem", 0.12), r.get("waist_y", 1.03)
    fold_d, folds = r.get("fold", 0.05), r.get("folds", 9)
    # The trunk in its cloth.
    d = ell(P, (0, 1.28, -0.006), (cw + 0.012, 0.2, cd + 0.012))
    d = smin(d, ell(P, (0, 1.06, 0.022 * belly), (ww + 0.012 + 0.02 * belly, 0.17, wd + 0.012 + 0.055 * belly)), 0.06)
    if belly:
        d = smin(d, ell(P, (0, 1.02, 0.05 * belly), (ww + 0.015 * belly, 0.13, wd + 0.04 * belly)), 0.05)
    if bust:
        for sx in (-1, 1):
            d = smin(d, ell(P, (sx * 0.062, 1.285, cd * 0.62), (0.062, 0.062, 0.05 * bust + 0.02)), 0.045)
    for sx in (-1, 1):
        S = A[sx][0]
        d = smin(d, cap(P, (sx * 0.035, 1.485, -0.014), S + V(sx * 0.004, -0.004, 0), 0.046, 0.054), 0.055)
    # The skirt, falling from the waist in folds that deepen to the hem.
    t = np.clip((top - Y) / (top - hy), 0, 1)
    wob = np.sin(folds * ang + 0.7 + 0.8 * np.sin(ang * 2 + 1.1)) + 0.45 * np.sin(2.3 * folds * ang + 2.1)
    fold = 1 + fold_d * (0.12 + 0.88 * t) * wob
    fx, fz = r.get("flare", [0.3, 0.27])
    rx = (hw + 0.012 + (fx - hw) * t ** 0.9) * fold
    rz = (hd + 0.012 + 0.03 * belly * (1 - t) + (fz - hd) * t ** 0.9) * fold
    zc = -0.012 + 0.02 * belly * (1 - t)
    q = np.sqrt((X / rx) ** 2 + ((Z - zc) / rz) ** 2)
    skirt = (q - 1) * np.minimum(rx, rz) * 0.82
    ragged = hy + r.get("ragged", 0.0) * np.sin(ang * 13) * 0.5
    skirt = np.maximum(skirt, np.maximum(ragged - Y, Y - top - 0.05))
    skirt = np.maximum(skirt, -np.maximum(np.maximum(skirt, (q - 1) * np.minimum(rx, rz) + 0.03), Y - hy - 0.02))
    d = smin(d, skirt, 0.035)
    groove = 1 - 0.14 * np.clip(-wob, 0, 1.4) * (0.15 + 0.85 * t)         # the shade lying in the folds
    L.add(d, ROBE, groove)
    under = (Y < hy + 0.034) & (q < 0.93)
    L.paint(under, LINING, 0.9)
    # What the robe shows down its front: closed (a trimmed edge), or open over a tunic.
    front = Z > 0
    if r.get("open", 0.0):
        w = r["open"] * (0.55 + 0.75 * t) * np.where(Y > top, 0.75 + 0.9 * np.clip(Y - top, 0, 0.45) / 0.45, 1)
        panel = front & (np.abs(X) < w) & (Y > hy + 0.02) & (Y < 1.47)
        L.d = np.where(front & (Y > hy) & (Y < 1.5), smax(L.d, -(np.maximum(np.abs(X) - w, -L.d - 0.016)), 0.006), L.d)
        L.paint(panel, TUNIC, 0.96 + 0.06 * np.sin(X * 160))
        L.paint(front & (np.abs(np.abs(X) - w - 0.011) < 0.0115) & (Y < 1.47), TRIM)
    else:
        L.paint(front & (np.abs(X - 0.012) < 0.0125) & (Y < 1.45), TRIM)
    hemb = r.get("hem_band", 0.05)
    if hemb:
        L.paint((Y < hy + hemb) & (q > 0.9) & (L.slot != TUNIC), TRIM)
        if r.get("stitch", 0):         # a woven line in the band: little lozenges of the sash's colour
            n = np.floor((ang + math.pi) / (2 * math.pi) * r["stitch"] * 2)
            L.paint((np.abs(Y - hy - hemb * 0.52) < hemb * 0.24) & (n % 2 == 0) & (q > 0.9) & (L.slot == TRIM), SASH)
    if r.get("stars", 0.0):            # embroidered stars, thicker toward the hem
        gx, gy = (ang + math.pi) / (2 * math.pi) * 20, Y / 0.095
        ix, iy = np.floor(gx + 0.5 * (np.floor(gy) % 2)), np.floor(gy)
        h = np.mod(np.sin(ix * 12.98 + iy * 78.2) * 43758.5, 1)
        cx, cy = np.abs(np.mod(gx + 0.5 * (iy % 2), 1) - 0.5) * 0.095, np.abs(np.mod(gy, 1) - 0.5) * 0.095
        star = (np.minimum(cx, cy) < 0.007) & (np.maximum(cx, cy) < 0.021)
        L.paint(star & (h < r["stars"] * (0.35 + 0.65 * t)) & (L.slot == ROBE), METAL)
    # The arms: sleeves to the wrist, wide or gathered at a cuff; the hands out of them.
    arms = {}
    us, bell = r.get("sleeve", 0.058), r.get("bell", 0.1)
    for sx in (-1, 1):
        S, E, W = A[sx]
        f = (W - E) / np.linalg.norm(W - E)
        AL = Layers(X.shape)
        up = smin(cap(P, S, E, 0.054, us), ell(P, S + V(sx * 0.004, -0.02, 0), (0.058, 0.07, 0.06)), 0.03)
        ln = float(np.linalg.norm(W - E)) + r.get("sleeve_past", 0.0)
        al = (X - E[0]) * f[0] + (Y - E[1]) * f[1] + (Z - E[2]) * f[2]
        s = np.clip(al / ln, 0, 1)
        droop = r.get("droop", 0.045) * s * s * (0.35 if sx > 0 else 1.0)
        cx, cy, cz = E[0] + f[0] * s * ln, E[1] + f[1] * s * ln - droop, E[2] + f[2] * s * ln
        az = np.arctan2((X - cx), (Y - cy))
        rad = us + (bell - us) * s ** 1.3
        rad = rad * (1 + 0.05 * s * np.sin(5 * az + sx))
        lowr = np.sqrt((X - cx) ** 2 + (Y - cy) ** 2 + (Z - cz) ** 2)
        be = lowr - rad
        along = al - ln - r.get("sleeve_cut", 0.03) * np.clip((cy - Y) / bell, -1, 1)
        shell = np.maximum(np.maximum(be, along), -np.maximum(be + 0.02, -0.014 - along))   # (a rim, and the lining closed behind it: never a hollow)
        sl = smin(up, shell, 0.03) if r.get("bell", 0.1) > 0.05 else smin(up, np.maximum(be, along), 0.02)
        crease = 1 - 0.12 * np.clip(np.sin(al * 95 + 2 * az), 0, 1) * step(0.0, 0.4, np.clip(1 - np.abs(al) / 0.12, 0, 1))
        AL.add(sl, ROBE, crease)
        AL.paint((along > -0.028) & (al > 0), TRIM)
        AL.paint((be < -0.016) & (along > -0.034) & (al > 0), LINING, 1.0)
        AL.add(smax(cap(P, W - f * 0.06, W + f * 0.05, 0.037, 0.034), al - ln - 0.036, 0.01), TUNIC)       # the shirt's cuff
        hd_ = hand(P, W, f, sx, p.get("pose") == "staff" and sx < 0)
        AL.add(hd_, SKIN, 0.97)
        arms[sx] = AL
    # The neck, the collar, the sash and its tails.
    L.add(cap(P, (0, 1.42, -0.012), (0, 1.6, 0.004), b.get("neck", 0.05)), SKIN, 0.86)
    col = r.get("collar", 0.02)
    if col:
        L.add(ring(P, (0, 1.492, -0.006), 0.073, 0.07, col, 0.02), TRIM if not r.get("collar_robe") else ROBE, 1, 0.008)
    if r.get("high_collar"):
        c = r["high_collar"]
        cr = np.sqrt((X / (0.082 + 0.3 * np.clip(Y - 1.49, 0, 1))) ** 2 + ((Z + 0.004) / (0.082 + 0.3 * np.clip(Y - 1.49, 0, 1))) ** 2)
        wall = np.maximum(np.abs(cr - 1) * 0.082 - 0.011, np.maximum(1.46 - Y, Y - 1.49 - c * (0.55 + 0.45 * np.clip(-Z / 0.07, -1, 1))))
        L.add(np.where((np.abs(X) < 0.03) & (Z > 0), FAR, wall), EXTRA, 1.0)
    sy = top + 0.004
    if r.get("sash", 0.03):
        rs_x, rs_z = ww + 0.028 + 0.02 * belly, wd + 0.026 + 0.05 * belly
        # (tight over whatever cloth is there)
        L.add(np.maximum(L.d - 0.019, np.abs(Y - sy) - r.get("sash", 0.03)), SASH, 0.93 + 0.1 * np.sin(Y * 420), 0.004)
        if r.get("buckle"):
            L.add(box(P, (0.0, sy, rs_z + 0.022 * belly + 0.008), (0.026, 0.028, 0.022), 0.005), METAL)
        else:
            for dx, ln in ((0.05, 0.2), (0.078, 0.155)):
                zt = rs_z + 0.022 * belly
                L.add(cap(P, (dx, sy, zt - 0.002), (dx + 0.015, sy - ln, zt + 0.055 * ln / 0.2 + 0.012), 0.0125, 0.017), SASH, 0.95)
            L.add(ell(P, (0.06, sy, rs_z + 0.022 * belly), (0.026, 0.022, 0.018)), SASH)
    # Boots.
    for sx in (-1, 1):
        L.add(smin(ell(P, (sx * 0.085, 0.036, 0.06), (0.043, 0.038, 0.098)), cap(P, (sx * 0.08, 0.05, -0.01), (sx * 0.075, 0.3, -0.01), 0.043, 0.05), 0.03), BOOT)
    L.paint((Y < 0.014) & (L.slot == BOOT), DARK)
    extras(L, P, p, A, arms, dict(top=top, hy=hy, q=q, rs=(ww + 0.028 + 0.02 * belly, wd + 0.026 + 0.05 * belly), t=t, ang=ang, cd=cd, belly=belly))
    # An arm is a solid of its own, so that nothing it rubs against (a cape, the belt, a bag's strap) is dragged along when it
    # moves. Only an arm that leans on a staff is one with the trunk.
    free = {}
    none = np.zeros_like(X)
    for sx in (1, -1):
        S, E, W = A[sx]
        f = (W - E) / np.linalg.norm(W - E)
        if sx > 0 or p.get("pose") != "staff":
            free[sx] = {"arm": step(0.0, 0.1, np.sqrt((X - S[0]) ** 2 + (Y - S[1]) ** 2 + (Z - S[2]) ** 2) - 0.02),
                        "elbow": step(-0.045, 0.045, (X - E[0]) * f[0] + (Y - E[1]) * f[1] + (Z - E[2]) * f[2]), "head": none, "skirt": none}
            continue
        a = arms[sx]
        near = a.d < L.d
        L.slot = np.where(near, a.slot, L.slot).astype(np.uint8)
        L.shade = np.where(near, a.shade, L.shade)
        k = 0.045 * np.clip(1 - (np.sqrt((X - S[0]) ** 2 + (Y - S[1]) ** 2 + (Z - S[2]) ** 2) - 0.03) / 0.12, 0, 1)
        L.d = np.where(k > 1e-4, smin(L.d, a.d, np.maximum(k, 1e-4)), np.minimum(L.d, a.d))
    L.d = np.maximum(L.d, -Y)
    still = {"arm": none, "elbow": none, "head": none, "skirt": np.clip((top - 0.1 - Y) / (top - 0.1), 0, 1)}
    return L, still, arms, free


def extras(L, P, p, A, arms, g):
    X, Y, Z = P
    ang = g["ang"]
    for e in p.get("extras", []):
        k = e["kind"]
        slot = {"extra": EXTRA, "robe": ROBE, "leather": LEATHER, "trim": TRIM, "sash": SASH}[e.get("slot", "extra")]
        if k in ("cape", "shawl"):
            lo = e.get("to", 1.17)
            t = np.clip((1.5 - Y) / (1.5 - lo), 0, 1)
            n = e.get("folds", 11)
            wob = np.sin(n * ang + 1.0)
            rx = (0.085 + (e.get("wide", 0.285) - 0.085) * np.sin(t * math.pi * 0.5) ** 0.75) * (1 + e.get("fold", 0.035) * t * wob)
            rz = (0.08 + (e.get("deep", 0.2) - 0.08) * np.sin(t * math.pi * 0.5) ** 0.85) * (1 + e.get("fold", 0.035) * t * wob)
            q = np.sqrt((X / rx) ** 2 + ((Z + 0.004) / rz) ** 2)
            lo_ = lo + (0.05 * np.abs(np.sin(ang * 6)) if k == "shawl" else 0) + (e.get("point", 0.0) * np.clip(np.abs(X) / 0.2, 0, 1) if e.get("point") else 0)
            o = np.maximum((q - 1) * np.minimum(rx, rz) * 0.85, np.maximum(lo_ - Y, Y - 1.51))
            o = np.maximum(o, -((q - 1) * np.minimum(rx, rz) + max(0.022, 1.7 * (X[1, 0, 0] - X[0, 0, 0]))))         # (never thinner than its tiles)
            if e.get("open"):
                o = np.where((Z > 0) & (np.abs(X) < e["open"] * t), FAR, o)
            sh = (1 - 0.13 * np.clip(-wob, 0, 1) * t) * (1 if k == "cape" else 0.92 + 0.14 * ((np.floor(Y / CELL) + np.floor(ang * 14)) % 2))
            L.add(o, slot, sh)
            L.paint((o < 0.006) & (Y < lo_ + e.get("band", 0.026)) & (L.slot == slot), EXTRA2)
            if e.get("clasp"):
                L.add(ell(P, (0, 1.468, 0.082), (0.02, 0.02, 0.014)), METAL)
        elif k == "scarf":
            q = ring(P, (0, 1.503, 0.0), 0.086, 0.086, 0.034, -0.012)
            st = lambda v: np.where(np.floor(v) % 2 == 0, EXTRA, EXTRA2)
            L.add(q, st((ang + 9) * 3.2), 0.95 + 0.06 * np.sin(Y * 300))
            for dx, ln, zz in ((0.045, e.get("tail", 0.3), g["cd"] + 0.022), (-0.03, e.get("tail", 0.3) * 0.62, g["cd"] + 0.03)):
                a, b = V(dx, 1.49, 0.085), V(dx * 1.25, 1.49 - ln, zz + 0.045 * g["belly"])
                tail = np.maximum(cap(P, a, b, 0.031), np.abs(Z - np.interp(Y, [b[1], a[1]], [b[2], a[2]])) - 0.013)
                L.add(tail, st(Y / 0.042), 0.95 + 0.06 * np.sin(Y * 300))
        elif k == "apron":
            m = np.maximum(np.maximum(np.abs(X) - np.interp(Y, [0.5, 0.95, 1.05, 1.36], [0.19, 0.17, 0.115, 0.09]), Y - 1.36), np.maximum(e.get("to", 0.42) - Y, -Z))
            L.add(np.maximum(L.d - 0.014, m), slot, 0.96)
            L.paint((np.abs(np.abs(X) - 0.075) < 0.05) & (np.abs(Y - 0.86) < 0.055) & (Z > 0) & (L.slot == slot), slot, 0.84)
            L.add(np.maximum(L.d - 0.012, np.maximum(np.abs(np.abs(X) - 0.075) - 0.013, 1.34 - Y)), slot, 0.85)
        elif k == "satchel":
            sx = e.get("side", -1)
            x0, x1 = -sx * 0.1, sx * 0.17
            ln = math.hypot(x1 - x0, 0.58)
            strap = np.maximum(L.d - 0.013, np.maximum(np.abs((X - x0) * 0.58 + (Y - 1.5) * (x1 - x0)) / ln - 0.017, 0.92 - Y))
            L.add(strap, LEATHER, 0.9)
            c = V(sx * (0.205 + 0.03 * g["belly"]), 0.9, 0.05)
            L.add(box(P, c, (0.045, 0.085, 0.11), 0.018), LEATHER)
            L.add(box(P, c + V(sx * 0.012, 0.028, 0), (0.045, 0.062, 0.116), 0.016), LEATHER, 0.8)
            L.add(box(P, c + V(sx * 0.056, -0.028, 0), (0.008, 0.016, 0.014), 0.003), METAL)
            if e.get("scroll"):
                L.add(cap(P, c + V(0, 0.05, -0.05), c + V(0, 0.2, -0.075), 0.02), TUNIC)
                L.add(cap(P, c + V(0.0, 0.05, 0.035), c + V(-0.004, 0.16, 0.05), 0.016), TUNIC, 0.88)
        elif k == "hood":
            L.add(ell(P, (0, 1.435, -0.115), (0.12, 0.09, 0.055)), slot, 0.96, 0.03)
            L.add(ring(P, (0, 1.49, -0.03), 0.1, 0.095, 0.028, 0.035), slot, 1.0, 0.02)
            L.paint((L.slot == slot) & (((X / 0.06) ** 2 + ((Z + 0.1) / 0.035) ** 2) < 1) & (Y > 1.48), LINING, 0.95)
        elif k == "pouch":
            x = e.get("x", -0.1)
            c = V(x, g["top"] - 0.065, math.sqrt(max(0.0, 1 - (x / g["rs"][0]) ** 2)) * g["rs"][1] + 0.022 * g["belly"] + 0.026)
            L.add(ell(P, c, (0.038, 0.045, 0.028)), LEATHER, 1, 0.004)
            L.add(ell(P, c + V(0, 0.026, 0.006), (0.04, 0.024, 0.028)), LEATHER, 0.78)
        elif k == "keys":
            c = V(0.13, g["top"] - 0.05, g["rs"][1] * 0.72 + 0.05)
            rr = np.sqrt((X - c[0]) ** 2 + (Y - c[1]) ** 2)
            L.add(np.sqrt((rr - 0.034) ** 2 + (Z - c[2]) ** 2) - 0.0095, METAL)
            for i, a in enumerate((-0.5, -0.1, 0.32)):
                q = c + V(math.sin(a) * 0.036, -0.036, 0.004 * i)
                e_ = q + V(math.sin(a) * 0.075, -0.075, 0.008)
                L.add(cap(P, q, e_, 0.0095), METAL, 0.9)
                L.add(box(P, e_ + V(0.012, 0.006, 0), (0.017, 0.011, 0.009)), METAL, 0.85)
        elif k == "vials":
            for i, x in enumerate((-0.115, -0.07, 0.115)):
                c = V(x, g["top"] - 0.052, math.sqrt(max(0.0, 1 - (x / g["rs"][0]) ** 2)) * g["rs"][1] + 0.022 * g["belly"] + 0.02)
                L.add(cap(P, c, c + V(0, 0.045, 0), 0.015), GLOW if i == e.get("lit", 1) else EXTRA)
                L.add(cap(P, c + V(0, 0.058, 0), c + V(0, 0.064, 0), 0.01), LEATHER)
        elif k == "sprigs":            # leaves and flowers tucked in the belt
            for i in range(7):
                a = -0.9 + 0.3 * i
                c = V(0.09 * math.sin(a) - 0.06, g["top"] + 0.012, g["rs"][1] + 0.018)
                t2 = c + V(math.sin(a) * 0.05, 0.075 + 0.02 * (i % 3), 0.012)
                L.add(cap(P, c, t2, 0.006), EXTRA, 0.9)
                L.add(ell(P, t2, (0.015, 0.018, 0.012)), EXTRA2 if i % 2 else EXTRA)
        elif k == "staff":
            W = A[-1][2]
            f = (W - A[-1][1]) / np.linalg.norm(W - A[-1][1])
            c = W + f * 0.075 - V(0, 0.025, 0)
            th = e.get("tall", 1.95)
            kn = 0.0015 * np.sin(Y * 60)
            L.add(cap(P, (c[0], 0.02, c[2]), (c[0], th, c[2]), max(0.0155, 0.62 * (X[1, 0, 0] - X[0, 0, 0]))) - kn, WOOD, 0.95 + 0.08 * np.sin(Y * 37))
            L.add(cap(P, (c[0], 0.012, c[2]), (c[0], 0.05, c[2]), 0.02), METAL)
            if e.get("head") == "lantern":
                hx, hz = c[0] - 0.035, c[2] + 0.1
                L.add(cap(P, (c[0], th - 0.02, c[2]), (c[0] - 0.015, th + 0.045, c[2] + 0.045), 0.013), METAL)
                L.add(cap(P, (c[0] - 0.015, th + 0.045, c[2] + 0.045), (hx, th + 0.02, hz), 0.012), METAL)
                L.add(cap(P, (hx, th + 0.02, hz), (hx, th - 0.05, hz), 0.0065), METAL)
                y0 = th - 0.17
                L.add(np.maximum(cap(P, (hx, y0, hz), (hx, y0 + 0.07, hz), 0.043, 0.036), 0 * X - 1), GLOW)
                for i in range(4):
                    a = math.pi / 4 + i * math.pi / 2
                    L.add(cap(P, (hx + 0.047 * math.cos(a), y0 - 0.045, hz + 0.047 * math.sin(a)), (hx + 0.04 * math.cos(a), y0 + 0.105, hz + 0.04 * math.sin(a)), 0.0075), METAL, 0.8)
                L.add(cap(P, (hx, y0 - 0.055, hz), (hx, y0 - 0.043, hz), 0.05), METAL)
                L.add(cap(P, (hx, y0 + 0.105, hz), (hx, y0 + 0.135, hz), 0.056, 0.012), METAL)
            elif e.get("head") == "crescent":
                rr = np.sqrt((X - c[0]) ** 2 + (Y - th - 0.075) ** 2)
                moon = np.maximum(np.sqrt((rr - 0.055) ** 2 + (Z - c[2]) ** 2) - 0.0135, -(np.sqrt((X - c[0] - 0.045) ** 2 + (Y - th - 0.09) ** 2) - 0.045))
                L.add(moon, METAL)
                L.add(ell(P, (c[0] + 0.004, th + 0.075, c[2]), (0.022, 0.022, 0.022)), GLOW)
        elif k == "book":              # held under the still arm
            W = A[-1][1]
            c = W + V(0.03, -0.12, 0.075)
            arms[-1].add(box(P, c, (0.032, 0.115, 0.085), 0.008), EXTRA)
            arms[-1].add(box(P, c + V(0, 0.004, 0.006), (0.022, 0.113, 0.085), 0.004), TUNIC, 1.1)
        elif k == "chain":             # a chain of office
            q = np.sqrt((X / 0.125) ** 2 + ((Y - 1.46) / 0.2) ** 2)
            m = (Z > 0) & (Y < 1.47)
            links = np.maximum(np.abs(q - 1) * 0.12 - 0.012, L.d - 0.014)
            L.add(np.where(m, links, FAR), METAL, 0.86 + 0.2 * (np.floor(np.arctan2(Y - 1.46, X) * 12) % 2))
            L.add(np.where(m, np.maximum(np.sqrt(X ** 2 + (Y - 1.235) ** 2) - 0.034, L.d - 0.022), FAR), METAL)
            L.add(np.where(m, np.maximum(np.sqrt(X ** 2 + (Y - 1.235) ** 2) - 0.016, L.d - 0.03), FAR), GLOW)


# --- heads: hair, beards, hats --------------------------------------------------------------------------------------

def hair_of(style, u, v, w):
    """[(distance, slot)] of the hair, over the adept's skull."""
    cap_ = lambda front, back=-9.0, side=-1.5, grow=0.0: np.maximum(
        e3(u, v, w, (0, 3.8, -1.8), (13.6 + grow, 15.7 + grow, 14.8 + grow)), np.interp(w, [-16, -6, 2, 6, 16], [back, back + 1, side, front, front]) - v)
    n = lambda a, s: a * np.sin(u * s + 1.3) * np.sin(v * s * 0.9) * np.sin(w * s + 0.4)
    if style == "none":
        return np.full(np.shape(u), FAR)
    if style == "short":
        d = cap_(8.8)
        for i in range(7):
            x = -7.5 + 2.5 * i
            d = np.minimum(d, c3(u, v, w, (x, 14.5, 7.5), (x + 1.6, 9.0 + (i % 2), 12.4), 2.4, 1.3))
        return d
    if style == "tousled":
        d = cap_(9.2, -8, -1, 0.6) + n(0.9, 0.9)
        for i in range(16):
            a = i * 2.4
            r = 4 + 9.5 * math.sqrt(i / 16.0)
            c = (r * math.cos(a), 16.5 - 0.055 * r * r, -2 + r * math.sin(a))
            d = np.minimum(d, c3(u, v, w, c, (c[0] * 1.22 + 1.2, c[1] + 2.4, c[2] * 1.22 + 1), 2.7, 0.9))
        return d
    if style == "curls":
        d = cap_(8.4, -9, -3, 0.6)
        for i in range(60):
            y = 1 - 2 * (i + 0.5) / 60
            r = math.sqrt(1 - y * y)
            a = i * 2.39996
            x, z = r * math.cos(a), r * math.sin(a)
            c = (14.4 * x, 3.8 + 16.2 * y, -2.2 + 15.4 * z)
            if c[1] > np.interp(c[2], [-16, -4, 3, 7, 16], [-11, -9, 0, 9, 9]):
                d = np.minimum(d, e3(u, v, w, c, (3.7, 3.5, 3.7)))
        return d
    if style == "puff":
        d = np.maximum(e3(u, v, w, (0, 5.4, -3.2), (19, 18.5, 18.5)), np.interp(w, [-22, -4, 3, 8, 16], [-12, -9, 2, 9.2, 9.2]) - v)
        return d + n(1.0, 1.25)
    if style == "bowl":
        d = e3(u, v, w, (0, 3.6, -1.4), (14.4, 16.1, 15.3))
        return np.maximum(d, np.interp(w, [-16, -4, 4, 10, 16], [-7, -5.5, -1.5, 6.6, 6.9]) - v)
    if style == "bun":
        d = H._hair_cap(u, v, w, line_front=8.6)
        d = np.maximum(d, -9 - v)
        b = e3(u, v, w, (0, 14.5, -14.5), (6.4, 6.0, 6.0)) + 0.5 * np.sin(6 * np.arctan2(v - 14.5, u) + (w + 14) * 0.6)
        return smin(d, b, 1.4)
    if style == "pigtails":
        d = np.maximum(H._hair_cap(u, v, w, line_front=8.0), -9 - v)
        for i in range(-3, 4):
            d = np.minimum(d, c3(u, v, w, (i * 2.3, 12.0, 10.0), (i * 2.4, 6.6, 12.8 - 0.18 * i * i), 2.0, 1.5))
        for sx in (-1, 1):
            q = [(sx * 13, 1, -5), (sx * 16.5, -4, -5), (sx * 17, -12, -4), (sx * 16, -20, -2.5), (sx * 15.2, -26, -1.5)]
            t = chain(u, v, w, q, [3.4, 3.9, 3.6, 3.0, 1.2]) + 0.55 * np.sin((v + np.abs(u) * 0.8) * 1.5)
            d = np.minimum(d, t)
        return d
    if style == "bob":
        d = H._hair_cap(u, v, w, line_front=8.0)
        s = np.maximum(e3(u, v, w, (0, -1.5, -2.6), (15.6, 17, 14.6)), np.maximum(-12.5 - v, w - np.interp(v, [-13, -2, 9], [6.5, 4.5, 3.5])))
        d = smin(d, s, 2)
        for i in range(-4, 5):
            d = np.minimum(d, c3(u, v, w, (i * 2.0, 12.5, 9.6), (i * 2.2, 6.2, 12.9 - 0.17 * i * i), 1.9, 1.4))
        return d
    if style == "long":
        return np.minimum(np.minimum(H._hair_cap(u, v, w), H._long_back(u, v, w, bottom=-31)), H._side_locks(u, v, w, bottom=-25))
    if style == "waves":
        k = 1.3 * np.sin(v * 0.55 + 0.4)
        d = np.minimum(H._hair_cap(u, v, w), H._long_back(u - k, v, w, bottom=-34, width=14.6))
        return np.minimum(d, H._side_locks(u - k * 0.8, v, w, bottom=-27, x=12.6)) + 0.4 * np.sin(v * 1.1 + u * 0.3)
    if style == "side":                          # swept over one brow, shaved at the other side
        d = cap_(8.8, -8, 1)
        for i in range(6):
            d = np.minimum(d, c3(u, v, w, (-7 + i * 2.6, 15 - 0.1 * i * i, 5), (4.5 + i * 1.7, 9.2 - i * 0.9, 12.2 - i * 0.7), 3.0, 1.6))
        return d
    if style == "tail":                          # drawn back, one tail
        d = np.maximum(cap_(8.6), -9 - v)
        return np.minimum(d, chain(u, v, w, [(0, 7, -15.5), (0, 4, -19), (1, -6, -20.5), (2, -17, -19), (2.5, -24, -18)], [2.6, 3.7, 3.8, 3.0, 1.0]))
    if style == "locs":
        d = np.maximum(cap_(8.8, -9, 0), -FAR)
        for i in range(22):
            a = math.pi * (0.08 + 0.84 * i / 21) + math.pi
            x, z = 13.2 * math.cos(a), -1.5 + 13.6 * math.sin(a)
            L_ = -15 - 6 * math.sin(i * 2.1)
            d = np.minimum(d, chain(u, v, w, [(x * 0.85, 10, z * 0.85), (x * 1.08, 0, z * 1.08), (x * 1.12, L_, z * 1.08)], [2.0, 1.75, 1.3]))
        return d
    if style == "fringe_bald":                   # a crown gone bare, the rest fluffed out at the sides
        d = smax(e3(u, v, w, (0, 0.4, -3.4), (14.8, 9.6, 14.4)), np.maximum(w - 2.0, np.maximum(-10 - v, v - 6.4)), 3.0)
        return d + n(0.9, 1.1)
    if style == "wild":                          # a grey storm of it
        d = np.maximum(e3(u, v, w, (0, 1.5, -4), (18, 16.5, 16.5)), np.maximum(np.interp(w, [-20, 2, 7, 16], [-17, -10, 9, 9]) - v, w - np.interp(v, [-16, 9], [2, 11])))
        for i in range(26):
            a = i * 2.4
            y = 13 - i
            r = 16 + 1.5 * math.sin(i * 1.7)
            c = (r * math.cos(a), y, -4 + r * math.sin(a) * 0.9)
            if c[2] < 4:
                d = np.minimum(d, c3(u, v, w, (c[0] * 0.8, y + 1, c[2] * 0.8), (c[0] * 1.2, y - 2.5, c[2] * 1.18), 3.0, 1.0))
        return d
    return H.FACES[style](u, v, w)["hair"]


def beard_of(style, u, v, w, skin):
    far = np.full(np.shape(u), FAR)
    if not style:
        return far
    if style in H.FACES:
        return H.FACES[style](u, v, w)["beard"]
    mous = far
    for sx in (-1, 1):
        mous = np.minimum(mous, chain(u, v, w, [(0, -6.4, 13.0), (sx * 3.2, -7.2, 12.5), (sx * 6.2, -8.8, 10.9)], [1.5, 1.6, 0.8]))
    if style == "moustache":
        return np.minimum(mous, np.minimum(
            c3(u, v, w, (6.0, -8.6, 11.0), (9.2, -6.6, 10.4), 0.9, 0.5), c3(u, v, w, (-6.0, -8.6, 11.0), (-9.2, -6.6, 10.4), 0.9, 0.5)))
    if style == "full":                          # a great round bush of a beard
        d = e3(u, v, w, (0, -17.5, 6.6), (12.4, 14.5, 9.4))
        jaw = np.maximum(skin - 2.6, np.maximum(v - np.interp(np.abs(u), [0, 6, 12, 14], [-6.8, -5.5, -1.5, 0]), 1.0 - w))
        d = np.minimum(np.maximum(d, v - np.interp(np.abs(u), [0, 4, 12], [-11, -9.5, -3])), jaw)
        d = d + 0.8 * np.sin(u * 0.95 + np.sin(v * 0.35) * 1.5) * np.clip(-v / 14, 0.1, 1)
        return np.minimum(d, mous)
    if style == "goatee":
        return np.minimum(mous, chain(u, v, w, [(0, -13.0, 9.6), (0, -17.0, 9.8), (0, -21.5, 9.2)], [2.7, 2.2, 0.7]))
    if style == "stubble":
        return np.maximum(skin - 0.7, np.maximum(v - np.interp(np.abs(u), [0, 4, 12], [-6.6, -7, -1]), -w))
    return far


def hat_of(h, u, v, w, head):
    """The hat over `head` (skin and hair): [(distance, slot, shade)]."""
    k = h.get("kind", "cone")
    out = []
    if k == "none":
        return out
    # (worn tipped back off the brow, or cocked)
    a, c = math.radians(h.get("tip", 7.0)), math.radians(h.get("cock", 0.0))
    y0 = h.get("sit", 8.4)
    vv, ww = v - y0, w + 1.4
    vv, ww = vv * math.cos(a) - (-ww) * math.sin(a), ww * math.cos(a) - vv * math.sin(a)
    uu, vv = u * math.cos(c) - vv * math.sin(c), u * math.sin(c) + vv * math.cos(c)
    fit = head - 1.5
    if k == "beret":
        top = e3(uu + 1.5, vv - 4.5, ww + 1.0, (0, 0, 0), (17.5, 6.6, 17.5)) + 0.35 * np.sin(8 * np.arctan2(ww, uu))
        top = smin(top, np.maximum(fit, -vv - 0.5), 2.5)
        out.append((top, FELT, 0.95 + 0.06 * np.sin(8 * np.arctan2(ww, uu))))
        out.append((np.maximum(fit - 0.6, np.abs(vv - 0.4) - 1.7), BAND, 1))
        out.append((c3(uu, vv, ww, (-1.5, 10, -1), (-0.6, 14, -1), 1.0, 0.7), FELT, 1))
        return out
    base, height = h.get("base", 14.6), h.get("height", 52.0)
    bend, side, droop, rings = h.get("bend", 6.0), h.get("side", 0.0), h.get("droop", 0.0), h.get("rings", 0.0)
    pts, rad = [], []
    n = 30
    for i in range(n + 1):
        t = i / n
        y = height * t
        z = -bend * t * t
        x = side * t * t
        if droop and t > 0.55:
            s = (t - 0.55) / 0.45
            y = height * 0.55 + height * 0.45 * math.sin(s * math.pi * h.get("fall", 0.72)) * 0.62
            z -= droop * s * s
            x += h.get("fall_side", 0.0) * s * s
        pts.append((x, y, z))
        rad.append(max(base * (1 - t) ** h.get("taper", 0.92) + 1.0 * t + rings * math.sin(t * 24) * (1 - t) ** 0.4, 0.8))
    cone = np.maximum(np.minimum(chain(uu, vv, ww, pts, rad), np.maximum(fit, vv - 16)), -vv)
    crease = np.ones(np.shape(u))
    if rings:
        crease = 0.93 + 0.09 * np.sin(vv / height * 24 + 1.2)
    out.append((cone, FELT, crease * (0.95 + 0.05 * np.sin(5 * np.arctan2(ww, uu) + vv * 0.1))))
    b = h.get("band", 4.2)
    if b:
        out.append((np.maximum(cone - 0.75, np.abs(vv - 1.4 - b / 2) - b / 2), BAND, 1))
    if h.get("buckle"):
        r = np.sqrt((uu / 3.4) ** 2 + ((vv - 1.4 - b / 2) / 3.2) ** 2)
        out.append((np.maximum(np.maximum(cone - 1.6, np.abs(r - 0.82) * 3.2 - 0.75), -ww), METAL, 1))
    if h.get("star"):
        x, y, z = pts[-1]
        out.append((e3(uu, vv, ww, (x, y + 0.6, z), (2.4, 2.4, 2.4)), METAL, 1.1))
    if h.get("feather"):
        q = chain(uu, vv, ww, [(12.5, 3, 2), (16, 12, -2), (17, 21, -8), (14.5, 27, -14)], [1.1, 2.6, 2.2, 0.8])
        out.append((np.maximum(q, np.abs(uu - np.interp(vv, [3, 12, 21, 27], [12.5, 16, 17, 14.5])) - 0.9), EXTRA2, 0.92 + 0.1 * np.sin(vv * 1.6)))
    if h.get("flowers"):
        for i in range(h["flowers"]):
            an = 0.9 - i * 0.42
            q = (15.6 * math.sin(an), 2.6 + (i % 2), 15.0 * math.cos(an))
            out.append((e3(uu, vv, ww, q, (2.3, 2.3, 1.7)), EXTRA if i % 3 == 1 else EXTRA2, 1.05))
            out.append((e3(uu, vv, ww, (q[0] * 1.07, q[1], q[2] * 1.07), (0.95, 0.95, 1.2)), METAL, 1))
    br = h.get("brim", 21.0)
    if br:
        an = np.arctan2(ww, uu)
        q = np.sqrt((uu / br) ** 2 + (ww / (br * 0.95)) ** 2)
        curl = h.get("curl", 1.8) * np.clip(q - 0.55, 0, None) ** 2 * 3 + h.get("wave", 0.6) * np.sin(3 * an + 0.6) * np.clip(q - 0.6, 0, None) * 3
        brim = np.maximum((q - 1) * br, np.abs(vv - 0.5 - curl) - 1.05)
        out.append((brim, FELT, np.where(vv < 0.4 + curl, 0.72, 1.0)))
        out.append((np.maximum(brim - 0.25, (0.93 - q) * br), BAND if h.get("edge", 1) else FELT, 0.95))
    elif h.get("roll", 2.4):                     # a soft cap: its foot rolled up
        rr = np.sqrt(uu ** 2 + (ww * 0.98) ** 2)
        out.append((np.sqrt((rr - base - 0.3) ** 2 + (vv - 1.6) ** 2) - h.get("roll", 2.4), BAND, 0.96 + 0.05 * np.sin(an_(uu, ww) * 20)))
    return out


def an_(a, b):
    return np.arctan2(b, a)


def head(U, V_, W, p):
    h = p["head"]
    face = h.get("face", "adept")
    wide, tall = h.get("wide", 1.0), h.get("long", 1.0)
    # (a young face is wider and shorter below the brow)
    low = np.clip(-(V_ - 2) / 14, 0, 1)
    u = U / (1 + (wide - 1) * (0.3 + 0.7 * low))
    v = np.where(V_ < 2, 2 + (V_ - 2) / tall, V_)
    w = W
    f = H.FACES[face](u, v, w)
    skin = f["skin"]
    if h.get("cheeks"):
        for sx in (-1, 1):
            skin = smin(skin, e3(u, v, w, (sx * 7.0, -4.4, 8.2), (3.6, 3.4, 3.0)) - h["cheeks"], 3.0)
    if h.get("nose"):
        n = h["nose"]
        skin = smin(skin, e3(u, v, w, (0, -3.6 - 0.3 * n, 13.2 + 0.35 * n), (1.3 + 0.55 * n, 1.2 + 0.4 * n, 1.4 + 0.5 * n)), 1.0)
    L = Layers(U.shape)
    L.add(skin, SKIN)
    hair = hair_of(h.get("hair", "short"), U, V_, W)
    beard = beard_of(h.get("beard", ""), U, V_, W, skin)
    paint_face(L, u, v, w, face, h, skin)
    strand = 0.84 + 0.24 * (np.floor(U * 0.9 + 0.3 * V_ + 0.2 * W) % 3) / 2
    bs = 0.84 + 0.2 * (np.floor(U * 0.8 + 0.12 * V_) % 3) / 2
    if h.get("beard") == "stubble":
        L.paint(beard < 0.35, None, 0.8)
    else:
        L.add(beard, BEARD, bs)
    L.add(hair, HAIR, strand)
    if h.get("beads"):
        L.paint((L.slot == HAIR) & (np.abs(np.mod(V_, 7) - 1) < 0.9) & (V_ < -6), METAL)
    grown = L.d.copy()
    for d, slot, sh in hat_of(p["hat"], U, V_, W, np.where(V_ > 3, grown, FAR)):
        L.add(d, slot, sh)
    if h.get("glasses"):
        ex, ey = H.EYE[face]
        g = np.full(U.shape, FAR)
        for sx in (-1, 1):
            r = np.sqrt((u - sx * ex) ** 2 + (v - ey) ** 2)
            g = np.minimum(g, np.sqrt((r - 3.4) ** 2 + (w - 13.4) ** 2) - 0.62)
            g = np.minimum(g, c3(u, v, w, (sx * (ex + 3.4), ey + 0.6, 12.8), (sx * 12.9, ey + 0.4, 1.5), 0.5))
        g = np.minimum(g, c3(u, v, w, (-1.6, ey + 0.8, 13.8), (1.6, ey + 0.8, 13.8), 0.5))
        L.add(g, METAL)
    if h.get("earrings"):
        for sx in (-1, 1):
            L.add(e3(u, v, w, (sx * 13.9, -4.8, 0.2), (0.95, 1.5, 0.95)), METAL)
    return L


def paint_face(L, u, v, w, face, h, skin):
    old, woman = h.get("age", 0) > 1, face in H.WOMEN
    ex, ey = H.EYE[face]
    big = h.get("eyes", 1.0)
    P = L.paint
    P((v > 6) & (w > 7), None, 1.04)
    P((v < -3) & (np.abs(u) > 6.6) & (w < 9) & (w > 0), None, 0.9)
    P((np.abs(np.abs(u) - 7.2) < 2.6) & (np.abs(v + 3.4) < 1.9) & (w > 7), SKIN, 1.0)
    if h.get("blush", 0.0):
        P((((np.abs(u) - 7.4) / 2.9) ** 2 + ((v + 2.9) / 1.9) ** 2 < 1) & (w > 6), BLUSH, 1.0)
    # The mouth: a line that turns up at its corners, the lips along it.
    turn = h.get("smile", 1.0) * (0.13 * u * u - 0.25)
    P((np.abs(u) < 2.7) & (w > 10.0) & (np.abs(v + 9.2 - turn) < (1.25 if woman else 0.95)), LIP, 1.0)
    P((np.abs(v + 9.2 - turn) < 0.42) & (np.abs(u) < 3.1 + 0.5 * h.get("smile", 1.0)) & (w > 9.6), SKIN, 0.55)
    for sx in (-1, 1):
        x = u - sx * ex
        P(((x / 3.6) ** 2 + ((v - ey - 0.3) / 2.6) ** 2 < 1) & (w > 8.5), SKIN, 0.86)
        eye = ((x / (2.3 * big)) ** 2 + ((v - ey) / (1.35 * big ** 1.5)) ** 2 < 1) & (w > 9)
        P(eye, WHITE, 1.0)
        ix = x + 0.25
        P(eye & ((ix / (1.15 * big)) ** 2 + ((v - ey) / (1.25 * big ** 1.4)) ** 2 < 1), IRIS, 1.0)
        P(eye & (ix ** 2 + (v - ey) ** 2 < 0.5 * big * big), DARK, 1.0)
        lid = ey + 1.25 * big ** 1.5
        P((np.abs(v - lid) < 0.48) & (np.abs(x) < 2.5 * big) & (w > 9), SKIN, 0.38 if woman else 0.5)
        P((np.abs(v - ey + 1.75 * big ** 1.3) < 0.45) & (np.abs(x) < 2.2) & (w > 9.5), SKIN, 0.72 if old else 0.9)
        arch = 0.7 * np.clip(1 - ((np.abs(u) - ex) / 3.2) ** 2, 0, 1) if woman else 0.5 * np.clip(1 - ((np.abs(u) - ex) / 3.4) ** 2, 0, 1) - 0.3
        by = ey + 3.5 + 0.9 * (big - 1) * 3 + arch
        P((np.abs(v - by) < h.get("brows", 0.45 if woman else 0.62)) & (np.abs(x - 0.3 * sx) < 3.0) & (w > 9), BROW, 1.0)
        P((np.abs(u - sx * 1.9) < 0.7) & (v < 2.5) & (v > -4.2) & (w > 11), SKIN, 0.86)
        P((np.abs(u - sx * 1.5) < 0.6) & (np.abs(v + 5.0) < 0.45) & (w > 12.0), SKIN, 0.62)
    P((np.abs(u) < 0.9) & (v < 3) & (v > -4) & (w > 12), SKIN, 1.09)
    P((np.abs(u) < 2.2) & (np.abs(v + 11.4) < 0.45) & (w > 10), SKIN, 0.82)
    if h.get("freckles"):
        n = np.mod(np.sin(np.floor(np.abs(u)) * 91.7 + np.floor(v) * 47.3) * 4375.5, 1)
        P((np.abs(np.abs(u) - 6) < 3.2) & (np.abs(v + 1.6) < 1.9) & (w > 8) & (n < 0.32), SKIN, 0.78)
    if old:
        for yy in (8.8, 10.6):
            P((np.abs(v - yy) < 0.35) & (np.abs(u) < 7) & (w > 9), SKIN, 0.78)
        for sx in (-1, 1):
            P((np.abs((u - sx * 3) - sx * 0.5 * (-5 - v)) < 0.45) & (v < -5) & (v > -10.5) & (w > 10.5), SKIN, 0.75)
            P((np.abs(v - ey - 0.8 * (np.abs(u) - ex - 3)) < 0.3) & (np.abs(u) > ex + 2.4) & (np.abs(u) < ex + 4.4) & (w > 7), SKIN, 0.78)


# --- the skin over the voxels ---------------------------------------------------------------------------------------

def skin(D, slot, shade, bones, org, h, k, keep=None, crisp=False):
    """The tiles of the solid D <= 0 on a grid of cells h (k fine voxels across) from org: corners moved onto the shape.
    `crisp`: a tile keeps its own shade (a face's lines); else the shade runs on from corner to corner (folds)."""
    occ = D <= 0
    occ[[0, -1]] = False
    occ[:, [0, -1]] = False
    occ[:, :, [0, -1]] = False
    lab, _ = nd.label(~occ)
    occ = lab != lab[0, 0, 0]                                  # no hollows inside
    soft = nd.gaussian_filter(np.clip(D, -4 * h, 4 * h), 0.8)
    g = np.stack(np.gradient(soft, h), -1)
    # The shade that lies where the shape closes in on itself.
    pos, own, corner = [], [], []
    cells = np.argwhere(occ)
    for ax in range(3):
        u, v = (ax + 1) % 3, (ax + 2) % 3
        for dl in (1, -1):
            nb = cells.copy()
            nb[:, ax] += dl
            c = cells[~occ[tuple(nb.T)]]
            if keep is not None and len(c):
                c = c[keep(org + (c + 0.5) * h)]
            q = np.repeat(c[:, None, :], 4, 1)
            q[:, :, ax] += 1 if dl > 0 else 0
            order = [(0, 0), (1, 0), (1, 1), (0, 1)]
            if dl > 0:
                order = order[::-1]                             # (Godot: front faces wind clockwise)
            for i, (a, b) in enumerate(order):
                q[:, i, u] += a
                q[:, i, v] += b
            corner.append(q)
            own.append(c)
    corner, own = np.concatenate(corner), np.concatenate(own)
    n = len(own)
    flat = corner.reshape(-1, 3)
    # At a lattice corner the shape is the mean of its eight cells.
    def at(F):
        s = 0
        for a in (-1, 0):
            for b in (-1, 0):
                for c in (-1, 0):
                    s = s + F[flat[:, 0] + a, flat[:, 1] + b, flat[:, 2] + c]
        return s / 8
    dv = at(D)
    gv = np.stack([at(g[..., i]) for i in range(3)], -1)
    ln = np.maximum(np.linalg.norm(gv, axis=1, keepdims=True), 1e-6)
    nr = gv / ln
    mv = np.clip(-dv[:, None] / np.maximum(ln, 0.35), -0.7 * h, 0.7 * h) * nr
    P = org + flat * h + mv
    ao = np.zeros(len(P))
    for m, wt in ((2.0, 0.3), (5.0, 0.4), (10.0, 0.3)):
        s = m * h / min(k, 3)
        c = (P + nr * s - org) / h - 0.5
        ao += wt * np.clip(nd.map_coordinates(D, c.T, order=1, mode="nearest") / s, 0, 1)
    fs = slot[tuple(own.T)]
    fd = np.clip(np.round(shade[tuple(own.T)] * 128), 0, 255).astype(np.int64) if crisp else np.full(n, 128)
    even = np.zeros(len(P)) + 128 if crisp else np.clip(at(shade) * 128, 0, 255)
    B = np.stack([np.clip(at(bones[b]), 0, 1) for b in ("arm", "elbow", "head", "skirt")], -1)
    key = np.concatenate([flat, np.repeat(fs.astype(np.int64), 4)[:, None], np.repeat(fd, 4)[:, None]], 1)
    _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
    inv = inv.reshape(-1, 4)
    # (each tile cut along its shorter diagonal: a smoother outline)
    p4 = P.reshape(-1, 4, 3)
    d02 = np.linalg.norm(p4[:, 0] - p4[:, 2], axis=1) <= np.linalg.norm(p4[:, 1] - p4[:, 3], axis=1)
    tri = np.where(d02[:, None], inv[:, [0, 1, 2, 0, 2, 3]], inv[:, [1, 2, 3, 1, 3, 0]])
    lat = flat[first] * k
    lat = np.concatenate([lat, key[first, 3:4]], 1)
    return {"pos": P[first], "nrm": nr[first], "lat": lat, "col": np.stack([key[first, 4], np.round(ao[first] * 255), np.round(even[first])], 1), "bone": np.round(B[first] * 255), "tri": tri}


def grid(lo, hi, h):
    n = np.ceil((np.array(hi) - lo) / h).astype(int) + 2
    org = np.array(lo, float) - h
    ax = [org[i] + (np.arange(n[i]) + 0.5) * h for i in range(3)]
    return org, np.meshgrid(*ax, indexing="ij")


def person(p):
    s, hs = p["tall"], p["head"].get("size", 0.9)
    A = arms_of(p)
    st = p["build"].get("stoop", 0.0)
    lift = p["head"].get("lift", 0.0)
    hc = np.array([0, 1.665 + lift, 0.012 + st * (1.6 - 0.95) ** 2])    # the head's middle, on the grown body
    neck = np.array([0, 1.52, 0.0 + st * (1.5 - 0.95) ** 2])
    has_staff = any(e["kind"] == "staff" for e in p.get("extras", []))
    levels = []
    for k in LODS:
        h = CELL * k / s                                            # (a small person is made of the same voxels, not smaller ones)
        org, G = grid((-0.54, 0.0, -0.42), (0.46, 2.2 if has_staff else 1.62, 0.52), h)
        L, B, arms, free = body(G, p)
        fat = 0.12 * h * (k > 1) * (1 + (k > 2))
        hf = HF * hs / s
        hh = hf * k
        hlo, hhi = np.array((-32, -46, -46.0)), np.array((32, 24 if p["hat"].get("kind") == "none" else 76.0, 34))
        ho, HG = grid(hlo * hf, hhi * hf, hh)
        HL = head(HG[0] / hf, HG[1] / hf, HG[2] / hf, p)
        HL.d = HL.d * hf
        # What of the head is inside the clothes, and of the trunk inside the head, is not drawn.
        def inside(D, o, c):
            return lambda q: nd.map_coordinates(D, ((q - o) / c - 0.5).T, order=1, mode="nearest") > -1.2 * c
        b = skin(L.d - fat, L.slot, L.shade, B, org, h, k, inside(HL.d, ho + hc, hh))
        limbs = []
        for sx in free:
            limbs.append(skin(arms[sx].d - fat, arms[sx].slot, arms[sx].shade, free[sx], org, h, k))
            if sx < 0:
                limbs[-1]["lat"][:, 3] += 64                        # (the other arm's tiles turn about the other shoulder)
        one = np.ones_like(HL.d)
        hbones = {"arm": 0 * one, "elbow": 0 * one, "head": one, "skirt": 0 * one}
        hd_ = skin(HL.d - 0.12 * hh * (k > 1) * (1 + (k > 2)), HL.slot, HL.shade, hbones, ho, hh, k, lambda q: inside(L.d, org, h)(q + hc), True)
        hd_["pos"] = hd_["pos"] + hc
        hd_["lat"][:, 3] += 128                                     # (the head's tiles: their own grid)
        parts = [b] + limbs + [hd_]
        both = {q: np.concatenate([o[q] for o in parts]) for q in ("pos", "nrm", "lat", "col", "bone")}
        first = np.cumsum([0] + [len(o["pos"]) for o in parts])
        both["tri"] = np.concatenate([o["tri"] + first[i] for i, o in enumerate(parts)])
        both["pos"] = both["pos"] * s
        levels.append(both)
    fine = levels[0]
    ex, ey = 0, H.EYE[p["head"].get("face", "adept")][1]
    hp = fine["pos"][fine["lat"][:, 3] >= 128]
    tip = hp[np.argmax(hp[:, 1])]
    meta = {"shoulder": list(A[1][0] * s), "elbow": list(A[1][1] * s), "wrist": list(A[1][2] * s), "neck": list(neck * s),
            "eye": list((hc + np.array([0, ey, 13.0]) * HF * hs / s) * s), "tip": [round(float(q), 4) for q in tip], "tall": s,
            "shoulder2": list(A[-1][0] * s), "elbow2": list(A[-1][1] * s), "wrist2": list(A[-1][2] * s), "arms": len(free),
            "hold": list((A[1][2] + A[-1][2]) * 0.5 * s)}
    for e in p.get("extras", []):
        if e.get("head") == "lantern":                              # (where its flame is: a light of its own there)
            W = A[-1][2]
            f = (W - A[-1][1]) / np.linalg.norm(W - A[-1][1])
            meta["lamp"] = list((W + f * 0.075 + V(-0.035, e["tall"] - 0.14 - W[1], 0.1)) * s)
    return levels, meta


def write(path, levels, meta):
    head_ = dict(meta)
    head_["levels"] = [[len(l["pos"]), int(l["tri"].size)] for l in levels]
    blob = json.dumps(head_, default=float).encode()
    with open(path, "wb") as f:
        f.write(len(blob).to_bytes(4, "little") + blob)
        for l in levels:
            f.write(l["pos"].astype("<f4").tobytes() + np.round(l["nrm"] * 48).astype("<f4").tobytes() + l["lat"].astype(np.uint8).tobytes()
                    + np.concatenate([l["col"], 0 * l["col"][:, :1]], 1).astype(np.uint8).tobytes() + l["bone"].astype(np.uint8).tobytes() + l["tri"].astype("<i4").tobytes())


def merged(a, b):
    out = dict(a)
    for k, v in b.items():
        out[k] = merged(out[k], v) if isinstance(v, dict) and isinstance(out.get(k), dict) else v
    return out


def main(out, ids):
    data = json.load(open(os.path.join(ROOT, "data/academy_people.json")))
    os.makedirs(out, exist_ok=True)
    for id_, p in data["people"].items():
        if ids and id_ not in ids:
            continue
        levels, meta = person(merged(data["base"], p))
        write(os.path.join(out, id_ + ".bin"), levels, meta)
        print(id_, [(len(l["pos"]), l["tri"].size // 3) for l in levels], "tip %.2f m" % meta["tip"][1], flush=True)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2:])
