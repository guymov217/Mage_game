#!/usr/bin/env python3
"""The L1 "game-crisp" sound set (docs/style/sound_style.md section 10): Guy's pick from the style ladder,
applied to every effect in art/audio/sfx and to the destruction system's chunk bursts.

    python3 tools/sfx_grounded.py --src SRC --l1 [--only NAME ...]   # every art/audio/sfx/*.wav, at L1
    python3 tools/sfx_grounded.py --src SRC --chunks                  # art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav
    python3 tools/sfx_grounded.py --src SRC --l1 --chunks --l1-reels DIR   # and the listening reels (sfx_l1_*.mp3/.txt)

(SRC is a source checkout made by `tools/sfx_grounded.py --fetch SRC`.)

The L1 recipe (section 9's table, row L1): the tail 0.5x the grounded take's, an almost dry court (RT60
0.25 s, wet -24 dB), the main hit plus 4-5 DIFFERENT big real pieces (no chip beds, no long falls), +3 dB on
the first ~6 ms of the attack, +2 dB at 110 Hz, band 70 Hz-10 kHz (4th order). A handful of pieces is drawn
as different pieces from at least 3 recordings, levelled by their loudest 10 ms, the first the loudest, on
irregular (log-normal) gaps. The file ends where it is 50 dB under its peak AND 30 dB under its last sound's
own peak. Every rate change is a continuous varispeed, never a note; there is no bit-depth or sample-rate
reduction, no stepped amplitude, no tuned resonator standing in for matter, and at most one soft saturation
stage (only where the grounded pick had it: a crash body, a fire whoomph). Magic (draw loops, school casts,
the Ward) may layer our own organic synthesis (detuned partials, slow drift, smooth envelopes) over real
recorded matter. Each file has its own RNG seeded by its name: every run writes the same bytes.

Loudness (section 10.2): one-shots are levelled on their loudest 100 ms (K-weighted, "LUFS-100 max") to the
category's short target T100 (the original set's 100 ms loudness), never above the 400 ms TARGET + 0.5 LU,
with ONE limiter pass of at most 6 dB (2 ms look-ahead, 30 ms release: a smooth gain ride, never a clip); loops
keep their LUFS-I targets (never limited).
"""
import os

import numpy as np
import soundfile as sf
from scipy import signal
from scipy.ndimage import median_filter

import gen_sfx as G
import sfx_grounded as S

SR = S.SR
SFX = S.SFX
CEIL = S.CEIL
db, rms, rms_env, rc, at, align = S.db, S.rms, S.rms_env, S.rc, S.at, S.align
hp, lp, bp, peq, shelf, bfilt = S.hp, S.lp, S.bp, S.peq, S.shelf, S.bfilt
varispeed, trim_take, ease, head, seal = S.varispeed, S.trim_take, S.ease, S.head, S.seal
R, B, W, V = "80-CC0-RPG-SFX/", "75-cc0-breaking-falling-hit-sfx/", "100-CC0-wood-metal-SFX/", "100-cc0-sfx-2/"
KI, KR, MP = "kenney_impactsounds/Audio/", "kenney_rpgaudio/Audio/", "Micro Pack - Organic Wooshes/"
HB = "Idiophones/Struck Idiophones/Hand Bells, Nepalese/"

# ---------------------------------------------------------------------------------------------
# Loudness (section 10.2)
# The 100 ms targets: TARGET (400 ms) + the original set's own 100 ms - 400 ms difference per category
# (measured on art/audio/sfx @ 1446ef8, the balance the game was mixed with), rounded to 0.5 dB. A short L1
# file levelled to T100 is heard as loud as the long file it replaces over the 100-200 ms an impact is heard;
# on 400 ms it measures lower, by design.
T100_OFFSET = {
    "body_bone_crack": 6.0, "body_cut": 6.0, "body_flesh_hit": 6.0, "body_sever": 6.0, "body_stab": 6.0,
    "cast_cancel": 3.0, "cast_lock": 6.0, "cast_misfire": 3.0, "cast_perfect_bell": 4.0,
    "cast_placeholder_cast": 2.0, "cast_placeholder_impact": 5.5, "cast_spark": 6.0, "cast_ward_crack": 5.5,
    "world_column_crack": 4.0, "world_column_crash": 2.5, "world_column_groan": 3.0, "world_owl_far": 3.5,
    "world_robe_move": 5.0, "world_robe_sudden": 4.0, "world_robe_turn": 4.0, "world_rubble": 5.5,
    "world_step_stone": 6.0, "world_wood_hit": 6.0,
    # new events (ladder only): from their grounded picks
    "cast_fire_impact": 2.0, "world_ice_shatter": 5.0,
}
LIM_L1 = 3.5  # the one limiter pass's budget for L1 one-shots (dB of gain reduction; section 10.2): at 6 dB the
# crash and wood lost 3-4 dB of their hit over their body; a one-shot may sit up to ~1.5 LU under T100 instead
LIM_REL = 0.03  # its release (s): with the 2 ms look-ahead, a smooth gain ride over the hit, never a clip
TARGET = S.TARGET


def t100(group):
    return TARGET[group] + T100_OFFSET[group]


def k100(x):
    return S.k_max(x, 0.1)


def level_l1(x, group, max_gr=LIM_L1, t_short=None, cap=None):
    """Gain to the short target (the loudest 100 ms, K-weighted), never above the 400 ms TARGET + 0.5, then
    ONE limiter pass of at most max_gr dB. Like level1, the gain is found by a few trials, each made from the
    source x with one limiter pass (the output never goes through two)."""
    ts = t100(group) if t_short is None else t_short
    cp = (TARGET[group] + 0.5) if cap is None and group in TARGET else (cap if cap is not None else 99.0)

    def short(y):
        return min(ts - k100(y), cp - G.lufs_m_max(y))

    g = short(x)
    best = None
    y, gr = x, 0.0
    for _ in range(8):
        y = x * db(g)
        gr = 0.0
        if G.true_peak_db(y) > CEIL:
            y, gr = S.limiter(y, CEIL, LIM_REL)
        miss = short(y)
        if gr <= max_gr + 1e-6:
            best = (y, gr)
            if miss <= 0.3:
                break
            g += min(miss, 1.5)
        else:
            g -= min(gr - max_gr + 0.05, 1.0)
    return best if best is not None else (y, gr)


# ---------------------------------------------------------------------------------------------
# Measures used by the build and the report
def partial(x, lo=400, hi=8000, prom_db=12.0, act_db=35.0):
    """The steady-partial check (section 10.3): 46 ms frames (2048, hop 512) that are active (within act_db
    of the loudest frame); per frequency (a bin and its two neighbours), the share of active frames where it
    stands prom_db or more above the median of the 31 bins around it (about 670 Hz). Returns (share, Hz, active
    frames) for the worst frequency in lo-hi. A recorded break measures 4-12% here; a partial that rings under
    the pieces measures 40-60%."""
    if len(x) < 2048:
        x = np.concatenate([x, np.zeros(2048 - len(x))])
    f, _, Z = signal.stft(x, SR, nperseg=2048, noverlap=1536, boundary=None)
    P = 10 * np.log10(np.abs(Z) ** 2 + 1e-20)
    E = 10 * np.log10((10 ** (P / 10)).sum(0) + 1e-20)
    act = E > E.max() - act_db
    if act.sum() == 0:
        return 0.0, 0.0, 0
    prom = P - median_filter(P, size=(31, 1), mode="nearest")
    sel = (f > lo) & (f < hi)
    hit = prom[sel][:, act] > prom_db
    m = np.array([hit[max(0, i - 1):i + 2].any(0).mean() for i in range(hit.shape[0])])
    i = int(np.argmax(m))
    return float(m[i]), float(f[sel][i]), int(act.sum())


def tame_partials(x, t0=0.03, lo=400, hi=8000, thr=9.0, q=6.0, max_cut=10.0, n=2):
    """A recorded layer's steady partials, notched (section 10.3): the layer's average spectrum from t0 after
    its attack (4096-point Welch), each peak standing thr dB or more over the median of the 61 bins around it
    (about 650 Hz) is cut by (its prominence - 3) dB, at most max_cut, with a peaking EQ of Q q. At most n
    notches (the strongest). A static EQ: the material keeps its own decay and timing."""
    o = S.onset_index(x)
    seg = x[o + int(t0 * SR):]
    if len(seg) < 4096:
        return x, []
    f, P = signal.welch(seg, SR, nperseg=4096, noverlap=3072)
    L = 10 * np.log10(P + 1e-24)
    prom = L - median_filter(L, size=61, mode="nearest")
    sel = np.nonzero((f > lo) & (f < hi))[0]
    pk, _ = signal.find_peaks(prom[sel], height=thr, distance=8)
    cand = sorted(((prom[sel][p], f[sel][p]) for p in pk), reverse=True)[:n]
    y = x
    for pr, fq in cand:
        y = peq(y, fq, -min(max_cut, pr - 3.0), q)
    return y, [(round(float(fq)), round(float(min(max_cut, pr - 3.0)), 1)) for pr, fq in cand]


def lead10(x):
    """The loudest 10 ms (RMS): how loud a piece is heard."""
    return rms_env(x, 10.0).max() + 1e-12


def to_lead(x, ref, d_db):
    """x scaled so its loudest 10 ms sits d_db re ref's loudest 10 ms."""
    return x * lead10(ref) / lead10(x) * db(d_db)


# ---------------------------------------------------------------------------------------------
# The L1 stage (section 9's L1 row; S.finish(lv=1) with options for cloth, sparks, loops' pieces)
L1 = S.STYLE[1]


def fin(y, name, tail0_ms, last_on=0.0, ease_ms=2.0, atk=None, weight=None, band=None, room=True, min_tail=60.0,
        after=None, tail_frac=None, notch=None):
    """[notch: the mix's steady partials notched (tame_partials(**notch), section 10.3)] -> weight EQ (+2 dB at
    110 Hz) -> the attack (+3 dB over ~6 ms) -> the band (HP 70 / LP 10 kHz, 4th order) -> the almost-dry court
    (RT60 0.25 s, wet -24 dB) -> the tail shortened to 0.5x the grounded take's (never before the last piece has
    landed and had 70 ms of its own decay) -> the end rule -> a 2 ms ease on the first onset; the file starts and
    ends at digital zero."""
    atk = L1["atk"] if atk is None else atk
    weight = L1["weight"] if weight is None else weight
    lo, hi = band or (L1["hp"], L1["lp"])
    after = L1["after"] if after is None else after
    tf = L1["tail"] if tail_frac is None else tail_frac
    y = hp(y, 35, 2)
    if notch:
        y, _ = tame_partials(y, **notch)
    if weight:
        y = peq(y, 110, weight, 0.8)
    if atk:
        y = S.shape(y, atk_db=atk, hold_ms=5, rel_ms=8)
    y = bfilt(bfilt(y, "high", lo), "low", hi)
    if room:
        kind, rt, wet = L1["room"] if room is True else room
        y = S.small_room(y, name, kind, rt, wet)
    pk = int(np.argmax(rms_env(y, 10.0))) / SR
    if last_on > 0:
        hold = max(30.0, (last_on - pk) * 1000 + 25.0)
        y = S.shorten(y, max(tf * tail0_ms, hold + after), hold_ms=hold, anchor_s=last_on)
    else:
        y = S.shorten(y, max(tf * tail0_ms, min_tail), hold_ms=20.0)
    y = ease(y, ease_ms)
    return seal(y)


# ---------------------------------------------------------------------------------------------
# Sources and piece pools
_CACHE = {}


def src_load(s, key, rate=1.0):
    """'lav:<rel>', 'conq:<stem>' or 'vc:<rel>' at a continuous rate (cached)."""
    k = (key, round(rate, 6))
    if k not in _CACHE:
        kind, rel = key.split(":", 1)
        x = {"lav": s.lav, "conq": s.conq, "vc": s.vc}[kind](rel)
        _CACHE[k] = varispeed(x, rate) if rate != 1.0 else x
    return _CACHE[k]


def name_of(key):
    return os.path.basename(key.split(":", 1)[1]).rsplit(".", 1)[0]


def pool_of(s, keys, pre=None, **cut):
    """A Pool of whole real pieces (S.cut_pieces) cut from each recording, each tagged with its recording."""
    ck = ("pool", tuple(keys), pre.__name__ if pre else None, tuple(sorted(cut.items())))
    if ck in _CACHE:
        return _CACHE[ck]
    out, src = [], []
    for k in keys:
        x = src_load(s, k)
        if pre:
            x = pre(x)
        for p in S.cut_pieces(x, **cut):
            out.append(p)
            src.append(name_of(k))
    P = S.Pool(out, src)
    _CACHE[ck] = P
    return P


def bigp(pool, k, min_s=0.03, skip=0):
    """The k biggest pieces of a pool (longest decay x level), their recordings kept; skip the first `skip`."""
    idx = [i for i in range(len(pool)) if len(pool[i]) >= int(min_s * SR)] or list(range(len(pool)))
    idx = sorted(idx, key=lambda i: -len(pool[i]) * rms(pool[i][: int(0.03 * SR)]))[skip:skip + k]
    return S.Pool([pool[i] for i in idx], [pool.src[i] for i in idx])


def sub(pool, idx):
    return S.Pool([pool[i] for i in idx], [pool.src[i] for i in idx])


def big_pieces(pool, n, rng, first_at, span, rate, lvl=(-2.0, -10.0), widen=0.25):
    """The L1 handful: n DIFFERENT pieces (from >= 3 recordings, never one twice), irregular gaps, each its
    own continuous rate, the first the loudest (S.handful)."""
    return S.handful(pool, n, rng, first_at, span, rate, lvl=lvl, widen=widen)


def tk(name, take):
    return G.rng_for("l1:%s:%d" % (name, take))


def jit(rng, a=0.03):
    """A take's small continuous rate variation (never a note)."""
    return float(rng.uniform(1 - a, 1 + a))


