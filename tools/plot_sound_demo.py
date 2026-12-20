#!/usr/bin/env python3
"""The sound demo's picture: its audio (from the movie) as a spectrogram, with every event SoundDirector played marked
and named in English (tests/ordan_sound_demo.gd writes them with SOUND_LOG=...), and the short-term loudness under it.
   python3 tools/plot_sound_demo.py demo.wav events.json out.png [bus_dir]
bus_dir (BUS_WAV=... of the demo): the Voices / SFX / Ambience buses' own loudness, drawn as lines and printed."""
import sys, json, os
import numpy as np, soundfile as sf
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from scipy import signal

wav, evp, out = sys.argv[1:4]
bus_dir = sys.argv[4] if len(sys.argv) > 4 else ""
x, sr = sf.read(wav, always_2d=True)
m = x.mean(1)
evs = json.load(open(evp))


def short_term(y, sr, win=0.4, hop=0.05):
    # K-weighting-free short-term level (dB RMS over 0.4 s): the shape of the mix over time
    n, h = int(win * sr), int(hop * sr)
    t, v = [], []
    for i in range(0, max(1, len(y) - n), h):
        seg = y[i:i + n]
        t.append((i + n / 2) / sr)
        v.append(10 * np.log10(np.mean(seg ** 2) + 1e-12))
    return np.array(t), np.array(v)


fig = plt.figure(figsize=(18, 9.5), dpi=100)
ax = fig.add_axes([0.05, 0.36, 0.93, 0.56])
f, tt, S = signal.spectrogram(m, sr, nperseg=2048, noverlap=2048 - 256, scaling="spectrum")
Sdb = 10 * np.log10(S + 1e-14)
ax.pcolormesh(tt, f, Sdb, shading="auto", cmap="magma", vmin=Sdb.max() - 95, vmax=Sdb.max())
ax.set_yscale("symlog", linthresh=500)
ax.set_ylim(40, sr / 2)
ax.set_ylabel("Hz")
ax.set_xlim(0, len(m) / sr)
ax.set_title("Ordan sound demo: the courtyard at night (spectrogram of the movie's audio, events as SoundDirector played them)")
colours = {"voice": "#7fd4ff", "cast": "#ffe066", "world": "#b4f08c", "amb": "#c9a0ff", "body": "#ff8080", "spell": "#ffe066"}
skip = {"cast.spark", "cast.draw.shimmer", "cast.draw.air", "amb.torch"}
row = 0
last_t = {}
for e in evs:
    name = e["ev"]
    if name in skip:
        continue
    t0 = float(e["t"])
    c = colours.get(name.split(".")[0], "white")
    ax.axvline(t0, color=c, lw=0.8, alpha=0.8)
    label = name.replace("cast.draw.core", "drawing hum (3 layers)")
    y = 15000 / (1.9 ** (row % 7))
    row += 1
    ax.text(t0 + 0.02, y, label, color=c, fontsize=8, rotation=0, va="center",
            bbox=dict(facecolor="black", alpha=0.55, lw=0, pad=1))
nt = sum(1 for e in evs if e["ev"] == "amb.torch")
if nt:
    ax.text(0.05, 55, "beds: night, fountain, %d torches" % nt, color=colours["amb"], fontsize=8, bbox=dict(facecolor="black", alpha=0.55, lw=0, pad=1))
sp = [float(e["t"]) for e in evs if e["ev"] == "cast.spark"]
ax.plot(sp, [60] * len(sp), "|", color="#ffe066", ms=6, label="spark ticks")
ax.legend(loc="lower right", fontsize=8)
ax2 = fig.add_axes([0.05, 0.06, 0.93, 0.24], sharex=ax)
t1, v1 = short_term(m, sr)
ax2.plot(t1, v1, color="black", lw=1.4, label="the whole mix")
if bus_dir:
    for b, c in [("Voices", "#1f77b4"), ("SFX", "#d4a000"), ("Ambience", "#8a5cd6")]:
        p = os.path.join(bus_dir, b + ".wav")
        if os.path.exists(p):
            y, s2 = sf.read(p, always_2d=True)
            tb, vb = short_term(y.mean(1), s2)
            ax2.plot(tb, vb, color=c, lw=1.0, label=b + " bus")
ax2.set_ylabel("dB RMS (0.4 s)")
ax2.set_xlabel("seconds")
ax2.set_ylim(-75, -5)
ax2.grid(alpha=0.3)
ax2.legend(loc="upper left", fontsize=8, ncol=4)
fig.savefig(out)
print("wrote", out)
