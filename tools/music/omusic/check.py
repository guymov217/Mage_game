"""Measurements for the music critic (brief section 9): loudness, true peak, band shares, parry rests, loop seams,
and pictures (spectrogram + waveform around the seams)."""
import numpy as np
import pyloudnorm as pyln
from scipy import signal

from .master import true_peak

SR = 48000


def band_share_db(x, lo, hi):
    mono = x.mean(axis=1)
    f, p = signal.welch(mono, SR, nperseg=8192)
    tot = p.sum() + 1e-20
    sel = p[(f >= lo) & (f < hi)].sum()
    return 10 * np.log10(sel / tot + 1e-20)


def max_event_above(x, hz=8000, loop=False):
    """Loudest event above `hz` (dBFS). A loop is measured circularly; a one-shot skips the filter's first 20 ms
    (its start-up transient on a file that begins mid-signal is not a sound)."""
    sos = signal.butter(4, hz, 'highpass', fs=SR, output='sos')
    m = x.mean(axis=1)
    if loop:
        n = len(m)
        y = signal.sosfilt(sos, np.concatenate([m, m, m]))[n:2 * n]
    else:
        y = signal.sosfilt(sos, m)[int(0.02 * SR):]
    return 20 * np.log10(np.abs(y).max() + 1e-12)


def short_term(x, win=0.4, hop=0.1):
    out = []
    w = int(win * SR)
    for i in range(0, len(x) - w, int(hop * SR)):
        seg = x[i:i + w]
        p = np.mean(seg ** 2)
        out.append(10 * np.log10(p + 1e-12))
    return np.array(out)


def parry_rests(x, bar_s, beats, every_bars=4):
    """For each block of `every_bars` bars: the deepest one-beat dip (dB) of the RMS under the block's median."""
    beat = bar_s / beats
    n_bars = int(round(len(x) / SR / bar_s))
    res = []
    for b0 in range(0, n_bars, every_bars):
        seg = x[int(b0 * bar_s * SR): int(min(n_bars, b0 + every_bars) * bar_s * SR)]
        if len(seg) < SR:
            continue
        hop = int(0.05 * SR)
        w = int(beat * SR)
        lv = np.array([10 * np.log10(np.mean(seg[i:i + w] ** 2) + 1e-12) for i in range(0, len(seg) - w, hop)])
        res.append(float(np.median(lv) - lv.min()))
    return res


def seam(loop, reps=3):
    """Join a loop to itself: max sample step, RMS step (dB) across the seam, spectral flux ratio."""
    n = len(loop)
    x = np.concatenate([loop] * reps)
    jump = float(np.abs(x[n] - x[n - 1]).max())
    typical = float(np.percentile(np.abs(np.diff(x, axis=0)).max(axis=1), 99.9))
    w = int(0.1 * SR)
    rb = np.sqrt(np.mean(x[n - w:n] ** 2)) + 1e-12
    ra = np.sqrt(np.mean(x[n:n + w] ** 2)) + 1e-12
    return dict(step=jump, step_p999=typical, rms_step_db=float(20 * np.log10(ra / rb)))


def flux_at(x, times, other_times):
    """Spectral flux at given times vs the median flux at the other bar lines."""
    mono = x.mean(axis=1)
    f, t, Z = signal.stft(mono, SR, nperseg=2048, noverlap=1536)
    mag = np.abs(Z)
    fl = np.r_[0, np.sqrt((np.maximum(0, np.diff(mag, axis=1)) ** 2).sum(axis=0))]

    def at(tt):
        i = np.searchsorted(t, tt)
        return fl[max(0, i - 2):i + 3].max()
    ref = np.median([at(tt) for tt in other_times]) + 1e-12
    return [float(at(tt) / ref) for tt in times]


