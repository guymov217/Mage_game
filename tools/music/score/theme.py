"""Main theme (brief section 4): D dorian, 75 BPM, 4/4, 53 bars = 169.6 s; loops from bar 38 (118.4 s).

Sections: intro (1-4) night court; A1 (5-12) the motif on the bowed folk fiddle over the 3+3+2 plucked ostinato;
A2 (13-20) the motif on low flute, a chalumeau clarinet counter-line in contrary motion, frame drum enters;
B (21-28) D aeolian, the stroke tossed between two muted horns like two duellists over driving low strings;
A3 (29-36) the academy: horns and cellos in octaves, plucked runs, violas fill the harmony, a breath at the end;
tail (37-53) the night court again: drone, stone chimes, fragments, in two 8-bar variants. Bar 37 carries A3's
ring-out; bars 38-53 are the 16-bar tail loop from its 2nd bar (build_ours.py), so the file loops from bar 38 without
cutting A3 short (loop 51.2 s).

Two Scores: main() = bars 1-36 (rendered linear), tail() = bars 37-52 (rendered as a folded loop).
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
# the stroke on the fifth, inverted (falling): A E D E in D aeolian (brief 3.4's inversion)
FALL5 = [(5, 3), (2, 1), (1, 3), (2, 1)]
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


def breathe(notes, ends, cut=0.4):
    """The player breathes: every note ending at one of the beat positions `ends` is shortened by `cut` beats (fourth
    fix round, composition critic: horns and clarinet ran 25 s legato without a gap, a MIDI tell)."""
    return [(t, d - cut if any(abs(t + d - e) < 1e-6 for e in ends) else d, p) for t, d, p in notes]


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
    # third fix round: no per-part low-passes in the theme (the critic measured 8 kHz 8 dB and 12.5 kHz 12 dB under
    # an orchestral reference); the instruments keep their own top
    vdbl = s.part('viola_double', 'viola_sus', 'motif', pan=0.05, level=-1.3, width=0.5, send=0.35)
    dulc = s.part('dulcimer', 'strumstick', 'pulse', pan=0.3, level=-3.1, width=0.5, send=0.25)
    pizzb = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.2, level=2.3, send=0.25)
    pizzc = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.3, level=2.4, send=0.25)
    flute = s.part('flute', 'flute_sus', 'motif', pan=0.2, level=4, width=0.4, send=0.3)
    clar = s.part('clarinet', 'clarinet_sus', 'motif', pan=-0.3, level=3.3, width=0.4, send=0.3)
    # fifth round: the Iowa bassoon (every semitone Bb1-D5, three dynamics) in place of VSCO's (13 notes, 2 layers)
    bsn = s.part('bassoon', 'ibassoon_sus', 'low', pan=-0.15, level=0.4, width=0.4, send=0.25)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.1, level=0.2, width=0.5, send=0.2)
    # the two duellists answer from either side of the stage (their own seats, not the horn section's)
    hm1 = s.part('horn_mute1', 'horn_mute', 'motif', pan=-0.5, level=-2.6, width=0.4, send=0.35, seat='own')
    hm2 = s.part('horn_mute2', 'horn_mute', 'motif', pan=0.5, level=-5.8, width=0.4, send=0.35, seat='own')
    cspic = s.part('cello_spic', 'cello_spic', 'pulse', pan=0.35, level=-1.3, send=0.2)
    bspic = s.part('bass_spic', 'bass_spic', 'low', pan=0.2, level=-2.6, send=0.2)
    bstac = s.part('bassoon_stac', 'bassoon_stac', 'pulse', pan=-0.2, level=1.5, send=0.2)
    timp = s.part('timpani', 'timpani', 'pulse', pan=-0.1, level=-0.4, width=0.6, send=0.3, tight=0.3)
    # fifth round: the horns play the climax AT PITCH (D4-D5, with the violins) on the University of Iowa horn
    # (ihorn_sus: every semitone Bb1-F5 recorded, so the VSCO horn's C4-D5 gap no longer forces the line down an
    # octave); a second horn keeps the heroic tenor unison with the cellos (D3-D4, Iowa too: max shift 1.08 st
    # there against 2.08 on the VSCO horn). Iowa is mono, close and anechoic: the room comes from space.py
    horns = s.part('horns', 'ihorn_sus', 'motif', pan=-0.35, level=-4.2, width=0.5, send=0.35)
    horns_lo = s.part('horns_low', 'ihorn_sus', 'motif', pan=-0.25, level=-9.0, width=0.5, send=0.35)
    # the violins carry the line at pitch (D4-D5) with the first horn
    # third fix round: played forte (velocity), the faders down by the same amount plus 1.5 dB (A3 measured 3.4 LU
    # over the whole theme: the loudest music in the game)
    violins = s.part('violins', 'vln_sus', 'motif', pan=-0.4, level=-4.9, width=0.7, send=0.3)
    cellos = s.part('cellos', 'cello_sus', 'motif', pan=0.35, level=-7.0, width=0.6, send=0.3)
    violas = s.part('violas', 'viola_sus', 'colour', pan=0.15, level=-10.4, width=0.7, send=0.35)
    # A3's weight: the contrabass arco on the chord roots under the cellos
    # fourth fix round: +2 dB (the climax's 125 Hz measured 8 dB light against a produced orchestral reference)
    barco = s.part('bass_arco', 'bass_sus', 'low', pan=0.15, level=-3.0, width=0.5, send=0.3)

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
    # fourth fix round: A1 enters a little softer (the intro-to-A1 step measured +9 LU)
    sung(fid, mot, base=0.55, span=0.3)
    sung(vdbl, mot, base=0.42, span=0.15)
    h = harm_at(5)
    ostinato(dulc, 5, h, v=0.39)
    for t, d, c in h:
        r = BASS[ROOT[c]]
        pizzb.add(t, 1.5, r, 0.55)
        if d >= 4:
            pizzc.add(t + 3.0, 1.0, m(r) + 19, 0.4)    # the fifth, an octave up, on eighth 7

    # ---- A2 (13-20): low flute takes the motif; clarinet counter-line; bassoon bass; frame drum enters
    mot = realize(DOR, MOTIF, bar(13))
    # the two-note flicks (A3 C4) go to the harp whole (third fix round: not split between the harp and the
    # flute's weak bottom C4)
    line(flute, breathe([n for n in mot if n[2] >= m('C4') and n[1] > 0.25], [bar(17)]), base=0.55, span=0.25)
    for t, d, p in mot:
        if p < m('C4') or d <= 0.25:
            fharp.add(t, d, p, 0.45)
    counter = [('A3', 2), ('G3', 1), ('F3', 1), ('E3', 2), ('G3', 2), ('F3', 2), ('E3', 1), ('D3', 1),
               ('F3', 2), ('A3', 2), ('G3', 2), ('A3', 1), ('B3', 1), ('A3', 2), ('E3', 2),
               ('B3', 2), ('G3', 2), ('G3', 2), ('A3', 2)]     # bar 20: G (not E) under the flute's F
    t = bar(13)
    cn = []
    for p, d in counter:
        cn.append((t, d, m(p)))
        t += d
    line(clar, breathe(cn, [bar(15), bar(17), bar(19)], 0.35), base=0.5, span=0.2)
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
            # a call on the fifth (A) is the stroke inverted, falling (A4 E4 D4 E4): the muted horn has no A3
            # within 2 semitones, and climbing to E5-F5 put it at the top of its range (third fix round)
            if start == 5:
                cells = FALL5
            notes = realize(AEO, cells, bar(b), octave=-1 if start >= 4 and start != 5 else 0)
            line(hp, notes, base=0.6 + 0.04 * i, span=0.15)
        else:       # the duel quickens: calls every half bar, in diminution
            if start == 5:
                cells = FALL5
            n1 = realize(AEO, cells, bar(b), octave=-1 if start >= 4 and start != 5 else 0, scale=0.5)
            ans = {'Dm': 5, 'Bb': 3, 'Gm': 8, 'Am': 5}[c]            # the answer, on the chord's fifth or third
            c2 = FALL5 if ans == 5 else [(ans + dd - 1, e) for dd, e in STROKE]
            n2 = realize(AEO, c2, bar(b, 3), octave=-1 if ans != 5 else 0, scale=0.5)
            # fourth fix round: bars 25-28 build (about +1 dB a bar), so the duel arrives at A3 instead of sagging
            line(hm1, n1, base=0.65 + 0.03 * (i - 4), span=0.12)
            line(hm2, n2, base=0.63 + 0.03 * (i - 4), span=0.12)
        r = {'Dm': 'D', 'Bb': 'Bb', 'Gm': 'G', 'Am': 'A'}[c]
        rc = m({'D': 'D3', 'Bb': 'Bb2', 'G': 'G2', 'A': 'A2'}[r])
        up = 0.025 * max(0, i - 4)          # the build of bars 25-28
        for k in range(8):
            acc = k in (0, 3, 6)
            cspic.add(bar(b) + 0.5 * k, 0.5, rc if k not in (2, 5) else rc + 7, (0.72 if acc else 0.45) + up)
            if acc:
                bspic.add(bar(b) + 0.5 * k, 0.5, rc - 12, (0.75 if k == 0 else 0.6) + up)
                bstac.add(bar(b) + 0.5 * k, 0.5, rc - 12 if rc - 12 >= m('Bb1') else rc, 0.55)
        drum.add(bar(b), 0.5, 'Hit:L', 0.72)
        drum.add(bar(b, 2.5), 0.5, 'Hit:S', 0.55)
        drum.add(bar(b, 4), 0.5, 'HitMuted:L', 0.6)
        drum.add(bar(b, 4.5), 0.5, 'Hand:S', 0.25)
        if i % 2 == 0:
            timp.add(bar(b), 1, 'D3', 0.6 + up, grid=True, ring=1.2)
        elif i >= 4:     # bars 26 and 28: the timpani on every bar of the build, on the chord's root
            timp.add(bar(b), 1, {'Bb': 'Bb2', 'Am': 'A2'}[c], 0.58 + up, grid=True, ring=1.0)
        if c == 'Am':
            timp.add(bar(b, 4), 1, 'A2', 0.5, grid=True, ring=1.0)

    # ---- A3 (29-36): the academy; horns and cellos in octaves, plucked runs, violas, harp, drums
    mot = realize(DOR, MOTIF, bar(29))
    mot[-1] = (mot[-1][0], 1.0, mot[-1][2])          # the last D: a breath before the night returns
    # third fix round: the climax is played forte (the violins on their loud layer, the cellos too), the level set by
    # the faders: the soft layers turned up sounded louder, not harder
    line(violins, mot, base=0.82, span=0.22)
    # the horns breathe at the motif's phrase points (before the flicks, at the end of bar 4); the cellos and violins
    # carry the line through, so it never drops out
    breaths = [bar(29) + 7.5, bar(33), bar(29) + 23.5]
    # the first horn leaves the two flicks (A3 C4, sixteenths) to the violins and the second horn and enters on the
    # D: Iowa recorded A3 only at ff, so a phrase holding it would be locked to the ff take, and the horn breathes
    line(horns, breathe([n for n in mot if not (n[1] <= 0.25 and n[2] < m('D4'))], breaths), base=0.66, span=0.3)
    line(horns_lo, breathe([(t, d, p - 12) for t, d, p in mot], breaths), base=0.66, span=0.3)
    # fifth round: velocity chooses the horn's recorded dynamic per breath (one layer per slurred phrase): the
    # first phrase mezzo-forte, the climb to the octave and its fall (bars 31-34) forte, the cadence (35-36)
    # mezzo-forte again. The Iowa layers lie 4.7 dB (mf) and 8.6 dB (pp) under ff, so the scale VSCO's horn
    # needed would put the opening phrase on the pp take
    for pt in (horns, horns_lo):
        for n in pt.notes:
            loud = bar(31) - 0.5 <= n.t < bar(35) - 0.5
            n.v = float(min(0.95, max(0.74, n.v + (0.14 if loud else 0.08))))
    line(cellos, [(t, d, p - 12) for t, d, p in mot], base=0.78, span=0.22)
    for pt in (violins, horns, horns_lo, cellos):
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
        cad = c == 'C' and t == bar(36)
        if cad:
            # bar 36: the motif's F is a 4-3 suspension; the violas' F resolves to E on beat 2 WITH the tune (fourth
            # fix round: it was held against its own resolution, F3 over the cellos' E3 for a beat)
            vo = VIOLA['Csus4']
            violas.add(t, 1.0, 'F3', 0.66)
            violas.add(t + 1.0, dd - 1.05, 'E3', 0.64, legato=True)
        for k, p in enumerate(vo):
            if cad and p == 'F3':
                continue
            violas.add(t + 0.03 * k, dd - 0.05, p, 0.66, legato=False, rel=1.0 if end_bar else None)
        if not end_bar or t < bar(36, 3):
            barco.add(t, max(0.5, dd - 0.15), BASS[ROOT[c]], 0.62, swell='lean' if dd >= 2 else '')
        else:
            barco.add(t, 1.0, BASS[ROOT[c]], 0.6, rel=1.1)
        r = m(BASS[ROOT[c]])
        for k, (o, dd2) in enumerate([(0, 1.5), (1.5, 1.5), (3.0, 1.0)]):
            if o < d and t + o < bar(36, 4):
                bsn.add(t + o, min(dd2, d - o) - 0.1, r if r >= m('Bb1') else r + 12, 0.6 - 0.05 * k)
        pizzb.add(t, 1.0, BASS[ROOT[c]], 0.65, ring=0.5 if end_bar else None)
        # harp: a rolled low chord on the chord's start
        hr = [r - 12 if r - 12 >= m('C2') else r, r + 7 - (12 if r - 12 >= m('C2') else 0)]
        top = [m(vo[0]), m(vo[2])] if not cad else [m('C3'), m('G3')]     # bar 36: no F in the harp's roll
        for k, p in enumerate(hr + top):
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
    # the bassoon's bass line breathes every two bars (fourth fix round: it ran 25 s with 80 ms gaps)
    for n in bsn.notes:
        b_end = (int(n.t // 4) + 1) * 4
        if (b_end // 4) % 2 == 0 and n.t + n.d > b_end - 0.2:
            n.d = max(0.3, n.d - 0.4)
    return s


TAIL_BARS = 16


def tail():
    """Bars 37-52 as a 16-bar loop (beats from bar 37 = 0): two 8-bar variants over the D pedal, so a long stay in
    the hub hears 51.2 s before anything repeats (third fix round: the 25.6 s loop came round about seven times in
    five minutes). Variant 1 (37-44) Dm | Dm | C | C | Dm | Dm | G | G; variant 2 (45-52) Dm | Dm | G | G | C | C |
    Am | Am, the fragments in another order and the stones on other pitches.
    Level (third fix round): the fiddle sits about 2 dB lower and enters each fragment with a swell; the harp answers
    in the bars between, so no bar of the loop is more than a few LU from the next (the critic measured an 8.3 LU
    swing and a +12 dB jump where the inverted stroke started on D5: it now starts on A4 and falls)."""
    s = Score('Ordan main theme tail (bars 37-52, loop)', BPM, 4, TAIL_BARS, seed=12)
    drone = s.part('drone', 'drone', 'low', pan=0.0, level=-12, width=0.8, send=0.25)
    cello = s.part('cello_pp', 'cello_sus', 'low', pan=0.3, level=-1.6, send=0.35)
    chime = s.part('chime', 'lithophone', 'colour', pan=-0.25, level=-0.4, send=0.55)
    fid = s.part('fiddle', 'violin_solo', 'motif', pan=-0.1, level=3.1, width=0.4, send=0.35)
    # fourth fix round: the stroke (D A B A), its inversion (A D C D) and the landing D go to a soft section viola,
    # recorded on D4 and A4 (B4 and C4 one semitone away); the CC0 solo violin is sampled only on G, A, C and E, so
    # every D4 was C4 shifted +1.8 and every B4 A4 +2.0 and the stroke alternated shifted and native notes. The
    # fiddle answers with the return (E G F, all within a semitone) and the flick: a dialogue in the night court
    # level: the section viola is fuller than the solo violin it replaces; at +1.4 dB the stroke bars measured 3 LU
    # over the rest of the loop (bar spread 6.5 LU), so it sits 3 dB lower
    tvla = s.part('violas_tail', 'viola_sus', 'motif', pan=0.12, level=-1.6, width=0.45, send=0.4, seat='own')
    harp = s.part('harp', 'harp', 'colour', pan=0.35, level=0.9, send=0.4)   # fourth round: 1 dB down (loop event gate)

    def b(n, beat=1.0):
        return (n - 37) * 4 + beat - 1

    def hold_last(part):
        # the inverted stroke's last D is held into the harp's bar and dies away in the hall: cut after an eighth,
        # it left the bar almost empty and the harp chord entered 5 dB over the second before (loop gate 4 dB)
        n = part.notes[-1]
        n.d, n.rel = 1.75, 1.2

    loop_beats = 4 * TAIL_BARS
    drone.add(0, loop_beats, 'D2', 0.55, grid=True)   # one note per loop; its fade-out folds onto its fade-in
    drone.add(0, loop_beats, 'A2', 0.45, grid=True)
    for n0, p in [(37, 'D3'), (39, 'C3'), (41, 'D3'), (43, 'B2'), (45, 'D3'), (47, 'B2'), (49, 'C3'), (51, 'A2')]:
        cello.add(b(n0), 7.5, p, 0.32, swell='swell')
    # the stones, 1-3 dB over the bed each (measured on the mix); variant 2 on other pitches
    for n0, beat, p, v in [(37, 1, 'D4', 0.2), (39, 3, 'A4', 0.4), (41, 1, 'E5', 0.36), (43, 3, 'B4', 0.3),
                           (45, 1, 'A4', 0.3), (47, 3, 'D5', 0.2), (49, 1, 'G4', 0.34), (51, 3, 'E4', 0.32)]:
        chime.add(b(n0, beat), 4, p, v)
    # variant 1: the landing D, the stroke, the return, the stroke inverted and falling (A4 D4 C4 D4), E and the
    # flick into variant 2
    tvla.add(b(37), 3, 'D4', 0.45, swell='dim')
    line(tvla, realize(DOR, STROKE, b(38)), base=0.44, span=0.14)
    line(fid, realize(DOR, RETURN, b(40)), base=0.45, span=0.15)
    line(tvla, realize(DOR, STROKE, b(42), invert=True, axis=3), base=0.44, span=0.14)
    hold_last(tvla)
    fid.add(b(44, 1), 2, 'E4', 0.4, swell='dim')
    fid.add(b(44, 4.5), 0.25, 'A3', 0.4)
    fid.add(b(44, 4.75), 0.25, 'C4', 0.42)
    # variant 2: the landing again (over F-A now), the return first, the stroke, the inverted stroke, the flick into the loop
    tvla.add(b(45), 3, 'D4', 0.42, swell='dim')
    ret = realize(DOR, RETURN, b(46))
    line(fid, ret, base=0.44, span=0.15)
    for n in fid.notes:       # the G4 entering at 29.6 s in the loop jumped 4.4 dB over the second before: 2 dB softer
        if abs(n.t - ret[1][0]) < 1e-6:
            n.v -= 0.06
    line(tvla, realize(DOR, STROKE, b(48)), base=0.43, span=0.14)
    line(tvla, realize(DOR, STROKE, b(50), invert=True, axis=3), base=0.43, span=0.14)
    hold_last(tvla)
    fid.add(b(52, 1), 2, 'E4', 0.38, swell='dim')
    fid.add(b(52, 4.5), 0.25, 'A3', 0.4)
    fid.add(b(52, 4.75), 0.25, 'C4', 0.42)
    for n0, ch in [(37, ('D2', 'A2', 'E3', 'B3')), (39, ('C2', 'G2', 'D3', 'E3')), (41, ('D2', 'A2', 'F3', 'E4')),
                   (43, ('G2', 'D3', 'A3', 'B3')), (45, ('D2', 'A2', 'F3', 'A3')), (47, ('G2', 'D3', 'B3', 'E4')),
                   (49, ('C2', 'G2', 'E3', 'G3')), (51, ('A2', 'E3', 'C4', 'D4'))]:
        for k, p in enumerate(ch):
            harp.add(b(n0, 2) + 0.12 * k, 3, p, 0.34 if n0 in (43, 51) else 0.38)
        # (bars 43 and 51 follow the inverted stroke's held D: their chord is rolled a little softer)
        # the harp's answer in the second bar of each pair (the bars where the fiddle rests or holds)
        # bar 40 (fourth fix round): Csus4 G2 C3 F3 under the fiddle's held F4 (the E3 made a minor ninth with it)
        ans = ('G2', 'C3', 'F3') if n0 == 39 else ch[1:]
        for k, p in enumerate(ans):   # a little fuller where the inverted stroke thins out (bars 44, 52)
            harp.add(b(n0 + 1, 3) + 0.14 * k, 2, p, 0.36 if n0 in (43, 51) else 0.3)
    return s
