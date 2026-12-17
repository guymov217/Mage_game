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
    tight: float = 1.0      # humanize scale (0 = robot, 1 = the default ±8 ms / ±6 vel)
    eq: tuple = ()          # peaking filters ((hz, dB, Q), ...): e.g. a presence cut to keep the spell window clear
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

    @property
    def spb(self):
        return 60.0 / self.bpm

    def part(self, *a, **kw):
        p = Part(*a, **kw)
        self.parts.append(p)
        return p

    def bar(self, n, beat=1.0):
        """Beat time of bar n (1-based), beat (1-based)."""
        return (n - 1) * self.beats_per_bar + (beat - 1)


def humanize(score, ms=8.0, vel=0.06):
    """Seeded, deterministic: timing ±ms, velocity ±vel; grid notes untouched. Returns a new list of parts."""
    out = []
    for part in score.parts:
        r = random.Random(f'{score.seed}:{part.name}')   # stable across runs (no str hash)
        notes = []
        for n in part.notes:
            if n.grid or part.tight == 0:
                notes.append(n)
                continue
            dt = r.gauss(0, ms / 2.5) / 1000.0 * part.tight / score.spb   # beats
            dt = max(-ms, min(ms, dt * 1000 * score.spb)) / 1000 / score.spb
            dv = r.gauss(0, vel / 2.0) * part.tight
            notes.append(replace(n, t=n.t + dt, v=min(1.0, max(0.05, n.v + dv))))
        out.append(replace(part, notes=notes))
    return out
