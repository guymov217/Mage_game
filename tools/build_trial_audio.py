"""Bake the academy's mono one-shots. Requires Python 3, NumPy, SciPy and Godot 4.

Run from anywhere with `python3 tools/build_trial_audio.py`. No recordings or
voice generation. Source parameters below describe acoustics, not game rules.
The synthesis runs offline so first contact never stalls a physics frame.
"""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import zlib

import numpy as np
from scipy.signal import butter, sosfilt

ROOT = Path(__file__).resolve().parents[1]
DATA = ROOT / "data/creatures"
BANK = ROOT / "art/creatures/trial_audio.res"
RATE = 24000
ENC = json.loads((DATA / "encounters.json").read_text())["encounters"]


def band(samples, lo, hi):
    filt = butter(2, [lo, hi], fs=RATE, btype="bandpass", output="sos")
    return sosfilt(filt, samples)


class Take:
    """Build an attack, textured body and short tail on a common time grid."""
    def __init__(self, key, duration):
        self.rng = np.random.default_rng(zlib.crc32(key.encode()))
        self.x = np.zeros(round(RATE * duration))
        self.duration = duration

    def layer(self, start, span, gain, low, high, attack=.002, decay=4, *, sweep=False):
        i = round(start * RATE)
        view = self.x[i:i + round(span * RATE)]
        if not len(view):
            return
        t = np.arange(len(view)) / RATE
        u = t / span
        if sweep:
            # Integrate a continuous pitch curve, including a little air turbulence.
            bend = low * (high / low) ** u
            phase = np.cumsum(bend) * (2 * np.pi / RATE)
            body = np.sin(phase) + .13 * np.sin(2.03 * phase)
        else:
            body = band(self.rng.normal(size=len(t)), low, high)
            body *= .63 / max(.01, body.std())
        env = (1 - np.exp(-t / attack)) * np.exp(-decay * u)
        env *= np.minimum(1., (len(view) / RATE - t) / .005)
        view += gain * env * body

    def arc(self, start, span, gain, low, high, attack=.002, decay=4):
        self.layer(start, span, gain, low, high, attack, decay, sweep=True)

    def flakes(self, start, span, n, gain=.4, lo=800, hi=7600):
        # Uneven tiny fractures of the same sheet, wood strip or ice shell.
        r = self.rng.uniform
        for at in self.rng.uniform(0., 1., n):
            self.layer(start + at * span, r(.007, .032), r(.38, 1.) * gain,
                       lo * r(.55, 1.3), hi, .0007)

    def liquid(self, start, span, n, gain=.6, falling=False):
        r = self.rng.uniform
        self.layer(start, span, gain * .64, 180, 1850, .006, 2.3)
        for at in self.rng.uniform(0, .83, n):
            freq = r(340, 1380) * (1.24 - at if falling else .66 + at)
            self.arc(start + at * span, r(.028, .074), gain * r(.34, .9),
                     freq, freq * r(1.34, 2.2), .0016, 5.)

    def glass(self, start, span, gain, base):
        # Inharmonic decays of a hollow curved surface.
        for ratio, amount in [(1., 1.), (1.48, .57), (2.72, .31), (3.26, .22)]:
            hz = base * ratio
            self.arc(start, span, gain * amount, hz, hz * .994, .001, 3.2 + .5 * ratio)
        self.layer(start, .024, gain * .68, 1700, 7200, .0007)

    def slap(self, start, gain, deep=140):
        self.arc(start, .14, gain, deep * 1.72, deep * .52, .0017, 6.)
        self.layer(start, .081, gain * .68, 130, 1760, .0013, 5.)
        self.layer(start, .038, gain * .37, 1100, 6800, .0009)

    def flutter(self, start, span, n, gain):
        for step in range(n):
            at = (step + self.rng.uniform(0, .24)) / n
            self.layer(start + at * span, span / n, gain * (.4 + at),
                       210 + at * 640, 2950 + at * 2670, .007, 2.5)

    def pcm(self):
        x = band(self.x, 70, 9900)
        # Short cosine edges eliminate discontinuities without a hard clipper.
        edge = np.sin(np.linspace(0, np.pi / 2, 94)) ** 2
        x[:24] *= edge[::4]
        x[-94:] *= edge[::-1]
        peak, rms = np.abs(x).max(), np.sqrt(np.mean(x ** 2))
        assert peak > .01 and rms > .005
        x *= min(.79 / peak, .121 / rms)
        return np.rint(x * 32767).astype("<i2").tobytes()


