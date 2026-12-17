"""The stem buses (low, pulse, motif, colour): EQ, mono lows, gentle glue compression.

Per bus, after its room return is added:
- high-pass 30 Hz;
- low-mid clean-up where stacked low instruments build up (a broad dip near 300 Hz on the low bus, smaller on the
  others);
- battle layers: one wide, gentle dip centred on 2.2 kHz (Q 0.7) on the motif / pulse / colour buses, so the
  spell band (1-4 kHz) has room while the air above it stays natural (this replaces the first engine's low-passes
  and its 9 kHz low-pass on the whole mix);
- everything below 120 Hz in mono (the side signal is high-passed), so the low end is centred and solid;
- glue: ratio 1.5, at most 1.5 dB gain reduction, 20 ms attack, 250 ms release.
A loop is processed circularly (tiled three times, the middle kept): the filters and the compressor carry over the
seam exactly as they will in the game.
"""
import numpy as np
from scipy import signal

from .master import compress, mono_lows
from .render import _peaking

SR = 48000

LOWMID = {'low': (300.0, -2.5, 1.1), 'pulse': (400.0, -1.5, 1.2), 'motif': (350.0, -1.0, 1.2),
          'colour': (350.0, -1.0, 1.2)}


def process(x, stem, spell_dip_db=0.0, loop=False, glue=True, window_db=0.0):
    n = len(x)
    if not np.any(x):
        return x
    y = np.concatenate([x, x, x]) if loop else x
    sos = signal.butter(2, 30, 'highpass', fs=SR, output='sos')
    y = signal.sosfilt(sos, y, axis=0)
    f0, g, q = LOWMID.get(stem, (300.0, 0.0, 1.0))
    if g:
        y = signal.lfilter(*_peaking(f0, g, q), y, axis=0)
    if spell_dip_db and stem in ('motif', 'pulse', 'colour'):
        y = signal.lfilter(*_peaking(2200.0, spell_dip_db, 0.7), y, axis=0)
    if window_db:     # the spell window: a wider carve of 1-4 kHz on every stem (the brass pedals in 'low' too)
        for f in (1300.0, 3000.0):
            y = signal.lfilter(*_peaking(f, window_db, 0.9), y, axis=0)
    y = mono_lows(y.astype(np.float32))
    if glue:
        y = compress(y, ratio=1.5, max_gr=1.5, att=0.02, rel=0.25)
    if loop:
        y = y[n:2 * n]
    return y.astype(np.float32)
