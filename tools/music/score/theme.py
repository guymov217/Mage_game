"""Main theme (brief section 4): D dorian, 75 BPM, 4/4, 45 bars = 144.0 s; loops from bar 38 (118.4 s).

Sections: intro (1-4) night court; A1 (5-12) the motif on the bowed folk fiddle over the 3+3+2 plucked ostinato;
A2 (13-20) the motif on low flute, a chalumeau clarinet counter-line in contrary motion, frame drum enters;
B (21-28) D aeolian, the stroke tossed between two muted horns like two duellists over driving low strings;
A3 (29-36) the academy: horns and cellos in octaves, plucked runs, violas fill the harmony, a breath at the end;
tail (37-45) the night court again: drone, stone chimes, fragments. Bar 37 carries A3's ring-out; bars 38-45 are the
tail loop from its 2nd bar (build_ours.py), so the file loops from bar 38 without cutting A3 short.

Two Scores: main() = bars 1-36 (rendered linear), tail() = bars 37-44 (rendered as a folded loop).
"""
from omusic.notes import Mode, m
from omusic.score import Score

from .common import MOTIF, STROKE, RETURN, realize, line, phrase_vel

BPM = 75
DOR = Mode('D4', 'dorian')
AEO = Mode('D4', 'aeolian')

# harmony under the motif (3.3): per bar, (beat offset, chord)
MOTIF_HARM = [[(0, 'Dm6')], [(0, 'C'), (2, 'Csus4')], [(0, 'Dm')], [(0, 'F')],
              [(0, 'G')], [(0, 'Dm'), (2, 'Am')], [(0, 'G')], [(0, 'C'), (2, 'Dm')]]
ROOT = {'Dm6': 'D', 'Dm': 'D', 'Csus4': 'C', 'C': 'C', 'F': 'F', 'G': 'G', 'Am': 'A', 'Bb': 'Bb', 'Gm': 'G'}
# the plucked ostinato's two moving notes per chord (over the D3-A3 pedal): eighths 3 and 6 of the 3+3+2
OST_TOP = {'Dm6': ('D4', 'E4'), 'Dm': ('D4', 'E4'), 'Csus4': ('C4', 'F4'), 'C': ('C4', 'E4'), 'F': ('C4', 'F4'),
           'G': ('B3', 'D4'), 'Am': ('C4', 'E4')}
# viola voicings (A3)
VIOLA = {'Dm6': ('F3', 'A3', 'B3'), 'Dm': ('F3', 'A3', 'D4'), 'Csus4': ('F3', 'G3', 'C4'), 'C': ('E3', 'G3', 'C4'),
         'F': ('F3', 'A3', 'C4'), 'G': ('G3', 'B3', 'D4'), 'Am': ('E3', 'A3', 'C4')}
# bass roots (octave 2), and the fifth above
BASS = {'D': 'D2', 'C': 'C2', 'F': 'F2', 'G': 'G2', 'A': 'A2', 'Bb': 'Bb1'}


def bar(n, beat=1.0):
    return (n - 1) * 4 + (beat - 1)


def harm_at(start_bar, harm=MOTIF_HARM):
    """[(t_beats, d_beats, chord)] for 8 bars of harmony starting at start_bar."""
    out = []
    for i, ev in enumerate(harm):
        for j, (b, c) in enumerate(ev):
            end = ev[j + 1][0] if j + 1 < len(ev) else 4
            out.append((bar(start_bar + i) + b, end - b, c))
    return out


def ostinato(part, start_bar, harm, v=0.5, acc=0.15, ring=0.55, pedal=('D3', 'A3'), runs=False, until=None):
    """3+3+2 plucked ostinato over a pedal: D3 A3 X | D3 A3 Y | D3 A3 (eighths)."""
    for t, d, c in harm:
        x, y = OST_TOP[c]
        for k in range(int(round(d * 2))):
            tt = t + 0.5 * k
            if until is not None and tt >= until:
                break
            pos = int(round((tt % 4) * 2))
            if runs:   # A3: running eighths through the chord, up and back
                seq = [pedal[0], pedal[1], x, y, x, pedal[1], y, x]
                p = seq[pos]
            else:
                p = [pedal[0], pedal[1], x, pedal[0], pedal[1], y, pedal[0], pedal[1]][pos]
            vv = v + (acc if pos in (0, 3, 6) else 0)
            part.add(tt, 0.5, p, vv, ring=ring)