def ink(cue):
    length = dict(hop=.13, merge=.34, coil=.45, splash_wand=.22, splash_other=.17,
                  dry=.33, crumble=.19, freeze=.17, shatter=.25, wash=.36, death=.42)
    s = Take("ink/" + cue, length[cue])
    if cue == "hop":
        s.arc(0, .12, .92, 235, 680, .003, 4.1)
        s.liquid(.008, .091, 3, .48)
    elif cue == "merge":
        s.arc(0, .31, 1.1, 406, 71, .037, 2.5)
        s.liquid(.012, .29, 12, .59, falling=True)
        s.arc(.119, .21, .62, 251, 81)
    elif cue == "coil":
        s.layer(0, .44, 1.2, 215, 2580, .16, .52)
        s.arc(0, .44, 1.28, 118, 697, .185, .28)
        s.liquid(.16, .29, 11)
        s.slap(.407, .76, 340)
    elif cue.startswith("splash"):
        s.slap(0, .85, 155)
        s.liquid(.004, .16, 10, .77)
        if cue == "splash_wand":
            s.flakes(.036, .124, 21, .66, 2570, 8960)
            s.layer(.042, .172, .62, 1950, 5070, .014, 2.)
    elif cue == "dry":
        s.layer(0, .245, .94, 1700, 6770, .012, 2.7)
        s.flakes(.165, .121, 14, .5)
        s.slap(.228, .36, 522)
    elif cue == "crumble":
        s.flakes(0, .145, 26, .66, 560)
        s.layer(.002, .18, .51, 330, 1750)
    elif cue == "freeze":
        s.glass(0, .163, .8, 2073)
        s.flakes(.004, .018, 5, .35, 2870, 8710)
    elif cue == "shatter":
        s.slap(0, .87, 104)
        s.flakes(.003, .121, 15)
        for at, hz in [(.008, 1651), (.042, 2127), (.09, 1312)]:
            s.glass(at, .15, .36, hz)
    elif cue == "wash":
        s.layer(0, .33, .77, 1070, 7750, .039, 2.1)
        s.liquid(.015, .312, 18, .57)
    elif cue == "death":
        for at, span in [(0, .087), (.102, .062), (.185, .216)]:
            s.layer(at, span, .83, 2350, 6340, .006, 2.7)
            s.flakes(at, span * .83, 10, .36, 2100)
        s.arc(.12, .28, .27, 535, 1297, .013, 3.5)
    return s


