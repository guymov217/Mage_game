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
LAYERS = dict(a=8, b=8, final=8)
ROUND = dict(b_bar=9, prefinal_bar=32, final_bar=33, end_bar=49)   # 90 s = bar 49's downbeat
MODE_NAMES = dict(a='D dorian', b='D dorian', prefinal='D dorian', final='D aeolian', win='D dorian', lose='D aeolian')
RT60 = 0.75

MOTIF_HARM = [[(0, 'Dm6')], [(0, 'Csus4'), (2, 'C')], [(0, 'Dm')], [(0, 'F')],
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
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=-7.5, send=0.2)
    cp = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.35, level=-5, send=0.2)
    ost = s.part('ostinato', 'strumstick', 'pulse', pan=-0.3, level=1, width=0.5, send=0.25, lp=2600)
    pad = s.part('cello_tasto', 'cello_sus', 'low', pan=0.3, level=-2.5, send=0.3, lp=800)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.15, level=-3, width=0.4, send=0.3)
    rec = s.part('bass_recorder', 'brec_sus', 'motif', pan=0.1, level=-9, width=0.4, send=0.35)
    tops = {1: ('D4', 'E4'), 2: ('D4', 'E4'), 3: ('D4', 'E4'), 4: ('D4', 'E4'),
            5: ('C4', 'E4'), 6: ('C4', 'E4'), 7: ('B3', 'D4'), 8: ('D4', 'E4')}
    for b in range(1, 9):
        rest = b in (4, 8)                      # the parry rest: beats 3-4 empty except the pizz on beat 1
        bp.add(bar(b), 1.5, 'D2', 0.62, grid=True, ring=0.5 if rest else None)
        cp.add(bar(b), 1.5, 'D3', 0.5, ring=0.5 if rest else None)
        if not rest:
            bp.add(bar(b, 2.5), 1.5, 'D2', 0.5)
            bp.add(bar(b, 4), 1.0, 'A1', 0.55)
            cp.add(bar(b, 2.5), 1.5, 'D3', 0.4)
            cp.add(bar(b, 4), 1.0, 'A2', 0.45)
        x, y = tops[b]
        pat = ['D3', 'A3', x, 'D3', 'A3', y, 'D3', 'A3']
        for k, p in enumerate(pat[:4] if rest else pat):
            ost.add(bar(b) + 0.5 * k, 0.5, p, 0.42 if k in (0, 3, 6) else 0.3, ring=0.12)
    # a quiet open fifth under bars 1-3 and 5-7 (stops for the rests)
    for b0 in (1, 5):
        pad.add(bar(b0), 10, 'D3', 0.3, swell='swell')
        pad.add(bar(b0), 10, 'A3', 0.25, swell='swell')
    # the stroke in augmentation (bars 5-6), then the return (7-8) left open on F before the rest
    aug = realize(DOR, STROKE, bar(5), scale=2) + realize(DOR, [(4, 2), (2, 2), (3, 2)], bar(7), scale=2)
    aug = [(t, d, p) for t, d, p in aug]
    line(bsn, aug, base=0.5, span=0.2)
    line(rec, aug, base=0.45, span=0.2)
    return s


def layer_b():
    s = Score('Courtyard B: the exchange', BPM, 4, 8, seed=102)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.05, level=-1, width=0.5, send=0.15, lp=6500)
    vsp = s.part('viola_spic', 'viola_spic', 'pulse', pan=-0.35, level=-3, send=0.2, lp=5000)
    cel = s.part('cellos', 'cello_sus', 'motif', pan=0.3, level=10, width=0.6, send=0.25, lp=6000)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.2, level=-2, width=0.4, send=0.25)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=-8, send=0.2)
    hn = s.part('horn', 'horn_sus', 'colour', pan=-0.45, level=4, width=0.5, send=0.4)
    h = harm(1)
    for t, d, c in h:
        r, f = VSP[c]
        for k in range(int(round(d * 2))):
            tt = t + 0.5 * k
            pos = int(round((tt % 4) * 2))
            if tt >= bar(8, 4):                 # the parry rest: beat 4 of bar 8
                break
            vsp.add(tt, 0.5, r if pos % 2 == 0 else f, 0.62 if pos in (0, 3, 6) else 0.4)
        for o in (0, 1.5, 3.0):
            if o < d and t + o < bar(8, 4):
                bp.add(t + o, 1.0, ROOT2[c] if o != 3.0 else m(ROOT2[c]) - 5, 0.6 if o == 0 else 0.48,
                       grid=(o == 0), ring=0.25 if t + o >= bar(8) else 0.7)
    for b in range(1, 9):
        last = b == 8
        drum.add(bar(b), 0.5, 'Hit:L', 0.7, grid=True)
        drum.add(bar(b, 2.5), 0.5, 'Hit:S', 0.52)
        if not last:
            drum.add(bar(b, 4), 0.5, 'HitMuted:L', 0.58)
            drum.add(bar(b, 4.5), 0.5, 'Hand:S', 0.22)
    mot = realize(DOR, MOTIF, bar(1), octave=-1)
    mot[-1] = (mot[-1][0], 1.0, mot[-1][2])     # the last D shortened: beat 4 of bar 8 rests
    line(cel, mot, base=0.6, span=0.25)
    counter = [('A3', 2), ('G3', 1), ('F3', 1), ('E3', 2), ('G3', 2), ('F3', 2), ('E3', 1), ('D3', 1),
               ('F3', 2), ('A3', 2), ('G3', 2), ('A3', 1), ('B3', 1), ('A3', 2), ('E3', 2),
               ('B3', 2), ('G3', 2), ('E3', 1), ('G3', 1), ('A3', 1)]
    t = 0.0
    cn = []
    for p, d in counter:
        cn.append((t, d, m(p)))
        t += d
    line(bsn, cn, base=0.5, span=0.2)
    hn.add(bar(4, 3), 2, 'A2', 0.35, swell='arch')
    hn.add(bar(4, 4), 1, 'D3', 0.35, legato=True)
    hn.add(bar(8, 1), 2, 'A2', 0.35, swell='arch')
    hn.add(bar(8, 3), 1, 'D3', 0.35, legato=True)
    return parry(s, 8, 4)


