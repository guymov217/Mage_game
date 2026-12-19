#!/usr/bin/env python3
"""Join the WALL lab's Movie Maker clips (tests/vfx_wall.gd, VFX_SCENE=wall_reel, one school per run) into one video.

Each clip is SEGDIR/<school>.avi with its log SEGDIR/<school>.log; the log's "CUT in frame N" / "CUT out frame M" lines mark
the part to keep (the cast to the end of the wall's break). The clips already carry their captions (the spells' game names,
drawn in the lab from the grammar's own builder); this adds only a small form label in the corner.

Each clip also ends wall.lab.cut.after_s + hold_s after its picture settles (the last frame that still differs from the
clip's clean last frame by more than cut.settle_diff grey levels on average, or by more than cut.settle_max anywhere, at
cut.settle_px wide), when that comes before the log's CUT out: an exit that leaves the shot (air's deflected bolt flying
on) does not hold an empty floor.

As tools/vfx_reel_edit.py: every clip is cut from the uncompressed AVI (PCM audio) in ONE ffmpeg filter graph, its audio
trimmed by sample count to its video length, joined with the concat filter and encoded once (H.264 yuv420p crf 20, AAC),
so the sound stays in sync across the joins.

  python3 tools/vfx_wall_edit.py SEGDIR OUT.mp4 FPS school [school ...]
"""
import json
import re
import subprocess
import sys

import numpy as np

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
RATE = 48000


def _cut() -> dict:
    d = json.load(open("data/vfx_wall.json"))
    return d["wall.lab"]["value"]["cut"]


def settled(avi: str, a: int, b: int, fps: int) -> int:
    """The clip's frame b, or earlier: after_s + hold_s past the last frame in [a, b) that still moves."""
    cu = _cut()
    w = int(cu["settle_px"])
    h = w * 9 // 16
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", avi, "-vf",
                          f"select=between(n\\,{a}\\,{b - 1}),scale={w}:{h},format=gray", "-fps_mode", "passthrough", "-f", "rawvideo", "-"],
                         capture_output=True, check=True).stdout
    fr = np.frombuffer(raw, np.uint8).reshape(-1, h, w).astype(np.float32)
    # (the caption band at the foot is static; the last frame is the clean floor)
    dd = np.abs(fr - fr[-1])
    moving = np.nonzero((dd.mean(axis=(1, 2)) > float(cu["settle_diff"])) | (dd.max(axis=(1, 2)) > float(cu["settle_max"])))[0]
    last = a + (int(moving[-1]) if moving.size else 0)
    return min(b, last + round((float(cu["after_s"]) + float(cu["hold_s"])) * fps))


def main() -> None:
    seg, out, fps = sys.argv[1], sys.argv[2], int(sys.argv[3])
    inputs, chains, labels = [], [], []
    for k, name in enumerate(sys.argv[4:]):
        log = open(f"{seg}/{name}.log").read()
        a = int(re.findall(r"CUT in frame (\d+)", log)[0])
        b = settled(f"{seg}/{name}.avi", a, int(re.findall(r"CUT out frame (\d+)", log)[0]), fps)
        inputs += ["-i", f"{seg}/{name}.avi"]
        tf = f"{seg}/_{name}_label.txt"
        open(tf, "w").write(f"Wall form  {k + 1}/{len(sys.argv) - 4}")
        s0 = round(a / fps * RATE)
        s1 = s0 + round((b - a) / fps * RATE)
        chains.append(
            f"[{k}:v]trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,fps={fps},"
            f"drawtext=fontfile={FONT}:textfile={tf}:x=24:y=20:fontsize=h/42:fontcolor=white@0.75:box=1:boxcolor=black@0.35:boxborderw=6,"
            f"format=yuv420p[v{k}];"
            f"[{k}:a]aresample={RATE},atrim=start_sample={s0}:end_sample={s1},asetpts=PTS-STARTPTS,apad=whole_len={s1 - s0}[a{k}]")
        labels.append(f"[v{k}][a{k}]")
        print(name, a, b, (b - a) / fps)
    graph = ";".join(chains) + ";" + "".join(labels) + f"concat=n={len(labels)}:v=1:a=1[v][a]"
    cmd = ["ffmpeg", "-v", "error", "-y"] + inputs + ["-filter_complex", graph, "-map", "[v]", "-map", "[a]", "-r", str(fps),
           "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "160k", "-ac", "2", "-ar", str(RATE), "-movflags", "+faststart", out]
    subprocess.run(cmd, check=True)
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out],
                         capture_output=True, text=True).stdout.strip())


if __name__ == "__main__":
    main()
