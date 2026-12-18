#!/usr/bin/env python3
"""docs/DESIGN.md "שלוש צורות חדשות: סימן, קשירה, מסלול" (סמלי הסיום): a prototype of the ending rules (the existing
endings + mark / tether / orbit) and of the cut search that finds them, on synthetic hand strokes drawn AFTER the real
symbols of data/glyphs.json, with the thresholds read from data/tuning.json.

What it models: the stroke is a symbol (one of the 20 drawn variants of data/glyphs.json, hand-wobbled) and an ending.
The reader proposes cuts like Recognizer._final_part (corners in the second half, stops, a speed-up where a flick
starts, the fixed 20% cut, a lasso cut and a final-loop cut), reads the tail after each cut, scores the symbol before
it, and keeps the best reading: symbol score + ending.bias x cue, which must beat the whole part (a final small loop
stripped as a duration modifier) by ending.min_gain + (1 - cue) x ending.nocue_gain, as the recognizer does.
What it does not model: the real recognizer's shortlist of all 28 symbols ($Q here is the same greedy cloud match, but
only against the drawn symbol's first five templates), pen speed beyond one flag (a flick starts with a speed-up with
probability SPEEDUP_P), and the other 27 symbols competing. It is evidence for the rules, not for the real recognizer:
the recorded-stroke tests of the chapter are the gate.

Usage: python3 tools/new_forms_endings_proto.py [N per case, default 300] [mark_dip_kink_deg override]
Coordinates: y UP (math). The caster is below the symbol."""
import json, math, os, sys
import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
_TUN = json.load(open(os.path.join(ROOT, "data", "tuning.json")))
def tv(k): return _TUN[k]["value"]
T = dict(straight=0.85, bow=tv("ending.tail_max_bow"), tail_min=tv("ending.tail_min_frac"), wall_angle=20, wall_frac=0.6,
         cone=30, tail_bend=25, tail_curve=17, imbue_turn=120, imbue_aim=50, imbue_size=0.8,
         nova_sweep=270, nova_enclose=tv("ending.nova_enclose_frac"), nova_round=tv("ending.nova_roundness"),
         loop_max=tv("casting.loop_max_frac"), corner=tv("ending.corner_deg"), bias=tv("ending.bias"),
         min_gain=tv("ending.min_gain"), nocue=tv("ending.nocue_gain"), speed_w=tv("ending.speed_cue_weight"),
         lead_cue=tv("ending.lead_cue"), closing_cue=tv("ending.closing_cue"), q0=tv("casting.qscore_zero_rms"),
         dot_pause=tv("casting.dot_pause_min_s"), glyph_min=tv("quality.mixture_min"),
         mark_turn=tv("ending.mark_turn_min_deg"), mark_dip_cone=tv("ending.mark_dip_cone_deg"),
         mark_rise=tv("ending.mark_rise_min_deg"), mark_rise_max=tv("ending.mark_rise_max_deg"),
         mark_ratio=tv("ending.mark_dip_ratio"), mark_dip_max_ratio=tv("ending.mark_dip_max_ratio"),
         mark_dip_min=tv("ending.mark_dip_min_frac"), mark_dip_max=tv("ending.mark_dip_max_frac"),
         mark_size=tv("ending.mark_max_size_frac"), mark_kink=tv("ending.mark_dip_kink_deg"),
         teth_sweep=tv("ending.tether_loop_sweep_deg"), teth_loop_min=tv("ending.tether_loop_min_frac"),
         teth_loop_max=tv("ending.tether_loop_max_frac"), teth_loop_abs=tv("ending.tether_loop_max_abs_frac"),
         teth_aspect=tv("ending.tether_loop_min_aspect"), teth_tip=tv("ending.tether_tip_frac"),
         teth_core=tv("ending.tether_lead_core"),
         orb_sweep=tv("ending.orbit_sweep_deg"), orb_aspect=tv("ending.orbit_max_aspect"), orb_width=tv("ending.orbit_min_width_frac"),
         orb_below=tv("ending.orbit_below_frac"), orb_lead=tv("ending.orbit_lead_max_frac"), orb_enclose=tv("ending.orbit_max_enclose_frac"))
if len(sys.argv) > 2: T["mark_kink"] = float(sys.argv[2])
NOVA_ASPECT_MAX = 3.0   # proposed: nova roundness is measured in the symbol's frame, stretched by its aspect up to this
PRE_DIR_FRAC = 0.1   # the kink is measured against the symbol's last 0.1 diagonal
CUR_SYM_DOWN = False
CORNER_MARK = True   # the bottom-corner rule (a tick read from the cut at its corner); off = the rules without it
SPEEDUP_P = 0.7      # share of flicks that start faster than the symbol (the only speed the model knows)
_G = json.load(open(os.path.join(ROOT, "data", "glyphs.json")))["symbols"]
def _tpl(t): a = np.array(t, float).reshape(-1, 2); a[:, 1] = -a[:, 1]; return a     # y down -> y up
TEMPL = {s: [_tpl(t) for t in e["templates"]] for s, e in _G.items()}
def end_dir(s):
    t = TEMPL[s][0]; n = len(t); v = t[-1] - t[int(n * 0.88)]; return math.degrees(math.atan2(v[1], v[0]))
