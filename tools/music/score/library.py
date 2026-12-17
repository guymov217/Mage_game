"""Great Library - "the copyist's canon" (brief 6.2). G dorian -> G aeolian at the final test (E to Eb).
96 BPM, 4/4, bar 2.5 s = 120000 samples; 24 bars to 60 s; loops of 8 bars = 20 s; B at bar 9 at the latest.

A fugato on the motif: scholars copying each other. Subject (bassoon) degrees 1-5-6-5 | 4-2-3 + the flick;
the tonal answer at the fifth (bass recorder); the ladder that climbs one step per bar; a brushed frame drum like
turning pages; the final test burns: stretto entries every bar over tremolo strings and a low brass pedal.
"""
from omusic.notes import Mode, m
from omusic.score import Score

from .common import line, parry

BPM = 96
BAR_S = 4 * 60 / BPM
DOR = Mode('G3', 'dorian')
AEO = Mode('G3', 'aeolian')
LAYERS = dict(a=8, b=8, final=8)
ROUND = dict(b_bar=9, prefinal_bar=24, final_bar=25, end_bar=37)
MODE_NAMES = dict(a='G dorian', b='G dorian', prefinal='G dorian', final='G aeolian', win='G dorian', lose='G aeolian')
RT60 = 0.55

# subject and answer in eighths (brief 6.2): (degree in the mode, eighths); degree 1 = G3
SUBJECT = [(1, 3), (5, 1), (6, 3), (5, 1), (4, 2), (2, 2), (3, 3), (-2, 0.5), (0, 0.5)]   # ... D3 F3 flick
ANSWER = [(5, 3), (9, 1), (10, 3), (9, 1), (8, 2), (6, 2), (7, 3), (2, 0.5), (4, 0.5)]    # D A Bb A | G E F | A C


def bar(n, beat=1.0):
    return (n - 1) * 4 + (beat - 1)


def cells(mode, seq, t0, octave=0, flick=True, last=None):
    out = []
    t = t0
    for i, (d, e) in enumerate(seq):
        dur = e * 0.5
        if not flick and i >= len(seq) - 2:
            break
        out.append((t, dur, mode.deg(d, octave)))
        t += dur
    if last is not None and out:
        out[-1] = (out[-1][0], last, out[-1][2])
    return out


def notes_from(seq, t0):
    out = []
    t = t0
    for p, d in seq:
        if p is not None:
            out.append((t, d, m(p)))
        t += d
    return out


