"""Duel Courtyard - "the fencers" (brief 6.1). D dorian -> D aeolian at the final test (B to Bb).
128 BPM, 4/4, bar 1.875 s = 90000 samples; 32 bars to 60 s; loops of 8 bars = 15 s; B at bar 9 at the latest.

Layers: a (probing, half-time feel), b (the exchange), prefinal (one-bar breath), final (the Ward goes out),
win / lose stings. Every layer is a Score whose bar 1 is the layer's own bar 1.
"""
from omusic.notes import Mode, m
from omusic.score import Score

from .common import MOTIF, STROKE, realize, line, parry

BPM = 128
BAR_S = 4 * 60 / BPM
DOR = Mode('D4', 'dorian')
AEO = Mode('D4', 'aeolian')
LAYERS = dict(a=8, b=16, final=8)   # final: + its entry bar (final_hit), file = 9 bars
ROUND = dict(b_bar=9, prefinal_bar=32, final_bar=33, end_bar=49)   # 90 s = bar 49's downbeat
MODE_NAMES = dict(a='D dorian', b='D dorian', prefinal='D dorian', final='D aeolian', win='D dorian', lose='D aeolian')
RT60 = 0.75

MOTIF_HARM = [[(0, 'Dm6')], [(0, 'C'), (2, 'Csus4')], [(0, 'Dm')], [(0, 'F')],
              [(0, 'G')], [(0, 'Dm'), (2, 'Am')], [(0, 'G')], [(0, 'C'), (2, 'Dm')]]
ROOT2 = {'Dm6': 'D2', 'Dm': 'D2', 'Csus4': 'C2', 'C': 'C2', 'F': 'F2', 'G': 'G2', 'Am': 'A2'}
# viola spiccato eighths: root, fifth (kept in C3-A3)
VSP = {'Dm6': ('D3', 'A3'), 'Dm': ('D3', 'A3'), 'Csus4': ('C3', 'G3'), 'C': ('C3', 'G3'), 'F': ('F3', 'C4'),
       'G': ('G3', 'D3'), 'Am': ('A3', 'E3')}


def bar(n, beat=1.0):
    return (n - 1) * 4 + (beat - 1)


def harm(start_bar=1, table=MOTIF_HARM):
    out = []
    for i, ev in enumerate(table):
        for j, (b, c) in enumerate(ev):
            end = ev[j + 1][0] if j + 1 < len(ev) else 4
            out.append((bar(start_bar + i) + b, end - b, c))
    return out


def layer_a():
    s = Score('Courtyard A: probing', BPM, 4, 8, seed=101)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=2.4, send=0.2)
    cp = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.35, level=4.6, send=0.2)
    ost = s.part('ostinato', 'strumstick', 'pulse', pan=-0.3, level=3, width=0.5, send=0.25, lp=2600)
    pad = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=2.2, send=0.3)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.15, level=3.2, width=0.4, send=0.3)
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.1, level=4.4, width=0.4, send=0.35)
    tops = {1: ('D4', 'E4'), 2: ('D4', 'E4'), 3: ('D4', 'E4'), 4: ('D4', 'E4'),
            5: ('D4', 'C4'), 6: ('D4', 'E4'), 7: ('B3', 'D4'), 8: ('D4', 'E4')}
    for b in range(1, 9):
        rest = b in (4, 8)                      # the parry rest: beats 3-4 empty except the pizz on beat 1
        # in a rest bar the pizz on beat 1 rings on into the rest (the hall answers; the rest is a breath, not a gap)
        bp.add(bar(b), 1.5, 'D2', 0.62, grid=True, ring=1.6 if rest else None)
        cp.add(bar(b), 1.5, 'D3', 0.5, ring=1.2 if rest else None)
        if not rest:
            bp.add(bar(b, 2.5), 1.5, 'D2', 0.5)
            bp.add(bar(b, 4), 1.0, 'A1', 0.55)
            cp.add(bar(b, 2.5), 1.5, 'D3', 0.4)
            cp.add(bar(b, 4), 1.0, 'A2', 0.45)
        x, y = tops[b]
        pat = ['D3', 'A3', x, 'D3', 'A3', y, 'D3', 'A3']
        for k, p in enumerate(pat[:4] if rest else pat):
            top = p in ('D4',) and b in (5, 6)                     # D carries the top in bars 5-6 (C over D)
            ost.add(bar(b) + 0.5 * k, 0.5, p, 0.48 if top else 0.42 if k in (0, 3, 6) else 0.3, ring=0.12)
    # a quiet open fifth under bars 1-4 and 5-8: it thins to pp through the rests instead of stopping, so the
    # rest keeps the room's air (about -38 dBFS) and never drops to a digital blackout
    for b0 in (1, 5):
        pad.add(bar(b0), 15.5, 'D3', 0.3, swell='swell')
        pad.add(bar(b0), 13.5, 'A3', 0.25, swell='swell')
    # the stroke in augmentation (bars 5-6), then the return (7-8) left open on F before the rest
    aug = realize(DOR, STROKE, bar(5), scale=2) + realize(DOR, [(2, 2), (4, 2), (3, 2)], bar(7), scale=2)
    # the return's last F ends before the rest (beat 3 of bar 8)
    aug = [(t, d, p) for t, d, p in aug]
    line(bsn, aug, base=0.5, span=0.2)
    line(rec, aug, base=0.45, span=0.2)
    return s


