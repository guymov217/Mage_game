#!/usr/bin/env python3
"""Builds the wizards' voices (art/audio/wizard_voices/) from real public-domain / CC0 recordings of men.

No language, no text-to-speech, no AI voice. The casting MUMBLE is real read speech (LibriVox readers in
Danish, Bulgarian, French and Spanish) cut into syllables, re-sequenced across readers and languages (never
two syllables that followed each other in the source; some reversed) so that no word survives, then given a
murmured prosody: phrases of 2-6 syllables, soft onsets, the pitch falling at the end, breathy, close, dark
and quiet. The breaths are the readers' own breaths between sentences. The efforts, pains, cries and deaths
are real voice actors' takes (Warfork's player voice, The Motion Monkey's vocal pack, Freesound grunts by way
of hoffspot/conquest; none of the takes Wrecksmith's men are made of), re-pitched with their formants kept,
held back, and matched to each identity. Panting is a real runner's panting (Freesound, CC0), its throat scaled.

  python3 tools/build_wizard_voices.py --src <dir holding the source checkouts> [--out art/audio/wizard_voices]
        [--only adept,scholar,master] [--cache <dir>]
  python3 tools/build_wizard_voices.py --src x --reel <reel.mp3> <reel.png>   (the listening reel, from --out)

<src> holds (see art/CREDITS.md, "Wizard voices", for the exact commits):
  lvdansk/       github.com/rifs-is-free-speech/LibriVoxDansk           (LibriVox, public domain; CC0)
  bulgarian/     github.com/vislupus/Bulgarian-TTS-dataset              (LibriVox, public domain)
  fleurs/        github.com/heitorchang/fleursdumal_librivox            (LibriVox, public domain)
  aeneas/        github.com/readbeyond/aeneas                           (aeneas/tests/res: LibriVox, public domain)
  cc0pool/       github.com/lavenderdotpet/cc0-public-domain-sounds     (Warfork CC0, Motion Monkey CC0)
  conquest/      github.com/hoffspot/conquest                           (client/sounds: CC0 Freesound cuts)

Deterministic: every random choice comes from this tool's own seeded generator (never the game's RNG).
Needs numpy, scipy, soundfile, pyworld, praat-parselmouth and ffmpeg built with librubberband.
"""
import argparse, glob, json, os, subprocess, sys
import numpy as np
from scipy import signal
import parselmouth
import pyworld as pw

SR = 44100
FP = 5.0  # WORLD frame period, ms
SRC = None
CACHE = None

# ------------------------------------------------------------------ the readers (all men, all LibriVox)
# Each: where the reading is, which windows of it to use (start s, length s), and which language it is.
# Windows skip the LibriVox announcement at the head and the tail of each chapter.
SPEAKERS = {
    # Danish reader of most of the LibriVoxDansk tales (f0 ~150 Hz): the adept's own voice
    "da_light": {"lang": "da", "files": [("lvdansk/audio/skyggen.mp3", 40, 70), ("lvdansk/audio/paradisets_have.mp3", 200, 70),
                                          ("lvdansk/audio/den_grimme_ælling.mp3", 300, 60), ("lvdansk/audio/det_er_ganske_vist.mp3", 60, 50)]},
    # Danish reader of "Askepot" (f0 ~142 Hz)
    "da_askepot": {"lang": "da", "files": [("lvdansk/audio/askepot.mp3", 40, 90), ("lvdansk/audio/askepot.mp3", 400, 90)]},
    # Danish reader of "Hyrdinden og Skorsteensfeieren" and "Prindsessen paa Ærten" (f0 ~95 Hz)
    "da_deep": {"lang": "da", "files": [("lvdansk/audio/hyrdinden_og_skorsteensfeieren.mp3", 40, 90),
                                         ("lvdansk/audio/hyrdinden_og_skorsteensfeieren.mp3", 300, 90),
                                         ("lvdansk/audio/prindsessen_paa_ærten.mp3", 30, 80)]},
    # Bulgarian: Euthymius (f0 ~127 Hz), Georgi Stoychev (f0 ~94 Hz)
    "bg_euthymius": {"lang": "bg", "clips": "bulgarian/Bulgarian/Euthymius", "take_s": 200},
    "bg_stoychev": {"lang": "bg", "clips": "bulgarian/Bulgarian/Georgi Stoychev", "take_s": 200},
    # French: Rémi (f0 ~133 Hz) and Frédéric Surget (f0 ~107 Hz), Les fleurs du mal
    "fr_remi": {"lang": "fr", "files": [("fleurs/audio/fleursdumal_%03d_baudelaire_64kb.mp3" % n, 22, 60) for n in (15, 113, 121, 137, 138, 139)]},
    "fr_surget": {"lang": "fr", "files": [("fleurs/audio/fleursdumal_%03d_baudelaire_64kb.mp3" % n, 22, 70) for n in (4, 30, 72)]},
    # Spanish reader in aeneas's tests (f0 ~117 Hz)
    "es_aeneas": {"lang": "es", "files": [("aeneas/aeneas/tests/res/example_jobs/example7/OEBPS/Resources/es.mp3", 3, 66)]},
}

# ------------------------------------------------------------------ the three wizards
# speakers: share of the syllables; f0: the murmur's median pitch (Hz), range: its span (semitones);
# tempo: speed (>1 quicker); breath: how much of the voice is air (0 modal .. 1 whisper);
# whisper: share of syllables wholly whispered; tremor: (rate Hz, depth semitones); warp: the vocal tract
# (formants x warp, < 1 longer tract); effort_shift: the pitch shift of the effort/pain takes (semitones).
IDENTITIES = {
    "adept": {"speakers": {"da_light": 0.55, "fr_remi": 0.25, "da_askepot": 0.20}, "f0": 128.0, "range": 3.0,
              "tempo": 1.10, "syl_s": 0.21, "breath": 0.45, "whisper": 0.30, "tremor": (0.0, 0.0), "lp": 3300.0, "seed": 11,
              "breaths": ["da_light", "fr_remi"]},
    "scholar": {"speakers": {"bg_euthymius": 0.55, "es_aeneas": 0.25, "fr_surget": 0.20}, "f0": 108.0, "range": 2.6,
                "tempo": 1.0, "syl_s": 0.25, "breath": 0.50, "whisper": 0.35, "tremor": (0.0, 0.0), "lp": 3000.0, "seed": 23,
                "breaths": ["da_askepot", "es_aeneas", "fr_surget"]},
    "master": {"speakers": {"bg_stoychev": 0.50, "da_deep": 0.30, "fr_surget": 0.20}, "f0": 88.0, "range": 2.4,
               "tempo": 0.86, "syl_s": 0.29, "breath": 0.62, "whisper": 0.40, "tremor": (5.2, 0.35), "lp": 2700.0, "seed": 37,
               "breaths": ["da_deep", "fr_surget"]},
}

# ------------------------------------------------------------------ audio helpers
def decode(path, start=None, dur=None):
    cmd = ["ffmpeg", "-v", "error"]
    if start is not None:
        cmd += ["-ss", str(start)]
    if dur is not None:
        cmd += ["-t", str(dur)]
    cmd += ["-i", path, "-f", "f64le", "-ac", "1", "-ar", str(SR), "-"]
    raw = subprocess.run(cmd, capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float64).copy()

def ff(x, chain):
    """A mono buffer through an ffmpeg filter chain."""
    if len(x) == 0:
        return x
    raw = subprocess.run(["ffmpeg", "-v", "error", "-f", "f64le", "-ar", str(SR), "-ac", "1", "-i", "-", "-af", chain,
                          "-f", "f64le", "-ar", str(SR), "-ac", "1", "-"],
                         input=np.ascontiguousarray(x, dtype=np.float64).tobytes(), capture_output=True, check=True).stdout
    return np.frombuffer(raw, dtype=np.float64).copy()

def rb(x, pitch=1.0, tempo=1.0, formant=True):
    """Rubber Band (studio quality): pitch ratio and tempo each on its own; formant=True keeps the throat."""
    if abs(pitch - 1.0) < 1e-3 and abs(tempo - 1.0) < 1e-3:
        return x
    pad = np.zeros(int(0.05 * SR))
    y = ff(np.concatenate([pad, x, pad]), f"rubberband=pitch={pitch:.5f}:tempo={tempo:.5f}:transients=mixed:"
                                          f"pitchq=quality:window=standard"
                                          + (":formant=preserved" if formant else ""))
    p = int(0.05 * SR / tempo)
    return y[p:len(y) - p] if len(y) > 2 * p else y