# symbols whose last 12% runs downward (more than 25 deg below the horizontal): a tick's dip can melt into it
DOWN = sorted(s for s in TEMPL if -155 <= end_dir(s) <= -25)
OTHER = sorted(s for s in TEMPL if s not in DOWN)
STRAIGHT_END = ["Z", "T", "plus", "two_bars", "Y", "horseshoe", "M"]
FLAT = ["wave", "infinity", "eye", "three_loops"]   # the four flattest symbols (box width / height 1.7-2.7)

# ---------------- geometry ----------------
def ang(v): return math.degrees(math.atan2(v[1], v[0]))
def turn(a, b): return abs((ang(b) - ang(a) + 180) % 360 - 180)
def cum(p): return np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))])
def arclen(p): return float(cum(p)[-1])
def dens(p, n=200):
    p = np.asarray(p, float); s = cum(p)
    if s[-1] < 1e-12: return np.repeat(p[:1], n, 0)
    t = np.linspace(0, s[-1], n); return np.stack([np.interp(t, s, p[:, 0]), np.interp(t, s, p[:, 1])], 1)
def bow(p):
    ab = p[-1] - p[0]; l = np.linalg.norm(ab)
    if l < 1e-9: return 1e9
    n = np.array([-ab[1], ab[0]]) / l; return float(np.abs((p - p[0]) @ n).max() / l)
def sweep(p, c):
    a = np.unwrap(np.arctan2(p[:, 1] - c[1], p[:, 0] - c[0])); return abs(math.degrees(a[-1] - a[0]))
def inpoly(pts, poly):
    x, y = pts[:, 0][:, None], pts[:, 1][:, None]; x1, y1 = poly[:, 0][None], poly[:, 1][None]
    x2, y2 = np.roll(poly[:, 0], -1)[None], np.roll(poly[:, 1], -1)[None]
    c = ((y1 > y) != (y2 > y)) & (x < (x2 - x1) * (y - y1) / (y2 - y1 + 1e-12) + x1)
    return (c.sum(1) % 2) == 1
def enclosed(loop, glyph): return float(np.mean(inpoly(glyph[::3], loop)))
def bend(p):
    s = cum(p); L = s[-1]; span = 0.15 * L; m = 0
    for i in range(len(p)):
        if s[i] < span or s[i] > L - span: continue
        a = p[np.searchsorted(s, s[i] - span)]; b = p[min(len(p) - 1, np.searchsorted(s, s[i] + span))]
        m = max(m, turn(p[i] - a, b - p[i]))
    return m
def half_bend(p): h = len(p) // 2; return turn(p[h] - p[0], p[-1] - p[h])
def final_loop(p, need):
    """Walk back from the end summing the (smoothed) tangent's turning; the index where it reaches `need` deg, or -1."""
    d = p[2:] - p[:-2]; a = np.unwrap(np.arctan2(d[:, 1], d[:, 0]))
    tot = np.abs(np.degrees(a[-1] - a)); k = np.nonzero(tot >= need)[0]
    return int(k[-1]) + 1 if len(k) else -1
def loop_start(p, need):
    """Where the final loop begins: from the point where its turning reaches `need`, back while the pen still curves."""
    k = final_loop(p, need)
    if k < 0: return -1
    d = p[2:] - p[:-2]; a = np.degrees(np.unwrap(np.arctan2(d[:, 1], d[:, 0])))
    j = min(k, len(a) - 1)
    while j > 4 and abs(a[j] - a[j - 4]) > 12: j -= 1
    return j + 1
def turn_at(p, s, i, w):
    a = p[np.searchsorted(s, max(0.0, s[i] - w))]; b = p[min(len(p) - 1, np.searchsorted(s, s[i] + w))]
    if np.linalg.norm(p[i] - a) < 1e-9 or np.linalg.norm(b - p[i]) < 1e-9: return 0.0
    return turn(p[i] - a, b - p[i])

# ---------------- the stand-in for $Q ----------------
def _norm(p):
    p = dens(p, 32); mn, mx = p.min(0), p.max(0); side = max(float((mx - mn).max()), 1e-9); return (p - p.mean(0)) / side
_TN = {s: [_norm(t) for t in v[:5]] for s, v in TEMPL.items()}
_W = np.arange(32, 0, -1, dtype=float); _WSUM = 32 * 33 / 2.0
def _greedy(A, B):
    """$Q's CloudDistance, every start (step floor(32^0.5) = 5) at once: each point of A from the start (weights n..1)
    takes the nearest still-unmatched point of B. Returns the smallest weighted sum of squared distances."""
    n = len(A); starts = np.arange(0, n, 5); R = len(starts)
    d2 = ((A[:, None] - B[None]) ** 2).sum(2)                    # n x n
    taken = np.zeros((R, n), bool); tot = np.zeros(R)
    for k in range(n):
        idx = (starts + k) % n
        d = np.where(taken, np.inf, d2[idx]); j = d.argmin(1)
        tot += _W[k] * d[np.arange(R), j]; taken[np.arange(R), j] = True
    return float(tot.min())