# ---------------------------------------------------------------------------------------------
# Organic synthesis for the magical part only (section 4.1): detuned partials with slow drift, smooth envelopes
def partials(L, parts, rng, drift_hz=0.3, cents=6.0, glide=0.0, rise_s=0.01, decay_s=0.3, sustain_s=0.0):
    """A soft tonal bloom: each partial (Hz, level) a doublet a fraction of a hertz apart (a slow beat), a slow
    vibrato of a few cents at its own rate, an optional glide (a fraction of the frequency over L, smooth), a
    raised-cosine rise and an exponential decay. Never a lone fixed sine, never a scale."""
    n = int(L * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for f0, a in parts:
        vib = 1 + (cents / 1200 * np.log(2)) * np.sin(2 * np.pi * rng.uniform(0.5, 1.5) * drift_hz * t + rng.uniform(0, 6.28))
        gl = 1 - glide * (1 - np.exp(-t / max(1e-3, L / 3)))
        for det, g in ((0.0, 1.0), (rng.uniform(0.3, 0.9), 0.6)):
            ph = 2 * np.pi * np.cumsum((f0 + det) * vib * gl) / SR + rng.uniform(0, 6.28)
            y += a * g * np.sin(ph)
    nr = max(1, int(rise_s * SR))
    env = np.ones(n)
    env[:nr] = rc(nr)
    env *= np.exp(-np.maximum(0.0, t - rise_s - sustain_s) / max(1e-3, decay_s))
    return y * env


def breath(s, L, lo=600, hi=3000, rng=None):
    """A breath of real air: a real whoosh (Micro Pack Gentle Swish) band-limited, as the magic's air."""
    x = src_load(s, "lav:" + MP + "Gentle Swish.wav")
    x = trim_take(x, on_db=-30, end_db=-40, fade_ms=60)
    y = bp(x, lo, hi, 2)
    n = int(L * SR)
    return np.concatenate([y, np.zeros(max(0, n - len(y)))])[:n]


# ---------------------------------------------------------------------------------------------
# STONE AND MARBLE (section 10.4)
TAIL0 = {  # the grounded (L0) take's tail, peak to -40 dB (ms): measured picks, else section 6's midpoints
    "world_column_crash": 1477, "world_rubble": 530, "world_wood_hit": 277, "body_flesh_hit": 223, "cast_lock": 190,
    "cast_fire_impact": 624, "world_ice_shatter": 526, "world_column_crack": 600, "world_column_groan": 600,
    "body_bone_crack": 185, "body_sever": 210, "body_cut": 210, "body_stab": 210, "world_robe": 250,
    "cast_spark": 30, "cast_cancel": 400, "cast_misfire": 400, "cast_perfect_bell": 1300, "cast_ward_crack": 550,
    "cast_placeholder_cast": 250, "cast_placeholder_impact": 624, "world_owl_far": 1400, "world_step_stone": 150,
}
ROCK = ["lav:" + B + "bfh1_rock_falling_%02d.ogg" % i for i in range(1, 10)] + \
       ["lav:" + B + "bfh1_rock_breaking_02.ogg", "lav:" + B + "bfh1_rock_breaking_03.ogg"]
STONES = ["lav:" + R + "stones_%02d.ogg" % i for i in (1, 2, 3, 4)] + ["lav:" + V + "sfx100v2_stones_%02d.ogg" % i for i in (1, 2, 3)]


CRASH = [  # take: (break, its rate, how long the break layer is kept (s), body takes, the pieces' rates)
    dict(brk="bfh1_rock_breaking_01", brate=0.55, keep=0.12, body=("lav:" + B + "bfh1_hit_02.ogg", "lav:" + B + "bfh1_hit_01.ogg"),
         brt=0.7, prate=(0.7, 0.85), bdb=0.0),
    dict(brk="bfh1_rock_breaking_03", brate=0.6, keep=0.13, body=("lav:" + B + "bfh1_hit_07.ogg", "lav:" + B + "bfh1_hit_01.ogg"),
         brt=0.68, prate=(0.68, 0.84), bdb=2.0),
]


def column_crash(s, take):
    """Column crash (10.4). Take 1 is the ladder's L1 with its open findings fixed: the crisp break
    (bfh1_rock_breaking_01 at 0.55) is kept only for its first 120 ms (a 60 ms fade) and its steady
    2.3 kHz partial notched (tame_partials), so nothing rings under the pieces (51% of frames -> 10%); under
    it the pick's heavy real body (bfh1_hit_02 LP 400 with the denser bfh1_hit_01 LP 900 as its knock, at
    0.7, level with the break, its one soft stage: a body that holds its first 100 ms, so the short crash
    reaches its loudness without more attack) and 5 different big real rock pieces (rock_falling 01-09,
    rock_breaking 02/03, rate 0.7-0.85) over 0.4 s, none within 4 dB of the hit's peak.
    Take 2: another break (bfh1_rock_breaking_03 at 0.6) and body (bfh1_hit_07 + hit_01 at 0.68, +2 dB),
    another draw of 5 pieces."""
    c = CRASH[take - 1]
    rng = tk("column_crash", take)
    j = jit(rng, 0.02)
    brk = trim_take(src_load(s, "lav:" + B + c["brk"] + ".ogg", c["brate"] * j), end_db=-46, fade_ms=120)
    h = lp(brk, 7000, 2)
    h, _ = tame_partials(h, thr=8.0, n=3)
    h = head(h, c["keep"], 0.06)
    h = S.tame(h, over_db=9.0, max_cut_db=6.0)
    ref = rms(h[: int(0.1 * SR)])
    hp_t = 0.002 + S.peak_t(h)
    thud = trim_take(src_load(s, c["body"][0], c["brt"] * j), end_db=-40, fade_ms=120)
    knock = trim_take(src_load(s, c["body"][1], c["brt"] * j), end_db=-40, fade_ms=120)
    body = at(0, (0, S.align_peak(lp(thud, 400, 2) / rms(thud), hp_t)),
              (0, S.align_peak(lp(knock, 900, 2) / rms(knock), hp_t + 0.002)))
    body = S.soft_sat(body * ref * db(c["bdb"]), 1.0)  # the pick's one saturation stage, on the body only
    pool = bigp(pool_of(s, ROCK), 10, skip=0 if take == 1 else 1)
    deb, ts = big_pieces(pool, 5, rng, 0.05, 0.40, c["prate"], lvl=(-3, -11))
    deb = lp(deb, 7000, 2)
    deb = deb * ref / (np.abs(deb).max() + 1e-12) * db(4)
    y = at(0, (0, align(h, 0.002)), (0, body), (0, deb))
    y = S.clip_after(y, 0.06, rel_db=-4.0, max_cut_db=6.0)  # no later piece near the hit's peak: the hit leads
    y = peq(y, 240, -3.0, 0.9)
    return fin(y, "crash", TAIL0["world_column_crash"], last_on=ts[-1])


CRACK = [("bfh1_rock_breaking_02", 0.72, "lav:" + B + "bfh1_rock_hit_01.ogg", 0.8),
         ("bfh1_rock_breaking_03", 0.66, "lav:" + KI + "impactMining_001.ogg", 0.78),
         ("bfh1_rock_breaking_01", 0.75, "lav:" + KI + "impactMining_003.ogg", 0.74)]


def column_crack(s, take):
    """Column crack (10.4): the original's real rock break (bfh1_rock_breaking_02/03/01 slowed, as before),
    its first 220 ms and its steady partials notched; under it a REAL rock knock (bfh1_rock_hit_01 or
    Kenney's impactMining, slowed, LP 1.2 kHz; the old synthetic sine knock is gone) at -4 dB; then 4
    different big real stone pieces (rubble stones and rock falls, rate 0.8-1.0) over 0.25 s."""
    f, rate, kn, kr = CRACK[take - 1]
    rng = tk("column_crack", take)
    j = jit(rng)
    brk = trim_take(src_load(s, "lav:" + B + f + ".ogg", rate * j), end_db=-46, fade_ms=100)
    brk, _ = tame_partials(lp(brk, 8000, 2), thr=8.0, n=3)
    h = head(brk, 0.22, 0.08)
    knock = trim_take(src_load(s, kn, kr * j), end_db=-40, fade_ms=60)
    knock = S.tail_shelf(hp(lp(knock, 1200, 2), 60, 2), 0.1, -10, 150, 0.05)
    knock = S.fade_after(align(knock, 0.0), 0.18, 0.06)  # impactMining_003's low second bump (take 3) never rings on
    knock = to_lead(knock, h, -4.0)
    pool = bigp(pool_of(s, STONES + ROCK[:4]), 12, skip=take)
    deb, ts = big_pieces(pool, 4, rng, 0.045, 0.25, (0.8, 1.0), lvl=(-4, -11))
    deb = to_lead(lp(deb, 8000, 2), h, -5.0)
    y = at(0, (0, align(h, 0.002)), (0, align(knock, 0.002)), (0, deb))
    return fin(y, "crack", TAIL0["world_column_crack"], last_on=ts[-1])


GT = (12.0, 6.0)  # (dB over the 50 ms level, max cut): a lone grain that would set the peak
GROAN_STOP = 0.25  # the last grain this long after the swell's peak (s): the grind alone carries the fall


def column_groan(s, take):
    """Column groan (10.4): the stone straining before it goes. Real stone grains (6-20 ms pieces of
    rubberduck's sfx100v2_stones_01-03 at 0.5, Hann-windowed, each at the swell's level with its own loudness
    taken out, drawn at irregular stick-slip gaps until 0.25 s after the swell's peak; never resonators) over a
    REAL low grind (rubberduck's bfh1_rock_falling_02/06 at 0.35, LP 350 Hz, its own impacts flattened by a smooth
    60 ms level ride so it follows the swell, +1 dB re the grains) in place of the old synthetic sine mode; the
    swell peaks at 0.45-0.55 s, then the strain stops."""
    rng = tk("column_groan", take)
    st = [src_load(s, "lav:" + V + "sfx100v2_stones_%02d.ogg" % i, 0.5) for i in (1, 2, 3)]
    L = 1.2 + 0.1 * (take - 1)
    pk = 0.45 + 0.1 * (take - 1)
    n = int(L * SR)
    t = np.arange(n) / SR
    env = np.where(t < pk, np.sin(0.5 * np.pi * np.minimum(t, pk) / pk) ** 1.5, np.exp(-(t - pk) / 0.22))
    y = np.zeros(n)
    tt = 0.0
    top = [rms_env(x, 10.0).max() for x in st]
    while tt < min(L - 0.05, pk + GROAN_STOP):  # the strain stops: no grain after the swell has gone
        e = np.interp(tt, t, env)
        gl = int(rng.uniform(0.006, 0.02) * SR)
        k = int(rng.integers(0, 3))
        x = st[k]
        for _ in range(12):  # a slice where the stone sounds (never the recording's silence, lifted)
            a = int(rng.integers(0, len(x) - gl))
            if rms(x[a:a + gl]) > top[k] * db(-30):
                break
        # each grain at the swell's level (its own loudness taken out): a grain is never louder than the strain
        g = x[a:a + gl] / (rms(x[a:a + gl]) + 1e-12) * np.hanning(gl) * e * rng.uniform(0.3, 1.0)
        i0 = int(tt * SR)
        y[i0:i0 + gl] += g[: n - i0]
        tt += rng.uniform(0.004, 0.018) * (1.6 - e)
    gr = src_load(s, "lav:" + B + "bfh1_rock_falling_%02d.ogg" % (2 if take == 1 else 6), 0.35)
    gr = lp(lp(gr[S.onset_index(gr):], 350, 2), 350, 2)[:n]
    gr = np.concatenate([gr, np.zeros(n - len(gr))])
    ge = rms_env(gr, 60.0)
    gr = gr / (ge + ge.max() * db(-12)) * env  # the recording's own falls flattened (a 60 ms ride): the swell is env's
    y = S.tame(lp(y, 2500, 2), over_db=GT[0], max_cut_db=GT[1])  # a lone grain that would set the peak, clip-gained
    y = y + gr * rms(y) / (rms(gr) + 1e-12) * db(1)  # the smooth grind carries the swell (its loudness)
    y[: int(0.02 * SR)] *= rc(int(0.02 * SR))
    return fin(y, "groan", TAIL0["world_column_groan"], atk=0.0, min_tail=150.0, ease_ms=20.0)


RUBBLE = [("lav:" + R + "stones_01.ogg", 0.85), ("lav:" + R + "stones_04.ogg", 0.8), ("lav:" + V + "sfx100v2_stones_03.ogg", 0.8)]


def rubble(s, take):
    """Rubble (10.4): the ladder's L1. The run's main stone (its first 90 ms from the loudest stone, so no
    weak tick before it) and 4 different big real stones of the other runs (rate 0.8-0.95, from >= 3
    recordings), redrawn until the timing measures irregular. Takes: stones_01 at 0.85 (the ladder's),
    stones_04 at 0.8, sfx100v2_stones_03 at 0.8 (the original set's three runs)."""
    key, rate = RUBBLE[take - 1]

    def make(k):
        rng = G.rng_for("l1:rubble:%d" % take + (":%d" % k if k else ""))
        x = trim_take(src_load(s, key, rate), end_db=-54, fade_ms=120)
        x = hp(x, 40, 2)
        e = rms_env(x, 2.0)
        ip = int(np.argmax(e[: int(0.1 * SR)]))
        a = ip - int(np.argmax((e[:ip + 1] < e[ip] * db(-20))[::-1]))
        z = np.nonzero(np.diff(np.signbit(x[max(0, a - 200): a + 1])))[0]
        a = max(0, a - 200) + (int(z[-1]) + 1 if len(z) else 200)
        h = head(ease(x[a:], 1.5), 0.09, 0.05)
        others = [k_ for k_, _ in RUBBLE if k_ != key] + ["lav:" + R + "stones_02.ogg", "lav:" + R + "stones_03.ogg"]
        pool = bigp(pool_of(s, others), 10)
        deb, ts = big_pieces(pool, 4, rng, 0.05, S.span_of(4), (0.8, 0.95), lvl=(-2, -9))
        deb = deb * rms(h) / (rms(deb) + 1e-12) * db(-2)
        y = at(0, (0, align(h, 0.002)), (0, deb))
        return fin(y, "rubble", TAIL0["world_rubble"], last_on=ts[-1])
    return S.redraw(make, "world_rubble")


# ---------------------------------------------------------------------------------------------
# WOOD (10.5)
WOOD_ATK = 1.5  # the knock's spike was tamed 4 dB (clip_peak): +3 dB would put back what the tame took out,
# and the one limiter pass would take it again (section 10.2); +1.5 dB keeps the crisp edge


def wood_hit(s, take):
    """Wood hit (10.5): the ladder's L1 chain on the original set's three real knocks (wood_hit_03, 08 - the
    ladder's take - and 04): HP 100, -4 dB at 190 Hz, +1.5 dB at 1.6 kHz, the spike tamed 4 dB, its steady
    body partial notched; then the L1 stage. Take 1 (no weight of its own, a 1 kHz woodblock mode) gets that mode
    notched deeper (two notches, up to -10 dB), a real low wood thump under it (bfh1_wood_hit_02, LP 400, -3 dB) and
    LP 4.5 kHz; take 3's crack and splinters LP 5 kHz and its mix LP 4.5 kHz (the takes closer in colour).
    Take 3 is the break take (sound_chunks.json): the knock splits,
    a real crack (wood_cracking_02's first 70 ms, -5 dB) and 4 different real splinters (wood_falling,
    wood_breaking, item_wood; rate 0.9-1.1) over 0.18 s."""
    f = ["wood_hit_03", "wood_hit_08", "wood_hit_04"][take - 1]
    rng = tk("wood_hit", take)
    x = trim_take(src_load(s, "lav:" + W + f + ".ogg", 1.0 if take == 2 else jit(rng, 0.02)), end_db=-48, fade_ms=70)
    y = hp(x, 100, 2)
    y = peq(y, 190, -4.0, 0.8)
    y = peq(y, 1600, 1.5, 0.9)
    y = S.clip_peak(y, 4.0, 5.0)
    y, _ = tame_partials(y, t0=0.02, thr=10.0 if take != 1 else 8.0, n=1 if take != 1 else 2, max_cut=6.0 if take != 1 else 10.0)
    y = align(y, 0.002)
    if take == 1:  # wood_hit_03 has no weight (nothing under 180 Hz): a real low wood thump under it
        th = trim_take(src_load(s, "lav:" + B + "bfh1_wood_hit_02.ogg", jit(rng, 0.02)), end_db=-40, fade_ms=50)
        th = S.tail_shelf(hp(lp(th, 400, 2), 60, 2), 0.08, -10, 150, 0.04)
        y = lp(at(0, (0, y), (0, align(to_lead(th, y, -3.0), 0.002))), 4500, 2)
    if take != 3:
        return fin(y, "wood", TAIL0["world_wood_hit"], atk=WOOD_ATK)
    cr = trim_take(src_load(s, "lav:" + W + "wood_cracking_02.ogg", 0.95), end_db=-40, fade_ms=30)
    cr = to_lead(head(lp(hp(cr, 300, 2), 5000, 2), 0.07, 0.03), y, -5.0)
    pool = bigp(pool_of(s, ["lav:" + W + "wood_falling_%02d.ogg" % i for i in (1, 2, 3, 4)] +
                        ["lav:" + W + "wood_breaking_01.ogg", "lav:" + R + "item_wood_01.ogg", "lav:" + R + "item_wood_02.ogg"]), 10)
    deb, ts = big_pieces(pool, 4, rng, 0.04, 0.18, (0.9, 1.1), lvl=(-3, -10))
    deb = to_lead(lp(hp(deb, 120, 2), 5000, 2), y, -6.0)
    y = lp(at(0, (0, y), (0.004, cr), (0, deb)), 4500, 2)
    return fin(y, "wood", TAIL0["world_wood_hit"], last_on=ts[-1], atk=WOOD_ATK)


# ---------------------------------------------------------------------------------------------
# FIRE AND WOOD BURNING LOOPS, WATER, AMBIENCE (10.6, 10.8, 10.15): loops keep their length and seam
def crackles(s):
    """Single real campfire crackles (SKrafft's, conquest crackle-1..6), HP 300, lightly denoised: the loops'
    one-shot elements."""
    if "crackles" not in _CACHE:
        out, src = [], []
        for i in range(1, 7):
            x = hp(src_load(s, "conq:crackle-%d" % i), 300, 2)
            x = S.denoise(x, 8.0)
            for p in S.cut_pieces(x, max_s=0.15):
                out.append(p)
                src.append("crackle-%d" % i)
        _CACHE["crackles"] = S.Pool(out, src)
    return _CACHE["crackles"]


def ring_add(out, x, i0):
    """x added into a loop at i0, wrapping round its end (the loop stays seamless)."""
    idx = (i0 + np.arange(len(x))) % len(out)
    np.add.at(out, idx, x)


def fire_loop(s, bed_key, L, xfade, start, name, count, gain, denoise_db=8.0, lo=70, hi_shelf=None):
    """A fire loop at L1 (10.6): the real bed made to loop (equal-power crossfade), lightly denoised (its
    hiss floor down), band 70 Hz-10 kHz, with fewer, bigger real crackles scattered on an irregular
    (exponential) clock, each crisp (+3 dB over its first 6 ms) and a different piece from the last; a crackle
    running over the end comes round to the start, so the loop stays seamless. Length unchanged. The torch's HP is
    95 Hz (its bed was a rumble once denoised); the wood burn is shelved above 7 kHz (its hiss floor)."""
    bed = src_load(s, bed_key)
    bed = S.denoise(bed, denoise_db)
    loop = G.make_loop(bed, L, xfade, start)
    n = len(loop)
    rng = G.rng_for("l1:loop:" + name)
    pool = crackles(s)
    r0 = rms(loop)
    out = loop.copy()
    t = rng.uniform(0, 0.3)
    last = -1
    order = [int(i) for i in rng.permutation(len(pool))]
    k = 0
    while t < L and k < count:
        cand = [i for i in order if pool.src[i] != (pool.src[last] if last >= 0 else None)]
        j = cand[k % len(cand)]
        last = j
        c = varispeed(pool[j], rng.uniform(0.85, 1.1))
        c = S.shape(ease(c, 1.0), atk_db=3.0, hold_ms=5, rel_ms=8)
        c = c * r0 * gain * rng.uniform(0.5, 1.0) / (lead10(c))
        ring_add(out, c, int(t * SR))
        t += rng.exponential(L / count)
        k += 1
    # the 4th-order band filters see the loop's end before its start: run them on three laps, keep the middle
    y3 = bfilt(bfilt(np.concatenate([out, out, out]), "high", lo), "low", 10000)
    if hi_shelf:  # (Hz, dB): the bed's hiss floor down (wood burn: above 8 kHz at most -22 dB, 4.6)
        y3 = shelf(y3, hi_shelf[0], hi_shelf[1])
    return y3[n:2 * n]


def fountain(s):
    """Fountain (10.8): Nox_Sound's calm stream as before (HP 180, a 20 s loop), shelved -5 dB above 6 kHz
    (it was a wash), band 70 Hz-10 kHz; length unchanged."""
    x = hp(src_load(s, "conq:stream-loop-1"), 180, 2)
    x = shelf(x, 6000, -5.0)
    y = G.make_loop(x, 20.0, 2.0, 1.0)
    n = len(y)
    return bfilt(bfilt(np.concatenate([y, y, y]), "high", 70), "low", 10000)[n:2 * n]


def night_bed(s):
    """Night bed (10.15): felix.blume's wind over dry grass, far off, as before (LP 1.6 kHz twice, HP 70), a
    28 s loop; above 6 kHz under -30 dB."""
    x = lp(lp(src_load(s, "conq:wind-open-1"), 1600, 2), 1600, 2)
    x = hp(x, 70, 2)
    y = G.make_loop(x, 28.0, 3.0, 0.5)
    n = len(y)
    return bfilt(np.concatenate([y, y, y]), "high", 70)[n:2 * n]


def owl(s, take):
    """Far owl (10.15): Gerent's tawny owl as before (LP 2.2 kHz, lightly denoised), set back with the L1
    far room (the court at RT60 0.4 s, wet -14 dB: half the grounded far room), its tail halved."""
    x = src_load(s, "conq:owl-%d" % take)
    x = S.denoise(lp(x, 2200, 2), 8.0)
    x = trim_take(x, on_db=-30, end_db=-50, fade_ms=80)
    return fin(x, "owl", TAIL0["world_owl_far"], atk=0.0, weight=0.0, band=(150, 3000), room=("court", 0.4, -14.0),
               min_tail=300.0, ease_ms=5.0)


# ---------------------------------------------------------------------------------------------
# BODY (10.11)
# a punch's own body resonance (400-950 Hz) stands out once the long bodies and rooms are gone: the body
# events' mixes get their steady partials notched (section 10.3)
BODY_NOTCH = dict(t0=0.015, thr=9.0, n=2, max_cut=8.0)
FLESH = [("conq:crush-3", "lav:" + KI + "impactPunch_medium_000.ogg", "lav:" + KR + "dropLeather.ogg", 1.0),
         ("conq:punch-2", "lav:" + KI + "impactPunch_medium_002.ogg", "lav:" + KR + "cloth2.ogg", 1.0),
         ("conq:crush-4", "lav:" + KI + "impactPunch_medium_003.ogg", "lav:" + KR + "dropLeather.ogg", 0.93)]


def flesh_hit(s, take):
    """Flesh hit (10.11): the ladder's L1 (take 1: Kinoton's crush-3 punch over Kenney's impactPunch_medium_000
    LP 400 -3.5 dB, tail shelved, a leather slap HP 1 kHz -11 dB; -3 dB at 250 Hz, HP 90). Take 2: Vrymaa's
    punch-2 over impactPunch_medium_002, a cloth slap (Kenney cloth2). Take 3: Kinoton's crush-4 over
    impactPunch_medium_003, the slap at 0.93 (crush-1, the original take 3, rose over 9 ms once its room was gone:
    a push, not a hit)."""
    pk, bk, sk, sr_ = FLESH[take - 1]
    rng = tk("flesh_hit", take)
    j = 1.0 if take == 1 else jit(rng, 0.02)
    pun = trim_take(src_load(s, pk, j), on_db=-14, pre_ms=2.0, end_db=-40, fade_ms=60)
    slap = trim_take(src_load(s, sk, sr_), on_db=-14, end_db=-34, fade_ms=40, max_s=0.12)
    body = trim_take(src_load(s, bk, j), end_db=-38, fade_ms=60)
    b = lp(body, 400, 2) * rms(pun) / rms(body) * db(-3.5)
    b = S.tail_shelf(b, 0.15, -10, 150, 0.05)
    sl = hp(slap, 1000, 2)
    sl = sl * rms(pun) / rms(sl) * db(-11)
    y = at(0, (0, align(pun, 0.003)), (0, align(b, 0.003)), (0, align(sl, 0.004)))
    y = peq(hp(y, 90, 2), 250, -3.0, 0.9)
    return fin(y, "body", TAIL0["body_flesh_hit"], notch=BODY_NOTCH)


def bone_pool(s):
    return pool_of(s, ["lav:" + W + "wood_cracking_%02d.ogg" % i for i in (1, 2, 3, 4)], max_s=0.12)


def bone_crack(s, take):
    """Bone crack (10.11): 2-3 real dry snaps (whole pieces of wood_cracking_01-04, each to its own decay, from
    different recordings, rate 1.12-1.3: a snap, not a plank) at irregular gaps over a real punch
    (impactPunch_medium_001 / heavy_001 / medium_004, HP 120 / LP 1.2 kHz, tail shelved); HP 60, -6 dB above
    6 kHz, LP 8 kHz; the snaps' single loudest samples down 2.5 dB; then the L1 stage."""
    rng = tk("bone_crack", take)
    pool = bone_pool(s)
    n = [2, 3, 3][take - 1]
    js = S.pick_distinct(pool, n, rng)
    t, parts = 0.0, []
    for k, jj in enumerate(js):
        p = varispeed(pool[jj], rng.uniform(1.12, 1.3))
        parts.append((0.003 + t, ease(p, 1.0) / lead10(p) * db(-[0, 3, 6][k] + rng.uniform(-1, 1))))
        t += rng.uniform(0.016, 0.05)
    sn = at(0, *parts)
    pun = trim_take(src_load(s, "lav:" + KI + ["impactPunch_medium_001", "impactPunch_heavy_001", "impactPunch_medium_004"][take - 1] + ".ogg"),
                    end_db=-36, fade_ms=50)
    pb = S.tail_shelf(hp(lp(pun, 1200, 2), 120, 2), 0.12, -10, 150, 0.05)
    y = at(0, (0, sn), (0, align(to_lead(pb, sn, [-1, 1, 0][take - 1]), 0.003)))
    y = shelf(hp(y, 60, 2), 6000, -6)
    y = lp(y, 8000, 2)
    y = S.clip_peak(S.clip_peak(y, 2.5), 2.5)
    return fin(y, "body", TAIL0["body_bone_crack"], last_on=parts[-1][0], notch=BODY_NOTCH)


def _whoosh(s, f, lead_s, rate=1.0, lo=400, hi=7000):
    """A real whoosh (Micro Pack) cut to start lead_s before its loudest 10 ms (its swell kept, eased in)."""
    x = src_load(s, "lav:" + MP + f + ".wav", rate)
    e = rms_env(x, 10.0)
    ip = int(np.argmax(e))
    a = max(0, ip - int(lead_s * SR))
    y = trim_take(x[a:], start_s=0.0, end_db=-40, fade_ms=50)
    n = min(len(y), int(0.006 * SR))
    y[:n] *= rc(n)
    return bp(y, lo, hi, 2)


def sever(s, take):
    """Sever (10.11): a real blade whoosh into the blow (Micro Pack Slash / Swish 4 / Swish 6, its loudest moment on
    the hit), a heavy real punch (impactPunch_heavy_002/003/004) and a bone snap (a real wood_cracking piece at
    1.25) 12-20 ms late; no wet layer."""
    rng = tk("sever", take)
    sw = [("Slash", 0.04), ("Swish 4", 0.05), ("Swish 6", 0.05)][take - 1]
    wh = _whoosh(s, sw[0], sw[1], jit(rng, 0.03), 700, 7000)
    t_hit = sw[1]
    pun = trim_take(src_load(s, "lav:" + KI + "impactPunch_heavy_%03d.ogg" % (take + 1)), end_db=-38, fade_ms=50)
    pun = S.tail_shelf(hp(lp(pun, 2500, 2), 70, 2), 0.12, -10, 150, 0.05)
    pool = bone_pool(s)
    sn = pool[S.pick_distinct(pool, 1, rng)[0]]
    sn = varispeed(sn, rng.uniform(1.18, 1.3))
    y = at(0, (0, to_lead(wh, pun, -6.0)), (t_hit, pun), (t_hit + rng.uniform(0.012, 0.02), to_lead(ease(sn, 1.0), pun, -3.0)))
    y = shelf(y, 6000, -4)
    return fin(y, "body", TAIL0["body_sever"], last_on=t_hit + 0.02, notch=BODY_NOTCH)


def cut(s, take):
    """Cut (10.11): a real slash whoosh (Micro Pack Slash, Classic Swish 2, Swish 3), its loudest moment on the
    contact, and a light real punch (impactPunch_medium_001/002/004, HP 150, -4 dB) on it."""
    rng = tk("cut", take)
    sw = [("Slash", 0.03), ("Classic Swish 2", 0.04), ("Swish 3", 0.04)][take - 1]
    wh = _whoosh(s, sw[0], sw[1], jit(rng, 0.03), 900, 8000)
    pun = trim_take(src_load(s, "lav:" + KI + "impactPunch_medium_%03d.ogg" % [1, 2, 4][take - 1]), end_db=-36, fade_ms=40)
    pun = hp(lp(pun, 3000, 2), 150, 2)
    y = at(0, (0, wh), (sw[1], to_lead(pun, wh, -4.0)))
    return fin(y, "body", TAIL0["body_cut"], last_on=sw[1], notch=BODY_NOTCH)


def stab(s, take):
    """Stab (10.11): a short real punch (impactPunch_medium_000/003/004, LP 5 kHz), a real contact on it (Kenney's
    knifeSlice / knifeSlice2 / dropLeather, its first 50 ms, HP 1.5 kHz, -7 dB: the blade's edge; the first build
    was a 200 Hz thud) and a dull push (Kenney's impactSoft_medium, LP 900, -3 dB, 8 ms late); no wet layer."""
    rng = tk("stab", take)
    pun = trim_take(src_load(s, "lav:" + KI + "impactPunch_medium_%03d.ogg" % [0, 3, 4][take - 1], jit(rng, 0.03)),
                    end_db=-36, fade_ms=40)
    pun = hp(lp(pun, 5000, 2), 80, 2)
    ct = trim_take(src_load(s, "lav:" + KR + ["knifeSlice", "knifeSlice2", "dropLeather"][take - 1] + ".ogg", jit(rng, 0.03)),
                   on_db=-14, end_db=-34, fade_ms=20, max_s=0.05)
    ct = to_lead(hp(ct, 1500, 2), pun, -7.0)
    push = trim_take(src_load(s, "lav:" + KI + "impactSoft_medium_%03d.ogg" % [1, 2, 3][take - 1]), end_db=-34, fade_ms=40)
    push = S.tail_shelf(hp(lp(push, 900, 2), 70, 2), 0.08, -10, 150, 0.04)
    y = at(0, (0, align(pun, 0.002)), (0, align(ct, 0.0025)), (0.008, align(to_lead(push, pun, -3.0), 0.0)))
    return fin(y, "body", TAIL0["body_stab"], notch=BODY_NOTCH)


# ---------------------------------------------------------------------------------------------
# FOOTSTEPS AND CLOTH (10.12)
def duck_second(y, rel_db=-14.0, g_db=-9.0):
    """A step's second hit (the sole slapping 40-120 ms after the heel, the "double hit") brought down
    g_db so the heel leads (smooth, 6 ms ramps)."""
    o = S.onset_index(y)
    e = rms_env(y, 5.0)
    a, b = o + int(0.04 * SR), o + int(0.12 * SR)
    if b > len(e):
        return y
    hpk = e[o:o + int(0.03 * SR)].max()
    seg = e[a:b]
    i = int(np.argmax(seg))
    if seg[i] < hpk * db(rel_db) or i < 5:
        return y
    i0 = a + i - int(0.01 * SR)
    g = np.zeros(len(y))
    r, h = int(0.006 * SR), int(0.05 * SR)
    env = np.concatenate([rc(r), np.ones(h), 1 - rc(r)]) * g_db
    g[i0:i0 + len(env)] = env[: len(y) - i0]
    return y * db(g)


STEPS = ["conq:step-stone-%d" % i for i in range(1, 7)] + ["lav:" + KR + "footstep%s.ogg" % k for k in ("00", "02", "04", "06")]


def step(s, take):
    """Stone step (10.12): the original set's ten real takes (Nox_Sound's boots on rock 01-06, lightly
    denoised; Kenney's RPG footstep00/02/04/06 for 07-10), each on the ladder's step recipe: its double hit
    ducked so the heel leads, HP 100, -5 dB at 240 Hz, LP 5.5 kHz, +2.5 dB at 3 kHz, a little real grit (a
    small stones_04 piece, -16 dB) under the heel, +1.5 dB on the heel, a 3 ms ease; then the L1 stage."""
    key = STEPS[take - 1]
    rng = tk("step", take)
    x = src_load(s, key)
    if key.startswith("conq"):
        x = S.denoise(hp(x, 60, 2), 8.0)
    x = trim_take(x, end_db=-42, fade_ms=40)
    y = duck_second(x, g_db=-12.0 if take == 8 else -9.0)
    y = hp(y, 100, 2)
    y = peq(y, 240, -5.0, 0.9)
    y = lp(y, 5500, 2)
    y = peq(y, 3000, 2.5, 0.9)
    pool = S.cut_pieces(src_load(s, "lav:" + R + "stones_04.ogg"), max_s=0.05)
    gr = varispeed(pool[int(rng.integers(0, len(pool)))], rng.uniform(1.08, 1.22))
    y = at(0, (0, y), (S.onset_index(y) / SR + 0.004, gr * rms(y) / rms(gr) * db(-16)))
    y = S.shape(y, atk_db=1.5, hold_ms=4, rel_ms=6)
    y = ease(y, 3.0, at_db=-12.0)
    return fin(y, "step", TAIL0["world_step_stone"])


def robe(s, kind, take):
    """Robe (10.12): the original set's real cloth (Nox_Sound's jacket rustles for move; Kenney's cloth2/3/4 for
    turn; Micro Pack Classic Swish 1-3 with a Nox rustle under it for sudden), lightly denoised, HP 120: natural
    cloth with its own rustle (turn take 3 is Kenney's cloth4: cloth1's first 0.4 s, all that L1 keeps, are four
    rustles 0.08 CV apart, a machine rhythm); L1 halves its tail, almost dry, no attack boost and no added weight (cloth has
    no hit), band 120 Hz-10 kHz."""
    if kind == "move":
        x = S.denoise(src_load(s, "conq:cloth-rustle-%d" % take), 8.0)
        x = trim_take(x, on_db=-30, end_db=-50, fade_ms=80)
    elif kind == "turn":
        x = src_load(s, "lav:" + KR + "cloth%d.ogg" % [2, 3, 4][take - 1])
        x = trim_take(hp(x, 90, 2), on_db=-30, end_db=-50, fade_ms=60)
    else:
        sw, cl = [("Classic Swish 1", 5), ("Classic Swish 2", 4), ("Classic Swish 3", 6)][take - 1]
        w_ = S.denoise(lp(hp(src_load(s, "lav:" + MP + sw + ".wav"), 120, 2), 7000, 2), 8.0)
        w_ = trim_take(w_, on_db=-30, end_db=-42, fade_ms=60)
        c = trim_take(S.denoise(src_load(s, "conq:cloth-rustle-%d" % cl), 8.0), on_db=-30, end_db=-48, fade_ms=50)
        x = at(0, (0, w_), (0.025, c * rms(w_) / (rms(c) + 1e-12) * 0.8))
    t0 = S.tail_ms_of(x)
    return fin(x, "robe", t0, atk=0.0, weight=0.0, band=(120, 10000), min_tail=80.0, ease_ms=4.0)


# ---------------------------------------------------------------------------------------------
# CASTING AND MAGIC (10.13), WARD (10.14), UI-LIKE CUES (10.16)
# takes 2/3: knocks with take 1's body (wood_01 / wood_04, the first build's, were thin ticks: centroid 4-5 kHz)
LOCK = [("wood_02", "item_stone_02"), ("wood_05", "item_stone_03"), ("item_wood_02", "item_stone_04")]


def lock(s, take):
    """Cast lock (10.16): the ladder's L1 (a dry real wood knock, rubberduck's wood_02, HP 250, with a small real
    stone tick, item_stone_02, HP 1.5 kHz / LP 6 kHz, -9 dB; LP 7 kHz, HP 200, -6 dB above 8 kHz; a 4 ms ease
    so it rises in 1-3 ms). Takes 2/3: rubberduck's wood_05 + item_stone_03, item_wood_02 + item_stone_04 (knocks
    with take 1's body: centroids within 30% of take 1's), with a small continuous rate variation."""
    kn, tc = LOCK[take - 1]
    rng = tk("lock", take)
    rate = 1.0 if take == 1 else jit(rng, 0.04)
    knock = trim_take(src_load(s, "lav:" + R + kn + ".ogg", rate), end_db=-40, fade_ms=40)
    tick = trim_take(src_load(s, "lav:" + R + tc + ".ogg", rate), end_db=-36, fade_ms=30, max_s=0.08)
    k = ease(hp(knock, 250, 2), 1.5)
    t_ = lp(hp(tick, 1500, 2), 6000, 2)
    t_ = t_ * rms(k[: int(0.03 * SR)]) / rms(t_[: int(0.03 * SR)]) * db(-9)
    y = lp(at(0, (0, align(k, 0.002)), (0, align(t_, 0.004))), 7000, 2)
    y = shelf(hp(y, 200, 2), 8000, -6)
    return fin(y, "cast", TAIL0["cast_lock"], ease_ms=4.0)


# eight noisy real ticks (no ping: the first build's Kenney impactGlass_light takes rang at one pitch each, 2.0-2.5
# kHz, and a random stream of four pitches at ~12 a second is a little tune)
SPARK = [("lav:" + B + "bfh1_glass_breaking_03.ogg", 0.8), ("lav:" + R + "item_gem_01.ogg", 1.15),
         ("lav:" + R + "item_misc_02.ogg", 0.85), ("lav:" + R + "item_gem_02.ogg", 1.1),
         ("lav:" + B + "bfh1_rock_falling_08.ogg", 1.0), ("lav:" + R + "item_gem_03.ogg", 1.2),
         ("lav:" + B + "bfh1_rock_breaking_02.ogg", 1.05), ("lav:" + R + "item_gem_04.ogg", 1.05)]
SPARK_PING = 0.2  # a tick's ping_share (after its HP) at most this: no pitch


def spark(s, take):
    """Spark (10.13): a real tiny NOISY tick (rubberduck's glass-break fragments, gems, a small item and rock chips; one whole
    piece, the first of its recording whose finished tick has a ping_share under 0.2: no pitch) at 0.8-1.2
    (continuous; the glass fragments slowed to the gems' 4-6 kHz) so it is small, HP 2.5 kHz, -8 dB above 8 kHz (no fizz), held to 45 ms; no room. Eight takes,
    eight different recordings' pieces."""
    key, rate = SPARK[take - 1]
    x = src_load(s, key, rate)
    def tick(p):
        return S.fade_after(align(shelf(hp(p, 2500, 2), 8000, -8.0), 0.001), 0.03, 0.015)[: int(0.047 * SR)]
    ys = [tick(q) for q in S.cut_pieces(x, max_s=0.12, min_s=0.008)]
    ok = [y_ for y_ in ys if ping_share(y_) <= SPARK_PING and len(y_) >= int(0.025 * SR)]
    y = ok[0] if ok else (ys[0] if ys else tick(trim_take(x, end_db=-40, fade_ms=10)))
    return fin(y, "spark", TAIL0["cast_spark"], weight=0.0, band=(2000, 10000), room=False, min_tail=25.0, ease_ms=1.0)


# the bell (dB re the whoosh's loudest 10 ms, damped from s): takes 2/3's shorter whooshes held the bell in 39-46% of
# their frames (take 1: 5%): there it is lowered and damped sooner, so every take is a glow going out, never a ding
CANCEL_BELL = [(-14.0, 0.04), (-21.0, 0.02), (-21.0, 0.02)]


def cancel(s, take):
    """Cancel (10.13): a soft falling exhale. A real whoosh (Micro Pack Gentle Swish / Swish 5 / Classic
    Swish 3, slowed 0.8-0.9) starting near its swell (first onset within 30 ms), its filter closing (a crossfade
    from LP 3 kHz to LP 500 Hz over its length), over a real hand bell's strike (VCSL Nepalese HB_2, sped 1.1,
    LP 3 kHz (4th order: at L1 the whoosh is short and the bell's 5.3 kHz partial would ring on alone), damped like a touched bell: 120 dB/s from 40 ms) at -14 dB: the trace's glow going out."""
    rng = tk("cancel", take)
    f = ["Gentle Swish", "Swish 5", "Classic Swish 3"][take - 1]
    bdb, damp = CANCEL_BELL[take - 1]
    x = src_load(s, "lav:" + MP + f + ".wav", [0.85, 0.8, 0.9][take - 1] * jit(rng, 0.02))
    e = rms_env(x, 10.0)
    ip = int(np.argmax(e))
    a = ip - int(np.argmax((e[:ip + 1] < e[ip] * db(-10))[::-1]))
    x = trim_take(x[max(0, a):], start_s=0.0, end_db=-42, fade_ms=80)
    n = len(x)
    p = np.clip(np.arange(n) / n, 0, 1) ** 0.8
    y = lp(x, 3000, 2) * (1 - p) + lp(x, 500, 2) * p
    y = hp(y, 150, 2)
    bell = src_load(s, "vc:" + HB + "HB_2.wav", 1.1)
    bell = bfilt(bell[max(0, S.onset_index(bell) - 40):], "low", 3000)  # its 5.3 kHz partial would ring alone
    bell = bell * db(-np.maximum(0.0, np.arange(len(bell)) / SR - damp) * 120.0)
    bell = bell[: int(0.5 * SR)]
    y = at(0, (0, y), (0.005, to_lead(bell, y, bdb)))
    return fin(y, "cast", TAIL0["cast_cancel"], atk=0.0, min_tail=150.0, ease_ms=5.0)


def misfire(s, take):
    """Misfire (10.13): real fizzle. A sputter of 6 DIFFERENT real campfire pops (SKrafft's crackles, from >= 3
    of the 6 recordings, at 0.8-0.92, LP 6.5 kHz, -6 dB above 5 kHz) thinning out over 0.3 s on irregular gaps (first within 10 ms), a short real choked
    flame (rubberduck's spell_fire_03/05/07, its first 120 ms, LP 4 kHz, -8 dB) and a dull real puff at the
    end (Kenney's impactSoft_medium, LP 1.2 kHz, -4 dB, 0.2-0.26 s in). It sounds wrong by choking, never by
    detuning."""
    rng = tk("misfire", take)
    pops, ts = big_pieces(crackles(s), 6, rng, 0.006, 0.30, (0.8, 0.92), lvl=(0, -9), widen=0.4)
    pops = shelf(lp(pops, 6500, 2), 5000, -6.0)  # a choking flame, not a sparkler (>8 kHz at most -20 dB)
    fl = trim_take(src_load(s, "lav:" + R + "spell_fire_%02d.ogg" % [3, 5, 7][take - 1]), on_db=-24, end_db=-40, fade_ms=40)
    fl = head(lp(hp(fl, 300, 2), 4000, 2), 0.12, 0.05)
    puff = trim_take(src_load(s, "lav:" + KI + "impactSoft_medium_%03d.ogg" % [0, 2, 4][take - 1]), end_db=-34, fade_ms=40)
    puff = hp(lp(puff, 1200, 2), 80, 2)
    tp = rng.uniform(0.2, 0.26)
    y = at(0, (0, pops), (0.004, to_lead(fl, pops, -8.0)), (tp, to_lead(puff, pops, -4.0)))
    return fin(y, "cast", TAIL0["cast_misfire"], last_on=tp)


def bell(s, take):
    """Perfect bell (10.16): the reward. A real Nepalese hand bell (VCSL HB_1 at 0.75, HB_3 at 0.62: a small
    bright bell, not a church bell) under a soft synthetic partial bed on the bell's own two strongest partials
    (detuned doublets, a few cents of slow vibrato, -15 dB) and a breath of real air (-22 dB); damped from 0.25 s
    so its tail is about half the grounded 1.3 s; no plateau, no pure sine sustain."""
    rng = tk("bell", take)
    f, rate = [("HB_1", 0.75), ("HB_3", 0.62)][take - 1]
    x = src_load(s, "vc:" + HB + f + ".wav", rate)
    x = trim_take(x, end_db=-50, fade_ms=200)
    x = lp(x, 7000, 2)
    o = S.onset_index(x)
    seg = x[o + int(0.05 * SR): o + int(0.6 * SR)]
    P = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), 65536)) ** 2
    fq = np.fft.rfftfreq(65536, 1 / SR)
    sel = (fq > 300) & (fq < 5000)
    i1 = int(np.argmax(np.where(sel, P, 0)))
    P2 = np.where(sel & (np.abs(fq - fq[i1]) > 80), P, 0)
    i2 = int(np.argmax(P2))
    L = len(x) / SR
    bed = partials(L, [(fq[i1], 1.0), (fq[i2], 0.5)], rng, drift_hz=0.25, cents=4.0, rise_s=0.02, decay_s=0.35)
    y = at(0, (0, x), (0.004, to_lead(bed, x, -15.0)), (0.0, to_lead(breath(s, L, 1500, 6000), x, -22.0)))
    y = y * db(-np.maximum(0.0, np.arange(len(y)) / SR - 0.25) * 18.0)
    return fin(y, "cast", TAIL0["cast_perfect_bell"], atk=1.5, weight=0.0, band=(150, 10000), min_tail=400.0)


