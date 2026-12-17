"""Notes, parts and scores. Time is in beats (quarter notes) from the piece's bar 1, beat 1.

A Note is one articulated event: pitch (MIDI, or a percussion stroke name), start and length in beats,
velocity 0-1, and the playing details (legato, swell, ring). A Part is one player (one instrument, one place on
the stage, one stem). A Score is the parts plus tempo and meter.
"""
import random
from dataclasses import dataclass, field, replace

from .notes import m


@dataclass
class Note:
    t: float            # start, beats
    d: float            # length, beats
    p: object           # MIDI pitch (int) or percussion stroke (str)
    v: float = 0.7      # velocity 0-1
    legato: bool = False   # joined to the previous note of the part (skips the new attack, overlaps)
    swell: str = ''     # '' | 'cresc' | 'dim' | 'arch' | 'fp' : a gain shape over the note
    ring: float = None  # override: how long a short note may ring past its length (s)
    pan: float = None   # override the part's pan
    grid: bool = False  # grid-critical (low hits): never humanized
    off: float = 0.0    # extra start offset into the sample (s)
    rel: float = None   # held notes: release length (s), overriding the instrument's (a long natural decay)
    send_db: float = 0.0   # extra room send for this note (dB): the last notes before a parry rest ring into the hall


@dataclass
class Part:
    name: str
    inst: str               # instrument key (samples.INSTR or synth.SYNTHS)
    stem: str               # 'low' | 'pulse' | 'motif' | 'colour'
    pan: float = 0.0        # -1 left .. +1 right
    level: float = 0.0      # dB
    width: float = 0.6      # stereo width of the (stereo) sample, 0 mono .. 1 as recorded
    send: float = 0.25      # reverb send (linear)
    hp: float = 0.0         # high-pass Hz (0 = off)
    lp: float = 0.0         # low-pass Hz (0 = off)
    tight: float = 1.0      # humanize scale (0 = robot, 1 = the section's own timing habits, seating.py)
    eq: tuple = ()          # filters ((hz, dB, Q), ...) peaking, or (hz, dB, Q, 'hs') a high shelf (Q = slope 0.5-1)
    seat: str = ''          # '' = the seating plan (seating.py); 'own' = keep this part's pan and width
    porta: float = None     # portamento chance on wide legato leaps (None = the instrument's default)
    alt: str = ''           # a second player for whole phrases this instrument cannot reach within 2 semitones
    rr_with: str = ''       # short notes: a second section whose takes join the round-robin pool (cello + viola spic)
    notes: list = field(default_factory=list)

    def add(self, t, d, p, v=0.7, **kw):
        if isinstance(p, str) and p[0] in 'ABCDEFG' and any(c.isdigit() for c in p):
            p = m(p)
        self.notes.append(Note(t, d, p, v, **kw))
        return self

    def seq(self, t0, items, v=0.7, **kw):
        """items: [(pitch, beats), ...]; pitch None = rest. Returns the end time."""
        t = t0
        for it in items:
            p, d = it[0], it[1]
            vv = it[2] if len(it) > 2 else v
            if p is not None:
                self.add(t, d, p, vv, **kw)
            t += d
        return t


@dataclass
class Score:
    title: str
    bpm: float
    beats_per_bar: int
    bars: int
    parts: list = field(default_factory=list)
    seed: int = 1
    rubato: list = field(default_factory=list)   # [(first_bar, end_bar)]: phrases that breathe (time_s)

    @property
    def spb(self):
        return 60.0 / self.bpm

    def time_s(self, beat):
        """Seconds of a beat position. Without rubato: beat * spb. With rubato, each listed phrase (bars
        [first_bar, end_bar)) keeps its start and end exactly on the grid, so loop points and section times do not
        move, but inside it the players press on a little in the middle and broaden into the cadence: the last bar
        about 5 % slower, and its last beat held a breath longer (about 90 ms at 75 BPM) before the next phrase."""
        t = beat * self.spb
        for b0, b1 in self.rubato:
            a, e = (b0 - 1) * self.beats_per_bar, (b1 - 1) * self.beats_per_bar
            if a <= beat <= e:
                return a * self.spb + _warp(beat - a, e - a, self.beats_per_bar) * self.spb
        return t
    def part(self, *a, **kw):
        p = Part(*a, **kw)
        self.parts.append(p)
        return p

    def bar(self, n, beat=1.0):
        """Beat time of bar n (1-based), beat (1-based)."""
        return (n - 1) * self.beats_per_bar + (beat - 1)


def _warp(x, L, bpb):
    """Rubato inside one phrase of L beats: position x (beats) -> warped beats, warp(0) = 0, warp(L) = L.
    Local beat length 1 + r(x): r rises smoothly to +5 % over the last bar and +12 % over the last beat (the breath);
    every earlier beat is shortened by the same small amount so the phrase keeps its length."""
    import numpy as np
    xs = np.linspace(0, L, int(L * 32) + 1)
    rit = np.clip((xs - (L - bpb)) / bpb, 0, 1) ** 2 * 0.05 + np.clip((xs - (L - 1)), 0, 1) * 0.07
    extra = np.trapezoid(rit, xs) if hasattr(np, 'trapezoid') else np.trapz(rit, xs)
    press = extra / max(1e-9, L - bpb)
    rate = 1 + rit - np.where(xs < L - bpb, press, 0.0)
    cum = np.concatenate([[0], np.cumsum(0.5 * (rate[1:] + rate[:-1]) * np.diff(xs))])
    cum *= L / cum[-1]
    return float(np.interp(x, xs, cum))


def humanize(score, ms=None, vel=0.035):
    """Seeded, deterministic, shaped like players rather than dice (no str hash; random.Random per part):
    - each section sits at its habitual place against the beat (seating.timing: low strings and brass a few ms late,
      plucks and percussion on it), plus a per-piece offset of ±3 ms for that section;
    - inside a part the timing drifts (AR(1): each note keeps 60 % of the last one's deviation), spread by the
      section's own jitter, so a player rushes or drags a little over a few notes instead of jittering note to note;
    - velocity drifts the same way (±vel), on top of the score's own phrase dynamics.
    Grid notes (low hits on the beat) and tight=0 parts are untouched. Returns a new list of parts."""
    from . import seating
    out = []
    for part in score.parts:
        r = random.Random(f'{score.seed}:{part.name}')
        rs = random.Random(f'{score.seed}:section:{seating.family(part.inst)}')
        lag, jit = seating.timing(part.inst)
        lag += rs.uniform(-3, 3)
        notes = []
        e_t = 0.0
        e_v = 0.0
        for n in sorted(part.notes, key=lambda n: n.t):
            if n.grid or part.tight == 0:
                notes.append(n)
                continue
            e_t = 0.6 * e_t + 0.8 * r.gauss(0, jit)
            e_v = 0.6 * e_v + 0.8 * r.gauss(0, vel)
            dt_ms = max(-25.0, min(25.0, (lag + e_t) * part.tight))
            notes.append(replace(n, t=n.t + dt_ms / 1000.0 / score.spb,
                                 v=min(1.0, max(0.05, n.v + e_v * part.tight))))
        out.append(replace(part, notes=notes))
    return out
