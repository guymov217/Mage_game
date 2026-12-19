"""Build one map's battle set (our own version): loops a / b / final, the pre-final bar, win / lose stings,
stems, a 90 s round demo, measurements and pictures.

A layer with an entry (mod.ENTRY: a one-shot such as the courtyard's floor-drop hit on the final test's first
downbeat, or None for a plain fresh start) is one bar longer: bar 1 = the layer's bar 1 rendered fresh (no folded tail: it starts from the pre-final's silence) plus
the one-shot, then bars 2..N, then bar 1 again without the one-shot. The file loops from bar 2 (loop_offset), so
the one-shot plays once and the loop region is exactly the folded loop, rotated by one bar.

Targets (brief 9.1): B -18 LUFS, A -19, final -17, pre-final -21, stings -18; true peak <= -1 dBTP.
"""
import copy
import importlib
import os

import numpy as np

from omusic import check, master
from omusic.build import render_section, mix
from omusic.render import SR

TARGET = dict(a=-19.0, b=-18.0, final=-17.0, prefinal=-21.0, win=-18.0, lose=-18.0)
SWITCH_FADE_MS = 4.0     # the engine's fade at a bar-synced layer switch (data/music.json)


# the spell band's dip on the motif / pulse / colour buses (dB at 2.2 kHz, Q 0.7; omusic/mixbus.py): wide and gentle,
# none in the stings (the round is over). Third fix round: the finals' extra -5 dB window at 1.3 and 3 kHz and their
# -4.5 dB dip are gone (the critic measured the finals 20 dB under an orchestral balance at 2-8 kHz: muffled, a
# notched "processed" sound). Room for the spells now comes from the arrangement and from the game's duck of the
# Music bus under the SFX bus (brief 5.3; check.spell_masking(duck=check.DUCK) measures it).
SPELL_DIP = dict(a=-2.5, b=-4.0, prefinal=-2.5, final=-4.0, win=0.0, lose=0.0)
SPELL_WINDOW = {}


def _first_bar(score):
    """The score cut to its first bar (notes starting in bar 1; their tails ring on as written)."""
    s1 = copy.deepcopy(score)
    for p in s1.parts:
        p.notes = [n for n in p.notes if n.t < score.beats_per_bar - 1e-6]
    s1.bars = 1
    return s1


def trim_sting(y, floor_db=-60.0, tail_s=0.25):
    """Cut a sting's trailing silence: end 0.1 s after the last 50 ms window above floor_db (re its peak window),
    with a tail_s cos^2 fade (the ring-out is already below the floor there)."""
    w = int(0.05 * SR)
    m = y.mean(axis=1)
    e = np.array([10 * np.log10(np.mean(m[i:i + w] ** 2) + 1e-20) for i in range(0, len(m) - w, w)])
    last = int(np.max(np.nonzero(e > e.max() + floor_db)[0]))
    end = min(len(y), (last + 1) * w + int(0.1 * SR))
    z = y[:end].copy()
    k = min(int(tail_s * SR), end)
    z[-k:] *= (np.cos(np.linspace(0, np.pi / 2, k)) ** 2)[:, None]
    return z