def ward_glass_pool(s):
    return pool_of(s, ["lav:" + B + "bfh1_glass_falling_%02d.ogg" % i for i in (1, 2, 3, 4)] + ["lav:" + B + "bfh1_glass_breaking_06.ogg"],
                   max_ring_db=-5.0)


# (break, rate, the knock's level: dB re the break's first 10 ms, or None: -3 dB re the break's loudest 10 ms,
# for glass_breaking_04, whose first 10 ms are a soft lead-in: the knock must start the crack, not whisper before it)
WARD = [("bfh1_glass_breaking_02", 0.78, 6.0), ("bfh1_glass_breaking_06", 0.84, 6.0), ("bfh1_glass_breaking_04", 0.8, None)]


def ward_crack(s, take):
    """Ward crack (10.14): an organic magical shatter over real glass. A real glass knock's first 18 ms
    (bfh1_glass_hit_01 at 0.9) leads; a real glass break pitched down for weight (bfh1_glass_breaking_02 at 0.78
    / 06 at 0.84 / 04 at 0.8), its first 150 ms, its steady partials notched; a short real low knock (bfh1_hit_06,
    HP 60 / LP 450, -5 dB); 4 different big real glass pieces (glass falling 01-04, breaking 06; none that rings;
    rate 0.8-0.95) over 0.2 s; and the Ward's own magic going out: its hum's partials (98 Hz x 2.76, 5.4, 8.93),
    as soft detuned doublets, sliding down 25% and dying in 0.25 s (-13 dB). HP 150, -3 dB at 5.5 kHz, -3.5 dB
    above 8 kHz; then the L1 stage."""
    f, rate, kdb = WARD[take - 1]
    rng = tk("ward_crack", take)
    j = jit(rng, 0.02)
    brk = trim_take(src_load(s, "lav:" + B + f + ".ogg", rate * j), on_db=-24, end_db=-46, fade_ms=60)
    brk, _ = tame_partials(brk, thr=9.0, n=2)
    brk = head(brk, 0.15, 0.06)
    hit = src_load(s, "lav:" + B + "bfh1_glass_hit_01.ogg", 0.9 * j)
    i = S.onset_index(hit, -30)
    knock = hit[max(0, i - int(0.0005 * SR)): i + int(0.018 * SR)].copy()
    nf = int(0.006 * SR)
    knock[-nf:] *= 1 - rc(nf)
    knock[: int(0.0015 * SR)] *= rc(int(0.0015 * SR))
    ref = rms(brk[: int(0.1 * SR)])
    k = lp(knock, 9000, 2)
    if kdb is None:
        k = to_lead(k, brk, -3.0)
    else:
        k = k * rms(align(brk, 0.0)[: int(0.01 * SR)]) / rms(k[: int(0.01 * SR)]) * db(kdb)
    th = trim_take(src_load(s, "lav:" + B + "bfh1_hit_06.ogg", 0.9 * j), end_db=-32, fade_ms=80)
    th = S.tail_shelf(lp(hp(th, 60, 2), 450, 2), 0.1, -10, 150, 0.05)
    th = th * ref / rms(th) * db(-5)
    pool = ward_glass_pool(s)
    deb, ts = big_pieces(pool, 4, rng, 0.04, 0.2, (0.8, 0.95), lvl=(-3, -10))
    deb = deb * ref / (np.abs(deb).max() + 1e-12) * db(3)
    magic = partials(0.5, [(98 * 2.76 * j, 1.0), (98 * 5.4 * j, 0.6), (98 * 8.93 * j, 0.35)], rng, glide=0.25,
                     rise_s=0.008, decay_s=0.12)
    magic = to_lead(magic, brk, -13.0)
    y = at(0, (0, align(k, 0.003)), (0, align(brk, 0.007)), (0, align(th, 0.006)), (0, deb), (0.004, magic))
    y = hp(y, 150, 2)
    y = peq(y, 5500, -3.0, 0.7)
    y = shelf(y, 8000, -3.5)
    y = S.tame(y, over_db=14.0, max_cut_db=4.0)
    return fin(y, "cast", TAIL0["cast_ward_crack"], last_on=ts[-1])