def layer_a():
    s = Score('Library A: subject and answer', BPM, 4, 8, seed=201)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=0, width=0.4, send=0.25)
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.25, level=-9, width=0.4, send=0.3)
    pno = s.part('piano', 'piano_low', 'low', pan=0.0, level=-7, width=0.5, send=0.25, lp=2500)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=-6, send=0.2)
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=8, width=0.4, send=0.2, lp=3200)
    # subject (bars 1-2), answer (3-4, F held one beat: beat 4 of bar 4 rests)
    sub = cells(DOR, SUBJECT, bar(1))
    line(bsn, sub, base=0.55, span=0.2, gap=0.04)
    ans = cells(DOR, ANSWER, bar(3), flick=False, last=1.0)
    line(rec, ans, base=0.5, span=0.2, gap=0.04)
    # countersubject on the bassoon against the answer
    cs = notes_from([('Bb3', 1), ('A3', 0.5), ('G3', 0.5), ('A3', 1), ('F3', 1),
                     ('E3', 1), ('G3', 1), ('A3', 1)], bar(3))
    line(bsn, cs, base=0.48, span=0.15, gap=0.04)
    # episode (bars 5-8): the stroke's head in sequence, falling by step; the bassoon in contrary quarters
    ep_rec = notes_from([('D4', 1.5), ('A4', 0.5), ('Bb4', 1), ('A4', 0.5), ('G4', 0.5),
                         ('C4', 1.5), ('G4', 0.5), ('A4', 1), ('G4', 0.5), ('F4', 0.5),
                         ('Bb3', 1.5), ('F4', 0.5), ('G4', 1), ('F4', 0.5), ('E4', 0.5),
                         ('D4', 1), ('A3', 1), ('D4', 1)], bar(5))
    line(rec, ep_rec, base=0.5, span=0.2, gap=0.04)
    ep_bsn = notes_from([('Bb2', 1), ('D3', 1), ('G3', 1), ('F3', 1), ('E3', 1), ('C3', 1), ('F3', 1), ('E3', 1),
                         ('D3', 1), ('Bb2', 1), ('E3', 1), ('D3', 1), ('C3', 1), ('D3', 1), ('G2', 1)], bar(5))
    line(bsn, ep_bsn, base=0.48, span=0.15, gap=0.1)
    for b in range(1, 9):
        rest = b in (4, 8)    # parry rests: beat 4 of bars 4 and 8 is silent
        pno.add(bar(b), 0.9, 'G2', 0.5, ring=0.25, grid=True)
        pno.add(bar(b, 3), 0.9, 'D2', 0.42, ring=0.12 if rest else 0.25)
        bp.add(bar(b), 1, 'G2', 0.5, ring=0.9)
        bp.add(bar(b, 3), 1, 'D2', 0.42, ring=0.25 if rest else 0.9)
        drum.add(bar(b, 2), 0.5, 'Hand:S', 0.3)
        if b not in (4, 8):
            drum.add(bar(b, 4), 0.5, 'Hand:L', 0.25)
    parry(s, 4, 4)
    return parry(s, 8, 4)


B_HARM = ['Gm', 'F', 'Gm', 'C', 'Dm', 'Gm', 'C', 'Gm']
LADDER = ['G2', 'A2', 'Bb2', 'C3', 'D3', 'E3', 'F3', 'G3']
MAR = {'Gm': ('G2', 'D3', 'Bb2'), 'F': ('F2', 'C3', 'A2'), 'C': ('G2', 'C3', 'E3'), 'Dm': ('A2', 'D3', 'F2')}


