#!/usr/bin/env python3
"""The copper boiler's voice (world.boiler_*): recordings of gongs, brake drums, an anvil, a cowbell, a toy steam whistle and a
bass drum (VCSL, CC0), the game's own wood and stone, and filtered air for the steam. No voices.
    tools/build_boiler_sounds.py <VCSL folder>
"""
import subprocess, sys, wave
from pathlib import Path
import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "art/audio/sfx"
RNG = np.random.default_rng(7)
LIB = None


def load(path, slow=1.0):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-af", f"asetrate={int(SR / slow)},aresample={SR}" if slow != 1.0 else "anull",
        "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    x = np.frombuffer(raw, "<f4").astype(float)
    x = x[max(0, int(np.argmax(np.abs(x) > 0.04 * np.abs(x).max())) - 30):]
    return x / np.abs(x).max()


def lib(name, slow=1.0):
    return load(LIB / name, slow)


def own(name, slow=1.0):
    return load(OUT / (name + ".wav"), slow)


def lay(length, *parts):
    """parts: (samples, at s, gain, decay s or None)."""
    out = np.zeros(int(length * SR))
    for x, at, gain, tau in parts:
        i = int(at * SR); x = x[:max(0, len(out) - i)].copy()
        if tau: x *= np.exp(-np.arange(len(x)) / SR / tau)
        out[i:i + len(x)] += gain * x
    return out


def band(x, lo, hi):
    return sosfilt(butter(2, [lo / (SR / 2), min(hi / (SR / 2), 0.98)], "band", output="sos"), x)


def air(length, lo, hi):
    x = band(RNG.normal(size=int(length * SR)), lo, hi)
    return x / np.abs(x).max()


def glide(x, length, rate):
    """x played at the pace rate(u), u from 0 to 1 over the length; it goes round where the recording is too short."""
    n = int(length * SR); r = np.array([rate(u) for u in np.linspace(0, 1, 400)])
    pos = np.cumsum(np.interp(np.linspace(0, 1, n), np.linspace(0, 1, 400), r))
    k = int(0.35 * SR); body = x[k:len(x) - k]                      # (the steady middle, joined softly to itself)
    f = 2000; loop = body[:-f].copy(); loop[:f] = loop[:f] * np.linspace(0, 1, f) + body[-f:] * np.linspace(1, 0, f)
    return np.interp(pos % (len(loop) - 1), np.arange(len(loop)), loop)


def env(length, *points):
    t = np.arange(int(length * SR)) / SR
    return np.interp(t, [p[0] for p in points], [p[1] for p in points])