def placeholder_cast(s, take):
    """School cast placeholder (10.13, the release): a real whoosh (Micro Pack Swish 2 / Twirl Smol 2) leaving
    the wand, with a soft synthetic bloom rising through it (three detuned partials near 330, 495, 662 Hz
    gliding up 6%, -10 dB) and the L1 stage (half the tail, almost dry)."""
    rng = tk("ph_cast", take)
    f = ["Swish 2", "Twirl Smol 2"][take - 1]
    x = src_load(s, "lav:" + MP + f + ".wav", jit(rng, 0.03))
    e = rms_env(x, 10.0)
    ip = int(np.argmax(e))
    a = ip - int(np.argmax((e[:ip + 1] < e[ip] * db(-14))[::-1]))
    x = trim_take(x[max(0, a):], start_s=0.0, end_db=-40, fade_ms=60)
    x = bp(x, 250, 8000, 2)
    L = len(x) / SR
    f0 = 330 * (1 + 0.05 * (take - 1))
    bloom = partials(L, [(f0, 1.0), (f0 * 1.5, 0.5), (f0 * 2.006, 0.3)], rng, glide=-0.06, rise_s=0.05, decay_s=0.12, sustain_s=0.04)
    y = at(0, (0, x), (0.0, to_lead(bloom, x, -10.0)))
    return fin(y, "cast", TAIL0["cast_placeholder_cast"], atk=0.0, ease_ms=4.0)