def db(x):
    return 20 * np.log10(np.maximum(np.abs(x), 1e-12))

def rms_db(x):
    return 10 * np.log10(np.mean(x ** 2) + 1e-20)

def fade(x, a=0.01, r=0.03):
    x = x.copy()
    na, nr = min(len(x), int(a * SR)), min(len(x), int(r * SR))
    if na > 0:
        x[:na] *= np.sin(np.linspace(0, np.pi / 2, na)) ** 2
    if nr > 0:
        x[-nr:] *= np.cos(np.linspace(0, np.pi / 2, nr)) ** 2
    return x

def biquad(kind, f, q=0.707, gain_db=0.0):
    """RBJ biquad (b, a)."""
    w = 2 * np.pi * f / SR
    cw, sw = np.cos(w), np.sin(w)
    al = sw / (2 * q)
    A = 10 ** (gain_db / 40)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "peak":
        b = [1 + al * A, -2 * cw, 1 - al * A]; a = [1 + al / A, -2 * cw, 1 - al / A]
    elif kind == "lowshelf":
        sq = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) - (A - 1) * cw + sq), 2 * A * ((A - 1) - (A + 1) * cw), A * ((A + 1) - (A - 1) * cw - sq)]
        a = [(A + 1) + (A - 1) * cw + sq, -2 * ((A - 1) + (A + 1) * cw), (A + 1) + (A - 1) * cw - sq]
    elif kind == "highshelf":
        sq = 2 * np.sqrt(A) * al
        b = [A * ((A + 1) + (A - 1) * cw + sq), -2 * A * ((A - 1) + (A + 1) * cw), A * ((A + 1) + (A - 1) * cw - sq)]
        a = [(A + 1) - (A - 1) * cw + sq, 2 * ((A - 1) - (A + 1) * cw), (A + 1) - (A - 1) * cw - sq]
    else:
        raise ValueError(kind)
    return np.array(b) / a[0], np.array(a) / a[0]

def filt(x, *stages):
    for st in stages:
        b, a = biquad(*st)
        x = signal.lfilter(b, a, x)
    return x

def lufs(x):
    """Integrated loudness (ITU-R BS.1770, mono), and the max short-term (3 s) loudness."""
    # K-weighting
    b1, a1 = np.array([1.53512485958697, -2.69169618940638, 1.19839281085285]), np.array([1.0, -1.69065929318241, 0.73248077421585])
    b2, a2 = np.array([1.0, -2.0, 1.0]), np.array([1.0, -1.99004745483398, 0.99007225036621])
    if SR != 48000:
        # re-derive for 44.1k (pyloudnorm's formulae)
        def shelf():
            G, Q, fc = 3.999843853973347, 0.7071752369554196, 1681.974450955533
            K = np.tan(np.pi * fc / SR); Vh = 10 ** (G / 20); Vb = Vh ** 0.4996667741545416
            a0 = 1 + K / Q + K * K
            return np.array([(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0]), \
                np.array([1.0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0])
        def hp():
            Q, fc = 0.5003270373238773, 38.13547087602444
            K = np.tan(np.pi * fc / SR); a0 = 1 + K / Q + K * K
            return np.array([1.0, -2.0, 1.0]), np.array([1.0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0])
        b1, a1 = shelf(); b2, a2 = hp()
    y = signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))
    blk, hop = int(0.4 * SR), int(0.1 * SR)
    if len(y) < blk:
        y = np.concatenate([y, np.zeros(blk - len(y))])
    ms = np.array([np.mean(y[i:i + blk] ** 2) for i in range(0, len(y) - blk + 1, hop)])
    l = -0.691 + 10 * np.log10(ms + 1e-20)
    g = ms[l > -70]
    if len(g) == 0:
        return -70.0, -70.0
    rel = -0.691 + 10 * np.log10(np.mean(g) + 1e-20) - 10
    g2 = ms[(l > -70) & (l > rel)]
    integ = -0.691 + 10 * np.log10(np.mean(g2) + 1e-20)
    sblk = int(3 * SR)
    if len(y) <= sblk:
        st = -0.691 + 10 * np.log10(np.mean(y ** 2) * len(y) / sblk + 1e-20)  # a short sound in a 3 s window
    else:
        st = max(-0.691 + 10 * np.log10(np.mean(y[i:i + sblk] ** 2) + 1e-20) for i in range(0, len(y) - sblk + 1, hop))
    return integ, st

def true_peak_db(x):
    return db(np.max(np.abs(signal.resample_poly(x, 4, 1))))

def limit(x, ceiling_db=-1.0):
    """Gentle peak control: a soft knee above the ceiling (no hard clip)."""
    c = 10 ** (ceiling_db / 20)
    a = np.abs(x)
    over = a > 0.7 * c
    y = x.copy()
    k = 0.7 * c
    y[over] = np.sign(x[over]) * (k + (c - k) * np.tanh((a[over] - k) / (c - k)))
    return y

# ------------------------------------------------------------------ reading the readers
def speaker_audio(key):
    """The reader's audio: [(buffer, label)]."""
    s = SPEAKERS[key]
    out = []
    if "files" in s:
        for rel, start, dur in s["files"]:
            out.append((decode(os.path.join(SRC, rel), start, dur), f"{os.path.basename(rel)}@{start}s"))
    else:
        files = sorted(glob.glob(os.path.join(SRC, s["clips"], "**", "*.wav"), recursive=True))
        files = [f for f in files if not f.endswith(("_0000.wav", "_0001.wav"))]  # the LibriVox announcement
        total = 0.0
        for f in files:
            x = decode(f)
            out.append((x, os.path.basename(f)))
            total += len(x) / SR
            if total > s["take_s"]:
                break
    return [(filt(x, ("hp", 70.0, 0.7)), lab) for x, lab in out]

