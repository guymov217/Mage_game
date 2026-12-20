#!/usr/bin/env python3
"""Ordan's sound effects (art/audio/sfx/): the casting sounds made in code, the courtyard's
sounds cut from real CC0 recordings, and the body's blows ported from Wrecksmith.

    python3 tools/gen_sfx.py --fetch SRC     # clone the CC0 sources (pinned commits) into SRC
    python3 tools/gen_sfx.py --src SRC       # make every file in art/audio/sfx/, print the levels
    python3 tools/gen_sfx.py --src SRC --reel OUT_STEM   # and OUT_STEM.mp3 + OUT_STEM.png

Every file is made the same way each run: each sound has its own RNG seeded by its name
(never the game's RNG). Sources, licences and what was done to them: art/CREDITS.md.
No ElevenLabs, no AI, no text-to-speech: synthesis (ours) and CC0 recordings only.

Needs: python3, numpy, scipy, soundfile, pyloudnorm, matplotlib (reel only), ffmpeg, git.
"""
import argparse
import json
import os
import subprocess
import sys
import zlib

import numpy as np
import soundfile as sf
from scipy import signal

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "audio", "sfx")

# The CC0 sources, pinned (art/CREDITS.md says what each file is and who recorded it).
LAV = ("https://github.com/lavenderdotpet/cc0-public-domain-sounds", "f2b6264f9ab89fabc266914c3654685d68c5a39b")
CONQ = ("https://github.com/hoffspot/conquest", "2720044b4eb113e56b311a2500928f2be429150b")
CS = "conquest/client/sounds/"
LAV_PATHS = ["LICENSE", "kenney_impactsounds/License.txt", "kenney_rpgaudio/License.txt",
             "kenney_rpgaudio/Audio", "Micro Pack - Organic Wooshes", "75-cc0-breaking-falling-hit-sfx",
             "100-CC0-wood-metal-SFX", "100-cc0-sfx-2", "80-CC0-RPG-SFX"]
CONQ_FILES = ["step-stone-%d" % i for i in range(1, 7)] + ["cloth-rustle-%d" % i for i in range(1, 7)] + \
             ["crackle-%d" % i for i in range(1, 7)] + ["owl-1", "owl-2", "owl-3", "brazier-loop-1",
             "hearth-loop-1", "stream-loop-1", "wind-open-1", "death-thud-big-1", "death-thud-big-3"]

# ---------------------------------------------------------------------------------------------
# Loudness targets (dB): one-shots by their loudest 400 ms (EBU momentary max, "LUFS-M max"),
# loops by their integrated loudness (LUFS-I). All under a -1 dBTP ceiling. The voices the
# casting sounds sit under are about -24 LUFS-M max (Wrecksmith's men, measured).
TARGET = {
    "cast_draw_core": -33, "cast_draw_shimmer": -37, "cast_draw_air": -38, "cast_spark": -40,
    "cast_lock": -30, "cast_cancel": -29, "cast_perfect_bell": -24, "cast_misfire": -26,
    "cast_ward_hum": -32, "cast_ward_crack": -22, "cast_placeholder_cast": -26, "cast_placeholder_impact": -22,
    "world_step_stone": -30, "world_robe_move": -34, "world_robe_turn": -32, "world_robe_sudden": -29,
    "world_torch": -34, "world_fountain": -32, "world_night_bed": -44, "world_owl_far": -40,
    "world_column_crack": -22, "world_column_groan": -24, "world_column_crash": -16, "world_rubble": -26,
    "world_wood_hit": -21, "world_wood_burn": -30,
    "body_flesh_hit": -21, "body_bone_crack": -20, "body_sever": -19, "body_cut": -24, "body_stab": -21,
}
CEILING_DBTP = -1.0


def rng_for(name):
    return np.random.default_rng(zlib.crc32(name.encode()))


# ---------------------------------------------------------------------------------------------
# Building blocks
def load(path, speed=1.0):
    """A file as mono float64 at SR (speed != 1: played faster/slower, pitch with it, like tape)."""
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-ac", "1", "-ar", str(SR), "-f", "f64le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, np.float64).copy()
    if speed != 1.0:
        x = varispeed(x, speed)
    return x


def varispeed(x, speed):
    from fractions import Fraction
    fr = Fraction(1.0 / speed).limit_denominator(200)
    return signal.resample_poly(x, fr.numerator, fr.denominator)


def sos(kind, f, order=2):
    if kind == "band":
        return signal.butter(order, [f[0], f[1]], "bandpass", fs=SR, output="sos")
    return signal.butter(order, f, kind, fs=SR, output="sos")


def filt(x, kind, f, order=2):
    return signal.sosfilt(sos(kind, f, order), x)


def lp1(x, hz):
    """One pole of low-pass (Wrecksmith's _lp_k): y += (x - y) * k."""
    k = 1.0 - np.exp(-2 * np.pi * hz / SR)
    return signal.lfilter([k], [1.0, -(1.0 - k)], x)


def lp2(x, hz):
    return lp1(lp1(x, hz), hz)


def band2(x, lo, hi):
    return lp2(x, hi) - lp2(x, lo)


def fade(x, a=0.002, r=0.01):
    x = x.copy()
    na, nr = max(1, int(a * SR)), max(1, int(r * SR))
    x[:na] *= np.linspace(0, 1, na) ** 2
    x[-nr:] *= np.linspace(1, 0, nr) ** 2
    return x


def trim(x, thresh_db=-60.0, pre=0.004, tail_db=-62.0, min_len=0.05, fade_out=0.03):
    """From just before the onset to where it dies under tail_db (relative to its peak), faded."""
    env = np.abs(signal.hilbert(x)) if len(x) < SR * 8 else np.abs(x)
    env = lp1(env, 60)
    pk = env.max() + 1e-12
    on = np.argmax(env > pk * 10 ** (thresh_db / 20))
    on = max(0, on - int(pre * SR))
    above = np.nonzero(env > pk * 10 ** (tail_db / 20))[0]
    end = max(above[-1] + 1 if len(above) else len(x), on + int(min_len * SR))
    return fade(x[on:end], 0.001, fade_out)


def pad_to(x, n):
    return np.concatenate([x, np.zeros(max(0, n - len(x)))])[: max(n, len(x))]


def mix(*parts):
    n = max(len(p) for _, p in parts)
    out = np.zeros(n)
    for at, p in parts:
        i = int(at * SR)
        out[i:i + len(p)] += p[: n - i]
    return out


def periodic_noise(n, rng, shape):
    """Noise that loops with no seam (made in the frequency domain): shape(f) -> amplitude."""
    f = np.fft.rfftfreq(n, 1 / SR)
    spec = shape(f) * np.exp(2j * np.pi * rng.random(len(f)))
    spec[0] = 0
    x = np.fft.irfft(spec, n)
    return x / (np.abs(x).max() + 1e-12)


def qf(f, L):
    """A frequency rounded to a whole number of cycles in L seconds (so a loop of L has no seam)."""
    return round(f * L) / L


