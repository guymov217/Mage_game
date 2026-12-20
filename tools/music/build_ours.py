#!/usr/bin/env python3
"""Build our own version of Ordan's music (brief section 8): score in code -> CC0 samples + our synthesis -> room ->
master -> OGG (game), stems, MP3 previews, measurements and pictures.

    ORDAN_CC0_SAMPLES=/path/to/samples python3 tools/music/build_ours.py theme courtyard library

Outputs: art/music/ours/*.ogg (+ stems/), screens/audio/ (previews, pictures, report.json).
"""
import gc
import json
import os
import subprocess
import sys

import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))

from omusic import check, master  # noqa: E402
from omusic.build import render_section, mix, STEMS  # noqa: E402
from omusic.render import Bank, SR  # noqa: E402

OUT = os.path.join(REPO, 'art', 'music', 'ours')
SCREENS = os.path.join(REPO, 'screens', 'audio')
PREVIEW_EXTRA = os.environ.get('ORDAN_PREVIEW_DIR', '')
WORK = os.environ.get('ORDAN_MUSIC_WORK', '/tmp/ordan_music_work')
REPORT = {}


def ogg(y, path, q=5):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = os.path.join(WORK, 'tmp.wav')
    os.makedirs(WORK, exist_ok=True)
    sf.write(tmp, y, SR, subtype='FLOAT')
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-c:a', 'libvorbis', '-q:a', str(q),
                    '-ar', str(SR), path], check=True)


def mp3(y, name, repo=False):
    """MP3 320 kbps preview: always to ORDAN_PREVIEW_DIR; into the repo (screens/audio) only the pieces Guy
    chooses between (the theme and the round demos), to keep the repo light."""
    os.makedirs(SCREENS, exist_ok=True)
    tmp = os.path.join(WORK, 'tmp.wav')
    sf.write(tmp, y, SR, subtype='FLOAT')
    paths = [os.path.join(SCREENS, name)] if repo or not PREVIEW_EXTRA else []
    if PREVIEW_EXTRA:
        os.makedirs(PREVIEW_EXTRA, exist_ok=True)
        paths.append(os.path.join(PREVIEW_EXTRA, name))
    for p in paths:
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', tmp, '-c:a', 'libmp3lame', '-b:a', '320k',
                        '-ar', str(SR), p], check=True)


def save_wav(y, name):
    os.makedirs(WORK, exist_ok=True)
    sf.write(os.path.join(WORK, name), y, SR, subtype='FLOAT')


def build_theme(bank):
    from score import theme
    bar_s = 4 * 60 / theme.BPM
    nb = int(round(bar_s * SR))
    TB = theme.TAIL_BARS
    n_loop = TB * nb
    n_bars = 37 + TB
    a = 36 * nb                                # bar 37 starts at 115.2 s
    loop_at = 37 * bar_s                       # the loop starts at bar 38: 118.4 s
    main = render_section(bank, theme.main(), 'theme', loop=False, tail_s=3.0, label='theme')
    tail = render_section(bank, theme.tail(), 'theme', loop=True, label='theme_tail')
    # A3 rings out naturally in the hall: bar 37 is the tail loop's first bar WITH the ring-out of bars 1-36 laid
    # over it (3 s, room and releases, gone well inside the bar). Bars 38-53 are the tail loop rotated by one bar
    # (its bars 2-16, then its bar 1 again), so the file loops from bar 38 onto a region that is exactly the folded
    # tail: seamless, and nothing of A3 inside it.
    stems = {}
    for s in STEMS:
        ring = main[s][a:].copy()
        k = min(len(ring), nb)
        ring = ring[:k]
        fo = int(0.4 * SR)                     # a safety fade at the ring-out's very end (it is below -60 dB there)
        ring[-fo:] *= np.cos(np.linspace(0, np.pi / 2, fo))[:, None] ** 2
        seg = np.concatenate([tail[s], tail[s][:nb]])
        seg[:k] += ring
        stems[s] = np.concatenate([main[s][:a], seg])
    y = mix(stems)
    del stems, main, tail
    import gc
    gc.collect()
    # master with the loop's continuation appended, so the limiter/compressor state at the end matches the loop head
    la = a + nb
    ext = np.concatenate([y, y[la:la + n_loop]])
    mst = master.master(ext, -16.0, -1.0)[:len(y)]
    trim = -16.0 - master.loudness(mst)          # the appended copy shifted the integrated value: trim down only
    if trim < 0:
        mst = mst * 10 ** (trim / 20)
    REPORT['theme'] = check.report(mst)
    REPORT['theme']['loop_offset_s'] = loop_at
    REPORT['theme']['tail_loop'] = check.report(mst[la:], bar_s=bar_s, loop=True)
    tl = np.concatenate([mst[la:], mst[la:]])
    REPORT['theme']['tail_loop']['bar_lufs'] = check.bar_loudness(mst[la:], bar_s)
    REPORT['theme']['tail_loop']['max_jump_db_at'] = check.event_jumps(tl)
    REPORT['theme']['bars'] = n_bars
    sec = {}
    for name, b0, b1 in [('intro', 1, 5), ('A1', 5, 13), ('A2', 13, 21), ('B', 21, 29), ('A3', 29, 37),
                         ('tail', 38, n_bars + 1)]:
        seg = mst[int((b0 - 1) * bar_s * SR): int((b1 - 1) * bar_s * SR)]
        sec[name] = round(master.loudness(seg), 1)
    REPORT['theme']['sections_lufs'] = sec
    ogg(mst, os.path.join(OUT, 'theme_own.ogg'))
    mp3(mst, 'music_ours_theme.mp3', repo=True)
    # preview of the loop working: the whole piece, then the tail looped once more
    mp3(np.concatenate([mst, mst[la:]]), 'music_ours_theme_with_loop.mp3')
    check.picture(mst, os.path.join(SCREENS, 'music_ours_theme.png'),
                  'Main theme (ours): sections at bars 5, 13, 21, 29, 37; loop from bar 38',
                  marks=[(b - 1) * bar_s for b in (5, 13, 21, 29, 37, 38)])
    x2 = np.concatenate([mst, mst[la:]])
    end = len(mst) / SR
    check.picture(x2, os.path.join(SCREENS, 'music_ours_theme_seam.png'),
                  f'Theme loop seam ({len(mst) / SR:.1f} s -> {loop_at:.1f} s)',
                  marks=[end], span=(end - 3, end + 3))
    save_wav(mst, 'theme_own.wav')
    print(json.dumps(REPORT["theme"], indent=1, default=float))


