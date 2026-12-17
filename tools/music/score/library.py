"""Great Library - "the copyist's canon" (brief 6.2). G dorian -> G aeolian at the final test (E to Eb).
96 BPM, 4/4, bar 2.5 s = 120000 samples; 24 bars to 60 s; loops of 8 bars = 20 s; B at bar 9 at the latest.

A fugato on the motif: scholars copying each other. Subject (bassoon) degrees 1-5-6-5 | 2-4-3 + the flick;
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
LAYERS = dict(a=8, b=16, final=8)
ROUND = dict(b_bar=9, prefinal_bar=24, final_bar=25, end_bar=37)
MODE_NAMES = dict(a='G dorian', b='G dorian', prefinal='G dorian', final='G aeolian', win='G dorian', lose='G aeolian')
RT60 = 0.55

# subject and answer in eighths (brief 6.2): (degree in the mode, eighths); degree 1 = G3
SUBJECT = [(1, 3), (5, 1), (6, 3), (5, 1), (2, 2), (4, 2), (3, 3), (-2, 0.5), (0, 0.5)]   # G D E D | A C Bb, flick
ANSWER = [(5, 3), (9, 1), (10, 3), (9, 1), (6, 2), (8, 2), (7, 3), (2, 0.5), (4, 0.5)]    # D A Bb A | E G F | A C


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
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=5.9, width=0.4, send=0.25,
                  alt='cello_sus')
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.25, level=4, width=0.4, send=0.3)
    # a low harp in place of the first pass's upright piano (closer to the paper-and-wood palette)
    pno = s.part('low_harp', 'harp', 'low', pan=0.0, level=1.7, width=0.5, send=0.3, lp=2200)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=7, send=0.2)
    # the brushed frame drum (pages turning), balanced as in the first fix round
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=0.8, width=0.4, send=0.2, lp=3200)
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=4.1, send=0.35)
    # subject (bars 1-2), answer (3-4, F held one beat: beat 4 of bar 4 rests)
    sub = cells(DOR, SUBJECT, bar(1))
    line(bsn, sub, base=0.55, span=0.2, gap=0.04)
    ans = cells(DOR, ANSWER, bar(3), flick=False, last=1.0)
    line(rec, ans, base=0.5, span=0.2, gap=0.04)
    # countersubject on the bassoon against the answer
    cs = notes_from([('Bb3', 1), ('A3', 0.5), ('G3', 0.5), ('A3', 1), ('F3', 1),
                     ('G3', 1), ('E3', 1), ('A3', 1)], bar(3))
    line(bsn, cs, base=0.48, span=0.15, gap=0.04)
    # episode (bars 5-8): the stroke's head in sequence, falling by step; the bassoon in contrary quarters
    ep_rec = notes_from([('D4', 1.5), ('A4', 0.5), ('Bb4', 1), ('A4', 0.5), ('E4', 0.5),
                         ('C4', 1.5), ('G4', 0.5), ('A4', 1), ('G4', 0.5), ('D4', 0.5),
                         ('Bb3', 1.5), ('F4', 0.5), ('G4', 1), ('F4', 0.5), ('C4', 0.5),
                         ('D4', 1), ('A3', 1), ('D4', 1)], bar(5))
    line(rec, ep_rec, base=0.5, span=0.2, gap=0.04)
    ep_bsn = notes_from([('Bb2', 1), ('D3', 1), ('G3', 1), ('F3', 1), ('E3', 1), ('C3', 1), ('F3', 1), ('E3', 1),
                         ('D3', 1), ('Bb2', 1), ('E3', 1), ('D3', 1), ('C3', 1), ('D3', 1), ('G2', 1)], bar(5))
    line(bsn, ep_bsn, base=0.48, span=0.15, gap=0.1)
    for b in range(1, 9):
        rest = b in (4, 8)    # parry rests: beat 4 of bars 4 and 8 is silent
        pno.add(bar(b), 0.9, 'G2', 0.5, ring=0.6, grid=True)
        pno.add(bar(b, 3), 0.9, 'D2', 0.42, ring=0.6)
        bp.add(bar(b), 1, 'G2', 0.5, ring=0.9)
        bp.add(bar(b, 3), 1, 'D2', 0.42, ring=0.25 if rest else 0.9)
        drum.add(bar(b, 2), 0.5, 'Hand:S', 0.42)
        if b not in (4, 8):
            drum.add(bar(b, 4), 0.5, 'Hand:L', 0.36)
    parry(s, 4, 4)
    parry(s, 8, 4)
    # after the cuts: a pp G under the rest bars, so a rest is the library's hush, not a digital blackout
    for b0 in (3, 7):
        tasto.add(bar(b0, 3), 6, 'G2', 0.32, swell='dim', rel=1.0)
    return s


B_HARM = ['Gm', 'F', 'Gm', 'C', 'Dm', 'Gm', 'C', 'Gm']
LADDER = ['G2', 'A2', 'Bb2', 'C3', 'D3', 'E3', 'F3', 'G3']
MAR = {'Gm': ('G2', 'D3', 'Bb2'), 'F': ('F2', 'C3', 'A2'), 'C': ('G2', 'C3', 'E3'), 'Dm': ('A2', 'D3', 'F2')}


def _b_voices(t0):
    """The three scribes' lines for 8 bars from beat t0: v1 (subject, then countersubject material), v2
    (countersubject above, then the answer), v3 (the answer low, free counterpoint, the subject again)."""
    v1 = [cells(DOR, SUBJECT, t0 + bar(1)),
          notes_from([('Bb3', 1), ('A3', 0.5), ('G3', 0.5), ('F3', 1), ('D3', 1),
                      ('G3', 1), ('E3', 1), ('C4', 1.5)], t0 + bar(3)),
          notes_from([('F3', 1), ('E3', 1), ('D3', 1), ('A3', 1), ('G3', 1.5), ('A3', 0.5), ('Bb3', 1), ('D3', 1),
                      ('E3', 1), ('F3', 1), ('G3', 2), ('D3', 2), ('G3', 1)], t0 + bar(5))]
    v2 = [notes_from([('Bb4', 1), ('A4', 0.5), ('G4', 0.5), ('A4', 1), ('F4', 1),
                      ('G4', 1), ('E4', 1), ('F4', 1.5)], t0 + bar(1)),
          cells(DOR, ANSWER, t0 + bar(5), flick=False, last=2.0, octave=0)]
    v3 = [cells(DOR, ANSWER, t0 + bar(3), octave=-1, flick=False, last=1.5),
          notes_from([('Bb2', 1), ('A2', 1), ('G2', 1), ('F2', 1), ('G2', 1), ('E2', 1), ('Bb2', 1), ('D3', 1)],
                     t0 + bar(5)),
          cells(DOR, SUBJECT, t0 + bar(7), flick=False, last=1.0)]
    return v1, v2, v3


def layer_b():
    """16 bars: B (bars 1-8) and B' (bars 9-16, the scribes swap desks: the bassoon copies the cellos' lines, the
    cellos the bassoon's, and the ladder climbs back down), so the 37 s of B in a round never repeat verbatim.
    The cross-rhythm trio is a plucked low harp now (the first pass's marimba was tuned wood knocks, too close to
    the wood-hit and bookshelf effects of this map)."""
    s = Score('Library B: three scribes', BPM, 4, 16, seed=202)
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=-0.8, width=0.6, send=0.25, lp=6000,
                 eq=((2500, -2.5, 0.9),))
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=4.8, width=0.4, send=0.25,
                  alt='cello_sus')
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.15, level=3.5, width=0.4, send=0.3)
    bp = s.part('ladder_bass', 'bass_pizz', 'low', pan=0.1, level=7.9, send=0.2)
    cp = s.part('ladder_cello', 'cello_pizz', 'low', pan=0.4, level=4.2, send=0.2)
    hp = s.part('harp_trio', 'harp', 'pulse', pan=-0.4, level=6.7, width=0.5, send=0.25)
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=9.8, width=0.4, send=0.2, lp=3500)
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=4.1, send=0.35)
    v1, v2, v3 = _b_voices(0)
    w1, w2, w3 = _b_voices(bar(9))
    for ns in v1:
        line(cel, ns, base=0.6 if ns is v1[0] else 0.53, span=0.2, gap=0.04)
    for ns in v2 + w2:
        line(rec, ns, base=0.51, span=0.18, gap=0.04)
    for ns in v3:
        line(bsn, ns, base=0.55, span=0.2, gap=0.06)
    for ns in w1:   # B': the bassoon takes the cellos' lines
        line(bsn, ns, base=0.58 if ns is w1[0] else 0.52, span=0.2, gap=0.04)
    for ns in w3:   # ... and the cellos the bassoon's
        line(cel, ns, base=0.55, span=0.2, gap=0.04)
    for b in range(1, 17):
        lad = LADDER[b - 1] if b <= 8 else LADDER[16 - b]          # up in B, back down in B'
        rest_bar = b in (8, 16)
        bp.add(bar(b), 1, lad, 0.62, grid=True, ring=1.2)
        bp.add(bar(b, 3), 1, lad, 0.48, ring=0.3 if rest_bar else 1.2)
        cp.add(bar(b), 1, m(lad) + 12, 0.48)
        trio = MAR[B_HARM[(b - 1) % 8]]
        for k, o in enumerate((0, 0.75, 1.5, 2.25, 3.0, 3.75)):
            if rest_bar and o >= 3.0:
                break                                   # the parry rest: beat 4 of bar 8 / 16
            hp.add(bar(b, 1 + o), 0.5, trio[k % 3], 0.5 if k == 0 else 0.38, ring=0.6)
        drum.add(bar(b, 2), 0.5, 'Hand:S', 0.4)
        drum.add(bar(b, 3.5), 0.5, 'HitMuted:S', 0.25)
        if not rest_bar:
            drum.add(bar(b, 4), 0.5, 'Hand:L', 0.36)
    parry(s, 8, 4)
    parry(s, 16, 4)
    for b0 in (7, 15):
        tasto.add(bar(b0, 3), 6, 'G2', 0.32, swell='dim', rel=1.0)
    return s


def layer_prefinal():
    s = Score('Library pre-final bar', BPM, 4, 1, seed=203)
    bp = s.part('ladder_bass', 'bass_pizz', 'low', pan=0.1, level=-1.4, send=0.2)    # attack 2.5 dB softer
    cp = s.part('ladder_cello', 'cello_pizz', 'low', pan=0.4, level=-1.9, send=0.2)
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=1.1, send=0.35)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=6.8, width=0.4, send=0.3)
    bp.add(0, 1, 'G2', 0.6, grid=True, ring=1.6)
    cp.add(0, 1, 'G3', 0.48, ring=1.6)
    # the breath is held, not dropped: a pp tasto G under the bar, and the bassoon's flick (D F) into the downbeat
    tasto.add(0, 3.9, 'G2', 0.34, swell='dim', rel=0.4)
    bsn.add(3.5, 0.25, 'D3', 0.42)
    bsn.add(3.75, 0.22, 'F3', 0.46, legato=True)
    return s


F_HARM = ['Gm', 'Eb', 'Cm', 'Dm', 'Gm', 'Eb', 'F', 'Gm']
# the cellos' spiccato ostinato: chord tones kept in D3-C4 (nothing on every sixteenth below 150 Hz, brief 5.2)
F_OST = {'Gm': ('G3', 'D3', 'Bb3'), 'Eb': ('Eb3', 'Bb3', 'G3'), 'Cm': ('Eb3', 'G3', 'C4'), 'Dm': ('D3', 'A3', 'F3'),
         'F': ('F3', 'C4', 'A3')}
F_ROOT = {'Gm': 'G1', 'Eb': 'Eb2', 'Cm': 'C2', 'Dm': 'D2', 'F': 'F1'}
# sixteenth pattern (index into F_OST): the copyist's dotted-eighth accents (0, 3, 6, 9, 12) across the 4/4 bar
F_PAT = [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 1]
F_ACC = (0, 3, 6, 9, 12)


def layer_final():
    """The library burns (G aeolian, E to Eb). Second fix round: rewritten for drive (the brief's denser, driving
    final test; the first pass was sustained and sparse, its tremolo and long pedals murky). A spiccato cello
    ostinato in sixteenths with the copyist's dotted-eighth accents, contrabass spiccato quarters, a short War Tuba
    stroke on each downbeat, short timpani strokes on 1 and the "and" of 3, the brushed frame drum; over it the
    stretto: the subject enters every bar in turn (bassoon, cellos, old trombone, horn; the answer over D minor and
    F), detached, and in bars 7-8 the entries close in to every half bar. Nothing is held longer than a subject note."""
    s = Score('Library final test: the library burns', BPM, 4, 8, seed=204)
    pres = ((2500, -3.0, 0.8),)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=-0.5, width=0.4, send=0.25, eq=pres,
                 alt='cello_sus')
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=-2.5, width=0.6, send=0.25, eq=pres)
    # the old trombone softly (a darker layer) and covered: alone it was the loudest voice in the spell band
    tbn = s.part('trombone', 'otbn_sus', 'motif', pan=-0.1, level=2.0, width=0.5, send=0.3,
                 eq=((1400, -3.0, 0.8), (2600, -6.0, 0.7)))
    hrn = s.part('horn', 'horn_sus', 'motif', pan=-0.4, level=-1.5, width=0.5, send=0.35, eq=pres)
    ost = s.part('cello_spic', 'cello_spic', 'pulse', pan=0.35, level=-2.5, send=0.2, eq=((2000, -5.0, 0.7),))
    bs = s.part('bass_spic', 'bass_spic', 'low', pan=0.15, level=0.5, send=0.15)
    tuba = s.part('tuba', 'wtuba_stac', 'low', pan=0.0, level=-1.5, send=0.25)
    timp = s.part('timpani', 'timpani', 'low', pan=-0.1, level=1.3, width=0.6, send=0.25, tight=0.3)
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=3.0, width=0.4, send=0.2, lp=5000)
    for i, c in enumerate(F_HARM):
        b = i + 1
        ch = F_OST[c]
        for k, ix in enumerate(F_PAT):
            acc = k in F_ACC
            ost.add(bar(b) + 0.25 * k, 0.25, ch[ix], 0.66 if acc else 0.42, ring=0.18)
        r = F_ROOT[c]
        for q in range(4):
            bs.add(bar(b, 1 + q), 0.5, r, 0.72 if q in (0, 2) else 0.55, grid=(q == 0), ring=0.3)
        tuba.add(bar(b), 0.5, r, 0.62, grid=True, ring=0.45)
        if b in (4, 8):     # a pickup into the next phrase
            tuba.add(bar(b, 4.5), 0.5, 'D2', 0.5, ring=0.3)
        timp.add(bar(b), 0.5, 'G2', 0.62, grid=True, ring=0.3)
        timp.add(bar(b, 3.5), 0.5, 'D3', 0.5, ring=0.25)
        drum.add(bar(b), 0.5, 'Hit:L', 0.6, grid=True)
        drum.add(bar(b, 2.5), 0.5, 'HitMuted:S', 0.42)
        drum.add(bar(b, 4), 0.5, 'Hand:S', 0.36)
        drum.add(bar(b, 4.5), 0.5, 'Hand:L', 0.3)
    # the stretto: (bar, beat, voice, 'S'ubject / 'A'nswer, octave, cells): one entry every bar, then every half bar
    head = 4
    entries = [(1, 1, bsn, 'S', 0, None), (2, 1, cel, 'S', -1, None), (3, 1, tbn, 'S', -1, None),
               (4, 1, hrn, 'A', -1, None), (5, 1, bsn, 'S', 0, None), (6, 1, cel, 'S', -1, None),
               (7, 1, tbn, 'A', -1, None), (7, 3, bsn, 'A', -1, head), (8, 1, hrn, 'S', -1, None),
               (8, 3, cel, 'S', -1, head)]
    for k, (b0, bt, v, kind, o, n) in enumerate(entries):
        seq = (SUBJECT if kind == 'S' else ANSWER)[:n] if n else (SUBJECT if kind == 'S' else ANSWER)
        notes = cells(AEO, seq, bar(b0, bt), octave=o, flick=bool(n) or k % 2 == 1)
        line(v, notes, base=(0.46 if v is tbn else 0.6) + (0.05 if b0 >= 7 else 0.0), span=0.2, gap=0.12)
    return s


def sting_win():
    """The subject's head in octaves landing on the open chord G-D-A-E. Second fix round: the critic found the G
    weak in the mid register (the held chord was A and E over a G only in the bass), so the cellos double G3, a horn
    holds G3 and D4, and the harp's spread puts G in each octave; E and A stay as the colour on top."""
    s = Score('Library win sting', BPM, 4, 3, seed=205)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=6.1, send=0.35)
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.25, level=2.2, send=0.35)
    harp = s.part('harp', 'harp', 'colour', pan=0.3, level=0.6, send=0.4)
    cel = s.part('cellos', 'cello_sus', 'low', pan=0.3, level=5.4, send=0.35)
    hn = s.part('horn', 'horn_sus', 'colour', pan=-0.4, level=1.8, send=0.45)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.1, level=15.5, send=0.3)
    head = notes_from([('G3', 0.75), ('D4', 0.25), ('E4', 0.75)], 0)
    line(bsn, head, base=0.6, span=0.1)
    line(rec, [(t, d, p + 12) for t, d, p in head], base=0.55, span=0.1)
    t = 1.75
    for k, p in enumerate(['G2', 'D3', 'G3', 'A3', 'D4', 'E4', 'G4']):
        harp.add(t + 0.04 * k, 4, p, 0.6 if p[0] == 'G' else 0.52)
    for p, v in (('G2', 0.5), ('D3', 0.46), ('G3', 0.55)):
        cel.add(t, 4.0, p, v, swell='dim', rel=1.0)
    hn.add(t, 4.0, 'G3', 0.5, swell='dim', rel=0.9)
    hn.add(t, 4.0, 'D4', 0.42, swell='dim', rel=0.9)
    bsn.add(t, 4.0, 'E4', 0.44, swell='dim', legato=True, rel=0.8)
    rec.add(t, 4.0, 'A4', 0.4, swell='dim', rel=0.8)
    bp.add(t, 2, 'G2', 0.6, ring=2.5)
    return s


