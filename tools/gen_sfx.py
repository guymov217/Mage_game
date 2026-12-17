#!/usr/bin/env python3
"""Ordan's sound effects (art/audio/sfx/) in the voxel style (docs/style/sound_style.md): CC0 recordings
and our own synthesis are raw material, every file goes through one pipeline (cleanup, transient
shaper, EQ, saturation, the D-minor-pentatonic scale, the voxel chunk layer, a parallel crush layer,
designed truncation, one short court room, level), plus the chunk grain bank the game plays at runtime.

    python3 tools/gen_sfx.py --fetch SRC     # clone the CC0 sources (pinned commits) into SRC
    python3 tools/gen_sfx.py --src SRC       # make every file in art/audio/sfx/ + data/sound_chunks.json,
                                             # print section 6's checks per file (pass/fail, N per burst)
    python3 tools/gen_sfx.py --src SRC --targets T.md --reel STEM --before-after STEM2

Every file is made the same way each run: each sound has its own RNG seeded by its name (never the
game's RNG). Sources, licences and what was done to them: art/CREDITS.md.
No ElevenLabs, no AI, no text-to-speech: synthesis (ours) and CC0 recordings only. No voices here.

Needs: python3, numpy, scipy, soundfile, pyloudnorm, matplotlib (reels only), ffmpeg, git.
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
    "world_column_crack": -22, "world_column_groan": -24, "world_column_crash": -16,  # guide -16: the 2 dB limiter cap decides (shortfall in targets.md)
    "world_rubble": -26,
    "world_wood_hit": -21, "world_wood_burn": -30,
    "body_flesh_hit": -21, "body_bone_crack": -20, "body_sever": -19, "body_cut": -24, "body_stab": -21,
}
GUIDE_TARGET = dict(TARGET, world_column_crash=-16)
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


def limit(x, ceiling_db=CEILING_DBTP, release=0.06, gain_out=False):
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
    return (x * out, out) if gain_out else x * out


MAX_GR_DB = 2.0  # the most a one-shot's peaks may be limited to reach its loudness (round 1)


def level(x, target, loop=False, hp_after_limit=False, log=None):
    """To the target loudness under the -1 dBTP ceiling. A loop is only turned down, never limited.
    A one-shot whose peaks would pass the ceiling gets ONE limiter pass, with its gain reduction
    capped at MAX_GR_DB: it is made as loud as it gets with at most that much limiting, up to the
    target, and any shortfall is logged (round 0 stacked up to 14 rounds of gain-then-limit, which
    lifted the tails of the body hits 10-20 dB against their attacks)."""
    if loop:
        y = x * 10 ** ((target - lufs_i(x, True)) / 20)
        if true_peak_db(y) > CEILING_DBTP:
            y = y * 10 ** ((CEILING_DBTP - 0.2 - true_peak_db(y)) / 20)
        return y
    g0 = target - lufs_m_max(x)
    y = x * 10 ** (g0 / 20)
    gr = 0.0
    if true_peak_db(y) > CEILING_DBTP:
        def trial(g):
            z, gc = limit(x * 10 ** (g / 20), gain_out=True)
            if hp_after_limit:  # the limiter's gain riding a low body puts sidebands under 45 Hz: taken off
                z = hp_zp(z, 50, 8)
            return z, -20 * np.log10(gc.min() + 1e-12), lufs_m_max(z)
        g_tp = CEILING_DBTP - 0.3 - true_peak_db(x)  # the gain that just meets the ceiling unlimited
        lo, hi = g_tp - 0.5, g0
        best = trial(lo) + (lo,)
        for _ in range(14):
            mid = 0.5 * (lo + hi)
            z, r, l = trial(mid)
            if r <= MAX_GR_DB and l <= target + 0.05:
                lo, best = mid, (z, r, l, mid)
            else:
                hi = mid
        y, gr = best[0], best[1]
        if true_peak_db(y) > CEILING_DBTP:  # the HP after the limiter can lift a peak a hair
            y = y * 10 ** ((CEILING_DBTP - 0.05 - true_peak_db(y)) / 20)
    if log is not None:
        log["limit_gr_db"] = round(float(gr), 2)
        log["lufs_short_db"] = round(float(target - lufs_m_max(y)), 2)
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


def _conq(src, stem):
    d = os.path.join(src, CS)
    for f in os.listdir(d):
        if f.startswith(stem + "."):
            return os.path.join(d, f)
    raise FileNotFoundError(stem)



# =============================================================================================
# THE VOXEL STAGE (docs/style/sound_style.md, CLAUDE.md "SOUND EFFECTS FIT A VOXEL GAME")
# Recordings and synthesis are raw material; every file goes through the same pipeline:
# cleanup -> transient shaper -> EQ -> saturation -> (scale) -> chunk layer -> parallel crush layer
# -> truncation and designed fade -> the court room -> level.
# =============================================================================================
from scipy.ndimage import uniform_filter1d

# One key for the whole game. Every note name below is written in D minor pentatonic; ROOT
# transposes all of them at once (e.g. ROOT = "E" moves every tonal layer and grain up 2 semitones).
ROOT = "D"
SCALE = [0, 3, 5, 7, 10]  # minor pentatonic, semitones above the root
A4 = 440.0
_PC = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
TRANSPOSE = _PC[ROOT] - _PC["D"]
_NAMES = ["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"]


def midi(name):
    pc, octv = (name[:2], name[2:]) if name[1:2] == "#" else (name[:1], name[1:])
    return 12 * (int(octv) + 1) + _PC[pc]


def hz(name, cents=0.0):
    """A note name (written in D) to Hz in the game's key."""
    return A4 * 2 ** ((midi(name) + TRANSPOSE - 69) / 12 + cents / 1200)


def _scale_midis():
    root = _PC["D"]
    return [m for m in range(24, 110) if (m - root) % 12 in SCALE]


def step(name, k):
    """The note k scale steps above (k < 0: below) a scale note."""
    ms = _scale_midis()
    i = ms.index(midi(name)) + k
    m = ms[max(0, min(len(ms) - 1, i))]
    return _NAMES[m % 12] + str(m // 12 - 1)


def cents_off_scale(f):
    """Cents from the nearest note of the game's scale (in its key)."""
    m = 69 + 12 * np.log2(f / A4) - TRANSPOSE
    best = min(_scale_midis(), key=lambda s: abs(s - m))
    return (m - best) * 100, _NAMES[best % 12] + str(best // 12 - 1)


# --- the chunk grain (section 3.1) ------------------------------------------------------------
# size by freed voxels: S 1-2, M 3-12, L 13+. notes: each size's set; render: the note its grain files
# are made at. ratios/gains: the modes; dec: T60 of the fundamental (ms) by size; tick: band (Hz) and
# level re the grain's peak; k: chunk count factor; choke: how a new grain ducks the ring before it.
MAT = {
    "stone": dict(k=1.2, ratios=[1, 1.58, 2.31], gains=[-6, 0, -4], dec=dict(l=40, m=25, s=14), tick=(1000, 4000), tick_db=-4,
                  choke="fast", sat=True,
                  notes=dict(l=["D3", "F3", "G3", "A3"], m=["C4", "D4", "F4", "G4"], s=["A4", "C5", "D5", "F5"]),
                  render=dict(l="F3", m="D4", s="C5")),
    "marble": dict(k=1.4, ratios=[1, 2.76, 5.40], gains=[0, -4, -9], dec=dict(l=70, m=45, s=25), tick=(2000, 6000), tick_db=-3,
                   choke="always", sat=True,
                   notes=dict(l=["A3", "C4", "D4"], m=["F4", "G4", "A4", "C5"], s=["D5", "F5", "G5", "A5"]),
                   render=dict(l="C4", m="G4", s="F5")),
    "wood": dict(k=0.9, ratios=[1, 2.0, 3.1], gains=[0, -8, -14], dec=dict(l=35, m=18, s=9), tick=(600, 2500), tick_db=-6,
                 choke="fast", sat=True,
                 notes=dict(l=["D3", "F3", "G3"], m=["A3", "C4", "D4"], s=["F4", "G4", "A4", "C5"]),
                 render=dict(l="F3", m="C4", s="G4")),
    "ice": dict(k=1.6, ratios=[1, 2.76, 5.40], gains=[0, -3, -6], dec=dict(l=120, m=70, s=40), tick=(4000, 10000), tick_db=-2,
                choke="always", sat=False,
                notes=dict(l=["A5", "C6", "D6"], m=["D6", "F6", "G6", "A6"], s=["G6", "A6", "C7", "D7"]),
                render=dict(l="C6", m="F6", s="A6")),
    "bone": dict(k=1.0, ratios=[1, 2.4], gains=[0, -6], dec=dict(l=14, m=9, s=6), tick=(1500, 5000), tick_db=0,
                 choke="fast", sat=True,
                 notes=dict(l=["A3", "C4", "D4"], m=["F4", "G4", "A4"], s=["C5", "D5", "F5"]),
                 render=dict(l="C4", m="G4", s="D5")),
    "flesh": dict(k=0.6, ratios=[1, 1.5], gains=[0, -10], dec=dict(l=26, m=22, s=15), tick=None, tick_db=None,  # round 2: back to the guide (round 1's 52/38/26 made 220 ms bass tones)
                  choke="never", sat=True, lp=1500,
                  notes=dict(l=["D2", "F2", "G2"], m=["A2", "C3", "D3"], s=["F3", "G3", "A3"]),
                  render=dict(l="F2", m="C3", s="G3")),
    "ward": dict(k=1.5, ratios=[1, 2, 3], gains=[0, -6, -10], dec=dict(l=150, m=90, s=50), tick=(3000, 8000), tick_db=-6,
                 choke="always", sat=False,
                 notes=dict(l=["D4", "F4", "A4"], m=["D5", "F5", "A5"], s=["D6", "F6", "A6"]),
                 render=dict(l="F4", m="F5", s="F6")),
}
GRAIN_PEAK_DB = dict(l=-2.0, m=-6.0, s=-10.0)  # size is also level
FLESH_SLAP_DB = dict(l=6.0, m=3.0, s=3.0)
FLESH_KNOCK = 1.3
GRAIN_HP_FAC = {("stone", "l"): (0.65, 4), ("wood", "l"): (0.65, 4), ("wood", "s"): (0.4, 4)}  # the grains' high-pass (x the note, poles); default (0.5, 4)
FLESH_SLAP_DK = dict(l=(0.015, 0.025), m=(0.006, 0.010), s=(0.006, 0.010))  # the slap's decay time constant (s)  # the flesh's slap re its tone's peak (round 2: the slap is the flesh)


def reson(x, f, t60_ms):
    """A two-pole mode in cosine phase (it starts at its peak: a knock, not a swell) whose RINGING is on
    f: the pole angle is the note, so the decay the ear follows oscillates at f (a short, wide mode's
    magnitude peak leans below its pole; placing that peak on the note instead, as round 0 did, put the
    ringing 2-5 semitones low on wood, bone and flesh). Unity gain at f, ringing down 60 dB in t60_ms."""
    r = np.exp(-6.9 / (t60_ms / 1000 * SR))
    w = 2 * np.pi * f / SR
    b = [1.0, -r * np.cos(w)]
    a = [1.0, -2 * r * np.cos(w), r * r]
    z = np.exp(-1j * w)
    g = abs((b[0] + b[1] * z) / (a[0] + a[1] * z + a[2] * z * z))
    return signal.lfilter(b, a, x) / g


def peak_freq_file(x, f, span_cents=150):
    """The pitch a grain is heard at: the magnitude peak nearest f (within span_cents) of the file
    placed at the START of a 65536-sample Hann frame, parabolic-interpolated. That placement weights
    the ringing over the first milliseconds (the window rises as the grain decays), i.e. the note the
    decay holds, which is what the ear follows (the critic's method, round 1). None if only a shoulder."""
    n = 65536
    seg = np.zeros(n)
    m = min(len(x), n)
    seg[:m] = x[:m]
    S = np.abs(np.fft.rfft(seg * np.hanning(n))) + 1e-20
    fr = np.fft.rfftfreq(n, 1 / SR)
    lo, hi = f * 2 ** (-span_cents / 1200), f * 2 ** (span_cents / 1200)
    idx = np.nonzero((fr >= lo) & (fr <= hi))[0]
    k = idx[np.argmax(S[idx])]
    if k in (idx[0], idx[-1]):
        return None
    la, lb, lc = np.log(S[k - 1]), np.log(S[k]), np.log(S[k + 1])
    return (k + 0.5 * (la - lc) / (la - 2 * lb + lc)) * SR / n


def peak_freq_body(x, f, span_cents=150):
    """The body-weighted pitch (the critic's round-2 method): a Hann window over the grain from the end of
    its 3 ms excitation to its last non-zero sample, zero-padded to 65536, the magnitude peak nearest f
    (within span_cents), parabolic. A wide mode next to the fundamental (stone's 1.58 at 0 dB over a -6 dB
    fundamental) leans this reading sharp, where the tail-weighted one reads the pole itself."""
    nz = np.nonzero(np.abs(x) > 0)[0]
    a = int(0.003 * SR)
    if not len(nz) or nz[-1] <= a + 64:
        return None
    seg = x[a:nz[-1] + 1]
    n = 65536
    s = np.zeros(n)
    s[:min(len(seg), n)] = (seg * np.hanning(len(seg)))[:n]
    S = np.abs(np.fft.rfft(s)) + 1e-20
    fr = np.fft.rfftfreq(n, 1 / SR)
    idx = np.nonzero((fr >= f * 2 ** (-span_cents / 1200)) & (fr <= f * 2 ** (span_cents / 1200)))[0]
    k = idx[np.argmax(S[idx])]
    if k in (idx[0], idx[-1]):
        return None
    la, lb, lc = np.log(S[k - 1]), np.log(S[k]), np.log(S[k + 1])
    return (k + 0.5 * (la - lc) / (la - 2 * lb + lc)) * SR / n


def grain_cents(x, f):
    """(tail-weighted, body-weighted, the mean of the two) cents re f; the grains are tuned on the mean
    (round 2: tuning on the tail alone left stone, bone S and wood S 20-70 c sharp by the body)."""
    pt, pb = peak_freq_file(x, f, 150), peak_freq_body(x, f, 150)
    ct = None if pt is None else 1200 * np.log2(pt / f)
    cb = None if pb is None else 1200 * np.log2(pb / f)
    if ct is None:
        return None, cb, None
    return ct, cb, ct if cb is None else 0.5 * (ct + cb)


def dominant_freq(x):
    """The file's strongest spectral peak above 60 Hz, same frame as peak_freq_file."""
    n = 65536
    seg = np.zeros(n)
    seg[:min(len(x), n)] = x[:n]
    S = np.abs(np.fft.rfft(seg * np.hanning(n)))
    fr = np.fft.rfftfreq(n, 1 / SR)
    return float(fr[np.argmax(S * (fr > 60))])


def peak_freq_near(x, f, span_cents=70):
    """The magnitude peak nearest f (within span_cents) of a short stem centred in a 16384-sample
    Hann window, parabolic-interpolated on the log magnitude (section 7's pitch method)."""
    n = 16384
    seg = np.zeros(n)
    m = min(len(x), n)
    a = (n - m) // 2
    seg[a:a + m] = x[:m]
    S = np.abs(np.fft.rfft(seg * np.hanning(n))) + 1e-12
    fr = np.fft.rfftfreq(n, 1 / SR)
    lo, hi = f * 2 ** (-span_cents / 1200), f * 2 ** (span_cents / 1200)
    idx = np.nonzero((fr >= lo) & (fr <= hi))[0]
    if len(idx) < 3:
        return None
    k = idx[np.argmax(S[idx])]
    if k in (idx[0], idx[-1]):
        return None  # a shoulder, not a peak
    la, lb, lc = np.log(S[k - 1]), np.log(S[k]), np.log(S[k + 1])
    p = 0.5 * (la - lc) / (la - 2 * lb + lc)
    return (k + p) * SR / n


def _take(rng_state, n_modes):
    """What makes one take of a grain differ from another beyond its noise (section 2.11, takes by
    excitation): the upper modes' ratios +-1.5 %, the decay +-15 %, the tick band moved up to +-1/3
    octave, the excitation 1.5-3 ms long. Drawn from the take's own seed (its own stream, so the
    excitation's noise is unchanged by it)."""
    rng = np.random.default_rng((rng_state * 2654435761 + 97) % (2 ** 32))
    return dict(ratio=np.concatenate([[1.0], 1 + rng.uniform(-0.015, 0.015, max(0, n_modes - 1))]),
                dec=float(rng.uniform(0.85, 1.15)), tick=float(2 ** rng.uniform(-1 / 3, 1 / 3)),
                exc_ms=float(rng.uniform(1.5, 3.0)))


def _excite(L, rng_state, exc_ms=2.0):
    rng = np.random.default_rng(rng_state)
    b = max(8, int(exc_ms / 1000 * SR))
    e = np.zeros(L)
    nz = rng.standard_normal(b) * np.hanning(b)
    e[:b] = nz / np.sqrt((nz ** 2).sum())  # noise and impulse 1 : 1 in energy
    e[0] += 1.0
    return e, rng


def _grain_len(mat, size, dec_scale):
    dec = MAT[mat]["dec"][size] * dec_scale
    return max(min(int(SR * 4 * dec / 1000) + int(0.010 * SR), int(0.594 * SR)), int(0.05 * SR))


def _grain_hp(y, f0, mat=None, size=None):
    """Cleanup: nothing below 45 Hz may stay. A 4-pole high-pass at 0.5 x the fundamental (0.65 x stone/wood L) (its own
    ring sits under the note and dies with it); flesh 4 poles at the note. It moves with pitch_scale,
    as the note does."""
    if mat == "flesh":  # round 2: 4 poles at the note (the flesh is a padded slap, not a bass note; at 0.8 x
        return hp(y, max(45.0, 1.0 * f0), 4)  # the L grains kept -36..-42 dB under 45 Hz by a 16384 Welch)
    # round 2: 4 poles at 0.5 x, 0.65 x for stone L and wood L (2 poles at 0.5 x left stone L, wood and bone at -28..-36 dB under 45 Hz by
    # the critic's Welch: short decays are wide, and a gentle HP kept their low skirt)
    fac, order = GRAIN_HP_FAC.get((mat, size), (0.5, 4))
    return hp(y, max(45.0, fac * f0), order)


def _grain_stem(mat, size, f0, rng_state, dec_scale):
    """The fundamental mode alone, through the same excitation and filters (the grain's pitch stem)."""
    M = MAT[mat]
    tk = _take(rng_state, len(M["ratios"]))
    dec_scale = dec_scale * tk["dec"]
    e, _ = _excite(_grain_len(mat, size, dec_scale), rng_state, tk["exc_ms"])
    y = reson(e, f0, M["dec"][size] * dec_scale)
    if M.get("lp"):
        y = filt(y, "low", M["lp"], 2)
    return _grain_hp(y, f0, mat, size)


def _grain_raw(mat, size, f0, rng_state, dec_scale, tick_db, tick_band, sat, f_modes=None):
    M = MAT[mat]
    tk = _take(rng_state, len(M["ratios"]))
    dec_scale = dec_scale * tk["dec"]
    dec = M["dec"][size] * dec_scale
    L = _grain_len(mat, size, dec_scale)
    e, rng = _excite(L, rng_state, tk["exc_ms"])
    y = np.zeros(L)
    fm = f_modes or f0
    for i, (r, g) in enumerate(zip(M["ratios"], M["gains"])):
        f = f0 if i == 0 else fm * r * tk["ratio"][i]
        if f >= 16000:
            continue
        y += reson(e, f, dec / (1 + 0.5 * i)) * 10 ** (g / 20)
    if M.get("lp"):
        y = filt(y, "low", M["lp"], 2)
        # round 2: the flesh's identity is a padded slap, not its pitch: noise band-passed 300-900 Hz,
        # decaying over 3-6 ms by take (L 5-9), with a 0.3 ms click (1-4 kHz, -8 dB re the slap) on its
        # front so the attack is under 1 ms; the slap sits at 0 dB re the tone on M/S and -3 dB on L
        # (the takes also differ by it: a damped tone alone correlates 0.97 from take to take)
        trng = np.random.default_rng((rng_state * 2246822519 + 13) % (2 ** 32))
        dk = trng.uniform(*FLESH_SLAP_DK[size])
        nc = int(0.04 * SR)
        tt = np.arange(nc) / SR
        ck = bp(np.concatenate([trng.standard_normal(nc + 256)]), 300, 900, 2)[256:] * np.exp(-tt / dk) * np.minimum(1, tt / 0.0003)
        ck /= np.abs(ck).max() + 1e-12
        nk = max(4, int(0.0003 * SR))
        clk = np.zeros(nc)
        clk[:nk] = bp(trng.standard_normal(nk + 128), 1000, 4000, 2)[128:] * np.hanning(nk)
        ck += clk / (np.abs(clk).max() + 1e-12) * 10 ** (-8 / 20)
        # and one cycle of a 700-900 Hz knock on its first sample (no DC: a whole cycle), so the
        # envelope peaks inside the first millisecond (a noise slap's envelope wanders for 2 ms)
        fk = trng.uniform(*dict(l=(700, 900), m=(800, 1000), s=(1000, 1300))[size])
        nkk = int(SR / fk)
        ck[:nkk] += np.sin(2 * np.pi * fk * np.arange(nkk) / SR) * FLESH_KNOCK

        sl_db = FLESH_SLAP_DB[size]
        y[:nc] += ck[: len(y)] / (np.abs(ck).max() + 1e-12) * np.abs(y).max() * 10 ** ((sl_db + trng.uniform(-1, 0)) / 20)
    y /= np.abs(y).max() + 1e-12
    tb = tick_band if tick_band is not None else M["tick"]
    td = M["tick_db"] if tick_db is None else tick_db
    if tb is not None and len(tb) == 3:  # (lo, hi, "fixed"): the band as given, not moved by take (round 2)
        tb = (tb[0], tb[1])
    elif tb is not None:
        tb = (tb[0] * tk["tick"], min(tb[1] * tk["tick"], 0.45 * SR))
        nt = int(0.0015 * SR)
        tkn = np.concatenate([rng.standard_normal(nt) * np.hanning(nt), np.zeros(64)])
        tkn = filt(tkn, "band", tb)
        y[:len(tkn)] += tkn / (np.abs(tkn).max() + 1e-12) * 10 ** (td / 20)
    if sat:
        y = np.tanh(1.6 * y) / np.tanh(1.6)
    y = _grain_hp(y, fm, mat, size)
    nf = int(0.010 * SR)
    y[-nf:] *= np.cos(np.linspace(0, np.pi / 2, nf)) ** 2
    # the end: once the ring is 66 dB down it is faded out over 3 ms to digital zero (what is left
    # there is only the filters' residue and, in the 16-bit file, rounding noise: no part of the note)
    e = np.abs(y)
    k = np.nonzero(e >= e.max() * 10 ** (-66 / 20))[0][-1]
    n3 = int(0.003 * SR)
    if k + n3 < len(y):
        y[k:k + n3] *= np.cos(np.linspace(0, np.pi / 2, n3)) ** 2
        y[k + n3:] = 0.0
    return y


GRAIN_TUNING = {}


def _tune(mat, size, target, state, dec_scale, tick_db, tick_band):
    """Bring the grain's heard pitch (peak_freq_file: its ringing) onto the note by moving the
    fundamental's pole; the other modes stay at their ratios to the note."""
    M = MAT[mat]
    best = None
    ff = target
    for k in range(16):
        y = _grain_raw(mat, size, ff, state, dec_scale, tick_db, tick_band, M["sat"], f_modes=target)
        y = np.round(y / (np.abs(y).max() + 1e-12) * 10 ** (GRAIN_PEAK_DB[size] / 20) * 32767) / 32767  # as the 16-bit file
        _, _, cc = grain_cents(y, target)
        if cc is None:
            ff *= 2 ** (np.sin(k * 2.1) * 15 / 1200)  # nudge and look again
            continue
        if best is None or abs(cc) < abs(best[1]):
            best = (ff, cc)
        if abs(cc) < 0.5:
            break
        ff *= 2 ** (-0.9 * cc / 1200)
    if best is None:
        return target, None, "file"
    return best[0], best[1], "file"


def grain(mat, size, note, rng, cents=0.0, dec_scale=1.0, tick_db=None, tick_band=None, tune=True):
    """One freed piece (section 3.1): a 2 ms noise burst plus an impulse into the material's tuned
    modes, a 1.5 ms tick, tanh (not on ice or the Ward), a cos^2 fade; peak by size. Tuned like a bar:
    the pitch the file rings at (peak_freq_file) is brought onto the note by the fundamental's pole;
    the other modes sit at their ratios to the note (+-1.5 % by take). A take whose strongest peak
    sits below its note (a low ring that would be heard as the pitch) is drawn again."""
    M = MAT[mat]
    target = hz(note, cents) if isinstance(note, str) else float(note)
    state = int(rng.integers(0, 2 ** 31))
    f = target
    c = None
    how = None
    if tune and mat != "flesh":  # round 2: flesh is a no-tick LP slap with no pitch to hold (exempt from +-10 c)
        # an excitation that leaves the ring off the note, or something louder under it, is drawn
        # again (a take is only a seed)
        best = None
        for attempt in range(6):
            f, c, how = _tune(mat, size, target, state, dec_scale, tick_db, tick_band)
            if c is not None:
                y = _grain_raw(mat, size, f, state, dec_scale, tick_db, tick_band, M["sat"], f_modes=target)
                ok_dom = dominant_freq(y) >= target * 2 ** (-25 / 1200)
                score = abs(c) + (0 if ok_dom else 1000)
                if best is None or score < best[0]:
                    best = (score, state, f, c)
                if abs(c) <= 3 and ok_dom:
                    break
            state = int(rng.integers(0, 2 ** 31))
        if best is not None:
            _, state, f, c = best
        GRAIN_TUNING[(mat, size, str(note), state)] = (how, c)
    y = _grain_raw(mat, size, f, state, dec_scale, tick_db, tick_band, M["sat"], f_modes=target)
    g = y * 10 ** (GRAIN_PEAK_DB[size] / 20) / (np.abs(y).max() + 1e-12)
    grain.last = (state, f, c, how if tune else None)
    return g


def chunk_count(mat, F):
    return int(np.clip(round(MAT[mat]["k"] * F ** 0.6), 1, 24))


def chunk_window_ms(F):
    return min(350.0, 30 + 25 * np.log2(1 + F))


def chunk_burst(mat, F, rng, shift=0, level_db=0.0, tick_db=None, dec_scale=1.0, sizes=None, size_mix=(0.15, 0.35, 0.5),
                cents=0.0, choke=None, first_size="l", window=(0.0, 1.0), last_ring=1.0, n=None, min_ioi=9.0, drop_db=1.5, after0_db=0.0,
                tick0_db=None, choke_db=6.0, tick_band=None):
    """The chunk layer (section 3.3): N = clamp(round(k F^0.6), 1, 24) grains over T ms, crunch then
    trickle (onset i at T (i/N)^1.6, +-20% of the local gap, never closer than 9 ms), grain 0 the
    largest on the impact sample, L only in the first 40%, -1.5 dB per grain after the third, a new
    grain choking the ring before it by 6 dB over 5 ms (ringing materials). Notes from the material's
    sets, all moved `shift` scale steps (takes differ by steps). Returns (signal, onsets_s, N)."""
    M = MAT[mat]
    N = n or chunk_count(mat, F)  # n: a baked burst holds no more grains than the runtime's 12 voices per event
    T = chunk_window_ms(F)
    ts = [T * (i / N) ** 1.6 for i in range(N)]
    ts = [0.0] + [ts[i] + rng.uniform(-0.2, 0.2) * (ts[i] - ts[i - 1]) for i in range(1, N)]
    ts = sorted(ts)
    for i in range(1, N):
        ts[i] = max(ts[i], ts[i - 1] + min_ioi)
    ch = choke or M["choke"]
    out = np.zeros(int(SR * (ts[-1] / 1000 + 0.65)))
    used = []
    for i, t in enumerate(ts):
        if sizes is not None:
            sz = sizes[i % len(sizes)]
        elif i == 0:
            sz = first_size
        else:
            u = rng.random()
            sz = "l" if u < size_mix[0] else ("m" if u < size_mix[0] + size_mix[1] else "s")
            if sz == "l" and t > 0.4 * T:
                sz = "m"
        note = M["notes"][sz][int(rng.integers(0, len(M["notes"][sz])))]
        if shift:
            note = step(note, shift)
        ds = dec_scale * (last_ring if i == N - 1 else 1.0)  # last_ring: the final piece rings out
        drop = drop_db * max(0, (i if not (last_ring > 1 and i == N - 1) else 3) - 2) + (after0_db if i else 0.0)
        td = tick0_db if (i == 0 and tick0_db is not None) else tick_db
        g = grain(mat, sz, note, rng, cents=cents, dec_scale=ds, tick_db=td, tick_band=tick_band) * 10 ** (-drop / 20)
        a = int(round(t / 1000 * SR))
        if i and (ch == "always" or (ch == "fast" and t - ts[i - 1] < 15.0)):
            r = int(0.005 * SR)
            dk = 10 ** (-choke_db / 20)
            out[a:a + r] *= np.linspace(1.0, dk, r)[: len(out[a:a + r])]
            out[a + r:] *= dk
        out[a:a + len(g)] += g[: len(out) - a]
        used.append((round(t, 1), sz, note))
    nz = np.nonzero(np.abs(out) > 1e-5)[0]
    out = out[: nz[-1] + 1] * 10 ** (level_db / 20)
    return out, [t / 1000 for t, _, _ in used], N, used


# --- pipeline stages (section 2) ---------------------------------------------------------------
def env2ms(x):
    """|analytic signal| smoothed over 2 ms. Zero-padded both sides first: the FFT's Hilbert transform
    wraps round, and an unpadded loud start would leak into the end of the envelope."""
    if len(x) < SR * 40:
        p = min(len(x), int(0.5 * SR)) + 1024
        e = np.abs(signal.hilbert(np.concatenate([np.zeros(p), x, np.zeros(p)])))[p:p + len(x)]
    else:
        e = np.abs(x)
    return uniform_filter1d(e, max(1, int(0.002 * SR)))


def detect_onsets(x, rise_db=3.0, min_gap_s=0.006, floor_db=36.0, win=192):
    """Section 7's onset detector, as run here: RMS every 64 samples (1.45 ms), each over the last
    `win` samples (4.4 ms; a 64-sample RMS ripples with every cycle of a tone under 1.4 kHz and counts a
    ringing note as a dozen onsets), with 20 ms of silence before the file (an onset on sample 0 counts);
    peaks of the frame-to-frame rise of at least rise_db, at least min_gap_s apart, in frames within
    floor_db of the loudest. Returns seconds."""
    h = 64
    pre = int(0.02 * SR)
    xx = np.concatenate([np.zeros(pre), x])
    c = np.concatenate([np.zeros(win), np.cumsum(xx ** 2)])
    e = np.sqrt(np.maximum(c[win:] - c[:-win], 0) / win)  # RMS of the `win` samples ending at each sample
    r = 20 * np.log10(e[::h] + 1e-12)
    if len(r) < 3:
        return []
    d = np.diff(r)
    dist = int(np.ceil(min_gap_s / (h / SR)))
    pk, _ = signal.find_peaks(d, height=rise_db, distance=max(1, dist))
    keep = [p for p in pk if r[p + 1] >= r.max() - floor_db]
    return [max(0.0, ((p + 1) * h - pre) / SR) for p in keep]


def shaper(x, atk_db=6.0, sus_db=-6.0, sus_from=0.04, onsets=None, atk_len=0.003):
    """Transient shaper: +atk_db over the first atk_len of each onset, sus_db from sus_from after it
    (a 20 ms ramp), the gain smoothed over 0.5 ms (no steps)."""
    if onsets is None:
        onsets = detect_onsets(x)
    n = len(x)
    on = sorted(set(max(0, int((o - 0.001) * SR)) for o in onsets))
    if not on or on[0] > 0:
        on = [0] + on if not on else on
    on = on + [n]
    g = np.zeros(n)
    for a, b in zip(on[:-1], on[1:]):
        s = np.arange(b - a) / SR
        g[a:b] = np.where(s < atk_len + 0.001, atk_db, 0.0) + sus_db * np.clip((s - sus_from) / 0.02, 0, 1)
    g = uniform_filter1d(g, max(1, int(0.0005 * SR)))
    return x * 10 ** (g / 20)


def _biquad(kind, f0, gain_db=0.0, q=0.707):
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / SR
    cw, sw = np.cos(w), np.sin(w)
    if kind == "peak":
        al = sw / (2 * q)
        b = [1 + al * A, -2 * cw, 1 - al * A]
        a = [1 + al / A, -2 * cw, 1 - al / A]
    else:
        al = sw / 2 * np.sqrt(2.0)
        sA = 2 * np.sqrt(A) * al
        if kind == "high":
            b = [A * ((A + 1) + (A - 1) * cw + sA), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - sA)]
            a = [(A + 1) - (A - 1) * cw + sA, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - sA]
        else:
            b = [A * ((A + 1) - (A - 1) * cw + sA), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - sA)]
            a = [(A + 1) + (A - 1) * cw + sA, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - sA]
    return np.array(b) / a[0], np.array(a) / a[0]


