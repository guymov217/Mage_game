#!/usr/bin/env python3
"""Cut the BURST lab's video clips into one reel (tests/vfx_burst.gd, VFX_SCENE=burst_reel; bible 4.2).

    python3 tools/vfx_burst_edit.py <clips dir> <out.mp4> <clip names...>

Each clip is <clips dir>/<name>.avi recorded with --write-movie (one ONLY=<name> run per clip, e.g. fire_rt ... spark),
with its log next to it as <name>.log: the lab prints "CUT in frame N (<name>)" at the cast and "CUT out ..." at the
end. Each clip is cut from 21 frames before the cast (the glyph pouring in and the gather) to its CUT out, then all are
joined as H.264 (yuv420p, crf 20, 30 fps). Deterministic: the same clips give the same reel.
"""
import re, subprocess, sys, os
if len(sys.argv) < 4:
    print(__doc__)
    sys.exit(2)
d, out, chunks = os.path.abspath(sys.argv[1]), sys.argv[2], sys.argv[3:]
FPS = 30
LEAD = 21  # frames shown before the cast: the glyph pouring in and the gather
parts = []
for c in chunks:
    log = open(os.path.join(d, c + ".log")).read()
    ins = {m.group(2): int(m.group(1)) for m in re.finditer(r"CUT in frame (\d+) \((\S+)\)", log)}
    outs = {m.group(2): int(m.group(1)) for m in re.finditer(r"CUT out frame (\d+) \((\S+)\)", log)}
    for name, a in sorted(ins.items(), key=lambda kv: kv[1]):
        b = outs.get(name)
        if b is None:
            continue
        lead = LEAD
        p = os.path.join(d, "cut_%s.mp4" % name)
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", os.path.join(d, c + ".avi"),
                        "-vf", "trim=start_frame=%d:end_frame=%d,setpts=PTS-STARTPTS" % (max(0, a - lead), b),
                        "-an", "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-r", str(FPS), p], check=True)
        parts.append(p)
        print(name, a, b, (b - a + lead) / FPS, "s")
lst = os.path.join(d, "list.txt")
open(lst, "w").write("".join("file '%s'\n" % p for p in parts))
subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-crf", "20",
                "-pix_fmt", "yuv420p", "-movflags", "+faststart", out], check=True)
print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out], capture_output=True, text=True).stdout)
