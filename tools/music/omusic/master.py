"""Mastering: high-pass, lows in mono below 120 Hz, gentle bus compression, loudness, a 4x-oversampled true-peak
limiter.

Loops are mastered circularly: the loop is tiled three times, processed, and the middle copy kept, so the
compressor and limiter states match across the seam.
"""
import numpy as np
import pyloudnorm as pyln
from scipy import signal

SR = 48000


def mono_lows(x, hz=120.0):
    mid = 0.5 * (x[:, 0] + x[:, 1])
    side = 0.5 * (x[:, 0] - x[:, 1])
    sos = signal.butter(4, hz, 'highpass', fs=SR, output='sos')
    side = signal.sosfilt(sos, side)
    return np.stack([mid + side, mid - side], axis=1).astype(np.float32)



def highpass(x, hz=35.0):
    sos = signal.butter(4, hz, 'highpass', fs=SR, output='sos')
    return signal.sosfilt(sos, x, axis=0).astype(np.float32)


def shelf(x, hz, db, kind='high'):
    """First-order-ish shelf via a crossover blend."""
    sos = signal.butter(2, hz, 'highpass' if kind == 'high' else 'lowpass', fs=SR, output='sos')
    part = signal.sosfilt(sos, x, axis=0)
    return (x + part * (10 ** (db / 20) - 1)).astype(np.float32)


def _env_db(x, att, rel, rms_ms=20):
    p = np.mean(x ** 2, axis=1)
    k = max(1, int(rms_ms / 1000 * SR))
    p = signal.lfilter(np.ones(k) / k, [1], p)
    db = 10 * np.log10(p + 1e-12)
    # attack/release smoothing in dB
    a_a = np.exp(-1 / (att * SR))
    a_r = np.exp(-1 / (rel * SR))
    out = np.empty_like(db)
    s = db[0]
    for i in range(0, len(db), 64):   # block-wise for speed
        v = db[i:i + 64].max()
        s = (a_a ** 64) * s + (1 - a_a ** 64) * v if v > s else (a_r ** 64) * s + (1 - a_r ** 64) * v
        out[i:i + 64] = s
    return out


def compress(x, ratio=2.0, max_gr=2.0, att=0.03, rel=0.3):
    env = _env_db(x, att, rel)
    thr = np.percentile(env[env > -80], 92) - max_gr * ratio / (ratio - 1) * 0.6
    over = np.maximum(0, env - thr)
    gr = np.minimum(max_gr, over * (1 - 1 / ratio))
    g = 10 ** (-gr / 20)
    return (x * g[:, None]).astype(np.float32)


def _os_peak(x, chunk=SR * 10):
    """Per-sample 4x-oversampled peak (max over channels), computed in overlapping chunks to bound memory."""
    out = np.empty(len(x), np.float32)
    pad = 256
    for a in range(0, len(x), chunk):
        lo, hi = max(0, a - pad), min(len(x), a + chunk + pad)
        up = signal.resample_poly(x[lo:hi].astype(np.float32), 4, 1, axis=0)
        pk = np.abs(up).max(axis=1)
        pk = pk[:(hi - lo) * 4].reshape(-1, 4).max(axis=1)
        out[a:min(len(x), a + chunk)] = pk[a - lo:a - lo + min(chunk, len(x) - a)]
    return out


def true_peak(x):
    return float(20 * np.log10(_os_peak(x).max() + 1e-12))


def limit(x, ceiling_db=-1.2, look_ms=3.0, rel_ms=80.0):
    pk = _os_peak(x)
    c = 10 ** (ceiling_db / 20)
    need = np.minimum(1.0, c / (pk + 1e-12))
    la = max(1, int(look_ms / 1000 * SR))
    # look-ahead: minimum over the next `la` samples
    from scipy.ndimage import minimum_filter1d
    g = minimum_filter1d(need, size=2 * la + 1, mode='nearest')
    # release smoothing (instant attack), block-wise
    a = np.exp(-1 / (rel_ms / 1000 * SR))
    out = np.empty_like(g)
    s = 1.0
    for i in range(len(g)):
        v = g[i]
        s = v if v < s else a * s + (1 - a) * v
        out[i] = s
    # smooth the attack corners over the look-ahead window
    k = np.hanning(2 * la + 1)
    k /= k.sum()
    out = np.minimum(out, np.convolve(out, k, mode='same'))
    return (x * out[:, None]).astype(np.float32)


def loudness(x):
    return pyln.Meter(SR).integrated_loudness(x.astype(np.float64))


def master(x, lufs, tp=-1.0, comp=True, hp=35.0):
    x = mono_lows(highpass(x, hp))
    if comp:
        x = compress(x)
    for _ in range(3):
        x = x * 10 ** ((lufs - loudness(x)) / 20)
        x = limit(x, tp - 0.3)
        if true_peak(x) <= tp and abs(loudness(x) - lufs) < 0.15:
            break
    return x.astype(np.float32)


def master_loop(loop, lufs, tp=-1.0, comp=True):
    n = len(loop)
    t3 = np.concatenate([loop, loop, loop])
    t3 = mono_lows(highpass(t3))
    if comp:
        t3 = compress(t3)
    mid = t3[n:2 * n]
    gtot = 1.0
    for _ in range(3):
        g = 10 ** ((lufs - loudness(mid)) / 20)
        gtot *= g
        t3 = t3 * g
        t3 = limit(t3, tp - 0.3)
        mid = t3[n:2 * n]
        if true_peak(np.concatenate([mid, mid[:4800]])) <= tp and abs(loudness(mid) - lufs) < 0.15:
            break
    return mid.astype(np.float32), gtot


def master_entry_loop(entry, loop, lufs, tp=-1.0, comp=True, join_ms=30.0):
    """A loop with an entry bar: file = entry (one bar) + loop bars 2..N + loop bar 1; it loops from bar 2.
    Processed on one timeline [loop][loop][loop][entry][loop bars 2..N]: the loop region of the file is the middle
    loop copy (mastered circularly, so the compressor, limiter and filter states at the file's end are exactly those
    at its loop start: the seam is sample-continuous), rotated by one bar; the entry is the copy processed after a
    loop (as it is heard after the pre-final). The entry's last join_ms are crossfaded into the mastered loop's bar
    1 end, so the one-time join into bar 2 has no step either. Loudness is set on the loop. Returns (file, gain).
    (Second fix round: the first version cut the loop region out of the timeline right after the entry, so the
    entry-to-bar-2 splice transient sat in the loop's first sample and clicked at every loop seam.)"""
    n, ne = len(loop), len(entry)
    t = np.concatenate([loop, loop, loop, entry, loop[ne:]])
    t = mono_lows(highpass(t))
    if comp:
        t = compress(t)
    gtot = 1.0
    k = max(1, int(join_ms / 1000 * SR))
    ramp = np.linspace(0, 1, k, dtype=np.float32)[:, None]

    def assemble(t):
        mid = t[n:2 * n]
        ent = t[3 * n:3 * n + ne].copy()
        ent[-k:] = ent[-k:] * (1 - ramp) + mid[ne - k:ne] * ramp
        return np.concatenate([ent, mid[ne:], mid[:ne]]), mid
    for _ in range(3):
        f, mid = assemble(t)
        g = 10 ** ((lufs - loudness(mid)) / 20)
        gtot *= g
        t = limit(t * g, tp - 0.3)
        f, mid = assemble(t)
        if true_peak(np.concatenate([f, f[ne:ne + 4800]])) <= tp and abs(loudness(mid) - lufs) < 0.15:
            break
    return f.astype(np.float32), gtot
