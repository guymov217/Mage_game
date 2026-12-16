#!/usr/bin/env python3
"""The wizard's body in the fine look (docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים"; CLAUDE.md: never blocky,
never a gladiator). Derived from Wrecksmith's tools/gen_fine_body.py (kept beside this file, unchanged, and
imported): the same fine cells over the same body (data/body.json: the joints, the voxels, the organs and the
bones are the body's), in FineBody's own form, so the game draws, smooths, wounds and burns a wizard exactly as it
does a gladiator. What is new is who is drawn:

- a slender build of his own per identity (data/wizard_identities.json): long and narrow, no muscle drawn at all
  (no pectorals, no belly's blocks, no biceps: the broad forms only, and slimmer), soft boots for feet;
- the robe, as cloth over him in the same fine voxels: fitted over the chest and the back, the shoulders sloped
  by its drape, a rolled collar, a sash at the waist, a skirt that falls loose from the hips and flares to the
  shins (open at the hem, the legs inside it), loose upper sleeves and wide bell sleeves (open at the mouth, the
  hand coming out of it); a trim down the front, round the hem, the cuffs and the collar; a linen shirt at the
  V of the neck. Muted colours (docs/style); the game recolours the robe per wizard (FineBody.variant).

What a wound opens is the NAKED man under the robe, never the robe's air: each voxel's eight half cells (`sub`:
skin, fat, then the voxel's own flesh, organ or bone), the map of the voxels onto him (`k`, `prof`) and the
outline the fight reads (`keep`) are all worked out on the naked wizard. Every skin cell of the robe lies over the
body voxel nearest under it (the outermost of the part's box there): a cut that takes that voxel takes the robe's
cell with it, and the hole shows the cloth's edge, then skin, fat, flesh and bone. Drawing only.

    python3 tools/gen_wizard_body.py data/wizard_body.json

numpy (the art venv)."""
import json, math, os, sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_fine_body as F
from gen_fine_body import ell, cap, smin, smin_v, nrm, part_of, joints_of, JOINT_R, _box3, _shift, _fill, _k_at
from gen_fine_body import CELL, AO_FACES, MARGIN, RES, VF, FV, NA, SHOULDER_SOFT

BODY = "data/body.json"
IDS = "data/wizard_identities.json"
# The robe stands this far off the part's box, past the gladiator's lattice margin (fine cells, x and z only:
# the rows along each part, `k` and `prof`, keep MARGIN so FineBody reads them as it reads every build).
MX = 24
CLOTH = 0.011        # the cloth's thickness over the fitted parts (m)
SKIRT_LAP = 0.03     # how far each half of the skirt reaches past the middle onto the other's side (m)
SKIRT_TRUNK_Y = 0.78  # the skirt's share on the trunk reaches down to here (m), lapping over the legs' share
HEM_LIP = 0.1        # how far up into the skirt it is open at the hem (m): the legs inside it
CUFF_LIP = 0.075     # and into a sleeve's bell at its mouth
LINING = 0.012       # the open lip's cloth thickness

# The palette (FineBody: [r, g, b, kind, of the skin]); a cell's paint is its index + 1. Kinds: 8 cloth (matte,
# the shader's wool), 2 leather. FineBody.variant puts each wizard's own colours in 1..5.
P_SKIN, P_ROBE, P_LINING, P_TRIM, P_SASH, P_SHIRT, P_BOOT, P_SOLE = range(1, 9)


def hexrgb(h):
    h = h.lstrip("#")
    return [int(h[0:2], 16) / 255.0, int(h[2:4], 16) / 255.0, int(h[4:6], 16) / 255.0]