def peq(x, f0, gain_db, q=1.0):
    b, a = _biquad("peak", f0, gain_db, q)
    return signal.lfilter(b, a, x)


def band_db(x, lo, hi, gain_db):
    """A bell over lo-hi (centre their geometric mean, Q from the width)."""
    fc = np.sqrt(lo * hi)
    return peq(x, fc, gain_db, fc / (hi - lo))


def shelf(x, f0, gain_db, kind="high"):
    b, a = _biquad(kind, f0, gain_db)
    return signal.lfilter(b, a, x)


def hp(x, f, order=4):
    return signal.sosfilt(signal.butter(order, f, "high", fs=SR, output="sos"), x)


def hp_zp(x, f, order=8):
    """A zero-phase high-pass (forward-backward, order/2 poles each way, padded): it takes what is under f
    without turning the phase of what is over it, so a peak the limiter set stays where it was (a causal
    8-pole after the limiter lifted bone_crack_3's true peak 3.5 dB, which then came off its loudness)."""
    p = int(0.1 * SR)
    y = signal.sosfiltfilt(signal.butter(order // 2, f, "high", fs=SR, output="sos"), np.concatenate([np.zeros(p), x, np.zeros(p)]))
    return y[p:p + len(x)]


def lp(x, f, order=2):
    return signal.sosfilt(signal.butter(order, f, "low", fs=SR, output="sos"), x)


def bp(x, lo, hi, order=2):
    return signal.sosfilt(signal.butter(order, [lo, hi], "bandpass", fs=SR, output="sos"), x)


def saturate(x, drive_db=4.0, bias=0.0):
    """Soft tanh on the main layer: drive into tanh, gain back to unity (small signals unchanged),
    a little bias for even harmonics, the DC it makes taken off."""
    pk = np.abs(x).max() + 1e-12
    d = 10 ** (drive_db / 20)
    y = (np.tanh(d * x / pk + bias) - np.tanh(bias)) / (d * (1 - np.tanh(bias) ** 2)) * pk
    return y - lp1(y, 15)


def crush_layer(x, sr_c, bits, level_db, first_s=None, loop=False, log=None, lp_hz=9000):
    """The parallel crush layer (section 2.7), never on the main layer: a copy at 0.9 peak, held at
    sr_c with no anti-alias filter, quantised to `bits` with no dither, HP 150 / LP 9k, gated by the
    main layer's envelope (open within 24 dB of its peak, 10 ms fades), mixed level_db under it.
    A loop is processed as if it had always been playing (three copies, the middle one kept)."""
    n = len(x)
    src = np.concatenate([x, x, x]) if loop else x
    pk = np.abs(src).max() + 1e-12
    c = src / pk * 0.9
    k = np.floor(np.arange(len(c)) * sr_c / SR)
    idx = np.minimum(np.round(k * SR / sr_c).astype(int), len(c) - 1)
    c = c[idx]
    q = 2 ** (bits - 1)
    c = np.round(c * q) / q
    c = lp(hp(c, 150, 2), lp_hz, 2 if lp_hz >= 9000 else 4)
    env = np.abs(src)
    rel = np.exp(-1 / (0.010 * SR))
    fol = np.maximum(signal.lfilter([1 - rel], [1, -rel], env), env)
    fol = uniform_filter1d(fol, int(0.003 * SR))
    gate = (fol >= pk * 10 ** (-24 / 20)).astype(float)
    if first_s is not None and not loop:
        gate[int(first_s * SR):] = 0
    gate = uniform_filter1d(gate, int(0.010 * SR))
    y = c * gate * (pk / 0.9) * 10 ** (level_db / 20)
    if loop:
        y = y[n:2 * n]
    out = x + y
    if log is not None:
        log["crush_lu"] = (lufs_i(out, True) - lufs_i(x, True)) if loop else (lufs_m_max(out) - lufs_m_max(x))
        log["crush_hi_db"] = band_share(y, 8000, 22050, ref=out)
    return out


def band_share(x, lo, hi, ref=None):
    f, _, S = signal.spectrogram(x, SR, nperseg=1024, noverlap=768, window="hann")
    P = S.sum(axis=1)
    if ref is not None:
        _, _, Sr = signal.spectrogram(ref, SR, nperseg=1024, noverlap=768, window="hann")
        tot = Sr.sum()
    else:
        tot = P.sum()
    m = (f >= lo) & (f < hi)
    return 10 * np.log10(P[m].sum() / (tot + 1e-20) + 1e-20)


def cutoff(x, cut_db=-24.0, fade_s=0.06, cap_s=None):
    """Truncation (section 2.8): from where the dry envelope last stands at cut_db re its peak, a
    raised-cosine fade of fade_s to digital zero; a hard cap with the same fade."""
    env = env2ms(x)
    pk = env.max() + 1e-12
    above = np.nonzero(env >= pk * 10 ** (cut_db / 20))[0]
    a = above[-1] if len(above) else len(x)
    nf = int(fade_s * SR)
    if cap_s is not None:
        a = min(a, int(cap_s * SR) - nf)
    a = max(a, 1)
    y = x[: a + nf].copy()
    m = len(y) - a
    y[a:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, m))
    return y


COURT_PRE_S = 0.0015  # round 1: section 2.9 says 10 ms; with the first reflection 7 ms after it, every 4 ms knock
COURT_ER_MS = [3.5, 6, 9, 13, 18]  # came back 17 ms later after a dark gap (a slapback flam, onsets in pairs). Now the
# room starts inside the knock and fuses with it (a clarification for the director: docs/style/sound_style.md 2.9)


def court_ir(rt60=0.45):
    """The court room (section 2.9), our own: a 1.5 ms pre-delay, early reflections at 3.5/6/9/13/18 ms
    (-8..-16 dB, LP 5 kHz), a diffuse tail of RT60 rt60 fading in from the first reflection, LP 4.5 kHz
    and HP 220 Hz on the return."""
    rng = rng_for("court:%.2f" % rt60)
    pre = COURT_PRE_S
    n = int((pre + 0.04 + rt60) * SR)
    t = np.arange(n) / SR
    er = np.zeros(n)
    for k, (ms, db) in enumerate(zip(COURT_ER_MS, [-8, -10, -12, -14, -16])):
        er[int((pre + ms / 1000) * SR)] += 10 ** (db / 20) * (1 if k % 2 == 0 else -1)
    er = lp(er, 5000, 2)
    u = t - pre - 0.0035
    z = hp(lp(rng.standard_normal(n), 4500, 2), 220, 2)
    z = z / (np.abs(signal.hilbert(z)) + 0.2 * np.abs(z).mean())  # an even decay: no grains in the tail that read as hits
    tail = z * np.exp(-6.9 * np.maximum(u, 0) / rt60) * np.clip(u / 0.012, 0, 1)
    tail = lp(tail, 6000, 2)
    tail *= np.sqrt(2.0 * (er ** 2).sum() / ((tail ** 2).sum() + 1e-12))
    ir = hp(lp(er + tail, 4500, 2), 220, 2)
    return ir / np.sqrt((ir ** 2).sum())


def court(x, wet_db=-15.0, rt60=0.45):
    """The only reverb: the court, wet_db re the dry, its tail cut 600 ms after the dry ends (100 ms fade)."""
    ir = court_ir(rt60)
    n = len(x) + int(0.6 * SR)
    wet = signal.fftconvolve(np.concatenate([x, np.zeros(n - len(x))]), ir)[:n] * 10 ** (wet_db / 20)
    y = np.concatenate([x, np.zeros(n - len(x))]) + wet
    nf = int(0.1 * SR)
    y[-nf:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, nf))
    env = env2ms(y)
    keep = np.nonzero(env > env.max() * 10 ** (-80 / 20))[0]
    return y[: keep[-1] + 1] if len(keep) else y


