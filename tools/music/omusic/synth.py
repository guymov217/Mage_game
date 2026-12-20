"""Our own instruments, where no CC0 sample fits.

lithophone  tuned stone slab: modal synthesis, the slab undercut like a tuned bar so its overtones sit at 3x and 6x
            (a twelfth and two octaves plus a fifth: in key on every note); a trace of the untuned free-free
            mode (2.756x) dies within 0.2 s and gives the stone its knock; a felt-mallet strike (the theme only)
drone       a bowed drone (hurdy-gurdy-like): additive harmonics with slow bow-pressure motion, bow noise,
            a gentle body formant; low-passed so it never enters the spell window
dulcimer    a damped hammered string: Karplus-Strong with two slightly detuned courses
Each returns a stereo float32 array at SR for (midi, seconds, velocity, rng).
"""
import numpy as np
from scipy import signal

from .notes import hz

SR = 48000


def _smooth_noise(n, rate_hz, rng):
    """Low-frequency random motion, -1..1, n samples."""
    k = max(4, int(n / SR * rate_hz) + 4)
    pts = rng.uniform(-1, 1, k)
    x = np.linspace(0, k - 3, n)
    i = np.floor(x).astype(int)
    f = x - i
    # cubic (Catmull-Rom) through the points
    p0, p1, p2, p3 = pts[i], pts[i + 1], pts[i + 2], pts[np.minimum(i + 3, k - 1)]
    return 0.5 * ((2 * p1) + (-p0 + p2) * f + (2 * p0 - 5 * p1 + 4 * p2 - p3) * f * f +
                  (-p0 + 3 * p1 - 3 * p2 + p3) * f ** 3)


def lithophone(midi, dur, vel, rng):
    f0 = hz(midi)
    n = int(SR * max(dur, 2.8))
    t = np.arange(n) / SR
    ratios = [1.0, 3.0, 6.0, 2.756]
    amps = [1.0, 0.30 * (0.5 + vel), 0.08 * (0.4 + vel), 0.08 * vel]
    decays = [2.4, 0.7, 0.25, 0.18]
    out = np.zeros((n, 2), np.float32)
    for ch in range(2):
        y = np.zeros(n)
        for r, a, dcy in zip(ratios, amps, decays):
            f = f0 * r * (1 + rng.uniform(-0.0015, 0.0015))
            if f > 9000:
                continue
            ph = rng.uniform(0, 2 * np.pi)
            y += a * np.exp(-t / dcy) * np.sin(2 * np.pi * f * t + ph)
        # felt mallet: a soft 6 ms thump
        click = rng.normal(0, 1, int(0.006 * SR)) * np.hanning(int(0.006 * SR))
        b, a_ = signal.butter(2, min(0.99, 2 * (1200 + 2000 * vel) / SR))
        y[:len(click)] += 0.25 * vel * signal.lfilter(b, a_, click)
        out[:, ch] = y
    att = np.sin(np.pi / 2 * np.minimum(1, t / 0.005))   # a 5 ms felt-mallet onset (2 ms read as a click)
    out *= att[:, None]
    return (out * 0.35 * (0.3 + 0.7 * vel)).astype(np.float32)


def drone(midi, dur, vel, rng, bright=0.5, fade=1.5):
    f0 = hz(midi)
    n = int(SR * dur)
    t = np.arange(n) / SR
    out = np.zeros((n, 2), np.float32)
    nh = int(min(24, 1400 / f0))
    for ch in range(2):
        y = np.zeros(n)
        vib = 1 + 0.0012 * _smooth_noise(n, 0.7, rng)
        phase = 2 * np.pi * f0 * np.cumsum(vib) / SR
        for h in range(1, nh + 1):
            a = (1.0 / h ** (1.35 - 0.4 * bright)) * (1 + 0.25 * _smooth_noise(n, 0.4 + 0.1 * h, rng))
            # body formants near 280 and 900 Hz
            fh = f0 * h
            a *= 1 + 0.6 * np.exp(-((fh - 280) / 120) ** 2) + 0.35 * np.exp(-((fh - 900) / 250) ** 2)
            y += a * np.sin(h * phase + rng.uniform(0, 2 * np.pi))
        # bow noise, band-limited around the lower harmonics
        nz = rng.normal(0, 1, n)
        b, a_ = signal.butter(2, [min(0.99, 2 * f0 * 1.5 / SR), min(0.99, 2 * 1500 / SR)], btype='band')
        y += 0.05 * signal.lfilter(b, a_, nz) * (1 + 0.5 * _smooth_noise(n, 3, rng))
        out[:, ch] = y
    b, a_ = signal.butter(2, 2 * 1600 / SR)
    out = signal.lfilter(b, a_, out, axis=0)
    # equal-power fades, so two overlapping drone notes cross without a dip (loops, phrase joins)
    env = np.sin(np.pi / 2 * np.clip(t / fade, 0, 1)) * np.cos(np.pi / 2 * np.clip(1 - (dur - t) / fade, 0, 1))
    return (out * env[:, None] * 0.08 * (0.4 + 0.6 * vel)).astype(np.float32)


def dulcimer(midi, dur, vel, rng, damp=0.6):
    f0 = hz(midi)
    n = int(SR * min(dur + 1.2, 3.0))
    out = np.zeros((n, 2), np.float32)
    for ch, det in enumerate((-0.6, 0.6)):
        f = f0 * 2 ** (det / 1200)
        L = SR / f
        Li = int(round(L - 0.5))   # the two-tap average adds half a sample of delay
        exc = rng.uniform(-1, 1, Li)
        b, a_ = signal.butter(1, min(0.99, 2 * (1500 + 4000 * vel) / SR))
        exc = signal.lfilter(b, a_, exc)
        loss = 0.996 - 0.01 * damp
        # y[i] = loss/2 (y[i-L] + y[i-L-1]) + x[i]: one IIR filter (fractional delay ignored; detune covers it)
        den = np.zeros(Li + 2)
        den[0] = 1.0
        den[Li] = -loss * 0.5
        den[Li + 1] = -loss * 0.5
        x = np.zeros(n)
        x[:Li] = exc
        y = signal.lfilter([1.0], den, x)
        out[:, ch] = y
    t = np.arange(n) / SR
    rel = np.clip((dur + 0.08 - t) / 0.08, 0, 1) if damp > 0.5 else 1.0
    return (out * np.asarray(rel)[..., None] * 0.3 * (0.3 + 0.7 * vel)).astype(np.float32)


SYNTHS = {'lithophone': lithophone, 'drone': drone, 'dulcimer': dulcimer}
