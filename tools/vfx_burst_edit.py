#!/usr/bin/env python3
"""Cut the BURST lab's video clips into one reel (tests/vfx_burst.gd, VFX_SCENE=burst_reel; bible 4.2).

    python3 tools/vfx_burst_edit.py <clips dir> <out.mp4> <run>:<moment> ... [--card blades]

Each run is <clips dir>/<run>.avi recorded with --write-movie (one ONLY=... run, e.g. fire = ONLY=fire_rt,fire_foe), with
its log next to it as <run>.log: the lab prints "CUT in frame N (<moment>)" at the wind-up and "CUT out frame M (<moment>)"
at the end, and draws 3D only from burst.lab.rec_lead_s before the CUT in to the CUT out (the rest are black frames).
Each moment is cut from its lead to its CUT out, scaled to 1600x900 (the x2 slow clips are recorded at 960x540), and
all are joined as H.264 (yuv420p, crf 20, 30 fps) after a title card; --card blades adds the end card that says the
Blades school's Burst is pending its lookdev. Deterministic: the same clips give the same reel.
"""
import json, os, re, subprocess, sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = 30
W, H = 1600, 900


def _lab():
    with open(os.path.join(ROOT, "data", "vfx_burst.json")) as f:
        return json.load(f)["burst.lab"]["value"]


def _font(name, size):
    return ImageFont.truetype(os.path.join(ROOT, "art", "fonts", name), size)


def card(d, name, title, lines, secs):
    im = Image.new("RGB", (W, H), (10, 11, 18))
    dr = ImageDraw.Draw(im)
    f1, f2 = _font("Cinzel.ttf", 64), _font("AlegreyaSans-Regular.ttf", 34)
    tw = dr.textlength(title, font=f1)
    dr.text(((W - tw) / 2, H * 0.36), title, fill=(243, 234, 210), font=f1)
    for i, l in enumerate(lines):
        lw = dr.textlength(l, font=f2)
        dr.text(((W - lw) / 2, H * 0.36 + 110 + i * 48), l, fill=(185, 178, 162), font=f2)
    png = os.path.join(d, name + ".png")
    im.save(png)
    mp4 = os.path.join(d, "cut_%s.mp4" % name)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-loop", "1", "-i", png, "-t", str(secs), "-r", str(FPS),
                    "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", mp4], check=True)
    return mp4


def main(argv):
    if len(argv) < 4:
        print(__doc__)
        sys.exit(2)
    d, out = os.path.abspath(argv[1]), argv[2]
    rest = argv[3:]
    cards = []
    if "--card" in rest:
        i = rest.index("--card")
        cards = rest[i + 1:]
        rest = rest[:i]
    lead = int(round(float(_lab()["rec_lead_s"]) * FPS))
    parts = [card(d, "title", "Burst", ["the short cone in front of the caster (bible 4.2)",
                                        "every MVP school: real time, the foe's view from 12 m, slowed x2"], 2.0)]
    for spec in rest:
        run, moment = spec.split(":")
        log = open(os.path.join(d, run + ".log")).read()
        ins = {m.group(2): int(m.group(1)) for m in re.finditer(r"CUT in frame (\d+) \((\S+)\)", log)}
        outs = {m.group(2): int(m.group(1)) for m in re.finditer(r"CUT out frame (\d+) \((\S+)\)", log)}
        if moment not in ins or moment not in outs:
            print("missing", spec)
            continue
        # (a log frame F is the movie's frame F-1; 3D starts `lead` frames before the CUT in, ends before the CUT out)
        a, b = ins[moment] - 1 - lead, outs[moment] - 1
        p = os.path.join(d, "cut_%s.mp4" % moment)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(d, run + ".avi"),
                        "-vf", "trim=start_frame=%d:end_frame=%d,setpts=PTS-STARTPTS,scale=%d:%d:flags=lanczos" % (max(0, a), b, W, H),
                        "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-r", str(FPS), p], check=True)
        parts.append(p)
        print(moment, a, b, (b - a) / FPS, "s")
    if "blades" in cards:
        parts.append(card(d, "blades", "Blades: pending lookdev",
                          ["the 7th MVP school is still being designed; its Burst (a fan of thin edge-lit slashes)",
                           "lands when the school is in the VFX toolkit (TODO(blades) in burst_fx.gd)"], 2.5))
    lst = os.path.join(d, "list.txt")
    open(lst, "w").write("".join("file '%s'\n" % p for p in parts))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-crf", "20",
                    "-pix_fmt", "yuv420p", "-r", str(FPS), "-movflags", "+faststart", out], check=True)
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out], capture_output=True, text=True).stdout)


if __name__ == "__main__":
    main(sys.argv)
