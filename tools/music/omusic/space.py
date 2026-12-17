"""Our own rooms, by simulation: a convolution reverb whose impulse responses are computed from a room's geometry
and materials (pyroomacoustics, MIT licence: image sources for the early reflections, ray tracing for the tail, air
absorption). No measured CC0 hall or room IR is reachable (tools/music/LIBRARIES.md section 5), so the IRs are our
own synthesis, seeded and cached.

Each piece has one room (HALLS). The stage has three rows (front / mid / back, seating.py) and two sides: six IRs,
one per seat, all heard by the same spaced pair of microphones in the audience, so each section gets its own early
reflections and pre-delay from the geometry (front strings: later first reflections, i.e. a longer pre-delay and
less early energy; brass and percussion at the back: close to the back wall, a short pre-delay and denser early
reflections). The direct sound is removed (the dry signal is the direct sound); t = 0 is the direct arrival.
The early reflections (to 120 ms) come from the image sources; the late tail is a statistical, band-decaying noise
tail with the room's RT60 (the classic hybrid), balanced to each row's clarity (C80: front 0, mid +1.5, back +3 dB)
after the row's pre-delay (front 18 ms, mid 12, back 7).

The bloom (optional, ORDAN_BLOOM, default on at its level): a quiet, longer, darker hall under everything
(theme RT 1.9 s, battle 1.3 s; 35 ms pre-delay; band 220 Hz - 7 kHz; about 10 dB under the stage room). It glues
the sample sets' different recorded rooms together. It goes past the brief's RT 0.7-0.9 s room: Guy decides by ear.
"""
import hashlib
import json
import os

import numpy as np
from scipy import signal

from . import room as oldroom

SR = 48000
CACHE = os.path.join(os.environ.get('ORDAN_MUSIC_WORK', '/tmp/ordan_music_work'), 'irs')
BLOOM = float(os.environ.get('ORDAN_BLOOM', '1'))

# room: dims (m), target RT60 (s), scattering, ceiling open (a courtyard), stage seats (x across, y deep)
HALLS = {
    'theme': dict(dims=(26.0, 18.0, 13.0), rt60=0.85, scatter=0.35, open_top=False, bloom_rt=1.9, seed=3),
    'courtyard': dict(dims=(22.0, 22.0, 14.0), rt60=0.75, scatter=0.4, open_top=True, bloom_rt=1.3, seed=9),
    'library': dict(dims=(20.0, 14.0, 8.0), rt60=0.55, scatter=0.6, open_top=False, bloom_rt=1.2, seed=7),
}
ROWS = {'front': 4.5, 'mid': 7.0, 'back': 9.5}     # distance of the row from the microphones (m)
SIDE_X = 3.5                                      # left / right seat offset (m)


def _key(spec):
    return hashlib.sha1(json.dumps(spec, sort_keys=True).encode()).hexdigest()[:12]


PREDELAY = {'front': 0.018, 'mid': 0.012, 'back': 0.007}   # first reflection after the direct sound (s)
C80 = {'front': 0.0, 'mid': 1.5, 'back': 3.0}               # early (0-80 ms) to late energy (dB) per row


def _late(rt60, n, start, rng, bright=0.5):
    """A statistical late tail (stereo, decorrelated): four bands, each with its own decay (stone and wood: the highs
    die faster), fading in from `start`."""
    t = np.arange(n) / SR
    tail = np.zeros((n, 2))
    bands = [(20, 300, 1.1), (300, 1500, 1.0), (1500, 5000, 0.75 - 0.2 * (1 - bright)), (5000, 16000, 0.45)]
    for lo, hi, k in bands:
        sos = signal.butter(2, [lo, hi], 'bandpass', fs=SR, output='sos')
        b = signal.sosfilt(sos, rng.normal(0, 1, (n, 2)), axis=0)
        tail += b * np.exp(-6.91 * t / (rt60 * k))[:, None]
    tail *= np.clip((np.arange(n) - start) / (0.03 * SR), 0, 1)[:, None]
    return tail