def report(x, bar_s=None, beats=4, loop=False):
    meter = pyln.Meter(SR)
    r = dict(
        lufs=round(meter.integrated_loudness(x.astype(np.float64)), 2),
        tp=round(true_peak(x), 2),
        win_700_3500=round(band_share_db(x, 700, 3500), 1),
        above_8k=round(band_share_db(x, 8000, 24000), 1),
        below_40=round(band_share_db(x, 0, 40), 1),
        max_8k_event=round(max_event_above(x, loop=loop), 1),
        secs=round(len(x) / SR, 3),
        third_oct=third_octaves(x),
        **stereo(x),
    )
    if bar_s:
        r['parry_dips_db'] = [round(v, 1) for v in parry_rests(x, bar_s, beats)]
    if loop:
        s = seam(x)
        r.update({k: round(v, 4) for k, v in s.items()})
        if bar_s:
            n_bars = int(round(len(x) / SR / bar_s))
            x3 = np.concatenate([x] * 3)
            seams = [len(x) / SR, 2 * len(x) / SR]
            others = [(k * bar_s) for k in range(1, 3 * n_bars) if k % n_bars]
            r['seam_flux_ratio'] = [round(v, 2) for v in flux_at(x3, seams, others)]
    return r


def picture(x, path, title, marks=(), span=None):
    import matplotlib
    matplotlib.use('Agg')
    import matplotlib.pyplot as plt
    if span:
        a, b = int(span[0] * SR), int(span[1] * SR)
        x = x[a:b]
        t0 = span[0]
    else:
        t0 = 0
    mono = x.mean(axis=1)
    fig, ax = plt.subplots(2, 1, figsize=(14, 6), sharex=True, gridspec_kw=dict(height_ratios=[1, 2]))
    t = t0 + np.arange(len(mono)) / SR
    step = max(1, len(mono) // 20000)
    ax[0].plot(t[::step], mono[::step], lw=0.4, color='#335')
    ax[0].set_ylim(-1, 1)
    hop = max(512, len(mono) // 3000)          # long pieces: a coarser hop keeps the picture's memory bounded
    f, tt, Z = signal.stft(mono, SR, nperseg=2048, noverlap=max(0, 2048 - hop))
    db = (20 * np.log10(np.abs(Z) + 1e-9)).astype(np.float32)
    del Z
    ax[1].pcolormesh(t0 + tt, f, db, vmin=db.max() - 90, vmax=db.max(), shading='auto', cmap='magma')
    ax[1].set_yscale('symlog', linthresh=200)
    ax[1].set_ylim(30, 20000)
    for y in (700, 3500, 8000):
        ax[1].axhline(y, color='c', lw=0.5, ls='--')
    for mk in marks:
        for a_ in ax:
            a_.axvline(mk, color='lime', lw=0.8)
    ax[0].set_title(title)
    ax[1].set_xlabel('s')
    fig.tight_layout()
    fig.savefig(path, dpi=80)
    plt.close(fig)


# ------------------------------------------------------------------------------------------- quality gates (engine 2)

def notes_report(log, cap=2.0):
    """Per-note sampler choices (render.Bank.log) -> shift histogram, layer use, identical repeats, joins."""
    from collections import defaultdict
    xpass = sum(1 for e in log if e.get('dup'))
    log = [e for e in log if not e.get('dup')]     # the second take of a crossfaded phrase is not another note
    pitched = [e for e in log if e.get('shift') is not None and not e.get('synth') and e.get('kind') != 'perc']
    sh = np.array([abs(e['shift']) for e in pitched]) if pitched else np.zeros(1)
    r = dict(notes=len(log), pitched=len(pitched),
             shift_max=round(float(sh.max()), 2), shift_median=round(float(np.median(sh)), 2),
             shift_over_1=round(float(np.mean(sh > 1.0 + 1e-6)) * 100, 1),
             shift_over_2=round(float(np.mean(sh > cap + 0.3)) * 100, 1))
    # identical file on a repeat of the same pitch by the same part within 2 s: counted against EVERY earlier note
    # of that part on that pitch in the last 2 s (not only the one just before), over all notes and over attacked
    # notes only (a legato join enters past the sample's attack, so the recognisable attack is not replayed)
    hist = defaultdict(list)
    rep = same = rep_att = same_att = 0
    per = defaultdict(lambda: [0, 0])
    for e in sorted([e for e in log if e.get('path')], key=lambda e: e['t']):
        k = (e.get('piece', ''), e['part'], e['p'] if isinstance(e['p'], str) else round(float(e['p'])))
        recent = [(p_, t_) for p_, t_ in hist[k] if e['t'] - t_ < 2.0]
        if recent:
            rep += 1
            hit = any(p_ == e['path'] for p_, _ in recent)
            same += hit
            pk = f"{e.get('piece', '').split('_')[1] if '_' in e.get('piece', '') else e.get('piece', '')}:{e['part']}"
            per[pk][0] += 1
            per[pk][1] += hit
            if not e.get('legato'):
                rep_att += 1
                same_att += hit
        hist[k] = recent + [(e['path'], e['t'])]
    r['repeats_2s'] = rep
    r['identical_within_2s_pct'] = round(100.0 * same / max(1, rep), 1)
    r['identical_within_2s_attacked_pct'] = round(100.0 * same_att / max(1, rep_att), 1)
    r['identical_by_part'] = {k: f'{v[1]}/{v[0]}' for k, v in sorted(per.items()) if v[1] and v[0] >= 4}
    worst = [100.0 * v[1] / v[0] for v in per.values() if v[0] >= 8]
    r['identical_worst_part_pct'] = round(max(worst), 1) if worst else 0.0
    # soft layers pushed up: a note whose layer needed more than 3 dB of lift (the gate: under 5 %)
    multi = [e for e in pitched if e.get('nlayers', 1) > 1 and e.get('resid') is not None]
    r['soft_pushed_over_3db_pct'] = round(100.0 * np.mean([e['resid'] > 3.0 for e in multi]), 1) if multi else 0.0
    lay = defaultdict(lambda: defaultdict(int))
    for e in pitched:
        if e.get('nlayers', 1) > 1:
            lay[e['inst']][e['layer']] += 1
    r['layers'] = {k: dict(sorted(v.items())) for k, v in sorted(lay.items())}
    r['legato_joins'] = sum(1 for e in log if e.get('legato'))
    r['portamento'] = sum(1 for e in log if e.get('glide'))
    r['layer_crossfades'] = sum(1 for e in log if e.get('xfade')) + xpass
    r['rr_substitutes'] = sum(1 for e in log if e.get('alt'))
    return r


def third_octaves(x, centres=(63, 125, 250, 400, 630, 1000, 2000, 4000, 8000, 12500)):
    """1/3-octave band levels (dB) relative to the mean of the 125 Hz - 1 kHz bands."""
    mono = x.mean(axis=1)
    f, p = signal.welch(mono, SR, nperseg=16384)

    def band(fc):
        lo, hi = fc / 2 ** (1 / 6), fc * 2 ** (1 / 6)
        return 10 * np.log10(p[(f >= lo) & (f < hi)].sum() + 1e-20)
    ref_b = [band(fc) for fc in (125, 160, 200, 250, 315, 400, 500, 630, 800, 1000)]
    ref = 10 * np.log10(np.mean(10 ** (np.array(ref_b) / 10)))
    return {int(fc): round(float(band(fc) - ref), 1) for fc in centres}


def stereo(x):
    """Low-band (20-150 Hz) left/right correlation and side/mid ratio; overall left/right balance (dB, + = right)."""
    sos = signal.butter(4, [20, 150], 'bandpass', fs=SR, output='sos')
    lo = signal.sosfilt(sos, x, axis=0)
    c = float(np.corrcoef(lo[:, 0], lo[:, 1])[0, 1])
    mid, side = 0.5 * (lo[:, 0] + lo[:, 1]), 0.5 * (lo[:, 0] - lo[:, 1])
    sm = 10 * np.log10((np.mean(side ** 2) + 1e-20) / (np.mean(mid ** 2) + 1e-20))
    bal = 10 * np.log10((np.mean(x[:, 1] ** 2) + 1e-20) / (np.mean(x[:, 0] ** 2) + 1e-20))
    return dict(low_corr=round(c, 3), low_side_mid_db=round(float(sm), 1), lr_balance_db=round(float(bal), 2))


DUCK = dict(depth_db=4.0, threshold_db=-40.0, attack_s=0.010, release_s=0.250)
DUCK_DEPTH = dict(a=4.0, b=4.0, final=8.0)     # per layer (data/music.json integration.duck_under_sfx.depth_by_layer)


def ogg_gates(path, loop_offset_s=0.0, loop=True):
    """The gates measured on the file the game plays (decoded OGG, game-fit critic): true peak of the whole file
    (entry bar included), the loop seam step (end -> loop_offset), the loudest event above 8 kHz (in the loop)."""
    import subprocess
    import tempfile
    import soundfile as sf
    with tempfile.NamedTemporaryFile(suffix='.wav') as tf:
        subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', path, '-ar', str(SR), '-ac', '2', '-c:a',
                        'pcm_f32le', tf.name], check=True)
        x, _ = sf.read(tf.name, dtype='float32')
    r = dict(tp_file=round(true_peak(x), 2))
    if loop:
        o = int(round(loop_offset_s * SR))
        body = x[o:]
        r['seam_step'] = round(float(np.abs(body[0] - x[-1]).max()), 4)
        r['step_p999'] = round(float(np.percentile(np.abs(np.diff(body, axis=0)).max(axis=1), 99.9)), 4)
        r['max_8k_event'] = round(max_event_above(body, loop=True), 1)
    else:
        r['max_8k_event'] = round(max_event_above(x), 1)
    return r


