#!/usr/bin/env python3
"""The wizards' heads and hats in the fine look (docs/DESIGN.md "מראה: קוסמים, לא גלדיאטורים": original heads of
several ages and faces, never the gladiator's; a tall pointed hat that reads from 20 m). Derived from Wrecksmith's
tools/gen_fine_giant_heads.py (a head of its own in FineHead's form: each fine cell with its own colour and kind,
over the head voxel it lies on), with three new faces sculpted for data/wizard_identities.json:

- the adept: young and lean, a narrow jaw, a small straight nose, dark hair swept back into a knot at the nape;
- the scholar: middle-aged, a broad soft face, a long straight nose, a receding hairline, a short boxed beard and
  moustache going grey;
- the master: old, a long hollow-cheeked face, a hooked nose, bald on top with cropped white hair round the back,
  heavy white brows, a white moustache running into one long braided beard tied with a copper ring.

Each head file also carries its hat ("hat"): the fine cells of a tall pointed hat in the head's own frame (drawn by
scripts/ordan/wizard_hat.gd over the head, as smooth as the head), each with its role (0 the felt, 1 the band, 2 the
brim's edge) so the game colours it per wizard; and the head's coarse cells it covers ("plates"), which are the hat's
plates in the armour system (Fighter._add_armor): a hard blow on them knocks the hat off his head. Drawing only: the
head's voxels, the skull and the brain under it are the body's.

    python3 tools/gen_wizard_head.py data [identity ...]   -> data/fine_head_wizard_<id>.json

Fine cells three to the head's voxel, from the head grid's corner (10 x 12 x 10 voxels: 30 x 36 x 30); face toward
+z. numpy."""
import json, math, os, sys
import numpy as np

RES = 3
GX, GY, GZ = 10, 12, 10
HX, HY, HZ = GX * RES / 2.0, GY * RES / 2.0, GZ * RES / 2.0
HF = 0.0275 / RES          # a head fine cell, m (at the body's size)
AO_FACES = [((1, 0, 0), 1, 2), ((-1, 0, 0), 1, 2), ((0, 1, 0), 0, 2), ((0, -1, 0), 0, 2), ((0, 0, 1), 0, 1), ((0, 0, -1), 0, 1)]
IDS = "data/wizard_identities.json"


def smin(a, b, k):
    h = np.clip(k - np.abs(a - b), 0.0, None) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def e3(u, v, w, c, r):
    x, y, z = (u - c[0]) / r[0], (v - c[1]) / r[1], (w - c[2]) / r[2]
    return (np.sqrt(x * x + y * y + z * z) - 1.0) * min(r)


def c3(u, v, w, a, b, ra, rb=None):
    rb = ra if rb is None else rb
    a = np.asarray(a, float)
    b = np.asarray(b, float)
    ab = b - a
    L2 = float(ab @ ab)
    t = np.clip(((u - a[0]) * ab[0] + (v - a[1]) * ab[1] + (w - a[2]) * ab[2]) / L2, 0.0, 1.0)
    dx, dy, dz = u - (a[0] + ab[0] * t), v - (a[1] + ab[1] * t), w - (a[2] + ab[2] * t)
    return np.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)


def chain(u, v, w, pts, radii):
    d = np.full(np.shape(u), 1e9)
    for i in range(len(pts) - 1):
        d = np.minimum(d, c3(u, v, w, pts[i], pts[i + 1], radii[i], radii[i + 1]))
    return d


def hexrgb(h):
    h = h.lstrip("#")
    return np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)]) / 255.0


# --- the faces --------------------------------------------------------------------------------------------------
# Each: the skin's shape (skull, face, features), and what grows on it (hair, beard, brows), as distances in fine cells.

EYE = {"adept": (4.9, 2.2), "scholar": (5.1, 2.0), "master": (4.8, 2.4), "fair": (4.9, 2.3), "braid": (5.0, 2.2), "crone": (4.8, 2.4)}
WOMEN = ("fair", "braid", "crone")
OLD = ("master", "crone")


def eyes_and_sockets(u, v, w, d, ex, ey, depth=13.0, ball=(2.6, 1.9, 2.2), sock=(3.1, 2.0, 2.3)):
    for sx in (-1, 1):
        d = smax(d, -e3(u, v, w, (sx * ex, ey, depth), sock), 1.0)
        d = np.minimum(d, e3(u, v, w, (sx * ex, ey, depth - 3.0), ball))
    return d


def ears(u, v, w, d, y=0.6, size=(1.5, 4.0, 2.4), x=13.0):
    for sx in (-1, 1):
        d = smin(d, e3(u, v, w, (sx * x, y, -0.6), size), 1.1)
    return d


def adept(u, v, w):
    """Young and lean: an oval skull, a narrow jaw to a small chin, cheekbones a little out, a light brow, a small
    straight nose, thin lips. Hair: dark, swept back flat over the crown into a knot at the nape."""
    ex, ey = EYE["adept"]
    d = smin(e3(u, v, w, (0, 3.4, -1.2), (12.4, 15.0, 13.6)), e3(u, v, w, (0, -4.0, 0.9), (9.6, 13.0, 10.4)), 6.0)
    d = smin(d, e3(u, v, w, (0, -10.6, 3.4), (7.4, 6.2, 7.6)), 4.0)
    d = smin(d, e3(u, v, w, (0, -14.9, 8.0), (2.9, 2.3, 2.6)), 1.8)
    for sx in (-1, 1):
        d = smin(d, e3(u, v, w, (sx * 8.2, 0.3, 8.6), (3.2, 1.8, 2.5)), 2.0)
    d = smin(d, e3(u, v, w, (0, 5.0, 10.4), (9.6, 1.4, 1.7)), 1.6)
    d = eyes_and_sockets(u, v, w, d, ex, ey)
    nose = smin(c3(u, v, w, (0, 3.0, 11.0), (0, -3.6, 13.6), 1.25, 1.1), e3(u, v, w, (0, -4.3, 13.6), (1.6, 1.3, 1.4)), 1.0)
    for sx in (-1, 1):
        nose = smin(nose, e3(u, v, w, (sx * 1.7, -4.6, 12.3), (1.0, 0.9, 1.0)), 0.7)
    d = smin(d, nose, 1.1)
    d = smin(d, e3(u, v, w, (0, -8.4, 11.4), (3.1, 0.8, 1.2)), 0.8)
    d = smin(d, e3(u, v, w, (0, -9.8, 11.1), (2.7, 0.9, 1.2)), 0.8)
    d = ears(u, v, w, d)
    skin = d
    # Hair: a cap over the skull swept back, its line high at the brow, down over the temples and to the nape.
    hair = e3(u, v, w, (0, 3.8, -1.8), (13.6, 15.7, 14.8))
    line = np.interp(w, [-16.0, -6.0, 2.0, 6.0, 16.0], [-9.0, -8.0, -1.5, 8.6, 8.6])
    hair = np.maximum(hair, line - v)
    knot = smin(e3(u, v, w, (0, 0.5, -15.8), (3.6, 3.4, 3.2)), c3(u, v, w, (0, 0.5, -15.8), (0, -7.0, -16.4), 1.8, 1.2), 1.0)
    hair = np.minimum(hair, knot)
    brows = np.full(np.shape(u), 1e9)
    for sx in (-1, 1):
        brows = np.minimum(brows, c3(u, v, w, (sx * 2.2, 4.9, 12.1), (sx * 7.6, 5.4, 10.6), 0.75, 0.6))
    return {"skin": skin, "hair": hair, "beard": np.full(np.shape(u), 1e9), "brows": brows}