def build(bank, mapid, env):
    mod = importlib.import_module(f'score.{mapid}')
    ogg, mp3, out_dir, screens, report = env['ogg'], env['mp3'], env['OUT'], env['SCREENS'], env['REPORT']
    hall = mapid                       # omusic/space.py HALLS: this map's own simulated room
    bar_s = mod.BAR_S
    files = {}
    rep = {}
    entries = getattr(mod, 'ENTRY', {})
    offsets = {}
    for layer, fn in mod.LAYER_FNS.items():
        score = fn()
        dip = dict(spell_dip_db=SPELL_DIP.get(layer, 0.0), spell_window_db=SPELL_WINDOW.get(layer, 0.0))
        lab = f'{mapid}_{layer}'
        if layer in ('a', 'b', 'final') and layer in entries:
            nb = int(round(bar_s * SR))
            stems = render_section(bank, score, hall, loop=True, **dip, label=lab)
            st1 = render_section(bank, _first_bar(score), hall, loop=False, length_s=bar_s, **dip,
                                 label=lab + '_entry')
            # the one-shot (or none: then the entry bar is just the layer's bar 1 played fresh, so the layer starts
            # from the pre-final's silence instead of mid-texture with its own folded tail)
            hit = (render_section(bank, entries[layer](), hall, loop=False, length_s=bar_s, label=lab + '_hit')
                   if entries[layer]
                   else {k: np.zeros_like(v[:nb]) for k, v in stems.items()})
            fo = int(0.3 * SR)
            for k in hit:   # the one-shot has rung out by the bar line; a safety fade over its last 0.3 s
                hit[k][-fo:] *= (np.cos(np.linspace(0, np.pi / 2, fo)) ** 2)[:, None]
            loop_raw = mix(stems)
            ent_raw = mix(st1) + mix(hit)
            mst, g = master.master_entry_loop(ent_raw, loop_raw, TARGET[layer], -1.0)
            # stems with the same layout (entry bar: the layer's own bar 1 fresh; the one-shot in the low stem)
            kj = int(0.03 * SR)       # the entry's last 30 ms crossfade into the loop's bar-1 end (as the master)
            rj = np.linspace(0, 1, kj, dtype=np.float32)[:, None]

            def _entry(k, z):
                e = st1[k] + (hit[k] if k in hit else 0)
                e[-kj:] = e[-kj:] * (1 - rj) + z[nb - kj:nb] * rj
                return e
            stems = {k: np.concatenate([_entry(k, z), z[nb:], z[:nb]]) for k, z in stems.items()}
            offsets[layer] = nb
            r = check.report(mst[nb:], bar_s=bar_s, beats=4, loop=True)
            r['tp_loop'] = r['tp']
            r['tp'] = round(master.true_peak(mst), 2)      # the whole file, entry bar included (music.json)
            r['entry_first_sample'] = round(float(np.abs(mst[0]).max()), 5)
            r['entry_into_bar2_step'] = round(float(np.abs(mst[nb] - mst[nb - 1]).max()), 5)
            r['loop_offset_s'] = round(nb / SR, 6)
            r['bars'] = score.bars + 1
        elif layer in ('a', 'b', 'final'):
            stems = render_section(bank, score, hall, loop=True, **dip, label=lab)
            y = mix(stems)
            mst, g = master.master_loop(y, TARGET[layer], -1.0)
            r = check.report(mst, bar_s=bar_s, beats=4, loop=True)
            r['bars'] = score.bars
        elif layer == 'prefinal':
            stems = render_section(bank, score, hall, loop=False, length_s=bar_s, **dip, label=lab)
            y = mix(stems)
            fade = int(0.25 * SR)
            y[-fade:] *= np.linspace(1, 0, fade)[:, None] ** 2
            # loudness of a 1-bar clip: set by its gain against the B layer's gain, not by gating a short file
            mst = master.limit(master.highpass(y) * 1.0, -1.3)
            g = None
            r = None
        else:   # stings: linear, ring to silence, trailing silence cut
            stems = render_section(bank, score, hall, loop=False, tail_s=4.0, **dip, label=lab)
            y = mix(stems)
            mst = trim_sting(master.master(y, TARGET[layer], -1.0))
            g = 10 ** ((TARGET[layer] - master.loudness(master.highpass(y))) / 20)
            r = check.report(mst)
        files[layer] = (mst, stems, g)
        if r:
            rep[layer] = r
    # pre-final: one bar, its loudness set directly (-21 LUFS, measured on the clip)
    pre, pstems, _ = files['prefinal']
    y = master.highpass(mix(pstems))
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
        env['save_wav'](y, f'{mapid}_{layer}_own.wav')
        if layer in ('a', 'b', 'final') and g is not None:
            for s, z in stems.items():
                if np.any(z):
                    ogg(z * g, os.path.join(out_dir, 'stems', f'{mapid}_{layer}_{s}_own.ogg'), q=4)
        o = offsets.get(layer, 0)
        mp3(y if layer not in ('a', 'b', 'final') else np.concatenate([y, y[o:]]), f'music_ours_{mapid}_{layer}.mp3')
    # the round demo: A from bar 1, B at the latest bar, the pre-final bar, the final test from 60 s, time-out at 90 s
    a, b, fin, pre = files['a'][0], files['b'][0], files['final'][0], files['prefinal'][0]
    R = mod.ROUND
    seg = []

    def take(loop, nbars, off=0):
        """nbars of a layer as the engine plays it: the file once, then its loop region (from off) repeated."""
        n = int(round(nbars * bar_s * SR))
        body = loop[off:]
        reps = int(np.ceil(max(0, n - len(loop)) / len(body))) + 1
        return np.concatenate([loop] + [body] * reps)[:n]
    seg.append(take(a, R['b_bar'] - 1))
    seg.append(take(b, R['prefinal_bar'] - R['b_bar']))
    seg.append(pre)
    seg.append(take(fin, R['end_bar'] - R['final_bar'], offsets.get('final', 0)))
    # each segment placed at its exact bar-line sample; 4 ms fades at each switch (the engine's bar-synced cut,
    # data/music.json switch_fade_ms)
    xf = int(round(SWITCH_FADE_MS / 1000 * SR))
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
        o = offsets.get(layer, 0)
        x3 = np.concatenate([y, y[o:], y[o:]])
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
