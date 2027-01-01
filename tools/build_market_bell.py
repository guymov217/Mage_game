#!/usr/bin/env python3
"""The market bell's voice (world.great_bell): a real tubular bell, struck hard (VCSL, CC0), slowed down till it is as big
as the bell of the Bell Market, and damped to a game's length. Nothing in it is synthetic.
    tools/build_market_bell.py <VCSL folder>
"""
import subprocess, sys, wave
from pathlib import Path
import numpy as np

SR = 44100
OUT = Path(__file__).resolve().parent.parent / "art/audio/sfx"
# out, recording, how much slower, seconds, decay (s to 1/e), peak dBFS
TAKES = [("world_great_bell_1", "TB_hit_D4_v4_2.wav", 1.90, 1.7, 0.75, -2.0),
         ("world_great_bell_2", "TB_hit_F4_v4_1.wav", 1.90, 2.6, 0.95, -1.0)]


def main(root):
    for name, src, slow, long_s, tau, peak in TAKES:
        path = Path(root) / "Idiophones/Struck Idiophones/Tubular Bells 2" / src
        raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-af", f"asetrate={int(SR / slow)},aresample={SR}",
            "-ar", str(SR), "-f", "f32le", "-"], capture_output=True, check=True).stdout
        x = np.frombuffer(raw, "<f4").astype(float)
        on = max(0, int(np.argmax(np.abs(x) > 0.05 * np.abs(x).max())) - 40)
        x = x[on:on + int(long_s * SR)]
        t = np.arange(len(x)) / SR
        x = x * np.exp(-t / tau) * np.clip((long_s - t) / 0.25, 0, 1) * np.clip(t / 0.0008, 0, 1)
        x = np.tanh(1.6 * x / np.abs(x).max())      # the strike a little rounder, the ring nearer to it
        x *= 10 ** (peak / 20) / np.abs(x).max()
        with wave.open(str(OUT / (name + ".wav")), "wb") as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
            w.writeframes((x * 32767).astype("<i2").tobytes())
        f = np.abs(np.fft.rfft(x[int(.1 * SR):int(.1 * SR) + 32768] * np.hanning(32768)))
        k = np.argsort(f)[::-1][:60]; tops = []
        for i in k:
            hz = i * SR / 32768
            if all(abs(hz - o) > 15 for o in tops): tops.append(hz)
        print(name, f"{len(x) / SR:.2f} s, rms {20 * np.log10(np.sqrt((x ** 2).mean())):.1f} dB, rings at", [round(h) for h in tops[:6]])


if __name__ == "__main__":
    main(sys.argv[1])