def palette(ident):
    robe = hexrgb(ident["robe_hex"])
    return [
        [1.0, 1.0, 1.0, 0, 1],                                  # his skin
        robe + [8, 0],                                          # the robe
        [c * 0.55 for c in robe] + [8, 0],                      # its lining (inside the hem and the sleeves)
        hexrgb(ident["trim_hex"]) + [8, 0],                     # the trim
        hexrgb(ident["sash_hex"]) + [8, 0],                     # the sash
        hexrgb(ident["shirt_hex"]) + [8, 0],                    # the linen at the neck
        hexrgb(ident["boot_hex"]) + [2, 0],                     # soft boots
        [c * 0.6 for c in hexrgb(ident["boot_hex"])] + [2, 0],  # their soles
    ]


def torus_y(P, c, rx, rz, r):
    """A ring round the vertical through `c` (radii rx, rz), its tube `r` thick."""
    X, Y, Z = P
    q = np.sqrt(((X - c[0]) / rx) ** 2 + ((Z - c[2]) / rz) ** 2)
    rho = (q - 1.0) * min(rx, rz)
    return np.sqrt(rho * rho + (Y - c[1]) ** 2) - r


class Wizard(F.Man):
    """The wizard: his naked body (shapes) and, when `robed`, the robe over it (field)."""

    def __init__(self, parts, ident, robed):
        B = dict(ident["build"])
        for k in ("chest", "waist", "hips", "upper", "fore", "thigh", "calf"):
            B[k] = tuple(B[k])
        B["trap"] = 0.024
        B["delt"] = B["shoulder"]
        self.R = ident["robe"]
        self.robed = robed
        # (No "kind": he is treated as a fighter is, his arms apart from his trunk outside the shoulder's round, his
        # skin evened; and Man does not thicken his limbs with muscle: _no_limb_k.)
        F.Man.__init__(self, parts, B, plain=True)
        self.B = B
        self.made_of = (parts, ident)

    # --- the naked wizard: broad forms only, slender, nothing of a gladiator's muscle -----------------------------
    def shapes(self, P):
        B = self.B
        cw, cd = B["chest"]
        ww, wd = B["waist"]
        hw, hd = B["hips"]
        out = []

        def add(part, name, d, kind="muscle"):
            out.append((part, name, d, kind))

        zb = -0.008 - cd * 0.8
        add("torso", "ribs", np.maximum(ell(P, (0, 1.3, -0.008), (cw, 0.19, cd)), zb - P[2]))
        add("torso", "waist", ell(P, (0, 1.06, -0.004 + 0.014 * B["belly"]), (ww, 0.17, wd)))
        add("torso", "pelvis", ell(P, (0, 0.935, -0.01), (hw, 0.09, hd)))
        fr = 0.05
        for sx in (-1, 1):
            fx = sx * (min(ww + 0.03, 0.16) - fr)
            add("torso", "flank", cap(P, (fx, 0.95, -0.006), (fx, 1.2, -0.006), fr + 0.01, fr))
            # The shoulder: a narrow slope from the neck out to the arm's socket, no trapezius standing up, no deltoid.
            add("torso", "shoulder", cap(P, (sx * 0.05, 1.5, -0.02), (sx * 0.27, 1.45, -0.01), 0.04, B["shoulder"]))
            add("torso", "cuff", cap(P, (sx * 0.11, 1.44, -0.012), (sx * 0.26, 1.44, -0.006), 0.05, 0.048))
        add("torso", "neck", cap(P, (0, 1.44, -0.016), (0, 1.62, 0.0), B["neck"], B["neck"] * 0.92))
        for sx, side in ((-1, "R"), (1, "L")):
            S, E, W = self.S[sx], self.E[sx], self.W[sx]
            u = nrm(E - S)
            f = nrm(W - E)
            ua, ub = B["upper"]
            fa, fb = B["fore"]
            up, fo = "upperArm" + side, "forearm" + side
            add(up, "delt", ell(P, S + u * 0.04 + np.array([sx * 0.004, -0.01, 0]), (B["delt"], 0.06, B["delt"])))
            add(up, "upper", cap(P, S, E, ua, ub))
            add(fo, "fore", cap(P, E, W, fa, fb))
            add(fo, "elbow", ell(P, E + np.array([0, 0.0, -fa * 0.5]), (0.024, 0.028, fa * 0.5)), "skin")
            # A long hand closed round the wand (a scholar's, not a fist of knuckles).
            fc = W + f * 0.05 + np.array([0, 0, 0.006])
            add(fo, "fist", ell(P, fc, (0.036, 0.052, 0.043)), "skin")
            add(fo, "thumb", cap(P, fc + np.array([-sx * 0.02, 0.018, 0.024]), fc + np.array([-sx * 0.004, -0.004, 0.038]), 0.011, 0.009), "skin")
        for sx, side in ((-1, "R"), (1, "L")):
            Hj, K, A = self.Hj[sx], self.K[sx], self.A[sx]
            ta, tb = B["thigh"]
            ca, cb = B["calf"]
            th, sh = "thigh" + side, "shin" + side
            add(th, "thigh", cap(P, Hj + np.array([sx * 0.02, F.HIP_UP, 0]), K, ta, tb * 0.9))
            add(sh, "shin", cap(P, K, A + np.array([0, 0.02, 0]), ca, cb))
            add(sh, "knee", ell(P, K + np.array([0, 0.01, ca * 0.5]), (0.03, 0.036, ca * 0.5)), "skin")
            # A soft boot: one rounded shape from the heel to a narrow toe, the shaft up the ankle (no toes, no straps).
            add(sh, "boot", ell(P, (sx * 0.112, 0.034, 0.038), (0.044, 0.036, 0.112)), "skin")
            add(sh, "heel", ell(P, (sx * 0.11, 0.04, -0.045), (0.036, 0.042, 0.036)), "skin")
            add(sh, "shaft", cap(P, (sx * 0.11, 0.04, -0.01), (sx * 0.11, 0.17, -0.01), 0.042, 0.038), "skin")
        return out

    # --- the robe ----------------------------------------------------------------------------------------------
    def robe_parts(self, P, body, arm):
        """The robe over his body (`body`: his trunk and legs, `arm`: each arm, as Man.field has them), as the
        fields of the robed trunk and legs and the robed arms, and the robe's own parts' fields for its colours."""
        X, Y, Z = P
        B, R = self.B, self.R
        hw, hd = B["hips"]
        neck_y = 1.475
        # Fitted cloth: the body a cloth's thickness fuller, but at the neck, the hands and the boots.
        bare = np.maximum(np.clip((Y - neck_y) / 0.012, 0.0, 1.0), np.clip((self.R["hem_y"] - Y) / 0.012, 0.0, 1.0))
        rb = body - CLOTH * (1.0 - bare)
        # The drape over the shoulders (sloped, the robe's own breadth, not a fighter's), and the chest's cloth.
        for sx in (-1, 1):
            rb = smin(rb, cap(P, (sx * 0.03, 1.53, -0.02), (sx * 0.3, 1.44, -0.008), R["drape"], R["drape"] * 0.78), 0.05)
        rb = smin(rb, ell(P, (0, 1.27, -0.006), (B["chest"][0] + 0.03, 0.2, B["chest"][1] + 0.022)), 0.04)
        # The skirt: from the waist, round the hips, flaring to the hem; folds down it, deeper toward the hem.
        hy = R["hem_y"]
        top = R["waist_y"]
        t = np.clip((top - Y) / (top - hy), 0.0, 1.0)
        ang = np.arctan2(Z, X)
        fold = 1.0 + R["fold_depth"] * t * np.sin(R["folds"] * ang + 0.7) + 0.4 * R["fold_depth"] * t * np.sin(2 * R["folds"] * ang + 2.1)
        # (A-line from the waist: falling clear of the seat and the thighs, not clinging to them.)
        rx = (hw + 0.045 + (R["hem"][0] - hw - 0.045) * t ** 0.85) * fold
        rz = (hd + 0.065 + (R["hem"][1] - hd - 0.065) * t ** 0.85) * fold
        zc = -0.024 + 0.022 * t
        q = np.sqrt((X / rx) ** 2 + ((Z - zc) / rz) ** 2)
        skirt = (q - 1.0) * np.minimum(rx, rz)
        skirt = np.maximum(skirt, np.maximum(hy - Y, Y - (top + 0.08)))
        # Open at the hem: a lip of cloth, and the legs inside it.
        inner = skirt + LINING
        skirt = np.where(Y < hy + HEM_LIP, np.maximum(skirt, -inner), skirt)
        legs = body + np.where(Y > hy + HEM_LIP + 0.02, 1.0, 0.0)   # (inside the lip: the legs as they are)
        rb = np.minimum(smin(rb, np.where(Y < hy + HEM_LIP, 1.0, skirt), 0.03), np.minimum(np.where(Y < hy + HEM_LIP, skirt, 1.0), legs))
        # The rolled collar, higher behind the neck; the sash round the waist.
        coll = torus_y(P, (0, neck_y + 0.004 + 0.018 * np.clip(-Z / 0.06, 0.0, 1.0), -0.012), B["neck"] + 0.026, B["neck"] + 0.02, R["collar"])
        rb = np.minimum(rb, coll)
        sash_y = top + 0.0
        sash = ell(P, (0, sash_y, -0.004 + 0.014 * B["belly"]), (B["waist"][0] + 0.03, 0.03, B["waist"][1] + 0.03))
        knot = cap(P, (0.05, sash_y - 0.01, B["waist"][1] + 0.02), (0.07, sash_y - 0.17, B["waist"][1] + 0.04), 0.016, 0.012)
        rb = smin(rb, np.minimum(sash, knot), 0.01)
        # The sleeves: loose over the upper arm, a bell over the forearm open at its mouth (the hand out of it).
        ra = {}
        bell = {}
        for sx in (-1, 1):
            S, E, W = self.S[sx], self.E[sx], self.W[sx]
            f = nrm(W - E)
            up = cap(P, S + nrm(E - S) * 0.09, E, R["upper_sleeve"] * 0.72, R["upper_sleeve"])
            mouth = W - f * 0.004
            b = cap(P, E, mouth, R["upper_sleeve"], R["sleeve"])
            # (cut square across at the mouth: the cap's round end would close it)
            along = (X - mouth[0]) * f[0] + (Y - mouth[1]) * f[1] + (Z - mouth[2]) * f[2]
            b = np.maximum(b, along)
            lip = along > -CUFF_LIP
            b = np.where(lip, np.maximum(b, -(b + LINING)), b)
            hand = arm[sx] + np.where(along < -CUFF_LIP - 0.02, 1.0, 0.0)
            a = arm[sx] - CLOTH
            a = smin(a, up, 0.03)
            a = np.minimum(np.minimum(smin(a, np.where(lip, 1.0, b), 0.03), np.where(lip, b, 1.0)), hand)
            # (the hand beyond the mouth is his own skin, not the cloth's thickness on it)
            ra[sx] = np.where(along > 0.0, arm[sx], a)
            bell[sx] = (b, along)
        return rb, ra, {"skirt": skirt, "inner": inner, "t": t, "ang": ang, "coll": coll, "sash": sash, "knot": knot, "bell": bell}

    def field(self, P):
        sh = self.shapes(P)
        D = np.stack([d for _, _, d, _ in sh], 0)
        kb = 0.04
        body = None
        arm = {-1: None, 1: None}
        for k, (part, _, _, _) in enumerate(sh):
            sx = -1 if part in ("upperArmR", "forearmR") else (1 if part in ("upperArmL", "forearmL") else 0)
            if sx:
                arm[sx] = D[k] if arm[sx] is None else smin(arm[sx], D[k], kb)
            else:
                body = D[k] if body is None else smin(body, D[k], kb)
        self.robe = None
        if self.robed:
            body, arm, self.robe = self.robe_parts(P, body, arm)
        d = body
        for sx in (-1, 1):
            c = self.S[sx]
            r = np.sqrt((P[0] - c[0]) ** 2 + (P[1] - c[1]) ** 2 + (P[2] - c[2]) ** 2)
            d = smin_v(d, arm[sx], kb * np.clip((JOINT_R["shoulder"] - r) / SHOULDER_SOFT, 0.0, 1.0))
        self.own = (np.maximum(body, -P[1]), {sx: np.maximum(arm[sx], -P[1]) for sx in (-1, 1)})
        d = np.maximum(d, -P[1])
        self.wool = None
        order = np.argsort(D, axis=0)
        first = order[0]
        gap = np.take_along_axis(D, order[1:2], 0)[0] - np.take_along_axis(D, order[0:1], 0)[0]
        d1 = np.take_along_axis(D, order[0:1], 0)[0]
        return d, first, gap, d1, sh