def layer_prefinal():
    s = Score('Courtyard pre-final bar', BPM, 4, 1, seed=103)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.15, level=-7.5, send=0.2)
    cp = s.part('cello_pizz', 'cello_pizz', 'low', pan=0.35, level=-5, send=0.2)
    ost = s.part('ostinato', 'strumstick', 'pulse', pan=-0.3, level=1, width=0.5, send=0.25, lp=2600)
    bp.add(0, 1, 'D2', 0.6, grid=True, ring=1.4)
    cp.add(0, 1, 'D3', 0.5, ring=1.4)
    for k, p in enumerate(['D3', 'A3', 'D4', 'D3']):
        ost.add(0.5 * k, 0.5, p, 0.42 if k in (0, 3) else 0.3, ring=0.12)
    return s


FIN_HARM = ['Dm', 'Bb', 'Gm', 'Am', 'Dm', 'Bb', 'C', 'Dm']
FIN_DEG = {'Dm': 1, 'Bb': 6, 'Gm': 4, 'Am': 5, 'C': 7}


def layer_final():
    s = Score('Courtyard final test: the Ward goes out', BPM, 4, 8, seed=104)
    cs = s.part('cello_spic', 'cello_spic', 'pulse', pan=0.35, level=-5, send=0.2, lp=5000)
    vs = s.part('viola_spic', 'viola_spic', 'pulse', pan=-0.35, level=-4, send=0.2, lp=4500)
    tb = s.part('trombones', 'tbn_sus', 'motif', pan=-0.15, level=-1.5, width=0.5, send=0.3)
    tb2 = s.part('bass_trombone', 'tbn_sus', 'motif', pan=0.1, level=-0.5, width=0.5, send=0.3)
    timp = s.part('timpani', 'timpani', 'low', pan=-0.1, level=9, width=0.6, send=0.25, lp=3500, tight=0.3)
    bs = s.part('bass_spic', 'bass_spic', 'low', pan=0.15, level=-1, send=0.15)
    drum = s.part('frame_drum', 'frame_drum', 'pulse', pan=0.05, level=-1.5, width=0.5, send=0.15, lp=6500)
    hit = s.part('floor_hit', 'bass_pizz', 'low', pan=0.0, level=-4, send=0.3)
    roots1 = {'Dm': 'D1', 'Bb': 'Bb1', 'Gm': 'G1', 'Am': 'A1', 'C': 'C2'}
    for i, c in enumerate(FIN_HARM):
        b = i + 1
        dg = FIN_DEG[c]
        pat = [dg, dg + 4, dg, dg + 4, dg, dg + 4, dg + 5, dg + 4]       # D A D A D A Bb A, by degree
        base = AEO.deg(dg, -1)
        shift = -12 if base > m('D3') else 0                              # keep the cellos' root in C3-D3 ... G2
        for k in range(16):
            p = AEO.deg(pat[k % 8], -1) + shift
            acc = k % 8 in (0, 3, 6)  # the step inside each half bar
            cs.add(bar(b) + 0.25 * k, 0.25, p, 0.66 if acc else 0.46)
            vs.add(bar(b) + 0.25 * k, 0.25, p + 12, 0.55 if acc else 0.38)
        r1 = roots1[c]
        for o in (0, 1.5, 3.0):
            bs.add(bar(b, 1 + o), 0.5, r1, 0.7 if o == 0 else 0.55, grid=(o == 0))
        timp.add(bar(b), 0.5, 'D2' if c in ('Dm', 'Bb', 'Gm') else 'A2', 0.62, grid=True, ring=0.5)
        timp.add(bar(b, 2.5), 0.5, 'A2' if c != 'Am' else 'D2', 0.45, ring=0.4)
        timp.add(bar(b, 4), 0.5, 'D2', 0.5, ring=0.4)
        drum.add(bar(b), 0.5, 'Hit:L', 0.66, grid=True)
        drum.add(bar(b, 2.5), 0.5, 'HitMuted:L', 0.5)
        drum.add(bar(b, 4), 0.5, 'Hit:S', 0.55)
    hit.add(0, 2, 'D1', 0.9, grid=True, ring=1.5)
    # trombones: the stroke in augmentation, then the return, twice; bass trombone an octave below
    tl = [('D3', 2), ('A3', 2), ('Bb3', 3), ('A3', 1), ('G3', 2), ('D3', 2), ('E3', 4),
          ('D3', 2), ('A3', 2), ('Bb3', 3), ('A3', 1), ('G3', 2), ('E3', 2), ('D3', 4)]
    t = 0.0
    notes = []
    for p, d in tl:
        notes.append((t, d, m(p)))
        t += d
    line(tb, notes, base=0.6, span=0.25, gap=0.08)
    line(tb2, [(a, b_, p - 12) for a, b_, p in notes], base=0.55, span=0.2, gap=0.08)
    return s


