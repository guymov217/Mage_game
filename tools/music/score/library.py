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
    # third fix round: the pp G that sat under the rests filled them (8.4 dB dip against the brief's 10); the rest
    # is now the room's own decay (the hall answers), nothing played into it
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
    # third fix round: the three scribes 3 dB down (the motif stem was 10 dB over the rest and hid a quarter of the
    # spell events in the game-fit critic's reel), the harp trio 2 dB down
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=-3.8, width=0.6, send=0.25, lp=6000,
                 eq=((2500, -2.5, 0.9),))
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=1.8, width=0.4, send=0.25,
                  alt='cello_sus')
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.15, level=0.5, width=0.4, send=0.3)
    bp = s.part('ladder_bass', 'bass_pizz', 'low', pan=0.1, level=7.9, send=0.2)
    cp = s.part('ladder_cello', 'cello_pizz', 'low', pan=0.4, level=4.2, send=0.2)
    hp = s.part('harp_trio', 'harp', 'pulse', pan=-0.4, level=4.7, width=0.5, send=0.25)
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=9.8, width=0.4, send=0.2, lp=3500)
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
        rest_bar = b in (4, 8, 12, 16)
        bp.add(bar(b), 1, lad, 0.62, grid=True, ring=1.2)
        bp.add(bar(b, 3), 1, lad, 0.48, ring=0.3 if rest_bar else 1.2)
        cp.add(bar(b), 1, m(lad) + 12, 0.48)
        trio = MAR[B_HARM[(b - 1) % 8]]
        if B_HARM[(b - 1) % 8] == 'C' and lad[0] == 'F':
            trio = ('G2', 'C3', 'F3')       # Csus4 under the ladder's F (no F against the harp's E a semitone away)
        for k, o in enumerate((0, 0.75, 1.5, 2.25, 3.0, 3.75)):
            if rest_bar and o >= 3.0:
                break                                   # the parry rest: beat 4 of bar 8 / 16
            hp.add(bar(b, 1 + o), 0.5, trio[k % 3], 0.5 if k == 0 else 0.38, ring=0.6)
        drum.add(bar(b, 2), 0.5, 'Hand:S', 0.4)
        drum.add(bar(b, 3.5), 0.5, 'HitMuted:S', 0.25)
        if not rest_bar:
            drum.add(bar(b, 4), 0.5, 'Hand:L', 0.36)
    # a parry rest in every 4-bar block (brief 9.2): beat 4 of bars 4, 8, 12 and 16; nothing sounds into them
    for b0 in (4, 8, 12, 16):
        parry(s, b0, 4)
    return s


def layer_prefinal():
    s = Score('Library pre-final bar', BPM, 4, 1, seed=203)
    bp = s.part('ladder_bass', 'bass_pizz', 'low', pan=0.1, level=-1.4, send=0.2)    # attack 2.5 dB softer
    cp = s.part('ladder_cello', 'cello_pizz', 'low', pan=0.4, level=-1.9, send=0.2)
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=1.1, send=0.35)
    # the flick pp (about 10 dB under the first fix round): the last beat stays a breath before the floor gives way
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.25, level=-2.0, width=0.4, send=0.2)
    bp.add(0, 1, 'G2', 0.6, grid=True, ring=1.6)
    cp.add(0, 1, 'G3', 0.48, ring=1.6)
    # the breath is held, not dropped: a pp tasto G under the bar, and the bassoon's flick (D F) into the downbeat
    tasto.add(0, 3.9, 'G2', 0.34, swell='dim', rel=0.4)
    bsn.add(3.5, 0.25, 'D3', 0.34)
    bsn.add(3.75, 0.22, 'F3', 0.36, legato=True)
    return s


