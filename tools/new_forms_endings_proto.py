#!/usr/bin/env python3
"""docs/DESIGN.md "שלוש צורות חדשות: סימן, קשירה, מסלול" (סמלי הסיום): a prototype of the ending (tail) rules, existing 8 + proposed mark/tether/orbit, on synthetic hand-drawn tails.
Coordinates: y UP (math). The glyph is a unit-ish box centred at (0,0.5) with diag ~1.4; caster at (0,-3)."""
import math, random, sys
import numpy as np

T = dict(straight=0.85, bow=0.12, tail_min=0.22, wall_angle=20, wall_frac=0.6, cone=30, tail_bend=25, tail_curve=17,
         imbue_turn=120, imbue_aim=50, imbue_size=0.8, nova_sweep=270, nova_enclose=0.8, nova_round=0.3,
         mark_turn=90, mark_dip_cone=60, mark_rise=20, mark_ratio=0.3, mark_size=0.8,
         teth_sweep=300, teth_loop_min=0.12, teth_loop_max=0.8, teth_loop_aspect=0.55, teth_tip=0.7,
         orb_sweep=300, orb_aspect=0.5, orb_width=0.7, orb_below=0.25, orb_enclose=0.4)
GLYPH = np.array([[0.5, 1.0], [-0.5, 1.0], [-0.5, 0.0], [0.5, 0.0]])  # a C-ish open square, ends bottom-right
def dens(p, n=200):
    p = np.asarray(p, float); seg = np.linalg.norm(np.diff(p, axis=0), axis=1); s = np.concatenate([[0], np.cumsum(seg)])
    t = np.linspace(0, s[-1], n); return np.stack([np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], 1)
G = dens(GLYPH)
GMIN, GMAX = G.min(0), G.max(0); GDIAG = float(np.linalg.norm(GMAX - GMIN)); GW = GMAX[0] - GMIN[0]; GH = GMAX[1] - GMIN[1]
GC = (GMIN + GMAX) / 2; CASTER = np.array([0.0, -3.0])

def ang(v): return math.degrees(math.atan2(v[1], v[0]))
def turn(a, b): d = (ang(b) - ang(a) + 180) % 360 - 180; return abs(d)
def arclen(p): return float(np.linalg.norm(np.diff(p, axis=0), axis=1).sum())
def bow(p):
    ab = p[-1] - p[0]; l = np.linalg.norm(ab)
    if l < 1e-9: return 1e9
    n = np.array([-ab[1], ab[0]]) / l; return float(np.abs((p - p[0]) @ n).max() / l)
def sweep(p, c):
    a = np.unwrap(np.arctan2(p[:, 1] - c[1], p[:, 0] - c[0])); return abs(math.degrees(a[-1] - a[0]))
def inpoly(pt, poly):
    x, y = pt; ins = False; n = len(poly)
    for i in range(n):
        x1, y1 = poly[i]; x2, y2 = poly[(i + 1) % n]
        if (y1 > y) != (y2 > y) and x < (x2 - x1) * (y - y1) / (y2 - y1 + 1e-12) + x1: ins = not ins
    return ins
def enclosed(loop): return np.mean([inpoly(q, loop) for q in G[::5]])
def bend(p):
    # sharpest inner corner over chords of 15% length
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]); L = s[-1]; span = 0.15 * L; m = 0
    for i in range(len(p)):
        if s[i] < span or s[i] > L - span: continue
        a = p[np.searchsorted(s, s[i] - span)]; b = p[min(len(p) - 1, np.searchsorted(s, s[i] + span))]
        m = max(m, turn(p[i] - a, b - p[i]))
    return m
def half_bend(p):
    h = len(p) // 2; return turn(p[h] - p[0], p[-1] - p[h])

def loop_split(p, need):
    """Last closed loop: walk back from the end accumulating turning; returns index where the loop starts or -1."""
    d = np.diff(p, axis=0); a = np.unwrap(np.arctan2(d[:, 1], d[:, 0])); tot = 0
    for k in range(len(a) - 1, 0, -1):
        tot = abs(math.degrees(a[-1] - a[k - 1]))
        if tot >= need: return k - 1
    return -1

