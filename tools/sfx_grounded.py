#!/usr/bin/env python3
"""Grounded sound effects (docs/style/sound_style.md): real CC0 recordings, game-polished.

    python3 tools/sfx_grounded.py --fetch SRC            # the sources (pinned) into SRC
    python3 tools/sfx_grounded.py --src SRC --ab         # art/audio/sfx_ab/<event>_{A,B,C}.wav + report
    python3 tools/sfx_grounded.py --src SRC --ab --reel STEM   # and STEM.mp3/.txt/.png (A/B/C reel)
    python3 tools/sfx_grounded.py --measure FILE...      # the section 6/7 numbers for any wav
    python3 tools/sfx_grounded.py --src SRC --style [N ...] [--ladder STEM]
                                   # the style levels (docs/style/sound_style.md, "Style levels"), default
                                   # 0-3, into art/audio/sfx_ladder/<event>_L<n>.wav (+ the ladder reel)
    python3 tools/sfx_grounded.py --src SRC --l1 [--only STEM ...]  # THE SET at L1 (Guy's pick, section 10):
                                   # every art/audio/sfx/*.wav and the ladder's L1, tools/sfx_l1.py
    python3 tools/sfx_grounded.py --src SRC --chunks                # art/audio/sfx/chunk_burst_*.wav at L1
    python3 tools/sfx_grounded.py --src SRC --l1 --chunks --l1-reels DIR   # and the listening reels into DIR

A is the original take (sound/sfx @ 1446ef8, art/audio/sfx/, unchanged). B is the guide's grounded
polish, moderate. C is a second grounded option, a real choice rather than B with a few dB moved: another
real take or layer balance (a heavier hit, a denser real debris fall, another break or click), set so
its difference survives loudness matching. Both follow the steps of the guide's pipeline (section 2),
in its order:

    select -> trim (start at digital zero) -> gentle transient shaping (<= +4 dB, the rise kept)
    -> plain EQ (mud, hiss) -> light denoise -> layers (impact / short low body / real debris)
    -> one soft saturation where it adds weight -> the short court room -> one limiter pass (<= 2 dB)

There is no bit-depth or sample-rate reduction, no stepped amplitude, no pitch quantizing and no
synthesized grains anywhere in this tool: every material is a recording, every rate change is a
continuous varispeed (a size choice), and the debris is real recorded pieces scattered on an
irregular decaying process. Each event has its own RNG seeded by its name: every run makes the same
bytes. Sources and licences: art/CREDITS.md ("Grounded A/B takes").

Needs: python3, numpy, scipy, soundfile, pyloudnorm, matplotlib (reel only), ffmpeg, git.
"""
import argparse
import os
import subprocess
import sys
from fractions import Fraction

import numpy as np
import soundfile as sf
from scipy import signal

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import gen_sfx as G  # noqa: E402  (the original builder: loader, filters, loudness meters)

SR = G.SR
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SFX = os.path.join(ROOT, "art", "audio", "sfx")
AB = os.path.join(ROOT, "art", "audio", "sfx_ab")
CEIL = G.CEILING_DBTP

# Extra sources on top of gen_sfx's (same pinned commits) and the VCSL instruments.
VCSL = ("https://github.com/sgossner/VCSL", "c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e")
LAV_EXTRA = ["kenney_impactsounds/Audio", "kenney_rpgaudio/Audio"]
CONQ_EXTRA = ["crush-", "kick-", "punch-", "crackle-", "death-thud-big-"]
VCSL_PATHS = ["LICENSE", "Idiophones/Struck Idiophones/Claves", "Idiophones/Struck Idiophones/Hand Bells, Nepalese"]

# Loudness: gen_sfx's TARGET (LUFS-M max), and the new events'.
TARGET = dict(G.TARGET)
TARGET.update({"cast_fire_impact": -22, "world_ice_shatter": -22})


# ---------------------------------------------------------------------------------------------
# Sources
class Src:
    def __init__(self, root, vcsl=None):
        self.root = root
        self.vcsl = vcsl or os.path.join(root, "VCSL")

    def lav(self, rel, speed=1.0):
        return G.load(os.path.join(self.root, "lav", rel), speed) * 0.5  # the packs are stereo-summed

    def conq(self, stem, speed=1.0):
        return G.load(G._conq(self.root, stem), speed)

    def vc(self, rel, speed=1.0):
        return G.load(os.path.join(self.vcsl, rel), speed)


def fetch(src):
    G.fetch(src)
    lav = os.path.join(src, "lav")
    subprocess.run(["git", "-C", lav, "checkout", "-q", G.LAV[1], "--"] + LAV_EXTRA, check=True)
    cq = os.path.join(src, "conquest")
    ls = subprocess.run(["git", "-C", cq, "ls-tree", "-r", "--name-only", G.CONQ[1], "--", "client/sounds"],
                        capture_output=True, text=True, check=True).stdout.split()
    want = [f for f in ls if any(os.path.basename(f).startswith(p) for p in CONQ_EXTRA)]
    subprocess.run(["git", "-C", cq, "checkout", "-q", G.CONQ[1], "--"] + want, check=True)
    vp = os.path.join(src, "VCSL")
    if not os.path.isdir(vp):
        subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", VCSL[0], vp], check=True)
    subprocess.run(["git", "-C", vp, "checkout", "-q", VCSL[1], "--"] + VCSL_PATHS, check=True)


# ---------------------------------------------------------------------------------------------
# Pipeline steps
def db(v):
    return 10 ** (v / 20)


def varispeed(x, rate):
    """Tape-style speed change (pitch with it), continuous: any rate, never a note."""
    if abs(rate - 1.0) < 1e-4:
        return x.copy()
    fr = Fraction(1.0 / rate).limit_denominator(400)
    return signal.resample_poly(x, fr.numerator, fr.denominator)


def rms_env(x, ms):
    w = max(1, int(ms * SR / 1000))
    c = np.cumsum(np.concatenate([[0.0], x ** 2]))
    e = np.empty(len(x))
    h = w // 2
    i = np.arange(len(x))
    a, b = np.clip(i - h, 0, len(x)), np.clip(i - h + w, 0, len(x))
    e = (c[b] - c[a]) / np.maximum(1, b - a)
    return np.sqrt(e)


def rc(n):
    """A raised-cosine rise of n samples (0 -> 1)."""
    return 0.5 - 0.5 * np.cos(np.pi * np.arange(n) / max(1, n))


def trim_take(x, on_db=-36.0, pre_ms=1.5, fade_in_ms=1.0, end_db=-42.0, fade_ms=80.0, start_s=None, max_s=None):
    """Step 2. Start at the last zero crossing before the attack (or at start_s), a raised-cosine
    fade-in so the file starts at digital zero; end with a raised-cosine fade that begins where the
    material's own decay reaches end_db re its peak (never a fixed length)."""
    e = rms_env(x, 1.0)
    pk = e.max() + 1e-12
    if start_s is None:
        on = int(np.argmax(e > pk * db(on_db)))
        on = max(0, on - int(pre_ms * SR / 1000))
    else:
        on = int(start_s * SR)
    zc = np.nonzero(np.diff(np.signbit(x[max(0, on - 400): on + 1])))[0]
    if len(zc):
        on = max(0, on - 400) + zc[-1] + 1
    y = x[on:]
    if max_s:
        y = y[: int(max_s * SR)]
    e = rms_env(y, 10.0)
    above = np.nonzero(e > e.max() * db(end_db))[0]
    a = above[-1] if len(above) else len(y) - 1
    nf = int(fade_ms * SR / 1000)
    end = min(len(y), a + nf)
    y = y[:end].copy()
    f0 = max(0, end - nf)
    y[f0:] *= 1 - rc(end - f0)
    ni = max(1, int(fade_in_ms * SR / 1000))
    y[:ni] *= rc(ni)
    return y


def ease(x, ms=1.5, at_db=-24.0):
    """Clean onsets (7.7): a raised-cosine ease of ms over a take's first click, starting just
    before it, so a sharp recorded click rises over >= 0.5 ms instead of at once. The click is the
    first point of a 0.5 ms envelope above at_db re the take's peak; a quiet lead-in before it (a
    scuff before a heel) is kept, dipped over 0.5 ms into the ease so nothing steps."""
    y = x.copy()
    e = rms_env(x, 0.5)
    i0 = max(0, int(np.argmax(e > e.max() * db(at_db))) - int(0.0003 * SR))
    n = int(ms * SR / 1000)
    fl = 0.03
    r = rc(n)[: len(y) - i0]
    if i0 < int(0.0005 * SR):
        y[:i0] = 0.0
        y[i0:i0 + n] *= r
    else:
        m = int(0.0005 * SR)
        y[i0 - m:i0] *= 1 - (1 - fl) * rc(m)
        y[i0:i0 + n] *= fl + (1 - fl) * r
    return y


def peak_t(x):
    """Time (s) from a take's attack (onset_index) to its loudest 5 ms."""
    return (int(np.argmax(rms_env(x, 5.0))) - onset_index(x)) / SR


def onset_index(x, rel_db=-20.0):
    e = rms_env(x, 1.0)
    return int(np.argmax(e > e.max() * db(rel_db)))


def shape(x, atk_db=0.0, hold_ms=5.0, rel_ms=8.0, sus_db=0.0, sus_from_ms=30.0, sus_ramp_ms=40.0, at=None):
    """Step 3, gentle transient shaping: a smooth gain bump over the first few ms of the attack
    (starting just before it, so the 10-90% rise is kept), and optionally a little less sustain."""
    n = len(x)
    i0 = onset_index(x) if at is None else int(at * SR)
    g = np.zeros(n)  # in dB
    a0 = max(0, i0 - int(0.0015 * SR))
    ra = int(0.0008 * SR)
    h = int(hold_ms * SR / 1000)
    r = int(rel_ms * SR / 1000)
    seg = np.concatenate([rc(ra), np.ones(h), 1 - rc(r)]) * atk_db
    g[a0:a0 + len(seg)] += seg[: n - a0]
    if sus_db:
        s0 = i0 + int(sus_from_ms * SR / 1000)
        sr_ = int(sus_ramp_ms * SR / 1000)
        if s0 < n:
            ramp = rc(sr_) * sus_db
            g[s0:s0 + sr_] += ramp[: n - s0]
            g[s0 + sr_:] += sus_db
    return x * db(g)


def _biquad(kind, f0, gain_db=0.0, q=0.707):
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / SR
    cw, sw = np.cos(w), np.sin(w)
    al = sw / (2 * q)
    if kind == "peak":
        b = [1 + al * A, -2 * cw, 1 - al * A]
        a = [1 + al / A, -2 * cw, 1 - al / A]
    elif kind == "low":
        s = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) - (A - 1) * cw + s), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - s)]
        a = [(A + 1) + (A - 1) * cw + s, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - s]
    else:
        s = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) + (A - 1) * cw + s), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - s)]
        a = [(A + 1) - (A - 1) * cw + s, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - s]
    return np.array(b) / a[0], np.array(a) / a[0]


def peq(x, f0, gain_db, q=1.0):
    b, a = _biquad("peak", f0, gain_db, q)
    return signal.lfilter(b, a, x)


def shelf(x, f0, gain_db, kind="high"):
    b, a = _biquad(kind, f0, gain_db, 0.707)
    return signal.lfilter(b, a, x)


def hp(x, f, order=2):
    return G.filt(x, "high", f, order)


def lp(x, f, order=2):
    return G.filt(x, "low", f, order)


def bp(x, lo, hi, order=2):
    return G.filt(x, "band", [lo, hi], order)


def tail_shelf(x, from_s, gain_db=-10.0, f=150.0, ramp_s=0.1):
    """Step 6, the body's tail: from from_s on, the lows under f are shelved down by gain_db (a
    zero-phase shelf crossfaded in over ramp_s). The weight at the hit stays; the rumble goes."""
    b, a = _biquad("low", f, gain_db / 2)
    sh = signal.filtfilt(b, a, x)
    w = np.zeros(len(x))
    i0 = int(from_s * SR)
    r = int(ramp_s * SR)
    w[i0:i0 + r] = rc(r)[: max(0, len(x) - i0)]
    w[i0 + r:] = 1.0
    return x * (1 - w) + sh * w


def soft_sat(x, peak_cut_db=1.0):
    """Step 7: one soft stage (tanh), set so the peaks come down by at most peak_cut_db."""
    pk = np.abs(x).max() + 1e-12
    u = x / pk
    lo, hi = 0.01, 3.0
    for _ in range(40):  # tanh(a)/a = target
        a = 0.5 * (lo + hi)
        if np.tanh(a) / a > db(-peak_cut_db):
            lo = a
        else:
            hi = a
    return np.tanh(a * u) / a * pk


def tame(x, over_db=16.0, max_cut_db=6.0):
    """Take prep (step 2/3): a single stone or click that overshoots the take's own 50 ms level by
    more than over_db is brought down by clip gain (a smooth 8 ms dip, at most max_cut_db), so the
    one limiter pass does not have to. Ordinary attacks are left alone."""
    e1 = rms_env(x, 1.0)
    e50 = rms_env(x, 50.0)
    ex = 20 * np.log10((e1 + 1e-9) / (e50 + 1e-9)) - over_db
    ex = np.clip(ex, 0, max_cut_db)
    if ex.max() <= 0:
        return x
    from scipy.ndimage import maximum_filter1d
    w = int(0.004 * SR)
    g = maximum_filter1d(ex, size=2 * w + 1)
    k = np.hanning(2 * w + 1)
    g = np.convolve(g, k / k.sum(), "same")
    return x * db(-g)


def contour(x, pts, smooth_ms=30.0, max_cut_db=8.0):
    """A gentle trim for a layer whose recording holds a little too long: pts are (time s, dB re its
    50 ms level at the first point), linear in dB between them and the same slope past the last. The
    gain only ever cuts (never lifts), follows a 50 ms envelope (so the recording's own flicker and
    pieces stay) and never cuts more than max_cut_db: it trims the recording's own decay, it does not
    write one (a layer that needs more than that is the wrong recording or the wrong segment)."""
    t = np.arange(len(x)) / SR
    e = rms_env(x, 50.0) + 1e-9
    e0 = e[min(len(x) - 1, int(pts[0][0] * SR))]
    ts, ds = zip(*pts)
    slope = (ds[-1] - ds[-2]) / (ts[-1] - ts[-2])
    tgt = np.interp(t, ts, ds) + np.where(t > ts[-1], (t - ts[-1]) * slope, 0.0)
    g = np.clip(tgt - 20 * np.log10(e / e0), -max_cut_db, 0.0)
    g[t < ts[0]] = 0.0
    k = np.hanning(int(smooth_ms * SR / 1000) | 1)
    g = np.convolve(g, k / k.sum(), "same")
    return x * db(g)


def clip_after(x, from_s, rel_db=-4.0, max_cut_db=7.0):
    """Clip gain (step 2/3) for later single hits that would set a file's peak: after from_s, any
    stone or crack whose peak exceeds the opening impact's peak (the loudest before from_s) + rel_db
    is brought down by a smooth 8 ms dip (at most max_cut_db). It works on the source layer, before
    the one limiter pass: the impact stays the loudest moment, as a listener expects."""
    i0 = int(from_s * SR)
    a = np.abs(x)
    ref = a[:i0].max() * db(rel_db)
    from scipy.ndimage import maximum_filter1d
    w = int(0.002 * SR)
    pk = maximum_filter1d(a, size=2 * w + 1)
    need = np.clip(20 * np.log10(pk / (ref + 1e-12) + 1e-12), 0, max_cut_db)
    need[:i0] = 0.0
    if need.max() <= 0:
        return x
    g = maximum_filter1d(need, size=int(0.008 * SR) | 1)
    k = np.hanning(int(0.008 * SR) | 1)
    g = np.convolve(g, k / k.sum(), "same")
    return x * db(-g)


