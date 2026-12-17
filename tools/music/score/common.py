"""The Ordan motif and shared helpers (brief section 3). Every piece quotes these exact notes.

The motif is written as scale degrees (1 = the mode's tonic in the octave given; -2 = degree 5 an octave below;
0 = degree 7 below; 8 = the tonic an octave up) and lengths in eighths, so each map quotes it by degree in its own
mode (3.4): in D dorian D A B A; in G dorian G D E D; in D aeolian D A Bb A.

Originality (3.4): the return goes down to the second and lifts to the fourth before it stops on the third
(D A B A | E G F), and bar 7 leaps to the octave (D A B d A | F E D). The earlier draft's 1-5-6-5-4-3-2-1 shape
(D A B A G F E D) was the contour of a famous nursery tune (+7 +2 -2 -2 -2); no 5 consecutive intervals of it remain.
"""
import sys
import os

sys.path.insert(0, os.path.join(os.path.dirname(__file__), '..'))


# (degree, eighths), 8 bars of 4/4
FLICK = [(-2, 0.5), (0, 0.5)]
STROKE = [(1, 3), (5, 1), (6, 3), (5, 1)]
RETURN = [(2, 2), (4, 2), (3, 3)]
MOTIF = [
    (1, 3), (5, 1), (6, 3), (5, 1),
    (2, 2), (4, 2), (3, 3), (-2, 0.5), (0, 0.5),
    (1, 3), (5, 1), (6, 3), (7, 1),
    (8, 3), (7, 1), (5, 4),
    (8, 2), (5, 2), (4, 2), (3, 1), (2, 1),
    (3, 2), (1, 2), (2, 3), (-2, 0.5), (0, 0.5),
    (1, 3), (5, 1), (6, 2), (8, 1), (5, 1),
    (3, 2), (2, 2), (1, 4),
]
assert abs(sum(d for _, d in MOTIF) - 64) < 1e-9


def realize(mode, cells, t0, octave=0, scale=1.0, invert=False, axis=1):
    """[(t_beats, d_beats, midi)] from (degree, eighths) cells starting at beat t0.
    scale 2 = augmentation, 0.5 = diminution; invert mirrors degrees around `axis`."""
    out = []
    t = t0
    for deg, e in cells:
        d = e * 0.5 * scale
        if deg is not None:
            dd = 2 * axis - deg if invert else deg
            out.append((t, d, mode.deg(dd, octave)))
        t += d
    return out


def phrase_vel(notes, base=0.6, span=0.15, accent_beats=(0,), bpb=4):
    """Velocity contour: higher notes and phrase middles a little louder, downbeats a touch accented."""
    if not notes:
        return []
    lo = min(p for _, _, p in notes)
    hi = max(p for _, _, p in notes) or lo + 1
    T0, T1 = notes[0][0], notes[-1][0] + notes[-1][1]
    out = []
    for t, d, p in notes:
        x = (t - T0) / max(1e-9, T1 - T0)
        arch = 0.5 * (1 - abs(2 * x - 1))
        hv = (p - lo) / max(1, hi - lo)
        acc = 0.05 if (t % bpb) in accent_beats else 0.0
        out.append(min(1.0, max(0.1, base + span * (0.5 * hv + 0.6 * arch - 0.3) + acc)))
    return out


def line(part, notes, base=0.6, span=0.15, legato=True, gap=0.0, **kw):
    """Add a melodic line: legato joins notes that touch; `gap` shortens each note by that many beats."""
    vs = phrase_vel(notes, base, span)
    prev_end = None
    for (t, d, p), v in zip(notes, vs):
        lg = legato and prev_end is not None and abs(prev_end - t) < 1e-6
        part.add(t, max(0.05, d - gap), p, v, legato=lg, **kw)
        prev_end = t + d


def step332(t0, bpb=4):
    """The fencer's step: eighths 1, 4, 7 of a 4/4 bar (beat offsets 0, 1.5, 3)."""
    return [t0, t0 + 1.5, t0 + 3.0]


def parry(score, bar_no, beat=4.0, beats=1.0, margin_s=0.16, rel_s=0.2, ring_s=0.1, send_db=3.0):
    """Enforce a parry rest (brief 5.2): from (bar, beat) for `beats` beats nobody starts a note; the players lift off
    into it. Fourth fix round (production critic: the rests stopped like a gate, -23 dB in 0.1-0.2 s, the hall 22 dB
    under the playing): held notes end margin_s before the rest and let go over a natural release of rel_s; short
    notes ring ring_s into the rest before the player damps them; every note that ends in the beat before the rest
    sends send_db more to the room, so the hall answers the stop (its tail about 12-16 dB under the playing).
    Notes starting inside the rest are dropped."""
    t0 = (bar_no - 1) * score.beats_per_bar + (beat - 1)
    t1 = t0 + beats
    margin = margin_s / score.spb
    for part in score.parts:
        keep = []
        for n in part.notes:
            if t0 - 1e-6 <= n.t < t1 - 1e-6:
                continue
            if n.t < t0 and n.t + n.d > t0 - margin:
                n.d = max(0.2, t0 - margin - n.t)
                n.rel = rel_s if n.rel is None else min(n.rel, rel_s)
            if n.t < t0:
                room_s = (t0 - n.t - n.d) * score.spb
                if n.ring is None or n.ring > room_s + ring_s:
                    n.ring = max(0.04, room_s + ring_s)
                if n.t + n.d > t0 - 1.0 - 1e-6:
                    n.send_db = max(n.send_db, send_db)
            keep.append(n)
        part.notes = keep
    return score