def duck_gain(reel, depth_db=4.0, threshold_db=-40.0, attack_s=0.010, release_s=0.250):
    """The game's music duck under spells (brief 5.3): the Music bus is lowered by depth_db while the SFX bus is
    above threshold_db (10 ms RMS), with a one-pole 10 ms attack and 250 ms release. Returns a linear gain curve."""
    s = reel.mean(axis=1) if reel.ndim > 1 else reel
    w = int(0.01 * SR)
    n = len(s) // w
    lv = 10 * np.log10(np.mean(s[:n * w].reshape(n, w) ** 2, axis=1) + 1e-15)
    want = np.where(lv > threshold_db, -depth_db, 0.0)
    g = np.zeros(n)
    aa, ar = np.exp(-0.01 / attack_s), np.exp(-0.01 / release_s)
    cur = 0.0
    for i in range(n):
        a = aa if want[i] < cur else ar
        cur = a * cur + (1 - a) * want[i]
        g[i] = cur
    gl = np.repeat(10 ** (g / 20), w)
    return np.concatenate([gl, np.full(len(s) - len(gl), gl[-1] if len(gl) else 1.0)])


def spell_masking(music, reel, offset=0, duck=None):
    """The critic's spell-masking measure: SFX reel events (1-4 kHz onsets) against the music looped under them.
    Returns the music's 1-4 kHz band level (dB), the median event-to-music gap and the share of events hidden (< 0 dB).
    duck: a dict of duck_gain() settings to measure the music as the game plays it under the sidechain duck."""
    sos = signal.butter(4, [1000, 4000], 'bandpass', fs=SR, output='sos')
    s = reel.mean(axis=1) if reel.ndim > 1 else reel
    sb = signal.sosfilt(sos, s)
    hop, win = 480, 4800

    def frames(z):
        return np.array([np.mean(z[i:i + win] ** 2) for i in range(0, len(z) - win, hop)])
    Ed = 10 * np.log10(frames(sb) + 1e-15)
    on = []
    for i in range(10, len(Ed)):
        if Ed[i] > -45 and Ed[i] - Ed[i - 5] > 10 and (not on or i - on[-1] > 20):
            on.append(i)
    m = music.mean(axis=1)[offset:]
    reps = int(np.ceil(len(s) / len(m))) + 1
    mb = signal.sosfilt(sos, np.tile(m, reps)[:len(s)])
    if duck:
        mb = mb * duck_gain(reel, **duck)[:len(mb)]
    Md = 10 * np.log10(frames(mb) + 1e-15)
    snr = np.array([Ed[i:i + 2].max() - Md[i:i + 2].max() for i in on])
    return dict(band_1_4k_db=round(float(10 * np.log10(np.mean(mb ** 2) + 1e-20)), 1),
                gap_median_db=round(float(np.median(snr)), 1), hidden_pct=round(float(np.mean(snr < 0)) * 100, 1),
                events=len(on))