def room_ir(name, rt60=1.1, lp_hz=5000.0, pre=0.012):
    """A stone court's tail: decaying noise, duller as it dies (our own, seeded)."""
    rng = rng_for("ir:" + name)
    n = int(rt60 * SR)
    t = np.arange(n) / SR
    nz = rng.standard_normal(n)
    bright = filt(nz, "low", lp_hz, 2)
    dull = filt(nz, "low", lp_hz / 5, 2)
    w = np.exp(-t / (rt60 / 3.0))
    ir = (bright * w + dull * (1 - w)) * np.exp(-6.9 * t / rt60)
    ir = np.concatenate([np.zeros(int(pre * SR)), ir])
    return ir / np.sqrt((ir ** 2).sum())


def verb(x, name, wet=0.25, rt60=1.1, lp_hz=5000.0):
    y = signal.fftconvolve(np.concatenate([x, np.zeros(int(rt60 * SR))]), room_ir(name, rt60, lp_hz))[: len(x) + int(rt60 * SR)]
    dry = np.concatenate([x, np.zeros(int(rt60 * SR))])
    y = y * (np.sqrt((dry ** 2).sum()) / (np.sqrt((y ** 2).sum()) + 1e-12))
    return trim(dry + wet * y, thresh_db=-80, pre=0.0, tail_db=-66)


def denoise(x, reduce_db=14.0, pct=12, alpha=1.6):
    """A light spectral gate: each bin's floor is a low percentile of its frames; what is near it is
    turned down, never by more than reduce_db (so it doesn't chirp)."""
    f, t, Z = signal.stft(x, SR, nperseg=1024, noverlap=768)
    mag = np.abs(Z)
    noise = np.percentile(mag, pct, axis=1, keepdims=True)
    g = np.clip(1.0 - (alpha * noise / (mag + 1e-12)) ** 2, 0, 1) ** 0.5
    floor = 10 ** (-reduce_db / 20)
    g = np.maximum(g, floor)
    g = signal.lfilter([0.5], [1, -0.5], g, axis=1)  # smoothed in time: no musical noise
    _, y = signal.istft(Z * g, SR, nperseg=1024, noverlap=768)
    return y[: len(x)]