# per-category processing (sections 5.x): HP, mud bell, bite band, high shelf, LP, saturation, crush
# (sr, bits, level dB, gated to the first s or None), cut level and fade, room wet and RT60
PROFILE = {
    "stone": dict(hp=45, mud=(250, -4, 1.0), bite=(1200, 2500, 3), shelf=(9000, -5), sat=(4, 0.05),
                  crush=(11025, 8, -18, 0.15), cut=(-24, 0.06), wet=-21, rt=0.4),
    "marble": dict(hp=45, mud=(250, -4, 1.0), bite=(2000, 4000, 3), shelf=(9000, -5), sat=(4, 0.05),
                   crush=(11025, 8, -18, 0.15), cut=(-24, 0.06), wet=-21, rt=0.4),
    "wood": dict(hp=60, mud=(300, -3, 1.0), bite=(700, 1500, 3), shelf=(8000, -5), sat=(4, 0.0),
                 crush=(11025, 8, -20, 0.10), cut=(-24, 0.05), wet=-21, rt=0.4),
    "ice": dict(hp=200, bite=(3000, 5000, 2), shelf=(10000, -4), crush=(22050, 10, -20, None), cut=(-30, 0.08), wet=-15, rt=0.45),
    "water": dict(hp=80, shelf=(7000, -6), crush=(16000, 10, -22, None), cut=(-24, 0.06), wet=-15, rt=0.45),
    "fire": dict(hp=50, mud=(250, -3, 1.0), shelf=(7000, -6), sat=(5, 0.0), crush=(11025, 8, -18, None), cut=(-24, 0.08), wet=-15, rt=0.45),
    "air": dict(hp=150, shelf=(8000, -6), crush=(16000, 9, -22, None), cut=(-24, 0.06), wet=-18, rt=0.45),
    "cast": dict(hp=120, bite=(2000, 3000, 2), shelf=(8000, -4), crush=(22050, 10, -20, None), cut=(-24, 0.06), wet=-18, rt=0.45),
    "ui": dict(hp=120, bite=(2000, 3000, 2), shelf=(8000, -4), crush=(22050, 10, -18, None), cut=(-24, 0.06), wet=-18, rt=0.45),
    "body": dict(hp=50, mud=(200, -5, 1.2), bite=(800, 2000, 3), shelf=(9000, -4), sat=(4, 0.05),
                 crush=(8000, 8, -20, 0.10), cut=(-24, 0.05), wet=-21, rt=0.4),
    "step": dict(hp=80, mud=(212, -5, 1.4), bite=(1500, 3000, 3), shelf=(9000, -3), sat=(3, 0.03),
                 crush=(11025, 8, -22, None), cut=(-24, 0.04), wet=-21, rt=0.4),
    "cloth": dict(hp=250, lpf=7000, cut=(-24, 0.06), wet=-18, rt=0.45),
}


def finish(x, prof, cap_s=None, log=None, crush=True, room=True, post_sat=None, post_room=None, **over):
    """EQ, saturation, the crush layer, truncation, the court, the cap: the tail of the pipeline.
    post_room: a layer added after the court (dry: the groan's friction)."""
    P = dict(PROFILE[prof])
    P.update(over)
    y = hp(x, P.get("hp", 45), 4)
    if P.get("mud"):
        f, g, q = P["mud"]
        y = peq(y, f, g, q)
    if P.get("bite"):
        lo, hi, g = P["bite"]
        y = band_db(y, lo, hi, g)
    if P.get("shelf"):
        y = shelf(y, P["shelf"][0], P["shelf"][1])
    if P.get("lpf"):
        y = lp(y, P["lpf"], 4)
    if P.get("sat"):
        y = saturate(y, *P["sat"])
    if post_sat is not None:  # parts kept clean of the saturation (its bias turns a click's envelope into a low pulse)
        y = mix((0, y), (0, hp(post_sat, P.get("hp", 45), 4)))
    spec = crush if isinstance(crush, tuple) else (P.get("crush") if crush else None)
    if spec:
        sr_c, bits, lvl, first = spec
        y = crush_layer(y, sr_c, bits, lvl, first, log=log)
    y = hp(y, P.get("hp8", 55), 8)  # nothing below 45 Hz (section 6, every file)
    cut_db, fade_s = P["cut"]
    cap = None if cap_s is None else cap_s - 0.006  # seal() adds 5 ms of zero
    y = cutoff(y, cut_db, fade_s, cap)
    if room:
        y = court(y, P["wet"], P["rt"])
    if post_room is not None:
        y = mix((0, y), (0, hp(post_room, P.get("hp", 45), 4)))
    if cap is not None and len(y) > int(cap * SR):
        y = cutoff(y, -200, 0.03, cap)
    if P.get("tail_max"):  # truncation measured from the peak: the room may not outlast the hit
        ip = int(np.argmax(env2ms(y)))
        end = ip + int(P["tail_max"] * SR)
        if len(y) > end:
            nf = int(0.025 * SR)
            y = y[:end].copy()
            y[-nf:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, nf))
    return seal(y)


def seal(y):
    """The file's end: a 6 ms fade into 5 ms of digital zero."""
    nf = int(0.006 * SR)
    y = y.copy()
    y[-nf:] *= np.cos(np.linspace(0, np.pi / 2, nf)) ** 2
    return np.concatenate([y, np.zeros(int(0.005 * SR))])


def first_audible_trim(x, db=-40.0, pre_s=0.0005):
    """Cleanup: start the file at its event (first sample above db re peak, minus pre_s)."""
    pk = np.abs(x).max() + 1e-12
    on = int(np.argmax(np.abs(x) >= pk * 10 ** (db / 20)))
    return x[max(0, on - int(pre_s * SR)):]


def at(n_s, *parts):
    """Mix (time_s, signal) parts into a buffer of at least n_s seconds."""
    n = max([int(n_s * SR)] + [int(round(t * SR)) + len(p) for t, p in parts])
    out = np.zeros(n)
    for t, p in parts:
        i = int(round(t * SR))
        out[i:i + len(p)] += p
    return out


def nrm(x, peak=1.0):
    return x * peak / (np.abs(x).max() + 1e-12)


def hann_burst(n_s, rng, band=None, lpf=None, decay_s=None):
    n = max(8, int(n_s * SR))
    z = rng.standard_normal(n + 256)
    if band:
        z = bp(z, band[0], band[1], 2)
    if lpf:
        z = lp(z, lpf, 2)
    z = z[256:]
    if decay_s:
        z = z * np.exp(-np.arange(n) / SR / decay_s) * np.minimum(1, np.arange(n) / (0.0003 * SR))
    else:
        z = z * np.hanning(n)
    return nrm(z)


def tone(f, dur, partials=((1, 0.0, None),), t60=0.3, stretch_c=3.0, att=0.001, rng=None):
    """A crafted harmonic tone: partials (ratio, gain dB, T60 or None for the tone's), each stretched
    +stretch_c cents per partial above the first, an att-second onset ramp."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    y = np.zeros(n)
    for k, (r, g, tt) in enumerate(partials):
        fk = f * r * 2 ** (stretch_c * k / 1200) if float(r).is_integer() else f * r
        if fk >= 16000:
            continue
        ph = rng.uniform(0, 2 * np.pi) if rng is not None else 0.0
        y += 10 ** (g / 20) * np.sin(2 * np.pi * fk * t + ph) * np.exp(-6.9 * t / (tt or t60))
    na = max(1, int(att * SR))
    y[:na] *= np.sin(np.linspace(0, np.pi / 2, na)) ** 2
    return y


def stepped_am(n, rate, levels, depth_db, rng, L=None):
    """Sample-and-hold amplitude steps (the stepped texture): `rate` steps per second on `levels`
    levels across depth_db, 2.5 ms edges; periodic over n samples when L (s) holds whole steps."""
    nst = int(round(rate * n / SR))
    vals = rng.integers(0, levels, nst) / (levels - 1) * depth_db - depth_db / 2
    idx = (np.arange(n) * nst // n)
    g = vals[idx]
    k = int(0.0025 * SR)
    gg = np.concatenate([g[-k:], g, g[:k]])
    g = uniform_filter1d(gg, k)[k:-k]
    return 10 ** (g / 20)

# =============================================================================================
# RECIPES (section 5). Each returns (signal, meta); meta carries the grain count N of any burst,
# the notes it used, and the crush layer's measured cost, for the report.
# =============================================================================================
TAKE_SHIFT = {1: 0, 2: 1, 3: -1, 4: 2}  # takes differ by scale steps, never by random detune


def _loop_fx(fn, x):
    """Apply a causal filter chain to a loop as if it had always been playing (no seam transient)."""
    n = len(x)
    return fn(np.concatenate([x, x, x]))[n:2 * n]


def _circ_add(buf, at_i, g):
    idx = (at_i + np.arange(len(g))) % len(buf)
    np.add.at(buf, idx, g)


# --- CASTING (5.1) -----------------------------------------------------------------------------
def v_draw_core(L=4.0):
    """The drawing hum's body: a two-partial drone on the root (D4; the game sets the school's root
    and the charge steps with pitch_scale), stepped by a sample-and-hold AM (8 levels, 12 steps a
    second, 2 dB deep); whole cycles and whole steps in L, so it loops with no seam."""
    n = int(L * SR)
    t = np.arange(n) / SR
    f0 = hz("D4")
    x = np.sin(2 * np.pi * qf(f0, L) * t) + 10 ** (-5 / 20) * np.sin(2 * np.pi * qf(2 * f0 * 2 ** (3 / 1200), L) * t + 0.7)
    x *= stepped_am(n, 12, 8, 2.0, rng_for("vox:draw_core"))
    meta = {}
    def fx(y):
        y = hp(y, 120, 4)
        y = band_db(y, 2000, 3000, 2)
        return shelf(y, 8000, -4)
    x = _loop_fx(fx, x)
    x = crush_layer(x, 22050, 10, -20, loop=True, log=meta)
    meta["notes"] = ["D4", "D5"]
    return x, meta


def v_draw_shimmer(L=4.0):
    """The bright layer of the charge: Ward-set S grains (D6 F6 A6), pure partials ringing 15-40 ms,
    about 12 a second, placed round the loop (one that runs over the end comes round to the start)."""
    n = int(L * SR)
    rng = rng_for("vox:draw_shimmer")
    x = np.zeros(n)
    k = int(12 * L)
    notes = []
    for i in range(k):
        at_s = (i + rng.uniform(0.1, 0.9)) * L / k
        nt = ["D6", "F6", "A6"][int(rng.integers(0, 3))]
        g = grain("ward", "s", nt, rng, dec_scale=rng.uniform(0.3, 0.8), tick_db=-14, tick_band=(3000, 7000, "fixed")) * rng.uniform(0.4, 1.0)
        _circ_add(x, int(at_s * SR), g)
        notes.append(nt)
    meta = {"N": k}
    # round 2: LP 7 kHz (4 poles) on the grains and on the crush layer: above 8 kHz only brief ticks
    x = _loop_fx(lambda y: lp(shelf(hp(y, 120, 4), 8000, -4), 7000, 4), x)
    x = crush_layer(x, 16000, 9, -20, loop=True, log=meta, lp_hz=7000)
    meta["notes"] = sorted(set(notes))
    return rotate_gap(x), meta  # round 1: grains now end in digital zero: the joint goes in the longest silence


def rotate_gap(x):
    """A sparse loop (grains in silence) turned to start in the middle of its longest digital-silence
    gap: both sides of the joint are silence, the best joint there is."""
    z = np.abs(x) < 0.5 / 32768
    best, cur, start = (0, 0), 0, 0
    zz = np.concatenate([z, z])  # round the joint
    for k, v in enumerate(zz):
        if v:
            if cur == 0:
                start = k
            cur += 1
            if cur > best[0]:
                best = (cur, start)
        else:
            cur = 0
    run, st = best
    return np.roll(x, -((st + min(run, len(x)) // 2) % len(x)))


def rotate_quiet(x, search=None, w500=False):
    """A seamless loop turned (np.roll: still seamless) to start where its sample step is smallest
    and the 20 ms either side of the joint match: a quiet joint for engines that restart the file."""
    n = len(x)
    k20 = int(0.02 * SR)
    typ = np.median(np.abs(np.diff(x))) + 1e-12
    c = np.concatenate([np.zeros(1), np.cumsum(x ** 2)])
    best = None
    floor = (x ** 2).mean() * 1e-2  # a joint in silence would match by nothing (a sparse loop): never there
    for k in range(k20, n - k20, 37 if search is None else search):
        j = abs(x[k] - x[k - 1]) / typ
        a = (c[k] - c[k - k20]) / k20
        b = (c[k + k20] - c[k]) / k20
        if min(a, b) < floor:
            continue
        sc = j + 2.0 * abs(10 * np.log10((a + 1e-20) / (b + 1e-20)))
        if w500:  # and the 500 ms either side (section 7: within +-3 dB)
            k5 = int(0.5 * SR)
            a5 = (c[k] - c[max(0, k - k5)] + (c[n] - c[n - max(0, k5 - k)] if k < k5 else 0)) / k5
            b5 = (c[min(n, k + k5)] - c[k] + (c[k + k5 - n] if k + k5 > n else 0)) / k5
            sc += 4.0 * max(0.0, abs(10 * np.log10((a5 + 1e-20) / (b5 + 1e-20))) - 1.5)
        if best is None or sc < best[0]:
            best = (sc, k)
    return np.roll(x, -best[1])


def v_draw_air(L=4.0):
    """The wand through the air: noise band-passed 0.8-3 kHz (seamless, made in the frequency
    domain), stepped at 16 Hz (8 levels, 3 dB), breathing slowly."""
    n = int(L * SR)
    t = np.arange(n) / SR
    rng = rng_for("vox:draw_air")
    a = periodic_noise(n, rng, lambda f: ((f > 800) & (f < 3000)) * 1.0 + ((f >= 3000) & (f < 4500)) * 0.3)
    a *= stepped_am(n, 16, 8, 3.0, rng) * (0.75 + 0.25 * np.cos(2 * np.pi * qf(0.5, L) * t))
    meta = {}
    a = _loop_fx(lambda y: shelf(hp(y, 150, 4), 8000, -6), a)
    a = crush_layer(a, 16000, 9, -22, loop=True, log=meta)
    return rotate_quiet(a), meta


SPARK_NOTES = {1: ["D6"], 2: ["F6"], 3: ["A6"], 4: ["D6", "F6"], 5: ["F6", "A6"], 6: ["A6", "F6"], 7: ["F6"], 8: ["D6", "A6"]}


def v_spark(i):
    """A spark off the pen (30-60 ms): a tick and one or two pure partials on the Ward's S notes."""
    rng = rng_for("vox:spark%d" % i)
    notes = SPARK_NOTES[i]
    parts = [(0, hann_burst(0.002, rng, band=(3000, 7500)) * (1.5 if len(notes) == 1 else 2.6))]
    for k, nt in enumerate(notes):
        f = hz(nt)
        part = tone(f, 0.06, ((1, -6, None), (2, -2, None), (3, 0, None), (4, -4, None)), t60=rng.uniform(0.024, 0.03), att=0.0004, rng=rng)
        parts.append((0.0 + k * rng.uniform(0.004, 0.008), part * (0.4 if k else 0.7)))
    x = at(0.06, *parts)
    meta = {"notes": notes}
    x = finish(x, "cast", cap_s=0.058, log=meta, cut=(-30, 0.012), room=False)
    return x, meta


LOCK_DYADS = {1: ("D5", "A5"), 2: ("F5", "C6"), 3: ("A4", "D5")}


def v_lock(i):
    """The seat clicking into place: a marble M grain (G4) and a harmonic dyad of root and fifth,
    struck together (attack under 2 ms), 150-300 ms."""
    rng = rng_for("vox:lock%d" % i)
    a, b = LOCK_DYADS[i]
    knock = grain("marble", "m", "G4", rng, tick_db=0)
    dy = tone(hz(a), 0.5, ((1, -1, None), (2, 0, None), (3, -2, None), (4, -6, None)), t60=0.32, att=0.0008, rng=rng) + \
        tone(hz(b), 0.5, ((1, -3, None), (2, -6, None), (3, -12, None)), t60=0.28, att=0.0008, rng=rng)
    x = at(0.5, (0, nrm(knock) * 0.9), (0, nrm(dy) * 0.8))
    meta = {"notes": [a, b]}
    x = finish(x, "ui", cap_s=0.4, log=meta, cut=(-26, 0.06), crush=(22050, 10, -21, None), bite=(2000, 3000, 4 if i != 3 else 7))
    return x, meta


CANCEL_STEPS = {1: ["A5", "G5", "F5", "D5"], 2: ["D6", "C6", "A5", "G5", "F5"], 3: ["C6", "A5", "G5", "F5"]}


def v_cancel(i):
    """Unbuilding: Ward grains stepping DOWN the scale, 30-40 ms apart, over a 60 ms air puff."""
    rng = rng_for("vox:cancel%d" % i)
    notes = CANCEL_STEPS[i]
    parts = [(0, hann_burst(0.06, rng, band=(500, 2000)) * 0.25)]
    tt = 0.0
    out = None
    for k, nt in enumerate(notes):
        g = grain("ward", "m", nt, rng, dec_scale=0.9, tick_db=-2) * 10 ** (-0.5 * k / 20)
        parts.append((tt, g))
        tt += rng.uniform(0.030, 0.040)
    # choke always: each new grain ducks the ring before it by 6 dB over 5 ms
    n = max(int(round(t * SR)) + len(p) for t, p in parts)
    out = np.zeros(n)
    out[: len(parts[0][1])] += parts[0][1] * np.abs(parts[1][1]).max()
    for k, (t, g) in enumerate(parts[1:]):
        a0 = int(round(t * SR))
        if k:
            r = int(0.005 * SR)
            out[a0:a0 + r] *= np.linspace(1, 0.5, r)
            out[a0 + r:] *= 0.5
        out[a0:a0 + len(g)] += g
    meta = {"notes": notes, "N": len(notes)}
    x = finish(out, "cast", cap_s=0.45, log=meta, crush=(22050, 10, -21.5, None))
    return x, meta


MISFIRE_NOTES = {1: ["A5", "F5", "G5", "D5", "F5", "C5"], 2: ["C6", "A5", "D6", "G5", "A5", "F5"],
                 3: ["G5", "D5", "F5", "C5", "D5", "A4"]}


def v_misfire(i):
    """It sounds wrong, but crafted: a sputter of grains a quarter-tone OFF the scale (+50 cents),
    each with a little puff, stalling, the last a dull stone M knock. Saturation +6 dB (the fizzle)."""
    rng = rng_for("vox:misfire%d" % i)
    notes = MISFIRE_NOTES[i]
    parts = []
    gaps = [rng.uniform(0.026, 0.050) * (1 + 0.1 * k) for k in range(len(notes))]
    gaps = [g * 0.24 / sum(gaps) for g in gaps]  # stalling; the dull knock always lands at ~0.24 s
    tt = 0.002
    dons = []
    for k, nt in enumerate(notes):
        mat = "marble" if k % 2 else "ward"
        # round 1: shorter rings (dec 0.3) so the sputter's gaps go dark
        g = grain(mat, "s" if mat == "marble" else "m", nt, rng, cents=50, dec_scale=0.3) * (1.0 if k == 0 else rng.uniform(0.45, 0.85))
        puff = hann_burst(rng.uniform(0.004, 0.008), rng, band=(400, 3000)) * 0.10
        parts += [(tt, g), (tt, puff)]
        dons.append(tt)
        tt += gaps[k]
    dons.append(tt)
    knock = grain("stone", "m", step("D4", TAKE_SHIFT[i]), rng, cents=50, dec_scale=4.0)
    knock = lp(knock, 2200, 2)
    parts.append((tt, nrm(knock) * 0.22))
    x = saturate(at(0.6, *parts), 6.0, 0.03)  # the fizzle: +6 dB into tanh (this effect only)
    sp = hann_burst(0.0015, rng, band=(2000, 6000)) * np.abs(x).max() * 1.1  # the sputter's first spit leads
    x[int(0.002 * SR):int(0.002 * SR) + len(sp)] += sp
    meta = {"notes": [n + "+50c" for n in notes], "N": len(notes) + 1, "design_ons": dons}
    # round 1: a dry court (-27 dB, RT60 0.35): at -18 its tail filled the sputter's gaps (gap p20 -25 dB)
    x = finish(x, "cast", cap_s=0.6, log=meta, cut=(-40, 0.08), tail_max=0.43, wet=-27, rt=0.35)
    return x, meta


BELL_ROOT = {1: "D5", 2: "A5"}
BELL_T60 = {1: 2.0, 2: 2.2}  # round 2: the beat (twin) needs margin over the 900 ms tail row
BELL_OCT_DB = -3
BELL_12_DB = -4