def sung(part, notes, phrase_beats=8, base=0.55, span=0.25, lean_beats=1.0):
    """A solo line played, not typed: one velocity arch per 2-bar phrase (the player breathes per phrase, not per
    8 bars), and every held note leans in and eases off ('lean' swell), legato inside a phrase."""
    groups = {}
    for n in notes:
        groups.setdefault(int(n[0] // phrase_beats), []).append(n)
    for g in sorted(groups):
        ns = groups[g]
        vs = phrase_vel(ns, base, span)
        prev_end = None
        for (t, d, p), v in zip(ns, vs):
            lg = prev_end is not None and abs(prev_end - t) < 1e-6
            part.add(t, d, p, v, legato=lg, swell='lean' if d >= lean_beats else '')
            prev_end = t + d


def main():
    s = Score('Ordan main theme (bars 1-36)', BPM, 4, 36, seed=11)
    s.rubato = [(5, 13), (13, 21), (21, 29), (29, 37)]   # each 8-bar phrase breathes into its cadence

    # ---- players (seating: fiddle centre-left, flute centre-right, horns left, cellos right-centre...)
    drone = s.part('drone', 'drone', 'low', pan=0.0, level=-13.2, width=0.8, send=0.25)
    dbass = s.part('bass_tasto', 'bass_sus', 'low', pan=0.15, level=5.9, send=0.3)
    chime = s.part('chime', 'lithophone', 'colour', pan=-0.25, level=0.7, send=0.55)
    fharp = s.part('harp', 'harp', 'colour', pan=0.35, level=-0.9, send=0.35)
    fid = s.part('fiddle', 'violin_solo', 'motif', pan=-0.1, level=2.7, width=0.4, send=0.3)
    # a section viola doubles the fiddle in A1 well underneath: it carries the line between the solo samples
    vdbl = s.part('viola_double', 'viola_sus', 'motif', pan=0.05, level=-1.3, width=0.5, send=0.35, lp=2500)
    dulc = s.part('dulcimer', 'strumstick', 'pulse', pan=0.3, level=-3.1, width=0.5, send=0.25, lp=5000)
    pizzb = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.2, level=2.3, send=0.25)
    pizzc = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.3, level=2.4, send=0.25)
    flute = s.part('flute', 'flute_sus', 'motif', pan=0.2, level=4, width=0.4, send=0.3)
    clar = s.part('clarinet', 'clarinet_sus', 'motif', pan=-0.3, level=3.3, width=0.4, send=0.3)
    bsn = s.part('bassoon', 'bassoon_sus', 'low', pan=-0.15, level=0.4, width=0.4, send=0.25)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.1, level=0.2, width=0.5, send=0.2, lp=6000)
    # the two duellists answer from either side of the stage (their own seats, not the horn section's)
    hm1 = s.part('horn_mute1', 'horn_mute', 'motif', pan=-0.5, level=-2.6, width=0.4, send=0.35, seat='own')
    hm2 = s.part('horn_mute2', 'horn_mute', 'motif', pan=0.5, level=-5.8, width=0.4, send=0.35, seat='own')
    cspic = s.part('cello_spic', 'cello_spic', 'pulse', pan=0.35, level=-1.3, send=0.2)
    bspic = s.part('bass_spic', 'bass_spic', 'low', pan=0.2, level=-2.6, send=0.2)
    bstac = s.part('bassoon_stac', 'bassoon_stac', 'pulse', pan=-0.2, level=1.5, send=0.2)
    timp = s.part('timpani', 'timpani', 'pulse', pan=-0.1, level=-0.4, width=0.6, send=0.3, lp=4000, tight=0.3)
    horns = s.part('horns', 'horn_sus', 'motif', pan=-0.35, level=-2.7, width=0.5, send=0.35)
    # the violins carry the line at pitch (D4-D5): the CC0 horn has no recording between C4 and D5, so the horns
    # play the heroic tenor octave (D3-D4) with the cellos instead of being pitch-shifted 3-7 semitones
    violins = s.part('violins', 'vln_sus', 'motif', pan=-0.4, level=2.1, width=0.7, send=0.3)
    cellos = s.part('cellos', 'cello_sus', 'motif', pan=0.35, level=-0.9, width=0.6, send=0.3)
    violas = s.part('violas', 'viola_sus', 'colour', pan=0.15, level=-1.2, width=0.7, send=0.35)

    # ---- intro: night court (bars 1-4)
    drone.add(bar(1), 4 * 12 - 1.5 * BPM / 60, 'D2', 0.55, grid=True)   # D2 + A2 until A2 starts (fades over 1.5 s)
    drone.add(bar(1, 3), 4 * 12 - 2 - 1.5 * BPM / 60, 'A2', 0.45, grid=True)
    dbass.add(bar(1), 15.5, 'D2', 0.3, swell='swell')
    chime.add(bar(1), 4, 'D4', 0.55)
    chime.add(bar(2, 3), 4, 'A4', 0.45)
    chime.add(bar(3, 3), 4, 'E5', 0.3)
    chime.add(bar(4, 4.5), 0.25, 'A3', 0.35)        # the flick, once, into the fiddle's first note
    chime.add(bar(4, 4.75), 0.25, 'C4', 0.4)
    fharp.add(bar(3), 4, 'D3', 0.35)
    fharp.add(bar(3, 1.08), 4, 'A3', 0.3)

    # ---- A1 (5-12): the motif on the fiddle; plucked 3+3+2 ostinato; pizz basses
    mot = realize(DOR, MOTIF, bar(5))
    sung(fid, mot, base=0.58, span=0.3)
    sung(vdbl, mot, base=0.42, span=0.15)
    h = harm_at(5)
    ostinato(dulc, 5, h, v=0.42)
    for t, d, c in h:
        r = BASS[ROOT[c]]
        pizzb.add(t, 1.5, r, 0.55)
        if d >= 4:
            pizzc.add(t + 3.0, 1.0, m(r) + 19, 0.4)    # the fifth, an octave up, on eighth 7

    # ---- A2 (13-20): low flute takes the motif; clarinet counter-line; bassoon bass; frame drum enters
    mot = realize(DOR, MOTIF, bar(13))
    line(flute, [n for n in mot if n[2] >= m('C4')], base=0.55, span=0.25)
    for t, d, p in mot:                              # the flicks below the flute go to the harp
        if p < m('C4'):
            fharp.add(t, d, p, 0.45)
    counter = [('A3', 2), ('G3', 1), ('F3', 1), ('E3', 2), ('G3', 2), ('F3', 2), ('E3', 1), ('D3', 1),
               ('F3', 2), ('A3', 2), ('G3', 2), ('A3', 1), ('B3', 1), ('A3', 2), ('E3', 2),
               ('B3', 2), ('G3', 2), ('E3', 1), ('G3', 1), ('A3', 2)]
    t = bar(13)
    cn = []
    for p, d in counter:
        cn.append((t, d, m(p)))
        t += d
    line(clar, cn, base=0.5, span=0.2)
    h = harm_at(13)
    ostinato(dulc, 13, h, v=0.36, acc=0.12)
    for t, d, c in h:
        r = m(BASS[ROOT[c]])
        if r < m('Bb1'):
            r += 12
        for k, (o, dd) in enumerate([(0, 1.5), (1.5, 1.5), (3.0, 1.0)]):
            if o < d:
                bsn.add(t + o, min(dd, d - o) - 0.1, r if k != 1 else r + 7 if r + 7 <= m('A2') else r, 0.5 - 0.06 * k)
        pizzb.add(t, 1.0, BASS[ROOT[c]], 0.45)
    for b in range(13, 21):
        drum.add(bar(b), 0.5, 'Hit:L', 0.62)
        drum.add(bar(b, 2.5), 0.5, 'HitMuted:L', 0.45)
        drum.add(bar(b, 4), 0.5, 'HitMuted:S', 0.5)
        drum.add(bar(b, 4.5), 0.5, 'Hand:S', 0.2)

    # ---- B (21-28): D aeolian; the stroke between two muted horns; driving low strings 3+3+2
    bh = ['Dm', 'Bb', 'Gm', 'Am', 'Dm', 'Bb', 'Gm', 'Am']
    calls = {'Dm': 1, 'Bb': 6, 'Gm': 4, 'Am': 5}    # the stroke built on this degree of D aeolian
    for i, c in enumerate(bh):
        b = 21 + i
        start = calls[c]
        cells = [(start + dd - 1, e) for dd, e in STROKE]
        if i < 4:   # one call per bar, alternating sides
            hp = hm1 if i % 2 == 0 else hm2
            # a call on the fifth (A) goes up (A4 E5 F5 E5): the muted horn has no A3 within 2 semitones
            notes = realize(AEO, cells, bar(b), octave=-1 if start >= 4 and start != 5 else 0)
            line(hp, notes, base=0.6 + 0.04 * i, span=0.15)
        else:       # the duel quickens: calls every half bar, in diminution
            n1 = realize(AEO, cells, bar(b), octave=-1 if start >= 4 and start != 5 else 0, scale=0.5)
            ans = {'Dm': 5, 'Bb': 3, 'Gm': 8, 'Am': 5}[c]            # the answer, on the chord's fifth or third
            c2 = [(ans + dd - 1, e) for dd, e in STROKE]
            n2 = realize(AEO, c2, bar(b, 3), octave=-1 if ans != 5 else 0, scale=0.5)
            line(hm1, n1, base=0.68, span=0.12)
            line(hm2, n2, base=0.66, span=0.12)
        r = {'Dm': 'D', 'Bb': 'Bb', 'Gm': 'G', 'Am': 'A'}[c]
        rc = m({'D': 'D3', 'Bb': 'Bb2', 'G': 'G2', 'A': 'A2'}[r])
        for k in range(8):
            acc = k in (0, 3, 6)
            cspic.add(bar(b) + 0.5 * k, 0.5, rc if k not in (2, 5) else rc + 7, 0.72 if acc else 0.45)
            if acc:
                bspic.add(bar(b) + 0.5 * k, 0.5, rc - 12, 0.75 if k == 0 else 0.6)
                bstac.add(bar(b) + 0.5 * k, 0.5, rc - 12 if rc - 12 >= m('Bb1') else rc, 0.55)
        drum.add(bar(b), 0.5, 'Hit:L', 0.72)
        drum.add(bar(b, 2.5), 0.5, 'Hit:S', 0.55)
        drum.add(bar(b, 4), 0.5, 'HitMuted:L', 0.6)
        drum.add(bar(b, 4.5), 0.5, 'Hand:S', 0.25)
        if i % 2 == 0:
            timp.add(bar(b), 1, 'D3', 0.6, grid=True, ring=1.2)
        if c == 'Am':
            timp.add(bar(b, 4), 1, 'A2', 0.5, grid=True, ring=1.0)

    # ---- A3 (29-36): the academy; horns and cellos in octaves, plucked runs, violas, harp, drums
    mot = realize(DOR, MOTIF, bar(29))
    mot[-1] = (mot[-1][0], 1.0, mot[-1][2])          # the last D: a breath before the night returns
    line(violins, mot, base=0.66, span=0.3)
    line(horns, [(t, d, p - 12) for t, d, p in mot], base=0.66, span=0.3)
    line(cellos, [(t, d, p - 12) for t, d, p in mot], base=0.66, span=0.3)
    for pt in (violins, horns, cellos):
        pt.notes[-1].rel = 1.1      # the last D decays into the breath (a hall, not a gate)
    h = harm_at(29)
    ostinato(dulc, 29, h, v=0.45, acc=0.12, runs=True, until=bar(36, 4))
    for t, d, c in h:
        end_bar = t >= bar(36, 3)
        if end_bar:
            dd = 1.0
        else:
            dd = d
        vo = VIOLA[c]
        for k, p in enumerate(vo):
            violas.add(t + 0.03 * k, dd - 0.05, p, 0.45, legato=False, rel=1.0 if end_bar else None)
        r = m(BASS[ROOT[c]])
        for k, (o, dd2) in enumerate([(0, 1.5), (1.5, 1.5), (3.0, 1.0)]):
            if o < d and t + o < bar(36, 4):
                bsn.add(t + o, min(dd2, d - o) - 0.1, r if r >= m('Bb1') else r + 12, 0.6 - 0.05 * k)
        pizzb.add(t, 1.0, BASS[ROOT[c]], 0.65, ring=0.5 if end_bar else None)
        # harp: a rolled low chord on the chord's start
        hr = [r - 12 if r - 12 >= m('C2') else r, r + 7 - (12 if r - 12 >= m('C2') else 0)]
        for k, p in enumerate(hr + [m(vo[0]), m(vo[2])]):
            fharp.add(t + 0.06 * k, 1 if end_bar else 2, p, 0.5, ring=0.6 if end_bar else None)
    for b in range(29, 37):
        last = b == 36
        drum.add(bar(b), 0.5, 'Hit:L', 0.75)
        if not last:
            drum.add(bar(b, 2.5), 0.5, 'Hit:S', 0.58)
            drum.add(bar(b, 4), 0.5, 'HitMuted:L', 0.62)
            drum.add(bar(b, 4.5), 0.5, 'Hand:S', 0.28)
        else:
            drum.add(bar(b, 3), 0.5, 'Hit:L', 0.6)
        if b in (29, 31, 33, 35):
            timp.add(bar(b), 1, 'D3' if b != 33 else 'A2', 0.62, grid=True, ring=1.2)
    timp.add(bar(36, 3), 1, 'D3', 0.55, grid=True, ring=1.4)
    return s