def _reel_onsets(reel):
    """The SFX reel's spell events as spell_masking finds them (frame indices, hop 480), plus the band signal."""
    sos = signal.butter(4, [1000, 4000], 'bandpass', fs=SR, output='sos')
    s = reel.mean(axis=1) if reel.ndim > 1 else reel
    sb = signal.sosfilt(sos, s)
    hop, win = 480, 4800
    Ed = 10 * np.log10(np.array([np.mean(sb[i:i + win] ** 2) for i in range(0, len(sb) - win, hop)]) + 1e-15)
    on = []
    for i in range(10, len(Ed)):
        if Ed[i] > -45 and Ed[i] - Ed[i - 5] > 10 and (not on or i - on[-1] > 20):
            on.append(i)
    return on, sb, sos


def spell_masking_aligned(music, reel, offset=0, duck=None, look_s=0.08):
    """A second column next to spell_masking (game-fit critic, fourth fix round): the same events, but each one's
    onset is placed where the effect's 1-4 kHz envelope first reaches 10 dB under its peak, and the effect is compared
    with the (ducked) music over the look_s after that onset, i.e. while the effect sounds. spell_masking's windows
    start before the effect, where no duck can act yet, so the duck barely registers there. The official gate stays
    spell_masking; this one shows what the game's duck does."""
    on, sb, sos = _reel_onsets(reel)
    env = np.sqrt(np.clip(signal.sosfilt(signal.butter(2, 100, fs=SR, output='sos'), sb ** 2), 0, None))
    ons = []
    for i in on:
        a = i * 480
        seg = 20 * np.log10(env[a:a + 9600] + 1e-9)
        ons.append(a + int(np.argmax(seg > seg.max() - 10)))
    s = reel.mean(axis=1) if reel.ndim > 1 else reel
    m = music.mean(axis=1)[offset:]
    reps = int(np.ceil(len(s) / len(m))) + 1
    mb = signal.sosfilt(sos, np.tile(m, reps)[:len(s)])
    if duck:
        mb = mb * duck_gain(reel, **duck)[:len(mb)]
    L = int(look_s * SR)
    E = np.array([10 * np.log10(np.mean(sb[o:o + L] ** 2) + 1e-15) for o in ons])
    M = np.array([10 * np.log10(np.mean(mb[o:o + L] ** 2) + 1e-15) for o in ons])
    snr = E - M
    return dict(gap_median_db=round(float(np.median(snr)), 1), hidden_pct=round(float(np.mean(snr < 0)) * 100, 1),
                events=len(ons))