COUNTER = [('A3', 2), ('G3', 1), ('F3', 1), ('E3', 2), ('G3', 2), ('F3', 2), ('E3', 1), ('D3', 1),
           ('F3', 2), ('A3', 2), ('G3', 2), ('A3', 1), ('B3', 1), ('A3', 2), ('E3', 2),
           ('B3', 2), ('G3', 2), ('E3', 1), ('G3', 1), ('A3', 1)]


def layer_b():
    """16 bars: B (bars 1-8, the motif in the cellos, bassoon counter-line) and B' (bars 9-16, the voices exchange:
    the motif in the bassoon, the cellos on the counter-line, the horn calls answer the other way), so the 45 s
    of B in a round never repeat verbatim. Parry rests: beat 4 of bar 8 and of bar 16 (the room rings through)."""
    s = Score('Courtyard B: the exchange', BPM, 4, 16, seed=102)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.05, level=1.3, width=0.5, send=0.15, lp=6500)
    # violas: 3 dB down and darker (2.5 kHz) than the first pass: the spiccato's bite sat in the spell window
    vsp = s.part('viola_spic', 'viola_spic', 'pulse', pan=-0.35, level=-4.1, send=0.2, lp=2500)
    # cellos: the motif (B) / the counter-line (B'); a 3 dB presence cut at 2.5 kHz keeps the spells on top
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=7.5, width=0.6, send=0.25, lp=6000,
                 eq=((2500, -3.0, 0.9),))
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.2, level=1.5, width=0.4, send=0.25)
    # B': the motif passes to a horn (D3-D4, the horn's warm middle): the bassoon has no recorded note within
    # 2 semitones of the motif's E3, the clarinet none near its A2 flick
    bsn_m = s.part('horn_motif', 'horn_sus', 'motif', pan=-0.2, level=3, width=0.4, send=0.25,
                   eq=((2500, -2.0, 0.9),))
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=3.1, send=0.2)
    hn = s.part('horn', 'horn_sus', 'colour', pan=-0.45, level=1.3, width=0.5, send=0.4)
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=4.7, send=0.35)
    for half in (0, 8):
        h = harm(1 + half)
        rest_t = bar(8 + half, 4)
        for t, d, c in h:
            r, f = VSP[c]
            for k in range(int(round(d * 2))):
                tt = t + 0.5 * k
                pos = int(round((tt % 4) * 2))
                if rest_t <= tt < rest_t + 1:         # the parry rest: beat 4 of bar 8 / 16
                    break
                vsp.add(tt, 0.5, r if pos % 2 == 0 else f, 0.62 if pos in (0, 3, 6) else 0.4)
            for o in (0, 1.5, 3.0):
                if o < d and not (rest_t <= t + o < rest_t + 1):
                    bp.add(t + o, 1.0, ROOT2[c] if o != 3.0 else m(ROOT2[c]) - 5, 0.6 if o == 0 else 0.48,
                           grid=(o == 0), ring=0.25 if t + o >= bar(8 + half) else 0.7)
        for b in range(1 + half, 9 + half):
            last = b == 8 + half
            drum.add(bar(b), 0.5, 'Hit:L', 0.7, grid=True)
            drum.add(bar(b, 2.5), 0.5, 'Hit:S', 0.52)
            if not last:
                drum.add(bar(b, 4), 0.5, 'HitMuted:L', 0.58)
                drum.add(bar(b, 4.5), 0.5, 'Hand:S', 0.22 if not (half and b % 2) else 0.3)
    mot = realize(DOR, MOTIF, bar(1), octave=-1)
    mot[-1] = (mot[-1][0], 1.0, mot[-1][2])     # the last D shortened: beat 4 of bar 8 rests
    line(cel, mot, base=0.6, span=0.25)
    cn = []
    t = 0.0
    for p_, d in COUNTER:
        cn.append((t, d, m(p_)))
        t += d
    line(bsn, [(a, d, p_ - 12) for a, d, p_ in cn], base=0.5, span=0.2)   # the low bassoon (no E3 recorded)
    # B': the exchange turned round
    mot2 = realize(DOR, MOTIF, bar(9), octave=-1)
    mot2[-1] = (mot2[-1][0], 1.0, mot2[-1][2])
    line(bsn_m, mot2, base=0.6, span=0.22)
    line(cel, [(a + bar(9), d, p_ - 12) for a, d, p_ in cn], base=0.5, span=0.2)
    hn.add(bar(4, 3), 2, 'A2', 0.35, swell='arch')
    hn.add(bar(4, 4), 1, 'D3', 0.35, legato=True)
    hn.add(bar(8, 1), 2, 'A2', 0.35, swell='arch')
    hn.add(bar(8, 3), 1, 'D3', 0.35, legato=True)
    hn.add(bar(12, 3), 2, 'D3', 0.33, swell='arch')     # B': the call comes down instead of up
    hn.add(bar(12, 4), 1, 'A2', 0.33, legato=True)
    hn.add(bar(16, 1), 2, 'E3', 0.33, swell='arch')
    hn.add(bar(16, 3), 1, 'D3', 0.33, legato=True)
    parry(s, 8, 4)
    parry(s, 16, 4)
    # after the rests are cut: a pp low D under each rest bar, so the rest breathes instead of blacking out
    for half in (0, 8):
        tasto.add(bar(7 + half, 3), 6, 'D3', 0.32, swell='dim', rel=1.0)
    return s


