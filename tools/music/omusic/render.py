"""The sampler: a Score's parts -> stereo stems at 48 kHz.

Per note: the nearest sample by pitch (pitch-shifted by resampling, normally within ±2 semitones), the velocity
layer nearest the velocity, round-robins cycled per part; an envelope per articulation (held notes release at
their end, short notes ring then fade); legato notes enter past the new attack and overlap the last note; a
swell shape; equal-power pan with a width control; per-part EQ; a send to the room.

Loops: render_loop() renders the loop's notes three times end to end and keeps the middle copy, so every tail
(release, ring, reverb) of the loop's end is already folded onto its head: the file repeats without a seam.
"""
import os
from collections import OrderedDict
from fractions import Fraction

import numpy as np
import soundfile as sf
from scipy import signal

from . import samples as S
from . import synth
from .score import humanize

SR = 48000


class Bank:
    def __init__(self, root=None):
        self.root = root or S.ROOT
        self.idx = S.build_index(self.root)
        self.raw = {}
        self.cache = OrderedDict()
        self.rr = {}
        self.norm = {}

    def _raw(self, path):
        if path not in self.raw:
            x, sr = S._load(os.path.join(self.root, path))
            # trim the lead-in: start 3 ms before the first point above -45 dB of the peak
            env = np.abs(x).max(axis=1)
            k = int(np.argmax(env > env.max() * 10 ** (-45 / 20)))
            k = max(0, k - int(0.003 * sr))
            self.raw[path] = (np.ascontiguousarray(x[k:]), sr)
            if len(self.raw) > 80:   # keep memory bounded: drop the oldest
                self.raw.pop(next(iter(self.raw)))
        return self.raw[path]

    def inst_norm(self, inst):
        """Gain that brings an instrument's loudest layer to a common RMS reference (-20 dBFS over 0.6 s)."""
        if inst not in self.norm:
            ents = self.idx[inst]
            top = max(e['vrank'] for e in ents)
            pick = [e for e in ents if e['vrank'] == top]
            pick = pick[::max(1, len(pick) // 8)][:8]
            rms = []
            for e in pick:
                x, sr = self._raw(e['path'])
                seg = x[:int(0.6 * sr)]
                rms.append(np.sqrt(np.mean(seg ** 2)) + 1e-9)
            self.norm[inst] = 10 ** (-20 / 20) / float(np.median(rms))
        return self.norm[inst]

    def _body_rms(self, path):
        x, sr = self._raw(path)
        seg = x[int(0.08 * sr):int(0.7 * sr)]
        return float(np.sqrt(np.mean(seg ** 2)) + 1e-9)

    def even_gain(self, inst, ent, vel, vel_range=18.0):
        """Instruments marked even=True (a sparse solo set: a few pitches, two layers ~18 dB apart): every note is
        set to one level curve, the top layer's median body level minus vel_range * (1 - vel) dB, whatever sample
        plays it. A weak take (an open string) no longer drops out, and crossing from the p to the f layer no
        longer jumps 14 dB. Clipped to ±18 dB of the sample's own level."""
        key = ('even', inst)
        if key not in self.norm:
            top = max(e['vrank'] for e in self.idx[inst])
            ents = [e for e in self.idx[inst] if e['vrank'] == top]
            self.norm[key] = float(np.median([self._body_rms(e['path']) for e in ents]))
        want = self.norm[key] * 10 ** (-vel_range * (1 - vel) / 20)
        g = want / self._body_rms(ent['path'])
        return float(np.clip(g, 10 ** (-18 / 20), 10 ** (18 / 20)))

    def pick(self, inst, pitch, vel, key):
        ents = self.idx[inst]
        if isinstance(pitch, str):   # percussion stroke 'Hit:L', 'HitMuted:S', 'Hand:L'
            art, _, drum = pitch.partition(':')
            cand = [e for e in ents if e['art'] == art and (not drum or e['drum'].endswith(drum))]
        else:
            dist = min(abs(e['pitch'] - pitch) for e in ents)
            cand = [e for e in ents if abs(e['pitch'] - pitch) <= dist + 0.51]
            # prefer samples at or above-shifted? keep the nearest pitch group
            near = min(abs(e['pitch'] - pitch) for e in cand)
            cand = [e for e in cand if abs(abs(e['pitch'] - pitch) - near) < 0.3]
        vr = min(cand, key=lambda e: abs(e['vrank'] - vel))['vrank']
        cand = sorted([e for e in cand if e['vrank'] == vr], key=lambda e: e['path'])
        k = (key, inst, pitch if not isinstance(pitch, float) else round(pitch, 2), vr)
        i = self.rr.get(k, 0)
        self.rr[k] = i + 1
        return cand[i % len(cand)]

    def shifted(self, ent, target):
        """The sample resampled to 48 kHz and to the target pitch."""
        key = (ent['path'], None if target is None else round(target, 3))
        if key in self.cache:
            self.cache.move_to_end(key)
            return self.cache[key]
        x, sr = self._raw(ent['path'])
        ratio = 1.0 if target is None or ent['pitch'] is None else 2 ** ((target - ent['pitch']) / 12)
        # output length = len * (SR/sr) / ratio
        fr = Fraction(SR / sr / ratio).limit_denominator(1200)
        if fr == 1:
            y = x.copy()
        else:
            y = signal.resample_poly(x, fr.numerator, fr.denominator, axis=0).astype(np.float32)
        self.cache[key] = y
        if len(self.cache) > 50:
            self.cache.popitem(last=False)
        return y


def _swell(n, kind):
    if not kind or n <= 1:
        return 1.0
    x = np.linspace(0, 1, n)
    if kind == 'cresc':
        db = -10 + 10 * x
    elif kind == 'dim':
        db = -10 * x
    elif kind == 'arch':
        db = -8 + 8 * np.sin(np.pi * x)
    elif kind == 'fp':
        db = np.where(x < 0.08, 0, -9 + 4 * x)
    elif kind == 'lean':    # a player leaning into a held note and easing off: -4 dB at both ends, full in the middle
        db = -4 * (1 - np.sin(np.pi * x))
    elif kind == 'swell':   # p < f > p over a long note
        db = -12 + 12 * np.sin(np.pi * x) ** 1.5
    else:
        return 1.0
    return (10 ** (db / 20))[:, None]


def _pan(y, pan, width):
    mid = 0.5 * (y[:, 0] + y[:, 1])
    side = 0.5 * (y[:, 0] - y[:, 1]) * width
    l, r = mid + side, mid - side
    a = (pan + 1) * np.pi / 4
    return np.stack([l * np.cos(a) * 1.4142, r * np.sin(a) * 1.4142], axis=1)


def render_part(bank, part, spb, total, rng, offset_beats=0.0):
    """One part's dry stereo signal (total samples)."""
    out = np.zeros((total, 2), np.float32)
    is_synth = part.inst in synth.SYNTHS
    d = None if is_synth else S.INSTR[part.inst]
    g_inst = 1.0 if is_synth else bank.inst_norm(part.inst) * 10 ** (d.get('gain', 0) / 20)
    g_part = 10 ** (part.level / 20)
    prev_end = None
    for n in sorted(part.notes, key=lambda n: n.t):
        t0 = (n.t + offset_beats) * spb
        dur = n.d * spb
        start = int(round(t0 * SR))
        if is_synth:
            y = synth.SYNTHS[part.inst](n.p, dur + 1.5, n.v, rng)
            y = y.copy()
        else:
            ent = bank.pick(part.inst, n.p, n.v, part.name)
            y = bank.shifted(ent, None if isinstance(n.p, str) else float(n.p))
            skip = int(n.off * SR)
            if n.legato and prev_end is not None and abs(prev_end - t0) < 0.08:
                skip += int(0.07 * SR)   # enter past the bow/tongue attack
            y = y[skip:].copy()
            if n.legato and prev_end is not None and abs(prev_end - t0) < 0.08:
                fi = int(0.035 * SR)
                y[:fi] *= np.linspace(0, 1, fi)[:, None]
            kind = d['kind']
            if kind == 'sus':
                need = int((dur + (d['release'] if n.rel is None else n.rel)) * SR)
                if need > len(y) - int(0.3 * SR):
                    y = _extend(y, need)
                hold = int(dur * SR)
                rel = int((d['release'] if n.rel is None else n.rel) * SR)
                env = np.ones(len(y), np.float32)
                if n.rel is not None and n.rel >= 0.6:
                    # a long natural decay: exponential (straight in dB), -60 dB at the release's end
                    env[hold:hold + rel] = np.exp(-6.91 * np.linspace(0, 1, len(env[hold:hold + rel])))
                else:
                    env[hold:hold + rel] = np.cos(np.linspace(0, np.pi / 2, len(env[hold:hold + rel]))) ** 2
                env[hold + rel:] = 0
                y = (y * env[:, None])[:hold + rel]
            else:
                ring = d.get('ring', 1.0) if n.ring is None else n.ring
                keep = min(len(y), int((dur + ring) * SR))
                fade = min(keep, int(0.06 * SR))
                y = y[:keep]
                y[keep - fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
            if d.get('even'):
                # one continuous velocity curve across the layers (the layer picks the timbre only)
                y = y * bank.even_gain(part.inst, ent, n.v, d.get('vel_range', 18.0))
            else:
                # velocity inside the layer: ±6 dB around the layer's own level
                y = y * 10 ** (np.clip(8 * (n.v - ent['vrank']), -6, 6) / 20)
        sw = _swell(int(dur * SR), n.swell)
        if not np.isscalar(sw):
            k = min(len(sw), len(y))
            y[:k] *= sw[:k]
            y[k:] *= sw[-1]
        y = _pan(y, part.pan if n.pan is None else n.pan, part.width)
        y *= g_inst * g_part
        a = max(0, start)
        b = min(total, start + len(y))
        if b > a:
            out[a:b] += y[a - start:b - start]
        prev_end = t0 + dur
    # part EQ
    if part.hp:
        sos = signal.butter(2, part.hp, 'highpass', fs=SR, output='sos')
        out = signal.sosfilt(sos, out, axis=0).astype(np.float32)
    if part.lp:
        sos = signal.butter(2, part.lp, 'lowpass', fs=SR, output='sos')
        out = signal.sosfilt(sos, out, axis=0).astype(np.float32)
    for f0, gdb, q in part.eq:
        out = signal.lfilter(*_peaking(f0, gdb, q), out, axis=0).astype(np.float32)
    return out


def _peaking(f0, gain_db, q):
    """RBJ peaking biquad (b, a)."""
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * A, -2 * np.cos(w), 1 - al * A])
    a = np.array([1 + al / A, -2 * np.cos(w), 1 - al / A])
    return b / a[0], a / a[0]


def _extend(y, need):
    """Lengthen a held sample by crossfading copies of its steady middle."""
    out = y.copy()
    L = len(y)
    a, b = int(0.25 * L), int(0.85 * L)
    xf = int(0.25 * SR)
    seg = y[a:b]
    while len(out) < need + xf:
        tail = out[-xf:] * np.linspace(1, 0, xf)[:, None]
        head = seg[:xf] * np.linspace(0, 1, xf)[:, None]
        out = np.concatenate([out[:-xf], tail + head, seg[xf:]])
    return out


def render_stems(bank, score, total_s, offset_beats=0.0, parts=None, humanized=True):
    """Dry stems {stem: (wet_send_sum, dry_sum)} of the score's parts over total_s seconds."""
    total = int(round(total_s * SR))
    rng = np.random.default_rng(score.seed)
    ps = humanize(score) if humanized else score.parts
    stems = {}
    for part in ps:
        if parts and part.name not in parts:
            continue
        y = render_part(bank, part, score.spb, total, rng, offset_beats)
        dry, wet = stems.setdefault(part.stem, [np.zeros((total, 2), np.float32), np.zeros((total, 2), np.float32)])
        dry += y
        wet += y * part.send
    return stems


def write(path, y, sr=SR):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sf.write(path, y, sr, subtype='FLOAT' if path.endswith('.wav') else None)