def v_bell(i):
    """The perfect cast: a clean tuned bell (root, octave, twelfth; T60 1.4/0.9/0.5 s) with a
    minor-third partial on the scale (F6 over D5) for the colour, a marble S tick at the onset;
    no church hum, no warble. Tail ends in a 300 ms fade."""
    rng = rng_for("vox:bell%d" % i)
    r = BELL_ROOT[i]
    f = hz(r)
    third = hz(step(r, 6))  # 6 scale steps up = the octave plus the minor third (F6 over D5, C7 over A5)
    # round 1: the partials' own decays (1.4 / 0.9 / 0.5 s) set a little stronger so the spectrogram
    # shows three slopes, not one sine; the marble S tick and a 1.5 ms 2-6 kHz click at -6 dB re the peak
    body = tone(f, 1.6, ((1, 0, BELL_T60[i]), (2, BELL_OCT_DB, 0.9), (3, BELL_12_DB, 0.5)), att=0.0015, rng=rng)  # 1.4 s in 5.1: its tail row needs >= 900 ms
    tn = np.arange(len(body)) / SR
    # round 2: the minor-third colour partial dies clearly faster (0.35 s, was 0.7: one straight slope), and
    # the fundamental has a twin 3 c above it (-5 dB): a slow beat of 1.0 Hz (D5) / 1.5 Hz (A5), so the
    # tail breathes instead of hanging like a notification sine
    body += 10 ** (-11 / 20) * np.sin(2 * np.pi * third * tn) * np.exp(-6.9 * tn / 0.35)
    body += 10 ** (-5 / 20) * np.sin(2 * np.pi * f * 2 ** (3 / 1200) * tn + rng.uniform(0, 2 * np.pi)) * np.exp(-6.9 * tn / BELL_T60[i])
    tick = grain("marble", "s", r if r in MAT["marble"]["notes"]["s"] else "A5", rng, tick_db=0)
    click = hann_burst(0.0015, rng, band=(2000, 6000))
    x = at(1.6, (0, nrm(body) * 0.9), (0, nrm(tick) * (0.9 if i == 1 else 1.4)), (0, click * 0.9 * 10 ** (-6 / 20)))
    meta = {"notes": [r, step(r, 5), step(r, 6)]}
    x = finish(x, "cast", cap_s=1.85, log=meta, cut=(-200, 0.30), crush=(22050, 10, -21.5, None))
    return x, meta


def v_ward_hum(L=6.0):
    """The Ward held: a harmonic drone of D3 + A3 + D4 (partials 1-4, slightly stretched), stepped AM
    (8 levels, 12 a second, 3 dB deep); whole cycles and steps in L: a seamless loop."""
    n = int(L * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for nt, g in [("D3", 0.0), ("A3", -4.0), ("D4", -7.0)]:
        f = hz(nt)
        for k, pg in enumerate([0, -6, -12, -18]):
            fk = qf(f * (k + 1) * 2 ** (3 * k / 1200), L)
            x += 10 ** ((g + pg) / 20) * np.sin(2 * np.pi * fk * t + 0.9 * k + g)
    x *= stepped_am(n, 12, 8, 3.0, rng_for("vox:ward_hum"))
    meta = {"notes": ["D3", "A3", "D4"]}
    x = _loop_fx(lambda y: shelf(band_db(hp(y, 60, 4), 2000, 3000, 2), 8000, -4), x)
    x = crush_layer(x, 16000, 9, -20, loop=True, log=meta)
    return x, meta


def v_ward_crack(i):
    """A hit on the Ward: a bright tick, then a Ward-set chunk burst (F=30, choke always). The hum's
    6 dB duck for 150 ms is the game's (runtime). No long ring, no low hum."""
    rng = rng_for("vox:ward_crack%d" % i)
    burst, ons, N, used = chunk_burst("ward", 30, rng, shift=WARD_SHIFT[i], tick_db=6, size_mix=WARD_MIX, first_size="m", dec_scale=0.6,
                                      last_ring=1.0, tick_band=(3000, 8000, "fixed"))  # round 2: the table's 3-8 kHz, not moved by take
    tick = hann_burst(0.0015, rng, band=(3000, 8000))
    # the last shard rings out (an M grain under the last grain, 4x its decay, -10 dB): the tail is the
    # Ward's, the gaps before it stay dark
    ring = grain("ward", "m", step(used[-1][2], 0) if used[-1][1] == "m" else step("F5", WARD_SHIFT[i]), rng,
                 dec_scale=WARD_RING_DEC.get(i, WARD_RING_DEC.get(0, 4.0)), tick_db=-20)
    x = at(0.1, (0, nrm(burst) * 0.9), (0, tick * WARD_TICK), (used[-1][0] / 1000 + WARD_RING_LATE, nrm(ring) * 0.9 * 10 ** (WARD_RING_DB / 20)))
    meta = {"N": N, "F": 30, "grains": used}
    # round 2: -6 dB shelf at 8k; the brightness the ticks gave above 8 kHz now comes from +WARD_AIR_DB at 3-6 kHz
    x = finish(x, "cast", cap_s=0.88, log=meta, cut=WARD_CUT, wet=-23, rt=0.55, shelf=(8000, -6), bite=(3000, 6000, WARD_AIR_DB[i]))
    return x, meta


# round 2: the ticks louder and +4 dB at 3-6 kHz (the brightness the >8 kHz ticks gave, now under the 8k shelf);
# takes step UP the Ward set (take 3 was one step down and dark: centroid 1340); the last shard -9 dB
WARD_TICK = 1.0
WARD_AIR_DB = {1: 5.0, 2: 4.0, 3: 4.0}
WARD_MIX = (0.0, 0.6, 0.4)
WARD_SHIFT = {1: 0, 2: 1, 3: 2}
WARD_RING_DEC = {0: 4.0}
WARD_RING_DB = -9.0
WARD_CUT = (-40, 0.12)
WARD_RING_LATE = 0.03  # the last shard rings out 30 ms after the last piece (tails were 281-294 ms, row 300-700)


PH_ROOT = {1: "D4", 2: "F4"}


def v_ph_cast(i):
    """Placeholder release (until each school has its own): a 3 ms tick, a stepped swell of a
    harmonic tone climbing two scale steps (stacked blocks, 40 ms each, 25 ms glides), and an air
    swish (noise 0.8-3 kHz, one arc, stepped at 16 Hz)."""
    rng = rng_for("vox:phcast%d" % i)
    r = PH_ROOT[i]
    notes = [r, step(r, 1), step(r, 2)]
    L = 0.42
    n = int(L * SR)
    t = np.arange(n) / SR
    # stepped pitch with 25 ms glides between scale notes
    fs = np.array([hz(nt) for nt in notes])
    seg = np.clip(t / 0.045, 0, 2)
    k = np.floor(seg).astype(int)
    frac = np.clip((seg - k) * 0.045 / 0.025, 0, 1)
    f = fs[np.minimum(k, 2)] * (fs[np.minimum(k + 1, 2)] / fs[np.minimum(k, 2)]) ** (0.5 - 0.5 * np.cos(np.pi * frac))
    ph = 2 * np.pi * np.cumsum(f) / SR
    tonal = np.sin(ph) + 0.4 * np.sin(2 * ph + 0.5) + 0.15 * np.sin(3 * ph + 1.0)
    lvl = np.minimum(1.0, 0.45 + 0.275 * np.floor(t / 0.045))  # level in steps, too
    lvl = uniform_filter1d(lvl, int(0.004 * SR)) * np.exp(-np.maximum(0, t - 0.13) / 0.08)
    tonal *= lvl
    sw = rng.standard_normal(n + 512)
    sw = bp(sw, 800, 3000, 2)[512:]
    arc = np.sin(np.pi * np.clip(t / 0.30, 0, 1)) ** 2
    sw *= arc * stepped_am(n, 16, 8, 4.0, rng)
    tick = hann_burst(0.003, rng, band=(2000, 6000))
    x = at(L, (0, nrm(tonal) * 0.7), (0, nrm(sw) * 0.45), (0, tick * 0.8))
    meta = {"notes": notes}
    x = finish(x, "cast", cap_s=0.6, log=meta, crush=(22050, 10, -21.5, None))
    return x, meta


def v_ph_impact(i):
    """Placeholder impact: a short low knock, the hit material's chunks (stone, F=12) and a
    100 ms harmonic flash of the root. 1 s or less."""
    rng = rng_for("vox:phimp%d" % i)
    r = PH_ROOT[i]
    burst, ons, N, used = chunk_burst("stone", 12, rng, shift=TAKE_SHIFT[i])
    t = np.arange(int(0.12 * SR)) / SR
    knock = np.sin(2 * np.pi * hz("D2") * 2 * t) * np.exp(-6.9 * t / 0.06) * np.minimum(1, t / 0.001)
    flash = tone(hz(step(r, 5)), 0.14, ((1, 0, None), (2, -5, None), (3, -10, None)), t60=0.1, att=0.002, rng=rng)
    x = at(0.2, (0, nrm(burst) * 0.85), (0, knock * 0.6), (0.004, nrm(flash) * 0.45))
    meta = {"N": N, "F": 12, "grains": used, "notes": [step(r, 5)]}
    x = finish(x, "stone", cap_s=0.95, log=meta, crush=(11025, 8, -21, 0.15))
    return x, meta


# --- STONE AND MARBLE (5.2) ---------------------------------------------------------------------
def _bite(x, keep_s=0.07, atk=8.0, sus=-10.0, sus_from=0.04):
    """A recording's first keep_s from its event, transient-shaped, faded (cleanup + shaper)."""
    x = first_audible_trim(hp(x, 40, 4), -40)
    x = x[: int(keep_s * SR)]
    x = shaper(x, atk, sus, sus_from, onsets=[0.0])
    return fade(x, 0.0003, 0.012)


def v_column_crack(src, i):
    """A sharp crack tick (marble S), the stone chunk burst at F=30 and a short low knock, over the
    first 70 ms of rubberduck's rock break (transient-shaped). 1 s or less."""
    rng = rng_for("vox:crack%d" % i)
    lav = os.path.join(src, "lav/75-cc0-breaking-falling-hit-sfx")
    f, sp = [("bfh1_rock_breaking_02", 0.85), ("bfh1_rock_breaking_03", 0.8), ("bfh1_rock_breaking_01", 0.9)][i - 1]
    bite = _bite(denoise(load(os.path.join(lav, f + ".ogg"), sp), 10), 0.07)
    burst, ons, N, used = chunk_burst("stone", 30, rng, shift=TAKE_SHIFT[i], tick_db=0, size_mix=(0.1, 0.35, 0.55), last_ring=3.0)
    tick = grain("marble", "s", step("F5", TAKE_SHIFT[i]), rng, tick_db=2)
    t = np.arange(int(0.1 * SR)) / SR
    knock = np.sin(2 * np.pi * hz("D2") * t) * np.exp(-6.9 * t / 0.04) * np.minimum(1, t / 0.001)
    low = grain("stone", "l", "D2", rng, tick_db=-20)  # the stone L grain doubled an octave down
    x = at(0.4, (0, nrm(bite) * 0.7), (0, nrm(burst) * 0.9), (0, nrm(tick) * 0.6), (0, knock * 0.25), (0, nrm(low) * 0.3))
    meta = {"N": N, "F": 30, "grains": used}
    x = finish(x, "stone", cap_s=0.98, log=meta, wet=CRACK_WET, rt=0.5)
    x = tame_first(x, CRACK_OVER_DB)  # round 2: the first spike no louder than the loudest piece after it
    return x, meta


CRACK_WET = -20
CRACK_OVER_DB = 0.0


def tame_first(x, over_db=1.0, head_s=0.004, upto_s=0.3, ramp_s=0.004, hp_hz=55):
    """Round 2: the impact's first spike (the layers all start on one sample) may stand at most over_db over
    the loudest later piece: a gain dip held to 1 ms past the spike, then a 4 ms raised-cosine ramp back to
    unity (a transient shaper on one spike; it leaves the pieces after it alone)."""
    h = int(head_s * SR)
    p0 = np.abs(x[:h]).max() + 1e-12
    p1 = np.abs(x[h:int(upto_s * SR)]).max() + 1e-12
    want = p1 * 10 ** (over_db / 20)
    if p0 <= want:
        return x
    gmin = want / p0
    k = int(np.argmax(np.abs(x[:h]))) + int(0.001 * SR)
    r = int(ramp_s * SR)
    g = np.ones(len(x))
    g[:k] = gmin
    g[k:k + r] = gmin + (1 - gmin) * (0.5 - 0.5 * np.cos(np.linspace(0, np.pi, r)))[: len(g[k:k + r])]
    # the dip takes part of a one-sided spike and leaves its low part: the 8-pole high-pass again (without it
    # a later high-pass put the spike's low part back on top: +3.5 dB true peak on bone_crack_3)
    return hp_zp(x * g, hp_hz, 8)


CRASH_N = 13  # the baked burst's grains (data/sound_chunks.json n_baked comes from the build's meta N)
CRASH_TICK0_DB = -4.0
CRASH_AFTER0_DB = 0.0
CRASH_CHOKE_DB = 11.0
CRASH_BODY_T60 = 0.06
CRASH_OVER_DB = 0.0
CRASH_DROP_DB = 0.15  # round 2: the pieces keep their level (0.8 dB a grain left the 400 ms window too thin to be louder than the crack)
CRASH_BITE_DB = None
CRASH_DEC = 1.0
CRASH_WET = -28


def v_column_crash(src, i):
    """The column landing: an impact with a short low body (stone L an octave down, a sine on D2, the
    first 60 ms of jmdh's body fall), the chunk burst at F=150 baked as 13 grains at least 13 ms apart
    (choke always, 11 dB: a comb, not a wash; the runtime adds up to 11 more under its 12-voice cap), the
    recorded bite ducked 15 dB after 12 ms, and a second wave of 5-8 settle knocks over 300-900 ms. The settle
    is put in AFTER the levelling (meta "post_level"), each knock at -8..-14 dB re the impact's peak,
    so no limiter can lift it over the impact. No rumble: below 120 Hz it is gone 400 ms on."""
    rng = rng_for("vox:crash%d" % i)
    lav = os.path.join(src, "lav/75-cc0-breaking-falling-hit-sfx")
    f1, th = [("bfh1_rock_falling_03", "death-thud-big-1"), ("bfh1_rock_falling_01", "death-thud-big-3")][i - 1]
    bite = _bite(load(os.path.join(lav, f1 + ".ogg"), 0.8), 0.07, atk=8.0, sus=-15.0, sus_from=0.012)  # round 2: -3 dB more
    thud = first_audible_trim(hp(denoise(load(_conq(src, th)), 12), 60, 4), -40)[: int(0.06 * SR)]
    thud = fade(shaper(thud, 6, -12, 0.015, onsets=[0.0]), 0.0005, 0.02)
    burst, ons, N, used = chunk_burst("stone", 150, rng, shift=TAKE_SHIFT[i], tick_db=0, size_mix=(0.3, 0.45, 0.25),
                                      n=CRASH_N, min_ioi=13.0, choke="always", drop_db=CRASH_DROP_DB, after0_db=CRASH_AFTER0_DB,
                                      tick0_db=CRASH_TICK0_DB, choke_db=CRASH_CHOKE_DB, dec_scale=CRASH_DEC)  # a big break: big pieces
    # round 2: grain 0's tick 4 dB down (it stood 6-8 dB over every later piece: a 1 ms spike that set the
    # crest, so the limiter cap left the file quiet); a new piece ducks the ring before it 11 dB (6 left a
    # fog at 200 Hz-2 kHz); the D2 body 60 ms (was 100: one solid low block)
    t = np.arange(int(0.14 * SR)) / SR
    body = np.sin(2 * np.pi * hz("D2") * t) * np.exp(-6.9 * t / CRASH_BODY_T60) * np.minimum(1, t / 0.0015)
    low = grain("stone", "l", "D2", rng, tick_db=-20)
    parts = [(0, nrm(burst) * 1.0), (0, nrm(bite) * 0.4), (0, nrm(thud) * 0.25), (0, body * 0.45), (0, nrm(low) * 0.4)]
    k = int(rng.integers(5, 9))
    settle, sp = [], []
    for j in range(k):
        ts = 0.30 + 0.55 * (j + rng.uniform(0.1, 0.9)) / k
        sz = "m" if rng.random() < 0.5 else "s"
        nt = MAT["stone"]["notes"][sz][int(rng.integers(0, 4))]
        g = hp(grain("stone", sz, nt, rng, tick_db=0), 200, 4)  # the settle has no low end (5.2)
        lv = -8.0 - 6.0 * (j + rng.uniform(0, 1)) / k  # -8 .. -14 dB re the impact, quieter as it settles
        sp.append((ts, nrm(g) * 10 ** (lv / 20)))
        settle.append((round(ts * 1000), sz, nt, round(lv, 1)))
    x = at(0.5, *parts)
    meta = {"N": N, "F": 150, "settle": settle, "grains": used}
    x = finish(x, "stone", cap_s=1.48, log=meta, wet=CRASH_WET, rt=0.6, cut=(-30, 0.08), hp8=80, tail_max=0.55,
               bite=(1200, 3000, CRASH_BITE_DB if CRASH_BITE_DB is not None else (3 if i == 1 else 6)))
    # the settle wave: the same EQ (no saturation: each knock keeps its level), its own court, peaks re 1.0
    x = tame_first(x, CRASH_OVER_DB)
    st = at(1.0, *sp)
    st = court(shelf(band_db(peq(hp(st, 200, 4), 250, -4, 1.0), 1200, 3000, 3), 9000, -5), -21, 0.4)
    st = st / (np.abs(st).max() + 1e-12) * max(10 ** (lv / 20) for *_, lv in settle)
    meta["post_level"] = ("impact_peak", st)
    # nothing low after the impact: from 250 to 350 ms the file crossfades into its own 160 Hz high-pass
    # (the main tail's room and fade otherwise leave a little under 120 Hz past 400 ms)
    tt = np.arange(len(x)) / SR
    w = np.clip((tt - 0.25) / 0.1, 0, 1)
    x = x * (1 - w) + hp(x, 160, 4) * w
    return x, meta


def v_column_groan(src, i):
    """The anticipation: a stepped ratchet of stone S/M grains accelerating from 12 to 30 a second,
    stepping DOWN the stone sets one scale step every ~200 ms, over a friction layer of rubberduck's
    stones (6-20 ms pieces, band-passed 150-600 Hz, stepped at 20 Hz) 12 dB under. Peak at the end."""
    rng = rng_for("vox:groan%d" % i)
    L = [1.6, 1.4][i - 1]
    stepdur = [0.2, 0.175][i - 1]
    start = ["C5", "D5"][i - 1]
    tt, times = 0.0, []
    while tt < L:
        times.append(tt)
        rate = 12 + 18 * (tt / L) ** 1.3
        tt += 1.0 / rate * rng.uniform(0.85, 1.15)
    parts, used = [], []
    for k, t0 in enumerate(times):
        nt = step(start, -int(t0 / stepdur))
        sz = "s" if midi(nt) >= midi("A4") else "m"
        lvl = -14 + 8 * min(1.0, t0 / 0.4) + 6 * (t0 / L)  # a swell to -6 dB by ~0.35 s, then up to the end
        g = grain("stone", sz, nt, rng, tick_db=-14, dec_scale=0.65)  # round 1: short teeth, dark gaps
        if L - 0.28 < t0 < L - 0.1:
            lvl += 1.5  # the last teeth are the loudest: it gives way at the end
        parts.append((t0, nrm(g) * 10 ** (lvl / 20)))
        used.append(nt)
    rat = at(L + 0.1, *parts)
    # friction: real stone, taken apart into pieces, band 150-600, stepped
    st = [load(os.path.join(src, "lav/100-cc0-sfx-2/sfx100v2_stones_0%d.ogg" % j), 0.5) for j in (1, 2, 3)]
    n = len(rat)
    fr = np.zeros(n)
    t2 = 0.0
    while t2 < L:
        gl = int(rng.uniform(0.006, 0.02) * SR)
        s = st[int(rng.integers(0, 3))]
        a0 = int(rng.integers(0, len(s) - gl))
        i0 = int(t2 * SR)
        g = s[a0:a0 + gl] * np.hanning(gl)
        fr[i0:i0 + gl] += g[: n - i0]
        t2 += rng.uniform(0.004, 0.012)
    fr = bp(fr, 150, 600, 2) * stepped_am(n, 20, 8, 6.0, rng)
    tt = np.arange(n) / SR
    fr *= np.clip(tt / 0.4, 0, 1) * (tt < L)
    # round 1: the friction only grinds WITH each ratchet step (14 ms, 2 ms edges) and is digital zero
    # between them (it filled every gap: a continuous creak), 18 dB under, and gets no room
    gate = np.zeros(n)
    w = int(0.014 * SR)
    win = np.ones(w)
    e2 = int(0.002 * SR)
    win[:e2] = np.sin(np.linspace(0, np.pi / 2, e2)) ** 2
    win[-e2:] = np.cos(np.linspace(0, np.pi / 2, e2)) ** 2
    for t0 in times:
        a0 = int(t0 * SR)
        gate[a0:a0 + w] = np.maximum(gate[a0:a0 + w], win[: n - a0])
    fr *= gate
    rms = lambda y: np.sqrt((y ** 2).mean()) + 1e-12
    meta = {"N": len(times), "notes": sorted(set(used), key=midi, reverse=True), "ratchet_end": times[-1], "design_ons": list(times)}
    x = finish(rat, "stone", cap_s=1.98, log=meta, crush=(11025, 8, -19, None), wet=-25, rt=0.35, post_room=fr * rms(rat) / rms(fr) * 10 ** (-18 / 20))
    return x, meta


def v_rubble(src, i):
    """Settling rubble: rubberduck's stones, but only their pieces: each detected knock of the
    recording kept for 18 ms (the gravel between them dropped) with a stone S/M grain on it."""
    rng = rng_for("vox:rubble%d" % i)
    f, sp = [("80-CC0-RPG-SFX/stones_01", 0.85), ("80-CC0-RPG-SFX/stones_04", 0.8), ("100-cc0-sfx-2/sfx100v2_stones_03", 0.8)][i - 1]
    x = first_audible_trim(hp(load(os.path.join(src, "lav", f + ".ogg"), sp), 60, 4), -40)
    ons = [o for o in detect_onsets(x, 4.0, 0.03, 30.0) if o < 0.95]
    env = env2ms(x)
    ons = sorted(sorted(ons, key=lambda o: -env[int(o * SR):int(o * SR) + int(0.01 * SR)].max())[:12])
    if len(ons) < 7:
        extra = [ons[-1] + 0.07 * (k + 1) for k in range(7 - len(ons))]
        ons = ons + extra
    parts, used = [], []
    for k, o in enumerate(ons):
        a0 = max(0, int((o - 0.0015) * SR))
        piece = pad_to(x[a0:a0 + int(0.018 * SR)].copy(), int(0.018 * SR))
        piece *= np.exp(-np.arange(len(piece)) / SR / 0.006)
        piece = fade(piece, 0.0005, 0.004)
        pl = np.abs(piece).max() + 1e-9
        sz = "m" if (k < 3 and rng.random() < 0.6) else "s"
        nt = MAT["stone"]["notes"][sz][int(rng.integers(0, 4))]
        nt = step(nt, TAKE_SHIFT[i])
        while any(u[1] == sz and u[2] == nt for u in used[-3:]):  # round 2: no knock repeats a recent one
            nt = step(nt, 1)
        g = grain("stone", sz, nt, rng, tick_db=-2, dec_scale=0.8)
        lvl = 10 ** (-1.2 * k / 20) * (1.0 if k else 1.0)
        parts += [(o - ons[0], nrm(piece) * 0.55 * lvl), (o - ons[0], nrm(g) * 0.8 * lvl)]
        used.append((round((o - ons[0]) * 1000), sz, nt))
    y = at(0.5, *parts)
    meta = {"N": len(ons), "grains": used}
    y = finish(y, "stone", cap_s=0.98, log=meta, bite=(1500, 3000, 3), mud=(250, -6, 1.0), wet=-24)  # round 1: dark gaps
    return y, meta


# --- WOOD (5.3) ---------------------------------------------------------------------------------
WOOD_WET = -26  # round 2: the room's tail was the -30..-40 dB plateau
WOOD_OVER_DB = 0.0
WOOD_L = {1: 0.35, 2: 0.5, 3: 0.85}  # the L grain's level by take (F3/G3 sit under 200 Hz: the row wants <200 Hz <= -8 dB)


def v_wood_hits(src):
    """A wooden screen struck, made of pieces (round 2): the recording is only a 28 ms bite (rubberduck's
    wood hits, transient +6, sustain -12 after 12 ms, matched to one tone), the body is a wood L grain with
    a wood M grain 2 ms on (their lines carry the hit: F3/C4, G3/D4, D3/A3 by take), and 2-3 wood S
    splinters follow 12-25 ms apart on every take; take 3 breaks: the chunk burst at F=8 and 4 splinters."""
    raw = []
    for f in ["wood_hit_03", "wood_hit_08", "wood_hit_04"]:
        x = load(os.path.join(src, "lav/100-CC0-wood-metal-SFX/%s.ogg" % f))
        raw.append(_bite(x, 0.028, 6.0, -12.0, 0.012))
    ref = smooth_spec(raw)
    raw = [eq_match(x, ref, smooth_spec([x]), 9.0) for x in raw]
    out = []
    for i, bite in enumerate(raw, 1):
        rng = rng_for("vox:wood%d" % i)
        nl, nm = [("F3", "C4"), ("G3", "D4"), ("D3", "A3")][i - 1]
        gl = grain("wood", "l", nl, rng, tick_db=-3)
        gm = grain("wood", "m", nm, rng, tick_db=-3)
        parts = [(0, nrm(bite) * [0.35, 0.45, 0.45][i - 1]), (0, nrm(gl) * WOOD_L[i]), (0.002, nrm(gm) * 0.7)]
        meta = {"notes": [nl, nm]}
        ons = [0.0]
        if i == 3:
            burst, bons, N, used = chunk_burst("wood", 8, rng, tick_db=0, first_size="m")
            parts.append((0.004, nrm(burst) * 0.6))
            meta.update({"N": N, "F": 8, "grains": used})
            ons += [0.004 + g[0] / 1000 for g in used]
        spl, ts = [], 0.0
        for k in range(4 if i == 3 else [3, 2][i - 1]):
            ts = (0.035 if i == 3 else 0.012) + (ts if k else 0.0) + (rng.uniform(0.012, 0.025) if k else rng.uniform(0.0, 0.004))
            nt2 = MAT["wood"]["notes"]["s"][int(rng.integers(0, 4))]
            if spl and nt2 == spl[-1]:
                nt2 = step(nt2, 1)
            g = grain("wood", "s", nt2, rng, tick_db=0, tick_band=(1500, 4000))
            parts.append((ts, nrm(g) * 0.5 * 10 ** (-3 * k / 20)))
            spl.append(nt2)
            ons.append(ts)
        meta.update({"splinters": spl, "design_ons": ons})
        x = at(0.3, *parts)
        x = finish(x, "wood", cap_s=0.68, log=meta, hp=[100, 130, 100][i - 1], wet=WOOD_WET)
        x = tame_first(x, WOOD_OVER_DB)
        out.append((x, meta))
    return out


# --- FIRE (5.6) and WATER (5.5) loops ------------------------------------------------------------
def _pop_pieces(src):
    """Pieces of SKrafft's campfire crackles: each detected pop, 3 ms, band-passed 2-5 kHz."""
    out = []
    for j in range(1, 7):
        x = hp(load(_conq(src, "crackle-%d" % j)), 300, 2)
        for o in detect_onsets(x, 6.0, 0.02, 24.0)[:12]:
            a0 = max(0, int((o - 0.0005) * SR))
            p = bp(x[a0:a0 + int(0.006 * SR)], 2000, 5000, 2)[: int(0.003 * SR)]
            if len(p) > 16 and np.abs(p).max() > 0:
                out.append(nrm(p * np.hanning(len(p)) ** 0.5))
    return out


def smooth_transients(x, fast_s=0.002, slow_s=0.06, loop=True, floor=0.15):
    """Take the crackle out of a recorded bed (it becomes a breathing body; the pops are placed
    apart, as pieces): the analytic (Hilbert) envelope replaced by its slow_s average. A loop is
    treated as circular; a one-shot is padded so its ends do not wrap. (fast_s: kept for callers.)"""
    pad = 0 if loop else int(0.1 * SR)
    xx = np.concatenate([np.zeros(pad), x, np.zeros(pad)])
    e = np.abs(signal.hilbert(xx))
    slow = uniform_filter1d(e, max(1, int(slow_s * SR)), mode="wrap" if loop else "constant")
    y = xx / (e + floor * (e.mean() + 1e-12)) * slow  # the floor keeps the troughs from turning into spikes
    return y[pad: pad + len(x)]


def make_loop_at_best(x, length_s, xfade_s, start_s, search_s=0.25):
    """make_loop, its start moved (within search_s) to where the joint is least noticeable: the
    sample step across it (re the typical step) and the 20 ms levels either side of it."""
    n, xf, k20 = int(length_s * SR), int(xfade_s * SR), int(0.02 * SR)
    th = np.linspace(0, np.pi / 2, xf)[:k20]
    r = lambda y: np.sqrt((y ** 2).mean()) + 1e-12
    best = None
    for k in range(0, int(search_s * SR), 11):
        s0 = int(start_s * SR) + k
        if s0 + n + xf > len(x):
            break
        head = x[s0:s0 + k20] * np.sin(th) + x[s0 + n:s0 + n + k20] * np.cos(th)
        tail = x[s0 + n - k20:s0 + n]
        typ = np.median(np.abs(np.diff(tail))) + 1e-9
        score = abs(head[0] - tail[-1]) / typ + 2.0 * abs(20 * np.log10(r(tail) / r(head)))
        if best is None or score < best[0]:
            best = (score, s0)
    return make_loop(x, length_s, xfade_s, best[1] / SR)


def flatten_loop(x, win_s=1.0, amount=0.85):
    """Even out a recorded bed's slow level drift round the loop (circular RMS over win_s), so the
    designed motion is the only motion and the loop's two ends match."""
    n = len(x)
    w = int(win_s * SR)
    p = uniform_filter1d(x ** 2, w, mode="wrap")
    g = (np.mean(p) / (p + 1e-20)) ** (amount / 2)
    return x * uniform_filter1d(g, int(0.25 * SR), mode="wrap")


def _away_from_seam(rng, n, k, j, guard=0.05):
    """Event j of k spread round a loop of n samples, never within `guard` s of the joint."""
    gs = int(guard * SR)
    return gs + int((j + rng.uniform(0.05, 0.95)) * (n - 2 * gs) / k)


def _burn_loop(src, stem, L, xf, start, name, pop_rate, grain_rate, body_lp=800, body_hp=80, body_hp4=None):
    rng = rng_for("vox:" + name)
    bed = load(_conq(src, stem))
    bed = bp(bed, body_hp, body_lp, 4)  # the guide's 80-800 Hz breathing body (pops are counted on 2-5 kHz)
    bed = denoise(bed, 10)
    body = flatten_loop(make_loop_at_best(bed, L, xf, start))
    # the EQ first, then the envelope smoothed (a filter after it would put the ripple back)
    body = _loop_fx(lambda y: hp(shelf(peq(hp(y, 50, 4), 250, -3, 1.0), 7000, -6), 55, 8), body)
    body = smooth_transients(body, slow_s=0.15)
    # the envelope division leaves a little below 45 Hz
    body = _loop_fx(lambda y: hp(y, 60, 8), body)
    if body_hp4:  # round 2 (the torch): the breathing body held over 150 Hz, 4 poles (no low drone under the duel)
        body = _loop_fx(lambda y: hp(y, body_hp4, 4), body)
    n = len(body)
    t = np.arange(n) / SR
    breath = 10 ** ((3 * 0.6 * np.cos(2 * np.pi * qf(0.9, L) * t) + 3 * 0.4 * np.cos(2 * np.pi * qf(0.55, L) * t)) / 20)
    body = body * breath
    pops = _pop_pieces(src)
    pl = np.zeros(n)
    k = int(pop_rate * L)
    for j in range(k):
        p = pops[int(rng.integers(0, len(pops)))] * 10 ** (rng.uniform(-10, 0) / 20)
        _circ_add(pl, _away_from_seam(rng, n, k, j), p)
    gr = np.zeros(n)
    kg = int(grain_rate * L)
    for j in range(kg):
        nt = MAT["wood"]["notes"]["s"][int(rng.integers(0, 4))]
        g = grain("wood", "s", nt, rng, tick_db=0) * 10 ** (rng.uniform(-6, 0) / 20)
        _circ_add(gr, _away_from_seam(rng, n, kg, j), g)
    rms = lambda y: np.sqrt((y ** 2).mean()) + 1e-12
    x = body * 0.6 + pl / (np.abs(pl).max() + 1e-12) * rms(body) * (9.0 if not kg else 7.0)
    if kg:
        x += gr / (np.abs(gr).max() + 1e-12) * rms(body) * 7.0
    meta = {"pops": k, "pops_per_s": pop_rate, "grains": kg}
    x = crush_layer(x, 11025, 8, -24, loop=True, log=meta)
    x = _loop_fx(lambda y: hp(y, 70, 8), x)  # the 80 Hz body's envelope steps leave a little under 45 Hz
    return rotate_quiet(x, 7, w500=True), meta


def v_torch(src):
    """A torch on the wall: Nox_Sound's campfire bed kept only as a breathing body (round 2: 150-600 Hz,
    4-pole HP at 150, so several torches never make a low bed; AM 0.5-1.5 Hz, +-3 dB) and SKrafft's crackles cut into 3 ms pops (2-5 kHz), ~7 a second."""
    return _burn_loop(src, "brazier-loop-1", 10.0, 1.5, 0.3, "torch", 7.0, 0.0, body_lp=600, body_hp=150, body_hp4=150)


def v_wood_burn(src):
    """Burning wood: florianreichelt's fire as the breathing body, pops ~8 a second, and wood S
    grains about once a second (the char cracking)."""
    return _burn_loop(src, "hearth-loop-1", 16.0, 2.0, 0.5, "burn", 8.0, 1.2)


def droplet(rng, f_start, f_end, dur, decay):
    n = int((dur + decay * 3) * SR)
    t = np.arange(n) / SR
    s = np.clip(t / dur, 0, 1)
    f = f_start * (f_end / f_start) ** (0.5 - 0.5 * np.cos(np.pi * s))
    y = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-np.maximum(0, t - dur * 0.5) / decay)
    y *= np.minimum(1, t / 0.0008)
    return y