def placeholder_impact(s, take):
    """School impact placeholder (10.13): a real hit (bfh1_hit_02 LP 500, tail shelved; bfh1_hit_01 knock LP
    1.5 kHz, -4 dB), 4 different big real stones (stones_01-04, sfx100v2_stones; rate 0.85-1.0) and a short
    magic bloom (three soft detuned partials falling 15% and gone in 0.15 s, -14 dB)."""
    rng = tk("ph_impact", take)
    j = jit(rng, 0.03)
    h = trim_take(src_load(s, "lav:" + B + "bfh1_hit_02.ogg", 0.9 * j), end_db=-36, fade_ms=80)
    h = S.tail_shelf(lp(h, 500, 2), 0.12, -10, 150, 0.06)
    kn = trim_take(src_load(s, "lav:" + B + "bfh1_hit_%02d.ogg" % [1, 3][take - 1], j), end_db=-36, fade_ms=60)
    kn = to_lead(lp(kn, 1500, 2), h, -4.0)
    pool = bigp(pool_of(s, STONES), 12, skip=2 * take)
    deb, ts = big_pieces(pool, 4, rng, 0.04, 0.22, (0.85, 1.0), lvl=(-3, -10))
    deb = to_lead(deb, h, -5.0)
    f0 = 260 * j
    bloom = partials(0.4, [(f0, 1.0), (f0 * 1.51, 0.5), (f0 * 2.02, 0.3)], rng, glide=0.15, rise_s=0.006, decay_s=0.07)
    y = at(0, (0, align(h, 0.0)), (0, align(kn, 0.001)), (0, deb), (0.003, to_lead(bloom, h, -14.0)))
    y = hp(y, 40, 2)
    return fin(y, "phimp", TAIL0["cast_placeholder_impact"], last_on=ts[-1])


# The loops of magic (10.13): our own organic synthesis, whole cycles in the loop's length (seamless)
def qf(f, L):
    return G.qf(f, L)


def draw_core(L=4.0):
    """The wand's hum, its body (as before: a warm tone and its octave, each a doublet half a hertz off, a
    breath of 0.75 Hz; whole cycles in 4 s), with its noise breath through a real-air-like band; L1: band
    70 Hz-10 kHz, no room. The game glides its pitch with the charge (continuous)."""
    return G.s_draw_core(L)


def draw_shimmer(L=4.0):
    """The bright layer (rebuilt: the old one flickered at 11 Hz, a regular 8-30 Hz modulation section 7.2
    forbids). High partials of the core's note as detuned doublets, each swelling at its own slow rate
    (0.25-1.5 Hz, whole cycles in 4 s, smooth), over a thin band of air (5-10 kHz, slowly moving)."""
    n = int(L * SR)
    t = np.arange(n) / SR
    rng = G.rng_for("l1:draw_shimmer")
    x = np.zeros(n)
    # each doublet its own detune (whole cycles in 4 s, all different: the first build's common 1.25 Hz beat
    # pulsed every 0.8 s); the loudest partials beat slowest and shallowest
    for (f, a), det in zip([(1568, 1.0), (2352, 0.6), (3136, 0.55), (3920, 0.3), (4704, 0.25), (6272, 0.12)],
                           [0.25, 0.5, 1.0, 0.75, 1.5, 1.25]):
        rate = qf(rng.uniform(0.25, 1.5), L)
        am = 0.6 + 0.4 * np.sin(2 * np.pi * rate * t + rng.uniform(0, 6.28))
        x += a * am * (np.sin(2 * np.pi * qf(f, L) * t) + 0.5 * np.sin(2 * np.pi * qf(f + det, L) * t + 1.0))
    nz = G.periodic_noise(n, rng, lambda f: ((f > 5000) & (f < 10000)) * 1.0)
    m = 0.6 + 0.4 * np.sin(2 * np.pi * qf(0.5, L) * t) * np.sin(2 * np.pi * qf(0.25, L) * t + 1.0)
    return x / 3 + 0.3 * nz * m


def draw_air(s, L=4.0):
    """The wand through the air (rebuilt from a recording): felix.blume's real wind over dry grass, band
    300 Hz-3 kHz (the moving-air band), a 4 s loop (equal-power crossfade, 1 s). The game follows the pen's
    speed with its level."""
    x = bp(src_load(s, "conq:wind-open-1"), 300, 3000, 2)
    y = G.make_loop(x, L, 1.0, 3.0)
    return y


def ward_hum(L=6.0):
    """The Ward held (10.14): a low glassy membrane (98 Hz and its octave, inharmonic glass modes 2.76/5.4/8.93
    breathing slowly), as before, but every motion slow and smooth (0.17-0.5 Hz; the old 4.5 Hz tremolo on the
    high partial is gone), a faint air band; whole cycles in 6 s."""
    n = int(L * SR)
    t = np.arange(n) / SR
    f0 = qf(98.0, L)
    x = np.sin(2 * np.pi * f0 * t) + 0.5 * np.sin(2 * np.pi * qf(2 * f0, L) * t + 0.4)
    for r, a, rate in [(2.76, 0.25, 0.5), (5.40, 0.12, 1 / 3), (8.93, 0.07, 0.5 + 1 / 6)]:
        x += a * (0.6 + 0.4 * np.sin(2 * np.pi * qf(rate, L) * t)) * (
            np.sin(2 * np.pi * qf(f0 * r, L) * t) + np.sin(2 * np.pi * qf(f0 * r + 0.5, L) * t + 2))
    x += 0.05 * np.sin(2 * np.pi * qf(2205, L) * t) * (0.6 + 0.4 * np.sin(2 * np.pi * qf(1 / 6, L) * t))
    x *= 1 + 0.1 * np.sin(2 * np.pi * qf(0.5, L) * t)
    nz = G.periodic_noise(n, G.rng_for("ward_hum"), lambda f: ((f > 150) & (f < 700)) * 1.0)
    return x + 0.08 * nz


def loop_band(y, lo=70, hi=10000):
    """The L1 band on a loop, filtered on three laps and the middle one kept (no seam from the filter)."""
    n = len(y)
    z = np.concatenate([y, y, y])
    if lo:
        z = bfilt(z, "high", lo)
    if hi:
        z = bfilt(z, "low", hi)
    return z[n:2 * n]


# ---------------------------------------------------------------------------------------------
# The two ladder events that have no game file yet (fire impact, ice shatter): their L1, findings fixed
def fire_impact(s, take=1):
    """Fire impact (10.6), the ladder's L1 with its exposed partial fixed: the real whoomph (rubberduck's
    spell_fire_02 at 0.8, LP 700, its one soft stage), the heavy real hits (bfh1_hit_02 LP 500, tail shelved;
    hit_06 LP 400, -4 dB), the flame (spell_fire_02 at speed, HP 900 / LP 6 kHz, -12 dB); the recording's
    steady whistle (2.83 kHz at speed, 2.26 kHz in the whoomph at 0.8) notched at the source (tame_partials, up to
    -10 dB), 4 different big real campfire pops (SKrafft's crackles, from >= 3 recordings)
    and 1 real stone landing as an ember. The ladder's L1 measured that partial in 21% of frames (the pick
    11%): the flame's own whistle, exposed once the 10 pops of the pick no longer covered it."""
    R_, B_ = R, B
    rng = G.rng_for("ladder:fire_impact:1" if take == 1 else "l1:fire_impact:%d" % take)
    f2 = src_load(s, "lav:" + R_ + "spell_fire_02.ogg")
    f2, _ = tame_partials(f2, t0=0.03, lo=1500, hi=4000, thr=4.0, n=1, max_cut=10.0)  # its 2.8 kHz whistle
    hit2 = trim_take(src_load(s, "lav:" + B_ + "bfh1_hit_02.ogg", 0.9), end_db=-36, fade_ms=80)
    hit6 = trim_take(src_load(s, "lav:" + B_ + "bfh1_hit_06.ogg", 0.9), end_db=-36, fade_ms=80)
    wh = trim_take(varispeed(f2, 0.8), start_s=0.06, end_db=-42, fade_ms=150)
    w = S.soft_sat(hp(lp(wh, 700, 2), 70, 2), 1.0)
    ref = rms(w[: int(0.15 * SR)])
    h = S.tail_shelf(lp(hit2, 500, 2), 0.12, -10, 150, 0.06)
    h = h * ref / rms(h[: int(0.1 * SR)])
    h6 = lp(hit6, 400, 2)
    h6 = h6 * ref / rms(h6[: int(0.1 * SR)]) * db(-4)
    fl = trim_take(f2, start_s=0.06, end_db=-40, fade_ms=150)
    fl = bfilt(hp(fl, 900, 2), "low", 6000)
    fl = fl * ref / rms(fl[: int(0.15 * SR)]) * db(-12)
    pops = []
    for i in (1, 2, 3, 4, 5, 6):
        for p in S.cut_pieces(hp(s.conq("crackle-%d" % i), 300, 2), max_s=0.12):
            pops.append((p, "crackle-%d" % i))
    pool = S.Pool([p for p, _ in pops], [n for _, n in pops])
    pool = bigp(pool, 6, min_s=0.02)
    pp, ts = big_pieces(pool, 4, rng, 0.015, S.span_of(4), (0.9, 1.1), lvl=(-2, -8))
    stones = S.cut_pieces(src_load(s, "lav:" + R_ + "stones_02.ogg")) + S.cut_pieces(src_load(s, "lav:" + R_ + "stones_03.ogg"))
    st1 = varispeed(S.biggest(stones, 1)[0], 0.9)
    dd = at(0, (0.045, st1 * db(-4)))
    pp = lp(pp, 6000, 2)
    pp = pp * ref / (np.abs(pp).max() + 1e-12) * db(-2)
    dd = dd * ref / (np.abs(dd).max() + 1e-12) * db(-5)
    y = at(0, (0, align(w, 0.0)), (0, align(h, 0.0)), (0, align(h6, 0.0)), (0, align(fl, 0.002)), (0, pp), (0, dd))
    y = hp(y, 40, 2)
    i0 = S.onset_index(y, -30)
    n4 = int(0.004 * SR)
    y[:i0] = 0.0
    y[i0:i0 + n4] *= rc(n4)  # a fireball lands with a thump, it does not click
    return fin(y, "fire", TAIL0["cast_fire_impact"], last_on=ts[-1])


ICE_RING = -8.0  # a glass piece whose one 100 Hz band holds more than -8 dB of its energy rings: left out


def ice_shatter(s, take=1):
    """Ice shatter (10.7), the ladder's L1 with its exposed partial fixed: the real glass break (rubberduck's
    bfh1_glass_breaking_05 at 0.8, its first 150 ms) with its steady partials notched (2 notches, at most -8 dB);
    the real glass hit (glass_hit_02 at 0.78) as one onset with it, damped from 15 ms (200 dB/s: its 3 kHz
    partial no longer holds as a "tink" under the pieces, where the ladder's L1 held it in 67% of frames); a real
    low knock (bfh1_hit_05, LP 500, +1 dB re the break); 4 different big real glass pieces (glass falling 01-04,
    breaking 06; none that rings; rate 0.75-0.9; one piece's 5.3 kHz ring notched); a little real snow (-14 dB). HP 120, -4 dB above 9 kHz."""
    B_ = B
    rng = G.rng_for("ladder:ice_shatter:1" if take == 1 else "l1:ice_shatter:%d" % take)
    hit = trim_take(src_load(s, "lav:" + B_ + "bfh1_glass_hit_02.ogg", 0.78), end_db=-40, fade_ms=60)
    brk5 = trim_take(src_load(s, "lav:" + B_ + "bfh1_glass_breaking_05.ogg", 0.8), end_db=-46, fade_ms=120)
    knock = trim_take(src_load(s, "lav:" + B_ + "bfh1_hit_05.ogg", 0.9), end_db=-36, fade_ms=60)
    snow = trim_take(src_load(s, "lav:" + KI + "footstep_snow_000.ogg"), end_db=-30, fade_ms=50)
    ref = rms(brk5[: int(0.3 * SR)])
    b5, _ = tame_partials(brk5, t0=0.02, thr=8.0, n=2, max_cut=8.0)
    brk = head(b5, 0.15, 0.08)
    b20 = rms(align(brk, 0.0)[: int(0.02 * SR)])
    h = align(lp(hit, 7000, 2), 0.0)
    h = h * db(-np.maximum(0.0, np.arange(len(h)) / SR - 0.015) * 200.0)
    h = h * b20 / rms(h[: int(0.02 * SR)]) * db(-3)
    th = S.tail_shelf(lp(knock, 500, 2), 0.1, -10, 150, 0.05)
    th = th * ref / rms(th[: int(0.08 * SR)]) * db(-1)
    pool = pool_of(s, ["lav:" + B_ + f + ".ogg" for f in ("bfh1_glass_falling_01", "bfh1_glass_falling_02", "bfh1_glass_falling_03",
                                                         "bfh1_glass_falling_04", "bfh1_glass_breaking_06")], max_ring_db=ICE_RING)
    deb, ts = big_pieces(bigp(pool, 8), 4, rng, 0.03, S.span_of(4), (0.75, 0.9), lvl=(-2, -9))
    deb = lp(deb, 9000, 2) * ref / (np.abs(deb).max() + 1e-12) * db(3)
    sn = hp(snow, 500, 2)
    sn = sn * ref / rms(sn) * db(-14)
    y = at(0, (0, align(brk, 0.003)), (0, at(0, (0.003, h))), (0, align(th, 0.004)), (0, deb), (0.006, sn))
    y = hp(y, 120, 2)
    y = shelf(y, 9000, -4)
    return fin(y, "ice", TAIL0["world_ice_shatter"], last_on=ts[-1])