def paper(cue):
    length = dict(fold=.084, wing=.175, dive=.50, hop=.19, tumble=.24, snap=.18,
                  unfold=.405, burn=.324, crumple=.227, tear=.155, death=.68)
    s = Take("paper/" + cue, length[cue])
    if cue == "fold":
        s.layer(0, .069, .97, 460, 4090, .001, 4.6)
        s.flakes(.004, .054, 9, .41, 1430)
    elif cue == "wing":
        s.flutter(0, .17, 2, .84)
        s.layer(.02, .14, .6, 110, 880, .017)
    elif cue == "dive":
        s.flutter(0, .45, 7, .88)
        s.layer(.068, .382, .76, 290, 1320, .093, .55)
        s.layer(.438, .061, 1.14, 2170, 7890, .0011, 3.7)
    elif cue in ("hop", "tumble", "snap"):
        deep = dict(hop=225, tumble=82, snap=314)[cue]
        s.slap(0, 1., deep)
        s.flakes(.031, .103, 12, .21 if cue == "tumble" else .42)
        if cue == "snap":
            s.layer(.008, .096, .94, 740, 5270, .001)
        if cue == "tumble":
            s.layer(.003, .206, .87, 77, 284, .004)
    elif cue == "unfold":
        s.layer(0, .226, 1.26, 76, 584, .017)
        s.slap(.043, .63, 111)
        s.flutter(.072, .32, 5, .67)
    elif cue == "burn":
        s.layer(0, .31, .85, 2240, 7180, .045, 2.)
        s.flakes(.007, .275, 24, .48)
    elif cue == "crumple":
        s.flakes(0, .193, 47, .62)
        s.layer(.014, .179, .52, 420, 3140, .046, 1.8)
    elif cue == "tear":
        s.layer(0, .14, .67, 550, 4160, .003, 1.7)
        s.flakes(0, .106, 18, .86, 1300)
    elif cue == "death":
        s.flutter(0, .265, 3, .66)
        s.slap(.209, .47, 223)
        # Falling air through the page. No voiced or human sample.
        s.layer(.16, .514, .83, 91, 433, .065, 3.8)
    return s


# One acoustic signature per creature. The base frequency controls object size,
# rather than representing a musical note. A boss has a heavier attack and tail.
MATERIAL = {
    "root_lurker": ("bark", 212), "pot_heart": ("bark", 95),
    "mirror_shard": ("mirror", 1516), "mirror_double": ("mirror", 712),
    "rune_snake": ("stone", 370), "devouring_cloud": ("storm", 93),
    "star_grain": ("orbit", 841), "open_tome": ("book", 183),
    "mana_leech": ("suction", 329), "lantern_eater": ("void", 213),
    "ink_whale": ("undertow", 116), "glyph_moth": ("wings", 683),
    "moth_mother": ("wings", 314), "wandering_echo": ("echo", 446),
    "alchemy_toad": ("jar", 267), "living_bell": ("bell", 488),
    "forgotten_lecturer": ("chalk", 422),
}


