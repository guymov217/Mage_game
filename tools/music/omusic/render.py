"""The sampler: a Score's parts -> stereo stems at 48 kHz, played like an ensemble rather than typed in.

Per note:
- Pitch: a recorded sample within 2 semitones (PITCH_CAP); a note further from any sample is a build error (the score
  is re-voiced instead). Shifting is by resampling (what a sampler does), so it stays small. Inside a slurred phrase
  the source group and the dynamic layer stay the same, so timbre and vibrato never flip note to note.
- Dynamics: velocity is a dynamic level in dB (dyn_db: v 0.9 = 0 dB = the instrument's loudest layer, mf = -10).
  The layer whose MEASURED level (samples.calibrate) is nearest is played, with only the remaining gain applied and
  a matching tilt (a soft layer pushed up is brightened a little, a loud layer pulled down darkened), so a layer
  boundary has no level step. Section strings between two layers sound both, crossfaded at equal power. A long
  swell crossfades its layers with the swell, so the timbre opens as it grows.
- Expression: inside a slurred phrase the note levels are joined by a continuous curve (a CC-like line moving over
  the last third of each note), and the tilt follows it.
- Layers: velocity chooses the timbre (Bank.pick_layer): the softest layer that needs at most PUSH_MAX (2.5 dB) of
  lift; anything louder plays a louder layer pulled down, never a soft layer turned up.
- Round-robins: a pool per note (its own takes, the same note's other layers that need no more than PUSH_MAX of lift,
  a second section's takes (Part.rr_with), the neighbouring recorded notes in reach); the file this part has not
  played on this pitch in the last 2 s plays, else the one heard longest ago. Short notes also vary by ±0.5 dB and
  ±3 cents; drum strokes rotate through every take within 6 dB of the dynamic, ±1 dB and ±10 cents.
- Onsets: a note starts early by its sample's measured speaking time (envelope at body - 10 dB, at most 250 ms), so
  slow-bowed strings land with the plucks instead of late.
- Legato: the new note enters at its measured attack end (no second attack), the two notes cross at equal power
  over 75 ms (strings) / 40 ms (winds) / 50 ms (brass), and the old note ends inside the crossfade (no release
  smear). Solo violin and cellos sometimes slide on a leap of 3 semitones or more (portamento, 90 ms).
- Releases: a held note ends by crossfading (40 ms, level-matched) into the same file's own recorded release and room;
  a short note cut early is stopped like a damped string (50 ms), never gated.
- Long notes are extended by looping the steady body with correlation-compensated crossfades.
Then: seat pan and width (seating.py), distance air roll-off, part EQ, and the reverb send per stage row.

Loops: render_section folds every tail of the loop's end onto its head (build.py): the file repeats without a seam.
Every note is logged (Bank.log) for the quality gates in check.py.
"""
import os
from collections import OrderedDict
from fractions import Fraction

import numpy as np
import soundfile as sf
from scipy import signal

from . import samples as S
from . import seating
from . import synth

SR = 48000
PITCH_CAP = 2.0          # semitones: never shift a sample further
DYN_TOP = 0.9            # velocity at which the loudest layer plays at its own level (ff)
DYN_SLOPE = 24.0 / 0.7   # dB per unit velocity: v 0.9 = 0 dB (ff), 0.6 = -10 (mf), 0.4 = -17 (p), 0.2 = -24 (pp)
REPEAT_S = 2.0           # a repeat of the same pitch within this time prefers another file of the same note
REUSE_MIN_S = 1.0        # a note with one file: replayed after this long rather than a shifted neighbour
SPEAK_MAX = 0.25         # onset compensation cap (s)
XF = {'strings': 0.075, 'winds': 0.04, 'brass': 0.05}
STRING_FAM = {'violins', 'violin_solo', 'violas', 'cellos', 'basses'}
BRASS_FAM = {'horns', 'trombones', 'tuba'}
PORTA = {'violin_solo': 0.25, 'cello_sus': 0.15}
PUSH_MAX = 2.5           # dB: a softer layer is never pushed up further than this; a louder layer is pulled down
PERC_DETUNE = 10.0       # cents: each drum stroke is retuned by up to this much (no two hits identical)
END_FADE_S = 0.008       # every note buffer ends with this fade, so nothing can stop in a single sample
START_FADE_S = 0.0015    # ... and starts with this one (1.5 ms: inaudible on an attack, no step on a grid downbeat)


def reachable(group_pitch, pitch):
    """A recorded note can play `pitch`: at most PITCH_CAP semitones by name, and at most 0.3 st more once the
    recording's own tuning (measured, in cents) is counted."""
    return abs(round(group_pitch) - round(pitch)) <= PITCH_CAP and abs(group_pitch - pitch) <= PITCH_CAP + 0.3


def dyn_db(v):
    """Velocity -> dynamic level in dB re the instrument's loudest recorded layer (the recorded layers of these sets
    span 7-20 dB, so the scale is set so that mf..ff reaches the forte layers)."""
    return float(np.clip(-DYN_SLOPE * (DYN_TOP - float(v)), -32.0, 3.0))


# each of the two sample caches (decoded files, resampled notes) is bounded to this many bytes; the machine is shared
CACHE_BYTES = float(os.environ.get('ORDAN_SAMPLE_CACHE_MB', '160')) * 1e6