def scholar(u, v, w):
    """Middle-aged: a broad, soft face, full cheeks and a wide jaw, a long straight nose, a straight brow, a fuller
    lower lip. A receding hairline, hair kept at the sides and the back; a short boxed beard along the jaw and the chin
    with a moustache over the lip."""
    ex, ey = EYE["scholar"]
    d = smin(e3(u, v, w, (0, 3.0, -1.0), (13.4, 15.0, 13.8)), e3(u, v, w, (0, -4.0, 0.8), (10.6, 13.2, 10.8)), 6.0)
    d = smin(d, e3(u, v, w, (0, -10.0, 2.8), (9.6, 6.8, 8.6)), 4.5)
    for sx in (-1, 1):
        d = smin(d, e3(u, v, w, (sx * 7.8, -3.4, 8.4), (3.6, 3.4, 2.8)), 2.6)      # full cheeks
        d = smin(d, e3(u, v, w, (sx * 8.2, 0.4, 8.8), (3.2, 1.8, 2.4)), 2.0)
    d = smin(d, e3(u, v, w, (0, 5.2, 10.8), (10.4, 1.5, 1.8)), 1.6)
    d = eyes_and_sockets(u, v, w, d, ex, ey)
    nose = smin(c3(u, v, w, (0, 3.4, 11.4), (0, -4.6, 14.6), 1.4, 1.35), e3(u, v, w, (0, -5.2, 14.4), (1.9, 1.5, 1.6)), 1.0)
    for sx in (-1, 1):
        nose = smin(nose, e3(u, v, w, (sx * 2.0, -5.4, 12.8), (1.2, 1.0, 1.2)), 0.8)
    d = smin(d, nose, 1.2)
    d = smin(d, e3(u, v, w, (0, -8.6, 11.8), (3.3, 0.8, 1.2)), 0.8)
    d = smin(d, e3(u, v, w, (0, -10.1, 11.6), (3.0, 1.1, 1.4)), 0.8)
    d = ears(u, v, w, d, size=(1.6, 4.3, 2.6), x=13.6)
    skin = d
    # Hair: round the back and the sides only, from above the ears; the crown bare (receding).
    back = e3(u, v, w, (0, 2.0, -1.8), (14.4, 15.6, 14.8))
    back = np.maximum(back, np.maximum(w - (-2.0 + 0.0 * v), v - 11.0))
    sides = np.maximum(e3(u, v, w, (0, 1.0, -0.8), (14.2, 13.0, 14.2)), np.maximum(np.maximum(v - 8.0, -v - 3.0), np.maximum(w - 4.0, 11.6 - np.abs(u))))
    hair = np.minimum(back, sides)
    hair = np.maximum(hair, -v - 8.0)
    # The beard: a short boxed one, a thickness over the jaw and the chin, and the moustache.
    jaw = smin(e3(u, v, w, (0, -10.6, 3.6), (11.0, 8.0, 10.2)), e3(u, v, w, (0, -14.6, 8.2), (5.6, 4.0, 4.4)), 3.0)
    beard = np.maximum(jaw, np.maximum(v + 3.0 - np.clip(np.abs(u) - 7.0, 0.0, None) * 0.0, -w - 2.0))
    beard = np.maximum(beard, -np.minimum(e3(u, v, w, (0, -9.3, 13.0), (2.8, 1.6, 2.2)), 1e9))   # (the mouth left open)
    beard = smax(beard, -(v + 3.4 - 0.0), 0.5) if False else beard
    must = c3(u, v, w, (-3.6, -7.2, 12.2), (3.6, -7.2, 12.2), 0.95, 0.95)
    for sx in (-1, 1):
        must = smin(must, c3(u, v, w, (sx * 3.6, -7.2, 12.2), (sx * 4.4, -9.4, 11.4), 0.8, 0.7), 0.5)
    beard = np.minimum(beard, must)
    brows = np.full(np.shape(u), 1e9)
    for sx in (-1, 1):
        brows = np.minimum(brows, c3(u, v, w, (sx * 2.0, 5.0, 12.6), (sx * 8.0, 4.9, 10.8), 0.9, 0.8))
    return {"skin": skin, "hair": hair, "beard": beard, "brows": brows}