def eq_match(x, ref_spec, cur_spec, max_db=8.0):
    """Tilt x toward ref (third-octave-smoothed magnitude spectra), within +-max_db."""
    n = 4096
    f = np.fft.rfftfreq(n, 1 / SR)
    g = np.clip(20 * np.log10((ref_spec + 1e-9) / (cur_spec + 1e-9)), -max_db, max_db)
    h = np.fft.irfft(10 ** (g / 20), n)
    h = np.roll(h, n // 2) * np.hanning(n)
    return signal.fftconvolve(x, h)[n // 2: n // 2 + len(x)]


def smooth_spec(xs):
    n = 4096
    f = np.fft.rfftfreq(n, 1 / SR)
    acc = np.zeros(len(f))
    for x in xs:
        acc += np.abs(np.fft.rfft(pad_to(x, n)[:n] * np.hanning(n))) ** 2
    acc = np.sqrt(acc / len(xs))
    out = np.empty_like(acc)
    for i, fi in enumerate(f):  # third-octave smoothing
        lo, hi = fi / 2 ** (1 / 6), fi * 2 ** (1 / 6) + 20
        out[i] = acc[(f >= lo) & (f <= hi)].mean()
    return out


# ---------------------------------------------------------------------------------------------
# Measuring (BS.1770 K-weighting via pyloudnorm's filters)
def _kweight(x):
    import pyloudnorm as pyln
    m = pyln.Meter(SR)
    y = x.astype(np.float64)
    for f in m._filters.values():
        y = f.apply_filter(y)
    return y


def lufs_m_max(x):
    w = int(0.4 * SR)
    y = _kweight(np.concatenate([np.zeros(w), x, np.zeros(w)])) ** 2
    c = np.cumsum(np.concatenate([[0.0], y]))
    ms = (c[w:] - c[:-w]) / w
    return -0.691 + 10 * np.log10(ms.max() + 1e-20)


def lufs_i(x, loop=False):
    import pyloudnorm as pyln
    if loop:
        x = np.concatenate([x, x])
    return pyln.Meter(SR).integrated_loudness(x)


def true_peak_db(x):
    return 20 * np.log10(np.abs(signal.resample_poly(x, 4, 1)).max() + 1e-12)


def limit(x, ceiling_db=CEILING_DBTP, release=0.06):
    """A look-ahead peak limiter on the 4x-oversampled peaks (only where needed): the gain each
    sample needs, held over the look-ahead either side, smoothed over it (a ramp, never a step:
    a stepped gain is a click), then let go slowly."""
    from scipy.ndimage import minimum_filter1d, uniform_filter1d
    c = 10 ** ((ceiling_db - 0.3) / 20)
    pk = pad_to(np.abs(signal.resample_poly(x, 4, 1)).reshape(-1, 4).max(axis=1)[: len(x)], len(x))
    need = np.minimum(1.0, c / (pk + 1e-12))
    la = int(0.002 * SR)
    g = uniform_filter1d(minimum_filter1d(need, size=2 * la + 1, mode="nearest"), size=la, mode="nearest")
    a = np.exp(-1 / (release * SR))
    out = np.empty_like(g)
    cur = 1.0
    for i, v in enumerate(g):
        cur = v if v < cur else a * cur + (1 - a) * v
        out[i] = cur
    return x * out


def level(x, target, loop=False):
    """To the target loudness; a one-shot whose peaks would pass the ceiling is limited, and the
    gain taken again (a few rounds), so it lands on the target under the ceiling."""
    y = x
    for _ in range(5):
        cur = lufs_i(y, loop) if loop else lufs_m_max(y)
        y = y * 10 ** ((target - cur) / 20)
        if true_peak_db(y) <= CEILING_DBTP:
            break
        if loop:  # a loop is never limited: turned down instead
            y = y * 10 ** ((CEILING_DBTP - 0.2 - true_peak_db(y)) / 20)
            break
        y = limit(y)
    return y


# ---------------------------------------------------------------------------------------------
# Loops: a recorded bed made to loop by crossfading its tail into its head (equal power)
def make_loop(x, length_s, xfade_s=1.5, start_s=0.0):
    n, xf, s = int(length_s * SR), int(xfade_s * SR), int(start_s * SR)
    seg = x[s: s + n + xf]
    assert len(seg) == n + xf, "source too short for the loop"
    out = seg[:n].copy()
    th = np.linspace(0, np.pi / 2, xf)
    out[:xf] = seg[:xf] * np.sin(th) + seg[n:n + xf] * np.cos(th)
    return out


def seam_report(x, probes=400):
    """How the joint of a loop compares with every other point of it, played round: the sample step
    second difference across the joint as a percentile of all the loop's, and the spectral change
    (log-spectrum flux, 2048-sample frames, the largest of the 3 frames over the point) as a
    percentile of the same measure at 400 points spread round the loop. A seam that clicks or
    jumps sits near 100; one that can't be told from anywhere else, anywhere."""
    n = len(x)
    # the second difference (how far a sample departs from the line through the two before it):
    # a click or a jump at the joint is a big departure, a smooth joint an ordinary one
    xx = np.concatenate([x[-2:], x])
    d2 = np.abs(xx[2:] - 2 * xx[1:-1] + xx[:-2])
    step_pct = (d2 < d2[0]).mean() * 100
    nw, hop = 2048, 512
    win = np.hanning(nw)
    def flux_at(p):
        idx = (p + np.arange(-2 * hop - nw // 2, 2 * hop + nw // 2)) % n
        seg = x[idx]
        fr = np.lib.stride_tricks.sliding_window_view(seg, nw)[::hop][:5] * win
        M = np.log(np.abs(np.fft.rfft(fr, axis=1)) + 1e-7)
        return np.sqrt((np.diff(M, axis=0) ** 2).mean(axis=1))[1:4].max()
    ref = np.array([flux_at(p) for p in np.linspace(0, n, probes, endpoint=False).astype(int)[1:]])
    j = flux_at(0)
    return {"seam_step_pct": round(float(step_pct), 1), "seam_flux_pct": round(float((ref < j).mean() * 100), 1)}


# ---------------------------------------------------------------------------------------------
# CASTING: made in code
def s_draw_core(L=4.0):
    """The wand's hum while drawing, its body: a warm tone and its octave, a second voice half a
    hertz off (a slow beat), breathing a little; whole cycles in L, so it loops with no seam. The
    game raises its pitch and level with the charge (sound.draw_* in data/tuning.json)."""
    n = int(L * SR)
    t = np.arange(n) / SR
    f0 = qf(196.0, L)
    x = np.zeros(n)
    for h, a in [(1, 1.0), (2, 0.42), (3, 0.16), (4, 0.07), (5, 0.03)]:
        x += a * np.sin(2 * np.pi * qf(f0 * h, L) * t + 0.3 * h)
        x += 0.6 * a * np.sin(2 * np.pi * qf(f0 * h + 0.5, L) * t + 1.1 * h)
    x += 0.05 * np.sin(2 * np.pi * qf(f0 * 2.76, L) * t)  # a glassy rim partial (the wand's own)
    x *= 1.0 + 0.12 * np.sin(2 * np.pi * qf(0.75, L) * t)
    nz = periodic_noise(n, rng_for("draw_core"), lambda f: np.exp(-((np.log2((f + 1) / 400)) ** 2) * 2))
    return x + 0.05 * nz


def s_draw_shimmer(L=4.0):
    """The bright layer that comes in as the charge builds: high partials of the same note,
    each flickering at its own rate, over a thin band of glittering noise."""
    n = int(L * SR)
    t = np.arange(n) / SR
    rng = rng_for("draw_shimmer")
    x = np.zeros(n)
    for f, a in [(1568, 1.0), (2352, 0.6), (3136, 0.55), (3920, 0.3), (4704, 0.25), (6272, 0.12)]:
        rate = qf(rng.uniform(2.5, 7.5), L)
        am = 0.55 + 0.45 * np.sin(2 * np.pi * rate * t + rng.uniform(0, 6.28))
        x += a * am * (np.sin(2 * np.pi * qf(f, L) * t) + 0.7 * np.sin(2 * np.pi * qf(f + 1.25, L) * t + 1.0))
    nz = periodic_noise(n, rng, lambda f: ((f > 5000) & (f < 10000)) * 1.0)
    flick = 0.5 + 0.5 * np.sin(2 * np.pi * qf(11.0, L) * t) * np.sin(2 * np.pi * qf(3.25, L) * t)
    return x / 3 + 0.35 * nz * flick


def s_draw_air(L=4.0):
    """The wand moving through the air: a soft band of noise, slowly moving (the game follows
    the pen's speed with its level)."""
    n = int(L * SR)
    t = np.arange(n) / SR
    rng = rng_for("draw_air")
    a = periodic_noise(n, rng, lambda f: np.exp(-((np.log2((f + 1) / 900)) ** 2) * 1.2))
    b = periodic_noise(n, rng, lambda f: np.exp(-((np.log2((f + 1) / 2200)) ** 2) * 1.5))
    m = 0.5 + 0.5 * np.sin(2 * np.pi * qf(0.5, L) * t)
    return a * (0.6 + 0.4 * m) + 0.6 * b * (1 - 0.5 * m)


def s_spark(i):
    """A spark off the pen: one to three tiny clicks, each ringing a moment high up."""
    rng = rng_for("spark%d" % i)
    n = int(0.045 * SR)
    x = np.zeros(n)
    at = 0
    for k in range(rng.integers(1, 4)):
        imp = np.zeros(n)
        imp[at] = rng.uniform(0.5, 1.0) * rng.choice([-1, 1])
        fc = rng.uniform(3200, 8000)
        b, a = signal.iirpeak(fc, rng.uniform(6, 14), SR)
        x += signal.lfilter(b, a, imp) + 0.12 * filt(filt(imp, "high", 2500), "low", 9000)
        at += int(rng.uniform(0.002, 0.009) * SR)
    return fade(filt(x, "low", 10000, 2), 0.0005, 0.008)


def s_lock(i):
    """The aim locking: a soft rune "tik", a small stone tile knocked (a few inharmonic modes, a
    soft strike), and a faint ring of the rune after it."""
    rng = rng_for("lock%d" % i)
    n = int(0.55 * SR)
    t = np.arange(n) / SR
    f = 1450 * (1 + 0.07 * (i - 1)) * rng.uniform(0.98, 1.02)
    x = np.zeros(n)
    for r, a, d in [(1.0, 1.0, 70), (2.32, 0.45, 95), (4.25, 0.25, 140), (6.63, 0.12, 190)]:
        x += a * np.sin(2 * np.pi * f * r * t + rng.uniform(0, 6.28)) * np.exp(-d * t)
    strike = np.zeros(n)
    m = int(0.0012 * SR)
    strike[:m] = np.sin(np.pi * np.arange(m) / m)
    x = signal.fftconvolve(x, strike / strike.sum())[:n] * 3
    knock = filt(rng.standard_normal(n), "band", [600, 3000]) * np.exp(-t * 350) * 0.5
    body = np.sin(2 * np.pi * 430 * t) * np.exp(-t * 45) * 0.35
    ring = (np.sin(2 * np.pi * 2093 * t) + 0.6 * np.sin(2 * np.pi * 3139 * t + 1)) * np.exp(-t * 11) * 0.025 * (1 - np.exp(-t * 200))
    return fade(x + knock + body + ring, 0.0005, 0.04)


def s_cancel(i):
    """The grey trace dying: a sputter of little crackles, thinning out and sinking, over the
    hum dropping away under it."""
    rng = rng_for("cancel%d" % i)
    L = 0.85 + 0.1 * i
    n = int(L * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    tt = 0.0
    while tt < L - 0.05:
        lam = 90 * np.exp(-tt / 0.2) + 5
        tt += rng.exponential(1 / lam)
        if tt >= L - 0.05:
            break
        g = int(rng.uniform(0.002, 0.009) * SR)
        c = 5200 * np.exp(-tt / 0.3) + 500
        grain = filt(rng.standard_normal(g + 400), "band", [c * 0.6, min(c * 1.6, 16000)])[:g] * np.hanning(g)
        i0 = int(tt * SR)
        x[i0:i0 + g] += grain[: n - i0] * rng.uniform(0.3, 1.0) * np.exp(-tt / 0.32)
    hiss = filt(rng.standard_normal(n), "band", [1500, 6000]) * np.exp(-t / 0.12) * 0.08
    f = 320 * np.exp(-t / 0.5) + 120
    hum = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.22) * 0.18 * (0.7 + 0.3 * np.sin(2 * np.pi * 13 * t))
    return fade(x + hiss + hum, 0.002, 0.08)


# A church bell's partials (ratios to the prime, from measured tuned bells: hum, prime, tierce,
# quint, nominal, deciem, undeciem, duodeciem, double octave, ...), how loud, and their T60 (s).
BELL = [(0.500, 0.55, 2.4), (1.000, 0.50, 1.7), (1.183, 0.45, 1.3), (1.506, 0.16, 0.9), (2.000, 0.60, 1.0),
        (2.514, 0.20, 0.55), (2.662, 0.12, 0.5), (3.011, 0.15, 0.45), (4.166, 0.07, 0.3), (5.433, 0.04, 0.2),
        (6.796, 0.02, 0.15)]


def s_bell(i):
    """The perfect cast: a small bronze bell struck once with a soft mallet. Its real partials,
    each a doublet a fraction of a hertz apart (the slow warble of a real bell), the upper ones
    dying first, short and warm (no bright ding on top)."""
    rng = rng_for("bell%d" % i)
    prime = [392.0, 349.2][i - 1]
    L = 2.4
    n = int(L * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for r, a, t60 in BELL:
        f = prime * r * rng.uniform(0.998, 1.002)
        split = rng.uniform(0.4, 1.6)
        d = 6.9 / (t60 * 0.75)
        ph = rng.uniform(0, 6.28, 2)
        x += a * np.exp(-d * t) * (np.sin(2 * np.pi * f * t + ph[0]) + 0.55 * np.sin(2 * np.pi * (f + split) * t + ph[1]))
    x *= 1 - np.exp(-t * 900)  # a felt mallet, not a click
    strike = filt(rng.standard_normal(n), "low", 2500) * np.exp(-t * 260) * 0.25
    x = filt(x + strike, "low", 7000, 2)
    return fade(x, 0.001, 0.25)


def s_misfire(i):
    """A misfire, the mixture fighting itself: a rough buzz of two tones that clash, choked and
    stuttering as it falls, sharp pops through it, and a last puff."""
    rng = rng_for("misfire%d" % i)
    L = 0.9
    n = int(L * SR)
    t = np.arange(n) / SR
    f = (300 + 40 * i) * np.exp(-t / 0.45) + 90
    ph = 2 * np.pi * np.cumsum(f) / SR
    buzz = sum(np.sin(h * ph) / h for h in range(1, 9)) + sum(np.sin(h * ph * 1.059 + 1) / h for h in range(1, 7))
    gate = np.zeros(n)
    tt = 0.0
    while tt < L:
        on, off = rng.uniform(0.012, 0.05), rng.uniform(0.008, 0.04) * (1 + 2 * tt)
        a, b = int(tt * SR), int((tt + on) * SR)
        gate[a:b] = 1
        tt += on + off
    gate = lp1(gate, 120)
    buzz = filt(buzz * gate, "low", 2400) * np.exp(-t / 0.35) * 0.3
    pops = np.zeros(n)
    for _ in range(rng.integers(5, 9)):
        at = int(rng.uniform(0.0, 0.6) * SR)
        g = int(rng.uniform(0.003, 0.012) * SR)
        pops[at:at + g] += filt(rng.standard_normal(g + 200), "band", [400, 5000])[:g] * np.hanning(g) * rng.uniform(0.5, 1.2)
        k = np.arange(n - at) / SR
        pops[at:] += np.sin(2 * np.pi * rng.uniform(90, 150) * k) * np.exp(-k * 40) * 0.25
    puff = mix((0.55 + 0.05 * i, filt(rng.standard_normal(int(0.25 * SR)), "low", 1400) * np.hanning(int(0.25 * SR)) * 0.35))
    return fade(mix((0, buzz), (0, pops), (0, puff)), 0.001, 0.06)


def s_ward_hum(L=6.0):
    """The Ward held: a low glassy membrane, its fundamental and octave with a few inharmonic glass
    modes breathing slowly over it, a faint high shimmer. Whole cycles in L: a seamless loop."""
    n = int(L * SR)
    t = np.arange(n) / SR
    f0 = qf(98.0, L)
    x = np.sin(2 * np.pi * f0 * t) + 0.5 * np.sin(2 * np.pi * qf(2 * f0, L) * t + 0.4)
    for r, a, rate in [(2.76, 0.25, 0.5), (5.40, 0.12, 1 / 3), (8.93, 0.07, 0.5 + 1 / 6)]:
        x += a * (0.6 + 0.4 * np.sin(2 * np.pi * qf(rate, L) * t)) * (
            np.sin(2 * np.pi * qf(f0 * r, L) * t) + np.sin(2 * np.pi * qf(f0 * r + 0.5, L) * t + 2))
    x += 0.05 * np.sin(2 * np.pi * qf(2205, L) * t) * (0.5 + 0.5 * np.sin(2 * np.pi * qf(4.5, L) * t))
    x *= 1 + 0.1 * np.sin(2 * np.pi * qf(0.5, L) * t)
    nz = periodic_noise(n, rng_for("ward_hum"), lambda f: ((f > 150) & (f < 700)) * 1.0)
    return x + 0.08 * nz


def s_ward_crack(i):
    """The Ward breaking: a sharp crack, a spray of glassy pings, a knock under it, and the hum's
    own partials sliding down and dying as it falls apart."""
    rng = rng_for("ward_crack%d" % i)
    L = 1.5
    n = int(L * SR)
    t = np.arange(n) / SR
    crack = filt(rng.standard_normal(n), "high", 1200) * np.exp(-t * 300) * 0.9
    pings = np.zeros(n)
    for _ in range(rng.integers(24, 40)):
        at = rng.exponential(0.06)
        if at > 0.5:
            continue
        k = int(at * SR)
        u = t[: n - k]
        f = rng.uniform(2000, 8500)
        pings[k:] += (np.sin(2 * np.pi * f * u) + 0.4 * np.sin(2 * np.pi * f * 2.71 * u)) * np.exp(-u * rng.uniform(35, 90)) * rng.uniform(0.1, 0.4) * np.exp(-at * 4)
    knock = np.sin(2 * np.pi * np.cumsum(70 + 40 * np.exp(-t * 30)) / SR) * np.exp(-t * 14) * 0.6
    glide = 1 - 0.3 * (1 - np.exp(-t * 2.5))
    fall = sum(a * np.sin(2 * np.pi * np.cumsum(98 * r * glide) / SR) for r, a in [(2.76, 0.4), (5.4, 0.25), (8.93, 0.15)])
    fall *= np.exp(-t * 3.2) * (1 - np.exp(-t * 60)) * 0.35
    return fade(crack + pings + knock + fall, 0.0005, 0.2)


def s_ph_cast(i):
    """A placeholder cast (until each school has its own): air pushed out from the wand, a soft
    tone rising through it. Neutral, quiet."""
    rng = rng_for("phcast%d" % i)
    L = 0.6
    n = int(L * SR)
    t = np.arange(n) / SR
    env = np.sin(np.pi * np.clip(t / L, 0, 1)) ** 1.5
    nz = rng.standard_normal(n)
    p = np.clip(t / L, 0, 1)  # the band rising with the push: a low band giving way to a high one
    y = filt(nz, "band", [300, 900]) * (1 - p) + filt(nz, "band", [900, 2600]) * p
    tone = np.sin(2 * np.pi * np.cumsum(330 * (1 + 0.5 * t / L) * (1 + 0.05 * (i - 1))) / SR) * 0.12
    return fade((y * 0.9 + tone) * env, 0.003, 0.05)


def s_ph_impact(i):
    """A placeholder impact: a soft deep knock and a puff of air, the court answering."""
    rng = rng_for("phimp%d" % i)
    L = 0.5
    n = int(L * SR)
    t = np.arange(n) / SR
    knock = np.sin(2 * np.pi * np.cumsum((55 + 30 * np.exp(-t * 25)) * (1 + 0.08 * (i - 1))) / SR) * np.exp(-t * 13)
    puff = filt(rng.standard_normal(n), "low", 2200) * np.exp(-t * 28) * 0.8
    return verb(fade(knock + puff, 0.001, 0.05), "phimp", 0.18, 1.0)


# ---------------------------------------------------------------------------------------------
# BODY: Wrecksmith's blows (scripts/autoload/sfx.gd _blow_sound, voxel_arena 8e4855d), the same
# recipe ported to numpy at 44.1 kHz with our own seeded RNG.
BLOWS_PEAK = {"chop": 0.55, "crunch": 0.5, "thud": 0.7, "slash": 0.45, "stab": 0.5}
BLOWS_LEN = {"chop": 0.22, "crunch": 0.28, "thud": 0.28, "slash": 0.2, "stab": 0.22}


def wreck_blow(kind, take):
    rng = rng_for("blow:%s:%d" % (kind, take))
    tone = 1.0 + (take - 1) * 0.06
    n = int(SR * BLOWS_LEN[kind])
    L = n / SR
    t = np.arange(n) / SR
    w = rng.uniform(-1, 1, n)
    grain = (rng.uniform(20, 34), rng.uniform(0, 2 * np.pi))
    def ph(fr):
        return 2 * np.pi * np.cumsum(fr) / SR
    if kind == "chop":
        thwack = band2(w, 700, 2400) * np.exp(-t * 70)
        wet = band2(w, 260, 900) * np.exp(-t * 38) * (0.55 + 0.45 * np.sin(2 * np.pi * grain[0] * t + grain[1]))
        s = thwack * 2.4 + wet * 2.0 + np.sin(ph((145 - 60 * np.minimum(1, t / 0.06)) * tone)) * 0.55 * np.exp(-t * 24)
    elif kind == "crunch":
        cracks, tc = [], 0.004
        for _ in range(rng.integers(4, 8)):
            cracks.append((tc, rng.uniform(0.0025, 0.005), rng.uniform(0.55, 1.0) * np.exp(-tc * 8)))
            tc += rng.uniform(0.008, 0.03)
        crk, ring = np.zeros(n), np.zeros(n)
        for c0, cl, ca in cracks:
            u = t - c0
            m = (u >= 0) & (u < 0.03)
            ring[m] += np.sin(2 * np.pi * (1100 + 900 * cl / 0.005) * tone * u[m]) * ca * np.exp(-u[m] * 420) * np.minimum(1, u[m] * 1000)
            m = (u >= 0) & (u < cl)
            crk[m] += w[m] * ca * np.sin(np.pi * u[m] / cl)
        s = np.sin(ph(np.full(n, 105 * tone))) * 0.55 * np.exp(-t * 24) + band2(w, 180, 650) * np.exp(-t * 60) + band2(crk, 700, 2200) * 1.4 + ring * 0.45
    elif kind == "slash":
        s = band2(w, 1100, 3200) * np.exp(-t * 95) * 2.4 + np.sin(ph(np.full(n, 165 * tone))) * 0.28 * np.exp(-t * 45)
    elif kind == "stab":
        push = band2(w, 380, 1400) * np.exp(-t * 48)
        wet = band2(w, 180, 600) * np.exp(-t * 30) * (0.6 + 0.4 * np.sin(2 * np.pi * grain[0] * t + grain[1]))
        s = push * 2.2 + wet * 1.8 + np.sin(ph((185 - 65 * np.minimum(1, t / 0.1)) * tone)) * 0.55 * np.exp(-t * 24)
    elif kind == "thud":
        smack = band2(w, 160, 900) * np.exp(-t * 42)
        s = np.sin(ph((88 - 22 * np.minimum(1, t / 0.15)) * tone)) * np.exp(-t * 19) + np.sin(ph(np.full(n, 176 * tone))) * 0.3 * np.exp(-t * 36) + smack * 2.6
    s = s * np.minimum(1, t * 450) * np.minimum(1, (L - t) * 200)
    s = filt(s, "low", 10000, 4)  # Wrecksmith made them at 22.05 kHz: nothing above 11 kHz, as there
    # nothing under 40 Hz (two poles of high-pass), every take to the same peak
    s = s - lp1(s, 40)
    s = s - lp1(s, 40)
    return s * BLOWS_PEAK[kind] / (np.abs(s).max() + 1e-12)


def b_sever(take):
    """A limb taken off: Wrecksmith's chop with the bone's crunch under it (as its lodge_fx
    pairs them), the crunch a moment late."""
    c = wreck_blow("chop", take)
    k = wreck_blow("crunch", take) * 0.8
    return mix((0, c), (0.012, k))


# ---------------------------------------------------------------------------------------------
# WORLD: real CC0 recordings, cut and treated
def w_steps(src):
    """Soft boots on flagstones: Nox_Sound's boots on rock (6 footfalls, via conquest's cuts,
    lightly denoised) and four of Kenney's RPG footsteps (heel and toe), their tone matched to
    Nox's and their click softened (a soft sole, not a heel)."""
    nox = []
    for i in range(1, 7):
        x = load(_conq(src, "step-stone-%d" % i))
        x = denoise(filt(filt(x, "high", 60), "low", 9000, 2), 24, 20, 2.0)
        nox.append(trim(x, tail_db=-48, fade_out=0.05))
    ken = []
    for k in ["00", "02", "04", "06"]:
        x = load(os.path.join(src, "lav/kenney_rpgaudio/Audio/footstep%s.ogg" % k)) * 0.5
        x = filt(filt(x, "high", 60), "low", 5500, 2)
        ken.append(trim(x, tail_db=-50, fade_out=0.04))
    ref, cur = smooth_spec(nox), smooth_spec(ken)
    ken = [fade(eq_match(x, ref, cur, 9.0), 0.001, 0.04) for x in ken]
    return nox + ken


def w_robe(src):
    out = {}
    out["move"] = [trim(denoise(load(_conq(src, "cloth-rustle-%d" % i)), 10), tail_db=-50, fade_out=0.08) for i in (1, 2, 3)]
    turn = []
    for f in ["cloth2", "cloth3", "cloth1"]:
        x = load(os.path.join(src, "lav/kenney_rpgaudio/Audio/%s.ogg" % f)) * 0.5
        turn.append(trim(filt(x, "high", 90), tail_db=-50, fade_out=0.06))
    out["turn"] = turn
    sud = []
    for k, (sw, cl) in enumerate([("Classic Swish 1", "cloth-rustle-5"), ("Classic Swish 2", "cloth-rustle-4"), ("Classic Swish 3", "cloth-rustle-6")]):
        s = load(os.path.join(src, "lav/Micro Pack - Organic Wooshes/%s.wav" % sw))
        s = filt(filt(s, "high", 120), "low", 7000, 2)
        s = denoise(s, 18)
        s = trim(s, tail_db=-42, fade_out=0.06)
        c = trim(denoise(load(_conq(src, cl)), 10), tail_db=-48, fade_out=0.05)
        c = c * (np.sqrt((s ** 2).mean()) / (np.sqrt((c ** 2).mean()) + 1e-12)) * 0.8
        sud.append(fade(mix((0, s), (0.025, c)), 0.002, 0.05))
    out["sudden"] = sud
    return out


def w_torch(src):
    """A torch on the wall: Nox_Sound's small campfire (conquest's brazier bed, to 11 kHz) made to
    loop, with SKrafft's close campfire crackles (full band) scattered through it on a circle (a
    crackle that runs over the end comes round to the start: the loop stays seamless)."""
    bed = load(_conq(src, "brazier-loop-1"))
    L = 10.0
    loop = make_loop(bed, L, 1.5, 0.3)
    return sprinkle(src, loop, "torch", 14, 0.5)


def sprinkle(src, loop, name, count, gain):
    rng = rng_for("sprinkle:" + name)
    cr = [trim(filt(denoise(filt(load(_conq(src, "crackle-%d" % i)), "high", 300), 30, 30, 2.5), "low", 11000, 4), tail_db=-50, fade_out=0.02) for i in range(1, 7)]
    n = len(loop)
    out = loop.copy()
    rms = np.sqrt((loop ** 2).mean())
    for _ in range(count):
        c = cr[rng.integers(0, 6)] * rng.uniform(0.3, 1.0)
        c = c * rms * gain / (np.sqrt((c ** 2).mean()) + 1e-12)
        at = rng.integers(0, n)
        idx = (at + np.arange(len(c))) % n
        np.add.at(out, idx, c)
    return out


def w_fountain(src):
    """The courtyard fountain: Nox_Sound's calm stream (water trickling over stones) made into a
    20 s loop, a little of its low rush taken off (a basin, not a river)."""
    x = load(_conq(src, "stream-loop-1"))
    x = filt(x, "high", 180, 2)
    return make_loop(x, 20.0, 2.0, 1.0)


def w_night(src):
    """The night court: felix.blume's wind over dry grass, far off (only its low part left, and
    that softened), a 28 s loop. Nothing else: the owl calls apart (world_owl_far_*)."""
    x = load(_conq(src, "wind-open-1"))
    x = filt(filt(x, "low", 1600, 2), "high", 70, 2)
    return make_loop(x, 28.0, 3.0, 0.5)


def w_owl(src):
    """A far owl (Gerent's tawny hoots via conquest's cuts): low-passed and set back in the court."""
    out = []
    for i in (1, 2, 3):
        x = load(_conq(src, "owl-%d" % i))
        x = denoise(filt(x, "low", 2200, 2), 14)
        x = trim(x, tail_db=-50)
        out.append(verb(x, "owl", 0.55, 1.6, 2500))
    return out


def w_column(src):
    lav = os.path.join(src, "lav/75-cc0-breaking-falling-hit-sfx")
    out = {}
    # crack: rubberduck's rock breaking, slowed (a bigger stone, a lower crack), a stony knock
    # under it (our own), the court's tail
    cr = []
    for k, (f, sp) in enumerate([("bfh1_rock_breaking_02", 0.72), ("bfh1_rock_breaking_03", 0.66), ("bfh1_rock_breaking_01", 0.75)]):
        x = load(os.path.join(lav, f + ".ogg"), sp) * 0.5
        x = trim(filt(x, "high", 50), tail_db=-55)
        n = len(x)
        t = np.arange(n) / SR
        knock = np.sin(2 * np.pi * np.cumsum(95 + 60 * np.exp(-t * 40)) / SR) * np.exp(-t * 16) * np.sqrt((x ** 2).mean()) * 2.5
        cr.append(verb(x + knock, "column", 0.3, 1.3))
    out["crack"] = cr
    # groan: grains of real stone (rubberduck's stones, taken apart into 6-20 ms pieces, an octave
    # down) dragged in a stick-slip rhythm, with the column's low mode excited by the slips
    gr = []
    st = [load(os.path.join(src, "lav/100-cc0-sfx-2/sfx100v2_stones_0%d.ogg" % i), 0.5) for i in (1, 2, 3)]
    for k in (1, 2):
        rng = rng_for("groan%d" % k)
        L = 2.6
        n = int(L * SR)
        t = np.arange(n) / SR
        y = np.zeros(n)
        tt = 0.0
        while tt < L - 0.1:
            env = np.sin(np.pi * tt / L) ** 0.7
            gl = int(rng.uniform(0.006, 0.02) * SR)
            s = st[rng.integers(0, 3)]
            a = rng.integers(0, len(s) - gl)
            g = s[a:a + gl] * np.hanning(gl) * env * rng.uniform(0.3, 1.0)
            i0 = int(tt * SR)
            y[i0:i0 + gl] += g[: n - i0]
            tt += rng.uniform(0.004, 0.018) * (1.6 - env)
        slip = lp1(np.abs(y), 30)
        f = 62 * (1 + 0.15 * np.sin(2 * np.pi * 0.4 * t + k))
        mode = np.sin(2 * np.pi * np.cumsum(f) / SR) * slip * 6 + np.sin(2 * np.pi * np.cumsum(f * 2.3) / SR) * slip * 2
        y = filt(y, "low", 2500, 2) + mode
        gr.append(verb(fade(y, 0.15, 0.4), "column", 0.35, 1.4, 3000))
    out["groan"] = gr
    # crash: the column landing: rubberduck's falling rocks halved in speed (an octave down, twice
    # as long), jmdh's body falling to the floor under it (slowed), a low boom of the ground (our own),
    # the court's tail
    cs = []
    for k, (f1, f2, th) in enumerate([("bfh1_rock_falling_03", "bfh1_rock_falling_01", "death-thud-big-1"),
                                      ("bfh1_rock_falling_01", "bfh1_rock_falling_05", "death-thud-big-3")]):
        a = trim(load(os.path.join(lav, f1 + ".ogg"), 0.5) * 0.5, tail_db=-55)
        b = trim(load(os.path.join(lav, f2 + ".ogg"), 0.62) * 0.5, tail_db=-55)
        h = trim(denoise(load(_conq(src, th), 0.8), 12), tail_db=-50)
        n = int(0.9 * SR)
        t = np.arange(n) / SR
        boom = np.sin(2 * np.pi * np.cumsum(48 + 30 * np.exp(-t * 18)) / SR) * np.exp(-t * 6) * (1 - np.exp(-t * 300))
        ra = np.sqrt((a ** 2).mean())
        y = mix((0, a), (0.06, b * 0.7), (0, h * ra / (np.sqrt((h ** 2).mean()) + 1e-12) * 1.2), (0, boom * ra * 2.2))
        cs.append(verb(filt(y, "high", 32, 2), "column", 0.35, 1.6))
    out["crash"] = cs
    # rubble settling: rubberduck's stones, a touch slower, quieter, a short tail
    rb = []
    for f, sp in [("80-CC0-RPG-SFX/stones_01", 0.85), ("80-CC0-RPG-SFX/stones_04", 0.8), ("100-cc0-sfx-2/sfx100v2_stones_03", 0.8)]:
        x = trim(load(os.path.join(src, "lav", f + ".ogg"), sp) * 0.5, tail_db=-55)
        rb.append(verb(x, "column", 0.25, 1.0))
    out["rubble"] = rb
    return out


def w_wood(src):
    """A wooden screen struck: rubberduck's wood hits (their cut-off ends given a natural decay
    and the court's tail). Burning: florianreichelt's fire crackles (conquest's hearth bed) made to
    loop, with SKrafft's crackles scattered on it."""
    hits = []
    for f in ["wood_hit_03", "wood_hit_08", "wood_hit_04"]:
        x = load(os.path.join(src, "lav/100-CC0-wood-metal-SFX/%s.ogg" % f)) * 0.5
        x = trim(filt(x, "high", 60), tail_db=-55, fade_out=0.06)
        hits.append(verb(x, "wood", 0.22, 0.9))
    bed = load(_conq(src, "hearth-loop-1"))
    burn = sprinkle(src, make_loop(bed, 16.0, 2.0, 0.5), "burn", 26, 0.7)
    return hits, burn


def _conq(src, stem):
    d = os.path.join(src, CS)
    for f in os.listdir(d):
        if f.startswith(stem + "."):
            return os.path.join(d, f)
    raise FileNotFoundError(stem)


# ---------------------------------------------------------------------------------------------
def build(src):
    os.makedirs(OUT, exist_ok=True)
    made = []  # (file, category, loop, samples)

    def put(name, cat, x, loop=False, ogg=False):
        y = level(x, TARGET[cat], loop)
        path = os.path.join(OUT, name + (".ogg" if ogg else ".wav"))
        if ogg:
            sf.write(path, y.astype(np.float32), SR, format="OGG", subtype="VORBIS")
        else:
            sf.write(path, y, SR, subtype="PCM_16")
        made.append((os.path.basename(path), cat, loop, y))

    # casting (ours)
    put("cast_draw_core_loop", "cast_draw_core", s_draw_core(), loop=True)
    put("cast_draw_shimmer_loop", "cast_draw_shimmer", s_draw_shimmer(), loop=True)
    put("cast_draw_air_loop", "cast_draw_air", s_draw_air(), loop=True)
    for i in range(1, 9):
        put("cast_spark_%d" % i, "cast_spark", s_spark(i))
    for i in range(1, 4):
        put("cast_lock_%d" % i, "cast_lock", s_lock(i))
        put("cast_cancel_%d" % i, "cast_cancel", s_cancel(i))
        put("cast_misfire_%d" % i, "cast_misfire", s_misfire(i))
        put("cast_ward_crack_%d" % i, "cast_ward_crack", s_ward_crack(i))
    for i in (1, 2):
        put("cast_perfect_bell_%d" % i, "cast_perfect_bell", s_bell(i))
        put("cast_placeholder_cast_%d" % i, "cast_placeholder_cast", s_ph_cast(i))
        put("cast_placeholder_impact_%d" % i, "cast_placeholder_impact", s_ph_impact(i))
    put("cast_ward_hum_loop", "cast_ward_hum", s_ward_hum(), loop=True)

    # world (CC0 recordings)
    for i, x in enumerate(w_steps(src), 1):
        put("world_step_stone_%02d" % i, "world_step_stone", x)
    for kind, xs in w_robe(src).items():
        for i, x in enumerate(xs, 1):
            put("world_robe_%s_%d" % (kind, i), "world_robe_" + kind, x)
    put("world_torch_loop", "world_torch", w_torch(src), loop=True)
    put("world_fountain_loop", "world_fountain", w_fountain(src), loop=True)
    put("world_night_bed_loop", "world_night_bed", w_night(src), loop=True)
    for i, x in enumerate(w_owl(src), 1):
        put("world_owl_far_%d" % i, "world_owl_far", x)
    for kind, xs in w_column(src).items():
        key = {"crack": "world_column_crack", "groan": "world_column_groan", "crash": "world_column_crash", "rubble": "world_rubble"}[kind]
        for i, x in enumerate(xs, 1):
            put("%s_%d" % (key, i), key, x)
    hits, burn = w_wood(src)
    for i, x in enumerate(hits, 1):
        put("world_wood_hit_%d" % i, "world_wood_hit", x)
    put("world_wood_burn_loop", "world_wood_burn", burn, loop=True)

    # body (Wrecksmith's, ported)
    for i in (1, 2, 3):
        put("body_flesh_hit_%d" % i, "body_flesh_hit", wreck_blow("thud", i))
        put("body_bone_crack_%d" % i, "body_bone_crack", wreck_blow("crunch", i))
        put("body_sever_%d" % i, "body_sever", b_sever(i))
        put("body_cut_%d" % i, "body_cut", wreck_blow("slash", i))
        put("body_stab_%d" % i, "body_stab", wreck_blow("stab", i))
    return made


def report(made):
    """Measured from the files as written (decoded back), not from what was meant."""
    rows = []
    for fname, cat, loop, _ in made:
        x, sr = sf.read(os.path.join(OUT, fname))
        x = x.astype(np.float64)
        row = {"file": fname, "cat": cat, "loop": loop, "dur_s": round(len(x) / SR, 3),
               "lufs": round(lufs_i(x, True) if loop else lufs_m_max(x), 1), "target": TARGET[cat],
               "dbtp": round(true_peak_db(x), 2), "clipped": int((np.abs(x) >= 0.999).sum())}
        if loop:
            row.update(seam_report(x))
        rows.append(row)
    return rows


def fetch(src):
    os.makedirs(src, exist_ok=True)
    for (url, sha), d, paths in [(LAV, "lav", LAV_PATHS), (CONQ, "conquest", None)]:
        p = os.path.join(src, d)
        if not os.path.isdir(p):
            subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", url, p], check=True)
        subprocess.run(["git", "-C", p, "config", "gc.auto", "0"], check=True)
        if paths is None:
            ls = subprocess.run(["git", "-C", p, "ls-tree", "-r", "--name-only", sha, "--", "client/sounds"],
                                capture_output=True, text=True, check=True).stdout.split()
            paths = ["LICENSE", "README.md", "client/js/audio/recorded.js"] + \
                [f for f in ls if os.path.basename(f).split(".")[0] in CONQ_FILES]
        subprocess.run(["git", "-C", p, "checkout", "-q", sha, "--"] + paths, check=True)


# ---------------------------------------------------------------------------------------------
# The reel: every effect in turn, grouped, with short gaps; and its labelled spectrogram
def reel(made, stem):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    groups = [("CASTING (synthesised)", "cast_"), ("COURTYARD (CC0 recordings)", "world_"), ("BODY (Wrecksmith's blows)", "body_")]
    parts, marks, t = [], [], 0.0
    gap, ggap = 0.35, 1.2
    def add(x, label=None):
        nonlocal t
        if label:
            marks.append((t, label))
        parts.append(x)
        t += len(x) / SR
    # the draw: the three layers driven as the game will (the charge rising over 3 s)
    core = sf.read(os.path.join(OUT, "cast_draw_core_loop.wav"))[0]
    shim = sf.read(os.path.join(OUT, "cast_draw_shimmer_loop.wav"))[0]
    air = sf.read(os.path.join(OUT, "cast_draw_air_loop.wav"))[0]
    tun = DRAW_TUNING
    n = int(3.5 * SR)
    ch = np.clip(np.arange(n) / (3.0 * SR), 0, 1)
    pitch = tun["sound.draw_pitch_min"] + (tun["sound.draw_pitch_max"] - tun["sound.draw_pitch_min"]) * ch
    pos = np.cumsum(pitch)  # a varispeed read of the loop, as AudioStreamPlayer.pitch_scale does
    def read(loop, pos):
        i = pos.astype(int) % len(loop)
        fr = pos - np.floor(pos)
        return loop[i] * (1 - fr) + loop[(i + 1) % len(loop)] * fr
    db = lambda a, b: 10 ** ((a + (b - a) * ch) / 20)
    speed = 0.5 + 0.5 * np.sin(2 * np.pi * 0.9 * np.arange(n) / SR) ** 2
    demo = read(core, pos) * db(tun["sound.draw_core_db_min"], tun["sound.draw_core_db_max"]) + \
        read(shim, pos) * db(tun["sound.draw_shimmer_db_min"], tun["sound.draw_shimmer_db_max"]) + \
        read(air, np.cumsum(np.ones(n))) * 10 ** ((tun["sound.draw_air_db_min"] + (tun["sound.draw_air_db_max"] - tun["sound.draw_air_db_min"]) * speed) / 20)
    sp = [sf.read(os.path.join(OUT, "cast_spark_%d.wav" % (k % 8 + 1)))[0] for k in range(40)]
    rng = rng_for("reel")
    for k, s in enumerate(sp):
        at = int((0.1 + k * 0.08 + rng.uniform(0, 0.03)) * SR)
        if at + len(s) < n:
            demo[at:at + len(s)] += s
    demo = fade(demo, 0.05, 0.15)
    for title, pre in groups:
        add(np.zeros(int(ggap * SR)), title)
        if pre == "cast_":
            add(demo, "draw: hum rising with the charge + sparks")
            add(np.zeros(int(gap * SR)))
        for fname, cat, loop, y in made:
            if not fname.startswith(pre) or fname.startswith("cast_draw"):
                continue
            if loop:
                y = np.concatenate([y, y])[: int(min(len(y) * 2, 8.0 * SR))]
                y = fade(y, 0.3, 0.6)
            label = fname.rsplit(".", 1)[0]
            add(y, label)
            add(np.zeros(int(gap * SR)))
    x = np.concatenate(parts)
    wav = stem + ".wav"
    sf.write(wav, x, SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-codec:a", "libmp3lame", "-q:a", "2", stem + ".mp3"], check=True)
    os.remove(wav)
    # spectrogram, in rows of 30 s, each sound labelled where it starts
    row_s = 30.0
    rows = int(np.ceil(len(x) / SR / row_s))
    fig, axs = plt.subplots(rows, 1, figsize=(26, 2.6 * rows), squeeze=False)
    for r in range(rows):
        ax = axs[r, 0]
        a, b = int(r * row_s * SR), int(min(len(x), (r + 1) * row_s * SR))
        seg = x[a:b]
        f, tt, S = signal.spectrogram(seg, SR, nperseg=1024, noverlap=768)
        ax.pcolormesh(tt + r * row_s, f / 1000, 10 * np.log10(S + 1e-14), vmin=-125, vmax=-35, cmap="magma", shading="auto")
        ax.set_xlim(r * row_s, (r + 1) * row_s)
        ax.set_ylim(0, 16)
        ax.set_ylabel("kHz")
        for k, (mt, lab) in enumerate(marks):
            if r * row_s <= mt < (r + 1) * row_s:
                big = lab.isupper()
                ax.axvline(mt, color="cyan" if big else "white", lw=1.5 if big else 0.5, alpha=0.8)
                ax.text(mt + 0.05, 15.5 - (k % 4) * 1.6 if not big else 15.5, lab, color="cyan" if big else "white",
                        fontsize=11 if big else 6.5, va="top", fontweight="bold" if big else "normal")
    axs[-1, 0].set_xlabel("seconds")
    fig.suptitle("Ordan sound effects reel (art/audio/sfx): spectrogram, 0-16 kHz", fontsize=14)
    plt.tight_layout()
    plt.savefig(stem + ".png", dpi=60)
    return marks, len(x) / SR


DRAW_TUNING = {}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fetch")
    ap.add_argument("--src")
    ap.add_argument("--reel")
    ap.add_argument("--levels", help="write the measured table as JSON here")
    a = ap.parse_args()
    if a.fetch:
        fetch(a.fetch)
        return
    tun = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "tuning.json")))
    DRAW_TUNING.update({k: v["value"] for k, v in tun.items() if k.startswith("sound.")})
    made = build(a.src)
    rows = report(made)
    for r in rows:
        print("%-34s %-24s %6.2fs %6.1f (%4d) %6.2f dBTP clip %d %s" % (
            r["file"], r["cat"], r["dur_s"], r["lufs"], r["target"], r["dbtp"], r["clipped"],
            ("seam step-pct %.1f flux-pct %.1f" % (r["seam_step_pct"], r["seam_flux_pct"])) if r["loop"] else ""))
    if a.levels:
        json.dump(rows, open(a.levels, "w"), indent=1)
    if a.reel:
        marks, dur = reel(made, a.reel)
        print("reel", a.reel, "%.1f s" % dur)


if __name__ == "__main__":
    main()