def event_jumps(x, win=0.4, hop=0.1, back=1.0):
    """Momentary loudness (win s RMS, hop s) against the mean power of the preceding `back` seconds: the largest
    step (dB) and its time. A menu loop's gate: no event more than 4 dB over the second before it."""
    lv = short_term(x, win, hop)
    k = int(round(back / hop))
    best, at = -99.0, 0.0
    for i in range(k, len(lv)):
        prev = 10 * np.log10(np.mean(10 ** (lv[i - k:i] / 10)))
        if lv[i] - prev > best:
            best, at = lv[i] - prev, i * hop + win / 2
    return round(float(best), 1), round(float(at), 2)


def bar_loudness(x, bar_s):
    """Loudness of each bar (LUFS, pyloudnorm on the bar alone with a 400 ms gate)."""
    meter = pyln.Meter(SR)
    n = int(round(bar_s * SR))
    return [round(meter.integrated_loudness(x[i:i + n].astype(np.float64)), 1) for i in range(0, len(x) - n + 1, n)]


def grid_flux(x, bpm, bar_beats=4, accents=(), steps=16):
    """How clearly the sixteenth grid reads: spectral flux (20-2000 Hz) on the grid points against between them,
    and the mean flux of accented slots against the others."""
    mono = x.mean(axis=1)
    f, t, Z = signal.stft(mono, SR, nperseg=1024, noverlap=1024 - 240)
    band = (f >= 20) & (f <= 2000)
    mag = np.abs(Z[band])
    fl = np.r_[0, np.sqrt((np.maximum(0, np.diff(mag, axis=1)) ** 2).sum(axis=0))]
    step = 60.0 / bpm * bar_beats / steps
    n = int(len(mono) / SR / step)
    on, off, slot = [], [], {}
    for i in range(n):
        tt = i * step
        j = np.searchsorted(t, tt)
        a = fl[max(0, j - 1):j + 3].max()
        jb = np.searchsorted(t, tt + step / 2)
        on.append(a)
        off.append(fl[max(0, jb - 1):jb + 2].max())
        slot.setdefault(i % steps, []).append(a)
    ratio = float(np.mean(on) / (np.mean(off) + 1e-12))
    ref = np.mean(on) + 1e-12
    acc = float(np.mean([np.mean(slot[k]) for k in accents]) / np.mean([np.mean(v) for k, v in slot.items()
                                                                          if k not in accents])) if accents else 0.0
    return dict(grid_ratio=round(ratio, 2), accent_ratio=round(acc, 2),
                slots=[round(float(np.mean(slot[k]) / ref), 2) for k in sorted(slot)])
