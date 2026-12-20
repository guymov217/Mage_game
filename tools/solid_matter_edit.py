#!/usr/bin/env python3
"""Cut the SOLID MATTER reel and its contact sheet (tests/solid_matter_lab.gd, VFX_SCENE=solid_reel).

    python3 tools/solid_matter_edit.py <clips dir> <out.mp4> <sheet.png> <run> [<run> ...]

Each run is <clips dir>/<run>.avi recorded with --write-movie and its log <run>.log. The lab prints "CUT in frame N (m)"
at the wind-up, "CUT out frame M (m)" at the end and "CONTACT frame C (m) ..." at the moment's first contact with the
dummy's body; it draws 3D only from burst.lab.rec_lead_s before the CUT in. Every moment is cut from its lead to its
CUT out (each school and form in real time then slowed x4, then all of them from the 12 m duel view) and joined as H.264 (yuv420p, 30 fps)
after a title card. The sheet: one row per school and form from the x4 slow clips: the frame before the contact, the
contact, a few frames after, and the last frame (what stayed in him, what lies at his feet). Deterministic.
"""
import json, os, re, subprocess, sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FPS = 30
W, H = 1600, 900
ROWS = [("earth", "Stone Burst"), ("ice", "Frost Burst"), ("water", "Water Burst"), ("earth_bolt", "Stone Bolt"),
        ("ice_bolt", "Ice Bolt")]
PASSES = ["rt", "slow", "foe"]
SHEET_COLS = [("before", -3), ("contact", 0), ("+6 frames", 6), ("+18 frames", 18), ("end", None)]
TILE = (384, 216)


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
    dr.text(((W - tw) / 2, H * 0.34), title, fill=(243, 234, 210), font=f1)
    for i, l in enumerate(lines):
        lw = dr.textlength(l, font=f2)
        dr.text(((W - lw) / 2, H * 0.34 + 110 + i * 48), l, fill=(185, 178, 162), font=f2)
    png = os.path.join(d, name + ".png")
    im.save(png)
    mp4 = os.path.join(d, "cut_%s.mp4" % name)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-loop", "1", "-i", png, "-t", str(secs), "-r", str(FPS),
                    "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p", mp4], check=True)
    return mp4


def frame(avi, n, png):
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", avi, "-vf", "select=eq(n\\,%d)" % n, "-vframes", "1", png],
                   check=True)
    return Image.open(png).convert("RGB")


def main(argv):
    if len(argv) < 5:
        print(__doc__)
        sys.exit(2)
    d, out, sheet = os.path.abspath(argv[1]), argv[2], argv[3]
    lead = int(round(float(_lab()["rec_lead_s"]) * FPS))
    found = {}
    notes = {}
    for run in argv[4:]:
        log = open(os.path.join(d, run + ".log")).read()
        ins = {m.group(2): int(m.group(1)) for m in re.finditer(r"CUT in frame (\d+) \((\S+)\)", log)}
        outs = {m.group(2): int(m.group(1)) for m in re.finditer(r"CUT out frame (\d+) \((\S+)\)", log)}
        hits = {m.group(2): int(m.group(1)) for m in re.finditer(r"CONTACT frame (\d+) \((\S+)\)", log)}
        for m in re.finditer(r"CONTACT frame \d+ \((\S+)\) (.+)", log):
            notes[m.group(1)] = m.group(2).strip()
        for m in re.finditer(r"SOLID (\S+): (.+)", log):
            notes[m.group(1) + ":count"] = m.group(2).strip()
        for k in ins:
            if k in outs:
                # (a log frame F is the movie's frame F-1; 3D starts `lead` frames before the CUT in)
                found[k] = (run, ins[k] - 1 - lead, outs[k] - 1, hits.get(k, 0) - 1 if k in hits else None)
    parts = [card(d, "title", "Spell matter is solid", ["stone, ice and water from a Burst and a Bolt meet the body:",
                                                        "they strike once, lodge in him, bounce off and rest, or splash",
                                                        "each in real time and slowed x4 close up (water over the caster's shoulder), then all from the duel view at 12 m"], 3.0)]
    # (each school and form in real time, then slowed x4, from the side; then every one again from the duel's 12 m)
    order = [(row, ps) for row, _t in ROWS for ps in ("rt", "slow")] + [(row, "foe") for row, _t in ROWS]
    for row, ps in order:
        k = "%s_%s" % (row, ps)
        if k not in found:
            print("missing", k)
            continue
        run, a, b, _c = found[k]
        p = os.path.join(d, "cut_%s.mp4" % k)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(d, run + ".avi"),
                        "-vf", "trim=start_frame=%d:end_frame=%d,setpts=PTS-STARTPTS,scale=%d:%d:flags=lanczos" % (max(0, a), b, W, H),
                        "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-r", str(FPS), p],
                       check=True)
        parts.append(p)
        print(k, a, b, "%.1f s" % ((b - a) / FPS), "contact", _c)
    lst = os.path.join(d, "list.txt")
    open(lst, "w").write("".join("file '%s'\n" % p for p in parts))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-crf", "20",
                    "-pix_fmt", "yuv420p", "-r", str(FPS), "-movflags", "+faststart", out], check=True)
    # the contact sheet
    lw, top = 310, 56
    im = Image.new("RGB", (lw + TILE[0] * len(SHEET_COLS), top + TILE[1] * len(ROWS)), (14, 15, 22))
    dr = ImageDraw.Draw(im)
    f1, f2 = _font("Cinzel.ttf", 26), _font("AlegreyaSans-Regular.ttf", 22)
    dr.text((12, 4), "Contact frames", fill=(243, 234, 210), font=f2)
    dr.text((12, 28), "slowed x4", fill=(201, 194, 176), font=f2)
    for j, (cn, _o) in enumerate(SHEET_COLS):
        dr.text((lw + j * TILE[0] + 12, 18), cn, fill=(201, 194, 176), font=f2)
    for i, (row, title) in enumerate(ROWS):
        y = top + i * TILE[1]
        dr.text((12, y + TILE[1] // 2 - 40), title, fill=(243, 234, 210), font=f1)
        k = row + "_slow"
        f3 = _font("AlegreyaSans-Regular.ttf", 17)
        # the first contact (material, outcome, part, angle, speed) and the moment's counts, from the lab's log
        note = notes.get(k, "")
        note = note.replace(" on ", "\non ").replace(" at ", "\nat ")
        cnt = notes.get(k + ":count", "").replace("pieces ", "pieces ").replace(", ", "\n")
        dr.multiline_text((12, y + TILE[1] // 2 - 4), note, fill=(201, 194, 176), font=f3, spacing=1)
        dr.multiline_text((165, y + TILE[1] // 2 - 4), cnt, fill=(160, 200, 150), font=f3, spacing=1)
        if k not in found or found[k][3] is None:
            dr.text((lw + 12, y + TILE[1] // 2), "no contact recorded", fill=(220, 90, 80), font=f2)
            continue
        run, a, b, c = found[k]
        for j, (_cn, off) in enumerate(SHEET_COLS):
            n = b - 2 if off is None else min(b - 2, max(a, c + off))
            t = frame(os.path.join(d, run + ".avi"), n, os.path.join(d, "sheet_%s_%d.png" % (k, j)))
            im.paste(t.resize(TILE, Image.LANCZOS), (lw + j * TILE[0], y))
        dr.line([(lw, y), (im.width, y)], fill=(40, 42, 52), width=2)
    im.save(sheet)
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out],
                         capture_output=True, text=True).stdout.strip(), "s;", sheet, im.size)


if __name__ == "__main__":
    main(sys.argv)