def sting_lose():
    s = Score('Library lose sting', BPM, 4, 3, seed=206)
    cel = s.part('cello', 'cello_sus', 'motif', pan=0.25, level=4.2, send=0.35)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.2, level=5.8, send=0.35)
    low = s.part('low', 'cello_sus', 'low', pan=0.3, level=8.3, send=0.35)
    tb = s.part('trombone', 'tbn_sus', 'low', pan=-0.1, level=8.8, send=0.35)
    # the subject inverted (falling fifth: G C Bb C | D F Eb), ending on G-D-Eb low
    inv = notes_from([('G3', 0.75), ('C3', 0.25), ('Bb2', 0.75), ('C3', 0.25), ('D3', 0.5), ('F3', 0.5)], 0)
    line(cel, [(t, d, p + 12) for t, d, p in inv], base=0.55, span=0.15)
    line(bsn, inv, base=0.45, span=0.1)
    t = 3.0
    for p in ('G2', 'D3', 'Eb3'):
        low.add(t, 3.6, p, 0.42, swell='dim', rel=1.5)
    tb.add(t, 3.6, 'G2', 0.35, swell='dim', rel=1.3)
    return s


LAYER_FNS = dict(a=layer_a, b=layer_b, prefinal=layer_prefinal, final=layer_final, win=sting_win, lose=sting_lose)
# the final test starts fresh after the pre-final's silence (bar 1 without the tremolo's folded tail), loops from bar 2
ENTRY = dict(final=None)