def master(u, v, w):
    """Old: a long narrow face, hollows under the cheekbones, a long jaw, a hooked nose (a high bridge, the tip
    turned down), deep-set eyes under heavy brows, thin lips. Bald on top with cropped white hair round the back and
    over the ears; a white moustache running down into a single long braided beard tied with a copper ring."""
    ex, ey = EYE["master"]
    d = smin(e3(u, v, w, (0, 3.6, -1.4), (12.2, 15.2, 13.4)), e3(u, v, w, (0, -4.6, 0.6), (9.2, 13.8, 10.0)), 6.0)
    d = smin(d, e3(u, v, w, (0, -11.6, 2.6), (7.6, 6.4, 7.6)), 4.0)
    d = smin(d, e3(u, v, w, (0, -15.8, 7.4), (3.0, 2.4, 2.6)), 1.8)
    for sx in (-1, 1):
        d = smin(d, e3(u, v, w, (sx * 8.4, 0.6, 8.4), (2.9, 1.7, 2.6)), 1.8)       # cheekbones, sharp
        d = smax(d, -e3(u, v, w, (sx * 8.6, -4.4, 11.0), (3.0, 2.6, 2.4)), 1.6)    # the hollows under them
        d = smin(d, e3(u, v, w, (sx * 4.4, 13.0, 7.8), (3.4, 2.2, 2.6)), 2.0)     # the temples' bone, the high forehead
    d = smin(d, e3(u, v, w, (0, 5.4, 10.6), (10.0, 1.7, 2.0)), 1.6)
    d = eyes_and_sockets(u, v, w, d, ex, ey, depth=12.8, ball=(2.4, 1.6, 2.0), sock=(3.0, 2.2, 2.5))
    nose = c3(u, v, w, (0, 3.6, 11.2), (0, -1.0, 15.2), 1.3, 1.5)                    # the high bridge
    nose = smin(nose, c3(u, v, w, (0, -1.0, 15.2), (0, -5.4, 14.6), 1.5, 1.2), 1.2)    # down to the hooked tip
    for sx in (-1, 1):
        nose = smin(nose, e3(u, v, w, (sx * 1.7, -5.4, 12.6), (1.1, 1.0, 1.1)), 0.7)
    d = smin(d, nose, 1.0)
    d = smin(d, e3(u, v, w, (0, -9.0, 11.2), (2.9, 0.6, 1.1)), 0.7)
    d = smin(d, e3(u, v, w, (0, -10.4, 10.9), (2.6, 0.7, 1.1)), 0.7)
    d = ears(u, v, w, d, y=-0.2, size=(1.6, 4.8, 2.6))
    skin = d
    # Cropped white hair: round the back of the head and over the ears, a band, bald above.
    ring = e3(u, v, w, (0, 2.0, -1.6), (13.2, 15.6, 14.2))
    hair = np.maximum(ring, np.maximum(v - 7.5 - 0.25 * np.clip(-w, 0.0, None), np.maximum(w - 3.0, -v - 7.0)))
    # The brows: heavy, white, standing out over the eyes and turned up at their outer ends.
    brows = np.full(np.shape(u), 1e9)
    for sx in (-1, 1):
        brows = np.minimum(brows, c3(u, v, w, (sx * 1.8, 5.6, 12.6), (sx * 6.4, 6.0, 11.4), 1.25, 1.1))
        brows = np.minimum(brows, c3(u, v, w, (sx * 6.4, 6.0, 11.4), (sx * 9.4, 7.6, 9.2), 1.1, 0.7))
    # The moustache over the lip, its ends down past the mouth, into the beard; the braid hanging from the chin.
    must = c3(u, v, w, (-4.0, -7.4, 12.2), (4.0, -7.4, 12.2), 1.1, 1.1)
    for sx in (-1, 1):
        must = smin(must, c3(u, v, w, (sx * 4.0, -7.4, 12.2), (sx * 4.2, -13.0, 10.6), 1.0, 0.9), 0.6)
    # A full beard along the jaw from the ears' foot, filling the chin and falling in a wedge (the mouth left open),
    # gathered at its point into one thick braid: a smooth tapering rope (its plaits are painted, colours()).
    jaw = smin(e3(u, v, w, (0, -11.0, 3.2), (11.6, 8.6, 10.6)), e3(u, v, w, (0, -16.4, 8.4), (6.2, 5.2, 4.8)), 3.0)
    jaw = np.maximum(jaw, np.maximum(v + 2.4, -w - 1.0))
    wedge = c3(u, v, w, (0, -15.0, 9.0), (0, -22.5, 9.4), 6.0, 3.4)
    chin = smin(jaw, wedge, 2.4)
    chin = smax(chin, -e3(u, v, w, (0, -9.6, 12.2), (2.7, 1.5, 2.2)), 0.6)
    pts = [(0.0, -21.0, 9.4), (0.2, -27.0, 9.6), (0.0, -33.0, 8.8), (-0.2, -39.0, 7.6), (0.0, -45.0, 6.4)]
    rad = [3.2, 2.7, 2.3, 1.9, 1.5]
    braid = np.full(np.shape(u), 1e9)
    for i in range(len(pts) - 1):
        braid = smin(braid, c3(u, v, w, pts[i], pts[i + 1], rad[i], rad[i + 1]), 0.8)
    tuft = smin(e3(u, v, w, (0, -48.0, 6.0), (1.7, 3.0, 1.7)), e3(u, v, w, (0, -45.6, 6.3), (1.3, 1.0, 1.3)), 0.8)
    beard = np.minimum(np.minimum(must, chin), np.minimum(braid, tuft))
    ring_c = (0.0, -39.0, 6.4)
    copper = np.abs(e3(u, v, w, ring_c, (2.4, 1.0, 2.4)))   # (marked by colour: colours())
    return {"skin": skin, "hair": hair, "beard": beard, "brows": brows, "ring": ring_c}


# --- the women's faces (docs/style/title_and_maker.md 4.3: three of the eight faces are women's) ----------------
# The same skull as the adept's (every hat fits every face, spec 4.3); a softer, narrower jaw and chin, no brow
# ridge, a smaller nose, fuller lips, the brows thin and arched. Their hair falls below the hat's brim (the lead's
# review: hair never showed under the hat): long at the back and the sides, over the ears, to the shoulders. Hair
# may hang below the head's box (as a beard does) at the back and the sides; never in front of the throat.

def _woman_skull(u, v, w, jaw=(9.0, 12.6, 9.8), chin=(6.6, 5.6, 7.0), point=(2.3, 1.9, 2.2), cheek=(8.0, 0.8, 8.4)):
    d = smin(e3(u, v, w, (0, 3.4, -1.2), (12.4, 15.0, 13.6)), e3(u, v, w, (0, -4.0, 0.9), jaw), 6.0)
    d = smin(d, e3(u, v, w, (0, -10.2, 3.6), chin), 4.0)
    d = smin(d, e3(u, v, w, (0, -14.2, 7.6), point), 1.8)
    for sx in (-1, 1):
        d = smin(d, e3(u, v, w, (sx * cheek[0], cheek[1], cheek[2]), (3.1, 1.9, 2.6)), 2.4)
    d = smin(d, e3(u, v, w, (0, 5.0, 10.0), (8.8, 1.0, 1.3)), 1.8)
    return d