def layer_prefinal():
    s = Score('Courtyard pre-final bar', BPM, 4, 1, seed=103)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=1.4, send=0.2)
    cp = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.35, level=-1.6, send=0.2)
    ost = s.part('ostinato', 'strumstick', 'pulse', pan=-0.3, level=2.5, width=0.5, send=0.25, lp=2600)
    # a held breath, not a stop: a pp sul tasto low D under the whole bar, easing away into the downbeat
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=1.9, send=0.35)
    bp.add(0, 1, 'D2', 0.6, grid=True, ring=1.4)
    cp.add(0, 1, 'D3', 0.5, ring=1.4)
    tasto.add(0, 3.9, 'D3', 0.34, swell='dim', rel=0.4)
    for k, p in enumerate(['D3', 'A3', 'D4', 'D3']):
        ost.add(0.5 * k, 0.5, p, 0.42 if k in (0, 3) else 0.3, ring=0.12)
    return s


# Second fix round (critic: the E/Bb colour bordered on horror): bars 3-4 are C | F instead of Gm | Am, so the
# trombones' return (E G | F) sits on chord tones (no G minor sixth, no F rubbing on the cellos' E), and the cellos'
# neighbour note is the chord's third instead of the minor sixth (the low A-Bb semitone shudder is gone). The
# lowered note Bb stays (the Bb bars and the trombones' stroke): dark, but on firm triads.
FIN_HARM = ['Dm', 'Bb', 'C', 'F', 'Dm', 'Bb', 'C', 'Dm']
FIN_DEG = {'Dm': 1, 'Bb': 6, 'Gm': 4, 'Am': 5, 'C': 7, 'F': 3}
# timpani (A2-D3 region; the lowest CC0 drum is E2): the downbeat and the "and" of 2 on chord tones
FIN_TIMP = {'Dm': ('D3', 'A2'), 'Bb': ('D3', 'F2'), 'C': ('G2', 'C3'), 'F': ('C3', 'F2')}
# the fencer's step in sixteenths, 3+3+2 | 3+3+2: two strokes and a breath in each 3, one stroke in each 2
STEP16 = [0, 1, 3, 4, 6, 8, 9, 11, 12, 14]
GROUP_STARTS = (0, 3, 6, 8, 11, 14)


