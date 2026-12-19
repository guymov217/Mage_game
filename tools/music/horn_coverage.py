#!/usr/bin/env python3
"""Horn coverage over the theme's climax (A3, bars 29-36): which recording plays each note, how far it is shifted, and
whether the source (instrument / library and dynamic layer) changes inside a slurred phrase.

Each horn part is rendered alone through the real sampler (omusic.render.render_part, humanized as in the build),
and every note's choice is read back from Bank.log. Variants (fifth round: the score has the first horn at pitch
and a second horn in the tenor octave, both on the Iowa horn):
  at_pitch_iowa   the first horn as built: the climax line at pitch (D4-D5, with the violins) on ihorn_sus
  8vb_iowa        the second horn as built: the tenor octave (D3-D4, with the cellos) on ihorn_sus
  8vb_vsco        the tenor octave on the VSCO 2 CE horn (horn_sus): the fourth round's render
  at_pitch_vsco   the line at pitch on the VSCO horn: the C4-D5 gap (cap violations expected)
Limits checked: largest shift <= 1 semitone, no source flip inside a phrase.

Then a static table for the other new sets: every note of every score (theme main + tail, both battle sets, all
layers and stings) that an instrument plays now, against the nearest recording of a candidate (any layer): largest
shift and notes over 1 and 2 semitones (bassoon_sus -> ibassoon_sus for the E3s; the basses -> sbass_arco/pizz).

    ORDAN_CC0_SAMPLES=... python3 tools/music/horn_coverage.py [out.json]
"""
import json
import os
import sys
from dataclasses import replace

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from omusic.notes import name  # noqa: E402
from omusic.render import Bank, render_part, _phrases, SR  # noqa: E402
from omusic.score import humanize  # noqa: E402
from score import courtyard, library, theme  # noqa: E402

A3 = (theme.bar(29), theme.bar(37))


def variant(score, part_name, inst, up=0):
    horns = next(p for p in score.parts if p.name == part_name)
    notes = [replace(n, p=n.p + up) for n in horns.notes if A3[0] <= n.t < A3[1]]
    return replace(horns, inst=inst, notes=notes)


def measure(bank, score, part):
    bank.log.clear()
    bank.violations.clear()
    bank.reset('coverage')
    hp = humanize(replace(score, parts=[part]))[0]
    total = int((score.bars * score.beats_per_bar * score.spb + 3) * SR)
    render_part(bank, hp, score.time_s, total, np.random.default_rng(0))
    log = [e for e in bank.log if 'path' in e]
    phrases = _phrases(sorted(hp.notes, key=lambda n: n.t), score.time_s, 0.0)
    out = dict(inst=part.inst, notes=len(log), phrases=len(phrases), range=f'{name(min(e["p"] for e in log))}-'
               f'{name(max(e["p"] for e in log))}')
    sh = np.abs([e['shift'] for e in log])
    out['max_shift_st'] = round(float(sh.max()), 3)
    out['shift_hist'] = {'<=0.25': int((sh <= 0.25).sum()), '0.25-0.5': int(((sh > 0.25) & (sh <= 0.5)).sum()),
                         '0.5-1': int(((sh > 0.5) & (sh <= 1.0)).sum()), '1-2': int(((sh > 1) & (sh <= 2)).sum()),
                         '>2': int((sh > 2).sum())}
    out['cap_violations'] = len(bank.violations)
    # one phrase = the log entries whose times fall inside it
    flips, per = 0, []
    t_of = {round(score.time_s(n.t), 3): i for i, ph in enumerate(phrases) for n in ph}
    groups = {}
    for e in log:
        k = min(t_of, key=lambda t: abs(t - e['t']))
        groups.setdefault(t_of[k], []).append(e)
    for i, es in sorted(groups.items()):
        srcs = {(e['inst'], os.path.dirname(e['path'])) for e in es}
        layers = {e['layer'] for e in es}
        flip = len(srcs) > 1 or len(layers) > 1
        flips += flip
        per.append(dict(phrase=i + 1, notes=len(es), pitches=' '.join(name(e['p']) for e in es),
                        layers=sorted(layers), sources=sorted(f'{a}:{b}' for a, b in srcs), flip=flip,
                        max_shift=round(max(abs(e['shift']) for e in es), 3),
                        files=' '.join(os.path.basename(e['path']) for e in es),
                        dyn_db=f'{min(e["target"] for e in es):.1f}..{max(e["target"] for e in es):.1f}'))
    out['phrases_with_flip'] = flips
    out['per_phrase'] = per
    out['pass'] = bool(out['max_shift_st'] <= 1.0 and flips == 0 and not bank.violations)
    return out