def creature(row, cue):
    cid, boss = row["id"], row["boss"]
    family, hz = MATERIAL[cid]
    span = dict(hit=.174, windup=.392, weakness=.268, death=.471)[cue]
    span *= 1.28 if boss else 1.
    s = Take(cid + "/" + cue, span)
    warning, opening, death = cue == "windup", cue == "weakness", cue == "death"
    # Warnings draw breath inwards, the counter opens with two bright cracks,
    # death sinks under a final layer of falling material.
    if warning:
        s.layer(0, span, .71, 122, 1347, .12, .76)
    else:
        s.slap(0, .94 if death else .71, 92 if boss else 163)
    if opening:
        s.glass(.054, .192, .55, 1247)
        s.flakes(.014, .104, 8, .42)
    if death:
        s.arc(.004, span, .9, 191 if boss else 305, 64, .016, 2.6)
        s.layer(.052, span * .82, .6, 70, 621, .047)
    attack = .072 if warning else .003
    decay = 1.2 if warning else 3.8
    end = hz * (2.05 if warning else .44)
    if family == "bark":
        s.flakes(0, span * .77, 12 if not death else 24, .7, 242, 3750)
        s.layer(.004, span, .85, hz, hz * 3., attack, decay)
        if boss:
            s.glass(.042, span * .82, .37, 915)
    elif family in ("bell", "mirror"):
        if warning:
            s.arc(.004, span, .49, hz * .49, hz, attack, decay)
        s.glass(.002, span, .83, hz)
        if family == "mirror" or death:
            for index in range(6 if death else 2):
                at = .14 + .101 * (index + s.rng.uniform(-.23, .23))
                s.glass(span * at, span * .4, s.rng.uniform(.246, .334), s.rng.uniform(935, 2230))
    elif family == "stone":
        s.layer(.005, span, .84, 173, 1034, attack, decay)
        for at in (0, .27, .65):
            s.slap(at * span, .66, s.rng.uniform(316, 535))
    elif family in ("wings", "book"):
        s.flutter(0, span, 6 if family == "wings" else 3, .8)
        s.flakes(.01, span * .73, 13, .37, 1480)
        if family == "wings":
            s.arc(0, span, .61, hz, end, attack, decay)
            if boss:
                s.glass(.014, span, .4, 1345)
        else:
            s.slap(span * .48, .88, hz)
    elif family == "chalk":
        s.flakes(.004, span * .7, 16, .62, 1700)
        s.layer(.013, span * .85, .65, 1810, 3530, attack, decay)
        s.arc(.01, span * .89, .29, hz * 3.41, hz * 2.76, .031)
    elif family in ("suction", "undertow", "jar"):
        s.liquid(0, span * .83, 13 if boss else 7, .65, falling=not warning)
        s.arc(.004, span, .86, hz, end, attack, decay)
        if family == "jar":
            s.glass(.023, span * .8, .49, 1067)
        if family == "undertow":
            s.layer(.03, span * .89, .72, 93, 448, .036, 2.3)
    elif family in ("storm", "void"):
        s.layer(.001, span, .97, 93, 482, attack, decay)
        s.layer(.027, span * .82, .72, 450, 1817, .026)
        if family == "storm":
            s.flakes(.02, span * .77, 7, .88, 112, 3536)
        else:
            s.arc(0, span, .83, hz, end, attack, decay)
    elif family in ("orbit", "echo"):
        # Orbit accelerates above its centre, the echo has two delayed returns.
        for at, gain in [(0., .78), (.29, .44), (.58, .28)]:
            f = hz if family == "echo" else hz * (1. + at)
            s.arc(at * span, span * .58, gain, f, end, attack * .4, 2.65)
            s.layer(at * span, span * .37, gain * .57, 657, 3810)
    return s


PACK = """extends SceneTree
func _init():
    var cues := Resource.new()
    cues.resource_scene_unique_id = "trial_audio"
    var path := OS.get_cmdline_user_args()[0]
    for file in DirAccess.get_files_at("res://"):
        if not file.ends_with(".pcm"):
            continue
        var wave := AudioStreamWAV.new()
        wave.resource_scene_unique_id = file.get_basename()
        wave.format = AudioStreamWAV.FORMAT_16_BITS
        wave.mix_rate = %d
        wave.data = FileAccess.get_file_as_bytes("res://" + file)
        cues.set_meta(file.get_basename(), wave)
    var error := ResourceSaver.save(cues, path, ResourceSaver.FLAG_COMPRESS)
    quit(error)
"""


def build():
    with tempfile.TemporaryDirectory() as work:
        work = Path(work)
        count = 0
        for row in ENC:
            cid = row["id"]
            if cid in ("ink_drops", "foldling_crane"):
                file, render = ("ink_drops", ink) if cid == "ink_drops" else ("folding", paper)
                keys = json.loads((DATA / (file + ".json")).read_text())["sounds"]
                clips = {k: render(k) for k in keys if k != "style"}
            else:
                clips = {k: creature(row, k) for k in ("hit", "windup", "weakness", "death")}
            for key, clip in clips.items():
                (work / f"{cid}_{key}.pcm").write_bytes(clip.pcm())
                count += 1
        (work / "project.godot").write_text("config_version=5\n")
        (work / "pack.gd").write_text(PACK % RATE)
        subprocess.run([os.getenv("GODOT", "godot"), "--headless", "--path", str(work),
                        "--script", "res://pack.gd", "--", str(BANK)], check=True)
        print(f"Baked {count} effects into {BANK.name} ({BANK.stat().st_size} bytes)")


if __name__ == "__main__":
    build()