def layer_b():
    s = Score('Library B: three scribes', BPM, 4, 8, seed=202)
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=6, width=0.6, send=0.25, lp=6000)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=0, width=0.4, send=0.25)
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.15, level=-9, width=0.4, send=0.3)
    bp = s.part('ladder_bass', 'bass_pizz', 'low', pan=0.1, level=-3, send=0.2)
    cp = s.part('ladder_cello', 'cello_pizz', 'low', pan=0.4, level=-6, send=0.2)
    mar = s.part('marimba', 'marimba', 'pulse', pan=-0.4, level=6, width=0.5, send=0.2, lp=2200)
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=9, width=0.4, send=0.2, lp=3500)
    # voice 3 (cellos): the subject at bar 1, then countersubject material
    line(cel, cells(DOR, SUBJECT, bar(1)), base=0.6, span=0.2, gap=0.04)
    line(cel, notes_from([('Bb3', 1), ('A3', 0.5), ('G3', 0.5), ('F3', 1), ('D3', 1),
                          ('E3', 1), ('G3', 1), ('C4', 1.5)], bar(3)), base=0.52, span=0.15, gap=0.04)
    line(cel, notes_from([('F3', 1), ('E3', 1), ('D3', 1), ('A3', 1), ('Bb3', 1.5), ('A3', 0.5), ('G3', 1), ('D3', 1),
                          ('E3', 1), ('F3', 1), ('G3', 2), ('D3', 2), ('G3', 1)], bar(5)), base=0.55, span=0.15, gap=0.04)
    # bass recorder: countersubject above the cellos' subject (bars 1-2), then the answer at bar 5
    line(rec, notes_from([('Bb4', 1), ('A4', 0.5), ('G4', 0.5), ('A4', 1), ('F4', 1),
                          ('E4', 1), ('G4', 1), ('F4', 1.5)], bar(1)), base=0.5, span=0.15, gap=0.04)
    line(rec, cells(DOR, ANSWER, bar(5), flick=False, last=2.0, octave=0), base=0.52, span=0.2, gap=0.04)
    # bassoon: the answer an octave down at bar 3, then free counterpoint and the subject again at bar 7
    line(bsn, cells(DOR, ANSWER, bar(3), octave=-1, flick=False, last=1.5), base=0.55, span=0.2, gap=0.04)
    line(bsn, notes_from([('Bb2', 1), ('A2', 1), ('G2', 1), ('F2', 1), ('E2', 1), ('G2', 1), ('Bb2', 1), ('D3', 1)],
                         bar(5)), base=0.5, span=0.15, gap=0.08)
    line(bsn, cells(DOR, SUBJECT, bar(7), flick=False, last=1.0), base=0.56, span=0.2, gap=0.04)
    for b in range(1, 9):
        lad = LADDER[b - 1]
        bp.add(bar(b), 1, lad, 0.62, grid=True, ring=1.2)
        bp.add(bar(b, 3), 1, lad, 0.48, ring=0.3 if b == 8 else 1.2)
        cp.add(bar(b), 1, m(lad) + 12, 0.48)
        trio = MAR[B_HARM[b - 1]]
        for k, o in enumerate((0, 0.75, 1.5, 2.25, 3.0, 3.75)):
            if b == 8 and o >= 3.0:
                break                                   # the parry rest: beat 4 of bar 8
            mar.add(bar(b, 1 + o), 0.5, trio[k % 3], 0.48 if k == 0 else 0.34, ring=0.5)
        drum.add(bar(b, 2), 0.5, 'Hand:S', 0.35)
        drum.add(bar(b, 3.5), 0.5, 'HitMuted:S', 0.25)
        if b != 8:
            drum.add(bar(b, 4), 0.5, 'Hand:L', 0.32)
    return parry(s, 8, 4)


def layer_prefinal():
    s = Score('Library pre-final bar', BPM, 4, 1, seed=203)
    bp = s.part('ladder_bass', 'bass_pizz', 'low', pan=0.1, level=-3, send=0.2)
    cp = s.part('ladder_cello', 'cello_pizz', 'low', pan=0.4, level=-8, send=0.2)
    bp.add(0, 1, 'G2', 0.6, grid=True, ring=1.6)
    cp.add(0, 1, 'G3', 0.48, ring=1.6)
    return s


F_HARM = ['Gm', 'Eb', 'Cm', 'Dm', 'Gm', 'Eb', 'F', 'Gm']