DROP_NOTES = ["F5", "G5", "A5", "C6", "D6", "F6", "G6", "A6"]


def v_fountain(src):
    """The fountain: Nox_Sound's stream kept only as a low burble (150-900 Hz, a slow 0.3 Hz
    motion), and droplets (a sine rising from one scale note to the next, 8-20 ms) 4-10 a second in
    a seeded pattern that never repeats inside the 20 s loop."""
    rng = rng_for("vox:fountain")
    L = 20.0
    x = load(_conq(src, "stream-loop-1"))
    x = bp(x, 150, 900, 4)
    bed = smooth_transients(flatten_loop(make_loop_at_best(x, L, 2.0, 1.0)), 0.003, 0.08)
    n = len(bed)
    t = np.arange(n) / SR
    bed = bed * 10 ** (2.5 * np.cos(2 * np.pi * qf(0.3, L) * t) / 20)
    dr = np.zeros(n)
    tt = 0.0
    k = 0
    while True:
        tt += rng.uniform(0.07, 0.2)
        if tt > L - 0.15:
            break
        a = int(rng.integers(0, len(DROP_NOTES) - 1))
        jump = 1 if rng.random() < 0.6 else 2
        b = min(len(DROP_NOTES) - 1, a + jump)
        d = droplet(rng, hz(DROP_NOTES[a]), hz(DROP_NOTES[b]), rng.uniform(0.008, 0.02), rng.uniform(0.01, 0.025))
        _circ_add(dr, int(tt * SR), d * 10 ** (rng.uniform(-12, 0) / 20))
        k += 1
    rms = lambda y: np.sqrt((y ** 2).mean()) + 1e-12
    y = bed + dr / (np.abs(dr).max() + 1e-12) * rms(bed) * 6.0
    meta = {"drops": k, "drops_per_s": round(k / L, 1)}
    y = _loop_fx(lambda z: shelf(hp(z, 80, 4), 7000, -6), y)
    y = crush_layer(y, 16000, 10, -22, loop=True, log=meta)
    return y, meta


def v_night(src):
    """The night court: felix.blume's wind kept only as a low tonal wind (120-900 Hz, two resonant
    peaks on D3 and A3, Q 6, +6 dB), moving slowly (0.07-0.15 Hz); nothing above 4 kHz."""
    L = 28.0
    x = load(_conq(src, "wind-open-1"))
    x = bp(x, 120, 900, 4)
    x = lp(x, 1500, 4)
    x = peq(peq(x, hz("D3"), 6, 6), hz("A3"), 6, 6)
    bed = flatten_loop(make_loop_at_best(x, L, 3.0, 0.5), 2.0, 0.7)
    n = len(bed)
    t = np.arange(n) / SR
    mv = 2.0 * np.cos(2 * np.pi * qf(0.107, L) * t) + 1.5 * np.cos(2 * np.pi * qf(0.071, L) * t)
    bed = bed * 10 ** (mv / 20)
    return bed, {"notes": ["D3", "A3"]}


def v_owl(src):
    """The far owl (Gerent's tawny hoots) kept natural: band 250-2500, LP 2.2 kHz, the court's far
    setting (RT60 0.6 s, wet -12 dB) in place of the old 1.6 s room."""
    out = []
    for i in (1, 2, 3):
        x = load(_conq(src, "owl-%d" % i))
        x = denoise(lp(bp(x, 250, 2500, 2), 2200, 2), 14)
        x = trim(x, tail_db=-50)
        # round 1: the recording's 250-600 Hz bed between the hoots gated 15 dB down (an expander on
        # the 20 ms envelope: open within 24 dB of the loudest hoot, 30 ms ramps), and the file ends on
        # the last hoot's own decay (cut at -30 dB, 60 ms fade) with the far court after it
        env = uniform_filter1d(np.abs(x), int(0.02 * SR))
        g = np.where(env >= env.max() * 10 ** (-24 / 20), 1.0, 10 ** (-15 / 20))
        g = uniform_filter1d(uniform_filter1d(g, int(0.03 * SR)), int(0.03 * SR))
        x = x * g
        y = cutoff(x, -30, 0.06)
        y = seal(court(y, -12, 0.6))
        out.append((y, {}))
    return out


# --- FOOTSTEPS AND CLOTH (5.10) --------------------------------------------------------------------
STEP_NOTES = ["A4", "C5", "D5"]


def v_steps(src):
    """A small tuned heel knock on stone: each CC0 step from its heel (its loudest transient), 120 ms
    of it decaying from 6 ms on (tau 12 ms: one knock, not a scrape), transient +9 dB, a stone S grain (A4/C5/D5 by take) 6 dB under it, a scuff 12 dB under."""
    out = []
    for i, x in enumerate(w_steps(src), 1):
        rng = rng_for("vox:step%d" % i)
        x = hp(x, 40, 4)
        env = env2ms(x)
        pk = int(np.argmax(env))
        if pk > int(0.03 * SR):  # the heel comes first: start at the main transient
            x = x[max(0, pk - int(0.004 * SR)):]
        x = first_audible_trim(x, -30)[: int(0.035 * SR)]  # round 1: the heel only (its first 35 ms)
        tt = np.arange(len(x)) / SR
        x = fade(x * np.exp(-np.maximum(0, tt - 0.004) / 0.008), 0.0003, 0.008)
        nt = STEP_NOTES[(i - 1) % 3]
        g = grain("stone", "s", nt, rng, tick_db=-14, dec_scale=3.0)
        sc = hann_burst(0.02, rng, band=(1000, 3000))
        y = at(0.1, (0, nrm(x) * 0.5), (0, nrm(g) * 10 ** (-1 / 20)), (0.008, sc * 10 ** (-16 / 20)))  # the stone grain level with the heel
        y = shaper(y, 2.0, -3.0, 0.03, onsets=[0.0])  # the heel first: +2 dB over its first 3 ms
        meta = {"notes": [nt]}
        y = finish(y, "step", cap_s=0.215, log=meta, cut=(-40, 0.03), hp=170 if i == 4 else 140, bite=(1500, 3000, 0), sat=(6, 0.03), wet=-24)  # +6 dB into tanh: the heel's spike rounded (crest)
        out.append((y, meta))
    return out


def v_robe(src):
    """The robe: the CC0 cloth (HP 250, LP 7 kHz), shaped into a single arc (a 15-60 ms swell, 50-65 ms of rise, to its
    loudest moment, then a designed fall), no second bump; "sudden" adds a 1 ms snap tick."""
    raw = w_robe(src)
    out = {}
    for kind, xs in raw.items():
        lst = []
        for i, x in enumerate(xs, 1):
            rng = rng_for("vox:robe:%s%d" % (kind, i))
            x = smooth_transients(lp(hp(x, 250, 4), 7000, 4), 0.002, 0.15, loop=False, floor=1e-3)
            env = env2ms(x)
            pk = int(np.argmax(uniform_filter1d(env, int(0.03 * SR))))
            rise = rng.uniform(0.055, 0.068) if kind != "sudden" else rng.uniform(0.05, 0.058)
            a0 = max(0, pk - int(rise * SR))
            seg = x[a0:]
            nr = pk - a0
            t = np.arange(len(seg)) / SR
            w = np.ones(len(seg))
            w[:nr] = np.sin(np.linspace(0, np.pi / 2, max(1, nr))) ** 2
            fall = 0.022 if kind != "sudden" else 0.014
            w[nr:] = np.exp(-(t[nr:] - t[nr]) / fall)
            y = seg * w
            parts = [(0, nrm(y))]
            if kind == "sudden":
                parts.append((nr / SR, hann_burst(0.001, rng, band=(2000, 6000)) * 0.45))
            y = at(0.1, *parts)
            y = finish(y, "cloth", cap_s=0.44 if kind != "sudden" else 0.34, cut=(-30, 0.04), tail_max=0.135)
            lst.append((y, {}))
        out[kind] = lst
    return out


