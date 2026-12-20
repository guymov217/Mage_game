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
CUFF_LIP = 0.11      # and into a sleeve's bell at its mouth
SLEEVE_FLARE = 1.15  # how the bell widens from the elbow to the mouth (radius ~ along^this: nearly a cone)
# A wide sleeve's cloth further than this off his colliders is loose cloth, not shelled (FineBody._shell_map
# "shell_max"): shelled, the bell's boxes swung with the forearm into his own hips and his arms hung limp (the
# stance probe: at 0.04 the trunk leant back 30 degrees and the wand arm dropped; at 0.03 he stands as before).
SLEEVE_SHELL_MAX = 0.03
# And the skirt over his legs is all loose cloth (none of it shelled): cut for the stance, the two legs' shares lap
# over each other down the middle, and their shells, each inside the other leg's box, pushed his legs into a step
# (one thigh at 9, the other at 24 degrees, where he stands at 17.5). A blow through the skirt strikes the leg in it.
LEG_SHELL_MAX = 0.0
KNEE_LAP = 0.03      # the thigh's and the shin's shares of the skirt reach this far past the knee onto each other (m)
LINING = 0.036       # the open lip's cloth thickness (three fine cells: thinner, the fine look's evening of his skin (_box3) wipes it out)

# The palette (FineBody: [r, g, b, kind, of the skin]); a cell's paint is its index + 1. Kinds: 8 cloth (matte,
# the shader's wool), 2 leather. FineBody.variant puts each wizard's own colours in 1..5.
P_SKIN, P_ROBE, P_LINING, P_TRIM, P_SASH, P_SHIRT, P_BOOT, P_SOLE, P_INSIDE = range(1, 10)
INSIDE_K = 0.42      # the inside of a sleeve, in its shadow: the robe this much as bright (WizardLook.INSIDE_K)
# How deep the skin and then the fat under it go (fine cells, on the naked wizard): the voxel's own flesh, organ or bone
# from there in (`sub`). The gladiator's were 1 and 2.2: on a wizard's slender limbs (a forearm about 2.8 cm across its
# radius) that was skin and fat all through - a cut forearm, shin or thigh opened onto a cream cap of fat round a block
# of bone, no red flesh (the sever critic: cut faces read as flat cream caps). Thin skin and fat now, as a man's: the
# flesh and the bones inside them (CLAUDE.md: never hollow; a cut opens onto flesh, bone and blood).
SKIN_DEPTH = 0.35
FAT_DEPTH = 0.75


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
        [c * INSIDE_K for c in robe] + [8, 0],                  # the inside of a sleeve (in its own shadow)
    ]


def torus_y(P, c, rx, rz, r):
    """A ring round the vertical through `c` (radii rx, rz), its tube `r` thick."""
    X, Y, Z = P
    q = np.sqrt(((X - c[0]) / rx) ** 2 + ((Z - c[2]) / rz) ** 2)
    rho = (q - 1.0) * min(rx, rz)
    return np.sqrt(rho * rho + (Y - c[1]) ** 2) - r


