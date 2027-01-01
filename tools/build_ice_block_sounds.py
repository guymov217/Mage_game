#!/usr/bin/env python3
"""The voice of the lake's hanging block of ice (world.iceblock_*): the game's own ice and timber, a bass drum, an anvil, brake
drums and a hand bell (VCSL, CC0), and what a frozen lake itself sings when it tears: tones that fall, because in a plate of ice
the high ones run faster than the low (computed here). No voices.
    tools/build_ice_block_sounds.py <VCSL folder>
"""
import sys
from pathlib import Path
import numpy as np
import build_boiler_sounds as kit
from build_boiler_sounds import SR, lay, load, lib, own, air, band, env, write

kit.RNG = np.random.default_rng(31)
R = np.random.default_rng(32)


def song(length, far, top=3800.0, low=70.0):
    """One crack heard from `far` m through the plate: every pitch arrives at its own time (time = k / sqrt(pitch))."""
    t = np.arange(int(length * SR)) / SR
    k = 0.9 * far / 30.0 * np.sqrt(low)
    f = np.clip((k / (t + k / np.sqrt(top))) ** 2, low, top)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / (0.16 + far / 90.0)) * np.minimum(1, t * 900)


def deep(length, a, b, tau):
    t = np.arange(int(length * SR)) / SR
    return np.sin(2 * np.pi * np.cumsum(b + (a - b) * np.exp(-t / 0.07)) / SR) * np.exp(-t / tau)


def drips(length, n, start=0.0):
    """Water that falls into water: each drop a short rising tone."""
    out = np.zeros(int(length * SR))
    for i in range(n):
        at = start + (length - start - 0.12) * R.random() ** 1.5; m = int(0.05 * SR); t = np.arange(m) / SR
        f0 = R.uniform(500, 1900); x = np.sin(2 * np.pi * (f0 * t + f0 * 9 * t * t)) * np.exp(-t / 0.011) * R.uniform(0.2, 1)
        k = int(at * SR); out[k:k + m] += x
    return out