BODY_OVER_DB = 2.0
STAB_LV = (0.75, 0.45, 0.55)
BONE_FM = (0.006, 0.7)
SEVER_FM = (0.033, 0.9)


# --- BODY (5.9) --------------------------------------------------------------------------------
FLESH_NOTES = {1: ("F2", "C3"), 2: ("G2", "D3"), 3: ("D2", "A2")}


def v_flesh_hit(i):
    """A heavy padded blow on a figure made of pieces: a flesh L grain with an M and an S grain over it
    (F2/C3/G3 by take), a short padded thump (noise 250-900 Hz, 1 ms rise, 20 dB down in 50 ms: the weight,
    where the ear and the loudness meter feel it, not under 200 Hz), a 3 ms knock (LP 2 kHz), the
    robe's muted slap (1.5-4 kHz, 15 ms, -10 dB); transient +6, sustain -3 after 60 ms. Round 1: the
    loudness comes from this body, not from a limiter. The runtime adds the flesh chunks for the voxels
    actually freed."""
    rng = rng_for("vox:flesh%d" % i)
    l, m = FLESH_NOTES[i]
    sn = step(m, 3)  # the S grain a fourth/fifth above the M: G3/A3/F3
    gl = grain("flesh", "l", l, rng)
    gm = grain("flesh", "m", m, rng)
    gs = grain("flesh", "s", sn, rng)
    tt = np.arange(int(0.06 * SR)) / SR
    # round 2: the noise thump (22 ms decay) read as a trimmed recording: now 7 ms, under the grains, and
    # the flesh grains (each a padded slap with a short thump of its own) and a 3 ms knock carry the blow
    thump = bp(rng.standard_normal(len(tt)), 250, 900, 2) * np.exp(-tt / 0.007) * np.minimum(1, tt / 0.001)
    knock = hann_burst(0.003, rng, lpf=2000, decay_s=0.004)
    slap = hann_burst(0.015, rng, band=(1500, 4000))
    # the grains start 0 / 6 / 13 ms apart (round 2: pieces, not one lump; round 1 had 0 / 1.5 / 3)
    x = at(0.2, (0, nrm(gl) * 0.8), (0.006, nrm(gm) * 0.7), (0.013, nrm(gs) * 0.6), (0, nrm(thump) * 0.35), (0, knock * 0.5),
           (0.001, slap * 10 ** (-10 / 20) * 0.7))
    x = shaper(x, 8.0, -8.0, 0.04, onsets=[0.0])  # the guide's transient +8, sustain -8 after 40 ms
    meta = {"notes": [l, m, sn], "design_ons": [0.0, 0.006, 0.013]}
    x = finish(x, "body", cap_s=0.30, log=meta, cut=(-24, 0.04), hp8=70, sat=(5, 0.05), crush=(8000, 8, -21, 0.10),
               wet=-25)  # round 2: less room (its -30..-40 dB tail read as a recording's)
    x = tame_first(x, BODY_OVER_DB)  # round 2: the layers' common first spike at most 2 dB over the pieces after it
    return x, meta


def _crunch_times(take):
    """Wrecksmith's crunch: the same RNG sequence as wreck_blow("crunch") gives its crack times."""
    rng = rng_for("blow:%s:%d" % ("crunch", take))
    n = int(SR * BLOWS_LEN["crunch"])
    rng.uniform(-1, 1, n)
    rng.uniform(20, 34), rng.uniform(0, 2 * np.pi)
    cracks, tc = [], 0.004
    for _ in range(rng.integers(4, 8)):
        cracks.append((tc, rng.uniform(0.0025, 0.005), rng.uniform(0.55, 1.0) * np.exp(-tc * 8)))
        tc += rng.uniform(0.008, 0.03)
    return cracks


def v_bone_crack(i):
    """Bones snap in tuned dry clicks: Wrecksmith's crunch kept as its crack timing, each crack now a
    bone grain (S/M, tick 0 dB) 12-25 ms apart, over a flesh M grain."""
    rng = rng_for("vox:bone%d" % i)
    cracks = _crunch_times(i)
    ts, tt = [], 0.0
    for k in range(min(6, max(3, len(cracks)))):
        ts.append(tt)
        gap = cracks[k][0] - cracks[k - 1][0] if 0 < k < len(cracks) else 0.018
        tt += float(np.clip(gap, 0.012, 0.025))
    parts, used = [], []
    for k, t0 in enumerate(ts):
        sz = "m" if k < 2 else "s"
        nt = step(MAT["bone"]["notes"][sz][int(rng.integers(0, 3))], TAKE_SHIFT[i])
        g = grain("bone", sz, nt, rng, tick_db=0)
        parts.append((t0, nrm(g) * cracks[min(k, len(cracks) - 1)][2]))
        used.append(nt)
    fm = grain("flesh", "m", step("C3", TAKE_SHIFT[i]), rng)
    parts.append((BONE_FM[0], nrm(fm) * BONE_FM[1]))
    x = at(0.2, *parts)
    meta = {"N": len(ts), "notes": used, "design_ons": list(ts)}
    x = finish(x, "body", cap_s=0.34, log=meta, mud=(200, -6, 1.0), cut=(-24, 0.035), tail_max=0.28)
    x = tame_first(x, BODY_OVER_DB)  # round 2: the layers' common first spike at most 2 dB over the pieces after it
    return x, meta


def v_sever(i):
    """A limb taken off: the chop (a 2 ms bright tick, a wood-like M knock on bone notes, a 30 ms
    slice swish at 3-6 kHz, Wrecksmith's chop thwack 6 dB under), then two bone grains and a flesh M
    grain baked in (the rest of the flesh + bone burst plays at runtime, after hitstop)."""
    rng = rng_for("vox:sever%d" % i)
    nt = step("G4", TAKE_SHIFT[i])
    knock = grain("wood", "m", nt, rng, tick_db=0)
    tick = hann_burst(0.002, rng, band=(3000, 8000))
    sw = hann_burst(0.03, rng, band=(3000, 6000))
    th = wreck_blow("chop", i)[: int(0.05 * SR)]
    th = fade(bp(th, 600, 2500, 2), 0.0003, 0.02)
    b1 = grain("bone", "m", step("A4", TAKE_SHIFT[i]), rng, tick_db=0)
    b2 = grain("bone", "s", step("D5", TAKE_SHIFT[i]), rng, tick_db=0)
    fm = grain("flesh", "m", step("C3", TAKE_SHIFT[i]), rng)
    bright = {1: 0.6, 2: 1.0, 3: 0.6}[i]
    x = at(0.2, (0, tick * 0.45 * bright), (0, nrm(knock) * 0.6), (0, sw * 0.3 * bright), (0, nrm(th) * 0.45),
           (0.024, nrm(b1) * 1.0), (0.042, nrm(b2) * 0.8), (SEVER_FM[0], nrm(fm) * SEVER_FM[1]))
    meta = {"N": 2, "notes": [nt, step("A4", TAKE_SHIFT[i]), step("D5", TAKE_SHIFT[i])], "design_ons": [0.0, 0.024, 0.042]}
    x = finish(x, "body", cap_s=0.44, log=meta, sat=(5, 0.05), hp8=80)
    return x, meta


def v_cut(i):
    """A cut: Wrecksmith's slash as a 40 ms slice swish, a flesh S grain, a bone S tick 10 dB under."""
    rng = rng_for("vox:cut%d" % i)
    sl = wreck_blow("slash", i)[int(0.002 * SR): int(0.042 * SR)]  # from its full level: Wrecksmith's 2 ms ramp is the soft part
    sl = sl * np.cos(np.linspace(0, np.pi / 2, len(sl))) ** 1.5
    fs = grain("flesh", "s", step("G3", TAKE_SHIFT[i]), rng)
    bt = grain("bone", "s", step("D5", TAKE_SHIFT[i]), rng, tick_db=0)
    x = at(0.12, (0, nrm(sl) * 0.9), (0.004, nrm(fs) * 0.55), (0, nrm(bt) * 10 ** (-10 / 20)))
    meta = {"notes": [step("G3", TAKE_SHIFT[i])]}
    x = finish(x, "body", cap_s=0.29, log=meta, shelf=(9000, -6), bite=(1500, 4000, 6 if i == 1 else 4))
    x = tame_first(x, BODY_OVER_DB)  # round 2: the layers' common first spike at most 2 dB over the pieces after it
    return x, meta


def v_stab(i):
    """A stab: a 2 ms tick, a narrow flesh M grain, a short push (Wrecksmith's stab push, 300-900 Hz,
    40 ms)."""
    rng = rng_for("vox:stab%d" % i)
    # round 2: the push 22 ms (was 40: a smooth noise swell that read as a recording), a flesh S grain
    # 9 ms on (the blade going in: a second piece) and a 3 ms knock
    npu = int(0.022 * SR)
    push = wreck_blow("stab", i)[:npu]
    push = bp(push, 300, 900, 2) * np.sin(np.linspace(0, np.pi, npu)) ** 0.5
    tick = hann_burst(0.002, rng, band=(2000, 6000))
    knock = hann_burst(0.003, rng, lpf=2000, decay_s=0.004)
    fm = grain("flesh", "m", step("C3", TAKE_SHIFT[i]), rng, dec_scale=0.8)
    fs = grain("flesh", "s", step("G3", TAKE_SHIFT[i]), rng)
    bt = grain("bone", "s", step("C5", TAKE_SHIFT[i]), rng, tick_db=0)
    x = at(0.15, (0, tick * 0.6), (0.0015, nrm(fm) * STAB_LV[0]), (0, knock * 0.4), (0.002, nrm(push) * 0.4),
           (0.004, nrm(bt) * STAB_LV[1]), (0.010, nrm(fs) * STAB_LV[2]))
    meta = {"notes": [step("C3", TAKE_SHIFT[i])]}
    x = finish(x, "body", cap_s=0.44, log=meta, sat=(5, 0.05), hp8=62, wet=-23)  # round 2: less room
    x = tame_first(x, BODY_OVER_DB)  # round 2: the layers' common first spike at most 2 dB over the pieces after it
    return x, meta


# --- THE GRAIN BANK (3.5) ------------------------------------------------------------------------
def v_grain_bank():
    """7 materials x 3 sizes x 4 takes at each set's render note; takes differ by excitation seed.
    No room on these (the game's chunk bus has the matching court)."""
    out = []
    for mat in ["stone", "marble", "wood", "ice", "bone", "flesh", "ward"]:
        for sz in ["s", "m", "l"]:
            for k in range(1, 5):
                rng = rng_for("vox:grain:%s:%s:%d" % (mat, sz, k))
                g = grain(mat, sz, MAT[mat]["render"][sz], rng)
                tuned_c, how = grain.last[2], grain.last[3]
                g = np.concatenate([g, np.zeros(int(0.005 * SR))])
                out.append(("chunk_%s_%s_%d" % (mat, sz, k), mat, sz, g,
                            {"notes": [MAT[mat]["render"][sz]], "tuned_c": tuned_c, "tuned_on": how}))
    return out

# =============================================================================================
# BUILD, MEASURE (section 7), REPORT (section 6), CHUNK DATA, REELS
# =============================================================================================
LOOPS = {"cast_draw_core", "cast_draw_shimmer", "cast_draw_air", "cast_ward_hum", "world_torch", "world_fountain",
         "world_night_bed", "world_wood_burn"}


def build(src, only=None):
    os.makedirs(OUT, exist_ok=True)
    made = []  # (file, category, loop, samples, meta)

    pending = {}  # one-shots wait for the other takes of their event: every take is levelled to one loudness

    def put(name, cat, xm, loop=False):
        if only and not any(o in name for o in only):
            return
        x, meta = xm() if callable(xm) else xm
        if not loop:
            pending.setdefault(cat, []).append((len(made), name, x, meta))
            made.append(None)
            return
        y = level(x, TARGET[cat], loop, log=meta)
        write(len(made), name, cat, loop, y, meta, append=True)

    def write(idx, name, cat, loop, y, meta, append=False):
        y = np.clip(y, -1, 1)
        path = os.path.join(OUT, name + ".wav")
        sf.write(path, y, SR, subtype="PCM_16")
        row = (os.path.basename(path), cat, loop, y, meta)
        if append:
            made.append(row)
        else:
            made[idx] = row

    def one(cat, x, meta, target):
        y = level(x, target, False, hp_after_limit=(cat == "world_column_crash" or cat.startswith("body_")), log=meta)
        if "post_level" in meta:  # a layer set re the levelled impact's peak (the crash's settle knocks)
            st = meta["post_level"][1]
            ipk = np.abs(y[: int(0.02 * SR)]).max()
            y = seal(cutoff(mix((0, y), (0, st * ipk)), -200, 0.03, 1.47))
        if cat.startswith("body_"):  # round 2: nothing under 45 Hz, as the very last stage (after the room and limiter)
            y = seal(hp_zp(y, 55, 8)[: len(y) - int(0.005 * SR)])
            if true_peak_db(y) > CEILING_DBTP:
                y = y * 10 ** ((CEILING_DBTP - 0.05 - true_peak_db(y)) / 20)
        return y

    def flush():
        """Round 2 (section 2.11, no lazy variation): the takes of one event are levelled together. Each is
        levelled to the event's target (limiter at most MAX_GR_DB); where one take falls short, every take is
        levelled again to what that take reaches, then trimmed by plain gain to the quietest take's LUFS-M, so
        a random pick never jumps in loudness (spread <= 0.1 LU)."""
        for cat, takes in pending.items():
            ys = [one(cat, x, dict(meta), TARGET[cat]) for _, _, x, meta in takes]
            got = [lufs_m_max(y) for y in ys]
            common = min(got)
            out = []
            for (idx, name, x, meta), y, g in zip(takes, ys, got):
                if g > common + 0.05:
                    y = one(cat, x, meta, common)
                else:
                    y = one(cat, x, meta, TARGET[cat])
                out.append((idx, name, x, meta, y))
            got = [lufs_m_max(y) for *_, y in out]
            common = min(got)
            for (idx, name, x, meta, y), g in zip(out, got):
                y = y * 10 ** ((common - g) / 20)
                meta.pop("post_level", None)
                meta["lufs_short_db"] = round(float(TARGET[cat] - lufs_m_max(y)), 2)
                meta["event_lufs"] = round(float(common), 2)
                write(idx, name, cat, False, y, meta)

    def lazy(fn, *a):
        return lambda: fn(*a)

    # casting (ours), in the old order (the reels keep it)
    put("cast_draw_core_loop", "cast_draw_core", lazy(v_draw_core), loop=True)
    put("cast_draw_shimmer_loop", "cast_draw_shimmer", lazy(v_draw_shimmer), loop=True)
    put("cast_draw_air_loop", "cast_draw_air", lazy(v_draw_air), loop=True)
    for i in range(1, 9):
        put("cast_spark_%d" % i, "cast_spark", lazy(v_spark, i))
    for i in range(1, 4):
        put("cast_lock_%d" % i, "cast_lock", lazy(v_lock, i))
        put("cast_cancel_%d" % i, "cast_cancel", lazy(v_cancel, i))
        put("cast_misfire_%d" % i, "cast_misfire", lazy(v_misfire, i))
        put("cast_ward_crack_%d" % i, "cast_ward_crack", lazy(v_ward_crack, i))
    for i in (1, 2):
        put("cast_perfect_bell_%d" % i, "cast_perfect_bell", lazy(v_bell, i))
        put("cast_placeholder_cast_%d" % i, "cast_placeholder_cast", lazy(v_ph_cast, i))
        put("cast_placeholder_impact_%d" % i, "cast_placeholder_impact", lazy(v_ph_impact, i))
    put("cast_ward_hum_loop", "cast_ward_hum", lazy(v_ward_hum), loop=True)

    # world (CC0 recordings as raw material)
    if not only or any("step" in o for o in only):
        for i, xm in enumerate(v_steps(src), 1):
            put("world_step_stone_%02d" % i, "world_step_stone", xm)
    if not only or any("robe" in o for o in only):
        for kind, xs in v_robe(src).items():
            for i, xm in enumerate(xs, 1):
                put("world_robe_%s_%d" % (kind, i), "world_robe_" + kind, xm)
    put("world_torch_loop", "world_torch", lazy(v_torch, src), loop=True)
    put("world_fountain_loop", "world_fountain", lazy(v_fountain, src), loop=True)
    put("world_night_bed_loop", "world_night_bed", lazy(v_night, src), loop=True)
    if not only or any("owl" in o for o in only):
        for i, xm in enumerate(v_owl(src), 1):
            put("world_owl_far_%d" % i, "world_owl_far", xm)
    for i in (1, 2, 3):
        put("world_column_crack_%d" % i, "world_column_crack", lazy(v_column_crack, src, i))
    for i in (1, 2):
        put("world_column_groan_%d" % i, "world_column_groan", lazy(v_column_groan, src, i))
    for i in (1, 2):
        put("world_column_crash_%d" % i, "world_column_crash", lazy(v_column_crash, src, i))
    for i in (1, 2, 3):
        put("world_rubble_%d" % i, "world_rubble", lazy(v_rubble, src, i))
    if not only or any("wood" in o for o in only):
        for i, xm in enumerate(v_wood_hits(src), 1):
            put("world_wood_hit_%d" % i, "world_wood_hit", xm)
    put("world_wood_burn_loop", "world_wood_burn", lazy(v_wood_burn, src), loop=True)

    # body (synthesis after Wrecksmith's blows)
    for i in (1, 2, 3):
        put("body_flesh_hit_%d" % i, "body_flesh_hit", lazy(v_flesh_hit, i))
        put("body_bone_crack_%d" % i, "body_bone_crack", lazy(v_bone_crack, i))
        put("body_sever_%d" % i, "body_sever", lazy(v_sever, i))
        put("body_cut_%d" % i, "body_cut", lazy(v_cut, i))
        put("body_stab_%d" % i, "body_stab", lazy(v_stab, i))

    flush()

    # the grain bank (new files): written at their peak level, not levelled
    if not only or any("chunk" in o for o in only):
        for name, mat, sz, g, meta in v_grain_bank():
            sf.write(os.path.join(OUT, name + ".wav"), g, SR, subtype="PCM_16")
            meta.update({"mat": mat, "size": sz})
            made.append((name + ".wav", "chunk", False, g, meta))
    return made


# --- the critic's numbers (section 6) ----------------------------------------------------------
T6 = {
    "world_column_crack": dict(att=3, tail=(250, 600), cap=1000, crest=(18, 26), cent=(900, 2200), bands={"lt200": -6, "gt8k": -18}, ons=("frac", 0.7, 6, 0.3)),
    "world_column_crash": dict(att=4, tail=(500, 900), cap=1500, crest=(16, 24), cent=(500, 1500), bands={"gt8k": -18}, low_gone=0.4, ons=("min", 12, 0.6)),
    "world_column_groan": dict(swell=(200, 600), tail=(0, 400), cap=2000, crest=(14, 22), cent=(400, 1200), bands={"gt8k": -20}, ratchet=12),
    "world_rubble": dict(att=3, tail=(300, 700), cap=1000, crest=(18, 26), cent=(900, 2500), bands={"lt200": -8}, ons=("range", 6, 14)),
    "world_wood_hit": dict(att=2, tail=(150, 400), cap=700, crest=(18, 24), cent=(700, 1800), bands={"lt200": -8, "gt8k": -18}, ons=("break", 5)),
    "body_flesh_hit": dict(att=4, tail=(120, 300), cap=350, crest=(14, 22), cent=(300, 900), bands={"lt200": -3}, ons=("min", 1, None)),
    "body_bone_crack": dict(att=2, tail=(120, 300), cap=350, crest=(16, 24), cent=(900, 2500), bands={"lt200": -6}, ons=("min", 3, None)),
    "body_sever": dict(att=3, tail=(150, 350), cap=450, crest=(16, 24), cent=(600, 1800), bands={"lt200": -5}, ons=("min", 2, None)),
    "body_stab": dict(att=3, tail=(150, 350), cap=450, crest=(16, 24), cent=(600, 1800), bands={"lt200": -5}),
    "body_cut": dict(att=2, tail=(100, 250), cap=300, crest=(18, 24), cent=(1000, 2500), bands={"gt8k": -16}),
    "world_step_stone": dict(att=3, tail=(80, 180), cap=220, crest=(16, 22), cent=(500, 1400), bands={"lt200": -6}, ons=("range", 1, 2)),
    "world_robe": dict(swell=(15, 60), tail=(0, 150), cap=450, crest=(14, 22), cent=(600, 2000), bands={"gt8k": -18, "lt200": -8}),
    "cast_spark": dict(att=1, tail=(0, 40), cap=60, crest=(18, 26), cent=(3000, 6000), bands={"gt8k": -10}, ons=("range", 1, 1), pitch=10),
    "cast_lock": dict(att=2, tail=(150, 300), cap=400, crest=(16, 24), cent=(900, 2500), pitch=10, ons=("range", 1, 1)),
    "cast_cancel": dict(att=3, tail=(200, 400), cap=450, crest=(16, 24), cent=(1000, 3000), ons=("range", 3, 5), falling=True),
    "cast_misfire": dict(first_onset=10, tail=(200, 450), cap=600, crest=(16, 26), cent=(700, 2000), ons=("range", 5, 9), off_scale=50),
    "cast_perfect_bell": dict(att=3, tail=(900, 1600), cap=1900, crest=(12, 20), cent=(700, 1800), pitch=10, ons=("range", 1, 1)),
    "cast_ward_crack": dict(att=1.5, tail=(300, 700), cap=900, crest=(18, 26), cent=(1500, 3500), bands={"lt200": -12}, ons=("frac", 0.5, 1, None)),
    "cast_placeholder_impact": dict(att=4, cap=1000, cent=(400, 99999)),
    "cast_placeholder_cast": dict(att=4, cap=700, cent=(600, 2500)),  # derived: 5.1 "school casts" (no table row)
    "loop_tonal": dict(seam=True, pitch=10),
    "loop_air": dict(seam=True),
    "world_night_bed": dict(seam=True, bands={"gt4k": -30}),
    "loop_fire": dict(seam=True, crest_min=14, cent=(500, 1800), bands={"gt6k": -20}, rate=(3, 12)),
    "world_fountain": dict(seam=True, crest_min=14, cent=(500, 1800), bands={"gt6k": -20}, rate=(4, 10)),
    "world_owl_far": dict(),
    "chunk": dict(att=1, len=(50, 600), crest_min=14, pitch=10, peak=True),
}