def _no_limb_k():
    """Man.__init__ thickens a fighter's limbs with muscle (LIMB_K): a wizard's are left as his build has them."""
    F.LIMB_K = {k: 1.0 for k in F.LIMB_K}


def _lattice(pdef, mx):
    g = np.array(pdef["grid"])
    pos = np.array(pdef["pos"], float)
    m = np.array([mx, MARGIN, mx])
    lo = -g * VF * 0.5 - m * FV
    n = g * RES + 2 * m
    IX, IY, IZ = np.meshgrid(*[np.arange(n[a]) for a in range(3)], indexing="ij")
    X = pos[0] + lo[0] + (IX + 0.5) * FV
    Y = pos[1] + lo[1] + (IY + 0.5) * FV
    Z = pos[2] + lo[2] + (IZ + 0.5) * FV
    return g, pos, m, lo, n, (IX, IY, IZ), (X, Y, Z)


def _naked_map(naked, name, pdef):
    """What the fight and the wounds read, all off the naked wizard on the gladiator's own lattice: the outline by
    row and way round (`prof`), the box's map onto him (`k`), and for the trunk and the arms the outline kept for
    the fight (`keep`, his naked broad forms: the robe drawn fuller does not change the fight)."""
    g, pos, m, lo, n, (IX, IY, IZ), P = _lattice(pdef, MARGIN)
    d, first, gap, d1, sh, mine = F._own_cells(naked, name, P)
    occ = (d < 0.0) & mine
    lx = lo[0] + (IX + 0.5) * FV
    lz = lo[2] + (IZ + 0.5) * FV
    rows = int(n[1])
    ang = (np.floor((np.arctan2(lz, lx) + math.pi) / (2 * math.pi) * NA).astype(int)) % NA
    rad = np.sqrt(lx * lx + lz * lz)
    prof = np.zeros((rows, NA))
    np.maximum.at(prof, (IY[occ], ang[occ]), rad[occ] + FV * 0.5)
    prof = _fill(prof)
    th = (np.arange(NA) + 0.5) / NA * 2 * math.pi - math.pi
    hx, hz = g[0] * VF * 0.5, g[2] * VF * 0.5
    rbox = np.minimum(hx / np.maximum(np.abs(np.cos(th)), 1e-6), hz / np.maximum(np.abs(np.sin(th)), 1e-6))
    K = np.clip(prof / rbox[None, :], 0.25, 3.0)
    keep = None
    if name == "torso" or "rm" in name:
        keep = (prof, int(IY[occ].min()) - MARGIN, int(IY[occ].max()) - MARGIN)
    return prof, K, keep