def segment(x):
    """Syllable-sized cuts of read speech, and the breaths between sentences.
    Returns (syllables [(a, b, f0_med, voiced_frac, peak_db)], breaths [(a, b)]) in samples."""
    snd = parselmouth.Sound(x, SR)
    pitch = snd.to_pitch(time_step=FP / 1000, pitch_floor=60, pitch_ceiling=400)
    # loudness in the speech band, 5 ms frames
    band = filt(x, ("hp", 300.0, 0.7), ("lp", 3200.0, 0.7))
    hop = int(FP / 1000 * SR); win = int(0.03 * SR)
    n = (len(x) - win) // hop
    e = np.array([np.mean(band[i * hop:i * hop + win] ** 2) for i in range(n)])
    edb = 10 * np.log10(e + 1e-14)
    k = np.hanning(9); k /= k.sum()
    edb = np.convolve(edb, k, mode="same")
    # air (breath) band, for the breaths
    air = filt(x, ("hp", 900.0, 0.7), ("lp", 6000.0, 0.7))
    adb = 10 * np.log10(np.array([np.mean(air[i * hop:i * hop + win] ** 2) for i in range(n)]) + 1e-14)
    adb = np.convolve(adb, k, mode="same")
    t = (np.arange(n) * hop + win / 2) / SR
    f0 = np.array([pitch.get_value_at_time(tt) for tt in t]); f0 = np.nan_to_num(f0)
    loud = np.percentile(edb, 95)
    floor = np.percentile(edb, 8)
    sil = max(floor + 8, loud - 32)
    speech = edb > sil
    # close gaps < 60 ms
    i = 0
    while i < n:
        if not speech[i]:
            j = i
            while j < n and not speech[j]:
                j += 1
            if j - i < 12 and i > 0 and j < n:
                speech[i:j] = True
            i = j
        else:
            i += 1
    syl = []
    i = 0
    while i < n:
        if speech[i]:
            j = i
            while j < n and speech[j]:
                j += 1
            # a run of speech i..j: nuclei
            seg = edb[i:j]
            pk = [m for m in range(1, len(seg) - 1) if seg[m] >= seg[m - 1] and seg[m] > seg[m + 1] and f0[i + m] > 0]
            # prominence
            keep = []
            for m in pk:
                lo = seg[max(0, m - 40):m].min() if m > 0 else seg[m]
                ro = seg[m + 1:m + 41].min() if m + 1 < len(seg) else seg[m]
                if seg[m] - max(lo, ro) >= 2.0 and seg[m] > loud - 22:
                    keep.append(m)
            # merge nuclei closer than 70 ms (keep the louder)
            merged = []
            for m in keep:
                if merged and m - merged[-1] < 14:
                    if seg[m] > seg[merged[-1]]:
                        merged[-1] = m
                else:
                    merged.append(m)
            bounds = [0]
            for a_, b_ in zip(merged[:-1], merged[1:]):
                bounds.append(a_ + int(np.argmin(seg[a_:b_])))
            bounds.append(len(seg))
            for a_, b_ in zip(bounds[:-1], bounds[1:]):
                a0, b0 = i + a_, i + b_
                d = (b0 - a0) * hop / SR
                if 0.09 <= d <= 0.40:
                    fv = f0[a0:b0]
                    vf = np.mean(fv > 0)
                    if vf >= 0.35:
                        syl.append((a0 * hop, b0 * hop + win // 2, float(np.median(fv[fv > 0])), float(vf), float(edb[a0:b0].max())))
            i = j
        else:
            i += 1
    # breaths: inside pauses >= 250 ms, an unvoiced swell of air 10+ dB over the floor, 0.18-0.9 s
    brs = []
    afloor = np.percentile(adb, 5)
    i = 0
    while i < n:
        if not speech[i]:
            j = i
            while j < n and not speech[j]:
                j += 1
            if (j - i) * hop / SR >= 0.25:
                seg = adb[i:j]
                on = seg > afloor + 10
                m = 0
                while m < len(on):
                    if on[m]:
                        q = m
                        while q < len(on) and on[q]:
                            q += 1
                        d = (q - m) * hop / SR
                        if 0.18 <= d <= 0.9 and np.mean(f0[i + m:i + q] > 0) < 0.15:
                            a0 = max(0, (i + m - 6) * hop); b0 = min(len(x), (i + q + 6) * hop + win)
                            brs.append((a0, b0))
                        m = q
                    else:
                        m += 1
            i = j
        else:
            i += 1
    return syl, brs

def analyse_speaker(key):
    """Cached: the reader's syllables and breaths, with their audio."""
    path = os.path.join(CACHE, f"spk_{key}.npz")
    if os.path.exists(path):
        d = np.load(path, allow_pickle=True)
        return d["syl"].tolist(), d["brs"].tolist()
    syls, brs = [], []
    for ci, (x, lab) in enumerate(speaker_audio(key)):
        s, b = segment(x)
        for idx, (a, bb, f0, vf, pk) in enumerate(s):
            syls.append({"x": x[max(0, a - 400):bb + 400].astype(np.float32), "pad": min(400, a), "f0": f0, "vf": vf,
                         "pk": pk, "chunk": ci, "idx": idx, "src": lab, "t": a / SR, "spk": key})
        for a, bb in b:
            brs.append({"x": x[a:bb].astype(np.float32), "src": lab, "t": a / SR, "spk": key})
    np.savez_compressed(path, syl=np.array(syls, dtype=object), brs=np.array(brs, dtype=object))
    return syls, brs

# ------------------------------------------------------------------ WORLD
_world = {}
def world(sy):
    """WORLD analysis of one syllable cut (f0, sp, ap), the padding trimmed off afterwards."""
    key = (sy["spk"], sy["chunk"], sy["idx"])
    if key in _world:
        return _world[key]
    x = sy["x"].astype(np.float64)
    f0, t = pw.harvest(x, SR, f0_floor=60, f0_ceil=400, frame_period=FP)
    sp = pw.cheaptrick(x, f0, t, SR)
    ap = pw.d4c(x, f0, t, SR)
    p = int(round(sy["pad"] / SR * 1000 / FP))
    q = int(round(400 / SR * 1000 / FP))
    r = (f0[p:len(f0) - q], sp[p:len(f0) - q], ap[p:len(f0) - q])
    _world[key] = r
    return r

def warp_sp(sp, alpha):
    """The vocal tract scaled: formants x alpha (frequency-axis warp of the envelope)."""
    if abs(alpha - 1) < 1e-3:
        return sp
    nb = sp.shape[1]
    fr = np.arange(nb)
    src = np.clip(fr / alpha, 0, nb - 1)
    lo = np.floor(src).astype(int); hi = np.minimum(lo + 1, nb - 1); w = src - lo
    lsp = np.log(sp + 1e-16)
    return np.exp(lsp[:, lo] * (1 - w) + lsp[:, hi] * w)

def resample_frames(arrs, ratio):
    """Time-scale WORLD parameters by ratio (>1 longer), linear in log for sp."""
    f0, sp, ap = arrs
    n = len(f0)
    m = max(2, int(round(n * ratio)))
    pos = np.linspace(0, n - 1, m)
    lo = np.floor(pos).astype(int); hi = np.minimum(lo + 1, n - 1); w = (pos - lo)[:, None]
    lsp = np.log(sp + 1e-16)
    sp2 = np.exp(lsp[lo] * (1 - w) + lsp[hi] * w)
    ap2 = ap[lo] * (1 - w) + ap[hi] * w
    v = f0 > 0
    f02 = np.where(v[lo] & v[hi], f0[lo] * (1 - w[:, 0]) + f0[hi] * w[:, 0], np.where(w[:, 0] < 0.5, f0[lo], f0[hi]))
    return f02, sp2, ap2

def speaker_profile(key, syls):
    """The reader's mean log envelope (for the tilt match) and his formant scale (from F3)."""
    path = os.path.join(CACHE, f"prof_{key}.npz")
    if os.path.exists(path):
        d = np.load(path)
        return d["env"], float(d["f3"])
    rng = np.random.RandomState(5)
    pick = rng.choice(len(syls), min(60, len(syls)), replace=False)
    envs = []
    for i in pick:
        f0, sp, ap = world(syls[i])
        v = f0 > 0
        if v.sum() > 3:
            envs.append(np.log(sp[v] + 1e-16).mean(0))
    env = np.mean(envs, 0)
    x, _ = speaker_audio(key)[0]
    snd = parselmouth.Sound(x[: 40 * SR], SR)
    fm = snd.to_formant_burg(0.01, 5, 5000)
    pt = snd.to_pitch(0.01, 60, 400)
    F3 = []
    for tt in np.arange(0.05, snd.duration - 0.05, 0.02):
        if (pt.get_value_at_time(tt) or 0) > 0:
            v = fm.get_value_at_time(3, tt)
            if v == v:
                F3.append(v)
    f3 = float(np.median(F3))
    np.savez(path, env=env, f3=f3)
    return env, f3

# ------------------------------------------------------------------ the mumble
def smooth(v, n):
    if n <= 1:
        return v
    k = np.hanning(n + 2)[1:-1]; k /= k.sum()
    p = n // 2
    return np.convolve(np.pad(v, (p, n - 1 - p), mode="edge"), k, mode="valid")

class Voice:
    def __init__(self, ident):
        self.name = ident
        self.cfg = IDENTITIES[ident]
        self.rng = np.random.RandomState(self.cfg["seed"])
        self.pool = {}
        self.breaths = {}
        self.prof = {}
        for k in self.cfg["breaths"]:
            self.breaths[k] = analyse_speaker(k)[1]
        for k in self.cfg["speakers"]:
            syls, brs = analyse_speaker(k)
            # usable syllables: voiced enough, loud enough, not too long
            loud = np.percentile([s["pk"] for s in syls], 90)
            self.pool[k] = [s for s in syls if s["vf"] >= 0.45 and s["pk"] > loud - 14]
            self.prof[k] = speaker_profile(k, syls)
        self.main = max(self.cfg["speakers"], key=lambda k: self.cfg["speakers"][k])
        self.used = set()

    def pick_syllables(self, n):
        """n syllables across the readers, never two that were neighbours in a reading."""
        ks = list(self.cfg["speakers"]); ws = np.array([self.cfg["speakers"][k] for k in ks])
        out = []
        tries = 0
        while len(out) < n and tries < 500:
            tries += 1
            k = ks[self.rng.choice(len(ks), p=ws / ws.sum())]
            pool = self.pool[k]
            s = pool[self.rng.randint(len(pool))]
            key = (s["spk"], s["chunk"], s["idx"])
            if key in self.used and tries < 400:
                continue
            if out:
                p = out[-1]
                if p["spk"] == s["spk"] and p["chunk"] == s["chunk"] and abs(p["idx"] - s["idx"]) <= 2:
                    continue
                if p["spk"] == s["spk"] and self.rng.rand() < 0.5:
                    continue  # prefer to change reader (and language) between syllables
            self.used.add(key)
            out.append(s)
        return out

    def unify(self, k, f0, sp, ap):
        """A reader's syllable brought to the identity's throat: formants scaled to the main reader's,
        the long-term spectral tilt matched (smoothly, at most +-6 dB)."""
        env_k, f3_k = self.prof[k]
        env_m, f3_m = self.prof[self.main]
        alpha = f3_m / f3_k
        alpha = float(np.clip(alpha, 0.9, 1.1))
        sp = warp_sp(sp, alpha)
        envw = np.log(warp_sp(np.exp(env_k)[None], alpha)[0] + 1e-16)
        d = smooth(env_m - envw, 41)
        d = np.clip(d - np.median(d), -1.4, 1.4)  # natural log (~ +-6 dB in power)
        return f0, sp * np.exp(d)[None], ap

    def phrase(self, nsyl, intensity=0.0, end_fall=1.0, whisper_all=False):
        """One murmured phrase (mono float64)."""
        c = self.cfg
        syls = self.pick_syllables(nsyl)
        parts = []
        for i, s in enumerate(syls):
            f0, sp, ap = world(s)
            if len(f0) < 6:
                continue
            f0, sp, ap = self.unify(s["spk"], f0, sp, ap)
            # level: each syllable to a common power, with a little natural variation
            v = f0 > 0
            pw_ = np.log(sp[v].sum(1)).mean() if v.any() else np.log(sp.sum(1)).mean()
            sp = sp * np.exp(-pw_ + self.rng.normal(0, 0.25))
            rev = False
            # reversed only if its loudness is symmetric (a reversed burst would suck in)
            pr = sp.sum(1)
            pkp = int(np.argmax(pr))
            if 0.35 < pkp / len(pr) < 0.65 and self.rng.rand() < 0.3:
                f0, sp, ap = f0[::-1].copy(), sp[::-1].copy(), ap[::-1].copy()
                rev = True
            # tempo: murmured is quicker and reduced; the identity's own pace; the last syllable drawn out
            dur = len(f0) * FP / 1000
            want = c["syl_s"] / (1 + 0.15 * intensity) * self.rng.uniform(0.85, 1.15)
            ratio = float(np.clip(want / dur, 0.8, 1.7))
            if i == len(syls) - 1:
                ratio *= 1.3 + 0.2 * self.rng.rand()
            f0, sp, ap = resample_frames((f0, sp, ap), ratio)
            whisper = whisper_all or (self.rng.rand() < c["whisper"] * (1 - 0.5 * intensity)) or \
                (i == len(syls) - 1 and self.rng.rand() < 0.45)
            parts.append([f0, sp, ap, whisper, rev, s])
        # join: cross-fade the envelopes over 4 frames at each joint (no clicks, no gaps)
        F0, SP, AP, WH, MICRO = [], [], [], [], []
        for f0, sp, ap, wh, rev, s in parts:
            v = f0 > 0
            med = np.median(f0[v]) if v.any() else 1.0
            micro = np.where(v, np.log2(np.maximum(f0, 1) / med) * 12, 0.0)  # its own melody, semitones
            F0.append(v.astype(float)); SP.append(sp); AP.append(ap); WH.append(np.full(len(f0), wh)); MICRO.append(micro)
        n = sum(len(a) for a in F0)
        vu = np.concatenate(F0); sp = np.concatenate(SP); ap = np.concatenate(AP); wh = np.concatenate(WH); micro = np.concatenate(MICRO)
        lsp = np.log(sp + 1e-16)
        pos = 0
        for a in F0[:-1]:
            pos += len(a)
            for j in range(-3, 3):
                if 0 < pos + j < n - 1:
                    w = (j + 3.5) / 7
                    lsp[pos + j] = (1 - 0.6) * lsp[pos + j] + 0.6 * ((1 - w) * lsp[max(0, pos - 4)] + w * lsp[min(n - 1, pos + 3)])
        lsp = np.apply_along_axis(lambda col: smooth(col, 3), 0, lsp)
        sp = np.exp(lsp)
        # voicing: short holes and blips cleaned
        vu = smooth(vu, 5) > 0.5
        # the phrase's melody: starts a touch up, declines, falls at the end; one soft accent
        tt = np.linspace(0, 1, n)
        rng_st = c["range"] * (1 + 0.5 * intensity)
        st = rng_st * (0.35 - 0.55 * tt)
        acc = self.rng.uniform(0.15, 0.6)
        st += rng_st * 0.45 * np.exp(-0.5 * ((tt - acc) / 0.09) ** 2)
        st -= end_fall * rng_st * 0.9 * np.clip((tt - 0.72) / 0.28, 0, 1) ** 1.5
        st += 0.35 * np.clip(micro, -3, 3)  # a little of the reader's own micro-melody
        st += 1.2 * intensity
        st += smooth(self.rng.normal(0, 0.08, n), 7)  # jitter-scale wander
        tr_rate, tr_depth = c["tremor"]
        if tr_depth > 0:
            ph = self.rng.uniform(0, 2 * np.pi)
            st += tr_depth * np.sin(2 * np.pi * tr_rate * np.arange(n) * FP / 1000 + ph) * (0.6 + 0.4 * smooth(self.rng.rand(n), 41))
        f0 = c["f0"] * 2 ** (st / 12)
        f0 = np.where(vu & ~wh.astype(bool), f0, 0.0)
        # breath: the aperiodicity lifted (air through the folds); whispered syllables all air
        br = np.clip(c["breath"] - 0.25 * intensity, 0.05, 0.95)
        ap = 1 - (1 - ap) * (1 - br)
        ap = np.where(wh[:, None].astype(bool), np.maximum(ap, 0.999), ap)
        # a whisper carries less: quieter and darker than the voiced syllables around it
        fr = np.arange(sp.shape[1]) * SR / 2 / (sp.shape[1] - 1)
        wtilt = (0.35 * np.clip(1 - (fr - 800) / 3000, 0.25, 1))[None]
        sp = np.where(wh[:, None].astype(bool), sp * wtilt, sp)
        # the end of the phrase sinks into air
        tail = np.clip((tt - 0.8) / 0.2, 0, 1)[:, None]
        ap = ap * (1 - tail) + tail * np.maximum(ap, 0.9)
        # soft onset and an un-hurried decay
        env = np.minimum(1, tt / 0.08) ** 1.5 * (1 - 0.55 * np.clip((tt - 0.65) / 0.35, 0, 1) ** 1.3)
        sp = sp * (env[:, None] ** 2)
        y = pw.synthesize(np.ascontiguousarray(f0), np.ascontiguousarray(sp), np.ascontiguousarray(ap), SR, FP)
        return self.finish(y, intensity)

    def finish(self, y, intensity=0.0):
        """Close and dark: plosive bursts softened, a low-pass, a little warmth, no room."""
        c = self.cfg
        lp = c["lp"] * (1 + 0.15 * intensity)
        y = filt(y, ("hp", 75.0, 0.7), ("lp", lp, 0.7), ("lp", lp * 1.3, 0.7), ("highshelf", lp * 0.8, 0.7, -6.0),
                 ("lowshelf", 220.0, 0.7, 2.5))
        # transient softening: a fast compressor on the envelope
        envl = np.abs(signal.hilbert(y))
        envs = smooth(envl, int(0.012 * SR) | 1)
        envslow = smooth(envl, int(0.08 * SR) | 1)
        g = np.minimum(1.0, (envslow * 1.6 + 1e-9) / (envs + 1e-9))
        y = y * smooth(g, int(0.004 * SR) | 1)
        return fade(y, 0.02, 0.06)


# ------------------------------------------------------------------ loudness
def momentary_max(x):
    """The loudest 400 ms of a sound (LUFS, BS.1770 momentary): how loud it is heard."""
    y = kweight(x)
    blk, hop = int(0.4 * SR), int(0.05 * SR)
    if len(y) < blk:
        y = np.concatenate([y, np.zeros(blk - len(y))])
    return max(-0.691 + 10 * np.log10(np.mean(y[i:i + blk] ** 2) + 1e-20) for i in range(0, len(y) - blk + 1, hop))

_kw = None
def kweight(x):
    global _kw
    if _kw is None:
        G, Q, fc = 3.999843853973347, 0.7071752369554196, 1681.974450955533
        K = np.tan(np.pi * fc / SR); Vh = 10 ** (G / 20); Vb = Vh ** 0.4996667741545416
        a0 = 1 + K / Q + K * K
        b1 = np.array([(Vh + Vb * K / Q + K * K) / a0, 2 * (K * K - Vh) / a0, (Vh - Vb * K / Q + K * K) / a0])
        a1 = np.array([1.0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0])
        Q, fc = 0.5003270373238773, 38.13547087602444
        K = np.tan(np.pi * fc / SR); a0 = 1 + K / Q + K * K
        b2, a2 = np.array([1.0, -2.0, 1.0]), np.array([1.0, 2 * (K * K - 1) / a0, (1 - K / Q + K * K) / a0])
        _kw = (b1, a1, b2, a2)
    b1, a1, b2, a2 = _kw
    return signal.lfilter(b2, a2, signal.lfilter(b1, a1, x))

def to_level(x, target):
    """Set a sound so its loudest 400 ms sits at target LUFS; peaks kept under -1 dBTP softly."""
    for _ in range(4):
        x = x * 10 ** ((target - momentary_max(x)) / 20)
        if np.max(np.abs(x)) > 10 ** (-1.5 / 20):
            x = limit(x, -1.5)
        if abs(momentary_max(x) - target) < 0.3:
            break
    return x

# Loudness of each kind (max momentary LUFS). The mumble is quiet: ~8 dB under the efforts.
LEVELS = {
    "mumble": -25.5, "mumble_charged": -22.5, "release_breath": -25.5, "breath_in": -28.0,
    "exhale_small": -25.0, "exhale_medium": -22.0, "exhale_large": -19.5, "strain_loop": -23.0,
    "pain_light": -20.5, "pain_heavy": -18.5, "burn": -18.5, "cold_gasp": -21.0, "limb_lost": -17.5,
    "pant_loop": -24.0, "death": -22.0,
}

# ------------------------------------------------------------------ breath and voice pieces
def nucleus(v, min_frames=14):
    """A vowel: the middle of the longest voiced run of a syllable of the identity's own readers (WORLD)."""
    for _ in range(200):
        k = v.main if v.rng.rand() < 0.7 else list(v.cfg["speakers"])[v.rng.randint(len(v.cfg["speakers"]))]
        s = v.pool[k][v.rng.randint(len(v.pool[k]))]
        f0, sp, ap = world(s)
        vv = f0 > 0
        best, cur, bs = 0, 0, 0
        for i, b in enumerate(vv):
            cur = cur + 1 if b else 0
            if cur > best:
                best, bs = cur, i - cur + 1
        if best >= min_frames:
            a = bs + best // 6; b = bs + best - best // 6
            f0, sp, ap = v.unify(k, f0[a:b], sp[a:b], ap[a:b])
            p = np.log(sp.sum(1)).mean()
            return f0, sp * np.exp(-p), ap
    raise SystemExit("no vowel")

def voiced_breath(v, dur, f0_from, f0_to, h_on=0.3, h_off=0.3, breath=0.5, attack=0.04, decay=0.15, press=0.0,
                  shake=(0.0, 0.0), lp=None, darken=1.0):
    """A breath with (some) voice in it: "hh-uh", "hm", a sigh. Real vowels of the identity's readers, chained
    (never stretched more than ~1.6x, so the throat keeps moving), their own micro-melody kept under a pitch drawn
    from f0_from to f0_to (Hz); whispered at the head (h_on) and the tail (h_off) of its length."""
    need = dur / 1.6
    F, S, A = [], [], []
    got = 0.0
    while got < need or not F:
        f0, sp, ap = nucleus(v)
        F.append(f0); S.append(np.log(sp + 1e-16)); A.append(ap)
        got += len(f0) * FP / 1000
        if len(F) >= 5:
            break
    # join with 4-frame cross-fades
    f0c, lsp, apc = F[0], S[0], A[0]
    for f0, ls, ap in zip(F[1:], S[1:], A[1:]):
        k = min(4, len(f0) // 2, len(f0c) // 2)
        w = np.linspace(0, 1, k)[:, None]
        lsp = np.concatenate([lsp[:-k], lsp[-k:] * (1 - w) + ls[:k] * w, ls[k:]])
        apc = np.concatenate([apc[:-k], apc[-k:] * (1 - w) + ap[:k] * w, ap[k:]])
        f0c = np.concatenate([f0c[:-k], np.sqrt(f0c[-k:] * f0[:k]), f0[k:]])
    micro = f0c / np.median(f0c[f0c > 0])
    n = max(4, int(dur * 1000 / FP))
    f0, sp, ap = resample_frames((micro * 100.0, np.exp(lsp), apc), n / len(f0c))
    micro = np.where(f0 > 0, f0 / 100.0, 1.0)
    n = len(f0)
    tt = np.linspace(0, 1, n)
    curve = f0_from * (f0_to / f0_from) ** (tt ** 0.8)
    curve = curve * micro ** 0.7 * 2 ** (smooth(v.rng.normal(0, 0.25, n), 5) / 12)
    if shake[1] > 0:
        curve *= 2 ** (shake[1] * np.sin(2 * np.pi * shake[0] * np.arange(n) * FP / 1000 + v.rng.rand() * 6) / 12)
    voiced = (tt >= h_on) & (tt <= 1 - h_off)
    f0n = np.where(voiced, curve, 0.0)
    ap = 1 - (1 - ap) * (1 - np.clip(breath - press, 0.02, 0.98))
    ap = np.where(voiced[:, None], ap, 0.999)
    fr = np.arange(sp.shape[1]) * SR / 2 / (sp.shape[1] - 1)
    air = (0.4 * np.clip(1 - (fr - 1000) / 4000, 0.3, 1))[None]
    sp = np.where(voiced[:, None], sp, sp * air)
    # shimmer, and the highs falling away as the breath runs out
    sp = sp * np.exp(smooth(v.rng.normal(0, 0.18, n), 5))[:, None]
    sp = sp * np.exp(-darken * 1.2 * tt[:, None] * np.clip(fr / 3000, 0, 1.5)[None])
    env = np.minimum(1, (tt * n * FP / 1000) / max(attack, 0.005)) * np.exp(-np.maximum(0, tt - (1 - decay / dur)) * dur / max(decay, 0.01) * 2.5)
    env = smooth(env, 3)
    if press > 0:
        sp = sp * (1 + press * np.clip((fr - 600) / 2000, 0, 1) * 0.8)[None]  # a pressed voice is brighter
    y = pw.synthesize(np.ascontiguousarray(f0n), np.ascontiguousarray(sp * env[:, None] ** 2), np.ascontiguousarray(ap), SR, FP)
    lp = lp or v.cfg["lp"] * 1.3
    y = filt(y, ("hp", 80.0, 0.7), ("lp", lp, 0.7), ("lowshelf", 220.0, 0.7, 2.0))
    return fade(y, 0.005, 0.04)

def trim_breath(x):
    """A breath cut clean: only the swell of air around its loudest part, no voice or click of the words beside it."""
    hop = int(0.005 * SR)
    air = filt(x, ("hp", 700.0, 0.7), ("lp", 7000.0, 0.7))
    low = filt(x, ("hp", 70.0, 0.7), ("lp", 400.0, 0.7))
    n = len(x) // hop
    ea = np.array([np.sqrt(np.mean(air[i * hop:(i + 2) * hop] ** 2)) for i in range(n)]) + 1e-9
    el = np.array([np.sqrt(np.mean(low[i * hop:(i + 2) * hop] ** 2)) for i in range(n)]) + 1e-9
    da = smooth(20 * np.log10(ea), 5); dl = smooth(20 * np.log10(el), 5)
    pk = int(np.argmax(da))
    ok = (da > da[pk] - 24) & (dl < da + 4)
    # impulsive frames (a click, a plosive): a jump of 12 dB in 10 ms
    jump = np.zeros(n, bool); jump[2:] = (da[2:] - da[:-2]) > 12
    ok &= ~jump
    a = pk
    while a > 0 and ok[a - 1]:
        a -= 1
    b = pk
    while b < n - 1 and ok[b + 1]:
        b += 1
    return fade(x[a * hop:(b + 1) * hop], 0.03, 0.06)

def reader_breath(v, prefer=None):
    """A real breath of one of the identity's readers, taken between his sentences."""
    ks = [k for k in v.cfg["breaths"] if v.good_breaths(k)]
    if prefer and prefer in ks:
        ks = [prefer] * 2 + ks
    k = ks[v.rng.randint(len(ks))]
    good = v.good_breaths(k)
    b = good[v.rng.randint(len(good))]
    return b["xt"]

def take(path):
    x = decode(path)
    a = np.abs(x)
    th = a.max() * 10 ** (-50 / 20)
    nz = np.where(a > th)[0]
    return x[max(0, nz[0] - 200): nz[-1] + 400] if len(nz) else x

def f0_median(x):
    p = parselmouth.Sound(x, SR).to_pitch(0.01, 60, 500).selected_array["frequency"]
    p = p[p > 0]
    return float(np.median(p)) if len(p) else 0.0

def restrain(v, x, target_f0, max_s=None, tempo=1.0):
    """A performed take held back: brought to the identity's register (Rubber Band, the formants kept),
    its scream taken off the top (no higher than the target), shortened, and kept close and warm."""
    f = f0_median(x)
    r = 1.0 if f <= 0 else float(np.clip(target_f0 / f, 0.63, 1.12))
    x = rb(x, pitch=r, tempo=tempo * v.cfg.get("take_tempo", 1.0), formant=True)
    tr_rate, tr_depth = v.cfg["tremor"]
    if tr_depth > 0:
        x = ff(x, f"vibrato=f={tr_rate}:d={min(0.06, tr_depth / 10):.3f}")
    if max_s and len(x) > max_s * SR:
        x = x[: int(max_s * SR)]
        x = fade(x, 0.0, 0.12)
    x = filt(x, ("hp", 85.0, 0.7), ("lp", 6500.0, 0.7), ("highshelf", 3500.0, 0.7, -4.0), ("lowshelf", 250.0, 0.7, 1.5))
    if centroid(x) > 750:  # a bright, pressed take (an actor's shout) brought nearer a man hurt
        x = filt(x, ("highshelf", 2200.0, 0.7, -6.0), ("lp", 5000.0, 0.7))
    # a gentle compressor: the hardest edge of the shout softened
    env = smooth(np.abs(x), int(0.02 * SR) | 1)
    thr = np.percentile(env, 90) * 0.6
    g = np.where(env > thr, (thr / (env + 1e-12)) ** 0.35, 1.0)
    x = x * smooth(g, int(0.01 * SR) | 1)
    return fade(x, 0.003, 0.05)

def loopify(x, xf=0.3):
    """A seamless loop: the tail cross-faded (equal power) into the head."""
    n = int(xf * SR)
    head, body, tail = x[:n], x[n:len(x) - n], x[len(x) - n:]
    w = np.linspace(0, 1, n)
    joint = tail * np.cos(w * np.pi / 2) + head * np.sin(w * np.pi / 2)
    return np.concatenate([body, joint])  # last sample flows into body[0]

def seam_corr(x, n=2048):
    """How well the end of a loop meets its start: correlation of the last and first n samples' envelopes,
    and the jump at the joint relative to the RMS."""
    a, b = x[-n:], x[:n]
    steps = np.abs(np.diff(np.concatenate([a, b])))
    jump = abs(x[-1] - x[0]) / (np.percentile(steps, 95) + 1e-12)
    ea = 20 * np.log10(np.sqrt(np.mean(a ** 2)) + 1e-12); eb = 20 * np.log10(np.sqrt(np.mean(b ** 2)) + 1e-12)
    return float(jump), float(abs(ea - eb))

# ------------------------------------------------------------------ the sets
TAKES = {  # performed takes per identity, each wizard one man's throat. None of the takes Wrecksmith's men
    # (gladiators) are made of: conquest's human-attack / human-hurt / human-rough-hurt / human-death are left out.
    "adept": {  # Warfork's male player voice (Team Forbidden, CC0)
        "light": ["W:pain25", "W:dash_2", "W:wj_1", "W:dash_1"],
        "heavy": ["W:fall_2", "W:death@0.5", "W:fall_1"],
        "burn": ["W:pain25", "W:dash_1", "W:wj_1"],
        "limb": ["W:death", "W:falldeath@1.2", "W:fall_2"],
        "death": ["W:fall_1@0.6", "W:death@0.6", "W:fall_2@0.6"],
    },
    "scholar": {  # The Motion Monkey's vocal pack (CC0), the lower takes
        "light": ["M:Hit6", "M:Hit1@0.45", "M:Hit3@0.45", "M:Hit4@0.45"],
        "heavy": ["M:Hit1", "M:Hit2", "M:Hit11", "M:Hit24"],
        "burn": ["M:Hit3", "M:Hit4", "M:Hit6"],
        "limb": ["M:Death2", "M:Death10", "M:Death9"],
        "death": ["M:Death7@0.9", "M:Death8", "M:Death9"],
    },
    "master": {  # Freesound by way of conquest: Halgrimm, "human grunts 3" (rough-attack); aphexx_ (rough-death-2, -3)
        "light": ["C:human-rough-attack-1", "C:human-rough-attack-4@0.45", "C:human-rough-death-2@0.4", "C:human-rough-attack-2"],
        "heavy": ["C:human-rough-attack-4", "C:human-rough-death-2@0.9", "C:human-rough-death-3@0.9", "C:human-rough-attack-3"],
        "burn": ["C:human-rough-attack-1", "C:human-rough-attack-2", "C:human-rough-death-3@0.6"],
        "limb": ["C:human-rough-death-3", "C:human-rough-death-2", "C:human-rough-attack-4"],
        "death": ["C:human-rough-death-2", "C:human-rough-attack-3", "C:human-rough-attack-4"],
    },
}
# Each identity's register for the performed takes (Hz): light pain, heavy pain, a cry
REGISTER = {"adept": (185.0, 215.0, 250.0), "scholar": (150.0, 175.0, 205.0), "master": (118.0, 135.0, 160.0)}
PANT = {"adept": (["breath-1", "breath-2", "breath-3"], 1.0, 1.06), "scholar": (["breath-2", "breath-3", "breath-1"], 0.92, 0.95),
        "master": (["breath-3", "breath-1", "breath-2"], 0.82, 0.89)}  # (cuts, tempo, formant scale)

def take_of(code):
    """A performed take: "W:<warfork male>" or "C:<conquest cut>", "@s" keeps only its first s seconds."""
    lim = None
    if "@" in code:
        code, lim = code.split("@"); lim = float(lim)
    x = take(take_path(code))
    if code.startswith("M:"):
        x = ff(x, "afftdn=nr=12:nf=-45:tn=1")  # the arcade pack's hiss
    if lim and len(x) > lim * SR:
        x = fade(x[: int(lim * SR)], 0.0, 0.08)
    return x

def take_path(code):
    kind, name = code.split(":")
    if kind == "W":
        return os.path.join(SRC, "cc0pool/warfork-cc0/sounds/players/male", name + ".ogg")
    if kind == "M":
        return os.path.join(SRC, "cc0pool/MMRetroArcadeSoundsPack1_0_5/Vocal/wav", name + ".wav")
    files = glob.glob(os.path.join(SRC, "conquest/client/sounds", name + ".*.mp3"))
    return files[0]

def build_identity(ident, out, report):
    v = Voice(ident)
    c = v.cfg
    lo, hi, cry = REGISTER[ident]
    files = {}

    def put(kind, i, x, loop=False):
        x = to_level(x, LEVELS[kind])
        name = f"{ident}_{kind}_{i + 1:02d}"
        files.setdefault(kind, []).append((name, x, loop))

    # THE MUMBLE: phrases of 2-6 syllables, 0.6-2.5 s
    n_ok = 0
    tries = 0
    while n_ok < 16 and tries < 80:
        tries += 1
        nsyl = int(v.rng.choice([2, 3, 3, 4, 4, 5, 5, 6, 6]))
        y = v.phrase(nsyl, intensity=0.0, end_fall=v.rng.uniform(0.7, 1.2))
        d = len(y) / SR
        if 0.6 <= d <= 2.5:
            put("mumble", n_ok, y); n_ok += 1
    n_ok = 0
    while n_ok < 8:
        nsyl = int(v.rng.choice([4, 5, 5, 6, 6]))
        y = v.phrase(nsyl, intensity=1.0, end_fall=v.rng.uniform(0.5, 0.9))
        if 0.6 <= len(y) / SR <= 2.5:
            put("mumble_charged", n_ok, y); n_ok += 1
    # the release: the last word breathed out
    for i in range(4):
        w = v.phrase(int(v.rng.choice([1, 2])), intensity=0.2, end_fall=1.3, whisper_all=bool(i % 2))
        ex = voiced_breath(v, v.rng.uniform(0.35, 0.55), c["f0"] * 1.02, c["f0"] * 0.85, h_on=0.0, h_off=0.55,
                           breath=0.85, attack=0.03, decay=0.3)
        y = np.concatenate([w[: len(w) - int(0.03 * SR)], np.zeros(int(0.01 * SR)), ex * 0.7])
        put("release_breath", i, v.finish(y))

    # the breath in, at the start of a stroke: the readers' own breaths
    for i in range(5):
        b = reader_breath(v, v.cfg["breaths"][0])
        if ident == "master":
            b = rb(b, tempo=0.85, formant=True)
        b = filt(b, ("hp", 120.0, 0.7), ("lp", 5500.0, 0.7))
        put("breath_in", i, fade(b, 0.03, 0.08))

    # the release efforts: a soft "hh", a breathy "hm", a firm "hh-uh" (never a roar)
    for i in range(4):
        put("exhale_small", i, voiced_breath(v, v.rng.uniform(0.3, 0.45), c["f0"] * 1.0, c["f0"] * 0.85, h_on=0.0,
                                             h_off=0.0, breath=0.995, attack=0.02, decay=0.3))
    for i in range(4):
        put("exhale_medium", i, voiced_breath(v, v.rng.uniform(0.3, 0.42), c["f0"] * 1.12, c["f0"] * 0.9, h_on=0.22,
                                              h_off=0.3, breath=0.6, attack=0.02, decay=0.2))
    for i in range(4):
        put("exhale_large", i, voiced_breath(v, v.rng.uniform(0.34, 0.46), c["f0"] * 1.4, c["f0"] * 1.05, h_on=0.18,
                                             h_off=0.18, breath=0.3, press=0.15, attack=0.012, decay=0.14, lp=c["lp"] * 1.6))

    # strain while holding a Beam: a closed-mouth pressed hum with tight breaths out and in (a loop)
    for i in range(3):
        seq = []
        for j in range(3):
            hum = voiced_breath(v, v.rng.uniform(0.7, 1.1), c["f0"] * 1.25, c["f0"] * 1.15, h_on=0.05, h_off=0.1, breath=0.35,
                                press=0.1, attack=0.08, decay=0.2, shake=(7.0 + v.rng.rand(), 0.45), lp=900.0)
            out_ = voiced_breath(v, v.rng.uniform(0.3, 0.45), c["f0"], c["f0"] * 0.9, h_on=0.0, h_off=0.0, breath=0.995,
                                 attack=0.02, decay=0.2, lp=2500.0)
            inn = filt(reader_breath(v), ("hp", 200.0, 0.7))[: int(0.4 * SR)]
            seq += [hum, out_ * 0.6, np.zeros(int(0.05 * SR)), fade(inn, 0.02, 0.05) * 0.5]
        y = np.concatenate(seq)
        put("strain_loop", i, loopify(y, 0.25), loop=True)

    # pain, light and heavy (performed takes, held back)
    for i, code in enumerate(TAKES[ident]["light"]):
        put("pain_light", i, restrain(v, take_of(code), lo, max_s=0.7))
    for i, code in enumerate(TAKES[ident]["heavy"]):
        put("pain_heavy", i, restrain(v, take_of(code), hi, max_s=1.1))
    # burn: a sharp hiss in through the teeth, then the pain
    for i, code in enumerate(TAKES[ident]["burn"]):
        hiss = filt(reader_breath(v), ("hp", 2200.0, 0.9))
        hiss = rb(hiss, tempo=1.25, formant=True)[: int(0.3 * SR)]
        hiss = fade(hiss / (np.max(np.abs(hiss)) + 1e-9) * 0.35, 0.03, 0.02)
        p = restrain(v, take_of(code), hi * 1.05, max_s=0.8)
        p = p / (np.max(np.abs(p)) + 1e-9)
        put("burn", i, np.concatenate([hiss, np.zeros(int(0.03 * SR)), p]))
    # the cold: a shuddering gasp in, a trembling breath out
    for i in range(3):
        b = rb(reader_breath(v), tempo=1.5, formant=True)
        t = np.arange(len(b)) / SR
        b = b * (0.55 + 0.45 * np.abs(np.sin(2 * np.pi * (5.5 + v.rng.rand()) * t)))  # the chest catching
        b = b / (np.max(np.abs(b)) + 1e-9)
        ex = voiced_breath(v, v.rng.uniform(0.6, 0.8), c["f0"] * 1.05, c["f0"] * 0.9, h_on=0.0, h_off=0.0, breath=0.995,
                           attack=0.05, decay=0.3, lp=3000.0)
        t2 = np.arange(len(ex)) / SR
        ex = ex * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * (6.5 + v.rng.rand()) * t2)))
        ex = ex / (np.max(np.abs(ex)) + 1e-9) * 0.55
        put("cold_gasp", i, np.concatenate([fade(b, 0.01, 0.03), np.zeros(int(0.12 * SR)), ex]))
    # a limb lost: a real cry, short
    for i, code in enumerate(TAKES[ident]["limb"]):
        put("limb_lost", i, restrain(v, take_of(code), cry, max_s=1.2))
    # exhausted (low mana): panting, a loop
    cuts, tempo, fscale = PANT[ident]
    for i, cut in enumerate(cuts):
        x = take(glob.glob(os.path.join(SRC, "conquest/client/sounds", cut + ".*.mp3"))[0])
        # the throat's size: formants scaled by fscale (pitch moved, then the time put back)
        x = rb(x, pitch=fscale, tempo=tempo, formant=False)
        x = filt(x, ("hp", 100.0, 0.7), ("lp", 6000.0, 0.7), ("highshelf", 3000.0, 0.7, -3.0))
        put("pant_loop", i, loopify(x, 0.3), loop=True)
    # death: quiet and final: a low last moan, then the breath going out of him
    for i, code in enumerate(TAKES[ident]["death"]):
        m = restrain(v, take_of(code), lo * 0.85, max_s=0.9, tempo=0.85)
        m = m / (np.max(np.abs(m)) + 1e-9)
        last = voiced_breath(v, v.rng.uniform(0.9, 1.3), c["f0"] * 0.95, c["f0"] * 0.7, h_on=0.0, h_off=0.5, breath=0.8,
                             attack=0.06, decay=0.8, lp=2400.0)
        last = last / (np.max(np.abs(last)) + 1e-9) * 0.35
        put("death", i, np.concatenate([m * 0.8, np.zeros(int(0.15 * SR)), last]))

    for kind, lst in files.items():
        for name, x, loop in lst:
            path = os.path.join(out, name + ".ogg")
            write_ogg(path, x)
            report.append(measure(name, ident, kind, x, loop))
    return files

