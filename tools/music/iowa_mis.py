"""University of Iowa Musical Instrument Samples (MIS, pre-2012 set) -> the engine's per-note WAV folders.

The MIS files are chromatic scales, one AIFF per register and dynamic (e.g. Horn.mf.C4B4.aiff: C4, C#4 ... B4 at mf,
mono 16-bit 44.1 kHz, anechoic chamber, one Neumann KM 84 at 5 feet). This cuts every scale into its notes and writes
`<out>/<Instrument>/<Name>_<Note>_<dyn>.wav` (24-bit, 44.1 kHz, mono; the engine reads mono as centre).

Per file:
- segments: some scales are edited (digital silence between the notes), others are raw takes with the chamber's noise
  between them: a note is a run of the 10 ms RMS envelope above max(noise + 10 dB, 90th percentile - 30 dB); a file
  whose run count is not its note count is left out whole and reported (no guessing);
- names: the n-th segment is the n-th semitone of the range in the file name; every segment's pitch is MEASURED
  (omusic.samples.measure_pitch) and a segment that does not sit within 0.6 semitones of its slot is reported and
  skipped (no guessing);
- trim: from 3 ms before the first point above -45 dB of the note's peak until the release reaches noise + 3 dB (or
  the editor's silence), + 20 ms; a 2 ms fade in and a 20 ms cosine fade out;
- left out: a note held less than MIN_SNR dB over the take's noise (the quiet pp takes of the low brass), a note
  whose measured pitch is not its slot's, a run longer than 8 s;
- level: ONE gain per instrument (all dynamics together; the loudest note's peak at -1 dBFS). The recordings were made
  without changing the input level between dynamics (the MIS page), so pp / mf / ff keep their real level relation,
  which the engine's calibration measures. No EQ, no denoise, no stereo processing; DC removed.
Prints per note: measured pitch error (cents), peak, body level, hiss above 12 kHz, length. Writes <out>/<Instrument>.json.

usage: python3 tools/music/iowa_mis.py <aiff folder of one instrument> <out root> <Instrument name> [--art sus]
"""
import glob
import json
import os
import re
import sys

import numpy as np
import soundfile as sf

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from omusic.samples import measure_pitch  # noqa: E402
from omusic.notes import NAMES, name  # noqa: E402

HOP = 0.01
MIN_SNR = 30     # dB: a note whose held level is less than this over the take's noise is left out (audible hiss)
RX = re.compile(r'\.(pp|mf|ff)\.\s*([A-G]b?\d)([A-G]b?\d)?\.aiff?$')


def midi(n):
    g = re.fullmatch(r'([A-G])(b?)(\d)', n)
    return 12 * (int(g.group(3)) + 1) + NAMES[g.group(1)] - (1 if g.group(2) else 0)


def env_db(x, sr):
    h = int(HOP * sr)
    n = len(x) // h
    p = (x[:n * h].reshape(n, h) ** 2).mean(axis=1)
    return 10 * np.log10(p + 1e-14)


def segments(x, sr):
    """Runs of sound between the gaps. Some MIS scales are edited (notes separated by digital silence), others are
    the raw takes with the room's noise between the notes. noise = 2nd percentile of the non-silent 10 ms frames;
    a note is a run above max(noise + 10 dB, the file's 90th percentile - 30 dB) (gaps under 20 ms closed, runs under
    150 ms dropped)."""
    e = env_db(x, sr)
    live = e[e > -130]
    noise = float(np.percentile(live, 2))
    thr = max(noise + 10, float(np.percentile(e, 90)) - 30)
    on = e > thr
    runs, i = [], 0
    while i < len(on):
        if on[i]:
            j = i
            while j < len(on) and on[j]:
                j += 1
            runs.append([i, j])
            i = j
        else:
            i += 1
    merged = []
    for r in runs:
        if merged and r[0] - merged[-1][1] < 2:
            merged[-1][1] = r[1]
        else:
            merged.append(r)
    return [r for r in merged if r[1] - r[0] >= 15], e, noise