def _woman_mouth(u, v, w, d, full=1.0):
    d = smin(d, e3(u, v, w, (0, -8.2, 11.5), (2.9, 0.9 + 0.25 * full, 1.3 + 0.2 * full)), 0.8)
    d = smin(d, e3(u, v, w, (0, -9.8, 11.2), (2.6, 1.0 + 0.35 * full, 1.3 + 0.25 * full)), 0.8)
    return d


def _small_nose(u, v, w, d, up=0.0, length=1.0):
    tip_y = -3.3 * length
    nose = smin(c3(u, v, w, (0, 2.8, 11.0), (0, tip_y, 13.0 + 0.2 * length), 1.0, 0.95),
                e3(u, v, w, (0, tip_y - 0.5 + up, 13.2), (1.35, 1.15, 1.25)), 0.9)
    for sx in (-1, 1):
        nose = smin(nose, e3(u, v, w, (sx * 1.55, tip_y - 0.9, 12.1), (0.9, 0.8, 0.9)), 0.6)
    return smin(d, nose, 1.0)


def _hair_cap(u, v, w, line_front=8.4):
    """The adept's cap over the crown (so every hat sits on it), its line at the brow with a centre parting."""
    cap = e3(u, v, w, (0, 3.8, -1.8), (13.5, 15.6, 14.6))
    line = np.interp(w, [-16.0, -6.0, 2.0, 6.0, 16.0], [-12.0, -12.0, -4.0, line_front, line_front])
    line = line + 0.9 * np.clip(2.0 - np.abs(u), 0.0, None) * (w > 8.0)
    return np.maximum(cap, line - v)


def _long_back(u, v, w, bottom=-30.0, width=12.6, back=-16.4, top=4.0):
    """Hair falling from under the crown down the back to `bottom`, a little out from the nape as it falls."""
    t = np.clip((top - v) / (top - bottom), 0.0, 1.0)
    zc = back + 4.4 - 1.2 * t
    wid = width - 1.6 * t * t
    body = np.maximum(np.abs(u) - wid, np.maximum(np.abs(w - zc) - 4.4, np.maximum(v - top, bottom - v)))
    return smin(body, e3(u, v, w, (0, 0.5, -3.0), (13.3, 13.0, 13.8)), 2.5)


def _side_locks(u, v, w, bottom=-24.0, x=11.9, front=5.0):
    """Two locks over the ears and down past the jaw beside the neck, framing the face."""
    d = np.full(np.shape(u), 1e9)
    for sx in (-1, 1):
        d = np.minimum(d, c3(u, v, w, (sx * x, 7.0, 1.0), (sx * (x + 0.6), bottom, -1.5), 2.6, 2.0))
        d = np.minimum(d, c3(u, v, w, (sx * (x - 0.6), 8.0, front), (sx * x, -6.0, front - 2.6), 1.9, 1.7))
    return d


def _arched_brows(u, v, w, ey, thick=0.5):
    brows = np.full(np.shape(u), 1e9)
    for sx in (-1, 1):
        brows = np.minimum(brows, c3(u, v, w, (sx * 2.0, ey + 2.9, 12.0), (sx * 5.2, ey + 3.7, 11.6), thick, thick))
        brows = np.minimum(brows, c3(u, v, w, (sx * 5.2, ey + 3.7, 11.6), (sx * 8.0, ey + 2.8, 10.2), thick, thick * 0.7))
    return brows


def fair(u, v, w):
    """A young woman: an oval face, high soft cheekbones, a small straight nose turned a little up, full lips, a
    small rounded chin. Hair: long and straight, parted in the middle, over the ears and down to the shoulders, the
    locks in front framing the face."""
    ex, ey = EYE["fair"]
    d = _woman_skull(u, v, w)
    d = eyes_and_sockets(u, v, w, d, ex, ey, ball=(2.7, 2.0, 2.2), sock=(3.2, 2.1, 2.3))
    d = _small_nose(u, v, w, d, up=0.3, length=0.95)
    d = _woman_mouth(u, v, w, d, 1.0)
    d = ears(u, v, w, d, size=(1.3, 3.6, 2.2), x=12.8)
    hair = np.minimum(_hair_cap(u, v, w), _long_back(u, v, w, bottom=-31.0))
    hair = np.minimum(hair, _side_locks(u, v, w, bottom=-25.0))
    return {"skin": d, "hair": hair, "beard": np.full(np.shape(u), 1e9), "brows": _arched_brows(u, v, w, ey, 0.5)}


def braid(u, v, w):
    """A woman in her prime: a broader face with strong cheekbones, a straight nose, a firm chin, a wide mouth.
    Hair: drawn back from a low brow into rolls over the ears, and one thick braid down the back."""
    ex, ey = EYE["braid"]
    d = _woman_skull(u, v, w, jaw=(9.6, 12.8, 10.2), chin=(7.2, 5.8, 7.4), point=(2.6, 2.0, 2.4), cheek=(8.4, 1.0, 8.6))
    d = eyes_and_sockets(u, v, w, d, ex, ey, ball=(2.6, 1.9, 2.2), sock=(3.1, 2.0, 2.3))
    d = _small_nose(u, v, w, d, up=0.0, length=1.15)
    d = _woman_mouth(u, v, w, d, 0.7)
    d = ears(u, v, w, d, size=(1.3, 3.6, 2.2), x=12.8)
    hair = _hair_cap(u, v, w, line_front=8.0)
    for sx in (-1, 1):
        hair = np.minimum(hair, e3(u, v, w, (sx * 12.6, -1.0, -1.2), (3.0, 5.6, 6.2)))       # the rolls over the ears
    hair = smin(hair, e3(u, v, w, (0, -3.0, -14.6), (5.2, 5.0, 3.6)), 1.5)                  # gathered at the nape
    pts = [(0.0, -6.0, -16.0), (0.0, -14.0, -17.0), (0.0, -22.0, -17.6), (0.0, -30.0, -17.8), (0.0, -38.0, -17.6)]
    rad = [3.4, 3.0, 2.7, 2.3, 1.8]
    br = np.full(np.shape(u), 1e9)
    for i in range(len(pts) - 1):
        br = smin(br, c3(u, v, w, pts[i], pts[i + 1], rad[i], rad[i + 1]), 0.8)
    hair = np.minimum(hair, br)
    hair = np.minimum(hair, e3(u, v, w, (0, -41.0, -17.4), (1.6, 3.0, 1.6)))
    return {"skin": d, "hair": hair, "beard": np.full(np.shape(u), 1e9), "brows": _arched_brows(u, v, w, ey, 0.6),
            "braid_c": (0.0, -36.0, -17.6)}