class Bank:
    def __init__(self, root=None):
        self.root = root or S.ROOT
        self.idx = S.build_index(self.root)
        self.raw = OrderedDict()
        self.raw_bytes = 0
        self.cache = OrderedDict()
        self.cache_bytes = 0
        self.rr = {}
        self.lv = {}
        self.log = []
        self.violations = []
        self.piece = ''

    # ---- audio
    def _raw(self, path):
        if path in self.raw:
            self.raw.move_to_end(path)
            return self.raw[path]
        x, sr = S._load(os.path.join(self.root, path))
        x = np.ascontiguousarray(x[S.lead_trim(x, sr):])
        self.raw[path] = (x, sr)
        self.raw_bytes += x.nbytes
        while self.raw_bytes > CACHE_BYTES and len(self.raw) > 1:     # bounded memory: drop the oldest
            _, (y, _) = self.raw.popitem(last=False)
            self.raw_bytes -= y.nbytes
        return self.raw[path]

    def shifted(self, ent, target, cents=0.0):
        """The sample resampled to 48 kHz and to the target pitch (MIDI float), and the time ratio (new / old).
        cents: an unpitched sample (target None) retuned by this much."""
        key = (ent['path'], None if target is None else round(target, 3), round(cents / 2) * 2)
        if target is None or ent['pitch'] is None:
            ratio = 2 ** ((round(cents / 2) * 2) / 1200)
        else:
            ratio = 2 ** ((target - ent['pitch']) / 12)
        if key in self.cache:
            self.cache.move_to_end(key)
            return self.cache[key], 1.0 / ratio
        x, sr = self._raw(ent['path'])
        fr = Fraction(SR / sr / ratio).limit_denominator(1200)
        if fr == 1:
            y = x
        else:
            y = signal.resample_poly(x, fr.numerator, fr.denominator, axis=0).astype(np.float32)
        self.cache[key] = y
        self.cache_bytes += y.nbytes
        while self.cache_bytes > CACHE_BYTES and len(self.cache) > 1:
            _, z = self.cache.popitem(last=False)
            self.cache_bytes -= z.nbytes
        return y, 1.0 / ratio

    # ---- measured levels
    def levels(self, inst):
        """(ref_db, {layer: dB re ref}) from the calibration: ref = the loudest layer's median body level."""
        if inst not in self.lv:
            ents = self.idx[inst]
            if S.INSTR.get(inst, {}).get('level_common'):
                # layers recorded over different ranges (Iowa horn: pp only from C4 up): compare the layers on the
                # notes every layer has, or a high-only pp would measure louder than a full-range mf
                sets = {}
                for e in ents:
                    sets.setdefault(e.get('layer', 0), set()).add(int(round(e['pitch'])))
                common = set.intersection(*sets.values())
                if len(common) >= 3:
                    ents = [e for e in ents if int(round(e['pitch'])) in common]
            by = {}
            for e in ents:
                by.setdefault(e.get('layer', 0), []).append(e['cal']['body'])
            med = {k: float(np.median(v)) for k, v in by.items()}
            ref = max(med.values())          # the loudest layer as measured (not as named)
            self.lv[inst] = (ref, {k: med[k] - ref for k in med})
        return self.lv[inst]

    def groups(self, inst):
        key = ('groups', inst)
        if key not in self.lv:
            g = {}
            ps = {}
            for e in self.idx[inst]:
                if e['pitch'] is None:
                    continue
                k = int(round(e['pitch']))          # one recorded note = one group (its takes differ by cents)
                g.setdefault(k, {}).setdefault(e.get('layer', 0), []).append(e)
                ps.setdefault(k, []).append(e['pitch'])
            out = {}
            for k in g:
                for L in g[k]:
                    g[k][L].sort(key=lambda e: e['path'])
                out[float(np.mean(ps[k]))] = g[k]
            self.lv[key] = out
        return self.lv[key]

    def note_gain_db(self, inst, ent, target):
        """dB to apply so this sample sits at the target dynamic: the layer's measured level is matched, and 70 % of
        this one file's deviation from its layer is evened out (a weak open-string take no longer drops out).
        Returns (gain_db, residual_db): residual = how far the layer was pushed (it drives the tilt)."""
        ref, ldb = self.levels(inst)
        L = ent.get('layer', 0)
        multi = len(ldb) > 1
        resid = target - ldb[L]
        resid = float(np.clip(resid, -12, 12)) if multi else float(np.clip(resid, -24, 12))
        layer_level = ref + ldb[L]
        dev = ent['cal']['body'] - layer_level
        g = (-20.0 + ldb[L] + resid) - (layer_level + 0.7 * float(np.clip(dev, -12, 12)))
        return g, resid

    def nearest_layer(self, inst, layers, target):
        _, ldb = self.levels(inst)
        return min(layers, key=lambda L: (abs(ldb[L] - target), -L))

    def pick_layer(self, inst, layers, target):
        """Velocity chooses the timbre: the softest recorded layer that needs at most PUSH_MAX dB of lift to reach
        the dynamic; a louder dynamic gets the louder (harder, brighter) layer pulled down to level, never a soft
        layer turned up (a soft sample made loud sounds louder, not harder: the MIDI-ish tell)."""
        _, ldb = self.levels(inst)
        ok = [L for L in layers if ldb[L] >= target - PUSH_MAX]
        if ok:
            return min(ok, key=lambda L: (ldb[L], -L))
        return max(layers, key=lambda L: (ldb[L], L))

    # ---- what this part has played on this pitch (the round-robin memory)
    def _hist(self, part, pitch):
        return self.rr.setdefault(('hist', part, pitch), {})

    def _pick_fresh(self, part, pitch, pool, t):
        """From a pool in order of preference: the first file of this very note (its takes, its other layers, a
        second section's recording of the same note) that this part has not played on this pitch in the last
        REPEAT_S seconds; if all were heard, the one of them heard longest ago, which is never the file just heard
        when the note has two or more files (a take rotation A-B-A, as a player's repeated strokes). Only when the
        note has a single file, just heard (within REUSE_MIN_S), does a neighbouring recorded note (pitch-shifted)
        stand in. Fourth fix round: before, a neighbour stood in whenever every take had been heard in the last 2 s,
        so fast ostinati were mostly shifted neighbours (library final: median shift 1.14 st)."""
        h = self._hist(part, pitch)
        best = min(abs(c[1] - pitch) for c in pool)
        own = [c for c in pool if c[3] != 'neighbour' and abs(c[1] - pitch) <= best + 0.5]
        rest = [c for c in pool if c not in own]
        for c in own:
            if t - h.get(c[0]['path'], -1e9) >= REPEAT_S:
                return c
        files = {c[0]['path'] for c in own}
        if own:
            c = min(own, key=lambda c: h.get(c[0]['path'], -1e9))
            if len(files) >= 2 or t - h.get(c[0]['path'], -1e9) >= REUSE_MIN_S or not rest:
                return c
        for c in rest:
            if t - h.get(c[0]['path'], -1e9) >= REPEAT_S:
                return c
        return min(pool, key=lambda c: h.get(c[0]['path'], -1e9))

    # ---- choosing a sample
    def choose(self, part, inst, pitch, target, t, phrase_layer=None, phrase_group=None, extra='', short=False):
        """(entry, group_pitch, layer, alt, inst) for a pitched note. alt names a round-robin substitute, if any;
        inst is the instrument whose file plays (the part's own, or its rr_with player)."""
        g = self.groups(inst)
        cands = sorted(g, key=lambda k: abs(k - pitch))
        near = [k for k in cands if reachable(k, pitch)]
        if not near:
            self.violations.append(dict(piece=self.piece, part=part, inst=inst, pitch=pitch, t=round(t, 2),
                                        nearest=cands[0]))
            near = cands[:1]
        grp = near[0]
        if phrase_group is not None and phrase_group in near and abs(phrase_group - pitch) <= abs(grp - pitch) + 1.01:
            grp = phrase_group          # stay on the phrase's source group when it is about as close
        if phrase_layer is not None and phrase_layer not in g[grp]:
            for k in near:              # another group with the phrase's layer, at most 1 st further
                if phrase_layer in g[k] and abs(k - pitch) <= abs(grp - pitch) + 1.0:
                    grp = k
                    break
        layers = g[grp]
        L = phrase_layer if phrase_layer in layers else self.pick_layer(inst, list(layers), target)
        cell = layers[L]
        key = (part, inst, grp, L)
        i = self.rr.get(key, 0)
        self.rr[key] = i + 1
        # the round-robin pool, in order of preference: this note's own takes (rotating); for a note outside a
        # slur also the same note's other dynamic layers that need no more than PUSH_MAX of lift (level-matched by
        # the gain); then a second player's takes (Part.rr_with, e.g. violas with the cellos' spiccato); then the
        # neighbouring recorded notes in reach (shift still within the cap), nearest first
        _, ldb = self.levels(inst)
        pool = [(cell[(i + j) % len(cell)], grp, L, '', inst) for j in range(len(cell))]
        if phrase_layer is None:
            pull = 12.0 if short else 9.0      # a pluck's louder take pulled down 12 dB is still a pluck
            for L2 in sorted(layers, key=lambda x: abs(ldb[x] - ldb[L])):
                if L2 != L and target - ldb[L2] <= PUSH_MAX and ldb[L2] - target <= pull:
                    pool += [(e, grp, L2, 'layer', inst) for e in layers[L2]]
        if extra:
            g2 = self.groups(extra)
            mine = []
            for k in sorted((k for k in g2 if reachable(k, pitch)), key=lambda k: abs(k - pitch)):
                L2 = self.pick_layer(extra, list(g2[k]), target)
                mine += [(e, k, L2, 'player', extra) for e in g2[k][L2]]
            if mine and abs(mine[0][1] - pitch) < abs(grp - pitch) - 0.5:
                pool = mine + pool          # the second section has this note recorded nearer: it leads
            else:
                pool += mine
        # neighbours: a short note may take any recorded note in reach (a third take only when the nearer ones were
        # all heard in the last 2 s); inside a slur only a near one (the line's timbre stays put)
        reach = PITCH_CAP + 0.3 if phrase_layer is None else 1.51
        for k in sorted(near, key=lambda k: abs(k - pitch)):
            if k != grp and L in g[k] and abs(k - pitch) <= max(reach, abs(grp - pitch) + 0.01):
                pool += [(e, k, L, 'neighbour', inst) for e in g[k][L]]
        ent, grp, L, alt, inst_used = self._pick_fresh(part, round(pitch), pool, t)
        self._hist(part, round(pitch))[ent['path']] = t
        return ent, grp, L, alt, inst_used

    def drop_caches(self):
        """Free the decoded and resampled audio (between pieces: little is shared, and the machine is shared)."""
        self.raw.clear()
        self.cache.clear()
        self.raw_bytes = self.cache_bytes = 0

    def reset(self, piece):
        """A new section: round-robin positions and the 'last file heard' memory start afresh."""
        self.piece = piece
        self.rr = {}

    def choose_perc(self, part, inst, stroke, target, t):
        """A drum stroke: every recorded take of the articulation within 6 dB of the dynamic is in the pool (all
        layers and round-robins), and the one this part played longest ago plays (so the same file never returns
        on the same beat of every bar). Returns (entry, gain_db, alt)."""
        art, _, drum = stroke.partition(':')
        ents = [e for e in self.idx[inst] if e['art'] == art and (not drum or e['drum'].endswith(drum))]
        top = max(e['cal']['body'] for e in ents)
        ents = sorted(ents, key=lambda e: e['path'])
        want = top + target
        pool = [e for e in ents if abs(e['cal']['body'] - want) <= 6.0]
        if len(pool) < 3:
            pool = sorted(ents, key=lambda e: abs(e['cal']['body'] - want))[:3]
        h = self._hist(part, stroke)
        ent = min(pool, key=lambda e: (h.get(e['path'], -1e9), abs(e['cal']['body'] - want)))
        alt = 'rr' if h else ''
        h[ent['path']] = t
        # level: the stroke sits at the dynamic (its recorded level brought to -20 dBFS + target); at most 12 dB of
        # correction, so a soft stroke stays a soft stroke
        g = -20.0 + target - ent['cal']['body']
        g = float(np.clip(g, -20.0 + target - top - 12, -20.0 + target - top + 12))
        return ent, g, alt