def good_breaths(self, k):
    """The cleanest breaths of a reader: air, no voice, no click, a swell (not a hiss of tape)."""
    if not hasattr(self, "_gb"):
        self._gb = {}
    if k in self._gb:
        return self._gb[k]
    out = []
    for b in self.breaths[k]:
        x = trim_breath(b["x"].astype(np.float64))
        if len(x) < 0.22 * SR:
            continue
        b = dict(b, xt=x)
        env = smooth(np.abs(x), int(0.01 * SR) | 1)
        crest = np.max(np.abs(x)) / (np.sqrt(np.mean(x ** 2)) + 1e-12)
        e = 20 * np.log10(env + 1e-9)
        swell = e[len(e) // 3: 2 * len(e) // 3].mean() - 0.5 * (e[: len(e) // 8].mean() + e[-len(e) // 8:].mean())
        if crest < 6.0 and swell > 6.0:
            out.append(b)
    self._gb[k] = out
    return self._gb[k]
Voice.good_breaths = good_breaths

def write_ogg(path, x):
    x = np.asarray(x, dtype=np.float64)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f64le", "-ar", str(SR), "-ac", "1", "-i", "-", "-fflags", "+bitexact", "-flags:a", "+bitexact", "-c:a", "libvorbis",
                    "-q:a", "6", path], input=x.tobytes(), check=True)