def sting_win():
    s = Score('Courtyard win sting', BPM, 4, 3, seed=105)
    harp = s.part('harp', 'harp', 'motif', pan=0.25, level=-6, send=0.4)
    dul = s.part('dulcimer', 'strumstick', 'motif', pan=-0.3, level=-6, send=0.35)
    cel = s.part('cellos', 'cello_sus', 'low', pan=0.3, level=10.5, send=0.35)
    bp = s.part('bass_pizz', 'bass_pizz', 'low', pan=0.1, level=-3, send=0.3)
    hn = s.part('horn', 'horn_sus', 'colour', pan=-0.4, level=-1, send=0.45)
    fl = [('A3', 0.25), ('C4', 0.25), ('D4', 0.5), ('A4', 0.5)]
    t = 0.0
    for p, d in fl:
        harp.add(t, d, p, 0.6)
        dul.add(t, d, p, 0.55, ring=0.4)
        t += d
    # B4 lands with the open chord D-A-E-B
    for k, p in enumerate(['D2', 'A2', 'E3', 'B3', 'D4', 'A4', 'B4']):
        harp.add(t + 0.04 * k, 4, p, 0.62)
    dul.add(t, 2, 'B4', 0.6, ring=1.5)
    for p in ('D3', 'A3'):
        cel.add(t, 4.2, p, 0.55, swell='dim')
    hn.add(t, 4.2, 'E4', 0.42, swell='dim')
    hn.add(t, 4.2, 'B3', 0.4, swell='dim')
    bp.add(t, 2, 'D2', 0.65, ring=2.5)
    return s


def sting_lose():
    s = Score('Courtyard lose sting', BPM, 4, 3, seed=106)
    cel = s.part('cello', 'cello_sus', 'motif', pan=0.25, level=10, send=0.35)
    bsn = s.part('bassoon', 'bassoon_sus', 'motif', pan=-0.2, level=-3.3, send=0.35)
    tb = s.part('trombone', 'tbn_sus', 'low', pan=-0.1, level=4.5, send=0.35)
    low = s.part('cellos_low', 'cello_sus', 'low', pan=0.3, level=7, send=0.35)
    bp = s.part('bass', 'bass_sus', 'low', pan=0.1, level=9, send=0.35)
    mel = [('A3', 0.25), ('C4', 0.25), ('D4', 0.5), ('A4', 0.5), ('Bb4', 0.75), ('G4', 0.5), ('F4', 0.75), ('E4', 1.0)]
    t = 0.0
    notes = []
    for p, d in mel:
        notes.append((t, d, m(p)))
        t += d
    line(cel, notes, base=0.55, span=0.15)
    line(bsn, [(a, d, p - 12) for a, d, p in notes], base=0.45, span=0.1)
    # the dark chord: D-A-Bb, low, pp; rings away within 2.5 s
    for p in ('D2', 'A2', 'Bb2'):
        low.add(t, 2.4, p, 0.4, swell='dim')
    tb.add(t, 2.4, 'D2', 0.35, swell='dim')
    bp.add(t, 2.4, 'D1', 0.35, swell='dim')
    return s


LAYER_FNS = dict(a=layer_a, b=layer_b, prefinal=layer_prefinal, final=layer_final, win=sting_win, lose=sting_lose)