def layer_final():
    s = Score('Library final test: the library burns', BPM, 4, 8, seed=204)
    voices = [s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=-1.5, width=0.4, send=0.25, lp=7000),
              s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=-0.5, width=0.6, send=0.25, lp=6000),
              s.part('bass_recorder', 'brec_sus', 'motif', pan=0.15, level=-10, width=0.4, send=0.3, lp=7000),
              s.part('trombone', 'tbn_sus', 'motif', pan=-0.1, level=-2, width=0.5, send=0.3, lp=7000)]
    octs = [0, -1, 1, 0]
    trem_c = s.part('cello_trem', 'cello_trem', 'pulse', pan=0.35, level=17, send=0.25, lp=4000)
    trem_b = s.part('bass_trem', 'bass_trem', 'low', pan=0.15, level=-5, send=0.25, lp=3000)
    tuba = s.part('tuba', 'tuba_sus', 'low', pan=0.0, level=8, send=0.3)
    tped = s.part('trombone_pedal', 'tbn_sus', 'low', pan=0.1, level=4, send=0.3)
    timp = s.part('timpani', 'timpani', 'low', pan=-0.1, level=-7, width=0.6, send=0.25, lp=3500, tight=0.3)
    for i in range(8):
        b = i + 1
        v = voices[i % 4]
        if F_HARM[i] == 'Dm':    # over D minor the entry starts on D (the answer's shape), never on G
            seq = [(5, 3), (9, 1), (10, 3), (9, 1), (8, 2), (6, 2), (7, 3), (2, 0.5), (4, 0.5)]
            o = octs[i % 4] - 1
        else:
            seq = SUBJECT
            o = octs[i % 4]
        line(v, cells(AEO, seq, bar(b), octave=o, flick=(i % 2 == 1), last=None), base=0.6 + 0.03 * (i % 2),
             span=0.2, gap=0.05)
        timp.add(bar(b), 0.5, 'G2', 0.62, grid=True, ring=0.5)
        timp.add(bar(b, 3.5), 0.5, 'D2', 0.5, ring=0.45)
    for b0 in (1, 3, 5, 7):     # tremolo pedal G2/D3, re-bowed every 2 bars (tails overlap)
        trem_c.add(bar(b0), 8.2, 'D3', 0.55)
        trem_c.add(bar(b0), 8.2, 'G2', 0.5)
        trem_b.add(bar(b0), 8.2, 'G2', 0.5)
        tuba.add(bar(b0), 7.6, 'G1', 0.5, swell='arch')
        tped.add(bar(b0), 7.6, 'D2', 0.45, swell='arch')
    return s


def sting_win():
    s = Score('Library win sting', BPM, 4, 3, seed=205)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=0, send=0.35)
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.25, level=-10, send=0.35)
    harp = s.part('harp', 'harp', 'colour', pan=0.3, level=-6.5, send=0.4)
    cel = s.part('cellos', 'cello_sus', 'low', pan=0.3, level=7, send=0.35)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.1, level=1, send=0.3)
    head = notes_from([('G3', 0.75), ('D4', 0.25), ('E4', 0.75)], 0)
    line(bsn, head, base=0.6, span=0.1)
    line(rec, [(t, d, p + 12) for t, d, p in head], base=0.55, span=0.1)
    t = 1.75
    for k, p in enumerate(['G2', 'D3', 'A3', 'E4', 'G4', 'D5']):
        harp.add(t + 0.04 * k, 4, p, 0.6)
    for p in ('G2', 'D3', 'A3'):
        cel.add(t, 4.0, p, 0.5, swell='dim')
    bsn.add(t, 4.0, 'E4', 0.5, swell='dim', legato=True)
    rec.add(t, 4.0, 'A4', 0.45, swell='dim')
    bp.add(t, 2, 'G2', 0.6, ring=2.5)
    return s


def sting_lose():
    s = Score('Library lose sting', BPM, 4, 3, seed=206)
    cel = s.part('cello', 'cello_sus', 'motif', pan=0.25, level=10, send=0.35)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.2, level=-3.3, send=0.35)
    low = s.part('low', 'cello_sus', 'low', pan=0.3, level=7, send=0.35)
    tb = s.part('trombone', 'tbn_sus', 'low', pan=-0.1, level=10, send=0.35)
    # the subject inverted (falling fifth: G C Bb C | D F Eb), ending on G-D-Eb low
    inv = notes_from([('G3', 0.75), ('C3', 0.25), ('Bb2', 0.75), ('C3', 0.25), ('D3', 0.5), ('F3', 0.5)], 0)
    line(cel, [(t, d, p + 12) for t, d, p in inv], base=0.55, span=0.15)
    line(bsn, inv, base=0.45, span=0.1)
    t = 3.0
    for p in ('G2', 'D3', 'Eb3'):
        low.add(t, 2.6, p, 0.42, swell='dim')
    tb.add(t, 2.6, 'G2', 0.35, swell='dim')
    return s


LAYER_FNS = dict(a=layer_a, b=layer_b, prefinal=layer_prefinal, final=layer_final, win=sting_win, lose=sting_lose)
