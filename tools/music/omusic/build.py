"""Section rendering: a Score -> per-stem stereo (dry + room), linear or as a folded seamless loop."""
import numpy as np

from . import room
from .render import SR, render_part
from .score import humanize

STEMS = ('low', 'pulse', 'motif', 'colour')


def render_section(bank, score, ir, loop=False, tail_s=4.0, pre_s=0.25, parts=None, humanized=True,
                   length_s=None):
    """{stem: stereo}. Loop: exactly score.bars bars, tails folded onto the head (and early notes onto the end).
    Linear: score.bars bars plus tail_s of ring-out (or length_s seconds if given)."""
    bar_s = score.beats_per_bar * score.spb
    n = int(round(score.bars * bar_s * SR))
    pre = int(round(pre_s * SR))
    total = pre + n + int(tail_s * SR)
    ps = humanize(score) if humanized else score.parts
    out = {}
    for st in STEMS:   # one stem at a time (bounded memory); one room for all stems: one hall
        acc = np.zeros((total, 2), np.float32)
        send = np.zeros((total, 2), np.float32)
        for part in ps:
            if part.stem != st or (parts and part.name not in parts):
                continue
            rng = np.random.default_rng(_seed(part.name, score.seed))
            y = render_part(bank, part, score.spb, total, rng, offset_beats=pre_s / score.spb)
            acc += y
            if part.send > 0:
                send += y * part.send
            del y
        if np.any(send):
            acc += room.apply(send, ir)
        del send
        out[st] = acc
    res = {}
    for s, y in out.items():
        if loop:
            z = y[pre:pre + n].copy()
            k = 1
            while pre + k * n < total:   # fold every later chunk of tail onto the head
                seg = y[pre + k * n: pre + (k + 1) * n]
                z[:len(seg)] += seg
                k += 1
            z[n - pre:] += y[:pre]        # early (humanized) notes before bar 1 wrap onto the end
            res[s] = z
        else:
            L = int(round(length_s * SR)) if length_s else n + int(tail_s * SR)
            z = y[pre:pre + L]
            if len(z) < L:
                z = np.pad(z, ((0, L - len(z)), (0, 0)))
            res[s] = z
    return res


def _seed(name, seed):
    h = 2166136261
    for c in (name + str(seed)).encode():
        h = ((h ^ c) * 16777619) & 0xFFFFFFFF
    return h


def mix(stems):
    return sum(stems.values())