class Wizard(F.Man):
    """The wizard: his naked body (shapes) and, when `robed`, the robe over it (field)."""

    def __init__(self, parts, ident, robed, stance=None):
        B = dict(ident["build"])
        for k in ("chest", "waist", "hips", "upper", "fore", "thigh", "calf"):
            B[k] = tuple(B[k])
        B["trap"] = 0.024
        B["delt"] = B["shoulder"]
        self.R = ident["robe"]
        self.robed = robed
        # The stance his skirt is cut for (data/wizard_identities.json "tailored_stance"), and the part whose
        # lattice is being drawn (part_cells): a leg's lattice point is taken to where it stands in that pose to
        # read the skirt there, so the skirt hangs straight from his waist as he stands.
        self.stance = stance or {"thigh_deg": 0.0, "shin_deg": 0.0}
        self.pose = None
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
            # A hand with fingers, never a fist (CLAUDE.md, the lead's review: no fists at rest, no mittens): the
            # right one holds the wand in its fingers as a conductor holds a baton, the left one hangs open.
            for nm, d in self.hand_parts(P, sx):
                add(fo, nm, d, "skin")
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

    # --- the hands: a palm, four fingers and a thumb -----------------------------------------------------------
    # The hand hangs from the wrist along the forearm (f, down at rest), its palm toward his body (n), the thumb
    # forward. The wand (the right hand's) runs on along the forearm's line through the hand point (Fighter
    # HAND_POINT, 2 cm past the wrist), against the palm: the fingers wrap lightly round it and the thumb presses
    # it from the front, a baton held in the fingers. The left hand is open, the fingers relaxed and a little apart.
    FINGERS = ((0.024, 0.95), (0.008, 1.0), (-0.008, 0.95), (-0.023, 0.78))   # (forward of the palm's middle, length k)

    def hand_bits(self, sx, k=1.0):
        """The hand's bones as capsules: [(name, a, b, ra, rb)] in the body's frame at rest, their widths x k."""
        W, E = self.W[sx], self.E[sx]
        d = nrm(W - E)
        n = np.array([-sx * 1.0, 0.0, 0.0])          # toward his body: the palm's side
        fw = np.array([0.0, 0.0, 1.0])
        hold = sx < 0
        pc = W + d * 0.043 - n * 0.012
        knuck = pc + d * 0.036
        out = [("palm", pc - d * 0.03, pc + d * 0.03, 0.013 * k, 0.013 * k)]
        out.append(("palm", pc - d * 0.03 + fw * 0.02, pc + d * 0.032 + fw * 0.024, 0.013 * k, 0.012 * k))
        out.append(("palm", pc - d * 0.03 - fw * 0.018, pc + d * 0.03 - fw * 0.02, 0.013 * k, 0.012 * k))
        a1, a2 = (math.radians(38.0), math.radians(95.0)) if hold else (math.radians(12.0), math.radians(30.0))
        fan = 1.0 if hold else 1.7
        for i, (zf, kl) in enumerate(self.FINGERS):
            base = knuck + fw * zf
            l1, l2 = 0.04 * kl, 0.03 * kl
            dir1 = d * math.cos(a1) + n * math.sin(a1)
            mid = base + dir1 * l1 + fw * zf * (fan - 1.0) * 0.6
            dir2 = d * math.cos(a2) + n * math.sin(a2)
            tip = mid + dir2 * l2 + fw * zf * (fan - 1.0) * 0.5
            # (Slim enough that a groove of shade stays between two fingers side by side: drawn as thick as a real
            # finger's 8 mm they ran together into a mitten.)
            out.append(("finger%d" % i, base, mid, 0.0068 * k, 0.0062 * k))
            out.append(("finger%d" % i, mid, tip, 0.0062 * k, 0.0054 * k))
        tb = pc - d * 0.022 + fw * 0.03 + n * 0.002
        if hold:
            tt = W + d * 0.06 + fw * 0.012 + n * 0.012     # pressed on the wand's front
        else:
            tt = pc + d * 0.03 + fw * 0.05 + n * 0.016
        tm = (tb + tt) * 0.5 + fw * 0.008
        out.append(("thumb", tb, tm, 0.011 * k, 0.0095 * k))
        out.append(("thumb", tm, tt, 0.0095 * k, 0.008 * k))
        return out

    # The fine cells hold the hand a little slimmer than it is drawn: at a fine cell (1.4 cm) the fingers run
    # together, so the game draws the hand itself smooth over them (scripts/ordan/wizard_look.gd WizardLook.hands,
    # from the build's "hands": these capsules, in the forearm's frame), the cells under it its flesh and bone.
    HAND_CELLS_K = 0.6

    def hands_drawn(self):
        """{side: [[ax, ay, az, bx, by, bz, ra, rb], ...]}: the hand's capsules in its forearm's frame, for the game."""
        out = {}
        for sx, side in ((-1, "R"), (1, "L")):
            fa = np.array(self.parts["forearm" + side]["pos"], float)
            out[side] = [[round(float(v), 5) for v in list(a - fa) + list(b - fa) + [ra, rb]] for nm, a, b, ra, rb in self.hand_bits(sx)]
        return out

    def hand_parts(self, P, sx):
        """The hand's shapes: the palm, and each finger and the thumb apart (kept apart: the grooves between them)."""
        by = {}
        for nm, a, b, ra, rb in self.hand_bits(sx, self.HAND_CELLS_K):
            dd = cap(P, a, b, ra, rb)
            by[nm] = dd if nm not in by else smin(by[nm], dd, 0.004)
        palm = by.pop("palm")
        return [("palm", palm)] + [(k, smin(v, palm, 0.006)) for k, v in by.items()]

    def finger_grooves(self, P, sx):
        """Where two fingers (or a finger and the thumb) meet: a dark line between them."""
        ds = [cap(P, a, b, ra, rb) for nm, a, b, ra, rb in self.hand_bits(sx, self.HAND_CELLS_K) if nm != "palm"]
        names = [nm for nm, a, b, ra, rb in self.hand_bits(sx, self.HAND_CELLS_K) if nm != "palm"]
        per = {}
        for nm, dd in zip(names, ds):
            per[nm] = dd if nm not in per else np.minimum(per[nm], dd)
        vals = np.stack(list(per.values()))
        srt = np.sort(vals, axis=0)
        return (srt[1] - srt[0] < FV * 0.7) & (srt[1] < FV * 0.9)

    # --- the pose the skirt is cut for ------------------------------------------------------------------------
    def _rx(self, deg):
        a = math.radians(deg)
        c, s_ = math.cos(a), math.sin(a)
        # (Positive: the limb's lower end swung forward, +z.)
        return np.array([[1.0, 0.0, 0.0], [0.0, c, s_], [0.0, -s_, c]])

    def knee_in_stance(self, sx):
        Hj, K = self.Hj[sx], self.K[sx]
        return Hj + self._rx(self.stance["thigh_deg"]) @ (K - Hj)

    def stance_q(self, P):
        """Where the point P of the lattice being drawn (self.pose: a thigh's or a shin's, else his trunk's, which
        stands as it is) stands when he takes the stance the skirt is cut for, in his trunk's frame."""
        if self.pose is None or not (self.pose.startswith("thigh") or self.pose.startswith("shin")):
            return P
        sx = -1 if self.pose.endswith("R") else 1
        X, Y, Z = P
        if self.pose.startswith("thigh"):
            piv, at, R = self.Hj[sx], self.Hj[sx], self._rx(self.stance["thigh_deg"])
        else:
            piv, at, R = self.K[sx], self.knee_in_stance(sx), self._rx(self.stance["shin_deg"])
        dx, dy, dz = X - piv[0], Y - piv[1], Z - piv[2]
        return (at[0] + R[0, 0] * dx + R[0, 1] * dy + R[0, 2] * dz,
                at[1] + R[1, 0] * dx + R[1, 1] * dy + R[1, 2] * dz,
                at[2] + R[2, 0] * dx + R[2, 1] * dy + R[2, 2] * dz)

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
            # (Carried on over the shoulder's ball and rounded down onto the arm: no corner where the sleeve meets it.)
            rb = smin(rb, cap(P, (sx * 0.03, 1.53, -0.02), (sx * 0.3, 1.44, -0.008), R["drape"], R["drape"] * 0.95), 0.06)
            rb = smin(rb, ell(P, (sx * 0.292, 1.4, -0.006), (R["drape"] * 1.5, R["drape"] * 1.5, R["drape"] * 1.4)), 0.05)
        rb = smin(rb, ell(P, (0, 1.27, -0.006), (B["chest"][0] + 0.03, 0.2, B["chest"][1] + 0.022)), 0.04)
        # The skirt: from the waist, round the hips, flaring to the hem; folds down it, deeper toward the hem. Read
        # where the point stands in the stance the skirt is cut for (stance_q: a leg's lattice), so as he stands it
        # hangs straight from his waist over both legs, one loose skirt.
        Q = self.stance_q(P)
        XQ, YQ, ZQ = Q
        hy = R["hem_y"]
        top = R["waist_y"]
        t = np.clip((top - YQ) / (top - hy), 0.0, 1.0)
        ang = np.arctan2(ZQ, XQ)
        fold = 1.0 + R["fold_depth"] * t * np.sin(R["folds"] * ang + 0.7) + 0.4 * R["fold_depth"] * t * np.sin(2 * R["folds"] * ang + 2.1)
        # (A-line from the waist: falling clear of the seat and the thighs, not clinging to them.)
        rx = (hw + 0.045 + (R["hem"][0] - hw - 0.045) * t ** 0.85) * fold
        rz = (hd + 0.065 + (R["hem"][1] - hd - 0.065) * t ** 0.85) * fold
        zc = -0.024 + 0.022 * t
        q = np.sqrt((XQ / rx) ** 2 + ((ZQ - zc) / rz) ** 2)
        skirt = (q - 1.0) * np.minimum(rx, rz)
        skirt = np.maximum(skirt, np.maximum(hy - YQ, YQ - (top + 0.08)))
        # Open at the hem: a lip of cloth, and the legs inside it.
        inner = skirt + LINING
        lipz = YQ < hy + HEM_LIP
        skirt = np.where(lipz, np.maximum(skirt, -inner), skirt)
        legs = body + np.where(YQ > hy + HEM_LIP + 0.02, 1.0, 0.0)   # (inside the lip: the legs as they are)
        rb = np.minimum(smin(rb, np.where(lipz, 1.0, skirt), 0.03), np.minimum(np.where(lipz, skirt, 1.0), legs))
        # The rolled collar, higher behind the neck; the sash round the waist.
        coll = torus_y(P, (0, neck_y + 0.004 + 0.018 * np.clip(-Z / 0.06, 0.0, 1.0), -0.012), B["neck"] + 0.026, B["neck"] + 0.02, R["collar"])
        rb = np.minimum(rb, coll)
        sash_y = top + 0.0
        sash = ell(P, (0, sash_y, -0.004 + 0.014 * B["belly"]), (B["waist"][0] + 0.03, 0.03, B["waist"][1] + 0.03))
        knot = cap(P, (0.05, sash_y - 0.01, B["waist"][1] + 0.02), (0.07, sash_y - 0.17, B["waist"][1] + 0.04), 0.016, 0.012)
        rb = smin(rb, np.minimum(sash, knot), 0.01)
        # The sleeves: wide from the shoulder (its top rounded into the drape, no corner), a round of cloth about the
        # elbow (both the arm's parts draw it, so it stays whole as he bends it), then a wide bell over the forearm
        # flaring most toward its open mouth and hanging behind the arm (below it as he holds the wand out), the
        # hand coming out of its upper side.
        ra = {}
        bell = {}
        for sx in (-1, 1):
            S, E, W = self.S[sx], self.E[sx], self.W[sx]
            u = nrm(E - S)
            f = nrm(W - E)
            rs = R["upper_sleeve"]
            re = rs * R["elbow_sleeve_k"]
            rm = R["sleeve"]
            elbow = np.sqrt((X - E[0]) ** 2 + (Y - E[1]) ** 2 + (Z - E[2]) ** 2) - re
            # (Narrower at the shoulder, under the drape, and widening down the arm: a dropped, rounded shoulder.)
            up = np.minimum(cap(P, S + u * 0.07, E, rs * 0.8, re), elbow)
            mouth = W - f * 0.004
            L = float(np.linalg.norm(mouth - E))
            al = (X - E[0]) * f[0] + (Y - E[1]) * f[1] + (Z - E[2]) * f[2]
            sb = np.clip(al / L, 0.0, 1.0)
            dr = R["sleeve_droop"] * sb * sb      # (behind the arm as it hangs: -z of its rest)
            cx_, cy_, cz_ = E[0] + f[0] * sb * L, E[1] + f[1] * sb * L, E[2] + f[2] * sb * L - dr
            b = np.sqrt((X - cx_) ** 2 + (Y - cy_) ** 2 + (Z - cz_) ** 2) - (re + (rm - re) * sb ** SLEEVE_FLARE)
            b = np.minimum(b, elbow)
            # (cut across at the mouth, the round end would close it; cut slanting, the side that hangs (behind the
            # arm as it hangs, below it as he holds the wand out) running on past the wrist, the top short of it)
            along = al - L
            bk = np.clip(-(Z - E[2]) / rm, -1.0, 1.0)
            along_c = along - R["sleeve_cut"] * bk
            lip = along_c > -CUFF_LIP
            # (hollowed round its own line, then cut: hollowed after the cut, the cloth closed the mouth like a lid)
            b_out = np.maximum(b, along_c)
            b = np.maximum(np.where(lip, np.maximum(b, -(b + LINING)), b), along_c)
            hand = arm[sx] + np.where(along < -CUFF_LIP - 0.02, 1.0, 0.0)
            a = arm[sx] - CLOTH
            a = smin(a, up, 0.03)
            a = np.minimum(np.minimum(smin(a, np.where(lip, 1.0, b), 0.03), np.where(lip, b, 1.0)), hand)
            # (the hand beyond the wrist is his own skin, not the cloth's thickness on it; the sleeve's hanging lip
            # runs on under it)
            ra[sx] = np.where(along > 0.0, np.minimum(arm[sx], np.where(lip, b, 1.0)), a)
            bell[sx] = (b, along_c, re, along, b_out)
        return rb, ra, {"skirt": skirt, "inner": inner, "t": t, "ang": ang, "coll": coll, "sash": sash, "knot": knot, "bell": bell, "Q": Q}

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
    code = np.where((d2 < 0) & mine2, np.where(depth < SKIN_DEPTH * FV, 1, np.where(depth < FAT_DEPTH * FV, 2, 3)), np.where(d2 < 0, 3, 0))
    sub = np.zeros(tuple(g), np.int64)
    for a in range(RES):
        for b in range(RES):
            for c in range(RES):
                s = a + RES * b + RES * RES * c
                sub |= code[a::RES, b::RES, c::RES].astype(np.int64) << (2 * s)
    return sub