SWAPS = [('bassoon_sus', 'ibassoon_sus'), ('horn_sus', 'ihorn_sus'), ('bass_sus', 'sbass_arco'),
         ('mbass_arco', 'sbass_arco'), ('bass_pizz', 'sbass_pizz'), ('mbass_pizz', 'sbass_pizz')]


def all_scores():
    yield 'theme main', theme.main()
    yield 'theme tail', theme.tail()
    for mod in (courtyard, library):
        for layer, fn in mod.LAYER_FNS.items():
            yield f'{mod.__name__.split(".")[-1]} {layer}', fn()


def swap_table(bank):
    scores = list(all_scores())
    out = {}
    for a, b in SWAPS:
        rec = {}
        for inst in (a, b):
            rec[inst] = sorted(bank.groups(inst))
        rows = []
        for label, sc in scores:
            for part in sc.parts:
                if part.inst != a:
                    continue
                for n in part.notes:
                    for inst in (a, b):
                        k = min(rec[inst], key=lambda k: abs(k - n.p))
                        rows.append((inst, label, part.name, n.p, abs(k - n.p)))
        r = {}
        for inst in (a, b):
            sh = np.array([x[4] for x in rows if x[0] == inst])
            if not len(sh):
                continue
            worst = max((x for x in rows if x[0] == inst), key=lambda x: x[4])
            r[inst] = dict(notes=len(sh), max_shift=round(float(sh.max()), 2), over_1=int((sh > 1.0).sum()),
                           over_2=int((sh > 2.0).sum()), worst=f'{name(worst[3])} in {worst[1]} ({worst[2]})')
        out[f'{a}->{b}'] = r
        for inst, v in r.items():
            print(f'  {a:12s} notes as {inst:13s}: {v}')
    return out


def main():
    score = theme.main()
    bank = Bank()
    res = {}
    for key, pname, inst in [('at_pitch_iowa', 'horns', 'ihorn_sus'), ('8vb_iowa', 'horns_low', 'ihorn_sus'),
                             ('8vb_vsco', 'horns_low', 'horn_sus'), ('at_pitch_vsco', 'horns', 'horn_sus')]:
        r = measure(bank, score, variant(score, pname, inst))
        res[key] = r
        print(f'{key:14s} {r["inst"]:10s} {r["range"]:8s} notes {r["notes"]:3d} phrases {r["phrases"]:2d}  max shift '
              f'{r["max_shift_st"]:5.2f} st  {r["shift_hist"]}  cap violations {r["cap_violations"]}  phrases with a '
              f'source/layer flip {r["phrases_with_flip"]}  {"PASS" if r["pass"] else "FAIL"}')
        for ph in r['per_phrase']:
            print(f'    phrase {ph["phrase"]}: {ph["pitches"]}  layers {ph["layers"]}  max {ph["max_shift"]} st'
                  f'  dynamic {ph["dyn_db"]} dB'
                  f'{"  FLIP " + str(ph["sources"]) if ph["flip"] else ""}')
    print('every note the scores give an instrument, on the candidate set (nearest recording, any layer):')
    res['swaps'] = swap_table(bank)
    if len(sys.argv) > 1:
        json.dump(res, open(sys.argv[1], 'w'), indent=1)


if __name__ == '__main__':
    main()