def measure(name, ident, kind, x, loop):
    if len(x) < 0.25 * SR:
        raise SystemExit(f"{name}: too short ({len(x) / SR:.3f} s)")
    p = parselmouth.Sound(x, SR).to_pitch(0.01, 60, 500).selected_array["frequency"]
    p = p[p > 0]
    hop = int(0.01 * SR)
    fr = np.array([np.sqrt(np.mean(x[i:i + hop] ** 2)) for i in range(0, len(x) - hop, hop)])
    fdb = 20 * np.log10(fr + 1e-12)
    m = {"file": name + ".ogg", "identity": ident, "kind": kind, "dur_s": round(len(x) / SR, 3),
         "lufs_momentary_max": round(momentary_max(x), 2), "true_peak_db": round(float(true_peak_db(x)), 2),
         "f0_median": round(float(np.median(p)), 1) if len(p) else 0, "f0_p5": round(float(np.percentile(p, 5)), 1) if len(p) else 0,
         "f0_p95": round(float(np.percentile(p, 95)), 1) if len(p) else 0, "voiced_s": round(len(p) * 0.01, 2),
         "floor_db": round(float(np.percentile(fdb, 3)), 1),
         "centroid_hz": round(float(centroid(x)), 0)}
    if loop:
        j, d = seam_corr(x)
        m["loop"] = True
        m["seam_jump_rel"] = round(j, 3); m["seam_level_diff_db"] = round(d, 2)
    return m

