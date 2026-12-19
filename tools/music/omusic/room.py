"""Our own synthesized room: early reflections plus a noise tail with frequency-dependent decay. No outside IR."""
import numpy as np
from scipy import signal

SR = 48000


def make_ir(rt60=0.8, predelay=0.012, er_ms=(6, 70), n_er=14, bright=0.5, seed=7, width=0.9):
    rng = np.random.default_rng(seed)
    n = int(SR * (predelay + rt60 * 1.6))
    ir = np.zeros((n, 2))
    # early reflections: stone walls, decreasing, alternating sides
    for k in range(n_er):
        tms = rng.uniform(*er_ms)
        g = 0.55 * (1 - tms / (er_ms[1] * 1.3)) * rng.uniform(0.6, 1.0)
        i = int((predelay + tms / 1000) * SR)
        side = rng.uniform(-1, 1) * width
        ir[i, 0] += g * (1 + side) / 2 * (1 if rng.random() > 0.15 else -1)
        ir[i, 1] += g * (1 - side) / 2 * (1 if rng.random() > 0.15 else -1)
    # tail: four bands, each with its own decay (highs die faster: stone and wood, not glass)
    t = np.arange(n) / SR
    start = int((predelay + 0.02) * SR)
    bands = [(20, 300, 1.1), (300, 1500, 1.0), (1500, 5000, 0.75 - 0.2 * (1 - bright)), (5000, 16000, 0.45)]
    tail = np.zeros((n, 2))
    for lo, hi, k in bands:
        sos = signal.butter(2, [lo, hi], 'bandpass', fs=SR, output='sos')
        nz = rng.normal(0, 1, (n, 2))
        b = signal.sosfilt(sos, nz, axis=0)
        dec = np.exp(-6.91 * t / (rt60 * k))
        tail += b * dec[:, None]
    fade_in = np.clip((np.arange(n) - start) / (0.03 * SR), 0, 1)
    tail *= fade_in[:, None]
    tail *= 0.12 / np.sqrt(np.mean(tail[start:start + int(0.2 * SR)] ** 2) + 1e-12) * 0.25
    ir += tail
    # decorrelate a little more
    ir[:, 1] = np.roll(ir[:, 1], int(0.0007 * SR))
    ir /= np.sqrt(np.sum(ir ** 2) / 2)
    return ir.astype(np.float32)


def apply(x, ir):
    y = np.empty_like(x, dtype=np.float32)
    for c in range(2):
        y[:, c] = signal.oaconvolve(x[:, c].astype(np.float32), ir[:, c].astype(np.float32))[:len(x)]
    return y
