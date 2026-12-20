"""Inventory of sample folders (LIBRARIES.md was measured with this): per file the named note, velocity layer and
round-robin from the file name, and the MEASURED pitch (omusic.samples.measure_pitch; the folder's octave convention
is the majority offset). Per folder: range, the largest step between sampled pitches (a note can need up to half of
it as pitch shift), gaps over 4 semitones, velocity layers, max round-robins per note+layer, median length.

usage: python3 tools/music/sample_inventory.py <root> <out.json> <folder> [<folder>...]   (folders relative to root)
Low notes (below ~E1) can be measured an octave off: check against the library's own SFZ key map."""
import sys, os, re, json, glob
from multiprocessing import Pool
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np, soundfile as sf
from omusic.samples import measure_pitch, _load
NAMES = dict(C=0, D=2, E=4, F=5, G=7, A=9, B=11)
N = ['C','C#','D','Eb','E','F','F#','G','Ab','A','Bb','B']
def nm(p): p = int(round(p)); return f"{N[p % 12]}{p // 12 - 1}"
VEL_WORDS = {'ppp': 1, 'pp': 2, 'p': 3, 'mp': 4, 'mf': 5, 'f': 6, 'ff': 7, 'fff': 8, 'soft': 2, 'med': 5, 'medium': 5, 'loud': 7, 'quiet': 2, 'hard': 7}
def parse(path):
    stem = os.path.splitext(os.path.basename(path))[0]
    toks = [t for t in re.split(r'[_\s\-]+', stem) if t]
    note = vel = rr = None
    for t in toks:
        mt = re.fullmatch(r'([A-Ga-g])(#|b|s)?(-?\d)', t)
        if mt:
            note = 12 * (int(mt.group(3)) + 1) + NAMES[mt.group(1).upper()] + {None: 0, '#': 1, 's': 1, 'b': -1}[mt.group(2)]
            continue
        tl = t.lower()
        mv = re.fullmatch(r'(?:v|vl|dyn|vel)(\d+)', tl)
        if mv: vel = int(mv.group(1)); continue
        if tl in VEL_WORDS: vel = VEL_WORDS[tl]; continue
        mw = re.fullmatch(r'(ppp|pp|p|mp|mf|f|ff|fff)(\d)', tl)
        if mw: vel = VEL_WORDS[mw.group(1)]; rr = int(mw.group(2)); continue
        mr = re.fullmatch(r'(?:rr|r)(\d+)', tl)
        if mr: rr = int(mr.group(1)); continue
    if rr is None and toks and re.fullmatch(r'\d', toks[-1]):
        rr = int(toks[-1])
    return note, vel, rr
def one(path):
    note, vel, rr = parse(path)
    try:
        info = sf.info(path)
    except Exception as e:
        return dict(path=path, err=str(e))
    d = dict(path=path, note=note, vel=vel, rr=rr, sr=info.samplerate, ch=info.channels, dur=round(info.duration, 2))
    if note is not None:
        try:
            x, sr = _load(path)
            est, o = measure_pitch(x, sr, note)
            d['est'] = float(est); d['oct'] = int(o)
        except Exception as e:
            d['perr'] = str(e)
    return d
def summarize(folder, ents):
    ents = [e for e in ents if 'err' not in e]
    out = dict(folder=folder, files=len(ents))
    if not ents: return out
    out['sr'] = sorted({e['sr'] for e in ents}); out['ch'] = sorted({e['ch'] for e in ents})
    out['dur_med'] = float(np.median([e['dur'] for e in ents]))
    vels = sorted({e['vel'] for e in ents if e['vel'] is not None}); out['vel_layers'] = vels
    pitched = [e for e in ents if 'est' in e]
    if pitched:
        offs = [e['oct'] for e in pitched]; o = max(set(offs), key=offs.count)
        out['octave_offset'] = o; out['octave_agree'] = f"{offs.count(o)}/{len(offs)}"
        ps = sorted({round(e['note'] + 12 * o) for e in pitched})
        out['pitches'] = [nm(p) for p in ps]; out['range'] = f"{nm(ps[0])}-{nm(ps[-1])}"
        gaps = [(ps[i + 1] - ps[i], nm(ps[i]), nm(ps[i + 1])) for i in range(len(ps) - 1)]
        out['max_step'] = max(g[0] for g in gaps) if gaps else 0
        out['big_gaps'] = [f"{a}-{b} ({g} st)" for g, a, b in gaps if g > 4]
        per = {}
        for e in pitched:
            per.setdefault(round(e['note'] + 12 * o), set()).add((e['vel'], e['rr']))
        rrs = {}
        for e in pitched:
            k = (round(e['note']), e['vel'])
            rrs[k] = rrs.get(k, 0) + 1
        out['rr_max'] = max(rrs.values()); out['rr_median'] = float(np.median(list(rrs.values())))
        fine = [e['est'] - (e['note'] + 12 * o) for e in pitched if abs(e['est'] - (e['note'] + 12 * o)) <= 0.6]
        out['tuning_cents_med'] = round(100 * float(np.median(fine)), 1) if fine else None
        out['unparsed_pitch'] = len(ents) - len(pitched)
    return out
if __name__ == '__main__':
    root, outp, folders = sys.argv[1], sys.argv[2], sys.argv[3:]
    res = []
    with Pool(8) as pool:
        for f in folders:
            files = sorted(glob.glob(os.path.join(root, f, '*.wav')) + glob.glob(os.path.join(root, f, '*.flac')))
            ents = pool.map(one, files)
            s = summarize(f, ents); res.append(s)
            print(json.dumps({k: v for k, v in s.items() if k != 'pitches'}), flush=True)
    json.dump(res, open(outp, 'w'), indent=1)