def layer_final():
    """The Ward goes out (D aeolian). More intense, not more masking: the density lives below 400 Hz (cellos in an
    uneven 3+3+2 sixteenth step with rests, contrabass, timpani); the violas only mark the step in eighths, dark;
    the frame drum two strokes a bar; the trombones' slow stroke covered and dark (cup-mute colour by EQ). The
    floor-drop hit is not in the loop: it is the file's entry bar (final_hit(); battle.py builds bar 1 + loop)."""
    s = Score('Courtyard final test: the Ward goes out', BPM, 4, 8, seed=104)
    cs = s.part('cello_spic', 'cello_spic', 'pulse', pan=0.35, level=-4.3, send=0.2,
                eq=((2000, -5.0, 0.7),))
    vs = s.part('viola_spic', 'viola_spic', 'pulse', pan=-0.35, level=-7.5, send=0.2, lp=3000)
    # trombone: VSCO OldTrombone (every whole tone F2-G4, 5 layers, 3 round-robins); the octave below on the tuba
    # (the trombone has nothing recorded near D2)
    tb = s.part('trombones', 'otbn_sus', 'motif', pan=-0.15, level=-0.6, width=0.5, send=0.3,
                eq=((2200, -6.0, 0.7),))
    tb2 = s.part('bass_trombone', 'tuba_sus', 'motif', pan=0.1, level=-0.4, width=0.5, send=0.3)
    timp = s.part('timpani', 'timpani', 'low', pan=-0.1, level=1.9, width=0.6, send=0.25, lp=3000, tight=0.3)
    bs = s.part('bass_spic', 'bass_spic', 'low', pan=0.15, level=4, send=0.15)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.05, level=2.6, width=0.5, send=0.15, lp=5000)
    roots1 = {'Dm': 'D2', 'Bb': 'Bb1', 'Gm': 'G1', 'Am': 'A1', 'C': 'C2', 'F': 'F1'}   # D2: the solo bass has no D1
    for i, c in enumerate(FIN_HARM):
        b = i + 1
        dg = FIN_DEG[c]
        pat = [dg, dg + 4, dg, dg + 4, dg, dg + 4, dg + 2, dg + 4]       # D A D A D A F A, by degree
        base = AEO.deg(dg, -1)
        shift = -12 if base > m('D3') else 0                              # keep the cellos' root in C3-D3 ... G2
        for k in STEP16:
            p = AEO.deg(pat[k % 8], -1) + shift
            acc = k in GROUP_STARTS
            cs.add(bar(b) + 0.25 * k, 0.25, p, 0.68 if acc else 0.44)
            if k in (0, 6, 8, 14):
                vs.add(bar(b) + 0.25 * k, 0.5, p + 12, 0.5 if k in (0, 8) else 0.4)
        r1 = roots1[c]
        for o in (0, 1.5, 3.0):
            bs.add(bar(b, 1 + o), 0.5, r1, 0.7 if o == 0 else 0.55, grid=(o == 0))
        # timpani tuned F2 - D3 on chord tones (the lowest recorded CC0 drum is E2: no D2 stroke without shifting)
        t1, t2 = FIN_TIMP[c]
        timp.add(bar(b), 0.5, t1, 0.62, grid=True, ring=0.5)
        timp.add(bar(b, 2.5), 0.5, t2, 0.45, ring=0.4)
        if b % 2 == 0:
            timp.add(bar(b, 4), 0.5, 'D3', 0.46, ring=0.35)
        drum.add(bar(b), 0.5, 'Hit:L', 0.64, grid=True)
        drum.add(bar(b, 2.5), 0.5, 'HitMuted:L', 0.48)
    # trombones: the stroke in augmentation, then the return, twice; bass trombone an octave below
    tl = [('D3', 2), ('A3', 2), ('Bb3', 3), ('A3', 1), ('E3', 2), ('G3', 2), ('F3', 4),
          ('D3', 2), ('A3', 2), ('Bb3', 3), ('A3', 1), ('F3', 2), ('E3', 2), ('D3', 4)]
    t = 0.0
    notes = []
    for p, d in tl:
        notes.append((t, d, m(p)))
        t += d
    line(tb, notes, base=0.56, span=0.22, gap=0.08)
    line(tb2, [(a, b_, p - 12) for a, b_, p in notes], base=0.52, span=0.2, gap=0.08)
    return s


