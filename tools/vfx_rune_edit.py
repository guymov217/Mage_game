#!/usr/bin/env python3
"""Join the RUNE lab's Movie Maker clips (tests/vfx_rune.gd, VFX_SCENE=rune_reel, one school per run) into one video.

Each clip is SEGDIR/<school>.avi with its log SEGDIR/<school>.log; the log's "CUT in frame N" / "CUT out frame M" lines mark
the parts to keep, in order (the take over the caster's shoulder, then the foe's-eye replay). The clips already carry their captions (the spells' game names,
drawn in the lab from the grammar's own builder); this adds only a small form label in the corner.

As tools/vfx_reel_edit.py: every clip is cut from the uncompressed AVI (PCM audio) in ONE ffmpeg filter graph, its audio
trimmed by sample count to its video length, joined with the concat filter and encoded once (H.264 yuv420p crf 20, AAC),
so the sound stays in sync across the joins.

  python3 tools/vfx_rune_edit.py SEGDIR OUT.mp4 FPS clip [clip ...]

A clip is a school's run (both takes) or one take: <school> (TAKE=shoulder, or both) and <school>_pov (TAKE=pov), or a
chunk of one (RANGE=a:b): <clip>_c<k>. A clip's kept parts are its CUT in ... CUT out pairs (the first out after an in).
"""
import re
import subprocess
import sys

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
RATE = 48000
# (the lab prints its processed-frame count; the movie's frame drawn after the n-th process call is frame n - 1, so a
# CUT line's n is the movie's frame n - 1: the first frame drawn with the 3D on after a CUT in, the first one off after
# a CUT out)
LAG = 1


def main() -> None:
    seg, out, fps = sys.argv[1], sys.argv[2], int(sys.argv[3])
    inputs, chains, labels = [], [], []
    clips = sys.argv[4:]
    base = lambda c: re.sub(r"(_pov)?(_c\d+)?$", "", c)
    schools = list(dict.fromkeys(base(c) for c in clips))
    k = 0
    for name in clips:
        i = schools.index(base(name))
        log = open(f"{seg}/{name}.log").read()
        pairs, a = [], None
        for kind, n in re.findall(r"^CUT (in|out) frame (\d+)", log, re.M):
            if kind == "in" and a is None:
                a = int(n)
            elif kind == "out" and a is not None:
                pairs.append((a - LAG, int(n) - LAG))
                a = None
        tf = f"{seg}/_{name}_label.txt"
        open(tf, "w").write(f"Rune form  {i + 1}/{len(schools)}")
        for a, b in pairs:
            inputs += ["-i", f"{seg}/{name}.avi"]
            s0 = round(a / fps * RATE)
            s1 = s0 + round((b - a) / fps * RATE)
            chains.append(
                f"[{k}:v]trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,fps={fps},"
                f"drawtext=fontfile={FONT}:textfile={tf}:x=24:y=20:fontsize=h/42:fontcolor=white@0.75:box=1:boxcolor=black@0.35:boxborderw=6,"
                f"format=yuv420p[v{k}];"
                f"[{k}:a]aresample={RATE},atrim=start_sample={s0}:end_sample={s1},asetpts=PTS-STARTPTS,apad=whole_len={s1 - s0}[a{k}]")
            labels.append(f"[v{k}][a{k}]")
            print(name, a, b, (b - a) / fps)
            k += 1
    graph = ";".join(chains) + ";" + "".join(labels) + f"concat=n={len(labels)}:v=1:a=1[v][a]"
    cmd = ["ffmpeg", "-v", "error", "-y"] + inputs + ["-filter_complex", graph, "-map", "[v]", "-map", "[a]", "-r", str(fps),
           "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "160k", "-ac", "2", "-ar", str(RATE), "-movflags", "+faststart", out]
    subprocess.run(cmd, check=True)
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out],
                         capture_output=True, text=True).stdout.strip())


if __name__ == "__main__":
    main()