SHADE_TONES = np.array([112, 140, 168, 200, 218, 232])

# The clothes as their own breakable layer (docs/DESIGN.md "הגוף והבגדים"; docs/tech/clothes.md 2.1): one int a cell, "cl".
#   bits 0..2   class: 0 not cloth (skin, the shirt's V), 1 tight robe, 2 loose robe, 3 boot (leather), 4 trim/collar, 5 sash
#   bits 3..6   region: 0 none, 1 bell R, 2 bell L, 3 skirt R share, 4 skirt L share, 5 skirt top (trunk), 6 hem lip,
#               7 sash tail, 8 collar, 9 chest/back, 10 shoulder, 11 arm, 12 boot shaft, 13 boot foot, 14 leg below the hem
#   bits 7..11  bin: the cell's angle round its region's hang axis, CLOTH_BINS of the round (skirt: round his body's
#               vertical as he stands; a bell: round the forearm's line)
#   bits 12..19 t: the hang coordinate 0..255 (skirt: waist 0, hem 255; a bell: elbow 0, mouth 255; a sash tail: knot 0)
#   bits 20..24 gap: how far the cell is off the naked body, in fine cells (0..31)
# Loose cloth (class 2) is a skirt's, a bell's or a sash tail's cell hanging at least LOOSE_GAP fine cells off him: no
# flesh under it, so a blow through it cuts it clean with no wound.
CLOTH_BINS = 32
LOOSE_GAP = 2
R_BELL = {-1: 1, 1: 2}
R_SKIRT = {-1: 3, 1: 4}
R_SKIRT_TOP, R_HEM, R_TAIL, R_COLLAR, R_CHEST, R_SHOULDER, R_UPPER, R_SHAFT, R_FOOT, R_LEG = 5, 6, 7, 8, 9, 10, 11, 12, 13, 14


