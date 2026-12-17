"""CC0 sample instruments: VSCO 2 Community Edition and the Versilian Community Sample Library (VCSL).

Both CC0 1.0 (their LICENSE files are checked at load). The samples are not in the repo: fetch them with
tools/music/fetch_samples.sh into a folder of their own and point ORDAN_CC0_SAMPLES at it.

Every sample's pitch is CHECKED, not trusted from its name: the libraries name octaves differently (VSCO's
orchestral folders are one octave low in scientific pitch), so each sample gets a measured MIDI pitch and a
fine-tune in cents (harmonic-sum pitch estimate around the named note, octave chosen per folder by majority).
The index is cached next to the samples (.ordan_index.json).
"""
import glob
import json
import os
import re

import numpy as np
import soundfile as sf

from .notes import NAMES

SR = 48000
ROOT = os.environ.get('ORDAN_CC0_SAMPLES', '')

VSCO = 'VSCO-2-CE'
VCSL = 'VCSL'
PINNED = {VSCO: '440300901dfe9275fd84e0b7763af1f8443ae62e', VCSL: 'c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e'}

# name -> definition. kind: 'sus' (held; released at the note end), 'short' (plays out; cut at note end + ring),
# 'perc' (unpitched; `map` picks files by articulation keyword). vel_gain: dB range of the velocity curve
# inside one layer. gain: dB trim so instruments sit at a common reference.
INSTR = {
    # strings
    'cello_sus': dict(lib=VSCO, dirs=['Strings/Cello Section/susvib'], kind='sus', release=0.35, gain=0),
    'cello_spic': dict(lib=VSCO, dirs=['Strings/Cello Section/spic'], kind='short', ring=0.5, gain=0),
    'cello_pizz': dict(lib=VSCO, dirs=['Strings/Cello Section/pizzT'], kind='short', ring=1.6, gain=0),
    'cello_trem': dict(lib=VSCO, dirs=['Strings/Cello Section/trem'], kind='sus', release=0.25, gain=-2),
    'bass_pizz': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/Pizz'], kind='short', ring=2.0, gain=2),
    'bass_spic': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/Spic'], kind='short', ring=0.6, gain=2),
    'bass_sus': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/SusNV'], kind='sus', release=0.4, gain=2),
    'bass_trem': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/Trem'], kind='sus', release=0.3, gain=0),
    'viola_spic': dict(lib=VSCO, dirs=['Strings/Viola Section/spic'], kind='short', ring=0.45, gain=0),
    'viola_sus': dict(lib=VSCO, dirs=['Strings/Viola Section/susvib'], kind='sus', release=0.35, gain=0),
    'viola_pizz': dict(lib=VSCO, dirs=['Strings/Viola Section/pizz'], kind='short', ring=1.2, gain=0),
    'violin_solo': dict(lib=VSCO, dirs=['Strings/Solo Violin/Arco Vib'], kind='sus', release=0.3, gain=-2, even=True),
    'harp': dict(lib=VCSL, dirs=['Chordophones/Composite Chordophones/Concert Harp'], kind='short', ring=4.0, gain=0),
    'folk_harp': dict(lib=VCSL, dirs=['Chordophones/Composite Chordophones/Folk Harp'], kind='short', ring=3.0, gain=0),
    'psaltery_bow': dict(lib=VCSL, dirs=['Chordophones/Zithers/Psaltery, Bowed and Plucked/LongBow'], kind='sus',
                         release=0.4, gain=0),
    'psaltery_pluck': dict(lib=VCSL, dirs=['Chordophones/Zithers/Psaltery, Bowed and Plucked/Pluck'], kind='short',
                           ring=1.5, gain=0),
    'psaltery_spic': dict(lib=VCSL, dirs=['Chordophones/Zithers/Psaltery, Bowed and Plucked/Spiccato'],
                          kind='short', ring=0.5, gain=0),
    'strumstick': dict(lib=VCSL, dirs=['Chordophones/Composite Chordophones/Strumstick/Finger'], kind='short',
                       ring=1.2, gain=0),
    'zither': dict(lib=VCSL, dirs=['Chordophones/Zithers/Dan Tranh/Normal'], kind='short', ring=1.5, gain=0),
    'piano_low': dict(lib=VCSL, dirs=['Chordophones/Zithers/Upright Piano, Yamaha/Sustains'], kind='short',
                      ring=1.0, gain=0),
    # winds
    'bassoon_sus': dict(lib=VSCO, dirs=['Woodwinds/Bassoon/sus'], kind='sus', release=0.18, gain=0),
    'bassoon_stac': dict(lib=VSCO, dirs=['Woodwinds/Bassoon/stac'], kind='short', ring=0.4, gain=0),
    'clarinet_sus': dict(lib=VSCO, dirs=['Woodwinds/Clarinet/susLong'], kind='sus', release=0.18, gain=0),
    'clarinet_stac': dict(lib=VSCO, dirs=['Woodwinds/Clarinet/stac'], kind='short', ring=0.35, gain=0),
    'flute_sus': dict(lib=VSCO, dirs=['Woodwinds/Flute/susNV'], kind='sus', release=0.2, gain=0),
    'brec_sus': dict(lib=VCSL, dirs=['Aerophones/Edge-blown Aerophones/Baroque Bass Recorder/Sustain'], kind='sus',
                     release=0.15, gain=0),
    'brec_stac': dict(lib=VCSL, dirs=['Aerophones/Edge-blown Aerophones/Baroque Bass Recorder/Staccato'],
                      kind='short', ring=0.3, gain=0),
    'trec_sus': dict(lib=VCSL, dirs=['Aerophones/Edge-blown Aerophones/Baroque Tenor Recorder/SusVib'], kind='sus',
                     release=0.15, gain=0),
    'arec_sus': dict(lib=VCSL, dirs=['Aerophones/Edge-blown Aerophones/Baroque Alto Recorder/SusVib'], kind='sus',
                     release=0.15, gain=0),
    # brass
    'horn_sus': dict(lib=VSCO, dirs=['Brass/F Horn/sus'], kind='sus', release=0.3, gain=0),
    'horn_mute': dict(lib=VSCO, dirs=['Brass/F Horn/mute'], kind='sus', release=0.25, gain=0),
    'horn_stac': dict(lib=VSCO, dirs=['Brass/F Horn/stac'], kind='short', ring=0.5, gain=0),
    'tbn_sus': dict(lib=VSCO, dirs=['Brass/Tenor Trombone/sus'], kind='sus', release=0.3, gain=0),
    'tbn_stac': dict(lib=VSCO, dirs=['Brass/Tenor Trombone/stac'], kind='short', ring=0.5, gain=0),
    'tuba_sus': dict(lib=VSCO, dirs=['Brass/Tuba/sus'], kind='sus', release=0.3, gain=0),
    # percussion
    'marimba': dict(lib=VCSL, dirs=['Idiophones/Struck Idiophones/Marimba'], kind='short', ring=1.2, gain=0),
    'balafon': dict(lib=VCSL, dirs=['Idiophones/Struck Idiophones/Balafon/Soft Mallet'], kind='short', ring=1.0,
                    gain=0),
    'timpani': dict(lib=VCSL, dirs=['Membranophones/Struck Membranophones/Timpani 2/Hit'], kind='short', ring=2.5,
                    gain=0, unnamed=True),
    'frame_drum': dict(lib=VCSL, dirs=['Membranophones/Struck Membranophones/Frame Drum'], kind='perc', ring=1.2,
                       gain=0),
}

