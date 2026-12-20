"""Section rendering: a Score -> per-stem stereo (dry + room, through the stem bus), linear or as a folded loop."""
import numpy as np

from . import mixbus, seating, space
from .render import SR, render_part
from .score import humanize

STEMS = ('low', 'pulse', 'motif', 'colour')
PRE_S = 0.4      # render head room before bar 1: early onsets (speaking time, legato crossfades, players ahead)


def render_section(bank, score, hall, loop=False, tail_s=4.0, pre_s=PRE_S, parts=None, humanized=True,
                   length_s=None, spell_dip_db=0.0, spell_window_db=0.0, bus=True, label=''):
    """{stem: stereo}. Loop: exactly score.bars bars, tails folded onto the head (and early notes onto the end).
    Linear: score.bars bars plus tail_s of ring-out (or length_s seconds if given).
    hall: a space.HALLS key (the room: six stage seats + bloom)."""
    bar_s = score.beats_per_bar * score.spb
    n = int(round(score.bars * bar_s * SR))
    pre = int(round(pre_s * SR))
    total = pre + n + int(tail_s * SR)
    ps = humanize(score) if humanized else score.parts
    bank.reset(label or score.title)
    out = {}
    for st in STEMS:   # one stem at a time (bounded memory); one room for all stems: one hall
        acc = np.zeros((total, 2), np.float32)
        sends = {}
        for part in ps:
            if part.stem != st or (parts and part.name not in parts):
                continue
            rng = np.random.default_rng(_seed(part.name, score.seed))
            ex = {}
            y = render_part(bank, part, score.time_s, total, rng, offset_s=pre_s,
                            min_start_s=0.0 if loop else pre_s, send_out=ex)
            acc += y
            pan, _, row, send = seating.seat(part)
            if 'send' in ex:      # notes with Note.send_db: more of them goes to the room (a parry rest's hall)
                y = y + ex['send']
            if send > 0:
                # the send goes to the seat on the part's side (equal power between the left and right seats)
                a = (pan + 1) * np.pi / 4
                for side, g in (('L', np.cos(a)), ('R', np.sin(a))):
                    k = row + side
                    if k not in sends:
                        sends[k] = np.zeros((total, 2), np.float32)
                    sends[k] += y * (send * g)
            del y, ex
        wet = space.apply(sends, hall) if sends else None
        del sends
        if wet is not None:
            acc += wet
        del wet
        out[st] = acc
    if bank.violations:
        raise SystemExit('notes beyond 2 semitones of any recorded sample (re-voice the score, or give the part an '
                         f'alt player): {bank.violations[:12]}')
    res = {}
    for s, y in out.items():
        if loop:
            z = y[pre:pre + n].copy()
            k = 1
            while pre + k * n < total:   # fold every later chunk of tail onto the head
                seg = y[pre + k * n: pre + (k + 1) * n]
                z[:len(seg)] += seg
                k += 1
            z[n - pre:] += y[:pre]        # early onsets before bar 1 wrap onto the end
            res[s] = z
        else:
            L = int(round(length_s * SR)) if length_s else n + int(tail_s * SR)
            z = y[pre:pre + L]
            if len(z) < L:
                z = np.pad(z, ((0, L - len(z)), (0, 0)))
            res[s] = z
        if bus:
            res[s] = mixbus.process(res[s], s, spell_dip_db, loop=loop, window_db=spell_window_db)
    return res


def _seed(name, seed):
    h = 2166136261
    for c in (name + str(seed)).encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return h


def mix(stems):
    return sum(stems.values())