def qscore(part, sym):
    """$Q as the recognizer scores it: greedy cloud matching of 32 points, both directions, every start, the best of the
    symbol's first five templates; score = 1 - (rms / casting.qscore_zero_rms)^1.5."""
    c = _norm(part); best = 1e18
    for t in _TN[sym]: best = min(best, _greedy(c, t), _greedy(t, c))
    rms = math.sqrt(best / _WSUM)
    return max(0.0, 1.0 - (rms / T["q0"]) ** 1.5)

# ---------------- the tail rules ----------------
def pre_dir(glyph):
    """The direction the symbol ends in, over its last PRE_DIR_FRAC x its diagonal (local: on a curve it follows the curve)."""
    gs = cum(glyph); g = float(np.linalg.norm(glyph.max(0) - glyph.min(0)))
    k = int(np.searchsorted(gs, gs[-1] - PRE_DIR_FRAC * g)); return glyph[-1] - glyph[min(k, len(glyph) - 2)]
class Ctx:
    def __init__(self, glyph, pre_dir, stop, speed, corner):
        self.glyph = glyph; mn, mx = glyph.min(0), glyph.max(0); self.mn, self.mx = mn, mx
        self.g = float(np.linalg.norm(mx - mn)); self.gw = mx[0] - mn[0]; self.c = (mn + mx) / 2
        self.pre_dir = pre_dir; self.stop = stop; self.speed = speed; self.corner = corner
        self.caster = np.array([self.c[0], mn[1] - 3 * self.g]); self.sym_down = CUR_SYM_DOWN

def mark_ok(tail, cx, need_cue=True):
    """The tick: its corner is the LOWEST point of the tail; the dip has its own cue (a kink against the symbol's last
    direction, or a stop where it starts)."""
    apex = int(np.argmin(tail[:, 1]))
    if not (2 < apex < len(tail) - 3): return False
    a = tail[apex] - tail[0]; b = tail[-1] - tail[apex]; la, lb = np.linalg.norm(a), np.linalg.norm(b); g = cx.g
    if not (bow(tail[:apex + 1]) <= 2 * T["bow"] and bow(tail[apex:]) <= 2 * T["bow"]): return False
    if np.linalg.norm(tail.max(0) - tail.min(0)) > T["mark_size"] * g: return False
    ra = ang(b); rises = T["mark_rise"] <= ra <= T["mark_rise_max"] or 180 - T["mark_rise_max"] <= ra <= 180 - T["mark_rise"]
    if not (rises and turn(a, b) >= T["mark_turn"] and turn(a, np.array([0, -1])) <= T["mark_dip_cone"]): return False
    if not (T["mark_ratio"] * lb <= la <= T["mark_dip_max_ratio"] * lb and T["mark_dip_min"] * g <= la <= T["mark_dip_max"] * g): return False
    if lb < T["tail_min"] * g: return False
    # the dip's own cue: a stop where it starts, or a kink against the symbol's last direction. After a symbol that
    # itself ends going down (DOWN) only the stop counts: its last leg starts with a kink of its own
    kink = cx.pre_dir is not None and turn(cx.pre_dir, a) >= T["mark_kink"] and not cx.sym_down
    if need_cue and not (cx.stop or kink): return False
    return True

