#!/usr/bin/env python3
"""Balance helper: each part of a score rendered alone (dry), its loudness (LUFS-I, gated) and peak.

    python3 tools/music/partmeter.py score.theme:main
"""
import importlib
import os
import sys

import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from omusic import master  # noqa: E402
from omusic.render import Bank, render_part, SR  # noqa: E402
from omusic.score import humanize  # noqa: E402

mod, fn = sys.argv[1].split(':')
args = sys.argv[2:]
score = getattr(importlib.import_module(mod), fn)(*args)
bank = Bank()
total = int((score.bars * score.beats_per_bar * score.spb + 3) * SR)
for part in humanize(score):
    y = render_part(bank, part, score.time_s, total, np.random.default_rng(0))
    if not np.any(y):
        continue
    print(f'{part.name:14s} {part.stem:7s} LUFS {master.loudness(y):6.1f}  peak {20*np.log10(np.abs(y).max()):6.1f}')