_NOTE_RX = re.compile(r'(?<![A-Za-z])([A-G])(#|b)?(-?\d)(?=[_.\s]|$)')
_VEL_WORDS = {'ppp': 1, 'pp': 2, 'p': 3, 'mp': 4, 'mf': 5, 'f': 6, 'ff': 7, 'fff': 8,
              'soft': 2, 'med': 5, 'loud': 7}


def _parse(fname):
    stem = os.path.splitext(os.path.basename(fname))[0]
    note = None
    for g in _NOTE_RX.finditer(stem):
        note = g
    midi = None
    if note:
        midi = 12 * (int(note.group(3)) + 1) + NAMES[note.group(1)] + {None: 0, '#': 1, 'b': -1}[note.group(2)]
    vel = None
    toks = re.split(r'[_\s]', stem)
    for t in toks:
        tl = t.lower()
        mv = re.fullmatch(r'(?:v|vl|dyn)(\d)', tl)
        if mv:
            vel = int(mv.group(1))
        elif tl in _VEL_WORDS:
            vel = _VEL_WORDS[tl]
        else:
            mw = re.fullmatch(r'(mf|f|ff|p|pp)(\d)', tl)   # 'f1', 'mf1' (harp)
            if mw:
                vel = _VEL_WORDS[mw.group(1)]
    return midi, vel


def _load(path):
    x, sr = sf.read(path, dtype='float32', always_2d=True)
    if x.shape[1] == 1:
        x = np.repeat(x, 2, axis=1)
    return x[:, :2], sr


def _harm_score(mag, freqs, f0, nh=8):
    s = 0.0
    for h in range(1, nh + 1):
        f = f0 * h
        if f > freqs[-1] - 50:
            break
        i = int(round(f / (freqs[1] - freqs[0])))
        s += mag[max(0, i - 1):i + 2].max() / h ** 0.5
        fh = f0 * (h - 0.5)
        j = int(round(fh / (freqs[1] - freqs[0])))
        s -= 0.6 * mag[max(0, j - 1):j + 2].max() / h ** 0.5
    return s