def cloth_bits(naked, robed, name, P, paint, dn):
    X, Y, Z = P
    rob = robed.robe
    R = robed.R
    gap = np.clip(np.round(dn / FV), 0, 31).astype(np.int64)
    cls = np.zeros(X.shape, np.int64)
    reg = np.zeros(X.shape, np.int64)
    t = np.zeros(X.shape, np.float64)
    ang = np.zeros(X.shape, np.float64)
    clothy = (paint == P_ROBE) | (paint == P_LINING) | (paint == P_INSIDE)
    cls[clothy] = 1
    cls[paint == P_TRIM] = 4
    cls[paint == P_SASH] = 5
    cls[(paint == P_BOOT) | (paint == P_SOLE)] = 3
    loose_ok = np.zeros(X.shape, bool)
    leg = name.startswith("thigh") or name.startswith("shin")
    if leg or name == "torso":
        sk = (rob["skirt"] < FV * 0.9) & (rob["Q"][1] < R["waist_y"] - 0.08) & (cls != 3) & (cls != 5)
        sx = -1 if name.endswith("R") else 1
        reg[sk] = R_SKIRT[sx] if leg else R_SKIRT_TOP
        reg[sk & (rob["Q"][1] < R["hem_y"] + HEM_LIP) & (np.abs(rob["inner"]) < FV * 1.2)] = R_HEM
        t[sk] = rob["t"][sk]
        ang[sk] = rob["ang"][sk]
        loose_ok |= sk
    if name.startswith("forearm"):
        sx = -1 if name.endswith("R") else 1
        E, W = robed.E[sx], robed.W[sx]
        f = nrm(W - E)
        L = float(np.linalg.norm((W - f * 0.004) - E))
        al = (X - E[0]) * f[0] + (Y - E[1]) * f[1] + (Z - E[2]) * f[2]
        sb = np.clip(al / L, 0.0, 1.0)
        b, along_c, re, along, b_out = rob["bell"][sx]
        bell = (cls != 0) & (along < 0.02)
        reg[bell] = R_BELL[sx]
        t[bell] = sb[bell]
        # (Round the forearm's line: from his front, +z, turning toward his back.)
        u = nrm(np.cross(f, np.array([1.0, 0.0, 0.0])))
        v = np.cross(f, u)
        dx, dy, dz = X - E[0], Y - E[1], Z - E[2]
        ang[bell] = np.arctan2(dx * v[0] + dy * v[1] + dz * v[2], dx * u[0] + dy * u[1] + dz * u[2])[bell]
        loose_ok |= bell
    if name == "torso":
        sash_y = R["waist_y"]
        a = np.array([0.05, sash_y - 0.01, naked.B["waist"][1] + 0.02])
        e = np.array([0.07, sash_y - 0.17, naked.B["waist"][1] + 0.04])
        ax = e - a
        ln = float(np.linalg.norm(ax))
        tt = ((X - a[0]) * ax[0] + (Y - a[1]) * ax[1] + (Z - a[2]) * ax[2]) / (ln * ln)
        tail = (rob["knot"] < FV * 0.8) & (tt > 0.15) & (paint == P_SASH)
        reg[tail] = R_TAIL
        t[tail] = np.clip(tt[tail], 0.0, 1.0)
        loose_ok |= tail
        rest = (reg == 0) & (cls != 0)
        reg[rest & (rob["coll"] < FV * 0.8)] = R_COLLAR
        reg[rest & (rob["coll"] >= FV * 0.8) & (np.abs(X) > 0.16) & (Y > 1.3)] = R_SHOULDER
        reg[(reg == 0) & (cls != 0)] = R_CHEST
    if name.startswith("upperArm") or name.startswith("forearm"):
        reg[(reg == 0) & (cls != 0)] = R_UPPER
    if name.startswith("shin"):
        reg[cls == 3] = np.where(Y[cls == 3] < 0.075, R_FOOT, R_SHAFT)
    if leg:
        reg[(reg == 0) & (cls != 0)] = R_LEG
    loose = loose_ok & (gap >= LOOSE_GAP) & (cls != 0) & (cls != 3)
    cls[loose] = 2
    b = np.clip(np.floor((ang + math.pi) / (2.0 * math.pi) * CLOTH_BINS).astype(np.int64), 0, CLOTH_BINS - 1)
    tq = np.clip(np.round(t * 255.0), 0, 255).astype(np.int64)
    return cls | (reg << 3) | (b << 7) | (tq << 12) | (gap << 20)


