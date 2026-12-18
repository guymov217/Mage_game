#!/usr/bin/env python3
import math, numpy as np, matplotlib
# docs/DESIGN.md "שלוש צורות חדשות": draws the 8 endings and the 3 new ones (the last 20% of the stroke) for Guy.
# Usage: python3 tools/new_forms_gestures_png.py out.png
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, Rectangle, Ellipse
import sys
OUT = sys.argv[1]
# glyph: the telekinesis C, drawn from its top-right end round to its bottom-right end (where every ending starts)
t = np.linspace(math.radians(40), math.radians(320), 80)
GL = np.stack([0.5 * np.cos(t), 0.55 * np.sin(t) + 0.55], 1)
S = GL[-1]
def P(a, L): return np.array([math.cos(math.radians(a)), math.sin(math.radians(a))]) * L
def arc(c, rx, ry, a0, a1, n=60):
    tt = np.linspace(math.radians(a0), math.radians(a1), n); return np.stack([c[0] + rx * np.cos(tt), c[1] + ry * np.sin(tt)], 1)
def seg(*pts, n=20):
    out = [pts[0]]
    for a, b in zip(pts[:-1], pts[1:]):
        for k in range(1, n + 1): out.append(a + (b - a) * k / n)
    return np.array(out)
CASTER = np.array([0.0, -1.25])
tails = {}
tails["burst"] = None
tails["bolt"] = seg(S, S + P(40, 0.7))
tails["beam"] = seg(S, S + P(40, 0.7))
tails["wall"] = seg(S, S + P(180, 0.95))
nv = arc((0.0, 0.55), 0.95, 0.95, -60, 330); tails["nova"] = np.vstack([seg(S, nv[0], n=6), nv])
tails["rune"] = seg(S, S + P(-90, 0.65))
tails["raise"] = seg(S, S + P(90, 0.65))
o = S + P(15, 0.5); tails["imbue"] = seg(S, o, o + (CASTER - o) / np.linalg.norm(CASTER - o) * 0.5)
d = S + P(-70, 0.28); tails["mark"] = seg(S, d, d + P(55, 0.55))
tip = S + P(25, 0.75); c = tip + P(25 + 90, 0.16)
lp = arc(c, 0.16, 0.16, 25 - 90, 25 - 90 + 370); tails["tether"] = np.vstack([seg(S, tip), lp])
ring = arc((0.0, -0.32), 0.62, 0.2, 75, 75 - 375)
tails["orbit"] = np.vstack([seg(S, ring[0], n=8), ring])
INFO = [
 ("burst", "Burst", "no ending:\nrelease on the symbol", False),
 ("bolt", "Bolt (Lance)", "straight flick\ntoward the crosshair", False),
 ("beam", "Beam (Ray)", "bolt flick,\nthen hold still", False),
 ("wall", "Wall", "wide horizontal line", False),
 ("nova", "Nova", "closed round loop\nAROUND the symbol", False),
 ("rune", "Rune (Snare)", "sharp stab down", False),
 ("raise", "Raise (Rising)", "sharp lift up", False),
 ("imbue", "Imbue (Mantle)", "hook back DOWN\ntoward the caster", False),
 ("mark", "NEW  Mark", "tick: dip down,\nthen rise up (dip ~half the rise)", True),
 ("tether", "NEW  Tether", "lasso: straight lead,\nthen a small loop at its tip", True),
 ("orbit", "NEW  Orbit", "flat ring UNDER the symbol\n(a planet's ring)", True),
]
fig = plt.figure(figsize=(22, 13.2), facecolor="#14161d")
fig.suptitle("ORDAN endings: the last 20% of the stroke decides the form.  The 8 existing + 3 new (gold).",
             color="#f2f2f2", fontsize=20, y=0.985)
OLD, NEW, GLC = "#7ec8ff", "#ffd24a", "#8a8f9c"
def panel(ax, key, title, sub, new):
    ax.set_facecolor("#1d2029"); ax.set_xlim(-1.35, 1.45); ax.set_ylim(-1.45, 1.75); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for sp in ax.spines.values(): sp.set_color(NEW if new else "#3a3f4c"); sp.set_linewidth(4 if new else 1.2)
    ax.plot(GL[:, 0], GL[:, 1], color=GLC, lw=5, solid_capstyle="round")
    ax.plot(*GL[0], "o", color=GLC, ms=7)
    col = NEW if new else OLD
    tl = tails[key]
    if tl is None:
        ax.plot(*S, "o", color=col, ms=14); ax.annotate("release", S, (S[0] + 0.25, S[1] - 0.35), color=col, fontsize=12, arrowprops=dict(arrowstyle="->", color=col))
    else:
        ax.plot(tl[:, 0], tl[:, 1], color=col, lw=5, solid_capstyle="round")
        a, b = tl[-4], tl[-1]
        ax.add_patch(FancyArrowPatch(a, b + (b - a) * 0.8, arrowstyle="-|>", mutation_scale=34, color=col, lw=0))
    if key == "beam":
        e = tails["beam"][-1]; ax.add_patch(plt.Circle(e, 0.13, fill=False, ec=col, lw=2.5, ls="--")); ax.text(e[0] - 0.1, e[1] + 0.2, "hold", color=col, fontsize=12)
    if key == "imbue":
        ax.plot(*CASTER, marker="^", color="#c9c9c9", ms=13); ax.text(CASTER[0] + 0.12, CASTER[1] - 0.05, "caster", color="#c9c9c9", fontsize=11)
    if key == "mark":
        ax.text(d[0] - 0.75, d[1] - 0.25, "corner >= 90\u00b0", color=col, fontsize=11)
    if key == "tether":
        ax.text(-0.6, -0.55, "lead >= 0.22 x glyph diagonal", color=col, fontsize=11)
    if key == "orbit":
        ax.text(-1.25, -1.32, "flat (h <= 0.5 w), wide (>= 0.7 x glyph)", color=col, fontsize=11)
    ax.set_title(title, color=col if new else "#e6e6e6", fontsize=17, pad=6, fontweight="bold" if new else "normal")
    ax.text(0.03, 0.97, sub, transform=ax.transAxes, va="top", color="#d0d4de", fontsize=12)
