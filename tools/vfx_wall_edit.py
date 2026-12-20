#!/usr/bin/env python3
"""Join the WALL lab's Movie Maker clips (tests/vfx_wall.gd, VFX_SCENE=wall_reel, one school per run) into one video.

Each clip is SEGDIR/<school>.avi with its log SEGDIR/<school>.log; the log's "CUT in frame N" / "CUT out frame M" lines mark
the part to keep (the cast to the end of the wall's break). The clips already carry their captions (the spells' game names,
drawn in the lab from the grammar's own builder); this adds only a small form label in the corner.

Keep the entire logged window. Only the lab knows when the last effect has left. A small change in average brightness
is insufficient evidence that a wide, dark wave or a handful of ice shards have vanished. Reject incomplete windows.

As tools/vfx_reel_edit.py: every clip is cut from the uncompressed AVI (PCM audio) in ONE ffmpeg filter graph, its audio
trimmed by sample count to its video length, joined with the concat filter and encoded once (H.264 yuv420p crf 20, AAC),
so the sound stays in sync across the joins.

  python3 tools/vfx_wall_edit.py SEGDIR OUT.mp4 FPS school [school ...]
"""
import os
import re
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
FONT = "art/fonts/AlegreyaSans-Regular.ttf"
RATE = 48000


def window(log: str, school: str) -> tuple[int, int]:
    """Map the lab's one-based frames to ffmpeg's zero-based, end-exclusive trim window."""
    markers = []
    for label in ("CUT in", "EXITS done", "CUT out"):
        frames = re.findall(rf"{label} frame (\d+) \({re.escape(school)}\)", log)
        if len(frames) != 1:
            raise ValueError(f"{school} needs exactly one {label} marker. Capture one complete clip per school.")
        markers.append(int(frames[0]))
    start, clean, end = markers
    if not 0 < start < clean < end:
        raise ValueError(f"{school} has an incomplete exit or no clean hold")
    return start - 1, end - 1


def main() -> None:
    seg, out, fps = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve(), int(sys.argv[3])
    inputs, chains, labels = [], [], []
    duration = 0
    for k, name in enumerate(sys.argv[4:]):
        a, b = window((seg / f"{name}.log").read_text(encoding="utf-8", errors="replace"), name)
        inputs += ["-i", str(seg / f"{name}.avi")]
        duration += b - a
        label = f"Wall form  {k + 1}/{len(sys.argv) - 4}"
        s0 = round(a / fps * RATE)
        s1 = s0 + round((b - a) / fps * RATE)
        chains.append(
            f"[{k}:v]trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,fps={fps},"
            f"drawtext=fontfile={FONT}:text='{label}':x=24:y=20:fontsize=h/42:fontcolor=white@0.75:box=1:boxcolor=black@0.35:boxborderw=6,"
            f"format=yuv420p[v{k}];"
            f"[{k}:a]aresample={RATE},atrim=start_sample={s0}:end_sample={s1},asetpts=PTS-STARTPTS,apad=whole_len={s1 - s0}[a{k}]")
        labels.append(f"[v{k}][a{k}]")
        print(name, a, b, (b - a) / fps)
    graph = ";".join(chains) + ";" + "".join(labels) + f"concat=n={len(labels)}:v=1:a=1[v][a]"
    cmd = [os.environ.get("FFMPEG", "ffmpeg"), "-v", "error", "-y"] + inputs + ["-filter_complex", graph, "-map", "[v]", "-map", "[a]", "-r", str(fps),
           "-c:v", "libx264", "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "160k", "-ac", "2", "-ar", str(RATE), "-movflags", "+faststart", out]
    subprocess.run(cmd, cwd=ROOT, check=True)
    print(f"Kept {duration} frames ({duration / fps:.3f} s)")


if __name__ == "__main__":
    main()