def classify(tail, cx, kind):
    """kind: 'flick' (any cut), 'lasso' (the lasso cut), 'loop' (the final-loop cut)."""
    tail = dens(tail, 120); g = cx.g
    arc = arclen(tail); chord = tail[-1] - tail[0]
    if arc < 1e-6: return "burst"
    if kind == "loop":
        if sweep(tail, cx.c) >= T["nova_sweep"]:
            # roundness as the recognizer measures it (past the loop's first fifth, about its own centre), OR the same in the
            # symbol's frame (the loop stretched by the symbol's box aspect, up to NOVA_ASPECT_MAX), so a loop that hugs
            # a flat symbol is round enough
            gw, gh = max(cx.mx[0] - cx.mn[0], 1e-6), max(cx.mx[1] - cx.mn[1], 1e-6)
            k = min(gw / gh, NOVA_ASPECT_MAX) if gw > gh else 1.0; ky = 1.0 if gw > gh else min(gh / gw, NOVA_ASPECT_MAX)
            q = tail[len(tail) // 5:]
            q2 = q * np.array([1.0, k]) if gw > gh else q * np.array([ky, 1.0])
            def rnd(z): r = np.linalg.norm(z - z.mean(0), axis=1); return (r.max() - r.min()) / r.mean()
            if min(rnd(q), rnd(q2)) <= T["nova_round"] and enclosed(tail, cx.glyph) >= T["nova_enclose"]: return "nova"
        k = loop_start(tail, T["orb_sweep"])
        if k >= 0:
            ring = tail[k:]; mn, mx = ring.min(0), ring.max(0); w, h = mx - mn; c = (mn + mx) / 2
            if (w >= T["orb_width"] * g and h / w <= T["orb_aspect"] and c[1] <= cx.c[1] - T["orb_below"] * g
                    and ring[0][1] >= cx.mn[1] - T["orb_lead"] * g and enclosed(ring, cx.glyph) <= T["orb_enclose"]):
                return "orbit"
        return "burst"
    if kind == "lasso":
        k = loop_start(tail, T["teth_sweep"])
        if k <= 3: return "burst"
        lead = tail[:k + 1]; loop = tail[k:]; core = lead[:max(3, int(T["teth_core"] * len(lead)))]
        L = np.linalg.norm(lead[-1] - lead[0]); mn, mx = loop.min(0), loop.max(0); wl, hl = mx - mn; dl = float(max(wl, hl))
        asp = min(wl, hl) / max(dl, 1e-9)
        cue = cx.stop or cx.speed or cx.corner >= T["corner"]
        if (cue and L >= T["tail_min"] * g and np.linalg.norm(core[-1] - core[0]) / max(arclen(core), 1e-9) >= T["straight"]
                and bow(core) <= 2 * T["bow"] and T["teth_loop_min"] * g <= dl <= min(T["teth_loop_max"] * L, T["teth_loop_abs"] * g)
                and asp >= T["teth_aspect"] and np.linalg.norm(loop.mean(0) - lead[0]) >= T["teth_tip"] * L):
            return "tether"
        return "burst"
    # imbue: out, then a hook back to the caster
    d0 = tail[min(len(tail) - 1, max(2, len(tail) // 5))] - tail[0]
    if np.linalg.norm(d0) > 1e-6:
        apex = int(np.argmax((tail - tail[0]) @ (d0 / np.linalg.norm(d0))))
        if 0 < apex < len(tail) - 2:
            a_vec = tail[apex] - tail[0]; b_vec = tail[-1] - tail[apex]
            legs = bow(tail[:apex + 1]) <= 2 * T["bow"] and bow(tail[apex:]) <= 2 * T["bow"]
            small = np.linalg.norm(tail.max(0) - tail.min(0)) <= T["imbue_size"] * g
            if (small and legs and turn(a_vec, b_vec) >= T["imbue_turn"] and np.linalg.norm(b_vec) >= T["tail_min"] * g * 0.8
                    and np.linalg.norm(a_vec) >= 0.08 * g and turn(b_vec, cx.caster - tail[apex]) <= T["imbue_aim"]):
                return "imbue"
    if mark_ok(tail, cx): return "mark"
    straight = np.linalg.norm(chord) / arc
    if straight < T["straight"] or bow(tail) > T["bow"] or bend(tail) >= T["tail_bend"] or half_bend(tail) >= T["tail_curve"]:
        return "burst"
    L = np.linalg.norm(chord); a = ang(chord)
    if L < T["tail_min"] * g: return "burst"
    if abs(a) <= T["wall_angle"] or abs(a) >= 180 - T["wall_angle"]: return "wall" if L >= T["wall_frac"] * cx.gw else "burst"
    if abs(a + 90) <= T["cone"]: return "rune"
    if abs(a - 90) <= T["cone"]: return "raise"
    return "bolt"

# ---------------- the cut search ----------------
def strip_modifier_loop(p, g):
    k = final_loop(p, 300)
    if k > 0:
        lp = p[k:]
        if float((lp.max(0) - lp.min(0)).max()) <= T["loop_max"] * g: return p[:k + 1]
    return p

def read(pts, sym, events):
    """pts: the whole stroke (symbol + ending); events: {index: ('stop', s) | ('speed',)} at points of pts."""
    global CUR_SYM_DOWN; CUR_SYM_DOWN = sym in DOWN     # the symbol read before the cut (here: the one drawn)
    p = np.asarray(pts, float); s = cum(p); L = s[-1]; w = 0.03 * L
    idx_ev = {}
    for i, e in events.items(): idx_ev[i] = e
    cands = {}
    def add(i, kind):
        i = int(min(max(i, 3), len(p) - 4))
        if s[i] < (0.4 if kind == "flick" else 0.15) * L: return   # a closed loop or a lasso can be longer than the symbol
        cands.setdefault((i, kind), True)
    turns = np.array([turn_at(p, s, i, w) for i in range(len(p))])
    for i in range(3, len(p) - 3):
        if s[i] >= 0.4 * L and turns[i] >= T["corner"] and turns[i] == turns[max(0, i - 4):i + 5].max(): add(i, "flick")
    for i in idx_ev: add(i, "flick")
    add(int(np.searchsorted(s, 0.8 * L)), "flick")
    # the lasso cut: the start of the straight run before the final loop
    k = loop_start(p, T["teth_sweep"])
    if k > 0:
        j = k
        d_run = p[k] - p[max(0, k - 3)]
        while j > 3 and turn(p[j] - p[j - 3], d_run) <= 20: j -= 1
        for jj in range(max(3, j - 2), j + 3): add(jj, "lasso")
        for (i, kd) in list(cands):          # every marked cut before the loop can start the lead
            if kd == "flick" and i < k: add(i, "lasso")
    # the final-loop cut (nova, orbit): where the last closed loop starts, and the cuts just before it
    k2 = final_loop(p, max(T["orb_sweep"], 330))
    if k2 > 0:
        for jj in range(max(3, k2 - 12), k2 + 1, 3): add(jj, "loop")
        for i in idx_ev:
            if i <= k2: add(i, "loop")
    # the nova cut (Recognizer._nova_cut): sweep back from the end around the centre of the stroke's first 40%
    i40 = int(np.searchsorted(s, 0.4 * L)); c = p[:i40 + 1].mean(0); r = np.linalg.norm(p[:i40 + 1] - c, axis=1).max()
    acc = 0.0; kk = len(p) - 1
    while kk > 0:
        a_, b_ = p[kk] - c, p[kk - 1] - c
        if np.linalg.norm(a_) < 0.75 * r or np.linalg.norm(b_) < 0.75 * r: break
        acc += math.atan2(a_[0] * b_[1] - a_[1] * b_[0], a_ @ b_); kk -= 1
        if abs(math.degrees(acc)) >= 360: add(kk, "loop")
        if abs(math.degrees(acc)) >= 450: break
    add(kk, "loop")
    gl_whole = strip_modifier_loop(p, float(np.linalg.norm(p.max(0) - p.min(0))))
    base = qscore(gl_whole, sym)
    best = ("burst", base, None)
    def cue_at(i):
        near = [idx_ev[j] for j in idx_ev if abs(j - i) <= 2]
        stop = any(e[0] == "stop" and e[1] >= T["dot_pause"] for e in near); speed = any(e[0] == "speed" for e in near)
        corner_cue = min(1.0, max(0.0, (turns[i] - T["corner"] * 0.5) / 60.0))
        return stop, speed, (1.0 if stop else min(1.0, T["speed_w"] * (1.0 if speed else 0.0) + (1 - T["speed_w"]) * corner_cue))
    hyps = []
    for (i, kind) in cands:
        glyph = p[:i + 1]; tail = p[i:]
        if arclen(glyph) < (0.4 if kind == "flick" else 0.15) * L: continue
        pre = pre_dir(glyph)
        stop, speed, cue = cue_at(i)
        e = classify(tail, Ctx(glyph, pre, stop, speed, turns[i]), kind)
        if kind == "loop": cue = max(cue, T["closing_cue"])
        if e != "burst": hyps.append((e, i, cue))
        if e in ("bolt", "raise") and CORNER_MARK:
            # the cut is at the bottom of a tick (a stop or a corner there): read the straight leg that comes down into
            # it with the rise; the tick takes the stronger of the two cues (a stop at the corner is no charge, no dot)
            j = corner_mark(p, s, i, turns, cue_at)
            if j is not None: hyps[-1] = ("mark", j, max(cue, cue_at(j)[2]))   # the tick replaces the flick at its corner
    for e, i, cue in hyps:
        sc = qscore(p[:i + 1], sym)
        if sc < T["glyph_min"]: continue        # what is left of the symbol must still read as it
        total = sc + T["bias"] * cue
        if total >= base + T["min_gain"] + (1 - cue) * T["nocue"] and (best[2] is None or total > best[1]):
            best = (e, total, i)
    return best[0]

def corner_mark(p, s, i, turns, cue_at):
    """i is the bottom of a tick: find where the straight leg that comes down into it starts (a corner or a stop); if
    the leg (with its own cue there: a kink or a stop) and the rise make a tick, return the leg's start."""
    tail = dens(p[i:], 60); a = ang(tail[-1] - tail[0])
    if not (T["mark_rise"] <= a <= 180 - T["mark_rise"]): return None
    i = max(3, i - 4) + int(np.argmin(p[max(3, i - 4):i + 5, 1]))     # the cut may sit a point or two off the bottom
    best = None
    for j in range(max(3, i - 40), i - 2):          # the leg's start: the sharpest turn from which the tail is a tick
        glyph = p[:j + 1]
        if arclen(glyph) < 0.4 * s[-1]: continue
        stop, speed, _ = cue_at(j)
        if not (stop or (turns[j] >= T["corner"] and turns[j] == turns[max(0, j - 4):j + 5].max())): continue
        if bow(p[j:i + 1]) > T["bow"]: continue
        if mark_ok(dens(p[j:], 120), Ctx(glyph, pre_dir(glyph), stop, speed, turns[j])) and (best is None or turns[j] > turns[best]): best = j
    return best

# ---------------- the synthetic hand ----------------
def wobble(p, rng, amp):
    p = dens(p, max(20, len(p))); n = len(p)
    w = np.cumsum(rng.normal(0, 1, (n, 2)), 0); w -= np.linspace(0, 1, n)[:, None] * w[-1]
    return p + amp * w / max(1e-9, np.abs(w).max())
def P(a_deg, L): return np.array([math.cos(math.radians(a_deg)), math.sin(math.radians(a_deg))]) * L
def seg(*pts, n=12):
    out = [np.asarray(pts[0], float)]
    for a, b in zip(pts[:-1], pts[1:]):
        a = np.asarray(a, float); b = np.asarray(b, float)
        for k in range(1, n + 1): out.append(a + (b - a) * k / n)
    return np.array(out)
def arcpts(c, rx, ry, t0, sgn, sweep_deg, n=40, u=None):
    tt = np.linspace(0, math.radians(sweep_deg), n); u = np.array([1.0, 0.0]) if u is None else u; v = np.array([-u[1], u[0]])
    return np.array([c + rx * math.cos(t0 + sgn * t) * u + ry * math.sin(t0 + sgn * t) * v for t in tt])

def draw(sym, rng):
    t = TEMPL[sym][int(rng.integers(5, 20))]
    k = rng.uniform(0.9, 1.1); rot = math.radians(rng.uniform(-6, 6)); R = np.array([[math.cos(rot), -math.sin(rot)], [math.sin(rot), math.cos(rot)]])
    g = (t - t.mean(0)) @ R.T * k
    g = wobble(g, rng, arclen(g) * 0.006)
    mn, mx = g.min(0), g.max(0); return g, float(np.linalg.norm(mx - mn)), mn, mx

def stroke(sym, tail_fn, rng, cue_stop=None, events_extra=None):
    """Symbol + tail. The tail starts with a speed-up (SPEEDUP_P) or a stop (cue_stop seconds)."""
    g, gd, mn, mx = draw(sym, rng)
    s = g[-1]; edir = ang(g[-1] - g[int(len(g) * 0.9)])
    tail, ev = tail_fn(s, gd, mn, mx, edir, rng)
    tail = np.asarray(tail, float); c0 = cum(tail); fr = {off: c0[off] / c0[-1] for off in (ev or {})}
    amp = float(np.linalg.norm(tail.max(0) - tail.min(0))) * rng.uniform(0.01, 0.035)   # wobble: 1-3.5% of the movement's size
    tail = wobble(tail, rng, amp)
    tail = tail - tail[0] + s
    pts = np.vstack([g, tail[1:]])
    n0 = len(g) - 1
    global LAST_N0; LAST_N0 = n0
    events = {}
    if cue_stop is not None: events[n0] = ("stop", cue_stop)
    elif rng.random() < SPEEDUP_P: events[n0] = ("speed",)
    for off, e in (ev or {}).items(): events[n0 + int(round(fr[off] * (len(tail) - 1)))] = e   # wobble() resamples evenly
    return pts, events

def _n(pts_list, i):  # index in the densified tail of a corner (for events): seg() makes 12 points per segment
    return i
# tails: (s, gdiag, bbox min, bbox max, end direction, rng) -> (points, {tail index: event})
def t_bolt(s, g, mn, mx, ed, rng):
    a = rng.choice([rng.uniform(25, 60), rng.uniform(120, 155), rng.uniform(-60, -25), rng.uniform(-155, -120)])
    return seg(s, s + P(a, g * rng.uniform(0.3, 0.6))), {}
def t_bolt_up(s, g, mn, mx, ed, rng):
    a = rng.choice([rng.uniform(25, 60), rng.uniform(120, 155)]); return seg(s, s + P(a, g * rng.uniform(0.3, 0.6))), {}
def t_bolt_curl(s, g, mn, mx, ed, rng):
    a = rng.choice([rng.uniform(25, 60), rng.uniform(120, 155), rng.uniform(-60, -25)]); L = g * rng.uniform(0.35, 0.6)
    e = s + P(a, L); r = L * rng.uniform(0.06, 0.14); sgn = rng.choice([-1, 1])
    curl = arcpts(e + P(a + 90 * sgn, r), r, r, math.radians(a - 90 * sgn), sgn, rng.uniform(60, 160), 12)
    return np.vstack([seg(s, e), curl]), {}
def t_wall(s, g, mn, mx, ed, rng):
    a = rng.uniform(-12, 12) + rng.choice([0, 180]); return seg(s, s + P(a, max(g * rng.uniform(0.6, 0.9), (mx[0] - mn[0]) * 0.75))), {}
def t_rune(s, g, mn, mx, ed, rng): return seg(s, s + P(-90 + rng.uniform(-20, 20), g * rng.uniform(0.3, 0.55))), {}
def t_raise(s, g, mn, mx, ed, rng): return seg(s, s + P(90 + rng.uniform(-20, 20), g * rng.uniform(0.3, 0.55))), {}
def t_raise_dip(lo, hi):
    def f(s, g, mn, mx, ed, rng):
        d = s + P(-90 + rng.uniform(-30, 30), g * rng.uniform(lo, hi)); return seg(s, d, d + P(90 + rng.uniform(-18, 18), g * rng.uniform(0.35, 0.55))), {}
    return f
def t_imbue(s, g, mn, mx, ed, rng):
    c = np.array([(mn[0] + mx[0]) / 2, mn[1] - 3 * g])
    o = s + P(rng.uniform(30, 150), g * rng.uniform(0.25, 0.4)); back = ang(c - o) + rng.uniform(-25, 25)
    return seg(s, o, o + P(back, g * rng.uniform(0.25, 0.4))), {}
def t_nova(s, g, mn, mx, ed, rng):
    c = (mn + mx) / 2 + rng.uniform(-0.04, 0.04, 2) * g; r = g * rng.uniform(0.55, 0.7); sgn = rng.choice([-1, 1])
    t0 = math.atan2(s[1] - c[1], s[0] - c[0]); ring = arcpts(c, r, r * rng.uniform(0.85, 1.0), t0, sgn, rng.uniform(370, 410), 60)
    return np.vstack([seg(s, ring[0], n=4), ring]), {}
def t_nova_sloppy(s, g, mn, mx, ed, rng):
    # around a flat symbol: an ellipse hugging it, a little low and flat
    c = (mn + mx) / 2 + np.array([rng.uniform(-0.05, 0.05) * g, -rng.uniform(0.0, 0.1) * g]); w = (mx[0] - mn[0]) / 2 * rng.uniform(1.1, 1.3)
    h = max((mx[1] - mn[1]) / 2 * 1.4, w * rng.uniform(0.35, 0.6)); sgn = rng.choice([-1, 1])
    t0 = math.atan2((s[1] - c[1]) / h, (s[0] - c[0]) / w); ring = arcpts(c, w, h, t0, sgn, rng.uniform(370, 410), 60)
    return np.vstack([seg(s, ring[0], n=4), ring]), {}
def t_none(s, g, mn, mx, ed, rng): return seg(s, s + P(ed, g * 0.01), n=2), {}
def t_mod_loop(s, g, mn, mx, ed, rng):
    r = g * rng.uniform(0.07, 0.17); sgn = rng.choice([-1, 1])
    lp = arcpts(s + P(ed + 90 * sgn, r), r, r * rng.uniform(0.7, 1.0), math.radians(ed - 90 * sgn), sgn, rng.uniform(340, 380), 30)
    return lp, {}
def t_mark(s, g, mn, mx, ed, rng):
    R = g * rng.uniform(0.3, 0.5); d = s + P(-90 + rng.uniform(-35, 35), R * rng.uniform(0.4, 0.6)); a = rng.choice([rng.uniform(35, 65), rng.uniform(115, 145)])
    return seg(s, d, d + P(a, R)), {}
def t_tick_natural(side):
    def f(s, g, mn, mx, ed, rng):
        R = g * rng.uniform(0.3, 0.5); da = rng.uniform(-60, -30); ra = rng.uniform(35, 65)
        if side < 0: da = -180 - da; ra = 180 - ra
        d = s + P(da, R * rng.uniform(0.4, 0.6)); return seg(s, d, d + P(ra, R)), {}
    return f
def t_tick_stop_corner(s, g, mn, mx, ed, rng):
    R = g * rng.uniform(0.3, 0.5); side = rng.choice([-1, 1]); da = rng.uniform(-75, -40); ra = rng.uniform(35, 65)
    if side < 0: da = -180 - da; ra = 180 - ra
    d = s + P(da, R * rng.uniform(0.4, 0.6)); return seg(s, d, d + P(ra, R)), {12: ("stop", rng.uniform(0.15, 0.35))}
def t_lasso(dir_lo, dir_hi, aspect_lo, aspect_hi):
    def f(s, g, mn, mx, ed, rng):
        a = rng.uniform(dir_lo, dir_hi); L = g * rng.uniform(0.3, 0.55); tip = s + P(a, L); r = g * rng.uniform(0.07, 0.14)
        sgn = rng.choice([-1, 1]); asp = rng.uniform(aspect_lo, aspect_hi); u = np.array([math.cos(math.radians(a)), math.sin(math.radians(a))])
        # the loop continues forward, swings round and crosses the lead (a teardrop is long along the lead)
        c = tip + u * r * 0.2 + np.array([-u[1], u[0]]) * sgn * r * asp
        lp = arcpts(c, r, r * asp, -math.pi / 2 * sgn * 0 - math.pi / 2, sgn, rng.uniform(330, 400), 30, u=np.array([-u[1], u[0]]) * sgn)
        lp = lp - lp[0] + tip
        return np.vstack([seg(s, tip), lp]), {}
    return f
def t_lasso8(s, g, mn, mx, ed, rng):
    a = rng.integers(0, 8) * 45 + rng.uniform(-15, 15); return t_lasso(a, a, 0.4, 1.0)(s, g, mn, mx, ed, rng)
def t_down_lasso_wide(s, g, mn, mx, ed, rng):
    a = -90 + rng.uniform(-20, 20); L = g * rng.uniform(0.7, 1.0); tip = s + P(a, L)
    w = g * rng.uniform(0.36, 0.45); h = w * rng.uniform(0.35, 0.5); sgn = rng.choice([-1, 1])
    ring = arcpts(tip + np.array([0, -h]), w, h, math.pi / 2, sgn, rng.uniform(330, 400), 40)
    return np.vstack([seg(s, tip), ring]), {}
def t_orbit(s, g, mn, mx, ed, rng):
    cx = (mn[0] + mx[0]) / 2 + rng.uniform(-0.1, 0.1) * g; w = g * rng.uniform(0.85, 1.1) / 2; h = w * rng.uniform(0.25, 0.42)
    cy = mn[1] - rng.uniform(0.0, 0.15) * g - h * 0.6; sgn = rng.choice([-1, 1])
    start = np.array([cx + rng.uniform(-0.6, 0.6) * w, cy + h]); t0 = math.atan2((start[1] - cy) / h, (start[0] - cx) / w)
    ring = arcpts(np.array([cx, cy]), w, h, t0, sgn, rng.uniform(340, 400), 50)
    return np.vstack([seg(s, ring[0], n=6), ring]), {}

CASES = [  # (name, symbols, tail, expected, stop at the tail's start (s) or None, required share)
    ("bolt", "all", t_bolt, "bolt", None), ("bolt + end curl", "all", t_bolt_curl, "!tether", None),
    ("wall", "all", t_wall, "wall", None), ("rune", "all", t_rune, "rune", None), ("raise", "all", t_raise, "raise", None),
    ("raise, dip 0.03-0.08", "all", t_raise_dip(0.03, 0.08), "raise", None), ("raise, dip 0.08-0.15", "all", t_raise_dip(0.08, 0.15), "raise", None),
    ("imbue", "all", t_imbue, "imbue", None), ("nova", "all", t_nova, "nova", None), ("nova, flat and low", "flat", t_nova_sloppy, "nova", None),
    ("no ending", "all", t_none, "burst", None), ("straight end + modifier loop", "straight", t_mod_loop, "burst", None),
    ("mark (tick)", "other", t_mark, "mark", None), ("natural tick, right hand", "other", t_tick_natural(1), "mark", None),
    ("natural tick, left hand", "other", t_tick_natural(-1), "mark", None), ("tick, stop at its corner", "other", t_tick_stop_corner, "mark", None),
    ("tick after a down end, pause", "down", t_tick_natural(1), "mark", 0.2), ("tick after a down end, no pause", "down", t_tick_natural(1), "mark", None),
    ("bolt up after a down end", "down", t_bolt_up, "bolt", None), ("raise after a down end", "down", t_raise, "raise", None),
    ("tether, round loop", "all", t_lasso(-60, 80, 0.7, 1.0), "tether", None), ("tether, teardrop loop", "all", t_lasso(-180, 180, 0.35, 0.55), "tether", None),
    ("tether, 8 directions", "all", t_lasso8, "tether", None), ("lasso down, orbit-size loop", "all", t_down_lasso_wide, "!tether", None),
    ("orbit", "all", t_orbit, "orbit", None), ("orbit under a flat symbol", "flat", t_orbit, "orbit", None),
]
LABELS = ["bolt", "wall", "rune", "raise", "imbue", "nova", "mark", "tether", "orbit", "burst"]
def run(N, seed=7, out=sys.stdout):
    rng = np.random.default_rng(seed); res = {}
    sets = {"all": sorted(TEMPL), "other": OTHER, "down": DOWN, "straight": STRAIGHT_END, "flat": FLAT}
    print("%-32s" % "drawn", " ".join("%6s" % l for l in LABELS), "  read right", file=out)
    for name, which, fn, want, stop in CASES:
        cnt = {l: 0 for l in LABELS}
        for i in range(N):
            sym = sets[which][int(rng.integers(0, len(sets[which])))]
            pts, ev = stroke(sym, fn, rng, cue_stop=stop)
            cnt[read(pts, sym, ev)] += 1
        ok = (N - cnt[want[1:]]) if want.startswith("!") else cnt[want]
        res[name] = (cnt, ok / N)
        print("%-32s" % name, " ".join("%6d" % cnt[l] for l in LABELS), "  %.1f%%" % (100 * ok / N), file=out, flush=True)
    return res

if __name__ == "__main__":
    print("down-ending symbols:", ", ".join(DOWN))
    run(int(sys.argv[1]) if len(sys.argv) > 1 else 300)