def final_hit():
    """The floor drops: once, on the final test's first downbeat (the file's entry bar, never in the loop)."""
    s = Score('Courtyard final test: the floor drops', BPM, 4, 1, seed=107)
    hit = s.part('floor_hit', 'mbass_pizz', 'low', pan=0.0, level=2.1, send=0.3)   # Meatbass: reaches D1
    hit.add(0, 2, 'D1', 0.9, grid=True, ring=1.4)
    return s


def sting_win():
    s = Score('Courtyard win sting', BPM, 4, 3, seed=105)
    harp = s.part('harp', 'harp', 'motif', pan=0.25, level=2.2, send=0.4)
    dul = s.part('dulcimer', 'strumstick', 'motif', pan=-0.3, level=0.6, send=0.35)
    roll = s.part('dulcimer_roll', 'strumstick', 'colour', pan=-0.1, level=0.2, width=0.6, send=0.4)
    cel = s.part('cellos', 'cello_sus', 'low', pan=0.3, level=6.8, send=0.35)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.1, level=5.5, send=0.3)
    hn = s.part('horn', 'horn_sus', 'colour', pan=-0.4, level=1.8, send=0.45)
    fl = [('A3', 0.25), ('C4', 0.25), ('D4', 0.5), ('A4', 0.5)]
    t = 0.0
    for p, d in fl:
        harp.add(t, d, p, 0.6)
        dul.add(t, d, p, 0.55, ring=0.4)
        t += d
    # B4 lands with the open chord D-A-E-B: the harp keeps only the low notes; the roll is the dulcimer's
    for k, p in enumerate(['D2', 'A2']):
        harp.add(t + 0.04 * k, 4, p, 0.62)
    for k, p in enumerate(['E3', 'B3', 'D4', 'A4', 'B4']):
        roll.add(t + 0.07 * k, 3, p, 0.6 - 0.03 * k, ring=2.2)
    dul.add(t, 2, 'B4', 0.6, ring=1.8)
    for p in ('D3', 'A3'):
        cel.add(t, 4.2, p, 0.55, swell='dim', rel=0.9)
    hn.add(t, 4.2, 'E3', 0.42, swell='dim', rel=0.8)   # E3: the CC0 horn has no E4 within 2 semitones
    hn.add(t, 4.2, 'B3', 0.4, swell='dim', rel=0.8)
    bp.add(t, 2, 'D2', 0.65, ring=2.5)
    return s


def sting_lose():
    s = Score('Courtyard lose sting', BPM, 4, 3, seed=106)
    cel = s.part('cello', 'cello_sus', 'motif', pan=0.25, level=3.2, send=0.35)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.2, level=4.5, send=0.35)
    tb = s.part('trombone', 'tbn_sus', 'low', pan=-0.1, level=7.3, send=0.35)
    low = s.part('cellos_low', 'cello_sus', 'low', pan=0.3, level=8.3, send=0.35)
    bp = s.part('bass', 'mbass_arco', 'low', pan=0.1, level=9.6, send=0.35)   # Meatbass arco: reaches D1
    mel = [('A3', 0.25), ('C4', 0.25), ('D4', 0.5), ('A4', 0.5), ('Bb4', 0.75), ('G4', 0.5), ('F4', 0.75), ('E4', 1.0)]
    t = 0.0
    notes = []
    for p, d in mel:
        notes.append((t, d, m(p)))
        t += d
    line(cel, notes, base=0.55, span=0.15)
    line(bsn, [(a, d, p - 24) for a, d, p in notes], base=0.45, span=0.1)   # the bassoon's bottom (no E3)
    # the dark chord: D-A-Bb, low, pp; held 2 s and let go over 1.5 s (a natural decay, not a cut)
    for p in ('D2', 'A2', 'Bb2'):
        low.add(t, 4.2, p, 0.4, swell='dim', rel=1.5)
    tb.add(t, 4.2, 'D2', 0.35, swell='dim', rel=1.3)
    bp.add(t, 4.2, 'D1', 0.35, swell='dim', rel=1.5)
    return s


LAYER_FNS = dict(a=layer_a, b=layer_b, prefinal=layer_prefinal, final=layer_final, win=sting_win, lose=sting_lose)
ENTRY = dict(final=final_hit)