def _sub(naked, name, pdef, K):
    """Each voxel's eight half cells where they map to on the naked wizard (FineBody `sub`): 1 skin, 2 fat, 3 the
    voxel's own flesh, organ or bone, 0 not his."""
    g = np.array(pdef["grid"])
    pos = np.array(pdef["pos"], float)
    half = g * VF * 0.5
    ylo = -g[1] * VF * 0.5 - MARGIN * FV
    SI, SJ, SK = np.meshgrid(*[np.arange(g[a] * RES) for a in range(3)], indexing="ij")
    px = -half[0] + (SI + 0.5) * FV
    py = -half[1] + (SJ + 0.5) * FV
    pz = -half[2] + (SK + 0.5) * FV
    k2 = _k_at(K, ylo, px, py, pz)
    MP = (pos[0] + px * k2, pos[1] + py, pos[2] + pz * k2)
    d2, _, _, _, _ = naked.field(MP)
    nm2, who2 = part_of(naked, MP)
    mine2 = who2 == nm2.index(name)
    for piv, a, b, jr in joints_of(naked):
        if name in (a, b):
            r = np.sqrt((MP[0] - piv[0]) ** 2 + (MP[1] - piv[1]) ** 2 + (MP[2] - piv[2]) ** 2)
            mine2 |= r < jr
    depth = -d2
    code = np.where((d2 < 0) & mine2, np.where(depth < FV, 1, np.where(depth < 2.2 * FV, 2, 3)), np.where(d2 < 0, 3, 0))
    sub = np.zeros(tuple(g), np.int64)
    for a in range(RES):
        for b in range(RES):
            for c in range(RES):
                s = a + RES * b + RES * RES * c
                sub |= code[a::RES, b::RES, c::RES].astype(np.int64) << (2 * s)
    return sub