def cut(x, sr, r, e, noise, nxt):
    """One note: from 3 ms before its first point above -45 dB of its peak until its release reaches the noise + 3 dB
    (or the editor's digital silence), never into the next note, + 20 ms; 2 ms fade in, 20 ms cosine fade out."""
    h = int(HOP * sr)
    a, b = r[0] * h, r[1] * h
    seg = x[a:b]
    pk = np.abs(seg).max()
    k = int(np.argmax(np.abs(seg) > pk * 10 ** (-45 / 20)))
    s0 = max(0, a + k - int(0.003 * sr))
    j = r[1]
    lim = nxt if nxt is not None else len(e)
    while j < lim and e[j] > noise + 3:
        j += 1
    s1 = min(len(x), j * h + int(0.02 * sr), (nxt * h) if nxt is not None else len(x))
    y = x[s0:s1].copy()
    fi = int(0.002 * sr)
    y[:fi] *= np.linspace(0, 1, fi)
    fo = min(int(0.02 * sr), len(y) // 4)
    y[-fo:] *= 0.5 * (1 + np.cos(np.linspace(0, np.pi, fo)))
    return y


def hiss_db(y, sr):
    """Broadband noise estimate of a note: the 10th percentile of its 10 ms energy above 12 kHz, where a horn,
    bassoon or low brass note has little of its own (dB re full scale)."""
    from scipy import signal
    b, a = signal.butter(4, 12000 / (sr / 2), 'high')
    return float(np.percentile(env_db(signal.lfilter(b, a, y), sr), 10))


def main():
    src, out_root, inst = sys.argv[1], sys.argv[2], sys.argv[3]
    files = sorted(glob.glob(os.path.join(src, '*.aif*')))
    notes, report = [], []
    for f in files:
        m = RX.search(os.path.basename(f))
        if not m:
            print('skip (name)', f)
            continue
        dyn, lo, hi = m.group(1), midi(m.group(2)), midi(m.group(3) or m.group(2))
        x, sr = sf.read(f, dtype='float64', always_2d=True)
        x = x.mean(axis=1)
        x -= x.mean()
        runs, e, noise = segments(x, sr)
        want = hi - lo + 1
        msg = f'{os.path.basename(f)}: {len(runs)} segments for {want} notes, noise {noise:.1f} dBFS'
        print(msg)
        if len(runs) != want:      # never guess which run is which note: the whole file is left out and reported
            report.append(dict(file=os.path.basename(f), problem=msg + ': file left out'))
            continue
        for i, r in enumerate(runs):
            slot = lo + i
            y = cut(x, sr, r, e, noise, runs[i + 1][0] if i + 1 < len(runs) else None)
            est, o = measure_pitch(np.stack([y, y], 1), sr, slot, octaves=(0,))
            err = est - slot
            body = 10 * np.log10(np.mean(y[int(0.1 * sr):max(int(0.1 * sr) + 1, len(y) - int(0.3 * sr))] ** 2)
                                 + 1e-14)
            d = dict(src=os.path.basename(f), dyn=dyn, note=name(slot), midi=slot, cents=round(100 * err, 1),
                     len_s=round(len(y) / sr, 2), body_db=round(body, 1), snr_db=round(body - noise, 1),
                     hiss_db=round(hiss_db(y, sr), 1),
                     peak=float(np.abs(y).max()), clip=bool(np.abs(x[int(r[0] * HOP * sr):int(r[1] * HOP * sr)])
                                                         .max() > 0.999))
            why = ('measured pitch more than 0.6 st from its slot' if abs(err) > 0.6 else
                   f'body only {body - noise:.0f} dB over the noise (< {MIN_SNR} dB)' if body - noise < MIN_SNR else
                   'longer than 8 s (not one note)' if len(y) > 8 * sr else '')
            if why:
                d['skipped'] = why
                d.pop('peak')
                report.append(d)
                print('  SKIP', d['note'], d['dyn'], why)
                continue
            notes.append((d, y, sr))
    gain = 10 ** (-1 / 20) / max(d['peak'] for d, _, _ in notes)
    os.makedirs(os.path.join(out_root, inst), exist_ok=True)
    rows = []
    for d, y, sr in notes:
        fn = f'{inst}_{d["note"]}_{d["dyn"]}.wav'   # the dynamic last: 'F5' alone would read as 'f5' (harp names)
        sf.write(os.path.join(out_root, inst, fn), (y * gain).astype(np.float32), sr, subtype='PCM_24')
        d['file'] = fn
        d['peak_dbfs'] = round(20 * np.log10(d.pop('peak') * gain), 2)
        rows.append(d)
        print(f'  {fn:28s} {d["cents"]:+6.1f} c  {d["len_s"]:5.2f} s  body {d["body_db"]:6.1f} SNR {d["snr_db"]:5.1f} hiss>12k {d["hiss_db"]:6.1f}  '
              f'peak {d["peak_dbfs"]:6.2f}{"  CLIP" if d["clip"] else ""}')
    json.dump(dict(instrument=inst, gain_db=round(20 * np.log10(gain), 2), notes=rows, problems=report),
              open(os.path.join(out_root, inst + '.json'), 'w'), indent=1)


if __name__ == '__main__':
    main()