def crone(u, v, w):
    """An old woman: a long face, hollows under sharp cheekbones, a long thin nose, thin lips, a pointed chin, the
    lines of age. Hair: long, thin and grey, loose down the back and over the shoulders, its ends uneven."""
    ex, ey = EYE["crone"]
    d = _woman_skull(u, v, w, jaw=(8.8, 13.4, 9.6), chin=(6.6, 6.0, 7.0), point=(2.4, 2.2, 2.4), cheek=(8.2, 0.9, 8.2))
    for sx in (-1, 1):
        d = smax(d, -e3(u, v, w, (sx * 8.4, -4.6, 10.8), (2.8, 2.4, 2.2)), 1.6)
    d = eyes_and_sockets(u, v, w, d, ex, ey, depth=12.8, ball=(2.4, 1.7, 2.0), sock=(3.0, 2.2, 2.5))
    nose = c3(u, v, w, (0, 3.2, 11.2), (0, -1.0, 14.4), 1.1, 1.2)
    nose = smin(nose, c3(u, v, w, (0, -1.0, 14.4), (0, -5.0, 14.2), 1.2, 1.0), 1.0)
    for sx in (-1, 1):
        nose = smin(nose, e3(u, v, w, (sx * 1.5, -5.0, 12.4), (0.9, 0.8, 0.9)), 0.6)
    d = smin(d, nose, 1.0)
    d = _woman_mouth(u, v, w, d, 0.1)
    d = ears(u, v, w, d, y=-0.2, size=(1.4, 4.2, 2.4), x=12.8)
    ragged = 2.4 * np.sin(u * 1.3) + 1.6 * np.sin(u * 2.9 + 1.0)
    hair = np.minimum(_hair_cap(u, v, w, line_front=8.8), _long_back(u, v, w, bottom=-29.0 + ragged, width=12.2))
    hair = np.minimum(hair, _side_locks(u, v, w, bottom=-22.0, x=12.1, front=3.6))
    return {"skin": d, "hair": hair, "beard": np.full(np.shape(u), 1e9), "brows": _arched_brows(u, v, w, ey, 0.55)}


FACES = {"adept": adept, "scholar": scholar, "master": master, "fair": fair, "braid": braid, "crone": crone}
LOOK = {
    # skin from the identity; hair, beard, brows, iris; lip tint
    "adept": {"hair": "#2a1f18", "beard": "#2a1f18", "brows": "#241a14", "iris": "#4a5a48"},
    "scholar": {"hair": "#4a3f36", "beard": "#6e665c", "brows": "#3a322b", "iris": "#4b3a2a"},
    "master": {"hair": "#d8d4cc", "beard": "#e2ded6", "brows": "#ece9e2", "iris": "#3c4a52"},
    # (a woman's hair is her "beard" too below the beard row, FineHead.retint: the same colour, so it moves as one)
    "fair": {"hair": "#3d2a1c", "beard": "#3d2a1c", "brows": "#2e2016", "iris": "#4b3a2a"},
    "braid": {"hair": "#6e4428", "beard": "#6e4428", "brows": "#4a2e1c", "iris": "#5e5a3a"},
    "crone": {"hair": "#a39a8c", "beard": "#a39a8c", "brows": "#8a8276", "iris": "#5a5e62"},
}
# The women's own (not identities: a face and a hat each, worn on any frame): the skin each was drawn in, its hat.
EXTRA = {
    "fair": {"skin_hex": "#e8c4a8", "hat": {"height": 0.58, "brim": 0.26, "base": 0.125, "bend": 0.17, "droop": 0.0}},
    "braid": {"skin_hex": "#a57653", "hat": {"height": 0.42, "brim": 0.235, "base": 0.135, "bend": 0.015, "droop": 0.0}},
    "crone": {"skin_hex": "#c99d7c", "hat": {"height": 0.62, "brim": 0.2, "base": 0.12, "bend": 0.05, "droop": 0.24}},
}


