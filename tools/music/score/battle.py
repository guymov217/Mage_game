"""Build one map's battle set (our own version): loops a / b / final, the pre-final bar, win / lose stings,
stems, a 90 s round demo, measurements and pictures.

Targets (brief 9.1): B -18 LUFS, A -19, final -17, pre-final -21, stings -18; true peak <= -1 dBTP.
"""
import importlib
import os

import numpy as np

from omusic import check, master, room
from omusic.build import render_section, mix
from omusic.render import SR

TARGET = dict(a=-19.0, b=-18.0, final=-17.0, prefinal=-21.0, win=-18.0, lose=-18.0)


def _air_trim(y, loop=False):
    """Battle layers keep the air clear for the effects: a gentle 2nd-order low-pass at 9 kHz on the mix.
    A loop is filtered circularly (tiled three times, the middle kept) so the filter adds no seam."""
    from scipy import signal
    sos = signal.butter(2, 9000, 'lowpass', fs=SR, output='sos')
    if loop:
        n = len(y)
        return signal.sosfilt(sos, np.concatenate([y, y, y]), axis=0)[n:2 * n].astype(np.float32)
    return signal.sosfilt(sos, y, axis=0).astype(np.float32)


def build(bank, mapid, env):
    mod = importlib.import_module(f'score.{mapid}')
    ogg, mp3, out_dir, screens, report = env['ogg'], env['mp3'], env['OUT'], env['SCREENS'], env['REPORT']
    ir = room.make_ir(rt60=mod.RT60, seed=len(mapid))
    bar_s = mod.BAR_S
    files = {}
    rep = {}
    for layer, fn in mod.LAYER_FNS.items():
        score = fn()
        if layer in ('a', 'b', 'final'):
            stems = render_section(bank, score, ir, loop=True)
            y = _air_trim(mix(stems), loop=True)
            mst, g = master.master_loop(y, TARGET[layer], -1.0)
            r = check.report(mst, bar_s=bar_s, beats=4, loop=True)
        elif layer == 'prefinal':
            stems = render_section(bank, score, ir, loop=False, length_s=bar_s)
            y = _air_trim(mix(stems))
            fade = int(0.25 * SR)
            y[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
            # loudness of a 1-bar clip: set by its gain against the B layer's gain, not by gating a short file
            mst = master.limit(master.highpass(y) * 1.0, -1.3)
            g = None
            r = None
        else:   # stings: linear, ring to silence
            stems = render_section(bank, score, ir, loop=False, tail_s=3.0)
            y = _air_trim(mix(stems))
            n = len(y)
            env_ = np.ones(n, np.float32)
            k = int(0.4 * SR)
            env_[-k:] = np.linspace(1, 0, k) ** 2
            y = y * env_[:, None]
            mst = master.master(y, TARGET[layer], -1.0)
            g = 10 ** ((TARGET[layer] - master.loudness(master.highpass(y))) / 20)
            r = check.report(mst)
        files[layer] = (mst, stems, g)
        if r:
            rep[layer] = r
    # pre-final: one bar, its loudness set directly (-21 LUFS, measured on the clip)
    pre, pstems, _ = files['prefinal']
    y = master.highpass(_air_trim(mix(pstems)))
    fade = int(0.25 * SR)
    y[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
    gp = 10 ** ((TARGET['prefinal'] - master.loudness(y)) / 20)
    pre = master.limit(y * gp, -1.3)
    files['prefinal'] = (pre, pstems, gp)
    rep['prefinal'] = dict(lufs=round(master.loudness(pre), 2), peak_db=round(float(20 * np.log10(np.abs(pre).max() + 1e-9)), 1),
                           tp=round(master.true_peak(pre), 2), secs=round(len(pre) / SR, 3))
    # write files + stems
    for layer, (y, stems, g) in files.items():
        ogg(y, os.path.join(out_dir, f'{mapid}_{layer}_own.ogg'))
        if layer in ('a', 'b', 'final') and g is not None:
            for s, z in stems.items():
                if np.any(z):
                    ogg(z * g, os.path.join(out_dir, 'stems', f'{mapid}_{layer}_{s}_own.ogg'), q=4)
        mp3(y if layer not in ('a', 'b', 'final') else np.concatenate([y, y]), f'music_ours_{mapid}_{layer}.mp3')
    # the round demo: A from bar 1, B at the latest bar, the pre-final bar, the final test from 60 s, time-out at 90 s
    a, b, fin, pre = files['a'][0], files['b'][0], files['final'][0], files['prefinal'][0]
    R = mod.ROUND
    seg = []

    def take(loop, nbars):
        n = int(round(nbars * bar_s * SR))
        reps = int(np.ceil(n / len(loop)))
        return np.concatenate([loop] * reps)[:n]
    seg.append(take(a, R['b_bar'] - 1))
    seg.append(take(b, R['prefinal_bar'] - R['b_bar']))
    seg.append(pre)
    seg.append(take(fin, R['end_bar'] - R['final_bar']))
    # each segment placed at its exact bar-line sample; 4 ms fades at each switch (the engine's bar-synced cut)
    xf = int(0.004 * SR)
    total = sum(len(z) for z in seg)
    rnd = np.zeros((total, 2), np.float32)
    pos = 0
    marks = []
    for i, z in enumerate(seg):
        z = z.copy()
        if i > 0:
            marks.append(pos / SR)
            z[:xf] *= np.linspace(0, 1, xf)[:, None]
        if i < len(seg) - 1:
            z[-xf:] *= np.linspace(1, 0, xf)[:, None]
        rnd[pos:pos + len(z)] = z
        pos += len(z)
    t90 = len(rnd) / SR
    marks.append(t90)
    k = int(0.05 * SR)
    rnd[-k:] *= np.linspace(1, 0, k)[:, None]
    win = files['win'][0]
    demo = np.concatenate([rnd, win])
    mp3(demo, f'music_ours_{mapid}_round.mp3', repo=True)
    check.picture(demo, os.path.join(screens, f'music_ours_{mapid}_round.png'),
                  f'{mapid} round demo (ours): B at {marks[0]:.1f} s, pre-final {marks[1]:.1f} s, '
                  f'final test {marks[2]:.1f} s, time-out + win sting {t90:.1f} s', marks=marks)
    # seams: each loop tiled, pictures around the seam
    for layer in ('a', 'b', 'final'):
        y = files[layer][0]
        x3 = np.concatenate([y, y, y])
        t = len(y) / SR
        check.picture(x3, os.path.join(screens, f'music_ours_{mapid}_{layer}_seam.png'),
                      f'{mapid} layer {layer}: loop seam at {t:.2f} s', marks=[t], span=(t - 2, t + 2))
    rep['round'] = dict(secs=round(len(demo) / SR, 2), marks_s=[round(x, 3) for x in marks],
                        lufs=round(master.loudness(rnd), 2))
    rep['bpm'] = mod.BPM
    rep['bar_s'] = bar_s
    report[mapid] = rep
    import json
    print(mapid, json.dumps(rep, indent=1, default=float))
