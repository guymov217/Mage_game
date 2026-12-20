"""CC0 sample instruments: VSCO 2 Community Edition and the Versilian Community Sample Library (VCSL).

Plus Karoryfer Lecolds' Meatbass (double bass) and War Tuba and D. Smolken's Double Bass (Karoryfer Samples), all CC0
1.0 (each set's LICENSE file is checked at load), and the University of Iowa Musical Instrument Samples (French horn,
bassoon), whose terms are the statement on their page, "may be downloaded and used for any projects, without
restrictions": the page as fetched is kept beside the samples (iowa_mis/MIS.html) and the phrase is checked at load
(LIBRARIES.md section 2). The Iowa scales are cut into notes by tools/music/iowa_mis.py. The samples are not in the repo: fetch them with tools/music/fetch_samples.sh and fetch_samples_extra.sh into a
folder of their own and point ORDAN_CC0_SAMPLES at it.

Every sample's pitch is CHECKED, not trusted from its name: the libraries name octaves differently (VSCO's
orchestral folders are one octave low in scientific pitch), so each sample gets a measured MIDI pitch and a
fine-tune in cents (harmonic-sum pitch estimate around the named note, octave chosen per folder by majority).
The index is cached next to the samples (.ordan_index2.json; the first engine's .ordan_index.json is left alone).

Every sample is also CALIBRATED once (cached in the index, `cal`): its body level (dB RMS of the held part, or of the
loudest 20 ms of a short note), when it speaks (envelope at body - 10 dB), when its attack ends (body - 3 dB), where
the player stops and the recorded release begins, and where that release has died (body - 50 dB). The renderer uses
these for dynamics (a layer is chosen by its measured level, not by its rank), onset alignment, legato joins and
natural releases.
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
MEAT = 'karoryfer/meatbass'
WTUBA = 'karoryfer/Karoryfer_War_Tuba_v1002/War_tuba'
SMOLK = 'karoryfer/dsmolken_double_bass'
IOWA = 'iowa_mis'
PINNED = {VSCO: '440300901dfe9275fd84e0b7763af1f8443ae62e', VCSL: 'c1ea7bcc3c7309650ab0da9d15c9cd1fbc4a4c7e',
          MEAT: 'ac9e859564bd (sfzinstruments git)', WTUBA: 'zip sha256 4f0b065c...91fd88d9',
          SMOLK: 'c2985eb64710 (sfzinstruments git)', IOWA: 'zips sha256 in tools/music/fetch_samples_extra.sh'}
LC_NAMES = {MEAT, WTUBA, SMOLK}   # Karoryfer names: lowercase note ('a0', 'bb1', 'eb2'), 'b' = flat
# a set whose terms are a statement on a web page, not a LICENSE file: (saved page, the exact phrase that must be in it)
TERMS = {IOWA: ('MIS.html', 'may be downloaded and used for any projects, without restrictions')}
CAL_VERSION = 4

# name -> definition. kind: 'sus' (held; released at the note end), 'short' (plays out; cut at note end + ring),
# 'perc' (unpitched; `map` picks files by articulation keyword). vel_gain: dB range of the velocity curve
# inside one layer. gain: dB trim so instruments sit at a common reference.
INSTR = {
    # strings
    'cello_sus': dict(lib=VSCO, dirs=['Strings/Cello Section/susvib'], kind='sus', release=0.35, gain=0,
                      section=True),
    'cello_spic': dict(lib=VSCO, dirs=['Strings/Cello Section/spic'], kind='short', ring=0.5, gain=0),
    'cello_pizz': dict(lib=VSCO, dirs=['Strings/Cello Section/pizzT'], kind='short', ring=1.6, gain=0),
    'cello_trem': dict(lib=VSCO, dirs=['Strings/Cello Section/trem'], kind='sus', release=0.25, gain=-2),
    'bass_pizz': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/Pizz'], kind='short', ring=2.0, gain=2),
    'bass_spic': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/Spic'], kind='short', ring=0.6, gain=2),
    'bass_sus': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/SusNV'], kind='sus', release=0.4, gain=2),
    'bass_trem': dict(lib=VSCO, dirs=['Strings/Solo Contrabass/Trem'], kind='sus', release=0.3, gain=0),
    'viola_spic': dict(lib=VSCO, dirs=['Strings/Viola Section/spic'], kind='short', ring=0.45, gain=0),
    'viola_sus': dict(lib=VSCO, dirs=['Strings/Viola Section/susvib'], kind='sus', release=0.35, gain=0,
                      section=True),
    'viola_pizz': dict(lib=VSCO, dirs=['Strings/Viola Section/pizz'], kind='short', ring=1.2, gain=0),
    'vln_sus': dict(lib=VSCO, dirs=['Strings/Violin Section/susVib'], kind='sus', release=0.35, gain=0,
                    section=True),
    'vln_spic': dict(lib=VSCO, dirs=['Strings/Violin Section/Spic'], kind='short', ring=0.45, gain=0),
    'vln_pizz': dict(lib=VSCO, dirs=['Strings/Violin Section/Pizz'], kind='short', ring=1.0, gain=0),
    'mbass_arco': dict(lib=MEAT, dirs=['Samples/arco'], kind='sus', release=0.4, gain=0),
    'mbass_pizz': dict(lib=MEAT, dirs=['Samples/pizz'], kind='short', ring=2.0, gain=0, exclude=r'perc\d'),
    # D. Smolken's 1958 Otto Rubner double bass: arco 5 layers x up/down bow (C1-A4, every 2-5 st), pizz 3 x 4 RR
    'sbass_arco': dict(lib=SMOLK, dirs=['arco'], kind='sus', release=0.4, gain=0),
    'sbass_pizz': dict(lib=SMOLK, dirs=['pizz'], kind='short', ring=2.0, gain=0),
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
    # Iowa MIS bassoon (with vibrato): chromatic Bb1-D5, pp / mf / ff, mono, anechoic: has the E3 VSCO lacks
    'ibassoon_sus': dict(lib=IOWA, dirs=['Bassoon'], kind='sus', release=0.18, gain=0, level_common=True),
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
    # Iowa MIS French horn: chromatic, ff Bb1-F5, mf Bb1-B2 + C4-F5, pp Bb1-B1 + C4-F5; mono, anechoic (the room
    # comes from omusic.space). Fills VSCO's C4-D5 gap: the theme's climax line at pitch with no shift.
    'ihorn_sus': dict(lib=IOWA, dirs=['Horn'], kind='sus', release=0.3, gain=0, level_common=True),
    'horn_mute': dict(lib=VSCO, dirs=['Brass/F Horn/mute'], kind='sus', release=0.25, gain=0),
    'horn_stac': dict(lib=VSCO, dirs=['Brass/F Horn/stac'], kind='short', ring=0.5, gain=0),
    'tbn_sus': dict(lib=VSCO, dirs=['Brass/Tenor Trombone/sus'], kind='sus', release=0.3, gain=0),
    'tbn_stac': dict(lib=VSCO, dirs=['Brass/Tenor Trombone/stac'], kind='short', ring=0.5, gain=0),
    'tuba_sus': dict(lib=VSCO, dirs=['Brass/Tuba/sus'], kind='sus', release=0.3, gain=0),
    'otbn_sus': dict(lib=VSCO, dirs=['Brass/OldTrombone/Sustain'], kind='sus', release=0.3, gain=0),
    'otbn_short': dict(lib=VSCO, dirs=['Brass/OldTrombone/Short'], kind='short', ring=0.6, gain=0),
    'wtuba_sus': dict(lib=WTUBA, dirs=['Samples'], kind='sus', release=0.35, gain=0, include=r'_sus_cnd\.wav$'),
    'wtuba_stac': dict(lib=WTUBA, dirs=['Samples'], kind='short', ring=0.8, gain=0, include=r'_s_vl\d_rr\d_cnd\.wav$'),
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


_LC_RX = re.compile(r'^([a-g])(b|s|#)?(-?\d)$')


def _parse(fname, lc=False):
    stem = os.path.splitext(os.path.basename(fname))[0]
    note = None
    midi = None
    ni = 0
    if lc:   # Karoryfer: the first note-shaped token is the note, lowercase, 'b' = flat ('bb1' = B-flat 1, 'b1' = B1);
        # it is the first token (Meatbass 'a0_vl1_up', War Tuba) or follows the articulation (Smolken 'arco_a2_f_up')
        toks0 = re.split(r'[_\s]', stem)
        for ni, t in enumerate(toks0[:2]):
            g = _LC_RX.match(t)
            if g:
                midi = (12 * (int(g.group(3)) + 1) + NAMES[g.group(1).upper()] +
                        {None: 0, 'b': -1, 's': 1, '#': 1}[g.group(2)])
                break
    else:
        for g in _NOTE_RX.finditer(stem):
            note = g
        if note:
            midi = 12 * (int(note.group(3)) + 1) + NAMES[note.group(1)] + {None: 0, '#': 1, 'b': -1}[note.group(2)]
    vel = None
    toks = re.split(r'[_\s]', stem)
    for t in toks[ni + 1:] if lc else toks:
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
            ms = re.fullmatch(r'(p|m|f)([a-d])', tl) if lc else None   # Smolken pizz: dynamic + take letter
            if ms:
                vel = {'p': 3, 'm': 5, 'f': 6}[ms.group(1)]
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


def lead_trim(x, sr):
    """Samples to skip at the head of a file: start 3 ms before the first point above -45 dB of the peak."""
    env = np.abs(x).max(axis=1)
    k = int(np.argmax(env > env.max() * 10 ** (-45 / 20)))
    return max(0, k - int(0.003 * sr))


def calibrate(x, sr, kind):
    """Measured times (s, from the trimmed head) and levels (dB) of one sample. See the module doc."""
    x = x[lead_trim(x, sr):]
    m = x.mean(axis=1) if x.shape[1] > 1 else x[:, 0]
    hop = int(0.01 * sr)
    w = int(0.02 * sr)
    n = max(1, (len(m) - w) // hop)
    p = np.array([np.mean(m[i * hop:i * hop + w] ** 2) for i in range(n)])
    env = 10 * np.log10(p + 1e-14)
    t = np.arange(n) * hop / sr
    dur = len(m) / sr
    if kind != 'sus':
        # a short note's level: its energy over the first quarter second (a pluck's or stroke's loudness as heard)
        k = min(n, int(0.3 / 0.01) + 1)
        i_pk = int(np.argmax(env[:k]))
        body = float(10 * np.log10(np.mean(m[:int(0.25 * sr)] ** 2) + 1e-14))
        sp = int(np.argmax(env[:i_pk + 1] >= env[i_pk] - 10))
        below = np.nonzero(env[i_pk:] < env[i_pk] - 50)[0]
        end = float(t[i_pk + below[0]]) if len(below) else dur
        return dict(body=round(body, 2), speak=round(float(t[sp]), 4), att=round(float(t[i_pk]), 4),
                    rel=round(end, 3), end=round(end, 3), dur=round(dur, 3), tail=True)
    act = env > env.max() - 40
    body0 = float(np.percentile(env[act], 85)) if act.any() else float(env.max())
    on = np.nonzero(env >= body0 - 3)[0]
    att_i = int(on[0]) if len(on) else 0
    last = int(on[-1]) if len(on) else n - 1
    rel_i = max(att_i, last - 3)                               # the player stops ~30 ms before the last body point
    seg = env[att_i:rel_i + 1]
    body = float(10 * np.log10(np.mean(10 ** (seg / 10)))) if rel_i - att_i > 20 else body0
    sp = int(np.argmax(env >= body - 10))
    below = np.nonzero(env[rel_i:] < body - 50)[0]
    end = float(t[rel_i + below[0]]) if len(below) else dur
    tail = bool(env[-1] < body - 30)                           # the file holds a real release (not cut while sounding)
    return dict(body=round(body, 2), speak=round(float(t[sp]), 4), att=round(float(t[att_i]), 4),
                rel=round(float(t[rel_i]), 3), end=round(end, 3), dur=round(dur, 3), tail=tail)


def _files(root, d):
    files = []
    for sub in d['dirs']:
        files += sorted(glob.glob(os.path.join(root, d['lib'], sub, '*.wav')))
    if d.get('exclude'):
        files = [f for f in files if not re.search(d['exclude'], f)]
    if d.get('include'):
        files = [f for f in files if re.search(d['include'], os.path.basename(f))]
    return files


def check_licences(root, libs):
    for lib in libs:
        if lib in TERMS:
            page, phrase = TERMS[lib]
            txt = re.sub(r'\s+', ' ', open(os.path.join(root, lib, page), encoding='latin-1').read())
            if phrase not in txt:
                raise SystemExit(f'{lib}: the saved terms page no longer says "{phrase}"')
            continue
        lic = open(os.path.join(root, lib, 'LICENSE'), encoding='utf-8', errors='replace').read()
        if 'CC0 1.0' not in lic:
            raise SystemExit(f'{lib}: LICENSE is not CC0 1.0')


def build_index(root=None, force=False):
    root = root or ROOT
    if not root:
        raise SystemExit('Set ORDAN_CC0_SAMPLES to the folder made by tools/music/fetch_samples.sh')
    check_licences(root, sorted({d['lib'] for d in INSTR.values()}))
    cache = os.path.join(root, '.ordan_index2.json')
    old = json.load(open(cache)) if os.path.exists(cache) else {}
    first = os.path.join(root, '.ordan_index.json')    # pitches measured by the first engine: reused as they are
    known = {}
    if os.path.exists(first):
        for ents in json.load(open(first)).values():
            for e in ents:
                if e.get('pitch') is not None:
                    known[e['path']] = e['pitch']
    idx = {}
    changed = False
    for name, d in INSTR.items():
        sig = '|'.join([d['lib']] + d['dirs'] + [d['kind'], d.get('include', ''), d.get('exclude', ''),
                                                  str(CAL_VERSION)])
        if not force and name in old and old[name] and old[name][0].get('sig') == sig:
            idx[name] = old[name]
            continue
        changed = True
        lc = d['lib'] in LC_NAMES
        ents = []
        for f in _files(root, d):
            midi, vel = _parse(f, lc)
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
                if e['path'] in known:
                    e['est'] = known[e['path']]
                    offs.append(int(round((known[e['path']] - e['named']) / 12)))
                    continue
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
        for e in ents:
            x, sr = _load(os.path.join(root, e['path']))
            e['cal'] = calibrate(x, sr, 'sus' if d['kind'] == 'sus' else 'short')
        # velocity rank 1..n among the instrument's layers (kept for reference; the renderer uses measured levels)
        vs = sorted({e['vel'] for e in ents if e['vel'] is not None})
        for e in ents:
            e['vrank'] = (vs.index(e['vel']) + 1) / len(vs) if e['vel'] is not None and vs else 1.0
            e['layer'] = vs.index(e['vel']) if e['vel'] is not None and vs else 0
        for e in ents:
            e['sig'] = sig
        idx[name] = ents
    if changed:
        json.dump(idx, open(cache, 'w'), indent=0)
    return idx


if __name__ == '__main__':
    import sys
    build_index(force='--force' in sys.argv)