# Third fix round (composition critic): the lament tetrachord, G F Eb D in the bass twice. Every subject tail (A C Bb)
# lands on F or D minor, every answer tail (Eb G F) on Eb or G minor; no A against Eb is left.
F_HARM = ['Gm', 'F', 'Eb', 'Dm', 'Gm', 'F', 'Eb', 'Dm']
# the spiccato ostinato: chord tones in D3-C4 (nothing on every sixteenth below 150 Hz, brief 5.2). It is one line
# played by the cello and viola sections together (Part.rr_with): each note takes whichever section has a recording
# nearest (G3 is the violas' own note, not a cello F3 pushed up 2 semitones), and their takes share one round-robin pool
F_OST = {'Gm': ('G3', 'D3', 'Bb3'), 'F': ('F3', 'C4', 'A3'), 'Eb': ('Eb3', 'Bb3', 'G3'), 'Dm': ('D3', 'A3', 'F3')}
F_ROOT = {'Gm': 'G1', 'F': 'F1', 'Eb': 'Eb2', 'Dm': 'D2'}
# timpani tuned to each chord: root on the downbeat, fifth on the "and" of 3 (the CC0 drums span E2-G3)
F_TIMP = {'Gm': ('G2', 'D3'), 'F': ('F2', 'C3'), 'Eb': ('Eb3', 'Bb2'), 'Dm': ('D3', 'A2')}
# sixteenth pattern (index into F_OST): the copyist's dotted-eighth accents (0, 3, 6, 9, 12) across the 4/4 bar
F_PAT = [0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 0, 1, 2, 1]
F_ACC = (0, 3, 6, 9, 12)
OST_ACC, OST_PLAIN, OST_RING = 0.8, 0.42, 0.09


def layer_final():
    """The library burns (G aeolian, E to Eb). Third fix round: the stretto alternates subject and answer (S A S A,
    so no tail meets the next head a second apart) over the lament bass G F Eb D; each entry a fifth away in register
    from the last (violas G3, horn D3, old trombone G2, cellos D3); in bars 7-8 the heads close in to every half
    bar (violas). The spiccato ostinato rings under a sixteenth (0.09 s) with hard accents (the loud layer) against
    soft plain strokes; contrabass spiccato quarters, a War Tuba stroke on each downbeat, timpani tuned per chord,
    the brushed frame drum. No bassoon (its CC0 set has no notes between C3 and G3: every entry was shifted 2
    semitones). Nothing is held longer than a subject note."""
    s = Score('Library final test: the library burns', BPM, 4, 8, seed=204)
    vla = s.part('violas', 'viola_sus', 'motif', pan=-0.3, level=-15.0, width=0.6, send=0.25)
    hrn = s.part('horn', 'horn_sus', 'motif', pan=-0.4, level=-5.0, width=0.5, send=0.35)
    tbn = s.part('trombone', 'otbn_sus', 'motif', pan=-0.1, level=-12.0, width=0.5, send=0.3)
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=-7.0, width=0.6, send=0.25)
    ost = s.part('spic_ostinato', 'cello_spic', 'pulse', pan=0.3, level=-10.0, send=0.18, rr_with='viola_spic')
    bs = s.part('bass_spic', 'bass_spic', 'low', pan=0.15, level=0.5, send=0.15)
    tuba = s.part('tuba', 'wtuba_stac', 'low', pan=0.0, level=-2.0, send=0.25)
    timp = s.part('timpani', 'timpani', 'low', pan=-0.1, level=0.0, width=0.6, send=0.25, tight=0.3)
    drum = s.part('brush', 'frame_drum', 'pulse', pan=0.1, level=1.0, width=0.4, send=0.2)
    for i, c in enumerate(F_HARM):
        b = i + 1
        ch = F_OST[c]
        for k, ix in enumerate(F_PAT):
            acc = k in F_ACC
            ost.add(bar(b) + 0.25 * k, 0.25, ch[ix], OST_ACC if acc else OST_PLAIN, ring=OST_RING)
        r = F_ROOT[c]
        for q in range(4):
            bs.add(bar(b, 1 + q), 0.5, r, 0.72 if q in (0, 2) else 0.55, grid=(q == 0), ring=0.3)
        tuba.add(bar(b), 0.5, r, 0.62, grid=True, ring=0.45)
        if b in (4, 8):     # a pickup into the next phrase (the dominant's root)
            tuba.add(bar(b, 4.5), 0.5, 'D2', 0.5, ring=0.3)
        t1, t2 = F_TIMP[c]
        timp.add(bar(b), 0.5, t1, 0.62, grid=True, ring=0.3)
        timp.add(bar(b, 3.5), 0.5, t2, 0.5, ring=0.25)
        drum.add(bar(b), 0.5, 'Hit:L', 0.6, grid=True)
        drum.add(bar(b, 2.5), 0.5, 'HitMuted:S', 0.42)
        drum.add(bar(b, 4), 0.5, 'Hand:S', 0.36)
        drum.add(bar(b, 4.5), 0.5, 'Hand:L', 0.3)
    # the stretto: (bar, beat, voice, 'S'ubject / 'A'nswer, octave, cells): subject and answer alternate every bar,
    # then two-note heads close in on the half bars of bars 7-8
    entries = [(1, 1, vla, 'S', 0, None), (2, 1, hrn, 'A', -1, None), (3, 1, tbn, 'S', -1, None),
               (4, 1, cel, 'A', -1, None), (5, 1, vla, 'S', 0, None), (6, 1, hrn, 'A', -1, None),
               (7, 1, tbn, 'S', -1, None), (7, 3, vla, 'S', 0, 2), (8, 1, cel, 'A', -1, None),
               (8, 3, vla, 'A', 0, 2)]
    for b0, bt, v, kind, o, n in entries:
        seq = (SUBJECT if kind == 'S' else ANSWER)
        # the old trombone has nothing recorded below F2: its entries end on the tail's Bb (no flick)
        notes = cells(AEO, seq[:n] if n else seq, bar(b0, bt), octave=o, flick=v is not tbn)
        line(v, notes, base=0.72 + (0.04 if b0 >= 7 else 0.0), span=0.16, gap=0.12)
    return s