# ---------------------------------------------------------------------------------------------
# The set: every file of art/audio/sfx (names, take counts and loop lengths kept)
def set_spec(s):
    """(file stem, group, builder() -> samples, loop?) for every file of the set, in reel order."""
    sp = []

    def add(stem, group, fn, loop=False):
        sp.append((stem, group, fn, loop))
    for i in (1, 2):
        add("world_column_crash_%d" % i, "world_column_crash", lambda i=i: column_crash(s, i))
    for i in (1, 2, 3):
        add("world_column_crack_%d" % i, "world_column_crack", lambda i=i: column_crack(s, i))
    for i in (1, 2):
        add("world_column_groan_%d" % i, "world_column_groan", lambda i=i: column_groan(s, i))
    for i in (1, 2, 3):
        add("world_rubble_%d" % i, "world_rubble", lambda i=i: rubble(s, i))
    for i in (1, 2, 3):
        add("world_wood_hit_%d" % i, "world_wood_hit", lambda i=i: wood_hit(s, i))
    add("world_wood_burn_loop", "world_wood_burn", lambda: fire_loop(s, "conq:hearth-loop-1", 16.0, 2.0, 0.5, "burn", 18, 0.8, hi_shelf=(7000, -5.0)), True)
    add("world_torch_loop", "world_torch", lambda: fire_loop(s, "conq:brazier-loop-1", 10.0, 1.5, 0.3, "torch", 9, 0.6, lo=95), True)
    add("world_fountain_loop", "world_fountain", lambda: fountain(s), True)
    for i in (1, 2, 3):
        add("body_flesh_hit_%d" % i, "body_flesh_hit", lambda i=i: flesh_hit(s, i))
        add("body_bone_crack_%d" % i, "body_bone_crack", lambda i=i: bone_crack(s, i))
        add("body_sever_%d" % i, "body_sever", lambda i=i: sever(s, i))
        add("body_cut_%d" % i, "body_cut", lambda i=i: cut(s, i))
        add("body_stab_%d" % i, "body_stab", lambda i=i: stab(s, i))
    for i in range(1, 11):
        add("world_step_stone_%02d" % i, "world_step_stone", lambda i=i: step(s, i))
    for kind in ("move", "turn", "sudden"):
        for i in (1, 2, 3):
            add("world_robe_%s_%d" % (kind, i), "world_robe_" + kind, lambda kind=kind, i=i: robe(s, kind, i))
    add("cast_draw_core_loop", "cast_draw_core", lambda: loop_band(draw_core()), True)
    add("cast_draw_shimmer_loop", "cast_draw_shimmer", lambda: loop_band(draw_shimmer()), True)
    add("cast_draw_air_loop", "cast_draw_air", lambda: loop_band(draw_air(s)), True)
    for i in range(1, 9):
        add("cast_spark_%d" % i, "cast_spark", lambda i=i: spark(s, i))
    for i in (1, 2, 3):
        add("cast_lock_%d" % i, "cast_lock", lambda i=i: lock(s, i))
        add("cast_cancel_%d" % i, "cast_cancel", lambda i=i: cancel(s, i))
        add("cast_misfire_%d" % i, "cast_misfire", lambda i=i: misfire(s, i))
    for i in (1, 2):
        add("cast_perfect_bell_%d" % i, "cast_perfect_bell", lambda i=i: bell(s, i))
        add("cast_placeholder_cast_%d" % i, "cast_placeholder_cast", lambda i=i: placeholder_cast(s, i))
        add("cast_placeholder_impact_%d" % i, "cast_placeholder_impact", lambda i=i: placeholder_impact(s, i))
    add("cast_ward_hum_loop", "cast_ward_hum", lambda: loop_band(ward_hum()), True)
    for i in (1, 2, 3):
        add("cast_ward_crack_%d" % i, "cast_ward_crack", lambda i=i: ward_crack(s, i))
    add("world_night_bed_loop", "world_night_bed", lambda: night_bed(s), True)
    for i in (1, 2, 3):
        add("world_owl_far_%d" % i, "world_owl_far", lambda i=i: owl(s, i))
    return sp


def write_wav(path, y):
    sf.write(path, y, SR, subtype="PCM_16")
    return sf.read(path)[0]


def build_set(s, only=None, out=SFX):
    """Every file of the set at L1 into out (art/audio/sfx). One-shots: level_l1 (T100, one limiter pass of
    at most 3 dB); loops: G.level (LUFS-I, never limited)."""
    made = []
    for stem, group, fn, loop in set_spec(s):
        if only and not any(stem.startswith(o) for o in only):
            continue
        x = fn()
        if loop:
            y, gr = G.level(x, TARGET[group], loop=True), 0.0
        else:
            y, gr = level_l1(seal(x), group)
            y = seal(y)
        y = write_wav(os.path.join(out, stem + ".wav"), y)
        made.append((stem, group, loop, y, gr))
        print("  %-28s %5.2f s  GR %.1f" % (stem, len(y) / SR, gr), flush=True)
    return made


# ---------------------------------------------------------------------------------------------
# Chunk bursts (10.17): art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav from REAL recorded debris
CHUNK_MATS = ["ice", "marble", "stone", "ward", "wood"]
CHUNK_SIZES = [4, 12, 40, 120, 400]
CHUNK_TAKES = 2
# per size: pieces (the lead included; size 4: one or two), the span they land over (s, drawn 0.7-1.3x per
# take), the pieces' base rate (smaller is a little faster), the tail after the last piece (ms), the body's
# level re the lead piece (dB; None: no body layer: the lead itself is a piece with a body), the pieces' LP
# (Hz; lower for bigger sizes: a bigger break is darker, its centroid falls with size), and the share of the material's pieces (ordered short -> long) the size draws from
CHUNK_SIZE = {
    4: dict(n=2, span=0.0, rate=1.06, after=55, body=None, lp=6000, win=(0.0, 0.55)),
    12: dict(n=3, span=0.065, rate=1.0, after=60, body=-9.0, lp=5600, win=(0.15, 0.7)),
    40: dict(n=4, span=0.095, rate=0.93, after=70, body=-5.0, lp=5200, win=(0.3, 0.85)),
    120: dict(n=5, span=0.13, rate=0.86, after=80, body=-2.5, lp=4800, win=(0.45, 1.0)),
    400: dict(n=6, span=0.17, rate=0.8, after=90, body=0.0, lp=4400, win=(0.5, 1.0)),
}
# the 100 ms loudness of each burst (LUFS-100 max): the breaks branch's bursts' (the mean of its two takes, the
# mix balance ChunkSound was tuned with), made never to fall with size (a 12-voxel break is never quieter than a
# 4-voxel one): a monotone fit of the breaks values, 400 at least 0.5 LU over 120 (10.17)
CHUNK_T100 = {
    "stone": {4: -22.5, 12: -21.0, 40: -19.5, 120: -19.0, 400: -18.5},
    "marble": {4: -20.5, 12: -19.5, 40: -15.5, 120: -15.0, 400: -14.5},
    "wood": {4: -21.5, 12: -20.5, 40: -19.0, 120: -18.5, 400: -18.0},
    "ice": {4: -18.5, 12: -18.0, 40: -17.5, 120: -17.0, 400: -15.5},
    "ward": {4: -23.0, 12: -21.5, 40: -18.0, 120: -17.5, 400: -16.0},
}
# the burst's spectrum, checked on every draw (10.17): energy share above 5.6 kHz at most HF, above 8 kHz at
# most -15 dB, in the chunk band 180-1400 Hz at least MID, centroid at most 2x the breaks branch's burst's
CHUNK_HF = {"ice": 0.30, "ward": 0.20, "stone": 0.15, "marble": 0.15, "wood": 0.15}
CHUNK_MID = {"ice": 0.20, "ward": 0.20, "stone": 0.20, "marble": 0.20, "wood": 0.20}
CHUNK_LIM = 5.0  # the bursts' limiter budget (dB): a dense handful's loudness is a sum; the one-shots keep LIM_L1
CHUNK_STEP = 0.3  # the least rise (LU, loudest 100 ms) from one size to the next within a take
CHUNK_BODY_S = {12: 0.1, 40: 0.15, 120: 0.2, 400: 0.25}  # the body is cut (a 50 ms fade) after this: a short tail
# the breaks branch's bursts' centroids (Hz; measured on its art/audio/sfx @ f676ea8), per material, size, take
CHUNK_REF_CENT = {
    "ice": {4: (3066, 3224), 12: (3729, 3463), 40: (3899, 3252), 120: (3144, 3417), 400: (4321, 2900)},
    "marble": {4: (1681, 1470), 12: (1964, 921), 40: (1002, 1005), 120: (850, 954), 400: (1085, 1078)},
    "stone": {4: (946, 1229), 12: (830, 1341), 40: (868, 1027), 120: (994, 1120), 400: (964, 1475)},
    "ward": {4: (1742, 2002), 12: (1820, 1778), 40: (1239, 1360), 120: (1416, 1247), 400: (1086, 1079)},
    "wood": {4: (560, 437), 12: (911, 881), 40: (687, 731), 120: (665, 898), 400: (1006, 780)},
}
_BG = "lav:" + B + "bfh1_glass_"
WOODP = ["lav:" + W + "wood_falling_%02d.ogg" % i for i in range(1, 7)] + \
        ["lav:" + W + "wood_breaking_%02d.ogg" % i for i in (1, 2)] + \
        ["lav:" + B + "bfh1_wood_breaking_%02d.ogg" % i for i in (1, 2, 3, 4)] + \
        ["lav:" + B + "bfh1_wood_falling_%02d.ogg" % i for i in (1, 2)] + \
        ["lav:" + R + "item_wood_%02d.ogg" % i for i in (1, 2, 3)]
# (recording, its rate re the size's, its kind): "p" a debris piece, "l" a piece that may lead (it has a body)
CHUNK_SRC = {
    # rubberduck's rock falls and breaks, stones runs, item stones and rock hit (stone and marble share the
    # recordings but never a piece: the pieces are dealt to the two materials alternately)
    "rock": [(k, 1.0) for k in ROCK + STONES + ["lav:" + R + "item_stone_%02d.ogg" % i for i in (1, 2, 3, 4)] +
             ["lav:" + B + "bfh1_rock_hit_01.ogg"]],
    "wood": [(k, 1.0) for k in WOODP + ["lav:" + V + "sfx100v2_wood_%02d.ogg" % i for i in (1, 2, 3, 4)]] +
            [("lav:" + KI + "impactWood_%s_%03d.ogg" % (w, i), 1.0) for w in ("light", "medium") for i in range(5)] +
            [("lav:" + B + "bfh1_wood_hit_%02d.ogg" % i, 1.0) for i in (1, 3)],
    # ice: rubberduck's glass falls, breaks and hits, slowed (thick ice, not a wine glass), and Kenney's real
    # snow crunches; ward: its OWN glass (rubberduck's sfx100v2 glass, Kenney's light glass knocks) over real stones
    "ice": [(_BG + "falling_%02d.ogg" % i, 0.8) for i in (1, 2, 3, 4)] + [(_BG + "breaking_%02d.ogg" % i, 0.8) for i in range(1, 7)] +
           [(_BG + "hit_%02d.ogg" % i, 0.8) for i in (1, 2)],
    "ward": [("lav:" + V + "sfx100v2_glass_%02d.ogg" % i, 0.85) for i in range(1, 7)] +
            [("lav:" + KI + "impactGlass_light_%03d.ogg" % i, 0.9) for i in range(5)] + [(k, 0.9) for k in STONES + ROCK[:5]],
}
# the bodies (sizes 40-400; ice: every size): a real low hit of the material, a different recording per burst
CHUNK_BODY = {
    # stone: Kenney's real heavy steps on concrete (a block landing on stone: 290-390 Hz, 86% in the chunk band) and
    # rubberduck's hit_02; marble: rubberduck's hits and Kenney's heavy plate impacts (a hard, brighter slab)
    "stone": [("lav:" + KI + "footstep_concrete_%03d.ogg" % i, 800) for i in range(5)] + [("lav:" + B + "bfh1_hit_02.ogg", 450)],
    "marble": [("lav:" + B + "bfh1_hit_08.ogg", 900), ("lav:" + V + "sfx100v2_hit_01.ogg", 1000), ("lav:" + KI + "impactPlate_heavy_000.ogg", 1000),
               ("lav:" + V + "sfx100v2_hit_02.ogg", 1000), ("lav:" + KI + "impactPlate_heavy_001.ogg", 1000), ("lav:" + B + "bfh1_hit_01.ogg", 900)],
    "wood": [("lav:" + KI + "impactWood_heavy_%03d.ogg" % i, 700) for i in range(5)] + [("lav:" + KI + "impactPlank_medium_000.ogg", 700)],
    "ward": [("lav:" + B + "bfh1_hit_06.ogg", 600)] + [("lav:" + KI + "impactGeneric_light_%03d.ogg" % i, 900) for i in (0, 2, 4)] +
            [("lav:" + B + "bfh1_hit_10.ogg", 700), ("lav:" + B + "bfh1_hit_12.ogg", 700)],
    # ice: a real snow crunch with Kenney's thick glass thunk 4 dB under it (chunk_body; the medium glass knocks ring
    # at one pitch: not used)
    "ice": [("lav:" + KI + "footstep_snow_%03d.ogg" % i, 2500) for i in range(5)],
}
CHUNK_MIN_S = 0.055  # a piece is at least 55 ms to its -44 dB end: a chunk with a body, never a crumb
CHUNK_RATE = {"stone": 0.8, "marble": 0.85, "wood": 1.0, "ice": 1.0, "ward": 1.0}  # the material's rate (x the size's)
CHUNK_LP = {"stone": -1500, "marble": -1800, "wood": -500, "ice": 1500, "ward": 0}  # Hz re the size's LP (ice: its glass)
CHUNK_PIECE_HF = {"ice": 0.97, "ward": 0.8, "stone": 0.75, "marble": 0.75, "wood": 0.75}  # a debris piece's own share above 5.6 kHz
# a debris piece's own centroid at most (Hz, before its rate and LP): the bright clicks of a run are left to the
# bigger events' clatter (ice: none, glass is bright; its glass is LP'd per size)
CHUNK_MAX_USE = 3  # a piece is in at most this many of its material's 10 bursts (while the pool allows)
CHUNK_PIECE_CENT = {"ice": 99999, "ward": 5000, "stone": 4500, "marble": 4800, "wood": 4000}
CHUNK_ICE_BODY = {4: -3.0, 12: -3.0, 40: -3.0, 120: -2.0, 400: -1.0}  # ice's thick glass thunk / crunch under every size


def spec_shares(x):
    """(centroid Hz, share above 5.6 kHz, share above 8 kHz, share in 180-1400 Hz) of x's energy."""
    X = np.abs(np.fft.rfft(x, 1 << 16)) ** 2
    f = np.fft.rfftfreq(1 << 16, 1 / SR)
    T = X.sum() + 1e-30
    return float((X * f).sum() / T), float(X[f > 5600].sum() / T), float(X[f > 8000].sum() / T), \
        float(X[(f > 180) & (f < 1400)].sum() / T)


def ping_share(p):
    """The share of a piece's energy after its first 8 ms within +-60 Hz of its strongest frequency: a piece
    that holds more than 0.6 there is one pitch (a ping), left out of the debris (it would make a tune)."""
    q = p[int(0.008 * SR):]
    if len(q) < 256:
        return 0.0
    Y = np.abs(np.fft.rfft(q * np.hanning(len(q)), 1 << 15)) ** 2
    f = np.fft.rfftfreq(1 << 15, 1 / SR)
    i = int(np.argmax(Y))
    return float(Y[(f > f[i] - 60) & (f < f[i] + 60)].sum() / (Y.sum() + 1e-30))