def main():
    what = sys.argv[1:] or ['theme', 'courtyard', 'library']
    bank = Bank()
    for w in what:
        if w == 'theme':
            build_theme(bank)
        else:
            from score import battle
            battle.build(bank, w, globals())
        bank.drop_caches()
        gc.collect()
    # the sampler's quality gates, per piece (omusic/check.py notes_report); every note's choice kept for the critics
    pieces = sorted({e['piece'].split('_')[0] for e in bank.log})
    os.makedirs(WORK, exist_ok=True)
    json.dump(bank.log, open(os.path.join(WORK, 'notelog_' + '_'.join(what) + '.json'), 'w'), default=float)
    for p in pieces:
        REPORT.setdefault(p, {})['sampler'] = check.notes_report([e for e in bank.log if e['piece'].startswith(p)])
        print(p, json.dumps(REPORT[p]['sampler']))
    reel = os.environ.get('ORDAN_SFX_REEL', '')
    if reel and os.path.exists(reel):
        z, _ = sf.read(reel, dtype='float32', always_2d=True)
        for p in pieces:
            for layer in ('a', 'b', 'final'):
                f = os.path.join(WORK, f'{p}_{layer}_own.wav')
                if os.path.exists(f):
                    y, _ = sf.read(f, dtype='float32')
                    off = int(round(REPORT[p].get(layer, {}).get('loop_offset_s', 0) * SR))
                    duck = dict(check.DUCK, depth_db=check.DUCK_DEPTH[layer])
                    R = REPORT[p][layer]
                    R['spell_masking'] = check.spell_masking(y, z, off)          # the official gate
                    R['spell_masking_ducked'] = check.spell_masking(y, z, off, duck=duck)
                    R['spell_masking_ducked']['duck_db'] = duck['depth_db']
                    R['spell_masking_aligned'] = check.spell_masking_aligned(y, z, off)
                    R['spell_masking_aligned_ducked'] = check.spell_masking_aligned(y, z, off, duck=duck)
                    print(p, layer, 'official', R['spell_masking'], 'ducked', R['spell_masking_ducked'],
                          'aligned', R['spell_masking_aligned'], 'aligned+duck', R['spell_masking_aligned_ducked'])
    # every gate on the files the game plays (decoded OGG): true peak with the entry bar, seam step, HF events
    for p in pieces:
        if p == 'theme':
            f = os.path.join(OUT, 'theme_own.ogg')
            if os.path.exists(f) and 'loop_offset_s' in REPORT.get('theme', {}):
                REPORT['theme']['ogg'] = check.ogg_gates(f, REPORT['theme']['loop_offset_s'])
            continue
        for layer in ('a', 'b', 'prefinal', 'final', 'win', 'lose'):
            f = os.path.join(OUT, f'{p}_{layer}_own.ogg')
            if os.path.exists(f) and layer in REPORT.get(p, {}):
                REPORT[p][layer]['ogg'] = check.ogg_gates(f, REPORT[p][layer].get('loop_offset_s', 0.0),
                                                          loop=layer in ('a', 'b', 'final'))
                print(p, layer, 'ogg', REPORT[p][layer]['ogg'])
    rp = os.path.join(SCREENS, 'music_ours_report.json')
    old = json.load(open(rp)) if os.path.exists(rp) else {}
    old.update(REPORT)
    json.dump(old, open(rp, "w"), indent=1, default=float)


if __name__ == '__main__':
    main()