def centroid(x):
    f, P = signal.welch(x, SR, nperseg=2048)
    return float((f * P).sum() / (P.sum() + 1e-20))

REEL_SET = ["mumble_charged", "release_breath", "breath_in", "exhale_small", "exhale_medium", "exhale_large", "strain_loop",
            "pain_light", "pain_heavy", "burn", "cold_gasp", "limb_lost", "pant_loop", "death"]

def reel(wdir, mp3, png, tuning="data/tuning.json"):
    """The listening reel: each wizard in turn, 6 s of his mumble strung as the game strings it (the gaps from
    data/tuning.json), then one take of each sound of his set; 0.5 s of silence between the wizards."""
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt
    tun = json.load(open(tuning, encoding="utf8"))
    g0, g1 = tun["voice.mumble_gap_min_s"]["value"], tun["voice.mumble_gap_max_s"]["value"]
    rng = np.random.RandomState(4)
    rows = []
    for ident in IDENTITIES:
        parts, labels, t = [], [], 0.0
        phrases = sorted(glob.glob(os.path.join(wdir, f"{ident}_mumble_[0-9]*.ogg")))
        k = 0
        while t < 6.0:
            x = decode(phrases[k % len(phrases)]); k += 1
            if t + len(x) / SR > 6.0 and t > 4.5:
                break
            parts.append(x); t += len(x) / SR
            gap = np.zeros(int(rng.uniform(g0, g1) * SR)); parts.append(gap); t += len(gap) / SR
        labels.append((0.0, t, "mumble while drawing"))
        for kind in REEL_SET:
            f = sorted(glob.glob(os.path.join(wdir, f"{ident}_{kind}_01.ogg")))[0]
            x = decode(f)
            if kind in ("strain_loop",):
                x = fade(x[: int(3.0 * SR)], 0.0, 0.3)
            labels.append((t, t + len(x) / SR, kind.replace("_", " ")))
            parts.append(x); t += len(x) / SR
            parts.append(np.zeros(int(0.3 * SR))); t += 0.3
        rows.append((ident, np.concatenate(parts), labels))
    full = []
    for i, (ident, x, _) in enumerate(rows):
        full.append(x)
        if i < len(rows) - 1:
            full.append(np.zeros(int(0.5 * SR)))
    y = np.concatenate(full)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f64le", "-ar", str(SR), "-ac", "1", "-i", "-", "-c:a", "libmp3lame",
                    "-b:a", "192k", mp3], input=y.tobytes(), check=True)
    fig, axs = plt.subplots(len(rows), 1, figsize=(26, 4.2 * len(rows)))
    for ax, (ident, x, labels) in zip(axs, rows):
        f, tt, S = signal.spectrogram(x, SR, nperseg=1024, noverlap=1024 - 256)
        S = 10 * np.log10(S + 1e-14); m = f <= 6000
        ax.pcolormesh(tt, f[m] / 1000, S[m], vmin=S.max() - 75, vmax=S.max(), cmap="magma", shading="auto")
        il, st = lufs(x[: int(labels[0][1] * SR)])
        ax.set_title(f"{ident}  ({IDENTITIES[ident]['f0']:.0f} Hz murmur; mumble bed {il:.1f} LUFS integrated, {st:.1f} LUFS short-term max)",
                     loc="left", fontsize=12)
        ax.set_ylabel("kHz"); ax.set_ylim(0, 6)
        for i, (a, b, lab) in enumerate(labels):
            ax.axvline(a, color="w", lw=0.6, alpha=0.6)
            ax.text((a + b) / 2, 5.6 - 0.45 * (i % 2), lab, color="w", ha="center", va="top", fontsize=8,
                    bbox=dict(facecolor="black", alpha=0.5, pad=1, lw=0))
        ax.set_xlim(0, len(x) / SR)
    axs[-1].set_xlabel("seconds (each wizard's row starts at 0; 0.5 s of silence between the rows in the mp3)")
    plt.tight_layout(); plt.savefig(png, dpi=70)
    return len(y) / SR