def measure_pitch(x, sr, guess_midi, octaves=(-2, -1, 0, 1, 2)):
    """(midi_estimate_float, octave_offset) by harmonic sum around the named pitch."""
    mono = x.mean(axis=1)
    env = np.abs(mono)
    peak = env.max() + 1e-9
    on = int(np.argmax(env > 0.1 * peak))
    seg = mono[on + int(0.05 * sr): on + int(0.05 * sr) + int(0.5 * sr)]
    if len(seg) < 2048:
        seg = mono[on:on + 8192]
    n = 1 << 16
    w = np.hanning(len(seg))
    spec = np.abs(np.fft.rfft(seg * w, n))
    freqs = np.fft.rfftfreq(n, 1 / sr)
    best = None
    for o in octaves:
        for c in np.arange(-0.6, 0.61, 0.02):
            mm = guess_midi + 12 * o + c
            f0 = 440 * 2 ** ((mm - 69) / 12)
            if f0 < 25 or f0 > 4000:
                continue
            sc = _harm_score(spec, freqs, f0)
            if best is None or sc > best[0]:
                best = (sc, mm, o)
    return best[1], best[2]


def _timpani_pitch(x, sr):
    """Principal (strongest) partial of a timpani between 70 and 260 Hz, as fractional MIDI."""
    mono = x.mean(axis=1)
    on = int(np.argmax(np.abs(mono) > 0.1 * np.abs(mono).max()))
    seg = mono[on + int(0.08 * sr): on + int(0.08 * sr) + int(0.8 * sr)]
    n = 1 << 17
    spec = np.abs(np.fft.rfft(seg * np.hanning(len(seg)), n))
    freqs = np.fft.rfftfreq(n, 1 / sr)
    band = (freqs > 55) & (freqs < 200)
    f = freqs[band][np.argmax(spec[band])]
    return 69 + 12 * np.log2(f / 440)


def build_index(root=None, force=False):
    root = root or ROOT
    if not root:
        raise SystemExit('Set ORDAN_CC0_SAMPLES to the folder made by tools/music/fetch_samples.sh')
    for lib in (VSCO, VCSL):
        lic = open(os.path.join(root, lib, 'LICENSE'), encoding='utf-8', errors='replace').read()
        if 'CC0 1.0' not in lic:
            raise SystemExit(f'{lib}: LICENSE is not CC0 1.0')
    cache = os.path.join(root, '.ordan_index.json')
    old = json.load(open(cache)) if os.path.exists(cache) else {}
    idx = {}
    changed = False
    for name, d in INSTR.items():
        sig = '|'.join([d['lib']] + d['dirs'] + [d['kind']])
        if not force and name in old and old[name] and old[name][0].get('sig') == sig:
            idx[name] = old[name]
            continue
        changed = True
        files = []
        for sub in d['dirs']:
            files += sorted(glob.glob(os.path.join(root, d['lib'], sub, '*.wav')))
        if d.get('exclude'):
            files = [f for f in files if not re.search(d['exclude'], f)]
        ents = []
        for f in files:
            midi, vel = _parse(f)
            if midi is None and d['kind'] != 'perc' and not d.get('unnamed'):
                continue   # unparseable name (e.g. a stray lowercase duplicate): skip it
            ents.append(dict(path=os.path.relpath(f, root), named=midi, vel=vel))
        if d['kind'] == 'perc':
            for e in ents:
                b = os.path.basename(e['path'])
                e['art'] = b.split('_')[1] if '_' in b else 'hit'
                e['drum'] = b.split('_')[0]
                e['pitch'] = None
        elif d.get('unnamed'):
            for e in ents:
                x, sr = _load(os.path.join(root, e['path']))
                e['pitch'] = float(_timpani_pitch(x, sr))
            groups = {}
            for e in ents:   # one drum tuning = one pitch: the median of its strokes (outliers are octave slips)
                groups.setdefault(os.path.basename(e['path']).split('_')[0], []).append(e)
            for g in groups.values():
                med = float(np.median([e['pitch'] for e in g]))
                for e in g:
                    e['pitch'] = med
        else:
            offs = []
            for e in ents:
                x, sr = _load(os.path.join(root, e['path']))
                est, o = measure_pitch(x, sr, e['named'])
                e['est'] = float(est)
                offs.append(o)
            o = max(set(offs), key=offs.count)
            for e in ents:
                # fine-tune only within the folder's octave; keep the name if the estimate is off by > 0.6 st
                base = e['named'] + 12 * o
                fine = e['est'] - base
                e['pitch'] = float(base + (fine if abs(fine) <= 0.6 else 0.0))
            print(f'{name:16s} {len(ents):3d} files  octave offset {o:+d}  ({offs.count(o)}/{len(offs)} agree)')
        # velocity rank 1..n among the instrument's layers
        vs = sorted({e['vel'] for e in ents if e['vel'] is not None})
        for e in ents:
            e['vrank'] = (vs.index(e['vel']) + 1) / len(vs) if e['vel'] is not None and vs else 1.0
        for e in ents:
            e['sig'] = sig
        idx[name] = ents
    if changed:
        json.dump(idx, open(cache, 'w'), indent=0)
    return idx


if __name__ == '__main__':
    import sys
    build_index(force='--force' in sys.argv)
