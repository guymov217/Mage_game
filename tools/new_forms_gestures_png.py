#!/usr/bin/env python3
import math, numpy as np, matplotlib
# docs/DESIGN.md "שלוש צורות חדשות": draws the 8 endings and the 3 new ones (the last 20% of the stroke) for Guy.
# Usage: python3 tools/new_forms_gestures_png.py out.png  (rows 1-2: the endings; row 3: neighbours; row 4: after a down-ending
# stroke, and the academy card of the four loops at the end of a stroke; row 5: fix round 2 - loops before the endings,
# two loops at the lasso tip, a long pause, a steep tick against a Raise wind-up, the flat Nova)
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import FancyArrowPatch, Rectangle, Ellipse
import sys
OUT = sys.argv[1]
PROTO_TEXT = ("Grey: the symbol (here the C).\nBlue: an existing ending.\nGold: a new ending.\nArrow: where the pen ends.\n\n"
              "Prototype (fix round 2), 200 synthetic\nstrokes per case after the real symbols:\n"
              "natural ticks 84-90%, after a down end\nwith a pause 99%, loops then tick 94%,\n"
              "lassos 89-92%, orbit 98%, flat Nova\n99% (was 65%). Old endings 70-100%\nin the same model.\n"
              "Gate: 95% PER SYMBOL on recorded\nstrokes; spiral and Z are named cases.\n"
              "Row 3: neighbours. Row 4: after a\nstroke that ends DOWN, and the four\nloops at the end. Row 5: round 2.")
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
d = S + P(-62, 0.28); tails["mark"] = seg(S, d, d + P(55, 0.55))
tip = S + P(25, 0.75); u = np.array([math.cos(math.radians(25)), math.sin(math.radians(25))]); v = np.array([-u[1], u[0]])
tt = np.linspace(-math.pi / 2, -math.pi / 2 + math.radians(370), 60)
lp = np.array([tip + u * 0.2 * (1 + np.sin(t)) + v * 0.11 * np.cos(t) for t in tt])   # a quick-mouse teardrop
tails["tether"] = np.vstack([seg(S, tip), lp])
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
 ("mark", "NEW  Mark", "tick: dip clearly DOWN, rise up\n(either side; dip ~half the rise)", True),
 ("tether", "NEW  Tether", "lasso: a flick, then a small\nloop at its tip (round or teardrop)", True),
 ("orbit", "NEW  Orbit", "flat ring UNDER the symbol\n(a planet's ring)", True),
]
fig = plt.figure(figsize=(22, 21.6), facecolor="#14161d")
fig.suptitle("ORDAN endings: what follows the symbol decides the form.  The 8 existing + 3 new (gold).",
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
        ax.text(-1.25, -0.8, "corner = the lowest point\nturn 60-150\u00b0, rise 25-80\u00b0", color=col, fontsize=11)
    if key == "tether":
        ax.text(-1.25, -0.75, "lead starts at a corner,\na stop or a speed-up;\nloop <= 0.45 x the glyph", color=col, fontsize=11)
    if key == "orbit":
        ax.text(-1.25, -1.36, "flat (h <= 0.5 w),\nwide (>= 0.75 x glyph)", color=col, fontsize=11)
    ax.set_title(title, color=col if new else "#e6e6e6", fontsize=17, pad=6, fontweight="bold" if new else "normal")
    ax.text(0.03, 0.97, sub, transform=ax.transAxes, va="top", color="#d0d4de", fontsize=12)
gs = fig.add_gridspec(5, 6, left=0.015, right=0.985, top=0.955, bottom=0.012, hspace=0.25, wspace=0.06)
slots = [(0, 0), (0, 1), (0, 2), (0, 3), (0, 4), (0, 5), (1, 0), (1, 1)]
for (key, title, sub, new), (r, cc) in zip(INFO[:8], slots):
    panel(fig.add_subplot(gs[r, cc]), key, title, sub, new)
for (key, title, sub, new), cc in zip(INFO[8:], [2, 3, 4]):
    panel(fig.add_subplot(gs[1, cc]), key, title, sub, new)
ax = fig.add_subplot(gs[1, 5]); ax.set_facecolor("#14161d"); ax.axis("off")
ax.text(0.02, 0.97, PROTO_TEXT, color="#e6e6e6", fontsize=12, va="top")
# row 3: the neighbours each new gesture must not be mistaken for
def mini(ax, segs, title, sub, ok, glyph=None, dots=()):
    ax.set_facecolor("#1d2029"); ax.set_xlim(-1.35, 1.45); ax.set_ylim(-1.45, 1.75); ax.set_aspect("equal"); ax.set_xticks([]); ax.set_yticks([])
    for sp in ax.spines.values(): sp.set_color("#3a3f4c")
    g = GL if glyph is None else glyph
    ax.plot(g[:, 0], g[:, 1], color=GLC, lw=5, solid_capstyle="round")
    for tl, col in segs:
        ax.plot(tl[:, 0], tl[:, 1], color=col, lw=5, solid_capstyle="round")
        a, b = tl[-4], tl[-1]; ax.add_patch(FancyArrowPatch(a, b + (b - a) * 0.8, arrowstyle="-|>", mutation_scale=30, color=col, lw=0))
    for p, col in dots:
        ax.plot(*p, "o", ms=16, mfc="none", mec=col, mew=3); ax.text(p[0] - 0.75, p[1] - 0.35, "pause", color=col, fontsize=12)
    ax.set_title(title, color="#e6e6e6", fontsize=15); ax.text(0.03, 0.97, sub, transform=ax.transAxes, va="top", color=ok, fontsize=12)
dd = S + P(-80, 0.06)
mini(fig.add_subplot(gs[2, 0]), [(seg(S, dd, dd + P(85, 0.6)), OLD)], "Raise with a wind-up", "dip < 0.3 x the rise, or straight\ndown then up (turn > 150\u00b0): RAISE", OLD)
mini(fig.add_subplot(gs[2, 1]), [(tails["mark"], NEW)], "Mark", "dip >= 0.3 x the rise,\nthen a leaning rise: MARK", NEW)
o2 = S + P(15, 0.5)
mini(fig.add_subplot(gs[2, 2]), [(seg(S, o2, o2 + (CASTER - o2) / np.linalg.norm(CASTER - o2) * 0.5), OLD)], "Imbue vs Mark", "up then back DOWN to you:\nIMBUE (mirror of the tick)", OLD)
ml = arc(S + np.array([0.0, 0.12]), 0.1, 0.1, -90, 270)
mini(fig.add_subplot(gs[2, 3]), [(np.vstack([ml, seg(ml[-1], ml[-1] + P(30, 0.7))]), OLD)], "Loops, then a flick", "small loop BEFORE the flick:\nduration loops + BOLT", OLD)
mini(fig.add_subplot(gs[2, 4]), [(tails["tether"], NEW)], "Tether", "loop AFTER the flick,\nat its tip: TETHER", NEW)
mini(fig.add_subplot(gs[2, 5]), [(tails["nova"], OLD), (tails["orbit"], NEW)], "Nova vs Orbit", "round, around the symbol: NOVA\nflat, under it: ORBIT", "#e6e6e6")
# row 4: after a symbol that ends going DOWN (fire's M), and the four loops at the end of a stroke
MG = seg(np.array([-0.55, 0.0]), np.array([-0.45, 1.1]), np.array([0.0, 0.35]), np.array([0.45, 1.1]), np.array([0.55, 0.0]))
ME = MG[-1]
mt = ME + P(-60, 0.12); tick_m = seg(ME, mt, mt + P(50, 0.55))
mini(fig.add_subplot(gs[3, 0]), [(tick_m, NEW)], "Ends DOWN: pause, tick", "your symbol ended going DOWN\n(any symbol, any way drawn):\npause, then tick: MARK", NEW, glyph=MG, dots=[(ME, NEW)])
mini(fig.add_subplot(gs[3, 1]), [(seg(ME, ME + P(50, 0.7)), OLD)], "M, flick up", "no pause: stays BOLT\n(never a mark: no lost damage)", OLD, glyph=MG)
zl = arc(S + P(-90, 0.13), 0.13, 0.13, 90, 450)
mini(fig.add_subplot(gs[3, 2]), [(zl, OLD)], "Loop at the symbol's end", "no flick before it:\nduration loop on a BURST", OLD)
mini(fig.add_subplot(gs[3, 3]), [(tails["tether"], NEW)], "Flick + small loop", "<= 0.45 x the glyph,\nat the flick's tip: TETHER", NEW)
mini(fig.add_subplot(gs[3, 4]), [(tails["orbit"], NEW)], "Flat wide ring under", ">= 0.75 x the glyph, starts\njust under it: ORBIT", NEW)
mini(fig.add_subplot(gs[3, 5]), [(tails["nova"], OLD)], "Circle around", "holds the symbol:\nNOVA", OLD)
# row 5 (fix round 2): loops before the endings, two loops at the lasso tip, a long pause, a steep tick, the flat Nova
lp1 = arc(S + P(-90, 0.1), 0.1, 0.1, 90, 450); e1 = lp1[-1]; d5 = e1 + P(-62, 0.26)
mini(fig.add_subplot(gs[4, 0]), [(np.vstack([lp1, seg(e1, d5, d5 + P(55, 0.52))]), NEW)], "Loop, then tick", "duration loop, then tick:\nMARK, +0.5 s (the loop's\nclosing is the dip's cue)", NEW)
t2 = S + P(25, 0.6); tt2 = np.linspace(-math.pi / 2, -math.pi / 2 + math.radians(730), 90)
lp2 = np.array([t2 + (1 + 0.5 * (t - tt2[0]) / (4 * math.pi)) * (u * 0.13 * (1 + np.sin(t)) + v * 0.09 * np.cos(t)) for t in tt2])
mini(fig.add_subplot(gs[4, 1]), [(np.vstack([seg(S, t2), lp2]), NEW)], "Two loops at the tip", "TETHER + 1 duration loop\n(taught: loops go BEFORE\nthe flick)", NEW)
d6 = S + P(-62, 0.28)
mini(fig.add_subplot(gs[4, 2]), [(seg(S, d6, d6 + P(55, 0.55)), NEW)], "Long pause, then tick", "a pause of any length\n(0.12-1.2 s) is charge and\nthe cue: MARK, never a comma", NEW, dots=[(S, NEW)])
d7 = S + P(-60, 0.25)
mini(fig.add_subplot(gs[4, 3]), [(seg(S, d7, d7 + P(76, 0.6)), NEW)], "Steep tick", "leaning dip + rise 76\u00b0\n(turn ~136\u00b0): MARK", NEW)
d8 = S + P(-92, 0.2)
mini(fig.add_subplot(gs[4, 4]), [(seg(S, d8, d8 + P(84, 0.62)), OLD)], "Raise wind-up", "straight down, straight up\n(turn ~176\u00b0): RAISE", OLD)
FL = np.stack([np.linspace(-0.6, 0.6, 60), 0.5 + 0.13 * np.sin(np.linspace(0, 4 * math.pi, 60))], 1)
fn = arc((0.0, 0.5), 0.88, 0.42, -40, 330); fn = np.vstack([seg(FL[-1], fn[0], n=5), fn])
mini(fig.add_subplot(gs[4, 5]), [(fn, OLD)], "Flat Nova", "a flat ring AROUND a flat\nsymbol: NOVA (roundness of\nthe closing loop, own frame)", OLD, glyph=FL)
fig.savefig(OUT, dpi=80, facecolor=fig.get_facecolor())
print("ok", OUT)