def tail():
    """Bars 37-44 as an 8-bar loop (beats from bar 37 = 0). Dm | Dm | C | C | Dm | Dm | G | G over the D pedal."""
    s = Score('Ordan main theme tail (bars 37-44, loop)', BPM, 4, 8, seed=12)
    drone = s.part('drone', 'drone', 'low', pan=0.0, level=-13, width=0.8, send=0.25)
    cello = s.part('cello_pp', 'cello_sus', 'low', pan=0.3, level=-2.6, send=0.35)
    chime = s.part('chime', 'lithophone', 'colour', pan=-0.25, level=-0.4, send=0.55)
    fid = s.part('fiddle', 'violin_solo', 'motif', pan=-0.1, level=5.1, width=0.4, send=0.35)
    harp = s.part('harp', 'harp', 'colour', pan=0.35, level=0.9, send=0.4)

    def b(n, beat=1.0):
        return (n - 37) * 4 + beat - 1

    loop_beats = 32
    drone.add(0, loop_beats, 'D2', 0.55, grid=True)   # one note per loop; its fade-out folds onto its fade-in
    drone.add(0, loop_beats, 'A2', 0.45, grid=True)
    for n0, p in [(37, 'D3'), (39, 'C3'), (41, 'D3'), (43, 'B2')]:
        cello.add(b(n0), 7.5, p, 0.3, swell='swell')
    # the stones sit 1-3 dB over the bed each (measured chime-alone against the rest, 400 ms windows): the loop
    # head's D4 jumped about 7 dB (critic), then 5.4 dB, and the B4 6.8 dB where the harp has already decayed
    chime.add(b(37), 4, 'D4', 0.22)
    chime.add(b(39, 3), 4, 'A4', 0.55)
    chime.add(b(41), 4, 'E5', 0.55)
    chime.add(b(43, 3), 4, 'B4', 0.16)
    # fragments on the fiddle: the landing D, the stroke, the return, the inverted stroke, the flick into bar 37
    fid.add(b(37), 3, 'D4', 0.45, swell='dim')
    line(fid, realize(DOR, STROKE, b(38)), base=0.5, span=0.2)
    line(fid, realize(DOR, RETURN, b(40)), base=0.45, span=0.15)
    line(fid, realize(DOR, STROKE, b(42), invert=True, axis=8, octave=-1), base=0.48, span=0.2)
    fid.add(b(44, 1), 2, 'E4', 0.4, swell='dim')
    fid.add(b(44, 4.5), 0.25, 'A3', 0.42)
    fid.add(b(44, 4.75), 0.25, 'C4', 0.45)
    for n0, ch in [(37, ('D2', 'A2', 'E3', 'B3')), (39, ('C2', 'G2', 'D3', 'E3')), (41, ('D2', 'A2', 'F3', 'E4')),
                   (43, ('G2', 'D3', 'A3', 'B3'))]:
        for k, p in enumerate(ch):
            harp.add(b(n0, 2) + 0.12 * k, 3, p, 0.38)
    return s