def main():
    S = "Idiophones/Struck Idiophones/"; D = "Membranophones/Struck Membranophones/"
    drum = next(p for p in sorted((kit.LIB / D).rglob("*.wav")) if "bass" in p.name.lower() and "roll" not in p.name.lower() and ("ff" in p.name or "_f" in p.name))
    thud = load(drum); low = load(drum, 2.3)
    write("world_iceblock_hit_1", lay(1.3, (own("chunk_burst_ice_120_1", 1.15), 0, 0.9, 0.35), (thud, 0, 1.0, 0.2), (own("cast_ward_crack_2", 0.9), 0.02, 0.5, 0.3), (own("chunk_burst_ice_12_1", 1.2), 0.10, 0.35, None),
        (own("chunk_burst_ice_4_2", 1.3), 0.34, 0.20, None), (own("chunk_burst_ice_4_1", 1.1), 0.52, 0.14, None)), -1.0, 1.7)
    write("world_iceblock_slip_1", lay(1.0, (lib(S + "Anvil/Anvil_Hit1_v3_rr1_Mid.wav", 1.9), 0, 0.8, 0.22), (lib(S + "Brake Drum/BrakeDrum2_Hammer3_v3_rr1_Mid.wav", 2.1), 0.0, 0.7, 0.16), (own("chunk_burst_ice_12_2", 0.9), 0.0, 0.7, 0.2),
        (lib(S + "Anvil/Anvil_Hit2_v3_rr1_Mid.wav", 2.3), 0.20, 0.30, 0.12), (lib(S + "Anvil/Anvil_Hit1_v3_rr1_Mid.wav", 2.1), 0.40, 0.18, 0.1)), -3.0)
    chain = [(lib(S + "Anvil/Anvil_Hit3_v3_rr1_Mid.wav", 1.5 + 0.5 * R.random()), t, 0.10 * R.uniform(0.5, 1), 0.03) for t in np.sort(R.random(7)) * 0.75]
    write("world_iceblock_creak_1", lay(0.95, (own("chunk_groan_ice_250", 1.25), 0, 1.0, None), *chain) * env(0.95, (0, 0.3), (0.5, 1), (0.95, 0.5)), -5.0)
    # Two tonnes: nothing bright in it. It ends, and then there is nothing.
    write("world_iceblock_boom_1", lay(2.6, (low, 0, 1.5, 0.55), (thud, 0, 0.8, 0.25), (deep(2.6, 110, 34, 0.62), 0, 1.5, None), (deep(1.2, 210, 68, 0.22), 0, 0.5, None), (own("chunk_burst_ice_400_1", 1.5), 0, 0.50, 0.30),
        (band(own("world_column_crash_1", 1.4), 40, 900), 0, 0.5, 0.35)), -0.3, 2.2)
    long_s = 1.1
    ticks = [(own(f"chunk_burst_ice_4_{1 + i % 2}", 0.8 + 0.5 * R.random()), t, 0.30 * (1 - 0.6 * t), 0.06) for i, t in enumerate(np.cumsum(R.uniform(0.012, 0.05, 30))) if t < 1.0]
    write("world_iceblock_run_1", lay(long_s, *ticks, *[(song(0.9, f), t, g, None) for f, t, g in [(14, 0.0, 0.9), (30, 0.05, 0.7), (22, 0.18, 0.6), (48, 0.24, 0.7), (36, 0.42, 0.4)]]), -3.0, 1.2)
    for i, (burst, slow, far) in enumerate([("chunk_burst_ice_400_1", 1.10, 40), ("chunk_burst_ice_400_2", 1.25, 26), ("chunk_burst_ice_120_2", 1.5, 55)]):
        wash = air(1.5, 250, 4200) * env(1.5, (0, 0), (0.05, 1), (0.5, 0.35), (1.5, 0))
        write(f"world_iceblock_slab_{i + 1}", lay(1.6, (own(burst, slow), 0, 1.0, 0.4), (thud, 0, 0.8, 0.16), (own("chunk_groan_ice_500", 0.8 + 0.15 * i), 0.0, 0.45, 0.3), (song(0.8, far), 0.01, 0.35, None), (wash, 0.06, 0.45, None),
            (own("chunk_ice_l_%d" % (i + 1)), 0.30, 0.5, None)), -1.0, 1.8)
    long_s = 4.6
    pour = sum(band(air(long_s, 200, 7000), c, c * 1.5) * (0.6 + 0.4 * np.interp(np.arange(int(long_s * SR)) / SR, np.linspace(0, long_s, 70), R.random(70) * 2)) for c in (320, 700, 1500, 3200))
    write("world_iceblock_water_1", pour / np.abs(pour).max() * env(long_s, (0, 0), (.3, 1), (1.3, .8), (2.6, .28), (4.6, 0)) + 0.35 * drips(long_s, 170, 0.5) * env(long_s, (0, .3), (1.5, 1), (4.6, .5)), -5.0, 1.1)
    iron = [(lib(S + "Brake Drum/BrakeDrum1_Hammer_v2_rr1_Mid.wav", 1.5 + 0.6 * R.random()), 0.50 + t, 0.30 * (1 - t), 0.10) for t in (0.0, 0.09, 0.21, 0.36)]
    write("world_iceblock_timber_1", lay(2.0, (own("chunk_burst_wood_400_1", 1.1), 0, 0.9, None), (own("chunk_burst_wood_400_2", 1.3), 0.13, 0.8, None), (own("world_wood_hit_1", 1.5), 0.42, 1.0, 0.3), (own("world_wood_hit_2", 1.3), 0.60, 0.8, 0.3),
        (own("world_wood_hit_3", 1.6), 0.85, 0.5, 0.3), (thud, 0.45, 0.6, 0.2), *iron), -1.5, 1.6)
    long_s = 1.95
    t = np.arange(int(long_s * SR)) / SR; pace = np.clip(1 - t / 1.8, 0, 1)
    scrape = air(long_s, 500, 5200) * pace ** 1.2
    hum = np.sin(2 * np.pi * np.cumsum(190 + 260 * pace) / SR) * 0.25 * pace + np.sin(2 * np.pi * np.cumsum(385 + 540 * pace) / SR) * 0.10 * pace
    write("world_iceblock_glide_1", (0.7 * scrape * (0.7 + 0.3 * np.sin(2 * np.pi * np.cumsum(6 + 22 * pace) / SR)) + hum) * env(long_s, (0, 1), (1.8, 1), (1.95, 0)) + lay(long_s, (own("chunk_ice_l_4"), 0, 0.9, None)), -5.0, 1.2)
    bell = next((kit.LIB / S / "Hand Bells, Nepalese").rglob("*3*.wav"))
    write("world_iceblock_rest_1", lay(1.3, (own("chunk_ice_m_2"), 0, 0.8, None), (load(bell, 0.8), 0.02, 0.35, 0.35)), -7.0, 1.0)


if __name__ == "__main__":
    kit.LIB = Path(sys.argv[1]); main()
