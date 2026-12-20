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
    # fifth round: D. Smolken's double bass (Karoryfer, CC0; 4 takes per note) shares the pizz's round-robin pool
    # (Part.rr_with): the same VSCO file within 2 s on the same pitch went from 10 of 17 repeats to none
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=2.4, send=0.2, rr_with='sbass_pizz')
    cp = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.35, level=4.6, send=0.2)
    # fourth fix round: no low-pass on the plucks (a 2.6 kHz low-pass took their bite: a synth-patch sound); a gentle
    # high shelf keeps them out of the way instead
    ost = s.part('ostinato', 'strumstick', 'pulse', pan=-0.3, level=3, width=0.5, send=0.25,
                 eq=((4000, -3.0, 0.6, 'hs'),))
    pad = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=2.2, send=0.3)
    # fifth round: the Iowa bassoon (every semitone Bb1-D5; VSCO's has 13 notes, the F4 here was 2 st away)
    bsn = s.part('bassoon', 'ibassoon_sus', 'motif', pan=-0.15, level=3.2, width=0.4, send=0.3)
    # the bass recorder 5 dB under the first passes: its augmented stroke (bars 5-7) was the hottest thing in the
    # spell band in layer A (game-fit critic); the bassoon carries the line, the recorder colours it
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.1, level=-0.6, width=0.4, send=0.35)
    tops = {1: ('D4', 'E4'), 2: ('D4', 'E4'), 3: ('D4', 'E4'), 4: ('D4', 'E4'),
            5: ('D4', 'C4'), 6: ('D4', 'E4'), 7: ('B3', 'D4'), 8: ('D4', 'E4')}
    for b in range(1, 9):
        rest = b in (4, 8)                      # the parry rest: beats 3-4 empty except the pizz on beat 1
        # in a rest bar the pizz on beat 1 rings on into the rest (the hall answers; the rest is a breath, not a gap)
        bp.add(bar(b), 1.5, 'D2', 0.62, grid=True)
        cp.add(bar(b), 1.5, 'D3', 0.5)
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
    # a quiet open fifth under bars 1-4 and 5-8, letting go before each parry rest (parry() trims it)
    for b0 in (1, 5):
        pad.add(bar(b0), 13.5, 'D3', 0.3, swell='swell')
        pad.add(bar(b0), 13.0, 'A3', 0.25, swell='swell')
    # the stroke in augmentation (bars 5-6), then the return (7-8) left open on F before the rest
    aug = realize(DOR, STROKE, bar(5), scale=2) + realize(DOR, [(2, 2), (4, 2), (3, 2)], bar(7), scale=2)
    # the return's last F ends before the rest (beat 3 of bar 8)
    aug = [(t, d, p) for t, d, p in aug]
    line(bsn, aug, base=0.5, span=0.2)
    line(rec, aug, base=0.45, span=0.2)
    # third fix round: the parry rests are enforced on every part (the pad and the pizz's ring filled them: 6.0 and
    # 9.5 dB dips against the brief's 10); beats 3-4 of bars 4 and 8 are the room's own decay
    parry(s, 4, 3, beats=2)
    parry(s, 8, 3, beats=2)
    for n in bp.notes:          # the pizz on beat 1 of a rest bar rings on into it (the hall answers the stop)
        if n.t in (bar(4), bar(8)):
            n.ring = 0.5
    return s


# bar 6 beats 3-4: C over the A minor (third fix round: the low E fell below the bass's A and made it a 6/4)
# bar 8 (fourth fix round): C G A, not E G A: the E sat a semitone under the motif's held F over C (the theme's own
# counter-line had this fixed in its bar 20)
COUNTER = [('A3', 2), ('G3', 1), ('F3', 1), ('E3', 2), ('G3', 2), ('F3', 2), ('E3', 1), ('D3', 1),
           ('F3', 2), ('A3', 2), ('G3', 2), ('A3', 1), ('B3', 1), ('A3', 2), ('C4', 2),
           ('B3', 2), ('G3', 2), ('C4', 1), ('G3', 1), ('A3', 1)]