SHADE_TONES = np.array([112, 140, 168, 200, 218, 232])


def part_cells(naked, robed, name, pdef):
    """The part's skin cells (the robed wizard's outside), each over the body voxel under it, its shade, its
    corners' shading and its paint; and `sub`, `k`, `prof`, `keep` off the naked wizard (above)."""
    prof, K, keep = _naked_map(naked, name, pdef)
    g, pos, m, lo, n, (IX, IY, IZ), P = _lattice(pdef, MX)
    X, Y, Z = P
    d, first, gap, d1, sh, mine = F._own_cells(robed, name, P)
    rob = robed.robe
    inside = d < 0.0
    if name.startswith("thigh") or name.startswith("shin"):
        # The skirt's two halves (each on its own leg) lap over each other down the middle, so no gap opens
        # between them when he stands with his legs apart.
        mine = mine | ((np.abs(X) < SKIRT_LAP) & (Y < robed.R["waist_y"] - 0.2) & (rob["skirt"] < 0.0) & (rob["skirt"] > -2.0 * FV))
    if name == "torso":
        # And the skirt's top hangs from his trunk down a little past his hips (SKIRT_TRUNK_Y), over
        # the top of the legs' share of it: a thigh swung forward does not open a notch in the robe at the hip.
        mine = mine | ((Y < robed.R["waist_y"] - 0.1) & (Y > SKIRT_TRUNK_Y) & (rob["skirt"] < 0.0) & (rob["skirt"] > -2.0 * FV))
    occ = inside & mine
    out_n = np.zeros_like(inside)
    for ax in range(3):
        for dl in (-1, 1):
            dd = [0, 0, 0]
            dd[ax] = dl
            out_n |= ~_shift(occ, (-dd[0], -dd[1], -dd[2]))
    skin = occ & out_n
    # The naked wizard at each cell: on his skin (bare: the hands, the face's neck, the boots) or out on the robe.
    dn, _, _, _, _ = naked.field(P)
    on_body = dn > -FV * 0.2
    on_body &= dn < FV * 1.2
    # --- paint ---
    paint = np.full(X.shape, P_ROBE, np.int64)
    W = {sx: naked.W[sx] for sx in (-1, 1)}
    E = {sx: naked.E[sx] for sx in (-1, 1)}
    if name.startswith("forearm"):
        sx = -1 if name.endswith("R") else 1
        b, along = rob["bell"][sx]
        hand = along > -0.002
        paint[hand] = P_SKIN
        # The lining inside the open mouth (the bell's inner face), the cuff's trim round its rim.
        inner = (along > -CUFF_LIP) & (b > -LINING * 0.6) & ~hand & (np.abs(b + LINING) < FV * 1.2)
        paint[inner] = P_LINING
        paint[(along > -0.03) & (along <= 0.0) & ~inner & ~hand] = P_TRIM
    if name == "torso" or name.startswith("upperArm"):
        neck = (Y > 1.475 + FV) & (np.sqrt(X * X + (Z + 0.01) ** 2) < naked.B["neck"] + 0.012)
        paint[neck] = P_SKIN
        # The linen shirt at the V of the neck, the trim down the front from the collar, the collar, the sash.
        vee = (Z > 0.02) & (Y > 1.36 + 2.2 * np.abs(X)) & (Y <= 1.475 + FV) & ~neck
        paint[vee] = P_SHIRT
        paint[(rob["coll"] < FV * 0.8) & ~neck & (Z > -0.03)] = P_TRIM   # (behind his neck the collar is the robe's own cloth)
        front = (Z > 0.02) & (np.abs(X) < FV * 1.6) & (Y < 1.36 + 2.2 * np.abs(X)) & (Y < 1.36)
        paint[front & ~vee] = P_TRIM
        paint[(np.minimum(rob["sash"], rob["knot"]) < FV * 0.8) & (Y < 1.2)] = P_SASH
    if name.startswith("thigh") or name.startswith("shin") or name == "torso":
        hy = robed.R["hem_y"]
        skirt_on = rob["skirt"] < FV * 0.9
        paint[skirt_on & (Y < hy + 0.035) & (Y > hy - FV)] = P_TRIM
        paint[skirt_on & (Z > 0.0) & (np.abs(X) < FV * 1.6) & (Y < 1.0)] = P_TRIM
        lin = (Y < hy + HEM_LIP) & (np.abs(rob["inner"]) < FV * 1.2) & (Y > hy + FV * 0.5)
        paint[lin & ~(Y < hy + 0.035)] = P_LINING
        paint[(np.minimum(rob["sash"], rob["knot"]) < FV * 0.8) & (Y < 1.2) & (Y > 0.8)] = P_SASH
    if name.startswith("shin"):
        boot = (Y < 0.175) & (rob["skirt"] > FV)
        paint[boot] = P_BOOT
        paint[boot & (Y < FV * 1.5)] = P_SOLE
    # --- shade: the folds lit and shaded down the skirt and the sleeves, a stitch line in the trim ---
    shade = np.full(X.shape, 200, np.int32)
    if True:
        R = robed.R
        fl = np.sin(R["folds"] * rob["ang"] + 0.7 + math.pi * 0.5)
        ft = rob["t"]
        sk = (rob["skirt"] < FV * 0.9) & (paint == P_ROBE)
        v = 200 + 26 * fl * np.clip(ft * 1.6, 0.0, 1.0)
        shade[sk] = v[sk].astype(np.int32)
        shade[paint == P_LINING] = 168
        trim = paint == P_TRIM
        stitch = ((np.floor(X / FV) + np.floor(Y / FV) + np.floor(Z / FV)) % 4 == 0)
        shade[trim & stitch] = 218
        # Under the sash and the collar, a shade.
        shade[(paint == P_ROBE) & (np.abs(Y - (R["waist_y"] - 0.035)) < FV * 0.8)] = 168
    q = SHADE_TONES[np.argmin(np.abs(shade[..., None] - SHADE_TONES[None, None, None, :]), axis=-1)]
    shade = np.where(paint == P_SKIN, 200, q).astype(np.int32)
    # Corner shading against the whole of him.
    ao = np.zeros(X.shape, np.int64)
    at = lambda dd: _shift(inside, (-dd[0], -dd[1], -dd[2]))
    for fi, (fn, ua, va) in enumerate(AO_FACES):
        open_face = ~at(fn)
        for c in range(4):
            du = [0, 0, 0]
            du[ua] = 1 if c & 1 else -1
            dv = [0, 0, 0]
            dv[va] = 1 if c & 2 else -1
            a1 = at((fn[0] + du[0], fn[1] + du[1], fn[2] + du[2]))
            b1 = at((fn[0] + dv[0], fn[1] + dv[1], fn[2] + dv[2]))
            c1 = at((fn[0] + du[0] + dv[0], fn[1] + du[1] + dv[1], fn[2] + du[2] + dv[2]))
            ao |= np.where(skin & open_face & (a1 | b1 | c1), 1 << (fi * 4 + c), 0)
    # The voxel each cell lies over: where its place maps back to on the box by the naked map (the robe's cells,
    # out past his skin, onto the outermost voxel under them).
    lx = lo[0] + (IX + 0.5) * FV
    lz = lo[2] + (IZ + 0.5) * FV
    ylo = -g[1] * VF * 0.5 - MARGIN * FV
    sx_, sy_, sz_ = lx[skin], lo[1] + (IY[skin] + 0.5) * FV, lz[skin]
    kk = _k_at(K, ylo, sx_, sy_, sz_)
    half = g * VF * 0.5
    cx = np.clip(np.floor((sx_ / kk + half[0]) / VF).astype(int), 0, g[0] - 1)
    cy = np.clip(np.floor((sy_ + half[1]) / VF).astype(int), 0, g[1] - 1)
    cz = np.clip(np.floor((sz_ / kk + half[2]) / VF).astype(int), 0, g[2] - 1)
    # (Only onto a voxel the part has: a box corner with none, the nearest that is.)
    there = np.zeros(tuple(g), bool)
    for v in pdef["voxels"]:
        there[int(v[0]), int(v[1]), int(v[2])] = True
    if not there.all():
        have = np.argwhere(there)
        miss = ~there[cx, cy, cz]
        if miss.any():
            q3 = np.stack([cx[miss], cy[miss], cz[miss]], 1)
            dd = ((q3[:, None, :] - have[None, :, :]) ** 2).sum(-1)
            nn = have[np.argmin(dd, 1)]
            cx[miss], cy[miss], cz[miss] = nn[:, 0], nn[:, 1], nn[:, 2]
    idx = np.argwhere(skin)
    cells = np.stack([idx[:, 0] - m[0], idx[:, 1] - m[1], idx[:, 2] - m[2], cx, cy, cz, shade[skin], ao[skin], paint[skin]], 1).astype(np.int64)
    sub = _sub(naked, name, pdef, K)
    out = {"lo": [int(m[0]), int(m[1]), int(m[2])], "cells": [int(v) for v in cells.reshape(-1)], "sub": [int(v) for v in sub.reshape(-1)],
           "prof": [[round(float(v), 4) for v in row] for row in prof], "k": [[round(float(v), 4) for v in row] for row in K]}
    if keep is not None:
        out["keep"] = [[round(float(v), 4) for v in row] for row in keep[0]]
        out["keep_rows"] = [keep[1], keep[2]]
    return out, paint[skin]


def main(out):
    _no_limb_k()
    parts = json.load(open(BODY))["parts"]
    ids = json.load(open(IDS))
    data = {"res": RES, "margin": MARGIN, "na": NA, "builds": {}}
    for wid in ids["order"]:
        ident = ids["identities"][wid]
        naked = Wizard(parts, ident, False)
        robed = Wizard(parts, ident, True)
        bd = {"head": ident["build"]["head"], "wizard": True, "palette": palette(ident), "parts": {}}
        counts = {}
        for p in parts:
            if p["name"] == "head":
                continue
            pc, pt = part_cells(naked, robed, p["name"], p)
            bd["parts"][p["name"]] = pc
            counts[p["name"]] = (len(pc["cells"]) // CELL, int((pt == P_ROBE).sum()))
        data["builds"][wid] = bd
        print(wid, counts, flush=True)
    with open(out, "w") as fh:
        json.dump(data, fh, separators=(",", ":"))
    print("->", out)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "data/wizard_body.json")