def part_cells(naked, robed, name, pdef):
    """The part's skin cells (the robed wizard's outside), each over the body voxel under it, its shade, its
    corners' shading and its paint; and `sub`, `k`, `prof`, `keep` off the naked wizard (above)."""
    prof, K, keep = _naked_map(naked, name, pdef)
    g, pos, m, lo, n, (IX, IY, IZ), P = _lattice(pdef, MX)
    X, Y, Z = P
    robed.pose = name
    d, first, gap, d1, sh, mine = F._own_cells(robed, name, P)
    robed.pose = None
    rob = robed.robe
    XQ, YQ, ZQ = rob["Q"]
    inside = d < 0.0
    leg = name.startswith("thigh") or name.startswith("shin")
    if leg:
        # His share of the skirt, read where it stands as he stands (stance_q): over his own side (the two
        # halves lapping over each other down the middle, under the trim in front), the thigh from the hip to
        # just past the knee, the shin from just above the knee to the hem. Standing, the shares meet where
        # they are cut and he wears one skirt; walking, each moves with its leg.
        sx = -1 if name.endswith("R") else 1
        kq = robed.knee_in_stance(sx)[1]
        in_skirt = rob["skirt"] < 0.0
        band = (YQ >= kq - KNEE_LAP) if name.startswith("thigh") else (YQ < kq + KNEE_LAP)
        own = in_skirt & (sx * XQ > -SKIRT_LAP) & band & (YQ < robed.R["waist_y"] - 0.1)
        mine = (mine & ~in_skirt) | own
    if "rm" in name:
        # The round of cloth about the elbow, both the upper arm's and the forearm's (rob "bell": its radius), so the
        # sleeve stays whole round the bend.
        sx = -1 if name.endswith("R") else 1
        E = robed.E[sx]
        mine = mine | (np.sqrt((X - E[0]) ** 2 + (Y - E[1]) ** 2 + (Z - E[2]) ** 2) < rob["bell"][sx][2] + FV)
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
        b, along, _re, wrist, b_out = rob["bell"][sx]
        hand = (wrist > -0.002) & (b > 0.0)   # (past the wrist, and not the sleeve's hanging lip)
        paint[hand] = P_SKIN
        # Inside the open mouth all is the sleeve's inside, in its own shadow: the bell's inner face and the cloth
        # deep in it (what is not on its outer face). The cuff's trim a narrow band round the outside of the rim.
        outer = b_out > -LINING * 0.5
        inside = (along > -CUFF_LIP - 2.0 * FV) & ~outer & ~hand
        paint[inside] = P_INSIDE
        paint[(along > -0.022) & (along <= 0.0) & outer & ~hand] = P_TRIM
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
    if leg or name == "torso":
        # (The skirt's own colours read where it stands as he stands, as its shape is.)
        hy = robed.R["hem_y"]
        skirt_on = rob["skirt"] < FV * 0.9
        paint[skirt_on & (YQ < hy + 0.035) & (YQ > hy - FV)] = P_TRIM
        paint[skirt_on & (ZQ > 0.0) & (np.abs(XQ) < FV * 1.6) & (YQ < 1.0)] = P_TRIM
        lin = (YQ < hy + HEM_LIP) & (np.abs(rob["inner"]) < FV * 1.2) & (YQ > hy + FV * 0.5)
        paint[lin & ~(YQ < hy + 0.035)] = P_LINING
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
        if name.startswith("forearm"):
            shade[(paint == P_INSIDE) & (rob["bell"][sx][1] < -CUFF_LIP * 0.5)] = 140   # (deeper in the sleeve, darker)
        trim = paint == P_TRIM
        stitch = ((np.floor(X / FV) + np.floor(Y / FV) + np.floor(Z / FV)) % 4 == 0)
        shade[trim & stitch] = 218
        # Under the sash and the collar, a shade.
        shade[(paint == P_ROBE) & (np.abs(Y - (R["waist_y"] - 0.035)) < FV * 0.8)] = 168
    q = SHADE_TONES[np.argmin(np.abs(shade[..., None] - SHADE_TONES[None, None, None, :]), axis=-1)]
    shade = np.where(paint == P_SKIN, 200, q).astype(np.int32)
    if name.startswith("forearm"):
        # (The lines between the fingers and the thumb: a shade, so the hand reads as fingers, not a mitten.)
        shade[(paint == P_SKIN) & naked.finger_grooves(P, -1 if name.endswith("R") else 1)] = int(SHADE_TONES[np.argmin(np.abs(SHADE_TONES - 140))])
    # Corner shading against the whole of him.
    # (Against what of him lies with this part as it moves: his trunk and legs for theirs, the arm for an arm's.
    # Shaded against the whole of him at rest, a wide sleeve hanging by his hip left a dark patch on the skirt
    # that stayed there when he raised his arm.)
    body_own, arm_own = robed.own
    if "rm" in name:
        ins_ao = arm_own[-1 if name.endswith("R") else 1] < 0.0
    else:
        ins_ao = body_own < 0.0
    ao = np.zeros(X.shape, np.int64)
    at = lambda dd: _shift(ins_ao, (-dd[0], -dd[1], -dd[2]))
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
    cl = cloth_bits(naked, robed, name, P, paint, dn)[skin]
    sub = _sub(naked, name, pdef, K)
    out = {"lo": [int(m[0]), int(m[1]), int(m[2])], "cells": [int(v) for v in cells.reshape(-1)], "sub": [int(v) for v in sub.reshape(-1)],
           "cl": [int(v) for v in cl],
           "prof": [[round(float(v), 4) for v in row] for row in prof], "k": [[round(float(v), 4) for v in row] for row in K]}
    if name.startswith("forearm"):
        out["shell_max"] = SLEEVE_SHELL_MAX
    if leg:
        out["shell_max"] = LEG_SHELL_MAX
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
        robed = Wizard(parts, ident, True, ids["tailored_stance"])
        bd = {"head": ident["build"]["head"], "wizard": True, "palette": palette(ident), "parts": {}, "hands": naked.hands_drawn()}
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