def layer_b():
    """16 bars: B (bars 1-8, the motif in the cellos, bassoon counter-line) and B' (bars 9-16, the voices exchange:
    the motif in the bassoon, the cellos on the counter-line, the horn calls answer the other way), so the 45 s
    of B in a round never repeat verbatim. Parry rests: beat 4 of bar 8 and of bar 16 (the room rings through)."""
    s = Score('Courtyard B: the exchange', BPM, 4, 16, seed=102)
    # lp 5500 (was 6500): the beat-4 muted stroke reached -29 dBFS above 8 kHz (brief: -30)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.05, level=1.3, width=0.5, send=0.15, lp=5500)
    # violas: 3 dB down than the first pass (the spiccato's bite sat in the spell window). Fourth fix round: no
    # low-pass (a shelf instead), and the cello section's spiccato shares the pool (Part.rr_with): D3 and A3, two
    # semitones from any viola recording (median shift 1.88 st), are the cellos' own notes
    vsp = s.part('viola_spic', 'viola_spic', 'pulse', pan=-0.35, level=-6.1, send=0.2, rr_with='cello_spic',
                 eq=((4500, -3.0, 0.6, 'hs'),))
    # cellos: the motif (B); a 4.5 dB presence dip at 2.4 kHz keeps the spells on top (they carried most of B's spell band)
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=4.5, width=0.6, send=0.25, lp=6000,
                 eq=((2400, -4.5, 0.8),))
    # fourth fix round: the counter-line on the clarinet at its written octave (A3-C4, the chalumeau; every note
    # within 2 semitones of a VSCO clarinet recording); the low bassoon (D2-C3) shared the pizz roots' register and
    # read as a second bass
    bsn = s.part('clarinet', 'clarinet_sus', 'motif', pan=-0.2, level=2.0, width=0.4, send=0.3,
                 eq=((2500, -2.0, 0.9),))
    # B': the cellos take the counter-line at its written octave (A3-C4), a player of their own (softer, its
    # 2.3 kHz dipped: an octave up it carried more of the spell band than the motif)
    celc = s.part('cellos_counter', 'cello_sus', 'motif', pan=0.3, level=2.5, width=0.6, send=0.25,
                  eq=((2300, -4.0, 0.8), (6000, -3.0, 0.7, 'hs')))
    # B': the motif passes to the bassoon (D3-D4), as the brief has it. Fifth round: the Iowa bassoon has the
    # motif's E3 (VSCO's has nothing within 2 semitones of it, so the fourth round gave the line to a horn)
    bsn_m = s.part('bassoon_motif', 'ibassoon_sus', 'motif', pan=-0.2, level=0, width=0.4, send=0.25,
                   eq=((2500, -2.0, 0.9),))
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=3.1, send=0.2, rr_with='sbass_pizz')  # 5/27 -> 2/27
    hn = s.part('horn', 'horn_sus', 'colour', pan=-0.45, level=1.3, width=0.5, send=0.4)
    for half in (0, 8):
        h = harm(1 + half)
        rests = (bar(4 + half, 4), bar(8 + half, 4))
        for t, d, c in h:
            r, f = VSP[c]
            for k in range(int(round(d * 2))):
                tt = t + 0.5 * k
                pos = int(round((tt % 4) * 2))
                if any(r0 <= tt < r0 + 1 for r0 in rests):     # the parry rests
                    continue
                vsp.add(tt, 0.5, r if pos % 2 == 0 else f, 0.62 if pos in (0, 3, 6) else 0.4)
            for o in (0, 1.5, 3.0):
                if o < d and not any(r0 <= t + o < r0 + 1 for r0 in rests):
                    bp.add(t + o, 1.0, ROOT2[c] if o != 3.0 else m(ROOT2[c]) - 5, 0.6 if o == 0 else 0.48,
                           grid=(o == 0), ring=0.25 if t + o >= bar(8 + half) else 0.7)
        for b in range(1 + half, 9 + half):
            last = b in (4 + half, 8 + half)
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
    line(bsn, cn, base=0.5, span=0.2, gap=0.06)
    # B': the exchange turned round
    mot2 = realize(DOR, MOTIF, bar(9), octave=-1)
    mot2[-1] = (mot2[-1][0], 1.0, mot2[-1][2])
    line(bsn_m, mot2, base=0.6, span=0.22)
    line(celc, [(a + bar(9), d, p_) for a, d, p_ in cn], base=0.5, span=0.2, gap=0.06)   # the written octave
    hn.add(bar(4, 2), 1, 'A2', 0.35, swell='arch')      # the calls stop before the parry rests (beat 4)
    hn.add(bar(4, 3), 1, 'D3', 0.35, legato=True)
    hn.add(bar(8, 1), 2, 'A2', 0.35, swell='arch')
    hn.add(bar(8, 3), 1, 'D3', 0.35, legato=True)
    hn.add(bar(12, 2), 1, 'D3', 0.33, swell='arch')     # B': the call comes down instead of up
    hn.add(bar(12, 3), 1, 'A2', 0.33, legato=True)
    hn.add(bar(16, 1), 2, 'C3', 0.33, swell='arch')     # C3, not E3: no semitone under the motif's held F3
    hn.add(bar(16, 3), 1, 'D3', 0.33, legato=True)
    # a parry rest in every 4-bar block (brief 9.2): beat 4 of bars 4, 8, 12, 16 (bars 4 and 12 are the motif's
    # half-way breath); the pp low D that sat under the rests is gone (it filled them: 1.3-8.8 dB dips)
    for b0 in (4, 8, 12, 16):
        parry(s, b0, 4)
    return s