def final_hit():
    """The floor gives way (the final test's entry bar, once): War Tuba and contrabass G1, timpani G2, together on the
    first downbeat, so 60 s lands under 200 Hz (the game-fit critic measured the old entry +0.7 dB over the loop)."""
    s = Score('Library final test: the floor gives way', BPM, 4, 1, seed=208)
    tu = s.part('tuba_hit', 'wtuba_stac', 'low', pan=0.0, level=1.0, send=0.3)
    mb = s.part('bass_hit', 'mbass_pizz', 'low', pan=0.1, level=2.0, send=0.3)
    tp = s.part('timp_hit', 'timpani', 'low', pan=-0.1, level=1.0, width=0.6, send=0.3)
    tu.add(0, 1, 'G1', 0.95, grid=True, ring=1.2)
    mb.add(0, 2, 'G1', 0.9, grid=True, ring=1.4)
    tp.add(0, 1, 'G2', 0.92, grid=True, ring=1.6)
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
    # third fix round: the chord is held 2.5 beats (was 4) and rings shorter, so the sting has died (-40 dB) by
    # 6 s (brief 5.1: 3-6 s; it was 7.9 s); the recorder's A4 is the last to let go, so the last thing heard is bright
    for k, p in enumerate(['G2', 'D3', 'G3', 'A3', 'D4', 'E4', 'G4']):
        harp.add(t + 0.04 * k, 2.5, p, 0.6 if p[0] == 'G' else 0.52, ring=1.4)
    for p, v in (('G2', 0.5), ('D3', 0.46), ('G3', 0.55)):
        cel.add(t, 2.5, p, v, swell='dim', rel=0.7)
    hn.add(t, 2.5, 'G3', 0.5, swell='dim', rel=0.6)
    hn.add(t, 2.5, 'D4', 0.42, swell='dim', rel=0.6)
    bsn.add(t, 2.5, 'E4', 0.44, swell='dim', legato=True, rel=0.6)
    rec.add(t, 3.0, 'A4', 0.42, swell='dim', rel=0.7)
    bp.add(t, 2, 'G2', 0.6, ring=1.5)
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
# the final test's entry bar: its bar 1 played fresh after the pre-final's breath, with the floor giving way
# (final_hit, once); the file loops from bar 2
ENTRY = dict(final=final_hit)