class ChunkPool:
    """A material's real pieces, each whole to its own decay (cut at 44 dB under its peak: no piece is chopped
    while still sounding), with its recording, its rate re the size's, its length and spectrum; identical pieces
    (two recordings that share a take) kept once; pieces that ping (ping_share > 0.6) left out."""
    def __init__(self, items):
        self.p, self.src, self.mult, self.cent, self.mid, self.hf = [], [], [], [], [], []
        seen = set()
        for p, src, mult in items:
            c, hf, _, mid = spec_shares(p)
            key = (len(p), round(c))
            if key in seen or ping_share(p) > 0.6:
                continue
            seen.add(key)
            self.p.append(p)
            self.src.append(src)
            self.mult.append(mult)
            self.cent.append(c)
            self.mid.append(mid)
            self.hf.append(hf)
        self.order = sorted(range(len(self.p)), key=lambda i: len(self.p[i]))  # short -> long

    def __len__(self):
        return len(self.p)


def chunk_pool(s, mat):
    k = ("chunkpool", mat)
    if k in _CACHE:
        return _CACHE[k]
    grp = "rock" if mat in ("stone", "marble") else mat
    items = []
    for key, mult in CHUNK_SRC[grp]:
        for p in S.cut_pieces(src_load(s, key), max_s=0.6, min_s=CHUNK_MIN_S, end_db=-44.0, lead_db=-4.0):
            items.append((p, name_of(key), mult))
    P = ChunkPool(items)
    if grp == "rock":  # stone and marble: the pieces dealt alternately (by length), so no piece is in both
        for m, r in (("stone", 0), ("marble", 1)):
            keep = [i for n_, i in enumerate(P.order) if n_ % 2 == r]
            Q = ChunkPool([])
            for i in keep:
                for a in ("p", "src", "mult", "cent", "mid", "hf"):
                    getattr(Q, a).append(getattr(P, a)[i])
            Q.order = sorted(range(len(Q.p)), key=lambda j: len(Q.p[j]))
            _CACHE[("chunkpool", m)] = Q
        return _CACHE[k]
    _CACHE[k] = P
    return P


def burst_times(n, span, rng, min_gap=0.008):
    """A burst's onsets (s, from 0): one piece; two pieces 15-60 ms apart (log-uniform); or n pieces over span
    on log-normal gaps (sigma 0.6) widening as they settle, redrawn until the gaps are irregular (CV >= 0.35,
    no two neighbours within 15% of each other: never a roll) and none under min_gap (8 ms: never a flam).
    A draw that cannot be met raises (it is never kept silently)."""
    if n == 1:
        return [0.0]
    if n == 2:
        return [0.0, float(np.exp(rng.uniform(np.log(0.015), np.log(0.06))))]
    for _ in range(2000):
        g = np.exp(rng.normal(0.0, 0.6, n - 1)) * (1 + 0.3 * np.arange(n - 1))
        g = g / g.sum() * span
        nb = np.abs(np.diff(g)) / np.maximum(g[1:], g[:-1])
        if g.min() >= min_gap and g.std() / g.mean() >= 0.35 and (len(nb) == 0 or nb.min() >= 0.15):
            return [0.0] + list(np.cumsum(g))
    raise ValueError("burst_times: no irregular draw of %d pieces over %.3f s" % (n, span))


def chunk_body(s, mat, k, rate):
    """The burst's body: the material's k-th real low hit (CHUNK_BODY), LP, tail shelved (ice: a snow crunch and a
    thick glass thunk, Kenney's impactGlass_heavy, 4 dB under it)."""
    key, f = CHUNK_BODY[mat][k % len(CHUNK_BODY[mat])]
    b = trim_take(src_load(s, key, rate), end_db=-40, fade_ms=60)
    if mat == "ice":
        g = trim_take(src_load(s, "lav:" + KI + "impactGlass_heavy_%03d.ogg" % (k % 5), rate), end_db=-40, fade_ms=60)
        b = at(0, (0, align(b, 0.002)), (0, align(to_lead(lp(g, 2000, 2), b, -4.0), 0.002)))
    b, _ = tame_partials(lp(b, f, 2), t0=0.01, lo=150, hi=4000, thr=8.0, n=3, max_cut=10.0)  # a thunk, not a note
    # HP 120 Hz (ice 180): the body sits in the chunk band, never a boom under it
    return S.tail_shelf(hp(lp(b, f, 2), 180 if mat == "ice" else 120, 2), 0.08, -10, 150, 0.04), name_of(key)


class ChunkDeal:
    """Who used which piece (10.17): within a material no piece leads twice, the two takes of a size share no
    piece, and each next pick prefers the pieces used least so far; the count per piece is reported."""
    def __init__(self):
        self.use, self.leads, self.size_used, self.body_k, self.cent = {}, set(), {}, {}, {}

    def count(self, mat, i):
        return self.use.get((mat, i), 0)


def chunk_draw(s, mat, size, take, rng, deal):
    """One draw of a burst (see chunk_burst). Returns (samples, onsets, picks)."""
    c = CHUNK_SIZE[size]
    P = chunk_pool(s, mat)
    m = len(P)
    lo_, hi_ = c["win"]
    win = P.order[int(lo_ * m): max(int(lo_ * m) + 12, int(hi_ * m))]
    taken = deal.size_used.get((mat, size), set())
    n = c["n"] if size != 4 else (1 if rng.uniform() < 0.3 else 2)
    perm = {i: float(rng.uniform()) for i in win}
    free = [i for i in win if i not in taken] or list(win)
    # the lead: a piece with a body (most of its energy in the chunk band; ice: a glass piece), never a lead before
    glassy = mat == "ice"
    lead_ok = [i for i in free if (mat, i) not in deal.leads and
               ((P.src[i].startswith("bfh1_glass") and P.hf[i] < 0.9) if glassy else
                (P.mid[i] >= 0.2 and P.cent[i] <= CHUNK_PIECE_CENT[mat]))]
    if not lead_ok:
        lead_ok = [i for i in free if (mat, i) not in deal.leads] or free
    lead = sorted(lead_ok, key=lambda i: (deal.count(mat, i), -P.mid[i] if not glassy else P.hf[i], perm[i]))[
        int(rng.integers(0, min(6, len(lead_ok))))]
    picks, used_src = [lead], {P.src[lead]}
    while len(picks) < n:
        cand = [i for i in free if i not in picks and P.hf[i] < CHUNK_PIECE_HF[mat] and deal.count(mat, i) < CHUNK_MAX_USE] or \
            [i for i in free if i not in picks and P.hf[i] < CHUNK_PIECE_HF[mat]] or \
            [i for i in win if i not in picks and i not in taken] or [i for i in win if i not in picks]
        # a new recording first, then the pieces used least, a bright piece (over CHUNK_PIECE_CENT: the clicks of a
        # stone run) counted as used twice more, the darker pieces a little more likely
        cand = sorted(cand, key=lambda i: (P.src[i] in used_src, deal.count(mat, i) + 2 * (P.cent[i] > CHUNK_PIECE_CENT[mat]),
                                           perm[i] * (0.5 + P.cent[i] / 4000.0)))
        if not cand:
            raise ValueError("chunk %s %d: pool too small" % (mat, size))
        picks.append(cand[0])
        used_src.add(P.src[cand[0]])
    if n >= 3 and len(used_src) < 3:
        raise ValueError("chunk %s %d: fewer than 3 recordings" % (mat, size))
    span = c["span"] * rng.uniform(0.7, 1.3)
    ts = [0.002 + t for t in burst_times(n, span, rng)]
    r0 = c["rate"] * CHUNK_RATE[mat]
    parts = []
    for k, (t, j) in enumerate(zip(ts, picks)):
        pc = varispeed(P.p[j], r0 * P.mult[j] * rng.uniform(0.94, 1.06))
        pc = lp(pc, c["lp"] + (CHUNK_LP[mat] if not P.src[j].startswith("footstep") else 0), 2)
        pc = pc / (rms_env(pc, 10.0).max() + 1e-12)
        gdb = 0.0 if k == 0 else min(-1.0, -2.0 - 7.0 * (k - 1) / max(1, n - 2) + rng.uniform(-2, 2))
        parts.append((t, ease(pc, 2.0) * db(gdb)))
    deb = hp(at(0, *parts), 70, 2)
    y = deb
    bdb = CHUNK_ICE_BODY[size] if mat == "ice" else c["body"]
    body = None
    if bdb is not None:
        bk = deal.body_k.get(mat, 0)
        b, body = chunk_body(s, mat, bk, rng.uniform(0.88, 1.0) * (0.9 if mat == "ice" else 1.0))
        if size in CHUNK_BODY_S:
            b = S.fade_after(align(b, 0.0), CHUNK_BODY_S[size], 0.05)
        y = at(0, (0, y), (0.002, align(to_lead(b, parts[0][1], bdb), 0.0)))
    if mat in ("stone", "marble") and size >= 120:
        # the middle a big break has (400 Hz-1.4 kHz, between the body and the clatter): a real rock break's
        # first 90 ms (bfh1_rock_breaking_01-03), band-passed, notched, -5 dB re the lead
        f = "bfh1_rock_breaking_%02d" % (1 + (CHUNK_SIZES.index(size) * 2 + take + (mat == "marble")) % 3)
        br = trim_take(src_load(s, "lav:" + B + f + ".ogg", rng.uniform(0.8, 0.92)), end_db=-46, fade_ms=60)
        br, _ = tame_partials(bp(br, 300, 1500, 2), thr=8.0, n=3)
        y = at(0, (0, y), (0.003, align(to_lead(head(br, 0.09, 0.05), parts[0][1], -5.0), 0.0)))
    if mat in ("stone", "marble") and size == 400:
        y = S.soft_sat(y, 0.5)
    if mat == "marble":
        y = peq(y, 2500, 1.5, 0.8)
    if mat == "ice":
        y = shelf(hp(y, 120, 2), 8000, -4.0)
    if mat == "ward":
        y = shelf(hp(y, 100, 2), 8000, -4.0)
        if size >= 40:
            f0 = rng.uniform(500, 560)
            bl = partials(0.3, [(f0, 1.0), (f0 * 1.62, 0.5), (f0 * 2.31, 0.3)], rng, glide=0.2, rise_s=0.006,
                          decay_s=0.05 + 0.02 * CHUNK_SIZES.index(size))
            y = at(0, (0, y), (0.003, to_lead(bl, deb, -14.0)))
    y = fin(y, "chunk", 0.0, last_on=ts[-1], room=False, after=c["after"], tail_frac=0.0,
            notch=dict(t0=0.02, thr=9.0, n=2, max_cut=8.0) if mat in ("ice", "ward") else None)
    return y, ts, picks, body


def chunk_check(y, mat, size, take, ts, other=None):
    """The burst's measured faults (10.17): spectrum, centroid re the breaks burst and within an octave of the
    size's other take (other: its centroid), the end (>= 50 ms after the last onset). [] when it passes."""
    cen, hf, hf8, mid = spec_shares(y)
    bad = []
    if other and max(cen, other) / min(cen, other) > 2.0:
        bad.append("cent %.0f vs the other take's %.0f" % (cen, other))
    if hf > CHUNK_HF[mat]:
        bad.append("hf %.0f%%" % (hf * 100))
    if hf8 > db(-15) ** 2:
        bad.append(">8k %.1f dB" % (10 * np.log10(hf8 + 1e-12)))
    if mid < CHUNK_MID[mat]:
        bad.append("mid %.0f%%" % (mid * 100))
    if cen > 2.0 * CHUNK_REF_CENT[mat][size][take - 1]:
        bad.append("cent %.0f" % cen)
    if len(y) / SR < ts[-1] + 0.05:
        bad.append("end %.0f ms after the last onset" % ((len(y) / SR - ts[-1]) * 1000))
    return bad


def chunk_burst(s, mat, size, take, deal):
    """One burst (10.17): n DIFFERENT real pieces of the material (size 4: one or two), each whole to its own
    decay, the lead a piece with a body (most of its energy in 180-1400 Hz; ice: a glass piece) that has never led
    another burst of the material; small sizes draw the shorter pieces, big ones the longer, never the faint
    crumbs; on irregular gaps (burst_times); each its own continuous rate (the size's base x the recording's x
    0.94-1.06; marble 1.06x), LP at the size's frequency, levelled by its loudest 10 ms, the lead the loudest.
    From size 40 a real low hit of the material under the lead (ice: a thick real glass thunk under every size);
    stone/marble 120/400 a real rock break's middle band. Marble +2 dB at 3 kHz; ice HP 120, -4 dB above 8 kHz;
    ward: its own glass over real stones, -4 dB above 8 kHz, a soft synthetic bloom from 40. Dry (the ChunkSound
    bus has its room), band 70 Hz-10 kHz, +3 dB on the lead's attack; the end rule after the last piece.
    Redrawn (up to 40 times) until chunk_check passes; the best draw is kept and reported otherwise."""
    rng = G.rng_for("l1:chunk:%s:%d:%d" % (mat, size, take))
    best = None
    for k in range(40):
        y, ts, picks, body = chunk_draw(s, mat, size, take, rng, deal)
        bad = chunk_check(y, mat, size, take, ts, deal.cent.get((mat, size)))
        if best is None or len(bad) < len(best[4]):
            best = (y, ts, picks, body, bad, k)
        if not bad:
            break
    y, ts, picks, body, bad, k = best
    for i in picks:
        deal.use[(mat, i)] = deal.count(mat, i) + 1
    deal.leads.add((mat, picks[0]))
    deal.cent[(mat, size)] = spec_shares(y)[0]
    deal.size_used.setdefault((mat, size), set()).update(picks)
    if body is not None:
        deal.body_k[mat] = deal.body_k.get(mat, 0) + 1
    return y, ts, picks, body, bad, k


def build_chunks(s, out=SFX):
    """Every burst, small sizes first (the leads with the most body go to the bursts that have no body layer), into
    out; the deal's report."""
    made = []
    deal = ChunkDeal()
    res = {}
    for mat in CHUNK_MATS:
        for size in CHUNK_SIZES:
            for take in range(1, CHUNK_TAKES + 1):
                res[(mat, size, take)] = chunk_burst(s, mat, size, take, deal)
    lev = {}
    for key, r in res.items():
        lev[key] = level_l1(seal(r[0]), None, max_gr=CHUNK_LIM, t_short=CHUNK_T100[key[0]][key[1]], cap=99.0)
    # loudness rises with size within each take: a burst the limiter budget left under its target can sit below the
    # next smaller one, so walking down the sizes each burst is turned down (gain only) to CHUNK_STEP under the next
    # bigger one
    for mat in CHUNK_MATS:
        for take in range(1, CHUNK_TAKES + 1):
            top = None
            for size in reversed(CHUNK_SIZES):
                y, gr = lev[(mat, size, take)]
                if top is not None and k100(y) > top - CHUNK_STEP:
                    y = y * db(top - CHUNK_STEP - k100(y))
                    lev[(mat, size, take)] = (y, gr)
                top = k100(y)
    for mat in CHUNK_MATS:
        for size in CHUNK_SIZES:
            for take in range(1, CHUNK_TAKES + 1):
                y, ts, picks, body, bad, k = res[(mat, size, take)]
                y, gr = lev[(mat, size, take)]
                y = write_wav(os.path.join(out, "chunk_burst_%s_%d_%d.wav" % (mat, size, take)), seal(y))
                made.append((mat, size, take, y, gr, len(ts)))
                P = chunk_pool(s, mat)
                print("  chunk_burst_%s_%d_%d %.3f s, %d pieces (%s)%s, onsets %s ms, draw %d, GR %.1f%s" % (
                    mat, size, take, len(y) / SR, len(ts), ", ".join(P.src[i] for i in picks),
                    " + body " + body if body else "", "/".join("%.0f" % ((t - ts[0]) * 1000) for t in ts), k, gr,
                    ("  CHECK: " + "; ".join(bad)) if bad else ""), flush=True)
    for mat in CHUNK_MATS:
        P = chunk_pool(s, mat)
        cnt = [deal.count(mat, i) for i in range(len(P))]
        print("  deal %-6s %d pieces from %d recordings; a piece is in at most %d of the material's %d bursts; "
              "%d pieces used" % (mat, len(P), len(set(P.src)), max(cnt), len(CHUNK_SIZES) * CHUNK_TAKES,
                                  sum(1 for v in cnt if v)), flush=True)
    return made


