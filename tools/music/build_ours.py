#!/usr/bin/env python3
"""Build our own version of Ordan's music (brief section 8): score in code -> CC0 samples + our synthesis -> room ->
master -> OGG (game), stems, MP3 previews, measurements and pictures.

    ORDAN_CC0_SAMPLES=/path/to/samples python3 tools/music/build_ours.py theme courtyard library

Outputs: art/music/ours/*.ogg (+ stems/), screens/audio/ (previews, pictures, report.json).
"""
import json
import os
import subprocess
import sys

import numpy as np
import soundfile as sf

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
REPO = os.path.abspath(os.path.join(HERE, '..', '..'))

from omusic import check, master, room  # noqa: E402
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
    ir = room.make_ir(rt60=0.85, seed=3)
    bar_s = 4 * 60 / theme.BPM
    loop_at = 36 * bar_s                       # 115.2 s
    n_loop = int(round(8 * bar_s * SR))
    a = int(round(loop_at * SR))
    main = render_section(bank, theme.main(), ir, loop=False, tail_s=3.0)
    tail = render_section(bank, theme.tail(), ir, loop=True)
    # bar 36 ends on beat 3 and beat 4 is a breath: the room's ring-out of A3 fades over that beat and is gone at
    # 115.2 s, so nothing of A3 is baked into the loop region (the loop region is exactly the folded tail loop)
    fade = int(0.6 * SR)
    stems = {}
    for s in STEMS:
        y = main[s][:a].copy()
        y[a - fade:] *= np.cos(np.linspace(0, np.pi / 2, fade))[:, None] ** 2
        stems[s] = np.concatenate([y, tail[s]])
    y = mix(stems)
    del stems, main, tail
    import gc
    gc.collect()
    # master with the loop's continuation appended, so the limiter/compressor state at the end matches the loop head
    ext = np.concatenate([y, y[a:a + n_loop]])
    mst = master.master(ext, -16.0, -1.0)[:len(y)]
    trim = -16.0 - master.loudness(mst)          # the appended copy shifted the integrated value: trim down only
    if trim < 0:
        mst = mst * 10 ** (trim / 20)
    REPORT['theme'] = check.report(mst)
    REPORT['theme']['loop_offset_s'] = loop_at
    REPORT['theme']['tail_loop'] = check.report(mst[a:], bar_s=bar_s, loop=True)
    sec = {}
    for name, b0, b1 in [('intro', 1, 5), ('A1', 5, 13), ('A2', 13, 21), ('B', 21, 29), ('A3', 29, 37), ('tail', 37, 45)]:
        seg = mst[int((b0 - 1) * bar_s * SR): int((b1 - 1) * bar_s * SR)]
        sec[name] = round(master.loudness(seg), 1)
    REPORT['theme']['sections_lufs'] = sec
    ogg(mst, os.path.join(OUT, 'theme_own.ogg'))
    mp3(mst, 'music_ours_theme.mp3', repo=True)
    # preview of the loop working: the whole piece, then the tail looped once more
    mp3(np.concatenate([mst, mst[a:]]), 'music_ours_theme_with_loop.mp3')
    check.picture(mst, os.path.join(SCREENS, 'music_ours_theme.png'), 'Main theme (ours): sections at bars 5, 13, 21, 29, 37',
                  marks=[(b - 1) * bar_s for b in (5, 13, 21, 29, 37)])
    x2 = np.concatenate([mst, mst[a:]])
    end = len(mst) / SR
    check.picture(x2, os.path.join(SCREENS, 'music_ours_theme_seam.png'), 'Theme loop seam (140.8 s -> 115.2 s)',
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
    rp = os.path.join(SCREENS, 'music_ours_report.json')
    old = json.load(open(rp)) if os.path.exists(rp) else {}
    old.update(REPORT)
    json.dump(old, open(rp, "w"), indent=1, default=float)


if __name__ == '__main__':
    main()