def layer_prefinal():
    s = Score('Courtyard pre-final bar', BPM, 4, 1, seed=103)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=1.4, send=0.2)
    cp = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.35, level=-1.6, send=0.2)
    ost = s.part('ostinato', 'strumstick', 'pulse', pan=-0.3, level=2.5, width=0.5, send=0.25,
                 eq=((4000, -3.0, 0.6, 'hs'),))
    # a held breath, not a stop: a pp sul tasto low D under the whole bar, easing away into the downbeat
    tasto = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=1.9, send=0.35)
    bp.add(0, 1, 'D2', 0.6, grid=True, ring=1.4)
    cp.add(0, 1, 'D3', 0.5, ring=1.4)
    tasto.add(0, 3.9, 'D3', 0.34, swell='dim', rel=0.4)
    for k, p in enumerate(['D3', 'A3', 'D4', 'D3']):
        ost.add(0.5 * k, 0.5, p, 0.42 if k in (0, 3) else 0.3, ring=0.12)
    return s


# Third fix round (composition critic): Dm | Bb | C | F was the stock epic minor loop in root position, the bass
# moving roots every bar. Now the harmony moves over the tonic: a D pedal with the bass stepping only to E, F and C
# (D D E F | D D C D): no bIII, no root-position loop. The trombones' line is unchanged and fits: Bb-A over Bb/D, E-G
# over C/E, F over Dm/F, the F-E suspension over root C in bar 7. The lowered Bb stays (dark, on firm chords).
FIN_HARM = ['Dm', 'Bb/D', 'C/E', 'Dm/F', 'Dm', 'Bb/D', 'C', 'Dm']
FIN_BASS = {'Dm': 'D2', 'Bb/D': 'D2', 'C/E': 'E2', 'Dm/F': 'F2', 'C': 'C2'}
# the spiccato step's three notes per chord (low, high, middle), all in D3-C4: no sixteenths below 150 Hz (brief 5.2)
FIN_OST = {'Dm': ('D3', 'A3', 'F3'), 'Bb/D': ('D3', 'Bb3', 'F3'), 'C/E': ('E3', 'C4', 'G3'),
           'Dm/F': ('F3', 'A3', 'D3'), 'C': ('E3', 'G3', 'C4')}
# timpani on chord tones (the lowest recorded CC0 drum is E2): the downbeat and the "and" of 2
FIN_TIMP = {'Dm': ('D3', 'A2'), 'Bb/D': ('D3', 'F2'), 'C/E': ('E2', 'C3'), 'Dm/F': ('F2', 'A2'), 'C': ('C3', 'G2')}
# the fencer's step in sixteenths, 3+3+2 | 3+3+2: two strokes and a breath in each 3, one stroke in each 2
STEP16 = [0, 1, 3, 4, 6, 8, 9, 11, 12, 14]
GROUP_STARTS = (0, 3, 6, 8, 11, 14)
STEP_ACC, STEP_PLAIN, STEP_RING = 0.8, 0.38, 0.08