def classify(tail):
    tail = dens(tail, 120)
    arc = arclen(tail); chord = tail[-1] - tail[0]
    if arc < 1e-6: return "burst"
    # nova: a loop around the glyph
    if sweep(tail, GC) >= T["nova_sweep"]:
        r = np.linalg.norm(tail[len(tail) // 5:] - tail[len(tail) // 5:].mean(0), axis=1)
        if (r.max() - r.min()) / r.mean() <= T["nova_round"] and enclosed(tail) >= T["nova_enclose"]: return "nova"
    # orbit: a flat closed ring below the glyph
    k = loop_split(tail, T["orb_sweep"])
    if k >= 0:
        ring = tail[k:]; mn, mx = ring.min(0), ring.max(0); w, h = mx - mn
        c = (mn + mx) / 2
        if w >= T["orb_width"] * GDIAG and h / w <= T["orb_aspect"] and c[1] <= GC[1] - T["orb_below"] * GH and enclosed(ring) <= T["orb_enclose"]:
            return "orbit"
    # tether: a straight lead, then a small round loop at its tip
    k = loop_split(tail, T["teth_sweep"])
    if k > 3:
        lead = tail[:k + 1]; loop = tail[k:]
        core = lead[:max(3, int(0.85 * len(lead)))]  # the pen turns into the loop at the lead's end
        L = np.linalg.norm(lead[-1] - lead[0]); mn, mx = loop.min(0), loop.max(0); dl = float((mx - mn).max())
        wl, hl = mx - mn; asp = min(wl, hl) / max(wl, hl, 1e-9)
        if (L >= T["tail_min"] * GDIAG and np.linalg.norm(core[-1] - core[0]) / max(arclen(core), 1e-9) >= T["straight"] and bow(core) <= T["bow"]
                and T["teth_loop_min"] * GDIAG <= dl <= T["teth_loop_max"] * L and asp >= T["teth_loop_aspect"]
                and np.linalg.norm(loop.mean(0) - lead[0]) >= T["teth_tip"] * L):
            return "tether"
    # two-leg marks: imbue (hook back to the caster) and mark (tick: dip, then rise)
    d0 = tail[min(len(tail) - 1, max(2, len(tail) // 5))] - tail[0]
    if np.linalg.norm(d0) > 1e-6:
        apex = int(np.argmax((tail - tail[0]) @ (d0 / np.linalg.norm(d0))))
        # for the tick the extreme along the first direction is the dip's bottom
        if 0 < apex < len(tail) - 2:
            a_vec = tail[apex] - tail[0]; b_vec = tail[-1] - tail[apex]
            legs = bow(tail[:apex + 1]) <= 2 * T["bow"] and bow(tail[apex:]) <= 2 * T["bow"]
            mn, mx = tail.min(0), tail.max(0); small = np.linalg.norm(mx - mn) <= T["imbue_size"] * GDIAG
            tr = turn(a_vec, b_vec)
            if small and legs and tr >= T["imbue_turn"] and np.linalg.norm(b_vec) >= T["tail_min"] * GDIAG * 0.8 and np.linalg.norm(a_vec) >= 0.08 * GDIAG:
                if turn(b_vec, CASTER - tail[apex]) <= T["imbue_aim"]: return "imbue"
            dip_down = turn(a_vec, np.array([0, -1])) <= T["mark_dip_cone"]
            rises = ang(b_vec) >= T["mark_rise"] and ang(b_vec) <= 180 - T["mark_rise"]
            if (small and legs and tr >= T["mark_turn"] and dip_down and rises and np.linalg.norm(a_vec) >= T["mark_ratio"] * np.linalg.norm(b_vec)
                    and np.linalg.norm(a_vec) >= 0.08 * GDIAG and np.linalg.norm(b_vec) >= T["tail_min"] * GDIAG):
                return "mark"
    # straight flicks
    straight = np.linalg.norm(chord) / arc
    if straight < T["straight"] or bow(tail) > T["bow"] or bend(tail) >= T["tail_bend"] or half_bend(tail) >= T["tail_curve"]:
        return "burst"
    L = np.linalg.norm(chord); a = ang(chord)
    if L < T["tail_min"] * GDIAG: return "burst"
    if abs(a) <= T["wall_angle"] or abs(a) >= 180 - T["wall_angle"]:
        return "wall" if L >= T["wall_frac"] * GW else "burst"
    if abs(a + 90) <= T["cone"]: return "rune"
    if abs(a - 90) <= T["cone"]: return "raise"
    return "bolt"

def read(tail):
    """The cut search, reduced: the whole tail if it is an ending, else the tail after its sharpest corner (the part
    before it joins the glyph, as a dip or a wobble does in Recognizer._final_part)."""
    c = classify(tail)
    if c != "burst": return c
    p = dens(tail, 120); best, bi = 0, -1
    for i in range(6, len(p) - 6):
        t = turn(p[i] - p[i - 6], p[i + 6] - p[i])
        if t > best: best, bi = t, i
    if best >= 30 and bi > 0: return classify(p[bi:])
    return c

# ---------- synthetic hand ----------
END = GLYPH[-1]
def jitter(p, rng, amp):
    p = dens(p, 120); n = len(p)
    w = np.cumsum(rng.normal(0, 1, (n, 2)), 0); w -= np.linspace(0, 1, n)[:, None] * w[-1]  # bridge: wobble, same ends
    return p + amp * w / max(1e-9, np.abs(w).max())
def P(a_deg, L): return np.array([math.cos(math.radians(a_deg)), math.sin(math.radians(a_deg))]) * L
def gen(kind, rng):
    s = END.copy(); g = GDIAG
    if kind == "bolt":
        a = rng.choice([rng.uniform(25, 60), rng.uniform(120, 155), rng.uniform(-60, -25)]); return [s, s + P(a, g * rng.uniform(0.3, 0.6))]
    if kind == "wall":
        a = rng.uniform(-12, 12) + rng.choice([0, 180]); return [s, s + P(a, g * rng.uniform(0.6, 0.9))]
    if kind == "rune": return [s, s + P(-90 + rng.uniform(-20, 20), g * rng.uniform(0.3, 0.55))]
    if kind == "raise": return [s, s + P(90 + rng.uniform(-20, 20), g * rng.uniform(0.3, 0.55))]
    if kind == "raise_dip":   # a raise with a small anticipation dip (must stay raise)
        d = g * rng.uniform(0.03, 0.08); a = s + P(-90 + rng.uniform(-30, 30), d); return [s, a, a + P(90 + rng.uniform(-15, 15), g * rng.uniform(0.35, 0.55))]
    if kind == "imbue":
        a = rng.uniform(30, 150); o = s + P(a, g * rng.uniform(0.25, 0.4)); back = ang(CASTER - o) + rng.uniform(-25, 25)
        return [s, o, o + P(back, g * rng.uniform(0.25, 0.4))]
    if kind == "mark":
        R = g * rng.uniform(0.3, 0.5); d = s + P(-90 + rng.uniform(-35, 35), R * rng.uniform(0.4, 0.7)); a = rng.choice([rng.uniform(35, 75), rng.uniform(105, 145)])
        return [s, d, d + P(a, R)]
    if kind == "tether":
        a = rng.uniform(-60, 80); L = g * rng.uniform(0.3, 0.55); tip = s + P(a, L); r = g * rng.uniform(0.07, 0.14); sgn = rng.choice([-1, 1])
        # loop at the tip: continue forward, swing round and cross the lead
        c = tip + P(a + 90 * sgn, r); t0 = math.radians(a - 90 * sgn)
        loop = [c + r * np.array([math.cos(t0 + sgn * t), math.sin(t0 + sgn * t)]) for t in np.linspace(0, math.radians(rng.uniform(330, 400)), 30)]
        return [s, tip] + loop
    if kind == "orbit":
        cx = GC[0] + rng.uniform(-0.15, 0.15); cy = GMIN[1] - rng.uniform(0.0, 0.25); w = GDIAG * rng.uniform(0.8, 1.1) / 2; h = w * rng.uniform(0.25, 0.42)
        sgn = rng.choice([-1, 1]); t0 = math.atan2((s[1] - cy) / h, (s[0] - cx) / w)
        ring = [np.array([cx + w * math.cos(t0 + sgn * t), cy + h * math.sin(t0 + sgn * t)]) for t in np.linspace(0, math.radians(rng.uniform(340, 400)), 50)]
        return [s] + ring
    if kind == "nova":
        r = GDIAG * rng.uniform(0.62, 0.8); t0 = math.atan2(s[1] - GC[1], s[0] - GC[0]); sgn = rng.choice([-1, 1])
        return [s] + [GC + r * np.array([math.cos(t0 + sgn * t), math.sin(t0 + sgn * t)]) for t in np.linspace(0.2, math.radians(rng.uniform(380, 410)), 50)]
    raise ValueError(kind)

if __name__ == "__main__":
    rng = np.random.default_rng(7)
    kinds = ["bolt", "wall", "rune", "raise", "raise_dip", "imbue", "nova", "mark", "tether", "orbit"]
    N = int(sys.argv[1]) if len(sys.argv) > 1 else 300
    labels = ["bolt", "wall", "rune", "raise", "imbue", "nova", "mark", "tether", "orbit", "burst"]
    print("%-10s" % "drawn", " ".join("%6s" % l for l in labels), "  correct")
    for k in kinds:
        cnt = {l: 0 for l in labels}
        for i in range(N):
            p = np.array(gen(k, rng), float); amp = arclen(dens(p)) * rng.uniform(0.01, 0.04)
            cnt[read(jitter(p, rng, amp))] += 1
        want = "raise" if k == "raise_dip" else k
        print("%-10s" % k, " ".join("%6d" % cnt[l] for l in labels), "  %.1f%%" % (100 * cnt[want] / N))