def main():
    global SRC, CACHE
    ap_ = argparse.ArgumentParser()
    ap_.add_argument("--src", required=True)
    ap_.add_argument("--out", default="art/audio/wizard_voices")
    ap_.add_argument("--cache", default=None)
    ap_.add_argument("--only", default="adept,scholar,master")
    ap_.add_argument("--reel", nargs=2, metavar=("MP3", "PNG"), help="only make the listening reel from --out")
    a = ap_.parse_args()
    if a.reel:
        print("reel", reel(a.out, *a.reel), "s")
        return
    SRC = os.path.abspath(a.src)
    CACHE = a.cache or os.path.join(SRC, ".wizard_voice_cache")
    os.makedirs(CACHE, exist_ok=True)
    os.makedirs(a.out, exist_ok=True)
    report = []
    for ident in a.only.split(","):
        for f in glob.glob(os.path.join(a.out, f"{ident}_*.ogg")):
            os.remove(f)
        build_identity(ident, a.out, report)
        print(ident, "done", flush=True)
    man = os.path.join(a.out, "manifest.json")
    old = json.load(open(man))["files"] if os.path.exists(man) else []
    keep = [m for m in old if m["identity"] not in a.only.split(",")]
    allm = sorted(keep + report, key=lambda m: m["file"])
    json.dump({"_about": "Made by tools/build_wizard_voices.py: every wizard voice file with its measured loudness "
                         "(max momentary LUFS), true peak, length, pitch (f0, Hz) and, for loops, the seam. "
                         "Sources and licences: art/CREDITS.md, 'Wizard voices'.", "files": allm},
              open(man, "w"), indent=1, ensure_ascii=True)

if __name__ == "__main__":
    main()