# ---------------------------------------------------------------------------------------------------- helpers

def _fade_in(n):
    return np.sin(np.linspace(0, np.pi / 2, max(1, n)))[:, None]


def _fade_out(n):
    return np.cos(np.linspace(0, np.pi / 2, max(1, n)))[:, None]


def _xf_join(a, b, n):
    """Crossfade the end of a into the start of b over n samples; gains compensated for the two chunks' measured
    correlation, so neither a dip (uncorrelated) nor a bump (in phase) appears."""
    n = min(n, len(a), len(b))
    if n <= 1:
        return np.concatenate([a, b])
    x, y = a[-n:], b[:n]
    rho = float(np.sum(x * y) / (np.sqrt(np.sum(x * x) * np.sum(y * y)) + 1e-12))
    t = np.linspace(0, 1, n)
    go, gi = np.cos(t * np.pi / 2), np.sin(t * np.pi / 2)
    comp = 1.0 / np.sqrt(np.maximum(0.25, go ** 2 + gi ** 2 + 2 * go * gi * rho))
    mid = x * (go * comp)[:, None] + y * (gi * comp)[:, None]
    return np.concatenate([a[:-n], mid, b[n:]])


def _extend(y, a, b, need):
    """y lengthened to `need` samples by looping its steady body y[a:b] (correlation-compensated crossfades)."""
    out = y
    seg = y[a:b]
    xf = min(int(0.12 * SR), len(seg) // 3)
    k = 0
    while len(out) < need:
        s = seg[(k * int(0.37 * SR)) % max(1, len(seg) // 2):] if k else seg   # vary the loop entry
        if len(s) < 2 * xf:
            s = seg
        out = _xf_join(out, s, xf)
        k += 1
    return out


def _add(a, b):
    if len(a) < len(b):
        a, b = b, a
    a = a.copy()
    a[:len(b)] += b
    return a


def _env_rms(y, i, w):
    i = int(np.clip(i, 0, max(0, len(y) - 1)))
    seg = y[max(0, i - w // 2):i + w // 2]
    return float(np.sqrt(np.mean(seg ** 2)) + 1e-9) if len(seg) else 1e-9


def _tilt(y, db, hz=2500.0):
    """Static first-order high shelf (dB above ~hz)."""
    if abs(db) < 0.05:
        return y
    b, a = signal.butter(1, hz, 'highpass', fs=SR)
    hi = signal.lfilter(b, a, y, axis=0)
    return (y + hi * (10 ** (db / 20) - 1)).astype(np.float32)


def _tilt_curve(y, db_curve, hz=2500.0):
    b, a = signal.butter(1, hz, 'highpass', fs=SR)
    hi = signal.lfilter(b, a, y, axis=0)
    return (y + hi * (10 ** (db_curve / 20) - 1)[:, None]).astype(np.float32)


def _swell_db(n, kind):
    if not kind or n <= 1:
        return None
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
        return None
    return db


def _pan(y, pan, width):
    mid = 0.5 * (y[:, 0] + y[:, 1])
    side = 0.5 * (y[:, 0] - y[:, 1]) * width
    l, r = mid + side, mid - side
    a = (pan + 1) * np.pi / 4
    return np.stack([l * np.cos(a) * 1.4142, r * np.sin(a) * 1.4142], axis=1).astype(np.float32)


def _peaking(f0, gain_db, q):
    """RBJ peaking biquad (b, a)."""
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / SR
    al = np.sin(w) / (2 * q)
    b = np.array([1 + al * A, -2 * np.cos(w), 1 - al * A])
    a = np.array([1 + al / A, -2 * np.cos(w), 1 - al / A])
    return b / a[0], a / a[0]


def _shelf(f0, gain_db, slope=0.7):
    """RBJ high-shelf biquad (b, a): a gentle top cut or lift instead of a low-pass (an instrument keeps its bite)."""
    A = 10 ** (gain_db / 40)
    w = 2 * np.pi * f0 / SR
    al = np.sin(w) / 2 * np.sqrt((A + 1 / A) * (1 / slope - 1) + 2)
    c = np.cos(w)
    b = np.array([A * ((A + 1) + (A - 1) * c + 2 * np.sqrt(A) * al), -2 * A * ((A - 1) + (A + 1) * c),
                  A * ((A + 1) + (A - 1) * c - 2 * np.sqrt(A) * al)])
    a = np.array([(A + 1) - (A - 1) * c + 2 * np.sqrt(A) * al, 2 * ((A - 1) - (A + 1) * c),
                  (A + 1) - (A - 1) * c - 2 * np.sqrt(A) * al])
    return b / a[0], a / a[0]


def _glide(y, i0, n, semis, dip_db=-4.0):
    """Portamento on the tail of a note: from sample i0, over n samples, the pitch slides by `semis` (smoothstep) and
    the level eases by dip_db; the rest of y after the slide keeps the slid pitch."""
    if i0 >= len(y) - 4:
        return y
    tail = len(y) - i0
    x = np.clip(np.arange(tail) / max(1, n), 0, 1)
    s = x * x * (3 - 2 * x)
    rate = 2 ** (semis * s / 12)
    pos = i0 + np.concatenate([[0], np.cumsum(rate[:-1])])
    keep = pos < len(y) - 1
    pos = pos[keep]
    out = np.empty((len(pos), 2), np.float32)
    idx = np.arange(len(y))
    for c in range(2):
        out[:, c] = np.interp(pos, idx, y[:, c])
    out *= (10 ** (dip_db * s[keep] / 20))[:, None]
    return np.concatenate([y[:i0], out])


# ---------------------------------------------------------------------------------------------------- notes

def _sus_buffer(bank, d, ent, target_pitch, skip_s, hold_s, end, xf_in_s, xf_out_s, rel_s, glide=None):
    """One held note from one sample. skip_s: where in the sample to start (s, original time); hold_s: from that
    start to the note's end (or to the start of its legato crossfade); end: 'legato' | 'release' | 'exp'."""
    y, tr = bank.shifted(ent, target_pitch)
    c = ent['cal']
    att, rel_at, rel_end = c['att'] * tr, c['rel'] * tr, c['end'] * tr
    skip = int(skip_s * tr * SR) if skip_s else 0
    skip = min(skip, max(0, len(y) - int(0.2 * SR)))
    hold = max(1, int(hold_s * SR))
    rel_i = int(rel_at * SR)
    if end == 'legato':
        tail = int(xf_out_s * SR) + (int(0.35 * SR) if glide else 0)
    elif end == 'exp':
        tail = int(rel_s * SR)
    else:
        tail = int(0.04 * SR)
    need = skip + hold + tail
    body_end = rel_i if c.get('tail') and rel_i > skip + int(0.2 * SR) else len(y) - int(0.05 * SR)
    if need > body_end:
        a = int(min(att + 0.12 * tr, 0.45 * body_end / SR) * SR)
        a = max(a, skip)
        b = max(a + int(0.3 * SR), body_end - int(0.05 * SR))
        body = _extend(y[:body_end], a, min(b, body_end), need)
    else:
        body = y[:need]
    body = body[skip:need].copy()
    if xf_in_s:
        # a legato entry joins at the sample's attack end; where that is capped (a very slow bow), the remaining
        # rise is levelled out so the line does not dip
        a_i = int(att * SR)
        if a_i > skip + int(0.02 * SR):
            w = int(0.03 * SR)
            g0 = float(np.clip(_env_rms(y, a_i, w) / _env_rms(y, skip + w // 2, w), 1.0, 2.5))
            k = min(len(body), a_i - skip)
            body[:k] *= np.linspace(g0, 1.0, k)[:, None]
        k = min(len(body), int(xf_in_s * SR))
        body[:k] *= _fade_in(k)
    if end == 'legato':
        if glide:
            g0, gn, semis = glide
            body = _glide(body, max(0, g0), gn, semis)
        k = int(xf_out_s * SR)
        h = min(hold, len(body))
        out = body[:h + k].copy()
        kk = len(out) - h
        if kk > 0:
            out[h:] *= _fade_out(kk)
        return out
    if end == 'exp':
        h = min(hold, len(body))
        r = len(body) - h
        body[h:] *= np.exp(-6.91 * np.linspace(0, 1, r))[:, None]
        return body
    # natural release: crossfade into the file's own release (the player stopping, then the room)
    h = min(hold, len(body) - 1)
    xr = int(0.04 * SR)
    if c.get('tail') and rel_end > rel_at + 0.1:
        r0 = max(0, rel_i - int(0.03 * SR))
        cap = max(0.4, min(1.6, 3 * d.get('release', 0.3))) if rel_s is None else max(0.2, rel_s * 2)
        r1 = min(len(y), int((rel_end + 0.05) * SR), r0 + int(cap * SR))
        seg = y[r0:r1].copy()
        if len(seg) > xr * 2:
            w = int(0.04 * SR)
            gm = _env_rms(body, h, w) / _env_rms(y, r0 + w // 2, w)
            seg *= float(np.clip(gm, 10 ** (-12 / 20), 10 ** (12 / 20)))
            if rel_s is not None:
                # an explicit release (Note.rel, e.g. a player lifting off before a parry rest): the recorded release
                # also dies away in dB over its length (to -40 dB), so a short release is a lift-off, not a hold and
                # a fade (fourth fix round: the release held near full level, then fell in 80 ms like a gate)
                seg *= (10 ** (-2.0 * np.linspace(0, 1, len(seg))))[:, None]
            # its last 80 ms faded whether or not the file's release had died there (a file that ends while still
            # sounding stopped in one sample: the theme's tick at 25.6 s)
            k = min(len(seg) // 3, int(0.08 * SR))
            seg[-k:] *= _fade_out(k) ** 2
            head = body[:h + xr]
            return _xf_join(head, seg, xr)
    rel = int((d.get('release', 0.3) if rel_s is None else rel_s) * SR)
    out = body[:h].copy()
    seg = body[h:h + rel].copy() if len(body) > h else np.zeros((0, 2), np.float32)
    if len(seg) < rel:
        seg = np.concatenate([seg, np.zeros((rel - len(seg), 2), np.float32)])
    seg *= np.cos(np.linspace(0, np.pi / 2, rel))[:, None] ** 2
    return np.concatenate([out, seg])


def _short_buffer(bank, ent, target_pitch, skip_s, keep_s, cents=0.0):
    y, tr = bank.shifted(ent, target_pitch, cents)
    skip = min(int(skip_s * SR), max(0, len(y) - 2))
    keep = max(1, int(keep_s * SR))
    z = y[skip:skip + keep].copy()
    if skip + keep < len(y):
        pk = float(np.abs(y).max()) + 1e-9
        lvl = _env_rms(y, skip + keep, int(0.02 * SR))
        if lvl > pk * 10 ** (-45 / 20):     # still sounding: damp it like a stopped string (-40 dB over 50 ms)
            k = min(len(z), int(0.05 * SR))
            z[-k:] *= np.exp(-4.6 * np.linspace(0, 1, k))[:, None]
        else:
            k = min(len(z), int(0.015 * SR))
            z[-k:] *= _fade_out(k)
    return z


def _phrases(notes, tsec, offset_s):
    """Split a part's notes (sorted) into slurred phrases: a legato note joins the previous one if it starts within
    80 ms of its end."""
    out = []
    prev_end = None
    for n in notes:
        t0 = tsec(n.t) + offset_s
        if n.legato and out and prev_end is not None and abs(prev_end - t0) < 0.08:
            out[-1].append(n)
        else:
            out.append([n])
        prev_end = tsec(n.t + n.d) + offset_s
    return out


def render_part(bank, part, tsec, total, rng, offset_s=0.0, min_start_s=0.0, send_out=None):
    """One part's dry stereo signal (total samples), already seated (pan, width, distance). tsec(beat) -> seconds.
    send_out: a dict that receives 'send', the additional room send of notes with Note.send_db (the hall answering a
    parry rest), filtered like the part; it is added to the part's reverb send only."""
    out = np.zeros((total, 2), np.float32)
    boost = np.zeros((total, 2), np.float32) if send_out is not None and any(n.send_db for n in part.notes) else None
    is_synth = part.inst in synth.SYNTHS
    d = None if is_synth else S.INSTR[part.inst]
    fam = seating.family(part.inst)
    pan, width, row, _ = seating.seat(part)
    g_part = 10 ** (part.level / 20)
    xf = XF['strings'] if fam in STRING_FAM else XF['brass'] if fam in BRASS_FAM else XF['winds']
    porta = part.porta if part.porta is not None else PORTA.get(part.inst, 0.0)
    notes = sorted(part.notes, key=lambda n: n.t)

    def place(y, start_s, n_pan, send_db=0.0):
        y = _pan(y, pan if n_pan is None else n_pan, width)
        y *= g_part
        k = min(len(y), int(END_FADE_S * SR))
        if k > 1:
            y[-k:] *= _fade_out(k)
        k = min(len(y) // 4, int(START_FADE_S * SR))     # a trimmed file can start mid-cycle: no step at the onset
        if k > 1:
            y[:k] *= np.linspace(0, 1, k, dtype=np.float32)[:, None]
        start = int(round(start_s * SR))
        a, b = max(0, start), min(total, start + len(y))
        if b > a:
            out[a:b] += y[a - start:b - start]
            if boost is not None and send_db:
                boost[a:b] += y[a - start:b - start] * (10 ** (send_db / 20) - 1)

    if is_synth:
        for n in notes:
            t0 = tsec(n.t) + offset_s
            dur = tsec(n.t + n.d) + offset_s - t0
            y = synth.SYNTHS[part.inst](n.p, dur + 1.5, n.v, rng).copy()
            if part.inst == 'lithophone':      # every stone sits at its dynamic, whatever its pitch's partials
                pk = np.sqrt(np.mean(y[:int(0.4 * SR)] ** 2)) + 1e-9
                y *= 10 ** ((-20 + 0.6 * dyn_db(n.v)) / 20) / pk
            sw = _swell_db(int(dur * SR), n.swell)
            if sw is not None:
                k = min(len(sw), len(y))
                y[:k] *= (10 ** (sw[:k] / 20))[:, None]
                y[k:] *= 10 ** (sw[-1] / 20)
            place(y, t0, n.pan, n.send_db)
            bank.log.append(dict(piece=bank.piece, part=part.name, inst=part.inst, t=round(t0, 3), p=n.p,
                                 synth=True, v=round(n.v, 3)))
        return _done(out, boost, part, row, send_out)

    main_inst = part.inst
    for ph in _phrases(notes, tsec, offset_s):
        inst = main_inst
        if part.alt and d['kind'] != 'perc':
            g0 = bank.groups(main_inst)
            if any(not any(reachable(k, float(n.p)) for k in g0) for n in ph):
                inst = part.alt          # the whole phrase goes to the alternate player (never note by note)
        d = S.INSTR[inst]
        kind = d['kind']
        times = [(tsec(n.t) + offset_s, tsec(n.t + n.d) + offset_s) for n in ph]
        targets = [dyn_db(n.v) for n in ph]
        if kind == 'perc':
            for n, (t0, t1), tg in zip(ph, times, targets):
                ent, g, alt = bank.choose_perc(part.name, inst, n.p, tg, t0)
                g += rng.uniform(-1.0, 1.0)
                ring = d.get('ring', 1.0) if n.ring is None else n.ring
                y = _short_buffer(bank, ent, None, n.off, (t1 - t0) + ring,
                                  cents=rng.uniform(-PERC_DETUNE, PERC_DETUNE)) * 10 ** (g / 20)
                sp = min(ent['cal']['speak'], SPEAK_MAX, max(0.0, t0 - min_start_s))
                place(y, t0 - sp, n.pan, n.send_db)
                bank.log.append(dict(piece=bank.piece, part=part.name, inst=inst, t=round(t0, 3), p=n.p,
                                     path=ent['path'], shift=0.0, layer=0, nlayers=1, target=round(tg, 1),
                                     alt=alt, legato=False, kind='perc'))
            continue
        # one layer and one source group for a slurred phrase; the layer nearest the phrase's middle dynamic
        _, ldb = bank.levels(inst)
        pl = None
        if len(ph) > 1:      # the phrase's layer: chosen for its louder notes (75th percentile), so its peaks are
            # not a soft layer pushed up, among the layers every note's nearest recording has (no flip mid-phrase)
            gg = bank.groups(inst)
            common = set(ldb)
            for n in ph:
                nr = [k for k in gg if reachable(k, float(n.p))]
                if nr:
                    common &= set(gg[min(nr, key=lambda k: abs(k - float(n.p)))])
            pl = bank.pick_layer(inst, sorted(common or ldb), float(np.percentile(targets, 75)))
        # section strings whose phrase dynamic lies between two recorded layers play both, crossfaded at equal power
        # (a mezzo-forte section is neither the piano take turned up nor the forte take turned down)
        passes = [(pl, 1.0)]
        if pl is not None and kind == 'sus' and d.get('section'):
            T = float(np.percentile(targets, 75))
            lays = sorted(common or ldb, key=lambda x: ldb[x])
            lo = [x for x in lays if ldb[x] <= T]
            hi = [x for x in lays if ldb[x] > T]
            if lo and hi:
                a_, b_ = lo[-1], hi[0]
                pos = (T - ldb[a_]) / (ldb[b_] - ldb[a_])
                if 0.2 <= pos <= 0.8:
                    passes = [(b_, np.sin(pos * np.pi / 2)), (a_, np.cos(pos * np.pi / 2))]
        for pass_i, (pl, wmul) in enumerate(passes):
            pg = None
            buf_start = None
            pieces = []
            curve_pts = []
            for i, (n, (t0, t1), tg) in enumerate(zip(ph, times, targets)):
                pitch = float(n.p)
                short = kind != 'sus'
                if short:
                    pitch += rng.uniform(-0.03, 0.03)    # ±3 cents: no two plucks are the same
                extra = part.rr_with if short else ''
                ent, grp, L, alt, ninst = bank.choose(part.name, inst, pitch, tg, t0, pl, pg, extra, short)
                pg = grp if len(ph) > 1 else None
                gdb, resid = bank.note_gain_db(ninst, ent, tg)
                c = ent['cal']
                tr = 2 ** -((pitch - ent['pitch']) / 12)
                leg_in = i > 0
                leg_out = i < len(ph) - 1
                sources = [(ent, gdb, resid, None)]
                # section strings between two layers: both, at equal power
                if (not leg_in and not leg_out and d.get('section') and kind == 'sus' and len(ldb) > 1 and not n.swell):
                    lays = sorted(ldb, key=lambda x: ldb[x])
                    lo = [x for x in lays if ldb[x] <= tg]
                    hi = [x for x in lays if ldb[x] > tg]
                    if lo and hi:
                        a_, b_ = lo[-1], hi[0]
                        pos = (tg - ldb[a_]) / (ldb[b_] - ldb[a_])
                        if 0.25 <= pos <= 0.75 and a_ in bank.groups(inst)[grp] and b_ in bank.groups(inst)[grp]:
                            ea = bank.groups(inst)[grp][a_][0]
                            eb = bank.groups(inst)[grp][b_][0]
                            ga, ra = bank.note_gain_db(inst, ea, tg)
                            gb, rb = bank.note_gain_db(inst, eb, tg)
                            sources = [(ea, ga, ra, np.cos(pos * np.pi / 2)), (eb, gb, rb, np.sin(pos * np.pi / 2))]
                # a long swell: the layers cross with the swell (the timbre opens as it grows)
                dur = t1 - t0
                if kind == 'sus' and n.swell in ('swell', 'cresc', 'dim', 'arch') and dur >= 1.2 and len(ldb) > 1:
                    L_lo = bank.nearest_layer(inst, list(bank.groups(inst)[grp]), tg - 10)
                    if L_lo != L:
                        e_lo = bank.groups(inst)[grp][L_lo][0]
                        g_lo, r_lo = bank.note_gain_db(inst, e_lo, tg)
                        sources = [(ent, gdb, resid, 'hi'), (e_lo, g_lo, r_lo, 'lo')]
                if short:
                    ring = d.get('ring', 1.0) if n.ring is None else n.ring
                    y = None
                    for e_, g_, r_, w_ in sources:
                        z = _short_buffer(bank, e_, pitch, n.off + rng.uniform(0, 0.002), dur + ring)
                        # a loud layer pulled down is darkened a little; a short note is never brightened (no fizz)
                        z = _tilt(z * 10 ** ((g_ + rng.uniform(-0.5, 0.5)) / 20), float(np.clip(0.3 * r_, -3, 0)))
                        y = z
                    sp = min(c['speak'] * tr, SPEAK_MAX, max(0.0, t0 - min_start_s))
                    place(y, t0 - sp, n.pan, n.send_db)
                else:
                    if leg_in:
                        start = t0 - xf / 2
                        skip = float(np.clip(c['att'], 0.03, 0.35)) + n.off
                        xin = xf
                    else:
                        sp = min(c['speak'] * tr, SPEAK_MAX, max(0.0, t0 - min_start_s))
                        start = t0 - sp
                        skip = n.off
                        xin = 0.0
                    glide = None
                    if leg_out:
                        nt0 = times[i + 1][0]
                        hold = (nt0 - xf / 2) - start
                        endm = 'legato'
                        interval = float(ph[i + 1].p) - float(n.p)
                        if (porta and abs(interval) >= 3 and dur >= 0.3 and times[i + 1][1] - nt0 >= 0.25 and
                                rng.random() < porta):
                            gn = int(0.09 * SR)
                            glide = (int(hold * SR) - gn, gn + int(xf * SR), 0.9 * interval)
                    elif n.rel is not None and n.rel >= 0.6:
                        hold, endm = t1 - start, 'exp'
                    else:
                        hold, endm = t1 - start, 'release'
                    y = None
                    for e_, g_, r_, w_ in sources:
                        z = _sus_buffer(bank, d, e_, float(n.p), skip, hold, endm, xin, xf, n.rel, glide)
                        z *= 10 ** (g_ / 20)
                        if len(ph) == 1:
                            z = _tilt(z, float(np.clip(0.3 * r_, -3, 3)))
                        if w_ is not None and not isinstance(w_, str):
                            z *= w_
                        if isinstance(w_, str):
                            sw = _swell_db(int(dur * SR), n.swell)
                            cur = np.full(len(z), sw[-1])
                            o = int((t0 - start) * SR)
                            k = min(len(sw), len(z) - o)
                            cur[:o] = sw[0]
                            cur[o:o + k] = sw[:k]
                            wx = np.clip((cur + 10) / 10, 0, 1)
                            z *= (np.sin(wx * np.pi / 2) if w_ == 'hi' else np.cos(wx * np.pi / 2))[:, None]
                        y = z if y is None else _add(y, z)
                    sw = _swell_db(int(dur * SR), n.swell)
                    if sw is not None and n.swell == 'lean' and len(ph) > 1:
                        # inside a slur the player leans into the line, not into each note: no dip at the joins
                        h = len(sw) // 2
                        if leg_in:
                            sw[:h] = np.maximum(sw[:h], sw[h])
                        if leg_out:
                            sw[h:] = np.maximum(sw[h:], sw[h])
                    if sw is not None:
                        o = int(max(0.0, t0 - start) * SR)
                        cur = np.full(len(y), sw[-1])
                        cur[:o] = sw[0]
                        k = min(len(sw), len(y) - o)
                        cur[o:o + k] = sw[:k]
                        y = y * (10 ** (cur / 20))[:, None]
                    if len(ph) == 1:
                        place(y, start, n.pan, n.send_db)
                    else:
                        if buf_start is None:
                            buf_start = start
                        pieces.append((start, y, n.pan, resid, n.send_db))
                        curve_pts.append((t0, t1, resid))
                bank.log.append(dict(piece=bank.piece, part=part.name, inst=ninst, t=round(t0, 3), p=n.p,
                                     path=ent['path'], shift=round(pitch - ent['pitch'], 3), layer=int(L),
                                     nlayers=len(bank.levels(ninst)[1]), target=round(tg, 1), resid=round(resid, 1), alt=alt,
                                     legato=leg_in, kind=kind, src=round(grp, 1), xfade=len(sources) > 1 or pass_i > 0,
                                     dup=pass_i > 0,
                                     glide=bool(not short and leg_out and glide)))
            if pieces:
                # the phrase's expression: one continuous line through the notes' dynamics (moves over the last third
                # of each note), driving level and tilt together
                end = max(s + len(y) / SR for s, y, _, _, _ in pieces)
                L_ = int((end - buf_start) * SR) + 1
                tt = buf_start + np.arange(L_) / SR
                xs, ys = [], []
                for k, (a, b, r) in enumerate(curve_pts):
                    xs.append(a)
                    ys.append(r)
                    if k + 1 < len(curve_pts):
                        xs.append(max(a + 0.01, b - max(0.12, (b - a) / 3)))
                        ys.append(r)
                cur = np.interp(tt, xs, ys)
                buf = np.zeros((L_, 2), np.float32)
                bst = np.zeros((L_, 2), np.float32) if any(p_[4] for p_ in pieces) else None
                for s, y, _, r, sdb in pieces:   # each note carries its own level: the line moves it toward the next
                    o = int(round((s - buf_start) * SR))
                    k = min(len(y), L_ - o)
                    z = y[:k] * (10 ** ((cur[o:o + k] - r) / 20))[:, None]
                    buf[o:o + k] += z
                    if bst is not None and sdb:
                        bst[o:o + k] += z * (10 ** (sdb / 20) - 1)
                buf = _tilt_curve(buf, np.clip(0.3 * cur, -3, 3))
                place(buf * wmul, buf_start, pieces[0][2])
                if bst is not None and boost is not None:   # the boosted notes' extra send, seated like the phrase
                    z = _pan(_tilt_curve(bst, np.clip(0.3 * cur, -3, 3)) * wmul, pieces[0][2] if pieces[0][2]
                             is not None else pan, width) * g_part
                    a0 = int(round(buf_start * SR))
                    a, b = max(0, a0), min(total, a0 + len(z))
                    if b > a:
                        boost[a:b] += z[a - a0:b - a0]
    return _done(out, boost, part, row, send_out)


def _done(out, boost, part, row, send_out):
    if boost is not None:
        send_out['send'] = _finish(boost, part, row)
    return _finish(out, part, row)


def _finish(out, part, row):
    air = seating.ROW_AIR_DB[row]
    if air:
        sos = signal.butter(1, 5000, 'highpass', fs=SR, output='sos')
        out = out + signal.sosfilt(sos, out, axis=0).astype(np.float32) * (10 ** (air / 20) - 1)
    if part.hp:
        sos = signal.butter(2, part.hp, 'highpass', fs=SR, output='sos')
        out = signal.sosfilt(sos, out, axis=0).astype(np.float32)
    if part.lp:
        sos = signal.butter(2, part.lp, 'lowpass', fs=SR, output='sos')
        out = signal.sosfilt(sos, out, axis=0).astype(np.float32)
    for f in part.eq:
        f0, gdb, q = f[:3]
        filt = _shelf(f0, gdb, q) if len(f) > 3 and f[3] == 'hs' else _peaking(f0, gdb, q)
        out = signal.lfilter(*filt, out, axis=0).astype(np.float32)
    return out.astype(np.float32)


def write(path, y, sr=SR):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    sf.write(path, y, sr, subtype='FLOAT' if path.endswith('.wav') else None)