def write(name, x, peak=-1.5, drive=1.4):
    x = np.tanh(drive * x / np.abs(x).max()); n = len(x)
    x *= np.clip(np.arange(n) / 60, 0, 1) * np.clip((n - np.arange(n)) / (0.12 * SR), 0, 1)
    x *= 10 ** (peak / 20) / np.abs(x).max()
    with wave.open(str(OUT / (name + ".wav")), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    print(f"{name}: {n / SR:.2f} s, rms {20 * np.log10(np.sqrt((x ** 2).mean())):.1f} dB")


def main():
    S = "Idiophones/Struck Idiophones/"; D = "Membranophones/Struck Membranophones/"
    drum = next(p for p in sorted((LIB / D).rglob("*.wav")) if "bass" in p.name.lower() and "roll" not in p.name.lower() and ("ff" in p.name or "_f" in p.name))
    print("bass drum:", drum.name)
    thud = load(drum)
    gong = lib(S + "Gong 1/gong_f.wav"); pan = lib(S + "Brake Drum/BrakeDrum1_Hammer_v3_rr1_Mid.wav", 1.9)
    write("world_boiler_dent_1", lay(1.7, (gong, 0, 0.8, 0.7), (pan, 0, 0.9, 0.30), (thud, 0, 0.8, 0.25), (lib(S + "Brake Drum/BrakeDrum2_Hammer3_v3_rr1_Mid.wav", 2.6), 0.03, 0.5, 0.4)))
    for i, (hit, slow) in enumerate([("Anvil/Anvil_Hit1_v3_rr1_Mid.wav", 0.55), ("Anvil/Anvil_Hit2_v3_rr1_Mid.wav", 0.48), ("Anvil/Anvil_Hit3_v3_rr1_Mid.wav", 0.62)]):
        write(f"world_boiler_rivet_{i + 1}", lay(0.5, (lib(S + hit, slow), 0, 1.0, 0.09), (air(0.2, 2500, 9000), 0, 0.35, 0.03)), -3.0)
    toy = next(p for p in sorted((LIB / "Aerophones/Edge-blown Aerophones/Train Whistle, Toy").rglob("*.wav")))
    print("whistle:", toy.name)
    toy = load(toy)
    long_s = 2.05
    rattle = lay(long_s, *[(lib(S + "Brake Drum/BrakeDrum1_Hammer_v1_rr1_Mid.wav", 1.3), t, 0.5 * (t / long_s) ** 1.5, 0.04) for t in long_s * (1 - np.linspace(1, 0, 26) ** 1.7) * 0.97])
    write("world_boiler_pressure_1", air(long_s, 1800, 8500) * env(long_s, (0, .02), (.9, .22), (2.05, .75)) + glide(toy, long_s, lambda u: 0.55 + 0.95 * u ** 1.6) * env(long_s, (0, 0), (.7, .10), (2.05, .75)) + rattle, -3.0)
    long_s = 2.6
    roar = air(long_s, 60, 900) * env(long_s, (0, 1), (.7, 1), (1.3, .4), (2.6, 0)) + 0.55 * air(long_s, 900, 6000) * env(long_s, (0, 1), (.6, .8), (1.5, .2), (2.6, 0))
    write("world_boiler_launch_1", roar + 0.5 * glide(toy, long_s, lambda u: 1.0 + 0.9 * min(1.0, u * 2.6)) * env(long_s, (0, .5), (.8, .6), (1.2, .16), (2.2, 0), (2.6, 0)) + lay(long_s, (thud, 0, 1.3, 0.3), (gong, 0, 0.35, 0.5)), -0.8, 1.8)
    write("world_boiler_roof_1", lay(1.6, (own("chunk_burst_wood_400_1"), 0, 1.0, None), (own("chunk_burst_wood_400_2", 1.25), 0.05, 0.8, None), (own("world_wood_hit_1", 1.4), 0, 0.9, 0.3), (pan, 0, 0.45, 0.2), (own("chunk_burst_wood_40_1"), 0.5, 0.3, None), (own("chunk_burst_wood_40_2"), 0.85, 0.2, None)), -1.5)
    write("world_boiler_glint_1", lay(1.0, (lib(S + "Hand Bells, Nepalese/HB_3.wav" if (LIB / S / "Hand Bells, Nepalese/HB_3.wav").exists() else str(next((LIB / S / "Hand Bells, Nepalese").rglob("*3*.wav")).relative_to(LIB)), 0.45), 0, 1.0, 0.25)), -9.0, 1.0)
    long_s = 1.45
    write("world_boiler_fall_1", glide(toy, long_s, lambda u: 2.1 - 1.35 * u ** 0.9) * env(long_s, (0, .05), (.5, .35), (1.4, 1), (1.45, .9)) + 0.35 * air(long_s, 300, 2500) * env(long_s, (0, 0), (.8, .1), (1.45, 1)), -3.0)
    write("world_boiler_land_1", lay(2.8, (own("world_column_crash_1"), 0, 1.0, None), (thud, 0, 1.4, 0.4), (load(drum, 1.6), 0.0, 1.0, 0.5), (lib(S + "Gong 1/gong_fff.wav", 1.5), 0.0, 0.8, 0.7), (pan, 0, 0.9, 0.3),
        (lib(S + "Brake Drum/BrakeDrum2_Hammer3_v2_rr1_Mid.wav", 2.2), 0.32, 0.45, 0.25), (lib(S + "Brake Drum/BrakeDrum2_Hammer1_v2_rr1_Mid.wav", 1.8), 0.62, 0.25, 0.2), (own("world_rubble_1"), 0.35, 0.5, None)), -0.5, 2.0)
    write("world_boiler_lid_1", lay(0.9, (lib(S + "Cowbells/Cowbell1_Muted_v3_rr1_Mid.wav", 1.75), 0, 1.0, 0.16), (lib(S + "Brake Drum/BrakeDrum1_Hammer_v2_rr1_Mid.wav", 1.2), 0, 0.5, 0.12), (lib(S + "Cowbells/Cowbell1_Muted_v2_rr1_Mid.wav", 1.6), 0.17, 0.25, 0.1)), -2.0)
    long_s = 1.3
    t = np.arange(int(long_s * SR)) / SR
    flap = np.clip(np.sin(2 * np.pi * np.cumsum(np.interp(t, [0, long_s], [34, 11])) / SR), -0.2, 1) + 0.2
    write("world_boiler_burp_1", air(long_s, 90, 700) * flap * env(long_s, (0, 1), (.5, .8), (1.3, 0)) + 0.25 * air(long_s, 1200, 5000) * env(long_s, (0, .6), (1.3, 0)) + lay(long_s, (thud, 0, 0.7, 0.2)), -2.0)


if __name__ == "__main__":
    LIB = Path(sys.argv[1]); main()