gs = fig.add_gridspec(3, 6, left=0.015, right=0.985, top=0.93, bottom=0.02, hspace=0.25, wspace=0.06)
slots = [(0, 0), (0, 1), (0, 2), (0, 3), (0, 4), (0, 5), (1, 0), (1, 1)]
for (key, title, sub, new), (r, cc) in zip(INFO[:8], slots):
    panel(fig.add_subplot(gs[r, cc]), key, title, sub, new)
for (key, title, sub, new), cc in zip(INFO[8:], [2, 3, 4]):
    panel(fig.add_subplot(gs[1, cc]), key, title, sub, new)
ax = fig.add_subplot(gs[1, 5]); ax.set_facecolor("#14161d"); ax.axis("off")
ax.text(0.02, 0.95, "Grey: the symbol (here the C).\nBlue: an existing ending.\nGold: a new ending.\nArrow: where the pen ends.\nThe foe reads all of it in the\nworld trace: a tick, a lasso\nand a flat ring do not look\nlike any of the eight.\n\nPrototype, 400 synthetic hand\nstrokes each: mark 99.5%,\ntether 96.2%, orbit 99.5% read\nright; no old ending was ever\nread as a new one.\nBottom row: neighbours to\nnever be mistaken for.", color="#e6e6e6", fontsize=13, va="top")
# row 3: the neighbours each new gesture must not be mistaken for
def mini(ax, segs, title, sub, ok):
    ax.set_facecolor("#1d2029"); ax.set_xlim(-1.35, 1.45); ax.set_ylim(-1.45, 1.75); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for sp in ax.spines.values(): sp.set_color("#3a3f4c")
    ax.plot(GL[:, 0], GL[:, 1], color=GLC, lw=5, solid_capstyle="round")
    for tl, col in segs:
        ax.plot(tl[:, 0], tl[:, 1], color=col, lw=5, solid_capstyle="round")
        a, b = tl[-4], tl[-1]; ax.add_patch(FancyArrowPatch(a, b + (b - a) * 0.8, arrowstyle="-|>", mutation_scale=30, color=col, lw=0))
    ax.set_title(title, color="#e6e6e6", fontsize=15); ax.text(0.03, 0.97, sub, transform=ax.transAxes, va="top", color=ok, fontsize=12)
dd = S + P(-80, 0.06)
mini(fig.add_subplot(gs[2, 0]), [(seg(S, dd, dd + P(85, 0.6)), OLD)], "Raise with a tiny dip", "dip < 0.3 x the rise:\nstill RAISE", OLD)
mini(fig.add_subplot(gs[2, 1]), [(tails["mark"], NEW)], "Mark", "dip >= 0.3 x the rise,\nthen it rises: MARK", NEW)
o2 = S + P(15, 0.5)
mini(fig.add_subplot(gs[2, 2]), [(seg(S, o2, o2 + (CASTER - o2) / np.linalg.norm(CASTER - o2) * 0.5), OLD)], "Imbue vs Mark", "up then back DOWN to you:\nIMBUE (mirror of the tick)", OLD)
ml = arc(S + np.array([0.0, 0.12]), 0.1, 0.1, -90, 270)
mini(fig.add_subplot(gs[2, 3]), [(np.vstack([ml, seg(ml[-1], ml[-1] + P(30, 0.7))]), OLD)], "Loops, then a flick", "small loop BEFORE the flick:\nduration loops + BOLT", OLD)
mini(fig.add_subplot(gs[2, 4]), [(tails["tether"], NEW)], "Tether", "loop AFTER the flick,\nat its tip: TETHER", NEW)
mini(fig.add_subplot(gs[2, 5]), [(tails["nova"], OLD), (tails["orbit"], NEW)], "Nova vs Orbit", "round, around the symbol: NOVA\nflat, under it: ORBIT", "#e6e6e6")
fig.savefig(OUT, dpi=80, facecolor=fig.get_facecolor())
print("ok", OUT)
