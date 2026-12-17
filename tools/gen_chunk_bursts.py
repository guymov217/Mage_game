#!/usr/bin/env python3
"""Pre-mixed voxel chunk bursts for the destruction system (docs/tech/destruction.md section 13, docs/style/sound_style.md
section 3): the grain bank (art/audio/sfx/chunk_<material>_<size>_<take>.wav, made by tools/gen_sfx.py on the
sound/sfx-voxel branch) mixed by data/sound_chunks.json's rules into a few bursts per material and size of event, so the
game plays one file per event instead of mixing up to 24 grains in GDScript (that costs 20-30 ms of a frame).

    python3 tools/gen_chunk_bursts.py           # writes art/audio/sfx/chunk_burst_<mat>_<F>_<take>.wav and
                                                # chunk_groan_<mat>_<ms>.wav; then `godot --headless --import`

Rules followed (data/sound_chunks.json "n"): N = clamp(round(k F^0.6), 1, 24) grains, at most voices.per_event (12) in
one file (the baked rule); window T = min(350, 30 + 25 log2(1 + F)) ms; onset i at T (i/N)^1.6 +-20% of the local gap,
never closer than 9 ms; grain 0 the largest (L) on the impact sample, L only in the first 40%; -1.5 dB per grain after
the third; a new grain chokes the ring before it by 6 dB over 5 ms ("always", or "fast" under 15 ms); notes from the
material's sets, pitched from the grain's render note (never more than 6 semitones, no random detune).
The groans (the creak's anticipation, section 13.1): S and M grains accelerating over the creak (the gaps shrink).
Deterministic: every file has its own RNG seeded by its name.
"""
import json
import os
import wave
import zlib

import numpy as np

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SFX = os.path.join(ROOT, "art", "audio", "sfx")
CFG = json.load(open(os.path.join(ROOT, "data", "sound_chunks.json")))
SR = 44100
MATS = ["stone", "marble", "wood", "ice", "ward"]
F_LEVELS = [4, 12, 40, 120, 400]     # the event sizes a burst is baked for (voxels freed); the game takes the nearest
TAKES = 2
GROAN_MS = [250, 500]                # structure.creak_s and structure.creak_arch_s
NOTE_I = {"C": 0, "D": 2, "E": 4, "F": 5, "G": 7, "A": 9, "B": 11}


def midi(note):
    return 12 * (int(note[-1]) + 1) + NOTE_I[note[0]] + (1 if "#" in note else 0)


def read(name):
    with wave.open(os.path.join(SFX, name + ".wav")) as w:
        assert w.getsampwidth() == 2 and w.getframerate() == SR
        x = np.frombuffer(w.readframes(w.getnframes()), dtype=np.int16).astype(np.float64) / 32768.0
        if w.getnchannels() == 2:
            x = x.reshape(-1, 2).mean(axis=1)
    return x


def pitched(x, semis):
    if abs(semis) < 1e-6:
        return x
    r = 2.0 ** (semis / 12.0)
    n = int(len(x) / r)
    return np.interp(np.arange(n) * r, np.arange(len(x)), x)


def grain(mat, size, note, rng):
    M = CFG["materials"][mat]
    files = M["files"][size]
    x = read(files[int(rng.integers(0, len(files)))])
    d = midi(note) - midi(M["render"][size])
    d = max(-6, min(6, d))
    return pitched(x, d)


def write(name, y):
    peak = np.abs(y).max() + 1e-12
    y = y / peak * 10 ** (-1.0 / 20) if peak > 10 ** (-1.0 / 20) else y
    pcm = np.round(np.clip(y, -1, 1) * 32767).astype(np.int16)
    with wave.open(os.path.join(SFX, name + ".wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())


def burst(mat, F, rng):
    M = CFG["materials"][mat]
    n = CFG["n"]
    N = int(np.clip(round(M["k"] * F ** n["exp"]), 1, n["max"]))
    N = min(N, CFG["voices"]["per_event"])
    wm = n["window_ms"]
    T = min(wm["cap"], wm["base"] + wm["per_log2"] * np.log2(1 + F))
    on = n["onset"]
    ts = [T * (i / N) ** on["curve"] for i in range(N)]
    ts = [0.0] + [ts[i] + rng.uniform(-on["jitter"], on["jitter"]) * (ts[i] - ts[i - 1]) for i in range(1, N)]
    ts = sorted(ts)
    for i in range(1, N):
        ts[i] = max(ts[i], ts[i - 1] + on["min_ioi_ms"])
    mix = CFG["size_mix_default"]
    out = np.zeros(int(SR * (ts[-1] / 1000.0 + 0.8)))
    choke = M["choke"]
    for i, t in enumerate(ts):
        if i == 0:
            sz = "l" if F >= 13 else ("m" if F >= 3 else "s")
        else:
            u = rng.random()
            sz = "l" if u < mix["l"] else ("m" if u < mix["l"] + mix["m"] else "s")
            if sz == "l" and t > n["l_only_before"] * T:
                sz = "m"
        notes = M["notes"][sz]
        g = grain(mat, sz, notes[int(rng.integers(0, len(notes)))], rng)
        g = g * 10 ** (n["db_per_grain_after_third"] * max(0, i - 2) / 20)
        a = int(round(t / 1000.0 * SR))
        if i and (choke == "always" or (choke == "fast" and t - ts[i - 1] < 15.0)):
            r = int(CFG["choke"]["ramp_ms"] / 1000.0 * SR)
            k = 10 ** (CFG["choke"]["duck_db"] / 20)
            seg = out[a:a + r]
            out[a:a + r] = seg * np.linspace(1.0, k, r)[: len(seg)]
            out[a + r:] *= k
        m = min(len(g), len(out) - a)
        out[a:a + m] += g[:m]
    nz = np.nonzero(np.abs(out) > 1e-5)[0]
    return out[: nz[-1] + 1]


def groan(mat, ms, rng):
    """S and M grains, gaps shrinking toward the release (t_i = T (1 - (1 - i/N)^1.6)), quiet then louder."""
    M = CFG["materials"][mat]
    N = max(4, int(round(ms / 1000.0 * 32)))
    ts = [ms * (1 - (1 - i / N) ** 1.6) for i in range(N)]
    out = np.zeros(int(SR * (ms / 1000.0 + 0.5)))
    for i, t in enumerate(ts):
        sz = "m" if i % 3 == 0 else "s"
        notes = M["notes"][sz]
        g = grain(mat, sz, notes[int(rng.integers(0, len(notes)))], rng) * (0.35 + 0.65 * i / N)
        a = int(round(t / 1000.0 * SR))
        m = min(len(g), len(out) - a)
        out[a:a + m] += g[:m]
    nz = np.nonzero(np.abs(out) > 1e-5)[0]
    return out[: nz[-1] + 1] * 0.6


def main():
    made = 0
    for mat in MATS:
        for F in F_LEVELS:
            for take in range(1, TAKES + 1):
                name = "chunk_burst_%s_%d_%d" % (mat, F, take)
                write(name, burst(mat, F, np.random.default_rng(zlib.crc32(name.encode()))))
                made += 1
        for ms in GROAN_MS:
            name = "chunk_groan_%s_%d" % (mat, ms)
            write(name, groan(mat, ms, np.random.default_rng(zlib.crc32(name.encode()))))
            made += 1
    print("chunk bursts: %d files" % made)


if __name__ == "__main__":
    main()