def layer_final():
    """The Ward goes out (D aeolian). The density lives below 400 Hz: the cello and viola spiccato step in sixteenths
    (3+3+2, hard accents on the group starts, plain strokes soft and short), contrabass spiccato, the low pedal in the
    War Tuba, timpani on chord tones; over it the trombones' slow stroke on the louder layers, a horn in unison under
    them. The floor-drop hit is the file's entry bar (final_hit(); battle.py builds bar 1 + loop)."""
    s = Score('Courtyard final test: the Ward goes out', BPM, 4, 8, seed=104)
    cs = s.part('spic_step', 'cello_spic', 'pulse', pan=0.3, level=-11.0, send=0.18, rr_with='viola_spic')
    # fourth fix round: no low-passes on the spiccato and timpani (a stick or bow attack low-passed at 2.5-3 kHz
    # loses its bite and reads as a synth patch); a gentle shelf where they would be too present
    vs = s.part('viola_spic', 'viola_spic', 'pulse', pan=-0.35, level=-12.5, send=0.2, rr_with='cello_spic',
                eq=((4500, -2.0, 0.6, 'hs'),))
    # the stroke on the horns (heroic and warm: about 10 dB less in the spell band than a trombone at the same
    # loudness), the old trombone (VSCO OldTrombone, every whole tone F2-G4, 5 layers) in unison under them on its
    # forte layer for the edge; velocity chooses the brass's timbre, the fader sets the level
    # the brass's 1.5-3.5 kHz dipped 3 dB per part (game-fit critic: the motif stem was the largest contributor to
    # the spell band in the final; a per-part dip instead of the old mix-wide spell-window EQ)
    tb = s.part('trombones', 'otbn_sus', 'motif', pan=-0.15, level=-17.0, width=0.5, send=0.3,
                eq=((2300, -3.0, 0.8),))
    # fifth round: tried on the Iowa horn (every semitone, max shift 1.1 st against 2.08), but the final's spell
    # masking got worse (hidden 32.5 -> 34.0 %, median gap 4.0 -> 3.2 dB, even with a 3 kHz shelf): its close ff
    # carries more 0.6-4 kHz than the VSCO horn. The VSCO horn stays here
    hn = s.part('horn', 'horn_sus', 'motif', pan=-0.4, level=-7.0, width=0.5, send=0.35, eq=((2300, -3.0, 0.8),))
    # the War Tuba's buzz darkened (its harmonics were the low stem's share of the spell band)
    ped = s.part('tuba_pedal', 'wtuba_sus', 'low', pan=0.05, level=-4.0, width=0.5, send=0.3,
                 eq=((1500, -5.0, 0.7, 'hs'),))
    timp = s.part('timpani', 'timpani', 'low', pan=-0.1, level=1.9, width=0.6, send=0.25, tight=0.3)
    bs = s.part('bass_spic', 'bass_spic', 'low', pan=0.15, level=4, send=0.15)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.05, level=2.6, width=0.5, send=0.15, lp=5000)
    for i, c in enumerate(FIN_HARM):
        b = i + 1
        lo, hi, mid = FIN_OST[c]
        pat = [lo, hi, lo, hi, lo, hi, mid, hi]
        # bar 7 beats 1-2 (fourth fix round): the step and the violas on Csus4 under the brass's held F3, resolving
        # to C with the brass on beat 3 (the E3 under the suspension sounded with it at equal strength)
        sus = ['F3', 'C4', 'F3', 'C4', 'F3', 'C4', 'G3', 'C4'] if c == 'C' else None
        for k in STEP16:
            acc = k in GROUP_STARTS
            v = (STEP_ACC + (0.04 if k in (0, 8) else 0.0)) if acc else STEP_PLAIN
            pk = sus[k % 8] if sus and k < 8 else pat[k % 8]
            cs.add(bar(b) + 0.25 * k, 0.25, pk, v, ring=STEP_RING)
            if k in (0, 6, 8, 14):
                vs.add(bar(b) + 0.25 * k, 0.5, m(pk) + 12, 0.5 if k in (0, 8) else 0.4)
        r1 = FIN_BASS[c]
        for o in (0, 1.5, 3.0):
            bs.add(bar(b, 1 + o), 0.5, r1, 0.7 if o == 0 else 0.55, grid=(o == 0))
        t1, t2 = FIN_TIMP[c]
        timp.add(bar(b), 0.5, t1, 0.62, grid=True, ring=0.5)
        timp.add(bar(b, 2.5), 0.5, t2, 0.45, ring=0.4)
        if b % 2 == 0:
            timp.add(bar(b, 4), 0.5, 'D3', 0.46, ring=0.35)
        drum.add(bar(b), 0.5, 'Hit:L', 0.64, grid=True)
        drum.add(bar(b, 2.5), 0.5, 'HitMuted:L', 0.48)
    # the pedal: D D E F | D D C D, held; the tuba breathes half a beat at each change (fourth fix round: 70 ms
    # gaps were no breath a player could take)
    for b0, nb, p in ((1, 2, 'D2'), (3, 1, 'E2'), (4, 1, 'F2'), (5, 2, 'D2'), (7, 1, 'C2'), (8, 1, 'D2')):
        ped.add(bar(b0), 4 * nb - 0.5, p, 0.55, swell='lean')
    # trombones: the stroke in augmentation, then the return, twice; the horn in unison
    tl = [('D3', 2), ('A3', 2), ('Bb3', 3), ('A3', 1), ('E3', 2), ('G3', 2), ('F3', 4),
          ('D3', 2), ('A3', 2), ('Bb3', 3), ('A3', 1), ('F3', 2), ('E3', 2), ('D3', 4)]
    t = 0.0
    notes = []
    for p, d in tl:
        notes.append((t, d, m(p)))
        t += d
    # breaths (fourth fix round: the brass ran the whole 30 s final unbroken): the trombone breathes a beat at the end
    # of bars 4 and 8; the horn half a beat at the end of bars 2 and 6 (and 8), so the line never drops out
    def breath(ns, ends):
        return [(t_, d_ - ends[round(t_ + d_, 3)] if round(t_ + d_, 3) in ends else d_, p_) for t_, d_, p_ in ns]
    line(tb, breath(notes, {16.0: 1.0, 32.0: 1.0}), base=0.72, span=0.14, gap=0.08)
    line(hn, breath(notes, {8.0: 0.5, 24.0: 0.5, 32.0: 0.5}), base=0.66, span=0.14, gap=0.08)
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
    # B4 lands with the open chord D-A-E-B: the harp keeps only the low notes; the roll is the dulcimer's.
    # Third fix round: held 3 beats (was 4.2) with shorter rings, so it has died (-40 dB) by 6 s (brief 5.1: 3-6 s)
    for k, p in enumerate(['D2', 'A2']):
        harp.add(t + 0.04 * k, 3, p, 0.62, ring=1.6)
    for k, p in enumerate(['E3', 'B3', 'D4', 'A4', 'B4']):
        roll.add(t + 0.07 * k, 2.5, p, 0.6 - 0.03 * k, ring=1.5)
    dul.add(t, 2, 'B4', 0.6, ring=1.3)
    for p in ('D3', 'A3'):
        cel.add(t, 3.0, p, 0.55, swell='dim', rel=0.7)
    hn.add(t, 3.0, 'E3', 0.42, swell='dim', rel=0.6)   # E3: the CC0 horn has no E4 within 2 semitones
    hn.add(t, 3.0, 'B3', 0.4, swell='dim', rel=0.6)
    bp.add(t, 2, 'D2', 0.65, ring=1.6)
    return s


def sting_lose():
    s = Score('Courtyard lose sting', BPM, 4, 3, seed=106)
    cel = s.part('cello', 'cello_sus', 'motif', pan=0.25, level=3.2, send=0.35)
    bsn = s.part('bassoon', 'ibassoon_sus', 'motif', pan=-0.2, level=4.5, send=0.35)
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
    # an octave under the cello (A2-E3; fifth round: the Iowa bassoon has the E3, the fourth round put the line two
    # octaves down for VSCO's)
    line(bsn, [(a, d, p - 12) for a, d, p in notes], base=0.45, span=0.1)
    # the dark chord: D-A-Bb, low, pp; held 2 s and let go over 1.5 s (a natural decay, not a cut)
    for p in ('D2', 'A2', 'Bb2'):
        low.add(t, 4.2, p, 0.4, swell='dim', rel=1.5)
    tb.add(t, 4.2, 'D2', 0.35, swell='dim', rel=1.3)
    bp.add(t, 4.2, 'D1', 0.35, swell='dim', rel=1.5)
    return s


LAYER_FNS = dict(a=layer_a, b=layer_b, prefinal=layer_prefinal, final=layer_final, win=sting_win, lose=sting_lose)
ENTRY = dict(final=final_hit)