def colours(wid, f, u, v, w, skin_hex, noise):
    """Each surface cell's colour and kind: skin, its eyes, lips, shades; hair, beard and brows where they are the
    outermost; and their marks (the master's lines and braid, the scholar's grey)."""
    lk = LOOK[wid]
    skin = hexrgb(skin_hex)
    n = u.shape[0]
    col = np.tile(skin, (n, 1)) * (0.95 + 0.08 * noise)[:, None]
    knd = np.zeros(n, np.int64)

    def put(m, c, k=None, var=None):
        shade = 1.0 if var is None else var[m][:, None]
        col[m] = np.asarray(c, float)[None, :] * shade
        if k is not None:
            knd[m] = k
    ex, ey = EYE[wid]
    # The face's light and shade: the forehead lighter, under the cheekbones and the jaw's corners darker; the lips.
    put((v > 6.0) & (w > 7.0), skin * 1.04, 0, 0.96 + 0.08 * noise)
    put((v < -3.0) & (np.abs(u) > 6.6) & (w < 9.0) & (w > 0.0), skin * 0.88, 0, 0.96 + 0.08 * noise)
    lip = (np.abs(u) < 2.7) & (w > 10.2) & (v < -7.9) & (v > -10.6)
    put(lip, skin * (np.array([0.93, 0.82, 0.8]) if wid not in WOMEN else np.array([0.9, 0.68, 0.68])), 0)
    put((np.abs(v + (9.2 if wid != "master" else 9.7)) < 0.4) & (np.abs(u) < 2.4) & (w > 11.0), skin * 0.45, 0)
    for sx in (-1, 1):
        put((np.abs(u - sx * 1.5) < 0.55) & (np.abs(v + (4.9 if wid == "adept" else (4.5 if wid in ("fair", "braid") else 5.8) if wid in WOMEN else 5.6)) < 0.45) & (w > 12.4), skin * 0.7, 0)   # the nostrils
        eye = (((u - sx * ex) / 2.3) ** 2 + ((v - ey) / 1.3) ** 2 < 1.0) & (w > 9.0)
        put(eye, (0.8, 0.78, 0.72), 0)
        ix = sx * (ex - 0.25 * sx)
        iris = eye & (((u - ix) / 0.95) ** 2 + ((v - ey + 0.1) / 1.05) ** 2 < 1.0)
        put(iris, hexrgb(lk["iris"]), 0)
        put(iris & ((u - ix) ** 2 + (v - ey + 0.1) ** 2 < 0.36), (0.06, 0.05, 0.05), 0)
        # The lids: the upper a dark line over the eye (its lashes), a fold of shade over it; under it a soft shade.
        put((np.abs(v - (ey + 1.2)) < 0.42) & (np.abs(u - sx * ex) < 2.4) & (w > 9.5) & ~eye, skin * 0.5, 0)
        put((np.abs(v - (ey + 2.1)) < 0.45) & (np.abs(u - sx * ex) < 2.4) & (w > 9.5) & ~eye, skin * 0.8, 0)
        put((np.abs(v - (ey - 1.6)) < 0.45) & (np.abs(u - sx * ex) < 2.2) & (w > 9.5) & ~eye, skin * (0.7 if wid in OLD else 0.85), 0)
        # The brows, a band over each eye in their own colour, rising a little to the outside.
        by = ey + 3.1 + (0.5 if wid == "master" else 0.0) + 0.12 * (np.abs(u) - ex)
        if wid in WOMEN:
            # (arched and thin; the upper lid's lashes a heavier line, a little past the eye's outer corner)
            by = ey + 3.0 + 0.7 * np.clip(1.0 - ((np.abs(u) - ex) / 3.2) ** 2, 0.0, 1.0)
            put((np.abs(v - (ey + 1.15)) < 0.55) & (np.abs(u - sx * (ex + 0.4 * sx)) < 2.7) & (w > 9.5) & ~eye, skin * 0.32, 0)
        put((np.abs(v - by) < (0.85 if wid == "master" else 0.45 if wid in WOMEN else 0.65)) & (np.abs(u - sx * (ex + 0.3 * sx)) < 3.0) & (w > 9.0), hexrgb(lk["brows"]), 2)
    # Depth (the lead's review: faces flat): the eyes set in a soft shade of their sockets, light on the nose's
    # ridge and the cheekbones, shade down the nose's sides and under it, under the lower lip and the cheekbones.
    for sx in (-1, 1):
        sock = (((u - sx * ex) / 3.6) ** 2 + ((v - ey - 0.3) / 2.6) ** 2 < 1.0) & (w > 8.5)
        put(sock & ~(((u - sx * ex) / 2.3) ** 2 + ((v - ey) / 1.3) ** 2 < 1.0) & (np.abs(v - (ey + 1.2)) >= 0.42), skin * 0.8, 0, 0.97 + 0.05 * noise)
        put((np.abs(u - sx * 8.2) < 2.4) & (np.abs(v - 0.6) < 1.1) & (w > 8.0), skin * 1.07, 0, 0.97 + 0.05 * noise)
        put((np.abs(u - sx * 1.9) < 0.7) & (v < 2.5) & (v > -4.2) & (w > 11.0), skin * 0.84, 0)
        put((np.abs(u - sx * 7.6) < 2.6) & (np.abs(v + 3.2) < 0.9) & (w > 7.0) & (w < 11.5), skin * 0.86, 0, 0.97 + 0.05 * noise)
    put((np.abs(u) < 0.9) & (v < 3.0) & (v > -4.0) & (w > 12.0), skin * 1.08, 0)
    put((np.abs(u) < 1.6) & (np.abs(v + 6.4) < 0.5) & (w > 10.5), skin * 0.72, 0)
    put((np.abs(u) < 2.2) & (np.abs(v + 11.3) < 0.45) & (w > 10.0), skin * 0.78, 0)
    if wid in OLD:
        # Lines: across the forehead, from the nose's wings down past the mouth, at the eyes' corners.
        for yy in (8.8, 10.6, 12.4):
            put((np.abs(v - yy - 0.02 * u * u * 0.1) < 0.35) & (np.abs(u) < 7.5) & (w > 9.0), skin * 0.72, 0)
        for sx in (-1, 1):
            put((np.abs((u - sx * 3.0) - sx * 0.5 * (-5.0 - v)) < 0.45) & (v < -5.0) & (v > -10.5) & (w > 10.5), skin * 0.7, 0)
            put((np.abs(v - ey - 0.8 * (np.abs(u) - ex - 3.0)) < 0.3) & (np.abs(u) > ex + 2.4) & (np.abs(u) < ex + 4.4) & (w > 7.0), skin * 0.72, 0)
    if wid == "scholar":
        put((np.abs(v - 9.6) < 0.3) & (np.abs(u) < 6.0) & (w > 10.0), skin * 0.82, 0)
    # What grows on him, where it is the outermost of him.
    hair_m = f["hair"] <= np.minimum(f["skin"], f["beard"]) + 0.35
    beard_m = (f["beard"] <= np.minimum(f["skin"], f["hair"]) + 0.35) & ~hair_m
    brow_m = f["brows"] <= f["skin"] + 0.3
    hc, bc, rc = hexrgb(lk["hair"]), hexrgb(lk["beard"]), hexrgb(lk["brows"])
    # (strands: each a stripe of a shade lighter or darker along the way the hair runs)
    strand = 0.86 + 0.24 * ((np.floor(u * 0.9 + 0.3 * v) % 3) / 2.0) * (0.7 + 0.3 * noise)
    put(hair_m, hc, 2, strand)
    if wid == "scholar":
        grey = (noise > 0.55) | (np.abs(u) > 12.0)
        put(hair_m & grey, hc * 1.6 + 0.1, 2, 0.9 + 0.15 * noise)
    # (strands combed down: soft stripes across, a shade darker in the beard's depth, not a speckle)
    bstrand = 0.88 + 0.16 * (np.floor(u * 0.8 + 0.15 * v) % 3) / 2.0 + 0.04 * noise
    put(beard_m, bc, 2, bstrand)
    if wid == "scholar":
        # Greying: the grey comes in at the chin and the jaw's corners, darker under the lip and at the cheeks.
        grey = np.clip((-v - 9.0) / 7.0, 0.0, 1.0) * 0.6 + np.clip((np.abs(u) - 7.0) / 4.0, 0.0, 1.0) * 0.4
        col[beard_m] = (np.asarray(bc)[None, :] * (0.8 + 0.45 * grey[beard_m])[:, None]) * bstrand[beard_m][:, None]
    if wid == "master":
        # The braid's plaits: chevrons down it (each plait laid over from the left, then from the right), a shade in
        # each crossing; and the copper ring.
        br = beard_m & (v < -21.0)
        ch = np.floor((v + 0.9 * np.abs(u - 0.0) + 21.0) / 2.4) % 2
        put(br & (ch == 0), bc * 0.86, 2)
        put(br & (np.abs(u) < 0.45) & (v < -23.0), bc * 0.74, 2)
        rcen = f["ring"]
        put(beard_m & (np.abs(v - rcen[1]) < 1.3), (0.72, 0.42, 0.2), 4)
    if wid == "braid":
        # The braid's plaits down her back: chevrons, a shade in each crossing, a band of the hair's own darker shade.
        br = hair_m & (v < -6.0) & (w < -12.0) & (np.abs(u) < 4.0)
        ch = np.floor((v + 0.9 * np.abs(u)) / 2.4) % 2
        put(br & (ch == 0), hc * 0.8, 2)
        put(br & (np.abs(v + 36.0) < 1.0), hc * 0.6, 2)
    if wid in WOMEN:
        # (the parting down the crown's middle, a dark line; the ends of loose hair a shade lighter)
        put(hair_m & (np.abs(u) < 0.6) & (v > 4.0) & (w > -6.0), hc * 0.6, 2)
    put(brow_m & ~hair_m, rc, 2, 0.85 + 0.25 * noise)
    return np.clip(col, 0, 1), knd


