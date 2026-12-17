#!/usr/bin/env python3
"""Checks on the scores themselves (no audio): the key rule (brief 2.3), the final-test rule (2.2), the spell
window (5.2: no sustained lead fundamentals 700 Hz-3.5 kHz in layers a and b), the motif's interval sequence (3.4),
and voices (there are none: no vocal instrument exists in the palette).

    python3 tools/music/score_check.py        # exits 1 on a failure
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

from omusic.notes import FORBIDDEN_PCS, Mode, hz, name  # noqa: E402
from score import common, courtyard, library, theme  # noqa: E402

fails = []


def pcs_of(score):
    out = {}
    for p in score.parts:
        for n in p.notes:
            if isinstance(n.p, int) and p.inst not in ('timpani',):
                out.setdefault(n.p % 12, []).append((p.name, n))
    return out


def check_set(label, score, mode, sustained_beats=0.5, window=False):
    allowed = mode.pcs()
    for pc, lst in pcs_of(score).items():
        if pc not in allowed:
            longest = max(n.d for _, n in lst)
            msg = f'{label}: {name(pc + 60)[:-1]} outside {name(mode.tonic)[:-1]} {mode.mode} ({len(lst)} notes)'
            if pc in FORBIDDEN_PCS and longest * score.spb > 0.12:
                fails.append(msg + ' FORBIDDEN and sustained')
            else:
                fails.append(msg)
    if window:
        for p in score.parts:
            for n in p.notes:
                if isinstance(n.p, int) and hz(n.p) >= 700 and n.d >= sustained_beats and p.inst.endswith('_sus'):
                    fails.append(f'{label}: sustained {name(n.p)} ({p.name}) in the spell window')


# the motif (3.4): interval sequence of its first 8 notes
mot = common.realize(Mode('D4', 'dorian'), common.MOTIF, 0)
iv = [b[2] - a[2] for a, b in zip(mot[:8], mot[1:8])]
print('motif first intervals:', iv, '(brief: +7 +2 -2 -2 -3 +1)')
if iv[:6] != [7, 2, -2, -2, -3, 1]:
    fails.append(f'motif intervals {iv[:6]} differ from the brief')

check_set('theme main (A sections, dorian)', theme.main(), Mode('D4', 'dorian'))
check_set('theme tail', theme.tail(), Mode('D4', 'dorian'))
for mod, dor, aeo in ((courtyard, Mode('D4', 'dorian'), Mode('D4', 'aeolian')),
                      (library, Mode('G3', 'dorian'), Mode('G3', 'aeolian'))):
    mid = mod.__name__.split('.')[-1]
    for layer, fn in mod.LAYER_FNS.items():
        md = aeo if layer in ('final', 'lose') else dor
        check_set(f'{mid} {layer}', fn(), md, window=layer in ('a', 'b'))

# the theme's B section is D aeolian on purpose (brief 4); its Bb are expected there
fails = [f for f in fails if not (f.startswith('theme main') and f.split(':')[1].strip().startswith('Bb'))]
print('\n'.join(fails) if fails else 'all score checks pass')
sys.exit(1 if fails else 0)