def clip_peak(x, cut_db, width_ms=3.0):
    """Clip gain on one spike: the take's single loudest sample (an attack's first edge) brought down
    by cut_db with a smooth width_ms dip, so the one limiter pass need not (it is not a second
    limiter: it touches one spot of the source)."""
    i = int(np.argmax(np.abs(x)))
    w = int(width_ms * SR / 1000) | 1
    g = np.zeros(len(x))
    a = max(0, i - w // 2)
    win = np.hanning(w)[: len(x) - a] * cut_db
    g[a:a + len(win)] = win
    return x * db(-g)


def seal(y):
    """Every file starts and ends at digital zero (0.5 ms in, 5 ms out, raised cosine)."""
    y = y.copy()
    a, b = int(0.0005 * SR), int(0.005 * SR)
    y[:a] *= rc(a)
    y[-b:] *= 1 - rc(b)
    return y


def denoise(x, reduce_db=8.0):
    """Step 5: light, at most 10 dB, smoothed in time (gen_sfx.denoise)."""
    return G.denoise(x, reduce_db=min(10.0, reduce_db), pct=15, alpha=1.4)


def rms(x):
    return np.sqrt((x ** 2).mean() + 1e-20)


def peak_norm(x, p=1.0):
    return x * p / (np.abs(x).max() + 1e-12)


def at(L_s, *parts):
    """Layers placed at times (s), mixed into a buffer of at least L_s."""
    n = max([int(L_s * SR)] + [int(t * SR) + len(p) for t, p in parts])
    out = np.zeros(n)
    for t, p in parts:
        i = int(t * SR)
        out[i:i + len(p)] += p
    return out


def align(x, ref_on_s=0.0):
    """Shift a layer so its attack (1 ms env, -20 dB re peak) lands at ref_on_s (step 6: +-2 ms)."""
    i = onset_index(x)
    j = int(ref_on_s * SR)
    if i >= j:
        return x[i - j:]
    return np.concatenate([np.zeros(j - i), x])


def align_peak(x, ref_s, fade_ms=3.0):
    """Shift a slow-swelling low layer so its loudest 5 ms lands at ref_s (a body under a hit peaks
    with the hit, not 25 ms after it). The part before that is dropped from a zero crossing, with a
    raised-cosine fade-in of fade_ms so it starts clean."""
    e = rms_env(x, 5.0)
    ip = int(np.argmax(e))
    j = int(ref_s * SR)
    if ip <= j:
        return np.concatenate([np.zeros(j - ip), x])
    a = ip - j
    z = np.nonzero(np.diff(np.signbit(x[max(0, a - 200): a + 1])))[0]
    if len(z):
        a = max(0, a - 200) + z[-1] + 1
    y = x[a:].copy()
    n = int(fade_ms * SR / 1000)
    y[:n] *= rc(n)
    return y


# ---------------------------------------------------------------------------------------------
# The court room (step 8): early reflections at 8-30 ms, then a diffuse tail; return HP/LP
def court_ir(name, rt60=0.5):
    rng = G.rng_for("court:" + name)
    n = int((rt60 * 1.1 + 0.04) * SR)
    t = np.arange(n) / SR
    ir = np.zeros(n)
    for _ in range(9):
        tt = rng.uniform(0.008, 0.030)
        k = int(tt * SR)
        ir[k] += rng.choice([-1, 1]) * rng.uniform(0.35, 0.9) * np.exp(-6.9 * tt / rt60)
    ir = lp(ir, 7000)
    nz = rng.standard_normal(n)
    bright, dull = lp(nz, 6000), lp(nz, 1500)
    w = np.exp(-t / (rt60 / 3))
    d = (bright * w + dull * (1 - w)) * np.exp(-6.9 * t / rt60)
    on = np.clip((t - 0.016) / 0.02, 0, 1)
    d = d * on
    d *= np.sqrt((ir ** 2).sum()) / np.sqrt((d ** 2).sum()) * 1.6
    ir = ir + d
    return ir / np.sqrt((ir ** 2).sum())


def court(x, name, rt60=0.5, wet_db=-14.0, end_db=-54.0):
    ir = court_ir(name, rt60)
    pad = np.concatenate([x, np.zeros(len(ir))])
    wet = signal.fftconvolve(pad, ir)[: len(pad)]
    wet = lp(hp(wet, 150), 6000)
    wet *= np.sqrt((x ** 2).sum() * 10 ** (wet_db / 10)) / (np.sqrt((wet ** 2).sum()) + 1e-12)
    y = pad + wet
    e = rms_env(y, 10.0)
    above = np.nonzero(e > e.max() * db(end_db))[0]
    end = min(len(y), (above[-1] if len(above) else len(y)) + int(0.03 * SR))
    y = y[:end].copy()
    nf = min(int(0.06 * SR), end)
    y[end - nf:] *= 1 - rc(nf)
    return y


# ---------------------------------------------------------------------------------------------
# Loudness (step 9): gain to the target, then ONE limiter pass with at most 2 dB of reduction
def limiter(x, ceiling_db=CEIL, release=0.06):
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    c = db(ceiling_db - 0.3)
    pk = G.pad_to(np.abs(signal.resample_poly(x, 4, 1)).reshape(-1, 4).max(axis=1)[: len(x)], len(x))
    need = np.minimum(1.0, c / (pk + 1e-12))
    la = int(0.002 * SR)
    g = uniform_filter1d(minimum_filter1d(need, size=2 * la + 1, mode="nearest"), size=la, mode="nearest")
    a = np.exp(-1 / (release * SR))
    out = np.empty_like(g)
    cur = 1.0
    for i, v in enumerate(g):
        cur = v if v < cur else a * cur + (1 - a) * v
        out[i] = cur
    return x * out, -20 * np.log10(out.min())


def level1(x, target, max_gr=2.0):
    """Gain to the target, then ONE limiter pass of at most 2 dB. The limiter's dip also lowers the
    400 ms loudness a little, so the gain is found by a few trials, each made from the source x with
    one limiter pass (the output never goes through two): the highest gain that meets the target or
    stays within 2 dB of gain reduction wins."""
    g = target - G.lufs_m_max(x)
    best = None
    for _ in range(6):
        y = x * db(g)
        gr = 0.0
        if G.true_peak_db(y) > CEIL:
            y, gr = limiter(y)
        lu = G.lufs_m_max(y)
        if gr <= max_gr + 1e-6:
            best = (y, gr)
            if lu >= target - 0.3:
                break
            g += min(target - lu, 1.0)
        else:
            g -= min(gr - max_gr + 0.05, 1.0)
    if best is None:
        best = (y, gr)
    return best


# ---------------------------------------------------------------------------------------------
# The breaking layer (section 3): a pool of real pieces, scattered on an irregular decaying process
def cut_pieces(x, max_s=0.25, min_s=0.012, floor_db=-30.0, end_db=-32.0, lead_db=-6.0, max_ring_db=None, info=None):
    """Single pieces cut from a recording at its onsets (section 3: each with its own natural
    decay). A piece runs from just before its onset (a zero crossing) to the point where its own
    decay has fallen to end_db re the piece's peak (2 ms RMS), past the next onset if need be:
    pieces may overlap in the pool. It ends at a zero crossing there with a 2 ms raised-cosine fade,
    so no piece is ever cut while still loud (the level where the fade starts is <= end_db + a few
    dB, never above -25 dB). A piece whose decay does not reach end_db within max_s, or that holds a
    later hit louder than lead_db re its own peak (two pieces, not one), is dropped, not faded early.
    With max_ring_db, a piece whose decay (from 30 ms on) is one pure ring - a single 100 Hz band
    holding more than max_ring_db of its energy above 200 Hz - is dropped too (glass that whistles)."""
    ons = detect_onsets(x, floor_db=-floor_db)
    e = rms_env(x, 2.0)
    pk = e.max()
    out = []
    nf = int(0.002 * SR)
    ni = int(0.0012 * SR)
    for k, o in enumerate(ons):
        a = max(0, o - int(0.0003 * SR))
        z = np.nonzero(np.diff(np.signbit(x[max(0, a - 200): a + 1])))[0]
        if len(z):
            a = max(0, a - 200) + z[-1] + 1
        w = e[o: o + int(0.015 * SR)]
        if not len(w) or w.max() < pk * db(floor_db):
            continue
        ip = o + int(np.argmax(w))
        pp = e[ip]
        lim = min(len(x), a + int(max_s * SR))
        below = np.nonzero(e[ip:lim] < pp * db(end_db))[0]
        if not len(below):
            continue
        b = ip + int(below[0])
        if b - a < int(min_s * SR):
            continue
        later = [q for q in ons[k + 1:] if q < b]
        if any(e[q: q + int(0.01 * SR)].max() > pp * db(lead_db) for q in later):
            continue
        z = np.nonzero(np.diff(np.signbit(x[b: b + 100])))[0]
        b = b + (int(z[0]) + 1 if len(z) else 0) + nf
        b = min(b, len(x))
        p = x[a:b].copy()
        p[-nf:] *= 1 - rc(nf)
        p[:ni] *= rc(ni)  # a 1.2 ms raised-cosine onset: no click, the rise stays >= 0.5 ms
        if max_ring_db is not None and len(p) > int(0.05 * SR):
            tl = p[int(0.03 * SR):]
            Pw = np.abs(np.fft.rfft(tl * np.hanning(len(tl)), 8192)) ** 2
            fw = np.fft.rfftfreq(8192, 1 / SR)
            bands = np.array([Pw[(fw >= q * 100) & (fw < (q + 1) * 100)].sum() for q in range(2, 200)])
            if 10 * np.log10(bands.max() / (bands.sum() + 1e-30) + 1e-30) > max_ring_db:
                continue
        if info is not None:
            ee = rms_env(p, 2.0)
            info.append(20 * np.log10(ee[max(0, len(p) - nf - 1)] / (ee.max() + 1e-12) + 1e-12))
        out.append(p / (np.abs(p).max() + 1e-12))
    return out


def scatter(pool, count, rng, window_s=0.6, tau_s=0.18, rate=(0.85, 1.25), lvl=(-3.0, -15.0),
            bounce_p=0.25, first_at=0.0):
    """Onsets from a decaying random process (most in the first tau_s, thinning to window_s),
    each piece its own continuous rate and a level falling over time (+-3 dB), sometimes a bounce;
    never the same piece twice in a row. Returns the layer and the onset times."""
    ts = [first_at]
    while len(ts) < count:
        t = first_at + rng.exponential(tau_s)
        if t < window_s and all(abs(t - u) > 0.003 for u in ts):
            ts.append(t)
    ts.sort()
    parts, last = [], -1
    for k, t in enumerate(ts):
        j = rng.integers(0, len(pool))
        while len(pool) > 1 and j == last:
            j = rng.integers(0, len(pool))
        last = j
        r = rng.uniform(*rate)
        p = varispeed(pool[j], r)
        frac = (t - first_at) / max(1e-6, window_s - first_at)
        g = lvl[0] + (lvl[1] - lvl[0]) * frac + rng.uniform(-3, 3)
        parts.append((t, p * db(g)))
        if rng.random() < bounce_p:
            parts.append((t + rng.uniform(0.02, 0.08), varispeed(pool[j], r * rng.uniform(1.02, 1.12)) * db(g - rng.uniform(6, 10))))
    return at(window_s + 0.2, *parts), ts


# ---------------------------------------------------------------------------------------------
# Measuring (sections 6 and 7)
def spec_frames(x):
    f, t, S = signal.spectrogram(x, SR, window="hann", nperseg=1024, noverlap=768, mode="psd")
    return f, t, S


def band_share_db(x, lo, hi):
    f, _, S = spec_frames(x)
    P = S.sum(axis=1)
    return 10 * np.log10(P[(f >= lo) & (f < hi)].sum() / (P.sum() + 1e-30) + 1e-30)


def detect_onsets(x, floor_db=36.0, min_gap_s=0.008):
    """Spectral-flux onsets (512/128), peaks over a running median, above -floor_db re the
    loudest frame."""
    nper, hop = 512, 128
    if len(x) < nper * 2:
        return np.array([onset_index(x)])
    fr = np.lib.stride_tricks.sliding_window_view(np.concatenate([np.zeros(nper), x]), nper)[::hop] * np.hanning(nper)
    M = np.abs(np.fft.rfft(fr, axis=1))
    L = np.log(M + 1e-6)
    flux = np.concatenate([[0], np.maximum(0, np.diff(L, axis=0)).sum(axis=1)])
    en = 10 * np.log10((M ** 2).sum(axis=1) + 1e-20)
    med = signal.medfilt(flux, 15)
    thr = med + 0.5 * np.std(flux) + 1e-9
    gap = max(1, int(min_gap_s * SR / hop))
    pk, _ = signal.find_peaks(flux, height=thr, distance=gap)
    pk = pk[en[np.minimum(pk + 2, len(en) - 1)] > en.max() - floor_db]
    # to the sample: the steepest rise of a 0.5 ms envelope within the frame's reach
    e = rms_env(x, 0.5)
    de = np.diff(np.log(e + 1e-9))
    out = []
    for k in pk:
        a, b = max(0, k * hop - nper), min(len(de), k * hop + hop)
        out.append(a + int(np.argmax(de[a:b])) if b > a else max(0, k * hop - nper // 2))
    return np.array(sorted(set(out)))


def measure(x):
    n = len(x)
    out = {"len_s": n / SR}
    # rise: the first onset's attack edge on a 1 ms envelope: the first point 20 dB under the
    # loudest; the first local peak within 15 ms that reaches -6 dB re that window's top (the
    # attack's first lobe); from it back to the last points under 90% and 10% of it
    e1 = rms_env(x, 1.0)
    pk1 = e1.max()
    on = int(np.argmax(e1 > pk1 * db(-20)))
    win = e1[on: on + int(0.015 * SR)]
    lm, _ = signal.find_peaks(win)
    lm = [i for i in lm if win[i] >= win.max() * db(-6)]
    p = on + (lm[0] if lm else int(np.argmax(win)))
    pv = e1[p]
    j = p
    while j > 0 and e1[j] >= 0.9 * pv:
        j -= 1
    i90 = j
    while j > 0 and e1[j] >= 0.1 * pv:
        j -= 1
    out["rise_ms"] = (i90 - j) / SR * 1000
    e10 = rms_env(x, 10.0)
    ip = int(np.argmax(e10))
    above = np.nonzero(e10 > e10.max() * db(-40))[0]
    out["tail_ms"] = (above[-1] - ip) / SR * 1000
    f, t, S = spec_frames(x)
    P = S.sum(axis=1)
    out["centroid"] = float((f * P).sum() / P.sum())
    out["lo200"] = band_share_db(x, 0, 200)
    out["hi8k"] = band_share_db(x, 8000, SR / 2)
    # <150 Hz at 450-550 ms vs its loudest 50 ms in the first 250 ms
    l150 = lp(lp(x, 150, 4), 150, 2)
    lv = rms_env(l150, 50.0)
    if n > int(0.55 * SR):
        out["lo150_drop_500ms"] = 20 * np.log10(lv[int(0.45 * SR): int(0.55 * SR)].max() / (lv[: int(0.25 * SR)].max() + 1e-12) + 1e-12)
    else:
        out["lo150_drop_500ms"] = float("nan")
    out["sample0_dbfs"] = 20 * np.log10(abs(x[0]) + 1e-12)
    out["last5ms_dbfs"] = 20 * np.log10(np.abs(x[-int(0.005 * SR):]).max() + 1e-12)
    out["dbtp"] = G.true_peak_db(x)
    out["lufs_m"] = G.lufs_m_max(x)
    # stepped envelopes: 10 ms RMS windows (non-overlapping) over the part above -30 dB re peak
    nw = n // int(0.01 * SR)
    wv = x[: nw * int(0.01 * SR)].reshape(nw, -1)
    ed = 20 * np.log10(np.sqrt((wv ** 2).mean(axis=1)) + 1e-12)
    keep = ed > ed.max() - 30
    d1 = np.abs(np.diff(ed))[keep[1:] & keep[:-1]]
    d2 = np.abs(np.diff(ed, 2))[keep[2:] & keep[1:-1] & keep[:-2]]
    out["env_jump90_db"] = float(np.percentile(d1, 90)) if len(d1) else 0.0
    out["env_dev90_db"] = float(np.percentile(d2, 90)) if len(d2) else 0.0
    # onsets, gaps
    ons = detect_onsets(x)
    out["onsets"] = len(ons)
    if len(ons) >= 4:
        g = np.diff(ons) / SR
        out["gap_cv"] = float(g.std() / g.mean())
        gm = np.round(g * 1000)
        out["gap_repeat_max"] = int(max(np.unique(gm, return_counts=True)[1]))
    else:
        out["gap_cv"] = float("nan")
        out["gap_repeat_max"] = 0
    # metallic ring: 12-60 ms after each onset, the largest single 100 Hz band's share of the
    # energy above 200 Hz (a body thump under 200 Hz is weight, not ring)
    worst, wf = -99.0, 0.0
    for o in ons[:10]:
        a, b = o + int(0.012 * SR), o + int(0.060 * SR)
        if b > n:
            continue
        sg = x[a:b] * np.hanning(b - a)
        Pw = np.abs(np.fft.rfft(sg, 8192)) ** 2
        fw = np.fft.rfftfreq(8192, 1 / SR)
        bands = np.array([Pw[(fw >= k * 100) & (fw < (k + 1) * 100)].sum() for k in range(2, 200)])
        sh = 10 * np.log10(bands.max() / (bands.sum() + 1e-30) + 1e-30)
        if sh > worst:
            worst, wf = sh, float((np.argmax(bands) + 2) * 100)
    out["ring_db"] = worst
    out["ring_hz"] = wf
    # varied pieces: cosine similarity of successive onsets' third-octave spectra (30 ms)
    edges = 100 * 2 ** (np.arange(0, 22) / 3)
    vecs = []
    for o in ons:
        sg = x[o: o + int(0.03 * SR)]
        if len(sg) < int(0.03 * SR):
            continue
        Pw = np.abs(np.fft.rfft(sg * np.hanning(len(sg)), 4096)) ** 2
        fw = np.fft.rfftfreq(4096, 1 / SR)
        v = np.array([Pw[(fw >= edges[k]) & (fw < edges[k + 1])].sum() for k in range(len(edges) - 1)])
        v = np.log10(v + 1e-12)
        v = v - v.mean()
        vecs.append(v)
    sims = [float(np.dot(a, b) / (np.linalg.norm(a) * np.linalg.norm(b) + 1e-12)) for a, b in zip(vecs, vecs[1:])]
    out["onset_sim_median"] = float(np.median(sims)) if sims else float("nan")
    # HF tick: >10 kHz share in the first 3 ms after the onset
    sg = x[max(0, on - int(0.0005 * SR)): on + int(0.003 * SR)]
    Pw = np.abs(np.fft.rfft(sg, 2048)) ** 2
    fw = np.fft.rfftfreq(2048, 1 / SR)
    out["hf10k_first3ms"] = 10 * np.log10(Pw[fw > 10000].sum() / (Pw.sum() + 1e-30) + 1e-30)
    return out


# The section 6 table, per group: (rise, tail ms, length s, centroid Hz, <200 Hz share max, >8 kHz max)
GROUPS = {
    "world_column_crash": dict(rise=(2, 8), tail=(800, 1400), len=(1.8, 2.4), cen=(400, 900), lo=(-8, -2), hi=-30, ring=True),
    "world_rubble": dict(rise=(1, 5), tail=(300, 600), len=(0.8, 1.6), cen=(1800, 3600), lo=(None, -15), hi=-24, ring=True),
    "world_wood_hit": dict(rise=(1, 5), tail=(250, 450), len=(0.4, 0.8), cen=(500, 1600), lo=(None, -6), hi=-20, ring=True),
    "body_flesh_hit": dict(rise=(1, 5), tail=(120, 250), len=(0.2, 0.35), cen=(250, 800), lo=(-8, -3), hi=-26, ring=True),
    "body_bone_crack": dict(rise=(1, 4), tail=(120, 250), len=(0.2, 0.35), cen=(700, 2500), lo=(None, -6), hi=-20, ring=True),
    "world_step_stone": dict(rise=(1, 6), tail=(100, 200), len=(0.15, 0.3), cen=(450, 1200), lo=(None, -7), hi=-26, ring=True),
    "cast_lock": dict(rise=(1, 3), tail=(200, 400), len=(0.3, 0.5), cen=(800, 2500), lo=(None, -20), hi=-24, ring=False),
    "cast_fire_impact": dict(rise=(5, 30), tail=(300, 700), len=(0.6, 1.0), cen=(400, 1500), lo=(-10, -3), hi=-20, ring=True),
    "world_ice_shatter": dict(rise=(0.5, 3), tail=(300, 600), len=(0.6, 1.0), cen=(2000, 4500), lo=(None, -18), hi=-14, ring=False),
    "cast_ward_crack": dict(rise=(0.5, 3), tail=(400, 700), len=(0.6, 1.0), cen=(1200, 3000), lo=(None, -10), hi=-16, ring=False),
}


def verdicts(m, group, target):
    """Which section 6/7 numbers a take meets (True/False) for its group."""
    g = GROUPS.get(group)
    v = {}
    if g:
        v["rise"] = g["rise"][0] <= m["rise_ms"] <= g["rise"][1]
        v["tail"] = g["tail"][0] <= m["tail_ms"] <= g["tail"][1]
        v["len"] = g["len"][0] <= m["len_s"] <= g["len"][1]
        v["centroid"] = g["cen"][0] <= m["centroid"] <= g["cen"][1]
        lo = g["lo"]
        v["lo200"] = (lo[0] is None or m["lo200"] >= lo[0]) and m["lo200"] <= lo[1]
        v["hi8k"] = m["hi8k"] <= g["hi"]
        if g["ring"]:
            v["no_ring"] = m["ring_db"] <= -3.0
    v["start0"] = m["sample0_dbfs"] < -60 and m["last5ms_dbfs"] < -60
    v["dbtp"] = m["dbtp"] <= CEIL + 0.05
    v["lufs"] = abs(m["lufs_m"] - target) <= 1.0
    v["rise>=0.5"] = m["rise_ms"] >= 0.5
    if m["onsets"] >= 4:
        v["gap_cv"] = m["gap_cv"] >= 0.3 and m["gap_repeat_max"] <= 2
    if group == "world_column_crash":
        v["lo150_by_500ms"] = m["lo150_drop_500ms"] <= -10
    return v


# ---------------------------------------------------------------------------------------------
# The events. Each returns (B, C) before levelling; notes say what each is made of.
NOTES = {}


FALL_DB = 2.0


def ev_column_crash(s):
    """Column crash: the impact leads, then the debris. B: a real crisp big break with its own sharp
    attack (rubberduck's bfh1_breaking_02 at 0.6, loudest 5 ms after its onset) as the hit, with the
    longer crumbling break (bfh1_breaking_03 at 0.6) 30 ms behind it at -5 dB; the low body is real
    and lands with the hit: rubberduck's bfh1_hit_08 (at 0.7, LP 900, the 100-900 Hz thud, peaking
    14 ms in) and bfh1_hit_02 (at 0.7, LP 300, -6 dB; their swells skipped, their loudest moments
    placed on the hit's; the hit's single sharpest edge down 3 dB by clip gain), their tail shelved -10 dB under 150 Hz from 350 ms; then the original's
    core, rubberduck's falling rocks at half speed (bfh1_rock_falling_03 at 0.5) entering 40 ms after
    the hit, and the second fall (rock_falling_01 at 0.62) at 110 ms; the falls' later landings
    brought down by clip gain (up to 7 dB) so they stay under the impact; settle stones (rubberduck's
    stones_04, sfx100v2_stones_03 and stones_02, at 0.32, 0.66 and 1.12 s, each quieter, LP 8.5 kHz)
    so the fall runs on and settles; a 3 ms swell on the attack; mud -2.5 dB at 240 Hz; court room
    RT60 0.8. The original's synthetic 48 Hz boom and 3.5 s rumble are gone. C, a different opening,
    the weight first: the heavy body leads (bfh1_hit_02 and bfh1_hit_07 at 0.7, LP 400, their
    loudest moments on the hit, softly saturated) under a different crisp break (rubberduck's
    bfh1_rock_breaking_01 at 0.55), the falls come later (the half-speed fall at 80 ms, the bigger
    rock_falling_02 at 0.6 at 150 ms), and a denser real chip layer cut from the same rock recordings
    (rock_falling 01-09 and rock_breaking 02/03, whole pieces to their own -32 dB decay, L: 16 at
    0 dB re the fall, rate 0.7-0.85, LP 7 kHz, 4th order, so they sit inside the bed's band) from
    150 ms; a tighter room (0.7)."""
    lav = "75-cc0-breaking-falling-hit-sfx/"
    a = tame(trim_take(s.lav(lav + "bfh1_rock_falling_03.ogg", 0.5), end_db=-50, fade_ms=120))
    b1 = tame(trim_take(s.lav(lav + "bfh1_rock_falling_01.ogg", 0.62), end_db=-50, fade_ms=120))
    b2 = tame(trim_take(s.lav(lav + "bfh1_rock_falling_02.ogg", 0.6), end_db=-50, fade_ms=120))
    hitb = trim_take(s.lav(lav + "bfh1_breaking_02.ogg", 0.6), end_db=-46, fade_ms=120)
    hitc = trim_take(s.lav(lav + "bfh1_rock_breaking_01.ogg", 0.55), end_db=-46, fade_ms=120)
    crumble = tame(trim_take(s.lav(lav + "bfh1_breaking_03.ogg", 0.6), end_db=-46, fade_ms=120))
    thud = trim_take(s.lav(lav + "bfh1_hit_02.ogg", 0.7), end_db=-40, fade_ms=120)
    knock = trim_take(s.lav(lav + "bfh1_hit_08.ogg", 0.7), end_db=-40, fade_ms=120)
    hit7 = trim_take(s.lav(lav + "bfh1_hit_07.ogg", 0.7), end_db=-40, fade_ms=120)
    st1 = trim_take(s.lav("80-CC0-RPG-SFX/stones_04.ogg", 0.9), end_db=-48)
    st2 = trim_take(s.lav("100-cc0-sfx-2/sfx100v2_stones_03.ogg", 0.85), end_db=-48)
    st3 = trim_take(s.lav("80-CC0-RPG-SFX/stones_02.ogg", 0.8), end_db=-48)
    ra = rms(a)
    st1 = tame(st1 / rms(st1) * ra * db(-8), over_db=6.0, max_cut_db=7.0)
    st2 = tame(st2 / rms(st2) * ra * db(-11), over_db=6.0, max_cut_db=7.0)
    st3 = tame(st3 / rms(st3) * ra * db(-19), over_db=6.0, max_cut_db=7.0)
    pool = []
    for f in ["bfh1_rock_falling_%02d" % i for i in range(1, 10)] + ["bfh1_rock_breaking_02", "bfh1_rock_breaking_03"]:
        pool += cut_pieces(s.lav(lav + f + ".ogg"))
    rng = G.rng_for("grounded:column_crash")

    def build(c):
        T = 0.01  # the hit's onset
        FL = db(FALL_DB)  # the falls' level re the original's
        h = lp(lp(hitb, 5500, 2), 5500, 2) if not c else lp(hitc, 7000, 2)
        hp_t = T + peak_t(h)
        if not c:
            body = at(0, (0, align_peak(lp(knock, 900, 2) / rms(knock), hp_t + 0.002)), (0, align_peak(lp(thud, 300, 2) / rms(thud) * db(-1), hp_t)))
            body = body * ra * db(10.0)
        else:
            body = at(0, (0, align_peak(lp(thud, 400, 2) / rms(thud), hp_t)), (0, align_peak(lp(hit7, 400, 2) / rms(hit7) * db(-3), hp_t + 0.004)))
            body = body * ra * db(10.5)
        hit = tame(align(h, T), over_db=9.0, max_cut_db=6.0) / rms(h[: int(0.1 * SR)]) * ra * db(6.0 if not c else 5.0)  # its sharpest edges down by clip gain
        cr = align(crumble, 0.0) / rms(crumble) * ra * db(-5 if not c else -7)
        fall2 = b1 if not c else b2 * rms(b1) / rms(b2)
        fa, fb = (0.04, 0.11) if not c else (0.08, 0.15)
        top = at(0, (0, hit), (T + 0.03, cr * FL), (T + fa, align(a, 0.0) * FL), (T + fb, fall2 * 0.7 * FL))
        top = clip_after(top, 0.06, -4.0)  # every later stone stays under the impact
        parts = [(0, top), (0, body)]
        settle = lp(lp(at(0, (0.32, st1), (0.66, st2), (1.12, st3)), 8500, 2), 8500, 2)  # inside the fall's band
        parts.append((0, settle))
        if c:
            deb, _ = scatter(pool, 16, rng, window_s=0.9, tau_s=0.3, rate=(0.7, 0.85), lvl=(-8, -18), first_at=0.15)
            deb = lp(lp(deb, 7000, 2), 7000, 2)
            parts.append((0, tame(deb, over_db=8.0) * ra / rms(deb) * db(0)))
        y = at(0, *parts)
        y = soft_sat(y, 2.5)  # the one soft saturation stage: the crash's first edges rounded, its weight kept
        i0 = onset_index(y, -30)
        y[:i0] = 0.0
        y[i0:i0 + int(0.003 * SR)] *= rc(int(0.003 * SR))  # a 3 ms swell: a big mass lands, it doesn't click
        y = hp(y, 35, 2)
        y = peq(y, 240, -2.5, 0.9)  # mud
        y = tail_shelf(y, 0.35, -10.0, 150)
        y = trim_take(y, end_db=-60, fade_ms=200)
        return court(y, "crash", rt60=0.8 if not c else 0.7, wet_db=-14 if not c else -15, end_db=-62)
    return build(False), build(True)


def ev_rubble(s):
    """Rubble: rubberduck's stones_01 (the original's recording, a touch slower, 0.85) kept whole:
    trimmed, HP 40, the court room instead of the long one. C: a denser fall - more real stones
    scattered under it (M: 9), whole pieces cut from the same family of recordings (stones_01/02/03,
    each to its own -32 dB decay), slowed a little (0.8-0.95) and low-passed at 6 kHz (4th order) so they sit
    inside the bed's own band, through the same court; +1.5 dB on the first attack, a tighter room."""
    x = trim_take(s.lav("80-CC0-RPG-SFX/stones_01.ogg", 0.85), end_db=-54, fade_ms=120)
    pool = []
    for f in ("stones_01", "stones_02", "stones_03"):
        pool += cut_pieces(s.lav("80-CC0-RPG-SFX/%s.ogg" % f))
    rng = G.rng_for("grounded:rubble")

    def build(c):
        y = hp(x, 40, 2)
        if c:
            deb, _ = scatter(pool, 9, rng, window_s=0.55, tau_s=0.16, rate=(0.8, 0.95), lvl=(-6, -16), first_at=0.03)
            deb = lp(lp(deb, 6000, 2), 6000, 2)
            y = at(0, (0, y), (0, deb * rms(y) / rms(deb) * db(-6)))
            y = shape(y, atk_db=1.5, hold_ms=5, rel_ms=8)
        return court(y, "rubble", rt60=0.5 if not c else 0.42, wet_db=-14 if not c else -15, end_db=-60)
    return build(False), build(True)


def ev_wood_hit(s):
    """Wood hit 2: rubberduck's wood_hit_08 (the original's take), HP 100,
    -4 dB at 190 Hz (its boom, 150-300 Hz), +1.5 dB at 1.6 kHz, its natural decay, its lone attack spike (8 dB over
    everything after it) brought down 4 dB (a 5 ms dip) by clip gain so the file reaches its loudness with one
    limiter pass, the court room.
    C, a heavier choice: a short real low knock under it at -3 dB (rubberduck's bfh1_wood_hit_02,
    120-300 Hz, its tail shelved from 120 ms), the boom cut only -2 dB, no attack or presence boost,
    a tighter room."""
    x = trim_take(s.lav("100-CC0-wood-metal-SFX/wood_hit_08.ogg"), end_db=-48, fade_ms=70)
    knock = trim_take(s.lav("75-cc0-breaking-falling-hit-sfx/bfh1_wood_hit_02.ogg", 0.92), end_db=-40, fade_ms=60)

    def build(c):
        y = hp(x, 100, 2)
        y = peq(y, 190, -4.0 if not c else -2.0, 0.8)
        y = peq(y, 1600, 1.5, 0.9)
        if c:
            k = hp(lp(knock, 300, 2), 120, 2)
            k = tail_shelf(k, 0.12, -10, 150, 0.06)
            y = at(0, (0, align(y, 0.002)), (0, align(k * rms(y) / rms(k) * db(-3), 0.002)))
        y = clip_peak(y, 4.0, 5.0)
        return court(y, "wood", rt60=0.5 if not c else 0.4, wet_db=-14 if not c else -16)
    return build(False), build(True)


def ev_flesh_hit(s):
    """Body hit, rebuilt from recordings: Kinoton's face punch / body impact (conquest's crush-3
    cut) over Kenney's impactPunch_medium as the low body (LP 400, tail shelved from 150 ms), a
    leather slap (Kenney's dropLeather, HP 1 kHz) at -11 dB; HP 90, mud -3 dB at 250 Hz, -6 dB above
    6 kHz, LP 9 kHz, +1.5 dB on the attack; short court. C, a different take: another of Kinoton's four
    punches (crush-1, trimmed to start at its main hit, 20 ms in, so it lands at once) over Kenney's impactPunch_heavy_000 as the body (its 25 ms swell skipped: its peak placed on the punch's,
    softly saturated), the mix's first click eased over 3 ms, the
    slap at -9 dB, no presence or attack boost (its weight survives loudness matching)."""
    pun3 = trim_take(s.conq("crush-3"), on_db=-14, pre_ms=2.0, end_db=-40, fade_ms=60)
    pun1 = trim_take(s.conq("crush-1"), on_db=-4, pre_ms=2.5, end_db=-40, fade_ms=60)  # from its main hit (its weak first tap left out)
    body_m = trim_take(s.lav("kenney_impactsounds/Audio/impactPunch_medium_000.ogg"), end_db=-38, fade_ms=60)
    body_h = trim_take(s.lav("kenney_impactsounds/Audio/impactPunch_heavy_000.ogg"), end_db=-38, fade_ms=60)
    slap = trim_take(s.lav("kenney_rpgaudio/Audio/dropLeather.ogg"), on_db=-14, end_db=-34, fade_ms=40, max_s=0.12)

    def build(c):
        pun = pun3 if not c else pun1
        body = body_m if not c else body_h
        b = lp(body, 400, 2) * rms(pun) / rms(body) * db(-5 if not c else -5)
        if c:
            b = soft_sat(b, 1.0)
        b = tail_shelf(b, 0.15, -10, 150, 0.05)
        sl = hp(slap, 1000, 2)
        sl = sl * rms(pun) / rms(sl) * db(-11 if not c else -9)
        if not c:
            y = at(0, (0, align(pun, 0.003)), (0, align(b, 0.003)), (0, align(sl, 0.004)))
        else:  # the heavy body swells for 25 ms: its peak put on the punch's, so it lands as one blow
            y = at(0, (0, align(pun, 0.003)), (0, align_peak(b, 0.003 + peak_t(pun))), (0, align(sl, 0.004)))
        y = hp(y, 90, 2)
        y = peq(y, 250, -3.0, 0.9)
        y = shelf(y, 6000, -6)
        y = lp(y, 9000, 2)
        if not c:
            y = shape(y, atk_db=1.5, hold_ms=4, rel_ms=6)
        else:
            y = ease(y, 3.0)  # the punch lands over a couple of ms, not as a click
        y = trim_take(y, end_db=-40, fade_ms=50)
        return court(y, "body", rt60=0.45, wet_db=-16, end_db=-48)
    return build(False), build(True)


def ev_bone_crack(s):
    """Bone crack: real dry wood snaps (whole pieces of rubberduck's wood_cracking_01-04, each to its
    own -32 dB decay) at rate 1.18-1.3, two snaps 24 ms apart, over a real punch (Kenney's
    impactPunch_medium_001, HP 120 / LP 1.2 kHz, tail shelved) -1 dB re the snaps; the two snaps'
    loudest samples down 2.5 dB by clip gain; HP 60, -6 dB above 6 kHz, LP 8 kHz; short court. C, a
    different take: three other snaps at irregular gaps (19, 52 ms) over Kenney's heavier
    impactPunch_heavy_001 (+1 dB), no presence or attack boost."""
    W = "100-CC0-wood-metal-SFX/"
    pool = []
    for i in (1, 2, 3, 4):
        pool += cut_pieces(s.lav(W + "wood_cracking_%02d.ogg" % i), max_s=0.12)
    pun = trim_take(s.lav("kenney_impactsounds/Audio/impactPunch_medium_001.ogg"), end_db=-36, fade_ms=50)
    punh = trim_take(s.lav("kenney_impactsounds/Audio/impactPunch_heavy_001.ogg"), end_db=-36, fade_ms=50)
    rng = G.rng_for("grounded:bone_crack")
    order = rng.permutation(len(pool))

    def build(c):
        times = [0.0, 0.024] if not c else [0.0, 0.019, 0.052]
        lv = [0, -4] if not c else [0, -2, -6]
        rates = [1.18, 1.27] if not c else [1.22, 1.12, 1.30]
        ks = [0, 1] if not c else [2, 3, 4]
        snaps = [(t, varispeed(pool[order[k % len(order)]], r) * db(g)) for k, t, g, r in zip(ks, times, lv, rates)]
        sn = at(0, *[(t + 0.003, p) for t, p in snaps])
        p = pun if not c else punh
        pb = hp(lp(p, 1200, 2), 120, 2)
        pb = tail_shelf(pb, 0.12, -10, 150, 0.05)
        y = at(0, (0, sn), (0, align(pb * rms(sn) / rms(pb) * db(-1 if not c else 1), 0.003)))
        y = hp(y, 60, 2)
        y = shelf(y, 6000, -6)
        y = lp(y, 8000, 2)
        y = clip_peak(clip_peak(y, 2.5), 2.5)  # the two snaps' single loudest samples
        y = trim_take(y, end_db=-40, fade_ms=50)
        return court(y, "body", rt60=0.45 if not c else 0.4, wet_db=-16, end_db=-48)
    return build(False), build(True)


def ev_step_08(s):
    """Stone step 08: Kenney's RPG footstep02 (the original's take), its second hit (the sole
    slapping 66 ms after the heel, the "double hit") brought down 9 dB so the heel leads; HP 100,
    -5 dB at 240 Hz, +2 dB at 3 kHz, LP 5.5 kHz and, after the filters, a 3 ms ease at the heel's own
    onset (a soft sole, as the original; its rise >= 1 ms), the court room. No pitched layer. C: the
    second hit -12 dB, +1.5 dB on the heel, a little real grit (one small stone piece of rubberduck's
    stones_04, -16 dB) under the heel, +2.5 dB at 3 kHz, the same ease, a tighter room."""
    x = s.lav("kenney_rpgaudio/Audio/footstep02.ogg")
    x = trim_take(x, end_db=-42, fade_ms=40)
    rng = G.rng_for("grounded:step08")

    def duck(y, at_s, dur_s, g_db):
        g = np.zeros(len(y))
        i0, r, h = int(at_s * SR), int(0.006 * SR), int(dur_s * SR)
        env = np.concatenate([rc(r), np.ones(h), 1 - rc(r)]) * g_db
        g[i0:i0 + len(env)] = env[: len(y) - i0]
        return y * db(g)

    def build(c):
        y = duck(x, 0.058, 0.05, -9 if not c else -12)
        y = hp(y, 100, 2)
        y = peq(y, 240, -5.0, 0.9)
        y = lp(y, 5500, 2)
        y = peq(y, 3000, 2.0 if not c else 2.5, 0.9)
        if c:
            pool = cut_pieces(s.lav("80-CC0-RPG-SFX/stones_04.ogg"), max_s=0.05)
            g = varispeed(pool[int(rng.integers(0, len(pool)))], 1.15)
            y = at(0, (0, y), (onset_index(y) / SR + 0.004, g * rms(y) / rms(g) * db(-16)))
            y = shape(y, atk_db=1.5, hold_ms=4, rel_ms=6)
        y = ease(y, 3.0, at_db=-12.0)  # a soft sole: the heel's click eased over 3 ms at its own onset, after the filters
        return court(y, "step", rt60=0.45 if not c else 0.4, wet_db=-16 if not c else -17, end_db=-40)
    return build(False), build(True)


def ev_lock(s):
    """Cast lock: the two-partial beep replaced by a real click. B: VCSL's claves (Claves1, medium
    hit, its click eased over 2 ms), held in the hand: its 1.9 kHz ring damped from 8 ms, so by 50 ms
    it is well under the click and gone by about 120 ms (a knock, not a note); under it the real
    strike of a Nepalese hand bell (VCSL HB_1 at 0.9, its partials moved off the old beep's 2.1/3.1 kHz;
    struck with the click, no fade-in) at -17 dB re the click, LP 3 kHz (its upper partials gone), damped from 25 ms
    like a touched bell so its partials are down 40 dB by about 200 ms - the soft bloom; the court at
    -18 dB. C, a different choice with no pitch at all: a dry real knock with no ring (rubberduck's
    wood_02, a single knock with no stand-out partial) with a small real stone tick in it (item_stone_02,
    HP 1.5 kHz / LP 6 kHz, -9 dB, 2 ms later; the pair LP 7 kHz), no bell; the court a little wetter (-15 dB) as its only bloom."""
    I = "Idiophones/Struck Idiophones/"
    R = "80-CC0-RPG-SFX/"
    click1 = trim_take(s.vc(I + "Claves/Claves1_Hit_v2_rr1_Mid.wav"), end_db=-30, fade_ms=60, max_s=0.16)
    bell = trim_take(varispeed(s.vc(I + "Hand Bells, Nepalese/HB_1.wav"), 0.9), end_db=-60, fade_ms=120)
    knock = trim_take(s.lav(R + "wood_02.ogg"), end_db=-40, fade_ms=40)
    tick = trim_take(s.lav(R + "item_stone_02.ogg"), end_db=-36, fade_ms=30, max_s=0.08)

    def build(c):
        if not c:
            k = ease(hp(click1, 300, 2), 2.0)
            t = np.arange(len(k)) / SR
            k = k * db(-220.0 * np.maximum(0.0, t - 0.008))  # held in the hand: the ring stopped short
            bl = lp(lp(bell, 3000, 2), 3000, 2)
            t = np.arange(len(bl)) / SR
            u = np.maximum(0.0, t - 0.025)
            bl = bl * db(-150.0 * u)  # a touched bell: damped smoothly from 25 ms, -40 dB re its strike by ~200 ms
            bl = bl * rms(k[: int(0.03 * SR)]) / rms(bl[: int(0.03 * SR)]) * db(-17)
            y = at(0, (0, align(k, 0.002)), (0, align(bl, 0.002)))
        else:
            k = ease(hp(knock, 250, 2), 1.5)
            tk = lp(hp(tick, 1500, 2), 6000, 2)
            tk = tk * rms(k[: int(0.03 * SR)]) / rms(tk[: int(0.03 * SR)]) * db(-9)
            y = lp(at(0, (0, align(k, 0.002)), (0, align(tk, 0.004))), 7000, 2)
        y = hp(y, 200, 2)
        y = shelf(y, 8000, -6)
        y = trim_take(y, end_db=-45, fade_ms=60)
        return court(y, "cast", rt60=0.5, wet_db=-18 if not c else -15)
    return build(False), build(True)


def ev_fire_impact(s):
    """Fire impact (new; A is the placeholder impact it replaces). The fire's decay is the recording's
    own: rubberduck's spell_fire_06 (a whoomph that starts at once and peaks by about 0.1 s, then
    dies away by itself, -6 dB by about 0.35 s and -15 dB by 0.6 s at this speed), slowed to 0.8 for
    size, 70-700 Hz, lightly saturated, only trimmed (at most 6 dB, from 0.35 s) so it ends inside
    the guide's length; the same recording at speed as the flame on top (900 Hz-6 kHz, 12 dB down,
    its own decay, no duck). At the hit, a real broadband low knock (rubberduck's bfh1_hit_01, LP
    450, its tail shelved) instead of a sine-like thump; SKrafft's real campfire crackle pops (single
    pops of conquest's six crackle cuts, 7, each to its own -32 dB decay) and a little real stone
    debris (rubberduck's stones, S), both LP 6 kHz (4th order) so they sit in the fire's band; a 4 ms
    swell on the hit; ended where its own decay reaches -45 dB; court room. C, another fire take:
    rubberduck's spell_fire_02 (slowed to 0.75, entered 45 ms into its swell so it is loud by 30 ms,
    then its own fall), a heavier real hit (bfh1_hit_02, LP 500, with bfh1_hit_06 LP 400 at -4 dB),
    more pops (10) and stone debris (M), its flame from spell_fire_02 at speed."""
    R = "80-CC0-RPG-SFX/"
    f6 = s.lav(R + "spell_fire_06.ogg")
    f2 = s.lav(R + "spell_fire_02.ogg")
    hit1 = trim_take(s.lav("75-cc0-breaking-falling-hit-sfx/bfh1_hit_01.ogg", 0.9), end_db=-36, fade_ms=80)
    hit2 = trim_take(s.lav("75-cc0-breaking-falling-hit-sfx/bfh1_hit_02.ogg", 0.9), end_db=-36, fade_ms=80)
    hit6 = trim_take(s.lav("75-cc0-breaking-falling-hit-sfx/bfh1_hit_06.ogg", 0.9), end_db=-36, fade_ms=80)
    pops = []
    for i in (1, 2, 3, 4, 5, 6):
        pops += cut_pieces(hp(s.conq("crackle-%d" % i), 300, 2), max_s=0.12)
    stones = cut_pieces(s.lav(R + "stones_02.ogg")) + cut_pieces(s.lav(R + "stones_03.ogg")) + cut_pieces(s.lav(R + "stones_01.ogg"))
    rng = G.rng_for("grounded:fire_impact")

    def build(c):
        if not c:
            wh = trim_take(varispeed(f6, 0.9), end_db=-42, fade_ms=150)
            fl = trim_take(f6, end_db=-40, fade_ms=150)
        else:
            wh = trim_take(varispeed(f2, 0.8), start_s=0.06, end_db=-42, fade_ms=150)
            fl = trim_take(f2, start_s=0.06, end_db=-40, fade_ms=150)
        w = hp(lp(wh, 700, 2), 70, 2)
        w = soft_sat(w, 1.0)
        trim_pts = [(0.25, 0.0), (0.5, -8.0)] if not c else [(0.25, 0.0), (0.55, -8.0)]
        w = contour(w, trim_pts, max_cut_db=8.0)  # a trim of its own decay, never more than 8 dB
        fl = lp(hp(fl, 900, 2), 6000, 2)
        fl = contour(fl, trim_pts, max_cut_db=8.0)
        ref = rms(w[: int(0.15 * SR)])
        fl = fl * ref / rms(fl[: int(0.15 * SR)]) * db(-12)
        h = lp(hit1 if not c else hit2, 450 if not c else 500, 2)
        h = tail_shelf(h, 0.12, -10, 150, 0.06)
        h = h * ref / rms(h[: int(0.1 * SR)]) * db(-1 if not c else 0)
        parts = [(0, align(w, 0.0)), (0, align(fl, 0.002)), (0, align(h, 0.0))]
        if c:
            h6 = lp(hit6, 400, 2)
            parts.append((0, align(h6 * ref / rms(h6[: int(0.1 * SR)]) * db(-4), 0.0)))
        pp, _ = scatter(pops, 7 if not c else 10, rng, window_s=0.5, tau_s=0.15, rate=(0.9, 1.15), lvl=(-3, -14), bounce_p=0.0, first_at=0.012)
        pp = lp(lp(pp, 6000, 2), 6000, 2)
        pp = pp * ref / (np.abs(pp).max() + 1e-12) * db(-3 if not c else -2)
        dd, _ = scatter(stones, 4 if not c else 8, rng, window_s=0.45, tau_s=0.14, rate=(0.8, 1.0), lvl=(-4, -14), first_at=0.018)
        dd = lp(lp(dd, 6000, 2), 6000, 2)
        dd = dd * ref / (np.abs(dd).max() + 1e-12) * db(-5 if not c else -3)
        y = at(0, *parts, (0, pp), (0, dd))
        y = hp(y, 40, 2)
        i0 = onset_index(y, -30)
        n4 = int(0.004 * SR)
        y[i0:i0 + n4] *= rc(n4)  # a 4 ms swell: a fireball lands with a thump, it does not click
        y = tail_shelf(y, 0.3, -8, 150)
        y = trim_take(y, end_db=-38, fade_ms=90)  # ends where its own decay reaches -38 dB
        return court(y, "fire", rt60=0.5 if not c else 0.45, wet_db=-16, end_db=-48)
    return build(False), build(True)


def ev_ice_shatter(s):
    """Ice shatter (new, no real CC0 ice yet): real glass pitched down for thickness, ONE crisp onset -
    the break and the hit start together (within 1 ms), so the loudest moment is the first few ms and
    nothing later jumps over it (no flam). B: rubberduck's bfh1_glass_breaking_05 at 0.8 (about -3.9
    semitones), a break with a crisp attack of its own, as the crack and spray; under it the glass hit
    (bfh1_glass_hit_02 at 0.78, about -4.3 semitones; LP 7 kHz and its ring damped from 30 ms) 3 dB
    under the break's first 20 ms; a short real low knock for weight (rubberduck's bfh1_hit_05, LP 500,
    its tail shelved) instead of a sine-like thump; real glass debris (whole pieces of rubberduck's
    glass falling 01-04 and breaking 06, each to its own -32 dB decay, pieces that whistle - one 100 Hz
    band over -5 dB of the decay - left out, rate 0.75-0.9, M: 8 over 450 ms) and Kenney's snow crunch
    (HP 500, -12 dB) for grit; HP 120, -6 dB at 6.1 kHz (Q 4, the break's one standing line), -4 dB above 9 kHz,
    LP 11 kHz, a 1.5 ms ease on the crack; court room. C, a different break:
    the crunchier, more scattered bfh1_glass_breaking_03 (at 0.78; its first crack at the onset, so it
    leads) with the hit 5 dB under it, denser debris (12), the snow +3 dB, the knock +2 dB; the spray's
    late pieces fall away along a gentle trim (at most 8 dB; LP 9 kHz), its single loudest edge down 2.5 dB
    by clip gain, ended at its own -40 dB point."""
    B = "75-cc0-breaking-falling-hit-sfx/"
    hit = trim_take(s.lav(B + "bfh1_glass_hit_02.ogg", 0.78), end_db=-40, fade_ms=60)
    brk5 = trim_take(s.lav(B + "bfh1_glass_breaking_05.ogg", 0.8), end_db=-46, fade_ms=120)
    brk3 = trim_take(s.lav(B + "bfh1_glass_breaking_03.ogg", 0.78), end_db=-46, fade_ms=120)
    knock = trim_take(s.lav(B + "bfh1_hit_05.ogg", 0.9), end_db=-36, fade_ms=60)
    snow = trim_take(s.lav("kenney_impactsounds/Audio/footstep_snow_000.ogg"), end_db=-30, fade_ms=50)
    pool = []
    for f in ("bfh1_glass_falling_01", "bfh1_glass_falling_02", "bfh1_glass_falling_03", "bfh1_glass_falling_04",
              "bfh1_glass_breaking_06"):
        pool += cut_pieces(s.lav(B + f + ".ogg"), max_ring_db=-5.0)
    rng = G.rng_for("grounded:ice_shatter")

    def build(c):
        brk = brk5 if not c else lp(contour(brk3, [(0.06, 0.0), (0.25, -6.0), (0.45, -8.0)], max_cut_db=8.0), 9000, 2)
        ref = rms(brk[: int(0.3 * SR)])
        b20 = rms(align(brk, 0.0)[: int(0.02 * SR)])
        h = lp(hit, 7000, 2)
        h = h * db(-np.maximum(0.0, np.arange(len(h)) / SR - 0.03) * 120.0)  # the hit's ring damped (a hand on it)
        h = h * b20 / rms(align(h, 0.0)[: int(0.02 * SR)]) * db(-3 if not c else -5)
        th = lp(knock, 500, 2)
        th = tail_shelf(th, 0.1, -10, 150, 0.05)
        th = th * ref / rms(th[: int(0.08 * SR)]) * db(-2 if not c else 0)
        deb, _ = scatter(pool, 8 if not c else 12, rng, window_s=0.45, tau_s=0.15 if not c else 0.18, rate=(0.75, 0.9), lvl=(-4, -16), first_at=0.04)
        deb = lp(deb, 9000, 2)
        deb = deb * ref / (np.abs(deb).max() + 1e-12) * db(4 if not c else 6)
        sn = hp(snow, 500, 2)
        sn = sn * ref / rms(sn) * db(-12 if not c else -9)
        y = at(0, (0, align(brk, 0.003)), (0, align(h, 0.003)), (0, align(th, 0.004)), (0, deb), (0.006, sn))
        y = hp(y, 120, 2)
        if not c:
            y = peq(y, 6100, -6.0, 4.0)  # breaking_05's one standing glass line, gently: a tinkle, not a whistle
        y = shelf(y, 9000, -4)
        y = lp(y, 11000, 2)
        y = ease(y, 1.5)  # the crack rises over about 1 ms, never at once
        if c:
            y = clip_peak(y, 2.5)  # the crack's single loudest edge, by clip gain
        y = trim_take(y, end_db=-45 if not c else -40, fade_ms=90)
        return court(y, "ice", rt60=0.45 if not c else 0.4, wet_db=-15 if not c else -16, end_db=-50)
    return build(False), build(True)


def ev_ward_crack(s):
    """Ward crack, rebuilt from recordings: one crisp crack, then the spray. A real glass knock's
    first 12 ms (rubberduck's bfh1_glass_hit_01 at 0.9, LP 9 kHz) leads, 6 dB over the break in the
    first 10 ms; a real glass break (bfh1_glass_breaking_02 at 0.78, about -4.3 semitones, for
    weight); a short real broadband low knock (rubberduck's bfh1_hit_06 at 0.9, HP 60 / LP 450, its
    tail shelved; not a sine-like thump) at -5 dB re the glass; real glass debris (S-M: 6 whole pieces of rubberduck's glass falling 01-04, each to its
    own -32 dB decay, no whistling pieces, rate 0.8-0.95) and a whole recorded run of falling glass
    (bfh1_glass_falling_03 at 0.85, LP 7 kHz, from 70 ms, -9 dB) carrying the tail; HP 150, -3 dB at 5.5 kHz (broad), -3.5 dB above 8 kHz, the court (RT60 0.55) at -16 dB. The old
    220-233 Hz hum ring and its synthetic pings are gone. C, a different break: the first breaking
    gesture of bfh1_glass_breaking_06 (at 0.84, to its own -30 dB point at 0.27 s) under the same
    knock, more debris (M, 10), the run -7 dB, the knock +2 dB."""
    B = "75-cc0-breaking-falling-hit-sfx/"
    brk2 = trim_take(s.lav(B + "bfh1_glass_breaking_02.ogg", 0.78), on_db=-24, end_db=-46, fade_ms=120)
    brk6 = trim_take(s.lav(B + "bfh1_glass_breaking_06.ogg", 0.84), on_db=-24, end_db=-46, fade_ms=40, max_s=0.30)
    hit = s.lav(B + "bfh1_glass_hit_01.ogg", 0.9)
    i = onset_index(hit, -30)
    knock = hit[max(0, i - int(0.0005 * SR)): i + int(0.018 * SR)].copy()
    nf = int(0.006 * SR)
    knock[-nf:] *= 1 - rc(nf)
    knock[: int(0.0015 * SR)] *= rc(int(0.0015 * SR))
    run = trim_take(s.lav(B + "bfh1_glass_falling_03.ogg", 0.85), end_db=-46, fade_ms=80)
    thump = trim_take(s.lav(B + "bfh1_hit_06.ogg", 0.9), end_db=-32, fade_ms=80)
    pool = []
    for f in ("bfh1_glass_falling_01", "bfh1_glass_falling_02", "bfh1_glass_falling_03", "bfh1_glass_falling_04"):
        pool += cut_pieces(s.lav(B + f + ".ogg"), max_ring_db=-5.0)
    rng = G.rng_for("grounded:ward_crack")

    def build(c):
        brk = brk2 if not c else brk6
        ref = rms(brk[: int(0.2 * SR)])
        b10 = rms(align(brk, 0.0)[: int(0.01 * SR)])
        k = lp(knock, 9000, 2)
        k = k * b10 / rms(k[: int(0.01 * SR)]) * db(6)
        th = lp(hp(thump, 60, 2), 450, 2)
        th = tail_shelf(th, 0.12, -10, 150, 0.05)
        th = th * ref / rms(th) * db(-5 if not c else -3)
        deb, _ = scatter(pool, 6 if not c else 10, rng, window_s=0.65, tau_s=0.26, rate=(0.8, 0.95), lvl=(-3, -10), first_at=0.05)
        deb = deb * ref / (np.abs(deb).max() + 1e-12) * db(3 if not c else 5)
        rn = lp(lp(run, 7000, 2), 7000, 2) * ref / rms(run[: int(0.2 * SR)]) * db(-9 if not c else -7)
        y = at(0, (0, align(k, 0.003)), (0, align(brk, 0.007)), (0, align(th, 0.006)), (0, deb), (0.07, rn))
        y = hp(y, 150, 2)
        y = peq(y, 5500, -3.0, 0.7)  # the glass's 4-8 kHz glare, gently: weight without dulling the crack
        y = shelf(y, 8000, -3.5)
        y = tame(y, over_db=14.0, max_cut_db=4.0)
        y = trim_take(y, end_db=-45, fade_ms=100)
        return court(y, "cast", rt60=0.55, wet_db=-16, end_db=-52)
    return build(False), build(True)


# event name, its original (A) file or None, its group/target key, the builder
EVENTS = [
    ("world_column_crash_1", "world_column_crash_1", "world_column_crash", ev_column_crash),
    ("world_rubble_1", "world_rubble_1", "world_rubble", ev_rubble),
    ("world_wood_hit_2", "world_wood_hit_2", "world_wood_hit", ev_wood_hit),
    ("body_flesh_hit_1", "body_flesh_hit_1", "body_flesh_hit", ev_flesh_hit),
    ("body_bone_crack_1", "body_bone_crack_1", "body_bone_crack", ev_bone_crack),
    ("world_step_stone_08", "world_step_stone_08", "world_step_stone", ev_step_08),
    ("cast_lock_1", "cast_lock_1", "cast_lock", ev_lock),
    ("cast_fire_impact_1", "cast_placeholder_impact_1", "cast_fire_impact", ev_fire_impact),
    ("world_ice_shatter_1", None, "world_ice_shatter", ev_ice_shatter),
    ("cast_ward_crack_1", "cast_ward_crack_1", "cast_ward_crack", ev_ward_crack),
]


def build_ab(src, only=None):
    os.makedirs(AB, exist_ok=True)
    made = []
    for name, orig, group, fn in EVENTS:
        if only and name not in only:
            continue
        b, c = fn(src)
        tgt = TARGET[group]
        takes = {}
        if orig:
            a, _ = sf.read(os.path.join(SFX, orig + ".wav"))
            takes["A"] = (a.astype(np.float64), 0.0, orig + ".wav @1446ef8")
        for k, x in (("B", b), ("C", c)):
            y, gr = level1(seal(x), tgt)
            y = seal(y)
            takes[k] = (y, gr, None)
        for k, (y, gr, _) in takes.items():
            path = os.path.join(AB, "%s_%s.wav" % (name, k))
            sf.write(path, y, SR, subtype="PCM_16")
        made.append((name, group, tgt, {k: (sf.read(os.path.join(AB, "%s_%s.wav" % (name, k)))[0], gr, note)
                                         for k, (y, gr, note) in takes.items()}, fn.__doc__))
    return made


def fmt_row(name, k, m, v, gr):
    bad = [key for key, ok in v.items() if not ok]
    return ("%-22s %s len %.2fs rise %4.1fms tail %4.0fms cen %5.0fHz <200 %5.1f >8k %5.1f lo150@500 %5.1f "
            "ring %5.1f@%4.0f gapCV %4.2f sim %4.2f jump90 %4.1f dev90 %4.1f hf3ms %5.1f s0 %5.0f end %5.0f "
            "TP %5.2f LUFS-M %5.1f GR %.1f  %s") % (
        name, k, m["len_s"], m["rise_ms"], m["tail_ms"], m["centroid"], m["lo200"], m["hi8k"], m["lo150_drop_500ms"],
        m["ring_db"], m["ring_hz"], m["gap_cv"], m["onset_sim_median"], m["env_jump90_db"], m["env_dev90_db"],
        m["hf10k_first3ms"], m["sample0_dbfs"], m["last5ms_dbfs"], m["dbtp"], m["lufs_m"], gr,
        "ok" if not bad else "misses: " + ",".join(bad))


# ---------------------------------------------------------------------------------------------
# The reel for Guy (guide section 8): per event A A, B B, C C (each take twice), loudness-matched;
# no tonal marker between events (a mallet knock would prime "toy xylophone"): 2.5 s of silence and
# the .txt timings mark them.
TAKE_NOTE = {
    "world_column_crash_1": ("a crisp real break leads, real heavy body, then the original fall", "the heavy body first, another break, falls later, denser real chips"),
    "world_rubble_1": ("the original recording, trimmed, court room", "a denser fall: more real stones under it"),
    "world_wood_hit_2": ("the original take, its boom cut, court room", "heavier: a real low knock under it, darker"),
    "body_flesh_hit_1": ("real punch over a real low body", "another real punch, heavier body"),
    "body_bone_crack_1": ("two real wood snaps over a real punch", "three other snaps over a heavier punch"),
    "world_step_stone_08": ("the original step, double hit tamed", "tighter, a little real grit"),
    "cast_lock_1": ("real claves click, held short, + damped hand-bell strike", "a dry real wood knock with a small stone tick, no bell, no pitch"),
    "cast_fire_impact_1": ("thump + real whoomph decaying + crackle pops", "heavier real hit, faster decay, more pops and stones"),
    "world_ice_shatter_1": ("a crisp glass break + glass hit as one onset, glass debris", "a crunchier, more scattered glass break"),
    "cast_ward_crack_1": ("crisp glass knock leading a real break + spray", "a different break gesture, more debris"),
}


# What a listener should know before judging (the report's "Still open", written into the reel's .txt too)
LISTEN_FOR = {
    "world_column_crash_1": "B and C are 1.86 s, inside the guide's 1.8-2.4 s but half of A's 3.52 s: next to A the "
                            "big crash may sound smaller or cut short. B sits about 2 LU under the game target "
                            "(a clearer hit costs loudness at the same peak).",
    "world_step_stone_08": "B and C are brighter than A (centroid about 640/740 Hz against A's 307) with a higher "
                           "peak-to-average ratio: on the most repeated sound in the game, listen for a clicky "
                           "'tick-tick'.",
    "cast_fire_impact_1": "The fire dies away along its own recorded decay (trimmed by at most 8 dB, from 0.25 s), "
                          "so B runs about 1.0 s with a tail of about 0.8 s, at the long end of the guide.",
    "world_ice_shatter_1": "Ice is real glass pitched down plus snow; no real CC0 ice recording yet.",
    "cast_lock_1": "B keeps a short real claves ring (about 1.9 kHz, damped from 8 ms); C is a dry knock with no definite pitch.",
}


def still_open(made):
    """Per take, the section 6/7 numbers it misses (from verdicts), and what to listen for."""
    out = []
    for name, group, tgt, takes, _ in made:
        miss = []
        for k in ("B", "C"):
            if k in takes:
                m = measure(takes[k][0])
                v = verdicts(m, group, tgt)
                bad = [key for key, ok in v.items() if not ok]
                if bad:
                    miss.append("%s misses %s" % (k, ", ".join(bad)))
        line = "%s: %s" % (name, "; ".join(miss) if miss else "B and C meet the guide's numbers")
        if name in LISTEN_FOR:
            line += ". " + LISTEN_FOR[name]
        out.append(line)
    return out


def reel(made, src, stem):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    parts, lines, t = [], [], 0.0

    def add(x):
        nonlocal t
        parts.append(x)
        t += len(x) / SR

    add(np.zeros(int(1.0 * SR)))
    for k_ev, (name, group, tgt, takes, _) in enumerate(made, 1):
        if k_ev > 1:
            add(np.zeros(int(2.5 * SR)))
        lines.append("")
        lines.append("event %2d  %s  (game loudness target %d LUFS-M)" % (k_ev, name, tgt))
        ref = min(G.lufs_m_max(v[0]) for v in takes.values())
        first = True
        for k in ["A", "B", "C"]:
            if k not in takes:
                lines.append("          take A: none (a new event, no previous sound)")
                continue
            y0 = takes[k][0]
            file_lu = G.lufs_m_max(y0)
            y = y0 * db(ref - file_lu)  # matched to the event's quietest take (gain down only)
            if k == "A":
                orig = takes[k][2].split(" @")[0]
                what = "original @1446ef8, " + orig + (" (the stand-in it replaces)" if orig.split(".wav")[0] != name else "")
            else:
                what = {"B": "grounded: ", "C": "grounded, other option: "}[k] + TAKE_NOTE.get(name, ("", ""))[k == "C"]
            for rep in (1, 2):
                if not first:
                    add(np.zeros(int((0.5 if rep == 2 else 0.9) * SR)))
                first = False
                lines.append("%7.2f s  take %s (%d/2)  %s" % (t, k, rep, what if rep == 1 else "(again)"))
                add(y)
            lines.append("          take %s: %.2f s; in the reel %.1f LUFS-M; the file itself %.1f LUFS-M = %+.1f LU vs the game target"
                         % (k, len(y) / SR, G.lufs_m_max(y), file_lu, file_lu - tgt))
    add(np.zeros(int(1.0 * SR)))
    x = np.concatenate(parts)
    pk = G.true_peak_db(x)
    if pk > CEIL:
        x = x * db(CEIL - pk)
    wav = stem + ".wav"
    sf.write(wav, x, SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-codec:a", "libmp3lame", "-b:a", "256k", stem + ".mp3"], check=True)
    os.remove(wav)
    with open(stem + ".txt", "w") as f:
        f.write("Ordan grounded SFX A/B/C reel (%s.mp3, %.1f s)\n" % (os.path.basename(stem), len(x) / SR))
        f.write("A = the original take (sound/sfx @1446ef8). B = grounded polish (real recordings, cleaned, short room).\n")
        f.write("C = a second grounded option (another real take or layer balance, described per event).\n")
        f.write("Each event: A, 0.5 s, A again, 0.9 s, B, 0.5 s, B, 0.9 s, C, 0.5 s, C; 2.5 s of silence between events\n")
        f.write("(no marker sound). Within an event every take is turned DOWN to the loudness (LUFS-M max) of that\n")
        f.write("event's quietest take, so louder never wins by itself; this is not the game level. Each take's line\n")
        f.write("says how loud the file itself is against the game's loudness target (0 = on target; negative = quieter\n")
        f.write("in the game than intended).\n")
        f.write("\n".join(lines) + "\n")
        f.write("\nStill open (the guide's measured targets these takes miss, and what to listen for; none of\n"
                "this is passed until Guy listens):\n")
        for ln in still_open(made):
            f.write("- " + ln + "\n")
    # spectrogram grid: a row per event, A | B | C
    rows = len(made)
    fig, axs = plt.subplots(rows, 3, figsize=(15, 2.3 * rows), squeeze=False)
    for r, (name, group, tgt, takes, _) in enumerate(made):
        for cidx, k in enumerate(["A", "B", "C"]):
            ax = axs[r, cidx]
            if k not in takes:
                ax.text(0.5, 0.5, "no A: new event", ha="center", va="center", transform=ax.transAxes, fontsize=10)
                ax.set_xticks([])
                ax.set_yticks([])
                ax.set_title("%s  %s" % (name, k), fontsize=9)
                continue
            y = takes[k][0]
            f, tt, S = signal.spectrogram(y, SR, nperseg=1024, noverlap=896)
            ax.pcolormesh(tt, f / 1000, 10 * np.log10(S + 1e-14), vmin=-130, vmax=-40, cmap="magma", shading="auto")
            e = rms_env(y, 5.0)
            ax2 = ax.twinx()
            ax2.plot(np.arange(len(y)) / SR, 20 * np.log10(e / e.max() + 1e-9), color="cyan", lw=0.6)
            ax2.set_ylim(-60, 3)
            ax2.set_yticks([])
            ax.set_xlim(0, 2.5 if group == "world_column_crash" else 1.6)
            ax.set_ylim(0, 16)
            ax.set_title("%s  %s  (%.2f s)" % (name, k, len(y) / SR), fontsize=9)
            if cidx == 0:
                ax.set_ylabel("kHz")
    fig.suptitle("Grounded SFX A/B/C: spectrogram 0-16 kHz (fixed -130..-40 dB), cyan = 5 ms envelope (0 to -60 dB)", fontsize=12)
    plt.tight_layout(rect=[0, 0, 1, 0.985])
    plt.savefig(stem + ".png", dpi=70)
    return lines, len(x) / SR


# ---------------------------------------------------------------------------------------------
# Style levels (docs/style/sound_style.md, "Style levels"): a stylization ladder on top of the
# picked grounded takes. Level 0 is the pick as it is; levels 1-3 rebuild it from the same real
# recordings with fewer, chunkier pieces, a shorter tail, a smaller room and a narrower band. Every
# level keeps section 5: no bit-crush or sample-rate reduction (the lo-fi colour of level 3 is two
# plain filters), no stepped amplitude, no tuned grains, no pitch on a scale (every rate is a
# continuous random draw), no periodic timing (gaps are log-normal draws), every onset a 1-3 ms
# raised-cosine rise, ONE soft saturation stage at most per file.
LADDER = os.path.join(ROOT, "art", "audio", "sfx_ladder")

# The numbers of each level (the doc's table is written from this).
#   tail:   the level's tail (peak to -40 dB, room included) as a fraction of the level-0 pick's
#   hp/lp:  the band (Hz; Butterworth, 4th order)       weight: +dB at 110 Hz (Q 0.8) before the band
#   atk:    +dB over the first ~6 ms of the attack (L3: none, its punch is the compressor's dense body;
#           a boosted spike only lowers what the one limiter pass lets the level reach)
#   room:   (kind, RT60 s, wet dB re dry energy)
#   sat:    the one soft saturation stage (peak cut dB), on the body/whoomph/thump layer ONLY, before the mix
#           (section 2.7: <= 1 dB, never on debris, cracks, ice or glass); None = only the pick's own
#   comp:   (threshold dB re the loudest detector window, ratio, attack ms, release ms, detector ms,
#           look-ahead ms) or None
#   rate:   the continuous random rate range of the pieces (x the material's base rate)
#   lim:    the one limiter pass's budget (dB of gain reduction) when levelling to the game target
#           (default 2, step 9); L3 is the strongly compressed level, so its limiter may do up to 4
#   after:  ms a handful's last piece keeps of its own decay before the tail is shortened
STYLE = {
    1: dict(name="game-crisp", tail=0.5, hp=70, lp=10000, weight=2.0, atk=3.0, room=("court", 0.25, -24.0),
            sat=None, comp=None, rate=(0.92, 1.05), after=70.0, ease=2.0),
    2: dict(name="chunky voxel", tail=0.4, hp=70, lp=7000, weight=2.0, atk=3.0, room=("box", 0.14, -15.0),
            sat=1.0, comp=None, rate=(0.88, 1.10), after=70.0, ease=2.0),
    3: dict(name="retro voxel", tail=0.3, hp=120, lp=5000, weight=1.0, atk=0.0, room=("box", 0.10, -18.0),
            sat=1.0, comp=(-16.0, 4.0, 1.0, 60.0, 1.0, 1.5), rate=(1.12, 1.35), after=50.0, ease=2.0, lim=4.0),
}
LEVEL_LINE = {
    0: "L0 grounded: the panel's pick as it is (real recordings, polished, the court room; the step walk is the "
       "pick's recipe on four takes).",
    1: "L1 game-crisp: tail halved, almost no room (RT60 0.25 s at -24 dB), the main hit plus 4-5 different big real "
       "pieces, +3 dB on the attack, +2 dB at 110 Hz, band 70 Hz-10 kHz.",
    2: "L2 chunky voxel: the blocks lead: every break or debris is a handful of different chunky real block clacks "
       "(real stones, dry wood knocks, noisy glass pieces, campfire pops; uneven timing, small continuous random pitch) "
       "at 0-1 dB under the hit, the body or whoomph cut to 100-150 ms and 6-9 dB down; tail 0.4x, LP 7 kHz, a tiny "
       "boxy room (RT60 0.14 s), one 1 dB soft stage on the body only; body hits a muffled thump-pop.",
    3: "L3 retro voxel: L2 simpler and denser: tail 0.3x, fewer pieces pitched up 1.12-1.35x so they read as small "
       "blocks, 4:1 compression (1 ms attack, 1.5 ms look-ahead), HP 120 Hz / LP 5 kHz (an old game's band, filters "
       "only, no bit-crush).",
}


# One plain line per event and level, for the reel's .txt (what a listener should hear).
LADDER_NOTE = {
    "world_column_crash_1": (
        "the pick (C): heavy body first, a real rock break, half-speed falls, dense real chips, settle stones; 1.9 s",
        "the break and the heavy body, then 5 different big real rock pieces over 0.4 s; no falls or chip bed; 0.6 s, almost dry",
        "a short crack and a short thump, then 7 chunky real stone blocks tumbling unevenly over 0.3 s, the blocks in front; 0.43 s. "
        "Listen: with the blocks in front it is much brighter than L1 (centroid about 1.35 kHz against 0.53), so ask "
        "whether it is still a column",
        "crack, a dense thump and 4 small pitched-up stone blocks falling away; compressed, old-game band; 0.37 s"),
    "world_rubble_1": (
        "the pick (C): the real stones_01 run with 9 more real stones under it; 0.7 s",
        "the run's main stone (no weak tick before it) and 4 big real stones; 0.3 s",
        "5 small real stones, the first the loudest, uneven gaps, no low thock; 0.24 s",
        "3 small pitched-up stones; 0.17 s"),
    "world_wood_hit_2": (
        "the pick (B): the real wood_hit_08, its boom cut, the court room; 0.4 s",
        "the same knock, harder attack, a little more low weight, half the tail, dry; 0.17 s",
        "the knock with a chunky real wooden-block thock at -3 dB and one small block bounce; warm, boxy; 0.14 s",
        "the knock and block a touch higher and denser, no bounce, compressed; 0.11 s"),
    "body_flesh_hit_1": (
        "the pick (B): a real punch over a real low body and a leather slap; 0.3 s",
        "the same three layers, harder attack, body +1.5 dB, half the tail; 0.17 s",
        "a muffled thump-pop: a real heavy body thump and the punch's own mid pop, LP 3.5 kHz; 0.12 s. Listen: "
        "nothing above 5.5 kHz (35 dB under L0), so ask whether it is still a hit or a pillow",
        "the thump-pop a little higher (1.1x) and compressed; 0.1 s"),
    "world_step_stone_seq": (
        "four real stone steps (the pick's recipe on four takes), a natural walk about 2 steps a second",
        "the same steps, harder heel, shorter, nearly dry",
        "each heel replaced by a different chunky real stone block (-3 dB), the scuff tail cut: blocks set down",
        "the block steps a touch higher (1.08x), very short, compressed"),
    "cast_fire_impact_1": (
        "the pick (C): a real fire whoomph dying away, a heavy real hit, 10 real campfire pops, stones; 0.9 s",
        "the whoomph and hit with half the tail, the flame, 4 big real pops and 1 stone; 0.5 s",
        "a short whoomph and hit 9 dB down, then 5 fat real ember pops in front and 2 small real stones (embers); 0.24 s",
        "whoomph, hit, 3 pitched-up pops and 1 small stone; compressed; 0.17 s. Listen: the pops carry the fire now "
        "(above 5.5 kHz it is 10 dB under L0), so ask whether it still reads as fire"),
    "world_ice_shatter_1": (
        "the pick (B): a real glass break pitched down with a glass hit as one onset, glass debris, snow; 0.6 s",
        "the break's first 150 ms, the hit and knock, 4 big real glass pieces; 0.25 s",
        "a short crack, the knock, 5 different chunky ice pieces (noisy real glass from 5 recordings, none ringing); 0.21 s",
        "the crack and 3 small pitched-up ice pieces; old-game band; 0.19 s"),
    "cast_lock_1": (
        "the pick (C): a dry real wood knock with a small stone tick, no bell; 0.35 s",
        "the same click, harder and a third as long; 0.13 s",
        "the click with a chunky real wooden-block thock at -3 dB; warm, boxy; 0.10 s",
        "the click a touch higher (1.12x), very short, compressed; 0.08 s"),
}


def bfilt(x, kind, f, order=4):
    return G.filt(x, kind, f, order)


def box_ir(name, rt60=0.14):
    """A tiny boxy room: dense early reflections at 1.5-9 ms (a small hard box), then a short diffuse
    tail; deterministic per name."""
    rng = G.rng_for("box:" + name)
    n = int((rt60 * 1.2 + 0.012) * SR)
    t = np.arange(n) / SR
    ir = np.zeros(n)
    for _ in range(16):
        tt = rng.uniform(0.0015, 0.009)
        ir[int(tt * SR)] += rng.choice([-1, 1]) * rng.uniform(0.3, 0.8) * np.exp(-6.9 * tt / rt60)
    nz = rng.standard_normal(n) * np.exp(-6.9 * t / rt60) * np.clip((t - 0.004) / 0.004, 0, 1)
    nz = lp(nz, 5000)
    nz *= np.sqrt((ir ** 2).sum()) / (np.sqrt((nz ** 2).sum()) + 1e-12) * 1.2
    ir = ir + nz
    return ir / np.sqrt((ir ** 2).sum())


def small_room(x, name, kind, rt60, wet_db):
    """The level's room: the court (step 8) made small, or the tiny box (its wet band 180 Hz-4 kHz,
    +3 dB at 500 Hz: boxy, not bright)."""
    ir = court_ir(name, rt60) if kind == "court" else box_ir(name, rt60)
    pad = np.concatenate([x, np.zeros(len(ir))])
    wet = signal.fftconvolve(pad, ir)[: len(pad)]
    if kind == "court":
        wet = lp(hp(wet, 150), 6000)
    else:
        wet = peq(lp(hp(wet, 180), 4000), 500, 3.0, 0.9)
    wet *= np.sqrt((x ** 2).sum() * 10 ** (wet_db / 10)) / (np.sqrt((wet ** 2).sum()) + 1e-12)
    return pad + wet


def compress(x, thr_db=-20.0, ratio=4.0, atk_ms=6.0, rel_ms=50.0, det_ms=2.0, look_ms=0.0):
    """A plain feed-forward compressor on a det_ms RMS level, its gain smoothed by one-pole attack and
    release in dB (continuous: no steps), applied look_ms early (a look-ahead, so a fast attack takes
    the transient's peak down smoothly instead of letting it through). The threshold is relative to the
    loudest det_ms."""
    e = 20 * np.log10(rms_env(x, det_ms) + 1e-9)
    over = np.maximum(0.0, e - (e.max() + thr_db))
    want = over * (1 - 1 / ratio)
    aa = np.exp(-1 / (atk_ms * SR / 1000))
    ar = np.exp(-1 / (rel_ms * SR / 1000))
    g = np.empty_like(want)
    cur = 0.0
    for i, v in enumerate(want):
        a = aa if v > cur else ar
        cur = a * cur + (1 - a) * v
        g[i] = cur
    k = int(look_ms * SR / 1000)
    if k:
        g = np.concatenate([g[k:], np.full(k, g[-1])])
    return x * db(-g)


def tail_ms_of(x):
    e = rms_env(x, 10.0)
    ip = int(np.argmax(e))
    above = np.nonzero(e > e.max() * db(-40))[0]
    return (above[-1] - ip) / SR * 1000


def shorten(x, tail_ms, hold_ms=30.0, knee_ms=25.0, anchor_s=None):
    """Shorten a sound's tail to tail_ms (peak to -40 dB) with a smooth exponential decay that starts
    hold_ms after the loudest 10 ms (the hit is untouched) and eases in over knee_ms (no kink). The
    decay rate is the smallest that reaches the target. Then the file ends (10 ms later, a 15 ms
    raised-cosine fade) at the first point after its last sound where the 10 ms envelope is under
    -50 dB re the file's peak AND -30 dB re that last sound's own peak, and stays under -44 dB re the
    file's peak from there on: no piece is faded before it has decayed, and a faint late re-entry
    is not left to be cut off mid-rise. The last sound is the loudest 10 ms within 60 ms of anchor_s
    (a handful's last piece), else the file's peak."""
    t = np.arange(len(x)) / SR
    t0 = int(np.argmax(rms_env(x, 10.0))) / SR + hold_ms / 1000
    d = np.maximum(0.0, t - t0)
    w = knee_ms / 1000
    u = np.where(d < w, d * d / (2 * w), d - w / 2)

    def gain(k):
        return x * db(-k * u)

    if tail_ms_of(x) > tail_ms:
        lo_k, hi_k = 0.0, 4000.0
        for _ in range(30):
            k = 0.5 * (lo_k + hi_k)
            if tail_ms_of(gain(k)) > tail_ms:
                lo_k = k
            else:
                hi_k = k
        x = gain(hi_k)
    e = rms_env(x, 10.0)
    P = e.max()
    if anchor_s is None:
        il = int(np.argmax(e))
    else:
        a0 = min(len(e) - 1, int(anchor_s * SR))
        il = a0 + int(np.argmax(e[a0:a0 + int(0.06 * SR)]))
    thr = min(P * db(-50), e[il] * db(-30))
    suf = np.maximum.accumulate(e[::-1])[::-1]
    ok = np.nonzero((e[il:] < thr) & (suf[il:] < P * db(-44)))[0]
    c = il + int(ok[0]) if len(ok) else len(x)
    end = min(len(x), c + int(0.01 * SR))
    y = x[:end].copy()
    nf = min(int(0.015 * SR), end)
    y[end - nf:] *= 1 - rc(nf)
    return y


def head(x, keep_s, fade_s=0.04):
    """The first keep_s of a take from its attack, then a raised-cosine fade of fade_s (a crack's
    own attack, without the recorded debris that follows it)."""
    x = align(x, 0.002)
    n, nf = int(keep_s * SR), int(fade_s * SR)
    y = x[: n + nf].copy()
    y[n:] *= 1 - rc(len(y) - n)
    return y


class Pool(list):
    """A list of real pieces; src[i] names the recording piece i was cut from (None: unknown)."""
    def __init__(self, items=(), src=None):
        super().__init__(items)
        self.src = list(src) if src is not None else [None] * len(self)


def pick_distinct(pool, n, rng):
    """n DIFFERENT pieces of a pool (never one piece twice in an event, section 7.5), spread over as
    many source recordings as the pool has: each next piece from a recording not used yet if there is
    one, else from another recording than the last. A pool smaller than n, or (with sources known) one
    whose pieces come from fewer than min(3, n) recordings, fails the build: replaying one recording
    at a few random pitches is a tune of one grain (section 0), whatever the source is."""
    if len(pool) < n:
        raise ValueError("handful: %d pieces asked from a pool of %d (pieces never repeat)" % (n, len(pool)))
    src = getattr(pool, "src", [None] * len(pool))
    known = [s_ for s_ in src if s_ is not None]
    if known and len(set(known)) < min(3, n):
        raise ValueError("handful: the pool's pieces come from %d recording(s); %d needed" % (len(set(known)), min(3, n)))
    order = [int(i) for i in rng.permutation(len(pool))]
    out, used = [], set()
    for _ in range(n):
        last = src[out[-1]] if out else object()
        free = [i for i in order if i not in out]
        best = ([i for i in free if src[i] is not None and src[i] not in used]
                or [i for i in free if src[i] != last] or free)
        out.append(best[0])
        used.add(src[best[0]])
    return out


def handful(pool, n, rng, first_at, span, rate, lvl=(-2.0, -10.0), sigma=0.5, min_gap=0.025, widen=0.25):
    """A handful of n DIFFERENT pieces (pick_distinct) with human timing over span seconds: gaps drawn
    log-normally (sigma 0.5), widening as the pieces settle, the set redrawn until its gaps are
    irregular (CV >= 0.35) and none is under min_gap once fitted to span (redrawn, never clamped, so no
    gap value repeats); each piece its own continuous random rate (never a note) and a falling level
    (on its loudest 10 ms, as heard) with +-2 dB jitter, the first piece the loudest."""
    for _ in range(200):
        g = np.exp(rng.normal(0.0, sigma, max(1, n - 1))) * (1 + widen * np.arange(max(1, n - 1)))
        g = g / g.sum() * span * rng.uniform(0.85, 1.0)
        if n < 3 or (g.std() / g.mean() >= 0.35 and g.min() >= min_gap):
            break
    ts = [first_at] + list(first_at + np.cumsum(g))[: n - 1]
    js = pick_distinct(pool, n, rng)
    parts = []
    for k, (t, j) in enumerate(zip(ts, js)):
        r = rng.uniform(*rate)
        gdb = lvl[0] + (lvl[1] - lvl[0]) * (k / max(1, n - 1)) + rng.uniform(-2, 2)
        if k:
            gdb = min(gdb, lvl[0] - 1.0)  # the first piece leads: no later piece is louder (no flam)
        pc = varispeed(pool[j], r)
        pc = pc / (rms_env(pc, 10.0).max() + 1e-12)  # levels by the loudest 10 ms, as heard (not by peak)
        parts.append((t, ease(pc, 2.0) * db(gdb)))  # every piece rises over 2 ms
    return at(0, *parts), ts


def biggest(pool, k, min_s=0.03):
    """The k biggest real pieces of a pool (longest decay x level): the "few big pieces"."""
    cand = [p for p in pool if len(p) >= int(min_s * SR)] or pool
    cand = sorted(cand, key=lambda p: -len(p) * rms(p[: int(0.03 * SR)]))
    return cand[:k]


def ring_of(p, lo_hz=200):
    """Section 7.3 on one piece: the largest single 100 Hz band's share (dB) of the energy above
    lo_hz (200 Hz; blocks are checked from 100 Hz, so a low thock mode counts too), 12-60 ms after
    its attack (-99 for a piece too short to ring)."""
    o = onset_index(p)
    a, b = o + int(0.012 * SR), o + int(0.060 * SR)
    if b > len(p):
        return -99.0
    Pw = np.abs(np.fft.rfft(p[a:b] * np.hanning(b - a), 8192)) ** 2
    fw = np.fft.rfftfreq(8192, 1 / SR)
    bands = np.array([Pw[(fw >= k * 100) & (fw < (k + 1) * 100)].sum() for k in range(lo_hz // 100, 200)])
    return 10 * np.log10(bands.max() / (bands.sum() + 1e-30) + 1e-30)


def block_pool(s, material):
    """Chunky "block" clacks, every one a real recording of a hard small object (section 3: never a
    synthesized grain), returned as a Pool (each piece tagged with its recording). A block is a real
    piece over the same piece at a bigger size (varispeed, band-passed, a few dB down: the chunk),
    aligned on the attack. A block that rings (section 7.3: one 100 Hz band holding more than the
    material's limit of the energy above 200 Hz, 12-60 ms after the attack) is left out.
    stone:       rubberduck's item_stone_01, bfh1_rock_hit_01, the biggest single stones of stones_01-03 and
                 rock_falling_01/04/07, over themselves at 0.6 (150 Hz-2.5 kHz, -3 dB); limit -3 dB;
    stone_small: the same real stones without the bigger-size layer (rubble: small debris stays small);
    wood:        dry real wood knocks (rubberduck's item_wood_01-03, wood_01/02/04/05: low-ring knocks, not
                 Kenney's tuned wood-block bars) over themselves at 0.6 (120 Hz-2.5 kHz, -3 dB); limit -5 dB;
    ice:         noisy real glass pieces (bfh1_glass_falling_01-04, glass_breaking_01-04/06; pieces that ring
                 are dropped when cut) at 0.75, over themselves at 0.5 (300 Hz-3 kHz, -4 dB); limit -5 dB;
    pop:         single real campfire pops (conquest's crackle cuts) slowed to 0.8: fat ember pops;
    ember:       small real stones (item_stone_02-04 cuts, HP 400 Hz): embers and cinders landing."""
    R, B = "80-CC0-RPG-SFX/", "75-cc0-breaking-falling-hit-sfx/"
    out, src = [], []

    def add(tops, chunk_rate, lo, hi, chunk_db, limit, base_rate=1.0, max_s=None):
        for tp, sname in tops:
            tp = varispeed(tp, base_rate) if base_rate != 1.0 else tp
            parts = [(0, align(tp, 0.002))]
            if chunk_rate:
                big = hp(lp(varispeed(tp, chunk_rate), hi, 2), lo, 2)
                parts.append((0, align(big, 0.002) * db(chunk_db)))
            y = trim_take(at(0, *parts), end_db=-40, fade_ms=15)
            if max_s and len(y) > int(max_s * SR):  # a block is short: its own decay, faded by max_s
                y = fade_after(y, max_s - 0.04, 0.04)[: int(max_s * SR)]
            if ring_of(y, 100) <= limit:
                out.append(y / (np.abs(y).max() + 1e-12))
                src.append(sname)

    if material in ("stone", "stone_small"):
        tops = [(p, "item_stone_01") for p in cut_pieces(s.lav(R + "item_stone_01.ogg"), max_s=0.2)]
        tops += [(p, "bfh1_rock_hit_01") for p in cut_pieces(s.lav(B + "bfh1_rock_hit_01.ogg"), max_s=0.2)]
        for f in ("stones_01", "stones_02", "stones_03"):
            tops += [(p, f) for p in biggest(cut_pieces(s.lav(R + f + ".ogg")), 3)]
        for f in ("bfh1_rock_falling_01", "bfh1_rock_falling_04", "bfh1_rock_falling_07"):
            tops += [(p, f) for p in biggest(cut_pieces(s.lav(B + f + ".ogg")), 2)]
        if material == "stone":
            add(tops, 0.6, 150, 2500, -3.0, -3.0)
        else:
            add(tops, None, 0, 0, 0, -3.0)
    elif material == "wood":
        tops = [(p, f) for f in ("item_wood_01", "item_wood_02", "item_wood_03", "wood_01", "wood_02", "wood_04", "wood_05")
                for p in cut_pieces(s.lav(R + f + ".ogg"), max_s=0.2)]
        add(tops, 0.6, 120, 2500, -3.0, -5.0, max_s=0.12)
    elif material == "ice":
        tops = [(p, f) for f in ("bfh1_glass_falling_01", "bfh1_glass_falling_02", "bfh1_glass_falling_03",
                                 "bfh1_glass_falling_04", "bfh1_glass_breaking_01", "bfh1_glass_breaking_02",
                                 "bfh1_glass_breaking_03", "bfh1_glass_breaking_04", "bfh1_glass_breaking_06")
                for p in cut_pieces(s.lav(B + f + ".ogg"), max_s=0.25, max_ring_db=-5.0)]
        add(tops, 0.5 / 0.75, 300, 3000, -4.0, -5.0, base_rate=0.75, max_s=0.11)
    elif material == "pop":
        for i in (1, 2, 3, 4, 5, 6):
            for p in cut_pieces(hp(s.conq("crackle-%d" % i), 300, 2), max_s=0.12):
                out.append(varispeed(p, 0.8))
                src.append("crackle-%d" % i)
    elif material == "ember":
        for f in ("item_stone_02", "item_stone_03", "item_stone_04"):
            for p in cut_pieces(s.lav(R + f + ".ogg"), max_s=0.1):
                p = hp(p, 400, 2)
                out.append(p / (np.abs(p).max() + 1e-12))
                src.append(f)
    else:
        raise ValueError(material)
    return Pool(out, src)


def finish(y, lv, name, tail0_ms, extra_lp=None, last_on=0.0, ease_ms=None):
    """The shared stage of a style level, in order: weight EQ -> the attack (+3 dB) -> compression
    (L3) -> the band -> the level's room -> the tail shortened to the level's fraction of the pick's
    (never before the last piece has landed and had STYLE["after"] ms of its own decay: a handful of
    pieces stays a handful) -> clean onset (a raised-cosine ease, 2 ms; the lock 3 ms) and ends.
    There is no saturation here: a level's one soft stage (STYLE["sat"]) is on the body layer only,
    in the event's builder, so cracks, debris, glass and ice stay clean (section 2.7)."""
    st = STYLE[lv]
    y = hp(y, 35, 2)
    y = peq(y, 110, st["weight"], 0.8)
    y = shape(y, atk_db=st["atk"], hold_ms=5, rel_ms=8)
    if st["comp"]:
        y = compress(y, *st["comp"])
    y = bfilt(bfilt(y, "high", st["hp"]), "low", extra_lp or st["lp"])
    kind, rt, wet = st["room"]
    y = small_room(y, name, kind, rt, wet)
    pk = int(np.argmax(rms_env(y, 10.0))) / SR
    if last_on > 0:
        hold = max(30.0, (last_on - pk) * 1000 + 25.0)
        y = shorten(y, max(st["tail"] * tail0_ms, hold + st["after"]), hold_ms=hold, anchor_s=last_on)
    else:  # a single hit: at least 60 ms of tail, the first 20 ms untouched
        y = shorten(y, max(st["tail"] * tail0_ms, 60.0), hold_ms=20.0)
    y = ease(y, ease_ms or st["ease"])  # the first onset: a natural 1-3 ms rise, never a click
    return seal(y)


def body_sat(x, lv):
    """The level's one soft saturation stage, for a body/whoomph/thump layer only (None: none)."""
    return soft_sat(x, STYLE[lv]["sat"]) if STYLE[lv]["sat"] else x


def fade_after(x, t_s, fade_s):
    """A layer cut short: a raised-cosine fade from t_s over fade_s, silence after (a body that stops)."""
    y = x.copy()
    a, n = int(t_s * SR), int(fade_s * SR)
    if a >= len(y):
        return y
    y[a:a + n] *= (1 - rc(n))[: len(y) - a]
    y[a + n:] = 0.0
    return y


def span_of(n):
    """The time a handful of n pieces spreads over (s): about 45 ms a gap on average, so each piece is
    heard as itself (the tail is then shortened only after the last one, see finish)."""
    return 0.045 * max(1, n - 1)


def lad_column_crash(s, lv, tail0):
    """Column crash (pick C: the heavy body first under bfh1_rock_breaking_01, falls, dense chips).
    L1: the crisp break (bfh1_rock_breaking_01 at 0.55, its first 350 ms) over the same real heavy body
    as the pick's B (bfh1_hit_02 LP 400 + bfh1_hit_08 LP 900 at 0.7, +1.5 dB re the break, its one soft
    stage: its weight without a sub boom) and 5 different big real rock pieces (rock_falling 01-09 /
    rock_breaking 02-03, rate 0.7-0.85) landing over 0.4 s; no falls, settle or chip bed.
    L2: the blocks lead: the break's crack only (its first 60 ms), the body cut to 120 ms and 6 dB down
    (its one soft stage, 1 dB), then 7 different chunky stone blocks, the first 1 dB under the hit.
    L3: the crack's first 60 ms, the body cut to 150 ms and 4 dB down (the compressor's dense thump),
    4 blocks pitched up, 4 dB under the hit and falling faster (-1 to -14 dB)."""
    lav = "75-cc0-breaking-falling-hit-sfx/"
    hitc = trim_take(s.lav(lav + "bfh1_rock_breaking_01.ogg", 0.55), end_db=-46, fade_ms=120)
    thud = trim_take(s.lav(lav + "bfh1_hit_02.ogg", 0.7), end_db=-40, fade_ms=120)
    knock = trim_take(s.lav(lav + "bfh1_hit_08.ogg", 0.7), end_db=-40, fade_ms=120)
    rng = G.rng_for("ladder:column_crash:%d" % lv)
    h = lp(hitc, 7000, 2)
    h = head(h, {1: 0.35, 2: 0.06, 3: 0.06}[lv], {1: 0.12, 2: 0.04, 3: 0.03}[lv])
    h = tame(h, over_db=9.0, max_cut_db=6.0)
    ref = rms(h[: int(0.1 * SR)])
    hp_t = 0.002 + peak_t(h)
    body = at(0, (0, align_peak(lp(thud, 400, 2) / rms(thud), hp_t)), (0, align_peak(lp(knock, 900, 2) / rms(knock), hp_t + 0.002)))
    if lv == 1:
        body = soft_sat(body * ref * db(-1.0), 1.0)  # the pick's one saturation stage, on the body only
        pool = []
        for f in ["bfh1_rock_falling_%02d" % i for i in range(1, 10)] + ["bfh1_rock_breaking_02", "bfh1_rock_breaking_03"]:
            pool += cut_pieces(s.lav(lav + f + ".ogg"))
        deb, ts = handful(biggest(pool, 8), 5, rng, 0.05, 0.40, (0.7, 0.85), lvl=(-3, -11))
        deb = lp(deb, 7000, 2)
        deb = deb * ref / (np.abs(deb).max() + 1e-12) * db(4)
        y = at(0, (0, align(h, 0.002)), (0, body), (0, deb))
    else:
        body = fade_after(body * ref * db({2: -7.0, 3: -4.0}[lv]), {2: 0.12, 3: 0.15}[lv], 0.04)
        body = body_sat(body, lv)
        hit = at(0, (0, align(h, 0.002)), (0, body))
        n = {2: 7, 3: 4}[lv]
        r = STYLE[lv]["rate"]
        deb, ts = handful(block_pool(s, "stone"), n, rng, 0.03, {2: 0.3, 3: 0.2}[lv], (0.85 * r[0], 0.85 * r[1]),
                          lvl={2: (-1, -9), 3: (-1, -14)}[lv], widen=0.1)  # no long hole after the short thump
        # the blocks lead (L2: the first 1 dB under the hit; L3: 4 dB, falling faster, as its compressor
        # lifts what follows the hit and the hit must stay the loudest moment)
        deb = deb * np.abs(hit).max() / (np.abs(deb).max() + 1e-12) * db({2: -1.0, 3: -4.0}[lv])
        y = at(0, (0, hit), (0, deb))
    y = peq(y, 240, -3.0, 0.9)  # the guide's mud cut (step 4)
    return finish(y, lv, "crash", tail0, last_on=ts[-1])


def redraw(make, group, tries=16):
    """A handful event built until its measured timing is irregular and its first rise natural: make(k)
    builds draw k (its own seeded RNG) and returns the finished sound. Accepted when it has fewer than
    4 onsets or a gap CV >= 0.35 with no gap repeated (7.4), and a first rise of 0.5-5 ms (7.7), measured
    as the file will be (levelled to the group's target)."""
    for k in range(tries):
        y = make(k)
        m = measure(seal(level1(seal(y), TARGET[group])[0]))
        if (m["onsets"] < 4 or (m["gap_cv"] >= 0.35 and m["gap_repeat_max"] <= 2)) and 0.5 <= m["rise_ms"] <= 5.0:
            return y
    raise ValueError("redraw: no draw of %d passes 7.4/7.7" % tries)


def lad_rubble(s, lv, tail0):
    """Rubble (pick C: stones_01 at 0.85 whole, 9 more real stones under it). L1: the run's main hit
    (its first 90 ms from the loudest stone: the weak tick before it is dropped, so there is no flam)
    and 4 different big real stones of stones_01-03 (rate 0.8-0.95). L2: 5 different small real
    stones (no bigger-size layer, HP 150 Hz: small debris stays small), the first the loudest, over 0.14 s.
    L3: 3 of them pitched up. Each level is drawn until its timing measures irregular (redraw)."""
    return redraw(lambda k: _rubble(s, lv, tail0, G.rng_for("ladder:rubble:%d" % lv + (":%d" % k if k else ""))), "world_rubble")


def _rubble(s, lv, tail0, rng):
    if lv == 1:
        x = trim_take(s.lav("80-CC0-RPG-SFX/stones_01.ogg", 0.85), end_db=-54, fade_ms=120)
        x = hp(x, 40, 2)
        e = rms_env(x, 2.0)
        ip = int(np.argmax(e[: int(0.1 * SR)]))
        a = ip - int(np.argmax((e[:ip + 1] < e[ip] * db(-20))[::-1]))
        z = np.nonzero(np.diff(np.signbit(x[max(0, a - 200): a + 1])))[0]
        a = max(0, a - 200) + (int(z[-1]) + 1 if len(z) else 200)
        h = head(ease(x[a:], 1.5), 0.09, 0.05)
        pool = []
        for f in ("stones_01", "stones_02", "stones_03"):
            pool += cut_pieces(s.lav("80-CC0-RPG-SFX/%s.ogg" % f))
        deb, ts = handful(biggest(pool, 8), 4, rng, 0.05, span_of(4), (0.8, 0.95), lvl=(-2, -9))
        deb = deb * rms(h) / (rms(deb) + 1e-12) * db(-2)
        y = at(0, (0, align(h, 0.002)), (0, deb))
    else:
        n = {2: 5, 3: 3}[lv]
        r = STYLE[lv]["rate"]
        y, ts = handful(block_pool(s, "stone_small"), n, rng, 0.002, {2: 0.14, 3: 0.08}[lv], (0.95 * r[0], 0.95 * r[1]), lvl=(0, -8))
        y = bfilt(y, "high", 150)  # small stones have no low thock: rubble stays out of the crash's register
    return finish(y, lv, "rubble", tail0, last_on=ts[-1])


def lad_wood_hit(s, lv, tail0):
    """Wood hit 2 (pick B: wood_hit_08, its boom cut, its spike tamed). L1: the same take and chain,
    then the level. L2: a chunky real wood-block thock with it (-3 dB: a dry real wood knock over itself
    at a bigger size) and one small irregular bounce (another block, 70-120 ms later, -13 dB).
    L3: the take at 1.06 with the block at 1.2, no bounce."""
    rng = G.rng_for("ladder:wood_hit:%d" % lv)
    x = trim_take(s.lav("100-CC0-wood-metal-SFX/wood_hit_08.ogg", 1.06 if lv == 3 else 1.0), end_db=-48, fade_ms=70)
    y = hp(x, 100, 2)
    y = peq(y, 190, -4.0, 0.8)
    y = peq(y, 1600, 1.5, 0.9)
    y = clip_peak(y, 4.0, 5.0)
    y = align(y, 0.002)
    if lv >= 2:
        pool = block_pool(s, "wood")
        j = pick_distinct(pool, 2, rng)
        b = varispeed(pool[j[0]], rng.uniform(1.15, 1.25) if lv == 3 else rng.uniform(0.95, 1.05))
        parts = [(0, y), (0, align(b, 0.002) * rms(y[: int(0.03 * SR)]) / rms(b[: int(0.03 * SR)]) * db(-3))]
        if lv == 2:
            bb = varispeed(pool[j[1]], rng.uniform(1.05, 1.2))
            parts.append((rng.uniform(0.07, 0.12), bb * rms(y[: int(0.03 * SR)]) / rms(bb[: int(0.03 * SR)]) * db(-13)))
        y = at(0, *parts)
    return finish(y, lv, "wood", tail0)


def lad_flesh_hit(s, lv, tail0):
    """Flesh hit (pick B: Kinoton's crush-3 punch over Kenney's impactPunch_medium, a leather slap).
    L1: the same three layers, the body +1.5 dB, then the level. L2: a short muffled "thump-pop": the
    thump is Kenney's impactPunch_heavy_000 (LP 300, its peak on the punch's, the level's one soft stage),
    the pop the punch's own first 70 ms band-passed 300 Hz-2.5 kHz, the slap LP 3 kHz at -14 dB, the
    whole LP 3.5 kHz. L3: the same at rate 1.1, then the level (LP 5 kHz)."""
    pun3 = trim_take(s.conq("crush-3"), on_db=-14, pre_ms=2.0, end_db=-40, fade_ms=60)
    slap = trim_take(s.lav("kenney_rpgaudio/Audio/dropLeather.ogg"), on_db=-14, end_db=-34, fade_ms=40, max_s=0.12)
    if lv == 1:
        body = trim_take(s.lav("kenney_impactsounds/Audio/impactPunch_medium_000.ogg"), end_db=-38, fade_ms=60)
        b = lp(body, 400, 2) * rms(pun3) / rms(body) * db(-3.5)
        b = tail_shelf(b, 0.15, -10, 150, 0.05)
        sl = hp(slap, 1000, 2) * rms(pun3) / rms(hp(slap, 1000, 2)) * db(-11)
        y = at(0, (0, align(pun3, 0.003)), (0, align(b, 0.003)), (0, align(sl, 0.004)))
        y = peq(hp(y, 90, 2), 250, -3.0, 0.9)
        return finish(y, lv, "body", tail0)
    body = trim_take(s.lav("kenney_impactsounds/Audio/impactPunch_heavy_000.ogg"), end_db=-38, fade_ms=60)
    pop = head(bp(pun3, 300, 2500), 0.07, 0.03)
    th = lp(lp(body, 300, 2), 300, 2) * rms(pop) / rms(body) * db(0)
    th = body_sat(tail_shelf(th, 0.1, -10, 150, 0.04), lv)
    sl = lp(hp(slap, 800, 2), 3000, 2)
    sl = sl * rms(pop) / rms(sl) * db(-14)
    y = at(0, (0, align(pop, 0.003)), (0, align_peak(th, 0.003 + peak_t(pop))), (0, align(sl, 0.005)))
    y = ease(y, 2.0)
    if lv == 3:
        y = varispeed(y, 1.1)
    return finish(y, lv, "body", tail0, extra_lp=3500 if lv == 2 else None)


STEP_TAKES = [("footstep02", 0.058, -12.0), ("footstep00", 0.080, -10.0), ("footstep05", None, 0.0), ("footstep01", None, 0.0)]
STEP_TIMES = [0.0, 0.512, 1.003, 1.541]  # a natural walk: about 2 steps a second, gaps 512/491/538 ms
STEP_GAINS = [0.0, -1.3, -0.4, -1.6]  # the two feet are not equally heavy, and no two steps are the same


def step_blocks(s, lv):
    """The four steps' stone blocks for a level: four DIFFERENT real stones (drawn without replacement)."""
    pool = block_pool(s, "stone")
    return [pool[j] for j in pick_distinct(pool, 4, G.rng_for("ladder:steps:%d" % lv))]


def step_take(s, k, lv, block=None):
    """One stone step, the pick's recipe (world_step_stone_08 C) on Kenney RPG footstep k: its second
    hit (the sole slap) ducked so the heel leads, HP 100, -5 dB at 240 Hz, LP 5.5 kHz, +2.5 dB at 3 kHz,
    a little real grit under the heel, +1.5 dB on the heel, a 3 ms ease; L0 adds the pick's court room.
    L2/L3: a chunky real stone block takes the place of the heel and the scuff: the step's own first
    12 ms are ducked 8 dB under the block (-3 dB re the heel), and its scuff tail is cut from 60 ms
    (40 ms fade): a block set down, with the shoe's own sole in the middle. L3 plays the step at 1.08."""
    f, duck_at, duck_db = STEP_TAKES[k]
    x = trim_take(s.lav("kenney_rpgaudio/Audio/%s.ogg" % f), end_db=-42, fade_ms=40)
    if lv == 3:
        x = varispeed(x, 1.08)
    rng = G.rng_for("grounded:step08" if k == 0 else "grounded:step:%s" % f)
    y = x
    if duck_at is not None:
        g = np.zeros(len(y))
        i0, r, h = int(duck_at * SR), int(0.006 * SR), int(0.05 * SR)
        env = np.concatenate([rc(r), np.ones(h), 1 - rc(r)]) * duck_db
        g[i0:i0 + len(env)] = env[: len(y) - i0]
        y = y * db(g)
    y = hp(y, 100, 2)
    y = peq(y, 240, -5.0, 0.9)
    y = lp(y, 5500, 2)
    y = peq(y, 3000, 2.5, 0.9)
    if lv < 2:
        pool = cut_pieces(s.lav("80-CC0-RPG-SFX/stones_04.ogg"), max_s=0.05)
        gr = varispeed(pool[int(rng.integers(0, len(pool)))], 1.15)
        y = at(0, (0, y), (onset_index(y) / SR + 0.004, gr * rms(y) / rms(gr) * db(-16)))
    else:
        r = STYLE[lv]["rate"]
        b = varispeed(block, rng.uniform(r[0], r[1]) * 0.95)
        o = onset_index(y)
        heel = rms(y[o: o + int(0.03 * SR)])
        g = np.zeros(len(y))  # the heel ducked under the block (smooth: 1 ms in, 8 ms out)
        a0, ra, hh, rr = max(0, o - int(0.001 * SR)), int(0.001 * SR), int(0.011 * SR), int(0.008 * SR)
        env = np.concatenate([rc(ra), np.ones(hh), 1 - rc(rr)]) * -8.0
        g[a0:a0 + len(env)] = env[: len(y) - a0]
        y = fade_after(y * db(g), o / SR + 0.06, 0.04)  # the scuff tail goes
        y = at(0, (0, y), (o / SR, align(b, 0.0) * heel / rms(b[: int(0.03 * SR)]) * db(-3)))
    y = shape(y, atk_db=1.5, hold_ms=4, rel_ms=6)
    y = ease(y, 3.0, at_db=-12.0)
    if lv == 0:
        return court(y, "step", rt60=0.4, wet_db=-17, end_db=-40)
    return y


def lad_steps(s, lv, tail0):
    """Four consecutive stone steps from four different real takes (Kenney RPG footstep02 - the pick,
    world_step_stone_08 C -, footstep00, 05, 01) on a natural walk: 512, 491 and 538 ms apart, the
    feet -0 / -1.3 / -0.4 / -1.6 dB. Each step is levelled to the step target alone, then placed."""
    out = []
    blocks = step_blocks(s, lv) if lv >= 2 else [None] * 4
    for k in range(4):
        y = step_take(s, k, lv, blocks[k])
        if lv:
            y = finish(y, lv, "step", tail0)
        y, _ = level1(seal(y), TARGET["world_step_stone"])
        out.append((STEP_TIMES[k], seal(y) * db(STEP_GAINS[k])))
    return at(0, *out)


def lad_lock(s, lv, tail0):
    """Cast lock (pick C: a dry real wood knock, rubberduck's wood_02, with a small stone tick,
    item_stone_02, no bell). L1: the same, then the level. L2: a chunky real wood-block thock with the
    knock (another real wood knock over itself at a bigger size, HP 250, -3 dB), the tick -12 dB.
    L3: the same at 1.12, then the level. Every level's first onset eases over 4 ms (section 6: the
    lock's rise is 1-3 ms: a 4 ms ease measures 1-2 ms 10-90%)."""
    R = "80-CC0-RPG-SFX/"
    rate = 1.12 if lv == 3 else 1.0
    knock = trim_take(s.lav(R + "wood_02.ogg", rate), end_db=-40, fade_ms=40)
    tick = trim_take(s.lav(R + "item_stone_02.ogg", rate), end_db=-36, fade_ms=30, max_s=0.08)
    k = ease(hp(knock, 250, 2), 1.5)
    tk = lp(hp(tick, 1500, 2), 6000, 2)
    tk = tk * rms(k[: int(0.03 * SR)]) / rms(tk[: int(0.03 * SR)]) * db(-9 if lv < 2 else -12)
    parts = [(0, align(k, 0.002)), (0, align(tk, 0.004))]
    if lv >= 2:
        pool = block_pool(s, "wood")
        cand = [i for i, n_ in enumerate(pool.src) if n_ != "wood_02"]  # not the knock's own recording
        b = varispeed(pool[cand[int(G.rng_for("ladder:lock").integers(0, len(cand)))]], 1.0 * rate)
        b = hp(b, 250, 2)
        parts.append((0, align(b, 0.002) * rms(k[: int(0.03 * SR)]) / rms(b[: int(0.03 * SR)]) * db(-3)))
    y = lp(at(0, *parts), 7000, 2)
    y = hp(y, 200, 2)
    y = shelf(y, 8000, -6)
    return finish(y, lv, "cast", tail0, ease_ms=4.0)


def lad_fire_impact(s, lv, tail0):
    """Fire impact (pick C: spell_fire_02 at 0.8 as the whoomph, its flame at speed, bfh1_hit_02 +
    hit_06 as the hit, 10 real campfire pops, 8 real stones). L1: the same whoomph (its one soft
    saturation), flame (-12 dB, LP 6 kHz 4th order), hits, and only 4 different big pops and 1 stone.
    L2: the pops lead: the whoomph and hits cut to 100 ms and 9 dB down (the whoomph's one soft stage),
    the flame cut to 150 ms at -14 dB, then 5 different fat ember pops (real pops at 0.8, then 0.88-1.1),
    the first 1 dB under the hit, and 2 small real stones landing as embers. L3: the whoomph cut to
    80 ms, 3 pops and 1 ember stone pitched up, no flame."""
    R = "80-CC0-RPG-SFX/"
    f2 = s.lav(R + "spell_fire_02.ogg")
    hit2 = trim_take(s.lav("75-cc0-breaking-falling-hit-sfx/bfh1_hit_02.ogg", 0.9), end_db=-36, fade_ms=80)
    hit6 = trim_take(s.lav("75-cc0-breaking-falling-hit-sfx/bfh1_hit_06.ogg", 0.9), end_db=-36, fade_ms=80)
    rng = G.rng_for("ladder:fire_impact:%d" % lv)
    wh = trim_take(varispeed(f2, 0.8), start_s=0.06, end_db=-42, fade_ms=150)
    w = hp(lp(wh, 700, 2), 70, 2)
    w = soft_sat(w, 1.0) if lv == 1 else body_sat(w, lv)
    ref = rms(w[: int(0.15 * SR)])
    h = tail_shelf(lp(hit2, 500, 2), 0.12, -10, 150, 0.06)
    h = h * ref / rms(h[: int(0.1 * SR)])
    h6 = lp(hit6, 400, 2)
    h6 = h6 * ref / rms(h6[: int(0.1 * SR)]) * db(-4)
    parts = [(0, align(w, 0.0)), (0, align(h, 0.0)), (0, align(h6, 0.0))]
    if lv == 1:
        fl = trim_take(f2, start_s=0.06, end_db=-40, fade_ms=150)
        fl = bfilt(hp(fl, 900, 2), "low", 6000)
        fl = fl * ref / rms(fl[: int(0.15 * SR)]) * db(-12)
        parts.append((0, align(fl, 0.002)))
        pops = []
        for i in (1, 2, 3, 4, 5, 6):
            pops += cut_pieces(hp(s.conq("crackle-%d" % i), 300, 2), max_s=0.12)
        pp, ts = handful(biggest(pops, 6, min_s=0.02), 4, rng, 0.015, span_of(4), (0.9, 1.1), lvl=(-2, -8))
        stones = cut_pieces(s.lav(R + "stones_02.ogg")) + cut_pieces(s.lav(R + "stones_03.ogg"))
        st1 = varispeed(biggest(stones, 1)[0], 0.9)
        dd = at(0, (0.045, st1 * db(-4)))
        pp = lp(pp, 6000, 2)
        pp = pp * ref / (np.abs(pp).max() + 1e-12) * db(-2)
        dd = dd * ref / (np.abs(dd).max() + 1e-12) * db(-5)
        y = at(0, *parts, (0, pp), (0, dd))
    else:
        cut = {2: 0.10, 3: 0.08}[lv]
        hit = at(0, *[(0, fade_after(p_ * db(-9.0), cut, 0.05)) for _, p_ in parts])
        if lv == 2:
            fl = trim_take(f2, start_s=0.06, end_db=-40, fade_ms=150)
            fl = lp(hp(fl, 900, 2), 6000, 2)
            fl = fade_after(align(fl * ref / rms(fl[: int(0.15 * SR)]) * db(-14), 0.002), 0.15, 0.05)
            hit = at(0, (0, hit), (0, fl))
        r = STYLE[lv]["rate"]
        n, m = {2: (5, 2), 3: (3, 1)}[lv]
        pp, ts = handful(block_pool(s, "pop"), n, rng, 0.012, span_of(n), r, lvl=(-1, -8))
        dd, _ = handful(block_pool(s, "ember"), m, rng, 0.035, span_of(n) * 0.7, (r[0] * 1.05, r[1] * 1.05), lvl=(-5, -9))
        pp = lp(pp, 6000, 2)
        hpk = np.abs(hit).max()
        pp = pp * hpk / (np.abs(pp).max() + 1e-12) * db(-1.0)  # the pops lead
        dd = dd * hpk / (np.abs(dd).max() + 1e-12) * db(-7.0)
        y = at(0, (0, hit), (0, pp), (0, dd))
    y = hp(y, 40, 2)
    i0 = onset_index(y, -30)
    n4 = int(0.004 * SR)
    y[:i0] = 0.0
    y[i0:i0 + n4] *= rc(n4)  # a fireball lands with a thump, it does not click
    return finish(y, lv, "fire", tail0, last_on=ts[-1])


def lad_ice_shatter(s, lv, tail0):
    """Ice shatter (pick B: bfh1_glass_breaking_05 at 0.8 with the damped glass hit as one onset, a
    real low knock, 8 real glass pieces, snow). L1: the break's first 150 ms, the hit, the knock (+1 dB)
    and 4 different big real glass pieces (rate 0.75-0.9), the snow -14 dB. L2: the break's crack only
    (its first 50 ms), the glass hit damped from 15 ms (280 dB/s: its 3 kHz partial does not hold) and
    5 different chunky ice pieces over 0.1 s (noisy real glass pieces at 0.75 over themselves at a bigger size, from
    at least 3 recordings, none ringing: 7.3 at -5 dB). L3: the crack's first 30 ms and 3 pieces pitched
    up, over 60 ms (tail 0.3x)."""
    B = "75-cc0-breaking-falling-hit-sfx/"
    rng = G.rng_for("ladder:ice_shatter:%d" % lv)
    hit = trim_take(s.lav(B + "bfh1_glass_hit_02.ogg", 0.78), end_db=-40, fade_ms=60)
    brk5 = trim_take(s.lav(B + "bfh1_glass_breaking_05.ogg", 0.8), end_db=-46, fade_ms=120)
    knock = trim_take(s.lav(B + "bfh1_hit_05.ogg", 0.9), end_db=-36, fade_ms=60)
    snow = trim_take(s.lav("kenney_impactsounds/Audio/footstep_snow_000.ogg"), end_db=-30, fade_ms=50)
    brk = head(brk5, {1: 0.15, 2: 0.05, 3: 0.03}[lv], {1: 0.08, 2: 0.03, 3: 0.02}[lv])
    ref = rms(brk5[: int(0.3 * SR)])
    b20 = rms(align(brk, 0.0)[: int(0.02 * SR)])
    h = align(lp(hit, 7000, 2), 0.0)
    d0, rate_db = (0.03, 120.0) if lv == 1 else (0.015, 280.0)
    h = h * db(-np.maximum(0.0, np.arange(len(h)) / SR - d0) * rate_db)
    h = h * b20 / rms(h[: int(0.02 * SR)]) * db(-3)
    th = tail_shelf(lp(knock, 500, 2), 0.1, -10, 150, 0.05)
    th = th * ref / rms(th[: int(0.08 * SR)]) * db(-1)
    if lv == 1:
        pool = []
        for f in ("bfh1_glass_falling_01", "bfh1_glass_falling_02", "bfh1_glass_falling_03", "bfh1_glass_falling_04",
                  "bfh1_glass_breaking_06"):
            pool += cut_pieces(s.lav(B + f + ".ogg"), max_ring_db=-5.0)
        deb, ts = handful(biggest(pool, 8), 4, rng, 0.03, span_of(4), (0.75, 0.9), lvl=(-2, -9))
        deb = lp(deb, 9000, 2) * ref / (np.abs(deb).max() + 1e-12) * db(3)
    else:
        r = STYLE[lv]["rate"]
        n = {2: 5, 3: 3}[lv]
        deb, ts = handful(block_pool(s, "ice"), n, rng, 0.02, {2: 0.10, 3: 0.06}[lv], r, lvl=(-1, -8))
        deb = deb * ref / (np.abs(deb).max() + 1e-12) * db(3)
    sn = hp(snow, 500, 2)
    sn = sn * ref / rms(sn) * db({1: -14, 2: -16, 3: -18}[lv])
    y = at(0, (0, align(brk, 0.003)), (0, at(0, (0.003, h))), (0, align(th, 0.004)), (0, deb), (0.006, sn))
    y = hp(y, 120, 2)
    y = shelf(y, 9000, -4)
    return finish(y, lv, "ice", tail0, last_on=ts[-1])


# event, the group (loudness target), the level-0 pick (a file of art/audio/sfx_ab, or None: built
# here), the ladder builder
LADDER_EVENTS = [
    ("world_column_crash_1", "world_column_crash", "C", lad_column_crash),
    ("world_rubble_1", "world_rubble", "C", lad_rubble),
    ("world_wood_hit_2", "world_wood_hit", "B", lad_wood_hit),
    ("body_flesh_hit_1", "body_flesh_hit", "B", lad_flesh_hit),
    ("world_step_stone_seq", "world_step_stone", None, lad_steps),
    ("cast_fire_impact_1", "cast_fire_impact", "C", lad_fire_impact),
    ("world_ice_shatter_1", "world_ice_shatter", "B", lad_ice_shatter),
    ("cast_lock_1", "cast_lock", "C", lad_lock),
]


def verdicts_style(m, lv, name=""):
    """The section 5/7 checks every style level keeps (its lengths and rooms are the level's, not the
    section 6 table's): starts and ends at zero, the ceiling, a natural first rise (0.5-5 ms), irregular
    timing where there are 4+ onsets (not for a walk: steps are rhythmic by nature), no ring on matter."""
    v = {"start0": m["sample0_dbfs"] < -60 and m["last5ms_dbfs"] < -60, "dbtp": m["dbtp"] <= CEIL + 0.05,
         "rise": 0.5 <= m["rise_ms"] <= 5.0}
    if m["onsets"] >= 4 and "step" not in name:
        v["gap_cv"] = m["gap_cv"] >= 0.3 and m["gap_repeat_max"] <= 2
    if "ice" not in name:
        v["no_ring"] = m["ring_db"] <= -3.0
    return v


def build_ladder(src, levels=(0, 1, 2, 3), only=None):
    """art/audio/sfx_ladder/<event>_L<n>.wav for the asked levels. L0 is the panel's pick, copied
    unchanged from art/audio/sfx_ab (the step sequence's L0 is built: the pick is its first step).
    Every level is levelled to the event's game target with one limiter pass (the step sequence:
    each step alone)."""
    os.makedirs(LADDER, exist_ok=True)
    made = []
    for name, group, pick, fn in LADDER_EVENTS:
        if only and name not in only:
            continue
        tgt = TARGET[group]
        if pick:
            l0, _ = sf.read(os.path.join(AB, "%s_%s.wav" % (name, pick)))
            tail0 = tail_ms_of(l0)
        else:
            tail0 = tail_ms_of(step_take(src, 0, 0))
        files = {}
        for lv in levels:
            if lv == 1:  # L1 is the set's level now: the same builders as the game files (tools/sfx_l1.py)
                import sfx_l1
                y, gr = sfx_l1.ladder_l1(src, name)
            elif lv == 0:
                y, gr = (l0, 0.0) if pick else (seal(fn(src, 0, tail0)), 0.0)
            elif name == "world_step_stone_seq":
                y, gr = seal(fn(src, lv, tail0)), 0.0
            else:
                y, gr = level1(seal(fn(src, lv, tail0)), tgt, STYLE[lv].get("lim", 2.0))
                y = seal(y)
            path = os.path.join(LADDER, "%s_L%d.wav" % (name, lv))
            sf.write(path, y, SR, subtype="PCM_16")
            files[lv] = (sf.read(path)[0], gr)
        made.append((name, group, tgt, tail0, files, fn.__doc__))
    return made


def k_max(x, w_s):
    """The loudest w_s window of the K-weighted signal (LUFS; 0.4 s = LUFS-M max). Short impacts are
    heard over about 100-200 ms, so the reel matches on 0.4 s AND 0.1 s."""
    w = int(w_s * SR)
    y = G._kweight(np.concatenate([np.zeros(w), x, np.zeros(w)])) ** 2
    c = np.cumsum(np.concatenate([[0.0], y]))
    return -0.691 + 10 * np.log10(((c[w:] - c[:-w]) / w).max() + 1e-20)


def heard(x):
    """The reel's matching loudness: the mean of the 400 ms and the 100 ms K-weighted maxima. One gain
    cannot match a long level (L0) and a short one on both windows (matching on the larger cut leaves the
    short levels up to 2 dB hotter on 100 ms); the mean is the minimax choice, the same deviation either
    way, so neither the long nor the short level wins by loudness."""
    return 0.5 * (G.lufs_m_max(x) + k_max(x, 0.1))


def ladder_reel(made, stem):
    """For Guy: per event L0, 0.7 s, L1, 0.7 s, L2, 0.7 s, L3, then 2 s of silence; each level turned
    down to the event's quietest level (heard(): the mean of the 400 ms and the 100 ms loudness), so
    louder never wins; no marker sounds. The .txt lists what is left on each window."""
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    parts, lines, t = [], [], 0.0

    def add(x):
        nonlocal t
        parts.append(x)
        t += len(x) / SR

    add(np.zeros(int(1.0 * SR)))
    for k_ev, (name, group, tgt, tail0, files, _) in enumerate(made, 1):
        if k_ev > 1:
            add(np.zeros(int(2.0 * SR)))
        ref = min(heard(v[0]) for v in files.values())
        lines.append("")
        lines.append("event %d  %s" % (k_ev, name))
        for lv in sorted(files):
            if lv != min(files):
                add(np.zeros(int(0.7 * SR)))
            y = files[lv][0]
            y = y * db(ref - heard(y))
            lines.append("%8.2f s  L%d  %s" % (t, lv, LADDER_NOTE[name][lv]))
            lines.append("            (in the reel: 400 ms %.1f LUFS, 100 ms %.1f LUFS)" % (G.lufs_m_max(y), k_max(y, 0.1)))
            add(y)
    add(np.zeros(int(1.0 * SR)))
    x = np.concatenate(parts)
    pk = G.true_peak_db(x)
    if pk > CEIL:
        x = x * db(CEIL - pk)
    wav = stem + ".wav"
    sf.write(wav, x, SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-codec:a", "libmp3lame", "-b:a", "256k", stem + ".mp3"], check=True)
    os.remove(wav)
    with open(stem + ".txt", "w") as f:
        f.write("Ordan SFX style ladder (%s.mp3, %.1f s)\n" % (os.path.basename(stem), len(x) / SR))
        f.write("Each event: L0, 0.7 s, L1, 0.7 s, L2, 0.7 s, L3, then 2 s of silence (no marker sound).\n")
        f.write("Within an event every level is turned DOWN to its quietest level, so louder never wins. Loudness here\n")
        f.write("is the mean of the loudest 400 ms (LUFS-M max) and the loudest 100 ms (short impacts are heard over\n")
        f.write("about 100-200 ms). One gain cannot match a long level and a short one on both windows; the mean leaves\n")
        f.write("the same small difference either way, listed per event below. Event order:\n")
        for k_ev, m in enumerate(made, 1):
            f.write("  %d. %s\n" % (k_ev, m[0]))
        f.write("\nThe levels:\n")
        for lv in sorted(LEVEL_LINE):
            f.write("  " + LEVEL_LINE[lv] + "\n")
        under = ["%s L%d %+.1f" % (m[0], lv, G.lufs_m_max(v[0]) - m[2]) for m in made for lv, v in sorted(m[4].items())
                 if G.lufs_m_max(v[0]) - m[2] < -1.5]
        f.write("\nLoudness in the game (not this reel): every file is levelled to its event's game target (LUFS-M max,\n"
                "a 400 ms window) with ONE limiter pass, at most 2 dB (L3, the compressed level: 4 dB). A level much\n"
                "shorter than 400 ms holds less energy in that window at the same peak, so it can stay under. More than\n"
                "1.5 LU under:\n")
        f.write("  " + "; ".join(under or ["none"]) + ".\n"
                "The attack boost is NOT the knob that buys this back (a boosted spike only lowers the reachable level).\n"
                "Once a level is chosen, the knobs are a denser body (L3's compressor) or a bigger limiter budget.\n")
        f.write("\nStart time of every level (and what it is):\n")
        f.write("\n".join(lines) + "\n")
    rows = len(made)
    lvls = sorted(made[0][4])
    fig, axs = plt.subplots(rows, len(lvls), figsize=(4 * len(lvls), 2.2 * rows), squeeze=False)
    for r, (name, group, tgt, tail0, files, _) in enumerate(made):
        for c, lv in enumerate(lvls):
            ax = axs[r, c]
            y = files[lv][0]
            f_, tt, S_ = signal.spectrogram(y, SR, nperseg=1024, noverlap=896)
            ax.pcolormesh(tt, f_ / 1000, 10 * np.log10(S_ + 1e-14), vmin=-130, vmax=-40, cmap="magma", shading="auto")
            e = rms_env(y, 5.0)
            ax2 = ax.twinx()
            ax2.plot(np.arange(len(y)) / SR, 20 * np.log10(e / e.max() + 1e-9), color="cyan", lw=0.6)
            ax2.set_ylim(-60, 3)
            ax2.set_yticks([])
            ax.set_xlim(0, 2.0 if group in ("world_column_crash", "world_step_stone") else 1.0)
            ax.set_ylim(0, 16)
            ax.set_title("%s  L%d  (%.2f s)" % (name, lv, len(y) / SR), fontsize=9)
            if c == 0:
                ax.set_ylabel("kHz")
    fig.suptitle("SFX style ladder L0-L3: spectrogram 0-16 kHz (fixed -130..-40 dB), cyan = 5 ms envelope (0 to -60 dB)", fontsize=12)
    plt.tight_layout(rect=[0, 0, 1, 0.985])
    plt.savefig(stem + ".png", dpi=70)
    return len(x) / SR



def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fetch")
    ap.add_argument("--src")
    ap.add_argument("--vcsl", help="a VCSL checkout (default SRC/VCSL)")
    ap.add_argument("--ab", action="store_true")
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--reel")
    ap.add_argument("--measure", nargs="*")
    ap.add_argument("--style", nargs="*", type=int, help="style levels 0-3 (the ladder), into art/audio/sfx_ladder")
    ap.add_argument("--ladder", help="STEM: the style-ladder reel STEM.mp3/.txt/.png (with --style)")
    ap.add_argument("--l1", action="store_true", help="every art/audio/sfx file and the ladder's L1, at L1 (section 10)")
    ap.add_argument("--chunks", action="store_true", help="art/audio/sfx/chunk_burst_<mat>_<size>_<take>.wav at L1")
    ap.add_argument("--l1-reels", help="DIR: sfx_l1_reel / sfx_l1_chunks / sfx_l1_before_after (.mp3 + .txt) into DIR")
    ap.add_argument("--orig-rev", default="1446ef8", help="the commit whose art/audio/sfx is the 'before' of the reel")
    a = ap.parse_args()
    if a.fetch:
        fetch(a.fetch)
        return
    if a.measure:
        for p in a.measure:
            x = G.load(p)
            m = measure(x)
            print(fmt_row(os.path.basename(p), "", m, {}, 0.0))
        return
    src = Src(a.src, a.vcsl)
    if a.l1 or a.chunks:
        import tempfile
        import sfx_l1
        orig = None
        if a.l1_reels:  # the original set, from git, before this build overwrites it
            orig = tempfile.mkdtemp(prefix="sfx_orig_")
            for f in sorted(os.listdir(SFX)):
                if f.endswith(".wav") and not f.startswith("chunk_"):
                    with open(os.path.join(orig, f), "wb") as fo:
                        fo.write(subprocess.run(["git", "-C", ROOT, "show", "%s:art/audio/sfx/%s" % (a.orig_rev, f)],
                                                capture_output=True, check=True).stdout)
        made, chunks = [], []
        if a.l1:
            made = sfx_l1.build_set(src, a.only)
            if not a.only:
                sfx_l1.build_ladder_l1(src)
            for stem, group, loop, y, gr in made:
                print(sfx_l1.row(stem, group, y, gr, loop))
        if a.chunks:
            chunks = sfx_l1.build_chunks(src)
            for mat, size, take, y, gr, n in chunks:
                print(sfx_l1.row("chunk_burst_%s_%d_%d" % (mat, size, take), None, y, gr) + "  pieces %d" % n)
        if a.l1_reels:
            os.makedirs(a.l1_reels, exist_ok=True)
            if made and not a.only:
                print("reel %.1f s" % sfx_l1.set_reel(made, os.path.join(a.l1_reels, "sfx_l1_reel")))
                print("before/after %.1f s" % sfx_l1.before_after_reel(src, orig, os.path.join(a.l1_reels, "sfx_l1_before_after")))
                print("chosen vs final %.1f s" % sfx_l1.chosen_reel(os.path.join(a.l1_reels, "sfx_l1_chosen_vs_final")))
            if chunks:
                print("chunks %.1f s" % sfx_l1.chunk_reel(chunks, os.path.join(a.l1_reels, "sfx_l1_chunks")))
        return
    if a.style is not None:
        made = build_ladder(src, tuple(a.style) or (0, 1, 2, 3), a.only)
        for name, group, tgt, tail0, files, _ in made:
            for lv, (y, gr) in sorted(files.items()):
                m = measure(y)
                print(fmt_row("%s L%d" % (name, lv), "", m, verdicts_style(m, lv, name), gr))
        if a.ladder:
            print("ladder %s.mp3 %.1f s" % (a.ladder, ladder_reel(made, a.ladder)))
        return
    made = build_ab(src, a.only)
    for name, group, tgt, takes, doc in made:
        for k in ["A", "B", "C"]:
            if k in takes:
                y, gr, _ = takes[k]
                m = measure(y)
                print(fmt_row(name, k, m, verdicts(m, group, tgt), gr))
    if a.reel:
        lines, dur = reel(made, src, a.reel)
        print("reel %s.mp3 %.1f s" % (a.reel, dur))


if __name__ == "__main__":
    main()