# ---------------------------------------------------------------------------------------------
# The ladder's L1 (art/audio/sfx_ladder/<event>_L1.wav), rebuilt with the findings fixed: the same builders
# as the set, so the ladder's L1 IS the game file (the walk: four of the set's steps)
WALK = [8, 7, 9, 10]  # the set's Kenney takes in the ladder walk's order (footstep02 - the pick -, 00, 04, 06)


def walk(files):
    """Four steps on the ladder's natural walk (512, 491 and 538 ms apart, the feet 0/-1.3/-0.4/-1.6 dB)."""
    return at(0, *[(t, y * db(g)) for t, y, g in zip(S.STEP_TIMES, files, S.STEP_GAINS)])


LADDER_L1 = [
    ("world_column_crash_1", "world_column_crash", lambda s: column_crash(s, 1)),
    ("world_rubble_1", "world_rubble", lambda s: rubble(s, 1)),
    ("world_wood_hit_2", "world_wood_hit", lambda s: wood_hit(s, 2)),
    ("body_flesh_hit_1", "body_flesh_hit", lambda s: flesh_hit(s, 1)),
    ("world_step_stone_seq", "world_step_stone", None),
    ("cast_fire_impact_1", "cast_fire_impact", fire_impact),
    ("world_ice_shatter_1", "world_ice_shatter", ice_shatter),
    ("cast_lock_1", "cast_lock", lambda s: lock(s, 1)),
]


def ladder_l1(s, name):
    """(samples, limiter GR) of one ladder event at L1, levelled as the game file is (level_l1)."""
    for n, group, fn in LADDER_L1:
        if n != name:
            continue
        if fn is None:
            steps = [seal(level_l1(seal(step(s, k)), group)[0]) for k in WALK]
            return seal(walk(steps)), 0.0
        y, gr = level_l1(seal(fn(s)), group)
        return seal(y), gr
    raise KeyError(name)


def build_ladder_l1(s):
    os.makedirs(S.LADDER, exist_ok=True)
    made = []
    for name, group, _ in LADDER_L1:
        y, gr = ladder_l1(s, name)
        y = write_wav(os.path.join(S.LADDER, "%s_L1.wav" % name), y)
        made.append((name, group, y, gr))
        print("  ladder %-24s L1 %.2f s  GR %.1f" % (name, len(y) / SR, gr), flush=True)
    return made


# ---------------------------------------------------------------------------------------------
# Measures for the report and the reels' .txt
def row(stem, group, y, gr, loop=False):
    if loop:
        return "%-30s loop %5.2f s  LUFS-I %.1f (target %d)" % (stem, len(y) / SR, G.lufs_i(y) if hasattr(G, "lufs_i")
                                                                    else G.lufs_m_max(y), TARGET[group])
    m = S.measure(y)
    fr, fq, _ = partial(y)
    t_s = t100(group) if group in T100_OFFSET else None
    return ("%-30s %5.2f s  100 ms %6.1f LUFS (%s)  400 ms %6.1f  GR %.1f  dBTP %5.1f  rise %4.1f ms  tail %4.0f ms  "
            "onsets %2d  gap CV %s  ring %5.1f dB  steady partial %3.0f%% @ %4.0f Hz") % (
        stem, len(y) / SR, k100(y), ("%+.1f re T100" % (k100(y) - t_s)) if t_s is not None else "-", G.lufs_m_max(y), gr,
        G.true_peak_db(y), m["rise_ms"], m["tail_ms"], m["onsets"], ("%.2f" % m["gap_cv"]) if m["onsets"] >= 3 else "  - ",
        m["ring_db"], fr * 100, fq)


def _mp3(x, stem):
    import subprocess
    pk = G.true_peak_db(x)
    if pk > CEIL:
        x = x * db(CEIL - pk)
    wav = stem + ".wav"
    sf.write(wav, x, SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-codec:a", "libmp3lame", "-b:a", "256k", stem + ".mp3"], check=True)
    os.remove(wav)
    return len(x) / SR


CATS = [  # the reel's categories, in order (group prefixes)
    ("Stone and marble", ["world_column_crash", "world_column_crack", "world_column_groan", "world_rubble"]),
    ("Wood", ["world_wood_hit", "world_wood_burn"]),
    ("Fire", ["world_torch"]),
    ("Water", ["world_fountain"]),
    ("Body hits, bones, sever, stab, cut", ["body_flesh_hit", "body_bone_crack", "body_sever", "body_stab", "body_cut"]),
    ("Footsteps and cloth", ["world_step_stone", "world_robe_move", "world_robe_turn", "world_robe_sudden"]),
    ("Casting and school casts/impacts", ["cast_draw_core", "cast_draw_shimmer", "cast_draw_air", "cast_spark",
                                          "cast_cancel", "cast_misfire", "cast_placeholder_cast", "cast_placeholder_impact"]),
    ("UI-like cues", ["cast_lock", "cast_perfect_bell"]),
    ("Ward", ["cast_ward_hum", "cast_ward_crack"]),
    ("Ambience", ["world_night_bed", "world_owl_far"]),
]
LOOP_S = 4.0  # a loop is heard for its first 4 s in the reel (faded 0.3 s in and out)


def set_reel(made, stem):
    """sfx_l1_reel: every file of the set once, grouped by category (every take of an event back to back, 0.35 s
    apart; 1.0 s between events, 2.0 s between categories), each at its game loudness (as written; no matching).
    Loops play their first 4 s with 0.3 s fades."""
    by = {}
    for stem_, group, loop, y, gr in made:
        by.setdefault(group, []).append((stem_, loop, y, gr))
    parts, lines, t = [np.zeros(int(0.8 * SR))], [], 0.8
    first_cat = True
    for cat, groups in CATS:
        if not first_cat:
            parts.append(np.zeros(int(1.0 * SR)))
            t += 1.0
        first_cat = False
        lines.append("")
        lines.append(cat.upper())
        for gi, g in enumerate(groups):
            for k, (stem_, loop, y, gr) in enumerate(by.get(g, [])):
                if k or gi:
                    gap = 0.35 if k else 1.0
                    parts.append(np.zeros(int(gap * SR)))
                    t += gap
                if loop:
                    n, f = int(LOOP_S * SR), int(0.3 * SR)
                    y = y[:n].copy()
                    y[:f] *= rc(f)
                    y[-f:] *= 1 - rc(f)
                lines.append("%8.2f s  %-28s %s" % (t, stem_, "(loop, first 4 s)" if loop else "%.2f s" % (len(y) / SR)))
                parts.append(y)
                t += len(y) / SR
            if g == "cast_spark" and by.get(g):
                # the sparks as the game plays them while drawing: a random take every 80 ms +-50% (tuning.json
                # sound.spark_tick_interval_s), 3 s, so the stream is heard, not only single ticks
                rng = G.rng_for("reel:spark_stream")
                ys = [y_ for _, _, y_, _ in by[g]]
                st, tt = np.zeros(int(3.1 * SR)), 0.0
                while tt < 3.0:
                    y_ = ys[int(rng.integers(0, len(ys)))]
                    i0 = int(tt * SR)
                    st[i0:i0 + len(y_)] += y_[: len(st) - i0]
                    tt += 0.08 * rng.uniform(0.5, 1.5)
                parts.append(np.zeros(int(1.0 * SR)))
                t += 1.0
                lines.append("%8.2f s  %-28s %s" % (t, "(spark stream)", "3 s: random takes every 80 ms +-50%, as while drawing"))
                parts.append(st)
                t += len(st) / SR
    parts.append(np.zeros(int(1.0 * SR)))
    dur = _mp3(np.concatenate(parts), stem)
    with open(stem + ".txt", "w") as f:
        f.write("Ordan SFX at L1 \"game-crisp\" (%s.mp3, %.1f s): every file of art/audio/sfx once, at its GAME loudness\n"
                % (os.path.basename(stem), dur))
        f.write("(as the game plays it: no matching). Grouped by category; the takes of an event back to back 0.35 s apart,\n"
                "1 s between events, 2 s between categories. Loops: their first 4 s. Built by tools/sfx_grounded.py --l1.\n")
        f.write("\n".join(lines) + "\n")
    return dur


def chunk_reel(made, stem):
    """sfx_l1_chunks: per material, sizes 4 -> 400 (take 1), then 4 -> 400 again (take 2); 0.5 s between bursts,
    1.2 s between the two runs, 2.5 s between materials; at game loudness (as written)."""
    parts, lines, t = [np.zeros(int(0.8 * SR))], [], 0.8
    for mi, mat in enumerate(CHUNK_MATS):
        if mi:
            parts.append(np.zeros(int(2.5 * SR)))
            t += 2.5
        lines.append("")
        lines.append(mat.upper())
        for take in range(1, CHUNK_TAKES + 1):
            if take > 1:
                parts.append(np.zeros(int(1.2 * SR)))
                t += 1.2
            for si, size in enumerate(CHUNK_SIZES):
                y = [m[3] for m in made if m[0] == mat and m[1] == size and m[2] == take][0]
                if si:
                    parts.append(np.zeros(int(0.5 * SR)))
                    t += 0.5
                lines.append("%8.2f s  chunk_burst_%s_%d_%d  (%.3f s)" % (t, mat, size, take, len(y) / SR))
                parts.append(y)
                t += len(y) / SR
    parts.append(np.zeros(int(1.0 * SR)))
    dur = _mp3(np.concatenate(parts), stem)
    with open(stem + ".txt", "w") as f:
        f.write("Ordan chunk bursts at L1 (%s.mp3, %.1f s): art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav from REAL recorded\n"
                "debris (tools/sfx_grounded.py --chunks). Per material: sizes 4, 12, 40, 120, 400 (take 1), then the same run\n"
                "again (take 2); 0.5 s between bursts, 1.2 s between the runs, 2.5 s between materials. Game loudness (as\n"
                "written: the breaks branch's bursts' 100 ms loudness per material and size, made to rise with size within\n"
                "each take); the ChunkSound bus adds the court room in the game, so they are dry here.\n" % (os.path.basename(stem), dur))
        f.write("\n".join(lines) + "\n")
    return dur


def before_after_reel(s, orig_dir, stem):
    """sfx_l1_before_after: the 8 ladder events, each: the original set's file, 0.8 s, the final L1; 2 s between
    events. Each pair is matched on heard() (the mean of its 400 ms and 100 ms loudness), turned DOWN to the
    quieter. The two ladder-only events (fire impact, ice shatter) have no file in the original set: their
    "before" is the grounded pick (the ladder's L0)."""
    parts, lines, t = [np.zeros(int(0.8 * SR))], [], 0.8
    for k, (name, group, _) in enumerate(LADDER_L1):
        if name == "world_step_stone_seq":
            ob = [seal(G.load(os.path.join(orig_dir, "world_step_stone_%02d.wav" % i))) for i in WALK]
            before, src = seal(walk(ob)), "original world_step_stone_%s as the ladder's walk" % "/".join("%02d" % i for i in WALK)
        elif name in ("cast_fire_impact_1", "world_ice_shatter_1"):
            before = G.load(os.path.join(S.LADDER, name + "_L0.wav"))
            src = "no file in the original set: the grounded pick (%s_L0)" % name
        else:
            before, src = G.load(os.path.join(orig_dir, name + ".wav")), "original art/audio/sfx/%s.wav" % name
        after = G.load(os.path.join(S.LADDER, name + "_L1.wav"))
        ref = min(S.heard(before), S.heard(after))
        if k:
            parts.append(np.zeros(int(2.0 * SR)))
            t += 2.0
        lines.append("")
        lines.append("event %d  %s" % (k + 1, name))
        for lab, y, what in (("before", before, src), ("L1", after, "the final L1 (= the game file)" if "seq" not in name
                                                       and name not in ("cast_fire_impact_1", "world_ice_shatter_1") else "the final L1")):
            if lab == "L1":
                parts.append(np.zeros(int(0.8 * SR)))
                t += 0.8
            y = y * db(ref - S.heard(y))
            lines.append("%8.2f s  %-6s %s  (%.2f s; in the reel 400 ms %.1f, 100 ms %.1f LUFS)" % (
                t, lab, what, len(y) / SR, G.lufs_m_max(y), k100(y)))
            parts.append(y)
            t += len(y) / SR
    parts.append(np.zeros(int(1.0 * SR)))
    dur = _mp3(np.concatenate(parts), stem)
    with open(stem + ".txt", "w") as f:
        f.write("Ordan SFX before/after (%s.mp3, %.1f s): the 8 style-ladder events, each: BEFORE (the original set's file),\n"
                "0.8 s, AFTER (the final L1); 2 s between events. Each pair is matched on the mean of its loudest 400 ms and\n"
                "loudest 100 ms and turned DOWN to the quieter, so louder never wins.\n" % (os.path.basename(stem), dur))
        f.write("\n".join(lines) + "\n")
    return dur


def chosen_reel(stem):
    """sfx_l1_chosen_vs_final: the 8 ladder events, each: the L1 Guy picked (the ladder as he heard it, git
    fdf22dd, kept as art/audio/sfx_ladder/<event>_L1_chosen.wav), 0.8 s, the final L1 (= the game file); 2 s
    between events; each pair matched on heard() and turned DOWN to the quieter, so the drift is heard, not the
    level."""
    parts, lines, t = [np.zeros(int(0.8 * SR))], [], 0.8
    for k, (name, group, _) in enumerate(LADDER_L1):
        chosen = G.load(os.path.join(S.LADDER, name + "_L1_chosen.wav"))
        final = G.load(os.path.join(S.LADDER, name + "_L1.wav"))
        ref = min(S.heard(chosen), S.heard(final))
        if k:
            parts.append(np.zeros(int(2.0 * SR)))
            t += 2.0
        lines.append("")
        lines.append("event %d  %s" % (k + 1, name))
        for lab, y, what in (("chosen", chosen, "the ladder's L1 as Guy picked it (fdf22dd)"), ("final", final, "the final L1")):
            if lab == "final":
                parts.append(np.zeros(int(0.8 * SR)))
                t += 0.8
            y = y * db(ref - S.heard(y))
            c = spec_shares(y)[0]
            lines.append("%8.2f s  %-6s %s  (%.2f s; centroid %.0f Hz; in the reel 100 ms %.1f LUFS)" % (
                t, lab, what, len(y) / SR, c, k100(y)))
            parts.append(y)
            t += len(y) / SR
    parts.append(np.zeros(int(1.0 * SR)))
    dur = _mp3(np.concatenate(parts), stem)
    with open(stem + ".txt", "w") as f:
        f.write("Ordan SFX: the L1 Guy picked vs the final L1 (%s.mp3, %.1f s): the 8 style-ladder events, each: CHOSEN (the\n"
                "ladder's L1 as heard on sfx_style_ladder, git fdf22dd), 0.8 s, FINAL (the game file after the findings were\n"
                "fixed); 2 s between events. Each pair is matched on the mean of its loudest 400 ms and 100 ms and turned DOWN\n"
                "to the quieter, so louder never wins: listen for drift in character (brightness, attack, length).\n"
                % (os.path.basename(stem), dur))
        f.write("\n".join(lines) + "\n")
    return dur