def _simulate(spec):
    """Early reflections by image sources from the room's geometry (order 8, air absorption), per seat; a late tail
    with the room's RT60; the two balanced to the row's clarity (C80)."""
    import pyroomacoustics as pra
    W, D, H = spec['dims']
    rng = np.random.default_rng(spec['seed'])
    e_abs, _ = pra.inverse_sabine(spec['rt60'], [W, D, H])
    e_abs = float(min(0.95, e_abs))
    if spec['open_top']:
        mats = {w: pra.Material(max(0.03, e_abs * 0.55), spec['scatter'])
                for w in ('east', 'west', 'north', 'south', 'floor')}
        mats['ceiling'] = pra.Material(0.99, 0.0)
    else:
        mats = pra.Material(e_abs, spec['scatter'])
    room = pra.ShoeBox([W, D, H], fs=SR, materials=mats, max_order=8, air_absorption=True, ray_tracing=False)
    mic_y = 2.5
    mic_x = W / 2
    mics = np.array([[mic_x - 0.6, mic_x + 0.6], [mic_y, mic_y], [3.0, 3.0]])
    room.add_microphone_array(mics)
    seats = []
    for row, dist in ROWS.items():
        for side in (-1, 1):
            p = [mic_x + side * SIDE_X, mic_y + dist, 1.5 if row != 'back' else 2.0]
            room.add_source(p)
            seats.append((row, side, p))
    room.compute_rir()
    out = {}
    n = int((spec['rt60'] * 1.7 + 0.1) * SR)
    lead = pra.constants.get('frac_delay_length') // 2
    for s, (row, side, p) in enumerate(seats):
        er = np.zeros((int(0.12 * SR), 2))
        dists = [np.linalg.norm(np.array(p) - mics[:, m]) for m in range(2)]
        t_dir = int(min(dists) / pra.constants.get('c') * SR) + lead
        for m in range(2):
            c = np.asarray(room.rir[m][s], np.float64)[t_dir:t_dir + len(er)]
            er[:len(c), m] = c
        pd = int(PREDELAY[row] * SR)
        er[:pd] = 0                                   # the direct sound and anything before the pre-delay go
        er[pd:pd + int(0.002 * SR)] *= np.linspace(0, 1, int(0.002 * SR))[:, None]
        er *= np.clip((len(er) - np.arange(len(er))) / (0.04 * SR), 0, 1)[:, None]   # fade out by 120 ms
        late = _late(spec['rt60'], n, pd + int(0.02 * SR), rng)
        k = int(0.08 * SR)
        ir = np.zeros((n, 2))
        ir[:len(er)] += er
        e_er = np.sum(ir[:k] ** 2)
        e_l_early, e_l_late = np.sum(late[:k] ** 2), np.sum(late[k:] ** 2)
        # scale the tail so that (er + tail early) / (tail late) = C80
        want = 10 ** (C80[row] / 10)
        g = np.sqrt(e_er / max(1e-12, want * e_l_late - e_l_early)) if want * e_l_late > e_l_early else 1.0
        ir += late * g
        ir /= np.sqrt(np.sum(ir ** 2) / 2) + 1e-12     # unit energy: the part's send sets the wet level
        out[f'{row}{"L" if side < 0 else "R"}'] = ir.astype(np.float32)
    return out


def irs(hall):
    """{seat: stereo IR} for the six stage seats ('frontL', 'frontR', 'midL', ... ) and 'bloom'."""
    spec = dict(HALLS[hall], v=3, pre=PREDELAY, c80=C80)
    os.makedirs(CACHE, exist_ok=True)
    path = os.path.join(CACHE, f'{hall}_{_key(spec)}.npz')
    if os.path.exists(path):
        z = np.load(path)
        res = {k: z[k] for k in z.files}
    else:
        res = _simulate(spec)
        b = oldroom.make_ir(rt60=spec['bloom_rt'], predelay=0.035, er_ms=(20, 90), n_er=10, bright=0.3,
                            seed=spec['seed'], width=1.0)
        sos = signal.butter(2, [220, 7000], 'bandpass', fs=SR, output='sos')
        b = signal.sosfilt(sos, b, axis=0)
        b /= np.sqrt(np.sum(b ** 2) / 2) + 1e-12
        res['bloom'] = b.astype(np.float32)
        np.savez(path, **res)
    return res


def measure(ir):
    """(rt60 by Schroeder T20 extrapolation, pre-delay to the first reflection above -20 dB of the IR's peak, C80)."""
    m = ir.mean(axis=1) if ir.ndim > 1 else ir
    e = np.cumsum((m ** 2)[::-1])[::-1]
    edb = 10 * np.log10(e / e[0] + 1e-20)
    i5, i25 = np.argmax(edb < -5), np.argmax(edb < -25)
    rt = 3 * (i25 - i5) / SR if i25 > i5 else 0.0
    pk = np.abs(m).max()
    pre = int(np.argmax(np.abs(m) > pk * 0.05)) / SR
    k = int(0.08 * SR)
    c80 = 10 * np.log10(np.sum(m[:k] ** 2) / (np.sum(m[k:] ** 2) + 1e-20))
    return dict(rt60=round(rt, 2), predelay_ms=round(pre * 1000, 1), c80=round(float(c80), 1))


def _conv(x, ir):
    y = np.zeros((len(x), 2), np.float32)
    mono = x.mean(axis=1) if x.ndim > 1 else x
    side = 0.5 * (x[:, 0] - x[:, 1]) if x.ndim > 1 else None
    for c in range(2):
        y[:, c] = signal.oaconvolve(mono, ir[:, c])[:len(x)]
    if side is not None:      # keep a little of the source's own left-right in the room
        y[:, 0] += 0.3 * signal.oaconvolve(side, ir[:, 0])[:len(x)]
        y[:, 1] -= 0.3 * signal.oaconvolve(side, ir[:, 1])[:len(x)]
    return y


def apply(sends, hall):
    """sends: {seat: stereo send signal} -> the room's return (stereo), high-passed at 180 Hz (no low boom)."""
    R = irs(hall)
    out = None
    total = None
    for seat, x in sends.items():
        if not np.any(x):
            continue
        y = _conv(x, R[seat])
        out = y if out is None else out + y
        total = x.copy() if total is None else total + x
    if out is None:
        return None
    if BLOOM > 0:
        out += (0.32 * BLOOM) * _conv(total, R['bloom'])
    sos = signal.butter(2, 180, 'highpass', fs=SR, output='sos')
    return signal.sosfilt(sos, out, axis=0).astype(np.float32)