def row_of(fname, cat):
    if cat == "chunk":
        return "chunk"
    if cat.startswith("world_robe"):
        return "world_robe"
    if cat in ("cast_draw_core", "cast_ward_hum"):
        return "loop_tonal"
    if cat in ("cast_draw_shimmer", "cast_draw_air"):
        return "loop_air"
    if cat in ("world_torch", "world_wood_burn"):
        return "loop_fire"
    return cat


def measure(x, loop=False, design_ons=None):
    n = len(x)
    env = env2ms(x)
    pk = env.max() + 1e-12
    ipk = int(np.argmax(env))
    i10 = int(np.argmax(env >= 0.1 * pk))
    j = i10
    while j < n - 1 and not (env[j] >= 0.5 * pk and env[j] >= env[j - 1] and env[j] >= env[j + 1]):
        j += 1
    above = np.nonzero(env >= pk * 0.01)[0]
    a = max(0, ipk - int(0.05 * SR))
    b = min(n, ipk + int(0.25 * SR))
    xpk = np.abs(x).max() + 1e-12
    crest = 20 * np.log10(xpk / (np.sqrt((x[a:b] ** 2).mean()) + 1e-12))
    f, tt, S = signal.spectrogram(x, SR, nperseg=min(1024, n), noverlap=min(1024, n) * 3 // 4, window="hann")
    P = S.sum(axis=1)
    tot = P.sum() + 1e-20
    def sh(lo, hi):
        m = (f >= lo) & (f < hi)
        return 10 * np.log10(P[m].sum() / tot + 1e-20)
    ons = detect_onsets(x)
    # below 45 Hz needs finer bins than 43 Hz: 16384-sample Hann frames (75% overlap); a short file sits
    # in the middle half of one frame zero-padded around it (so the window never eats its attack)
    if n <= 16384:
        nf = int(2 ** np.ceil(np.log2(max(32768, 2 * n))))
        padl = (nf - n) // 2
        fr8 = np.concatenate([np.zeros(padl), x, np.zeros(nf - n - padl)])[None, :]
    else:
        nf = 16384
        xx = np.concatenate([np.zeros(nf // 2), x, np.zeros(nf // 2)])
        fr8 = np.lib.stride_tricks.sliding_window_view(xx, nf)[:: nf // 4]
    P8 = (np.abs(np.fft.rfft(fr8 * np.hanning(nf), axis=1)) ** 2).sum(axis=0)
    f8 = np.fft.rfftfreq(nf, 1 / SR)
    lt45 = 10 * np.log10(P8[f8 < 45].sum() / (P8.sum() + 1e-20) + 1e-20)
    # round 1: the 10 ms RMS envelope 100 ms after its peak (re the peak); the 20th percentile of the
    # 2 ms envelope over the first 350 ms (the whole ratchet for the groan) re the peak (gap darkness);
    # the share of onsets with another onset 15-20 ms after them (a room flam)
    k10 = int(0.01 * SR)
    e10 = np.sqrt(np.convolve(x ** 2, np.ones(k10) / k10, "same"))
    e10 = 20 * np.log10(e10 / (e10.max() + 1e-12) + 1e-9)
    ip10 = int(np.argmax(e10))
    env100 = e10[ip10 + int(0.1 * SR)] if ip10 + int(0.1 * SR) < n else -99.0
    edb = 20 * np.log10(env / pk + 1e-12)
    g_end = int((0.35 if n < 1.2 * SR else 1.6) * SR)
    gap_p20 = float(np.percentile(edb[: max(1, min(n, g_end))], 20))
    ons_a = np.array(detect_onsets(x))
    des = np.array(design_ons if design_ons is not None else [])
    def _room_echo(b):  # an onset that no designed event explains
        return not len(des) or np.abs(des - b).min() > 0.004
    flam = (sum(1 for o in ons_a if any(_room_echo(b) for b in ons_a[(ons_a - o >= 0.015) & (ons_a - o <= 0.020)]))
            / len(ons_a)) if len(ons_a) else 0.0
    d = dict(dur=n / SR * 1000, att=(j - i10) / SR * 1000, env100=env100, gap_p20=gap_p20, flam=flam, tail=(above[-1] - ipk) / SR * 1000, pk_ms=ipk / SR * 1000,
             crest=crest, cent=(f * P).sum() / tot, lt45=lt45, lt120=sh(0, 120), lt200=sh(0, 200),
             mid=sh(200, 2000), hi=sh(2000, 8000), gt4k=sh(4000, 30000), gt6k=sh(6000, 30000), gt8k=sh(8000, 30000),
             gt10k=sh(10000, 30000), ons=ons, n_ons=len(ons),
             lufs=lufs_i(x, True) if loop else lufs_m_max(x), tp=true_peak_db(x),
             first_ms=int(np.argmax(np.abs(x) >= xpk * 0.01)) / SR * 1000,
             last5=20 * np.log10(np.abs(x[-int(0.005 * SR):]).max() + 1e-12),
             peak_dbfs=20 * np.log10(xpk))
    # below 120 Hz after the impact (for the crash): the band (8-pole zero-phase low-pass at 120 Hz, 10 ms
    # RMS) from 400 ms after the loudest moment on, re the band's loudest 10 ms. Round 1: not a 1024-point
    # spectrogram's bins, whose Hann leakage from each later 800 Hz settle knock read as "-32 dB under 120 Hz".
    ylo = signal.sosfiltfilt(signal.butter(8, 120, "low", fs=SR, output="sos"), x)
    elo = np.sqrt(np.convolve(ylo ** 2, np.ones(441) / 441, "same"))
    imp = int(np.argmax(env))
    late = elo[imp + int(0.4 * SR):]
    d["low_late_db"] = 20 * np.log10((late.max() if len(late) else 0) / (elo.max() + 1e-20) + 1e-20)
    if loop:
        r = lambda y: np.sqrt((y ** 2).mean()) + 1e-12
        k20, k500 = int(0.02 * SR), int(0.5 * SR)
        d["seam_20ms_db"] = 20 * np.log10(r(x[-k20:]) / r(x[:k20]))
        dx = np.abs(np.diff(x))
        snd = np.abs(x[1:]) > np.abs(x).max() * 1e-3  # median over where the loop sounds (a sparse loop is mostly silence)
        d["seam_jump_x"] = abs(x[0] - x[-1]) / (np.median(dx[snd]) + 1.0 / 32768)
        d["seam_500ms_db"] = 20 * np.log10(r(x[-k500:]) / r(x[:k500]))
        d["rate_per_s"] = len(ons) / (n / SR)
        # fire pops: the 2-5 kHz band only, within 24 dB of the loudest (the pops are placed 0..-10 dB; under
        # -24 dB the counter only follows the crush layer's 2-5 kHz grain riding the body)
        d["pop_rate_per_s"] = len(detect_onsets(bp(x, 2000, 5000, 4), floor_db=24.0)) / (n / SR)
    return d


def pitch_checks(x, notes, tol, offset_c=0.0, onset=0.0):
    """Each declared note: its measured peak (16384-sample FFT from the onset) within tol cents."""
    a0 = int(onset * SR)
    seg = x[a0:a0 + 16384]
    res = []
    for nt in notes:
        c0 = 0.0
        if nt.endswith("+50c"):
            nt, c0 = nt[:-4], 50.0
        f = hz(nt, c0)
        pf = peak_freq_near(seg, f, 60)
        if pf is None:
            res.append((nt, None))
        else:
            res.append((nt, 1200 * np.log2(pf / f)))
    return res


SINGLE_HITS = {"body_flesh_hit", "body_sever", "body_stab", "body_cut", "world_wood_hit", "world_step_stone"}
BURSTS = {"world_column_crack", "world_column_crash", "world_rubble", "body_bone_crack", "world_column_groan", "cast_misfire",
          "cast_ward_crack"}


def check(fname, cat, loop, x, meta, d):
    row = row_of(fname, cat)
    T = T6.get(row, {})
    out = []  # (label, value str, ok)
    def add(lbl, val, ok):
        out.append((lbl, val, bool(ok)))
    if "att" in T:
        add("att", "%.1f" % d["att"], d["att"] <= T["att"])
    if "swell" in T:
        lo, hi = T["swell"]
        add("swell", "%.0f" % d["att"], lo <= d["att"] <= hi)
    if "first_onset" in T:
        fo = d["ons"][0] * 1000 if d["ons"] else 999
        add("1st onset", "%.1f" % fo, fo <= T["first_onset"])
    if "tail" in T:
        lo, hi = T["tail"]
        add("tail", "%.0f" % d["tail"], lo <= d["tail"] <= hi)
    if "cap" in T:
        cap = T["cap"] if not fname.startswith("world_robe_sudden") else 350
        add("len", "%.0f" % d["dur"], d["dur"] <= cap)
    if "len" in T:
        add("len", "%.0f" % d["dur"], T["len"][0] <= d["dur"] <= T["len"][1])
    if "crest" in T:
        lo, hi = T["crest"]
        add("crest", "%.1f" % d["crest"], lo <= d["crest"] <= hi)
    if "crest_min" in T:
        add("crest", "%.1f" % d["crest"], d["crest"] >= T["crest_min"])
    if "cent" in T:
        lo, hi = T["cent"]
        add("cent", "%.0f" % d["cent"], lo <= d["cent"] <= hi)
    for k, v in T.get("bands", {}).items():
        add(k, "%.1f" % d[k], d[k] <= v)
    if "low_gone" in T:
        add("<120 @+400ms", "%.0f" % d["low_late_db"], d["low_late_db"] <= -40)
    ons = T.get("ons")
    N = meta.get("N")
    if ons:
        kind = ons[0]
        if kind == "frac":
            win = ons[3]
            cnt = len([o for o in d["ons"] if win is None or o <= win])
            need = max(ons[2], int(np.ceil(ons[1] * (N or 0))))
            add("onsets", "%d/N%s" % (cnt, N), cnt >= need)
        elif kind == "min":
            win = ons[2]
            cnt = len([o for o in d["ons"] if win is None or o <= win])
            add("onsets", "%d" % cnt + ("" if N is None else "/N%d" % N), cnt >= ons[1])
        elif kind == "range":
            add("onsets", "%d" % d["n_ons"] + ("" if N is None else "/N%d" % N), ons[1] <= d["n_ons"] <= ons[2])
        elif kind == "break":
            if "N" in meta:  # round 2: every wood take has splinters; the break take is the one with a burst
                add("onsets", "%d" % d["n_ons"], d["n_ons"] >= ons[1])
    if T.get("ratchet") and "ratchet_end" in meta:
        e = meta["ratchet_end"]
        cnt = len([o for o in d["ons"] if e - 0.5 <= o <= e])
        add("ratchet/s", "%d" % (cnt * 2), cnt * 2 >= T["ratchet"])
    if "rate" in T:
        lo, hi = T["rate"]
        v = d["pop_rate_per_s"] if row == "loop_fire" else d["rate_per_s"]
        add("pops/s (2-5k)" if row == "loop_fire" else "events/s", "%.1f" % v, lo <= v <= hi)
    if T.get("seam"):
        add("seam 20ms", "%+.1f" % d["seam_20ms_db"], abs(d["seam_20ms_db"]) <= 1.5)
        add("seam jump", "%.1fx" % d["seam_jump_x"], d["seam_jump_x"] <= 3)
        add("seam 500ms", "%+.1f" % d["seam_500ms_db"], abs(d["seam_500ms_db"]) <= 3)
    if cat == "chunk" and meta["mat"] == "flesh":
        pass  # round 2: flesh carries no pitch (a padded slap over a 2.5-period thump): exempt from the +-10 c rule
    elif cat == "chunk":
        tg = hz(meta["notes"][0])
        ct, cb, cm = grain_cents(x, tg)
        f3 = lambda c: "?" if c is None else "%+.0f" % c
        add("f0 c tail/body/mean", "%s %s/%s/%s" % (meta["notes"][0], f3(ct), f3(cb), f3(cm)),
            cm is not None and abs(cm) <= 10 and ct is not None and abs(ct) <= 50 and (cb is None or abs(cb) <= 50))
        dm = dominant_freq(x)
        add("loudest", "%.0f Hz" % dm, dm >= tg * 2 ** (-25 / 1200))
    elif T.get("pitch") and meta.get("notes"):
        tol = T["pitch"] if cat != "chunk" else 10
        on = d["ons"][0] if (d["ons"] and not loop) else 0.0
        res = pitch_checks(x, meta["notes"], tol, onset=max(0.0, on - 0.002) if not loop else 0.0)
        worst = max([abs(c) if c is not None else 999 for _, c in res])
        add("pitch c", ",".join("%s%s" % (nt, "?" if c is None else "%+.0f" % c) for nt, c in res), worst <= tol)
    if T.get("off_scale"):
        # each grain's measured pitch must sit ~+50 c off the scale (wrongness on purpose)
        offs = []
        for o in d["ons"][:-1]:
            seg = x[int(o * SR):int(o * SR) + int(0.03 * SR)]
            S = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), 16384))
            fr = np.fft.rfftfreq(16384, 1 / SR)
            msk = (fr > 300) & (fr < 3000)
            fpk = fr[msk][np.argmax(S[msk])]
            c, _ = cents_off_scale(fpk)
            offs.append(abs(c))
        med = float(np.median(offs)) if offs else 0
        add("off-scale c", "%.0f" % med, abs(med - 50) <= 20)
    if T.get("falling"):
        # the note each onset brings: the largest spectral GAIN from the 20 ms before it to the 25 ms after
        names = []
        fr = np.fft.rfftfreq(16384, 1 / SR)
        msk = (fr > 300) & (fr < 2500)
        for o in d["ons"]:
            a0 = int(o * SR)
            pre_s = x[max(0, a0 - int(0.02 * SR)):a0]
            post = x[a0 + int(0.002 * SR):a0 + int(0.027 * SR)]
            Sp = np.abs(np.fft.rfft(post * np.hanning(len(post)), 16384))
            Sb = np.abs(np.fft.rfft(pre_s * np.hanning(len(pre_s)), 16384)) if len(pre_s) > 16 else 0 * Sp
            gain = (Sp - Sb)[msk]
            cand = np.nonzero(gain >= 0.3 * gain.max())[0]  # the lowest strong new peak: the fundamental (round 2: 0.3, was 0.35; cancel_3's A5 fundamental reads 0.34 of its octave)
            names.append(cents_off_scale(fr[msk][cand[0] + np.argmax(gain[cand[0]:cand[0] + 40])])[1])
        ok = all(midi(b) < midi(a) for a, b in zip(names, names[1:]))
        add("steps", "-".join(names), ok)
    if T.get("peak"):
        tgt = GRAIN_PEAK_DB[meta["size"]]
        add("peak dBFS", "%.1f" % d["peak_dbfs"], abs(d["peak_dbfs"] - tgt) <= 0.5)
    # round 1: what the limiter did, the single hits' decay, the bursts' dark gaps, the room's flam
    if "limit_gr_db" in meta:
        add("limiter GR", "%.1f" % meta["limit_gr_db"], meta["limit_gr_db"] <= MAX_GR_DB + 0.05)
    if row in SINGLE_HITS and not (row == "world_wood_hit" and "N" in meta):
        add("+100ms", "%.1f" % d["env100"], d["env100"] <= -20)
    if row in BURSTS or (row == "world_wood_hit" and "N" in meta):
        add("gap p20", "%.1f" % d["gap_p20"], d["gap_p20"] <= -38)
    if not loop and cat != "chunk" and d["n_ons"] >= 3:
        add("flam", "%.0f%%" % (100 * d["flam"]), d["flam"] <= 0.3)
    # every file
    if cat != "chunk":
        tgt = GUIDE_TARGET[cat]  # the table checks the guide's number, even where the build aims elsewhere
        short = meta.get("lufs_short_db", 0.0)
        add("LUFS" if short <= 0.5 else "LUFS (2 dB limit cap: %.1f short)" % short, "%.1f" % d["lufs"], abs(d["lufs"] - tgt) <= 0.5)
    add("dBTP", "%.1f" % d["tp"], d["tp"] <= -1.0 + 0.05 or cat == "chunk")
    if not loop:
        add("start", "%.1f" % d["first_ms"], d["first_ms"] <= (30 if row in ("world_column_groan", "world_robe", "cast_placeholder_cast", "world_owl_far") else 5))
        add("end", "%.0f" % d["last5"], d["last5"] <= -60)
    add("<45Hz", "%.0f" % d["lt45"], d["lt45"] <= -40)
    if "crush_lu" in meta:
        add("crush LU", "%+.2f" % meta["crush_lu"], meta["crush_lu"] <= 0.7)
        add("crush>8k", "%.0f" % meta["crush_hi_db"], meta["crush_hi_db"] <= -26)
    return out


def report(made, md=None):
    rows = []
    for fname, cat, loop, _, meta in made:
        x, _ = sf.read(os.path.join(OUT, fname))
        x = x.astype(np.float64)
        d = measure(x, loop, meta.get("design_ons") or ([g[0] / 1000 for g in meta["grains"]] if isinstance(meta.get("grains"), list)
                                                          and meta["grains"] and isinstance(meta["grains"][0], tuple) else None))
        res = check(fname, cat, loop, x, meta, d)
        fails = [r for r in res if not r[2]]
        rows.append((fname, cat, d, res, fails, meta))
        print("%-30s %s  %s%s%s" % (fname, "PASS" if not fails else "FAIL", " ".join("%s=%s" % (l, v) for l, v, ok in res),
                                   ("  N=%s" % meta["N"]) if "N" in meta else "",
                                   ("  <<" + ", ".join(l for l, v, ok in fails)) if fails else ""))
    if md:
        write_targets_md(rows, md)
    return rows


MEASURE_NOTES = [
    "Onsets: RMS every 64 samples (1.45 ms) over the last 192 samples (4.4 ms), not 64: a 64-sample RMS ripples "
    "with every cycle of a tone under 1.4 kHz and counts one ringing note as a dozen onsets. 20 ms of silence is put "
    "before the file so an onset on sample 0 counts. Rise 3 dB, 6 ms apart, within 36 dB of the loudest frame.",
    "Envelope (attack, tail, swell): |hilbert| with the file zero-padded both sides (no wrap-around), 2 ms moving average.",
    "<45 Hz share: 16384-point frames, centred, the file padded (a short file is not eaten by the window). Round 2: "
    "body files end in an 8-pole 50 Hz high-pass AFTER the room and the limiter; the chunk files are also checked "
    "with the critic's Welch (Hann, nperseg = min(len, 16384), half overlap) in the per-event notes.",
    "Grain pitch (chunk_*), round 2: two readings, both 65536-point Hann spectra, the strongest peak within 150 cents "
    "of the note, parabolic. 'tail': the file at the START of the window (weights the ring-out, i.e. the pole). "
    "'body': the window over the grain from 3 ms (after the excitation) to its last non-zero sample (weights the "
    "body). The grains are tuned so the MEAN of the two is on the note (within 10 c) and neither is more than 50 c "
    "off. Stone (a 0 dB mode at 1.58 over a -6 dB fundamental) reads ~20-30 c sharp by the body and as much flat "
    "by the tail; marble, ice and the Ward agree within 1 c. Flesh is exempt: a padded slap with no pitch to hold. "
    "'loudest' = the strongest peak above 60 Hz, which must not sit more than 25 cents under the note.",
    "Loop seams: '20ms' and '500ms' are RMS end/start in dB; 'jump' is the sample step across the joint over the "
    "median step where the loop sounds (plus 1 LSB).",
    "Crush layer: mixed at -21/-21.5 dB (inside the guide's -22..-14 range) where the default -18/-20 alone added more "
    "than the 0.7 LU the guide allows ('crush LU' column).",
    "cast_placeholder_cast has no row of its own in section 6: checked against a derived row (attack <= 4 ms, length "
    "<= 700 ms, centroid 600-2500 Hz).",
    "Levelling, round 2: the takes of one event are levelled TOGETHER to one LUFS-M (the 'Loudness per event' table: "
    "spread <= 0.1 LU), the quietest take's reachable level where one falls short; the LUFS cell still checks the "
    "guide's number. Before that: impacts whose layers all start on one sample get their first spike trimmed to "
    "0 dB (crack, crash, wood) or +2 dB (body hits) over the loudest piece after it (tame_first), so the cap is "
    "spent on the pieces, not on one 1 ms spike. "
    "Levelling: one-shots are set to their LUFS-M max target, but the -1 dBTP limiter may take at most 2 dB off "
    "(limiter GR column). Where the target needs more, the file stays quieter and the LUFS cell says how much it is "
    "short; it still counts as a failure. world_column_crash (-16 in the guide) is the worst case: its crest >= 16 "
    "and -1 dBTP leave it 4-8 dB short. The guide's loudness rows and crest rows conflict for crashes and body hits.",
    "Envelope checks added after review: '+100ms' (10 ms RMS 100 ms after the peak, re peak, <= -20 dB for single "
    "hits), 'gap p20' (20th percentile of the 2 ms envelope over the first 350 ms, 1.6 s for long files, re peak, "
    "<= -38 dB for bursts: the gaps between grains go dark) and 'flam' (onset pairs 15-20 ms apart that are not "
    "designed onsets, <= 30%).",
    "Spectrograms and band shares use Hann windows. '<120 Hz @+400ms' is a zero-phase 8-pole LP at 120 Hz, 10 ms RMS, "
    "re the band's own maximum (an FFT frame let later high knocks leak into the low band).",
    "Body one-shots and steps: where a file's tail would outlast its row, it is truncated 115-860 ms after its peak "
    "with a 25 ms raised-cosine fade (the guide's truncation, measured from the peak).",
]


def write_targets_md(rows, path):
    npass = sum(1 for r in rows if not r[4])
    L = ["# Voxel-style SFX: every file against docs/style/sound_style.md section 6", "",
         "Measured from the files as written (section 7 methods; tools/gen_sfx.py `report`). %d of %d files pass every check." % (npass, len(rows)),
         "", "A failed value is in **bold**. N = grains in the file's burst (the build's count).", "",
         ]
    by = {}
    for fname, cat, d, res, fails, meta in rows:
        r = row_of(fname, cat)
        b = by.setdefault(r, [0, 0])
        b[0] += 1
        b[1] += 0 if fails else 1
    L += ["## By row of the section 6 table", "", "| row | files | pass |", "|---|---|---|"]
    L += ["| %s | %d | %d |" % (r, n, k) for r, (n, k) in by.items()]
    L += ["", "## How it was measured (where it differs from the letter of section 7)", ""] + ["- " + t for t in MEASURE_NOTES]
    ev = {}
    for fname, cat, d, res, fails, meta in rows:
        if cat != "chunk" and not fname.endswith("_loop.wav"):
            ev.setdefault(cat, []).append((fname[:-4], d["lufs"]))
    L += ["", "## Loudness per event (round 2: every take of an event at one LUFS-M)", "",
          "| event | guide | takes (LUFS-M max) | spread LU | short of the guide |", "|---|---|---|---|---|"]
    for cat, tk in ev.items():
        v = [l for _, l in tk]
        L.append("| %s | %d | %s | %.2f | %.1f |" % (cat, GUIDE_TARGET[cat], " / ".join("%.1f" % l for l in v),
                                                   max(v) - min(v), GUIDE_TARGET[cat] - min(v)))
    L += ["", "## Every file", "", "| file | result | measurements (value per check) | N |", "|---|---|---|---|"]
    for fname, cat, d, res, fails, meta in rows:
        cells = " · ".join(("**%s %s**" if not ok else "%s %s") % (l, v) for l, v, ok in res)
        L.append("| %s | %s | %s | %s |" % (fname[:-4], "PASS" if not fails else "FAIL (%d)" % len(fails), cells, meta.get("N", "")))
    L += ["", "## Failures", ""]
    for fname, cat, d, res, fails, meta in rows:
        if fails:
            L.append("- %s: %s" % (fname[:-4], ", ".join("%s %s" % (l, v) for l, v, ok in fails)))
    open(path, "w").write("\n".join(L) + "\n")


# --- the chunk layer's data for the integration (data/sound_chunks.json) --------------------------
def baked_n(made):
    """The grains each baked event's file actually holds: the build's meta N of the first take that has a
    burst (round 2: the json said 24 for the crash, which bakes 13, so the runtime would have added none)."""
    out = {}
    for fname, cat, loop, _, meta in made:
        if cat != "chunk" and "N" in meta and cat not in out:
            out[cat] = int(meta["N"])
    return out


def chunk_json(made=None):
    mats = {}
    for m, M in MAT.items():
        mats[m] = {"k": M["k"], "render": M["render"], "notes": M["notes"], "choke": {"fast": "fast", "always": "always", "never": "never"}[M["choke"]],
                   "files": {sz: ["chunk_%s_%s_%d" % (m, sz, k) for k in range(1, 5)] for sz in ("s", "m", "l")}}
    events = {
        "world_column_crack": {"chunk": "baked", "material": "stone", "F": 30, "n_baked": chunk_count("stone", 30)},
        "world_column_crash": {"chunk": "baked", "material": "stone", "F": 150, "n_baked": chunk_count("stone", 150)},
        "world_rubble": {"chunk": "baked", "material": "stone", "F": 12, "n_baked": 7},
        "world_wood_hit": {"chunk": "baked", "material": "wood", "F": 8, "n_baked": chunk_count("wood", 8), "note": "take 3 is the break take"},
        "cast_ward_crack": {"chunk": "baked", "material": "ward", "F": 30, "n_baked": chunk_count("ward", 30)},
        "cast_placeholder_impact": {"chunk": "baked", "material": "stone", "F": 12, "n_baked": chunk_count("stone", 12)},
        "body_flesh_hit": {"chunk": "runtime", "material": "flesh", "n_baked": 0},
        "body_bone_crack": {"chunk": "runtime", "material": "bone", "n_baked": 3},
        "body_sever": {"chunk": "runtime", "material": ["flesh", "bone"], "n_baked": 2, "after_hitstop": True},
        "body_cut": {"chunk": "runtime", "material": "flesh", "n_baked": 0},
        "body_stab": {"chunk": "runtime", "material": "flesh", "n_baked": 0},
        "voxel_break": {"chunk": "runtime", "material": "by the voxel's material", "n_baked": 0,
                        "note": "breakables, ice, the Ward breaking, bodies: no baked file, the bank alone"},
    }
    if made:
        bn = baked_n(made)
        for ev, e in events.items():
            if e["chunk"] == "baked" and ev in bn:
                e["n_baked"] = bn[ev]
    return {
        "doc": "docs/style/sound_style.md section 3: how the game plays the chunk grain bank (art/audio/sfx/chunk_*.wav). Made by tools/gen_sfx.py.",
        "root": ROOT, "scale": SCALE, "a4": A4,
        "n": {"formula": "N = clamp(round(k * F^exp), 1, max); F = voxels freed by the event, summed over sum_ms",
              "exp": 0.6, "max": 24, "sum_ms": 50,
              "window_ms": {"formula": "T = min(cap, base + per_log2 * log2(1 + F))", "base": 30, "per_log2": 25, "cap": 350},
              "onset": {"formula": "t_i = T * (i / N)^curve, +-jitter of the local gap", "curve": 1.6, "jitter": 0.2, "min_ioi_ms": 9},
              "grain0": "on the impact sample, the largest chunk",
              "l_only_before": 0.4, "db_per_grain_after_third": -1.5},
        "size_voxels": {"s": [1, 2], "m": [3, 12], "l": [13, 9999]},
        "size_mix_default": {"l": 0.15, "m": 0.35, "s": 0.5},
        "note_choice": "from the physics' fragment masses: heavier chunks take lower notes of the size's set; no mass data: hash of the chunk id",
        "pitch_scale": "2^(semitones/12) from the render note to the chosen note; never more than 6 semitones; no random detune",
        "choke": {"duck_db": -6, "ramp_ms": 5, "fast": "only when the inter-onset time is under 15 ms", "always": "every new grain", "never": "none"},
        "settle_knock": {"min_speed_mps": 1.5, "base_db": -8, "db_per_speed_doubling": 6, "max_db": 0,
                         "per_chunk_min_ms": 120, "per_second_max": 20, "stop_when_sleeping": True},
        "hitstop": "grain 0 plays at the impact; the others start when time resumes",
        "voices": {"per_event": 12, "global": 24, "steal": "oldest"},
        "take_pick": "random of the 4 takes, never the previous take played for the same material+size (no machine-gunning, section 2.11)",
        "bus": {"reverb": "court", "rt60_s": 0.4, "wet_db": -21, "pre_delay_ms": COURT_PRE_S * 1000, "early_ms": COURT_ER_MS,
                "note": "the one bus with a room: the grain files are dry. The same tight court as the baked knocks (round 1): the room starts inside the knock, no slapback"},
        "baked_rule": "when a baked file plays for an event, the runtime adds only max(0, N(F) - n_baked) grains",
        "grain_peak_dbfs": GRAIN_PEAK_DB,
        "materials": mats,
        "events": events,
        "missing_events_for_the_event_owner": ["full-charge click (stone M on D4 + a D5 partial, 80 ms)",
                                                "rhythm-chain cue (wood M knock climbing root/fifth/octave; the third adds the Ward M triad)",
                                                "final-test cue (the Ward hum's 4-step power-down: D5 A4 F4 D4, 70 ms a step)"],
    }


# --- the runtime chunk layer, simulated from the grain FILES (for the reels) ------------------------
def runtime_burst(mat, F, seed, size_mix=(0.15, 0.35, 0.5)):
    """What the game will do with data/sound_chunks.json: N grains from the bank files, each pitched to
    its note by pitch_scale (varispeed), timed, levelled and choked by the rule, on the chunk bus court."""
    rng = np.random.default_rng(seed)
    M = MAT[mat]
    N = chunk_count(mat, F)
    T = chunk_window_ms(F)
    ts = [T * (i / N) ** 1.6 for i in range(N)]
    ts = [0.0] + [ts[i] + rng.uniform(-0.2, 0.2) * (ts[i] - ts[i - 1]) for i in range(1, N)]
    ts = sorted(ts)
    for i in range(1, N):
        ts[i] = max(ts[i], ts[i - 1] + 9.0)
    out = np.zeros(int(SR * (ts[-1] / 1000 + 0.7)))
    last_take = {}
    for i, t in enumerate(ts):
        if i == 0:
            sz = "l"
        else:
            u = rng.random()
            sz = "l" if u < size_mix[0] else ("m" if u < size_mix[0] + size_mix[1] else "s")
            if sz == "l" and t > 0.4 * T:
                sz = "m"
        take = int(rng.integers(1, 5))
        if take == last_take.get(sz):
            take = take % 4 + 1
        last_take[sz] = take
        g, _ = sf.read(os.path.join(OUT, "chunk_%s_%s_%d.wav" % (mat, sz, take)))
        note = M["notes"][sz][int(rng.integers(0, len(M["notes"][sz])))]
        ps = 2 ** ((midi(note) - midi(M["render"][sz])) / 12)
        pos = np.arange(0, len(g) - 1, ps)
        g = np.interp(pos, np.arange(len(g)), g) * 10 ** (-1.5 * max(0, i - 2) / 20)
        a = int(round(t / 1000 * SR))
        if i and (M["choke"] == "always" or (M["choke"] == "fast" and t - ts[i - 1] < 15)):
            r = int(0.005 * SR)
            out[a:a + r] *= np.linspace(1, 0.5, r)
            out[a + r:] *= 0.5
        out[a:a + len(g)] += g[: len(out) - a]
    out = court(out, -21, 0.4)
    return out / (np.abs(out).max() + 1e-12) * 0.8, N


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
# The reels: every effect in the old reel's order (grouped, short gaps) plus the chunk layer driven
# the way the game will drive it; a labelled spectrogram; and the before/after reel.
def _spectro_rows(x, marks, png, title, row_s=30.0):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    rows = int(np.ceil(len(x) / SR / row_s))
    fig, axs = plt.subplots(rows, 1, figsize=(26, 2.6 * rows), squeeze=False)
    for r in range(rows):
        ax = axs[r, 0]
        a, b = int(r * row_s * SR), int(min(len(x), (r + 1) * row_s * SR))
        f, tt, S = signal.spectrogram(x[a:b], SR, nperseg=1024, noverlap=768, window="hann")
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
    fig.suptitle(title, fontsize=14)
    plt.tight_layout()
    plt.savefig(png, dpi=60)
    plt.close(fig)


def _mp3(x, stem):
    wav = stem + ".wav"
    sf.write(wav, x, SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", wav, "-codec:a", "libmp3lame", "-q:a", "2", stem + ".mp3"], check=True)
    os.remove(wav)


def draw_demo():
    """The draw as the game drives it (section 4): the charge in 8 buckets, each setting the loops'
    pitch_scale to the next pentatonic step (25 ms glide), the level rising -12 -> 0 dB, each step
    setting one Ward S grain at -18 dB like a block on a stack; sparks over it; ends on the octave."""
    core = sf.read(os.path.join(OUT, "cast_draw_core_loop.wav"))[0]
    shim = sf.read(os.path.join(OUT, "cast_draw_shimmer_loop.wav"))[0]
    air = sf.read(os.path.join(OUT, "cast_draw_air_loop.wav"))[0]
    n = int(3.4 * SR)
    t = np.arange(n) / SR
    offs = [0, 3, 5, 7, 10, 12, 15, 17]
    bucket = np.minimum(7, (t / 3.0 * 8).astype(int))
    semis = np.array(offs, float)[bucket]
    k = int(0.025 * SR)
    semis = uniform_filter1d(semis, k)
    pitch = 2 ** (semis / 12)
    pos = np.cumsum(pitch)
    def read(loop, p):
        i = p.astype(int) % len(loop)
        fr = p - np.floor(p)
        return loop[i] * (1 - fr) + loop[(i + 1) % len(loop)] * fr
    ch = np.clip(t / 3.0, 0, 1)
    gain = 10 ** ((-12 + 12 * ch) / 20)
    speed = 0.5 + 0.5 * np.sin(2 * np.pi * 0.9 * t) ** 2
    demo = (read(core, pos) + read(shim, pos) * ch) * gain + read(air, np.arange(n).astype(float)) * speed * 0.7
    rng = rng_for("reel:draw")
    for b in range(8):
        g, _ = sf.read(os.path.join(OUT, "chunk_ward_s_%d.wav" % (b % 4 + 1)))
        ps = 2 ** ((midi(step("D5", min(b, 7))) - midi("F6")) / 12) * 2
        g = np.interp(np.arange(0, len(g) - 1, ps), np.arange(len(g)), g) * 10 ** (-18 / 20) * 4
        a = int(b * 3.0 / 8 * SR)
        demo[a:a + len(g)] += g[: n - a]
    for j in range(36):
        s, _ = sf.read(os.path.join(OUT, "cast_spark_%d.wav" % (j % 8 + 1)))
        a = int((0.1 + j * 0.085 + rng.uniform(0, 0.03)) * SR)
        if a + len(s) < n:
            demo[a:a + len(s)] += s * 1.5
    return fade(demo, 0.05, 0.15)


def reel(made, stem):
    groups = [("CASTING (synthesised, voxel style)", "cast_"), ("COURTYARD (CC0 recordings as raw material)", "world_"),
              ("BODY (synthesis after Wrecksmith's blows)", "body_")]
    parts, marks, t = [], [], 0.0
    gap, ggap = 0.35, 1.2
    def add(x, label=None):
        nonlocal t
        if label:
            marks.append((t, label))
        parts.append(x)
        t += len(x) / SR
    for title, pre in groups:
        add(np.zeros(int(ggap * SR)), title)
        if pre == "cast_":
            add(draw_demo() * 0.8, "draw: stepped charge rise + block grains + sparks")
            add(np.zeros(int(gap * SR)))
        for fname, cat, loop, y, meta in made:
            if not fname.startswith(pre) or fname.startswith("cast_draw"):
                continue
            if loop:
                y = np.concatenate([y, y])[: int(min(len(y) * 2, 8.0 * SR))]
                y = fade(y, 0.3, 0.6)
                add(y, fname.rsplit(".", 1)[0])
                add(np.zeros(int(gap * SR)))
            else:  # section 9: each take twice, 400 ms apart
                add(y, fname.rsplit(".", 1)[0])
                add(np.zeros(int(0.4 * SR)))
                add(y)
                add(np.zeros(int(gap * SR)))
    # the chunk layer (new): runtime bursts from the bank at 5, 30 and 150 voxels freed
    add(np.zeros(int(ggap * SR)), "CHUNK LAYER (runtime, from the grain bank)")
    lv = 10 ** ((-22 - 0) / 20)
    for mat in ["stone", "marble", "wood", "ice", "bone", "flesh", "ward"]:
        for F in (5, 30, 150):
            b, N = runtime_burst(mat, F, zlib.crc32(("reel:%s:%d" % (mat, F)).encode()))
            b = level(b, -20 if F == 150 else (-22 if F == 30 else -25))
            add(b, "%s F=%d N=%d" % (mat, F, N))
            add(np.zeros(int(gap * SR)))
    x = np.concatenate(parts)
    _mp3(x, stem)
    _spectro_rows(x, marks, stem + ".png", "Ordan sound effects, voxel style (art/audio/sfx): spectrogram, 0-16 kHz")
    return marks, len(x) / SR


BEFORE_AFTER = ["world_column_crash_1", "world_column_crack_1", "world_rubble_1", "body_flesh_hit_1", "body_bone_crack_1",
                "cast_lock_1", "cast_perfect_bell_1", "cast_ward_crack_1"]


def before_after(stem, old_rev="1446ef8"):
    """For each key effect: the old file (git old_rev), 0.4 s, the new one; 1 s between effects."""
    root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    parts, marks, t = [], [], 0.0
    for name in BEFORE_AFTER:
        raw = subprocess.run(["git", "-C", root, "show", "%s:art/audio/sfx/%s.wav" % (old_rev, name)], capture_output=True, check=True).stdout
        import io
        old, _ = sf.read(io.BytesIO(raw))
        new, _ = sf.read(os.path.join(OUT, name + ".wav"))
        for lab, y, g in [("old " + name, old, 0.4), ("NEW " + name, new, 1.0)]:
            marks.append((t, lab if lab.startswith("old") else lab.lower().replace("new ", "new: ")))
            parts += [y, np.zeros(int(g * SR))]
            t += len(y) / SR + g
    x = np.concatenate(parts)
    _mp3(x, stem)
    _spectro_rows(x, marks, stem + ".png", "Before / after (old 1446ef8, then the voxel style)", row_s=20.0)
    return t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--fetch")
    ap.add_argument("--src")
    ap.add_argument("--reel")
    ap.add_argument("--before-after")
    ap.add_argument("--targets", help="write the section 6 table (markdown) here")
    ap.add_argument("--only", nargs="*", help="build only files whose names contain one of these")
    a = ap.parse_args()
    if a.fetch:
        fetch(a.fetch)
        return
    made = build(a.src, a.only)
    report(made, a.targets)
    if not a.only:
        p = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "sound_chunks.json")
        cj = chunk_json(made)
        bn = baked_n(made)
        for ev, e in cj["events"].items():  # round 2: the json's n_baked is what the file holds
            if e["chunk"] == "baked" and ev in bn:
                assert e["n_baked"] == bn[ev], (ev, e["n_baked"], bn[ev])
        json.dump(cj, open(p, "w"), indent=1)
        print("wrote", os.path.normpath(p))
    if a.reel:
        marks, dur = reel(made, a.reel)
        print("reel", a.reel, "%.1f s" % dur)
    if a.before_after:
        print("before/after", a.before_after, "%.1f s" % before_after(a.before_after))


if __name__ == "__main__":
    main()