def _surface(D):
    occ = D <= 0.0
    shift = lambda a, d: np.roll(np.roll(np.roll(a, -d[0], 0), -d[1], 1), -d[2], 2)
    surf = np.zeros_like(occ)
    for ax in range(3):
        for dl in (-1, 1):
            dd = [0, 0, 0]
            dd[ax] = dl
            surf |= occ & ~shift(occ, dd)
    ao = np.zeros(occ.shape, np.int64)
    for fi, (fn, ua, va) in enumerate(AO_FACES):
        open_face = ~shift(occ, fn)
        for c in range(4):
            du = [0, 0, 0]
            du[ua] = 1 if c & 1 else -1
            dv = [0, 0, 0]
            dv[va] = 1 if c & 2 else -1
            a1 = shift(occ, (fn[0] + du[0], fn[1] + du[1], fn[2] + du[2]))
            b1 = shift(occ, (fn[0] + dv[0], fn[1] + dv[1], fn[2] + dv[2]))
            c1 = shift(occ, (fn[0] + du[0] + dv[0], fn[1] + du[1] + dv[1], fn[2] + du[2] + dv[2]))
            ao |= np.where(surf & open_face & (a1 | b1 | c1), 1 << (fi * 4 + c), 0)
    return occ, surf, ao


def _par(u, v, w, n):
    """The head's voxel each surface cell lies on: out along its way to the last of the head's voxels."""
    q = np.stack([np.clip(u, -HX + 0.01, HX - 0.01), np.clip(v, -HY + 0.01, HY - 0.01), np.clip(w, -HZ + 0.01, HZ - 0.01)], 1)
    last = q.copy()
    alive = np.ones(q.shape[0], bool)
    for st in range(1, 40):
        r = q + n * 0.5 * st
        inb = (np.abs(r[:, 0]) < HX) & (np.abs(r[:, 1]) < HY) & (np.abs(r[:, 2]) < HZ) & alive
        last[inb] = r[inb]
        alive &= inb
    par = np.stack([((last[:, 0] + HX) // RES), ((last[:, 1] + HY) // RES), ((last[:, 2] + HZ) // RES)], 1).astype(int)
    par[:, 0] = np.clip(par[:, 0], 0, GX - 1)
    par[:, 1] = np.clip(par[:, 1], 0, GY - 1)
    par[:, 2] = np.clip(par[:, 2], 0, GZ - 1)
    return par


def head(wid, ident):
    fn = FACES[wid]
    xs = np.arange(-31, 31) + 0.5
    ys = np.arange(-int(HY) - 36, 33) + 0.5
    zs = np.arange(-24, 27) + 0.5
    U, V, W = np.meshgrid(xs, ys, zs, indexing="ij")
    f = fn(U, V, W)
    total = lambda fv: np.minimum(np.minimum(fv["skin"], fv["hair"]), np.minimum(fv["beard"], fv["brows"]))
    D = total(f)
    # (Below the head's box only what hangs from his chin: a beard.)
    # (A woman's hair too, behind and beside the neck: never in front of the throat.)
    hangs = f["beard"] if wid not in WOMEN else np.minimum(f["beard"], np.where(W < 3.0, f["hair"], 1e9))
    D = np.where((V < -HY) & (hangs > f["skin"]), np.maximum(D, 1.0), D)
    occ, surf, ao = _surface(D)
    idx = np.argwhere(surf)
    u, v, w = U[surf], V[surf], W[surf]
    e = 0.3

    def tot_at(a, b, c):
        return total(fn(a, b, c))
    nrm = np.stack([tot_at(u + e, v, w) - tot_at(u - e, v, w), tot_at(u, v + e, w) - tot_at(u, v - e, w), tot_at(u, v, w + e) - tot_at(u, v, w - e)], 1)
    nrm /= np.maximum(np.linalg.norm(nrm, axis=1, keepdims=True), 1e-9)
    iu, iv, iw = np.floor(np.abs(u)).astype(np.int64), np.floor(v).astype(np.int64), np.floor(w).astype(np.int64)
    hh = (iu * 73856093) ^ (iv * 19349663) ^ (iw * 83492791) ^ 5
    hh = (hh ^ (hh >> 13)) * 1274126177
    noise = ((hh ^ (hh >> 16)) & 0xFFFF).astype(np.float64) / 65536.0
    fs = {k: (val[surf] if isinstance(val, np.ndarray) else val) for k, val in f.items()}
    col, knd = colours(wid, fs, u, v, w, ident["skin_hex"], noise)
    par = _par(u, v, w, nrm)
    rgb = ((col[:, 0] * 255).astype(int) << 16) | ((col[:, 1] * 255).astype(int) << 8) | (col[:, 2] * 255).astype(int)
    aos = ao[surf]
    cells = []
    for i in range(idx.shape[0]):
        cells.append([int(round(u[i] - 0.5 + HX)), int(round(v[i] - 0.5 + HY)), int(round(w[i] - 0.5 + HZ)), 0, 0, 1.0,
                      int(par[i, 0]), int(par[i, 1]), int(par[i, 2]), int(aos[i]), int(rgb[i]), int(knd[i])])
    # The head's voxels wholly inside its skin (drawn as they are, seen only through a wound).
    keep = []
    sk = lambda a, b, c: fn(a, b, c)["skin"]
    for cx in range(GX):
        for cy in range(GY):
            for cz in range(GZ):
                pts = np.array([[cx * RES + a - HX + 0.5, cy * RES + b - HY + 0.5, cz * RES + c - HZ + 0.5] for a in range(RES) for b in range(RES) for c in range(RES)])
                if (sk(pts[:, 0], pts[:, 1], pts[:, 2]) <= -0.6).all():
                    keep.append([cx, cy, cz])
    return {"res": RES, "grid": [GX, GY, GZ], "eye": [0.0, EYE[wid][1]], "cells": cells, "keep": keep, "giant": "wizard_" + wid}, f


def hat(wid, ident, skin_fn):
    """The tall pointed hat: a brim round the head at the brow's top, a crown fitted round the skull, and a cone up
    from it to the point, bent back (and the scholar's folding over at the top). Hollow where his head is: its cells
    are its outside and the brim's underside, each with its role (0 felt, 1 band, 2 brim edge)."""
    H = ident["hat"]
    to = lambda m: m / HF
    xs = np.arange(-32, 32) + 0.5
    ys = np.arange(-2, 100) + 0.5
    zs = np.arange(-40, 32) + 0.5
    U, V, W = np.meshgrid(xs, ys, zs, indexing="ij")
    brim_y = 6.6
    base = max(to(H["base"]), 14.6)
    height = to(H["height"])
    # The axis of the cone: up from the crown, bent back, the scholar's folding over forward at its top.
    n = 24
    pts, radii = [], []
    for i in range(n + 1):
        t = i / float(n)
        y = brim_y + height * t
        z = -1.4 - to(H["bend"]) * t * t
        dro = to(H["droop"])
        if dro > 0.0 and t > 0.62:
            s = (t - 0.62) / 0.38
            y = brim_y + height * 0.62 + height * 0.38 * math.sin(s * math.pi * 0.5) * 0.55
            z = z + dro * 0.0 - dro * s * s * 1.2
        pts.append((0.0, y, z))
        radii.append(base * (1.0 - t) ** 0.85 + 0.9 * t)
    cone = chain(U, V, W, pts, radii)
    # The crown fitted round his head (a felt's thickness out from it), so no head nor hair shows through the hat.
    head_sdf = skin_fn(U, V, W)
    cone = np.minimum(cone, head_sdf - 1.6)
    cone = np.maximum(cone, brim_y - V)
    brim_r = to(H["brim"])
    q = np.sqrt((U / brim_r) ** 2 + ((W + 1.4) / (brim_r * 0.94)) ** 2)
    # (the brim a shade up at its rim, as felt holds)
    brim = np.maximum((q - 1.0) * brim_r, np.abs(V - (brim_y + 0.6 + 1.6 * np.clip(q - 0.55, 0, None) ** 2)) - 1.1)
    D = np.minimum(cone, brim)
    # Hollow for his head (the skull and the hair under the crown).
    D = np.maximum(D, -(head_sdf - 0.6))
    occ, surf, ao = _surface(D)
    idx = np.argwhere(surf)
    u, v, w = U[surf], V[surf], W[surf]
    role = np.zeros(u.shape[0], np.int64)
    band = (v > brim_y + 1.2) & (v < brim_y + 4.6) & (cone[surf] < 0.8) & (np.sqrt(u * u + (w + 1.4) ** 2) < base + 1.5)
    role[band] = 1
    qs = q[surf]
    role[(qs > 0.95) & (brim[surf] < 0.8) & ~band] = 2
    # The hat's own shade: a crease where the cone bends, the felt's grain.
    iu, iv, iw = np.floor(np.abs(u)).astype(np.int64), np.floor(v).astype(np.int64), np.floor(w).astype(np.int64)
    hh = (iu * 73856093) ^ (iv * 19349663) ^ (iw * 83492791) ^ 11
    hh = (hh ^ (hh >> 13)) * 1274126177
    noise = ((hh ^ (hh >> 16)) & 0xFFFF).astype(np.float64) / 65536.0
    shade = 0.94 + 0.1 * noise
    under = (np.abs(v - brim_y) < 2.6) & (brim[surf] < 0.8) & (qs < 0.93) & (v < brim_y + 0.8)
    shade[under] *= 0.7
    cells = []
    aos = ao[surf]
    for i in range(idx.shape[0]):
        cells.append([int(round(u[i] - 0.5 + HX)), int(round(v[i] - 0.5 + HY)), int(round(w[i] - 0.5 + HZ)), int(role[i]), round(float(shade[i]), 3), int(aos[i])])
    # Its plates (Fighter._add_armor on the head): each coarse cell of the head grid one of its cells lies in.
    # (Only round his head, up to a little over its box: above that the cone is nothing a blow can meet.)
    plates = sorted({(int((c[0]) // RES), int((c[1]) // RES), int((c[2]) // RES)) for c in cells if c[1] <= GY * RES + 2})
    top = float(v.max())
    return {"cells": cells, "plates": [list(p) for p in plates], "top": round(top + HY, 2), "brim_y": round(brim_y + HY, 2)}


def main(out_dir, which=None):
    ids = json.load(open(IDS))
    for wid in which or ids["order"]:
        ident = ids["identities"][wid] if wid in ids["identities"] else EXTRA[wid]
        data, f = head(wid, ident)
        data["hat"] = hat(wid, ident, lambda a, b, c, fn=FACES[wid]: np.minimum(fn(a, b, c)["skin"], fn(a, b, c)["hair"]))
        path = os.path.join(out_dir, "fine_head_wizard_%s.json" % wid)
        with open(path, "w") as fh:
            json.dump(data, fh, separators=(",", ":"))
        print(wid, len(data["cells"]), "cells", len(data["keep"]), "kept,", len(data["hat"]["cells"]), "hat cells", len(data["hat"]["plates"]), "plates ->", path, flush=True)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "data", sys.argv[2:] or None)
