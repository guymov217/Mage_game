#!/usr/bin/env python3
"""Join the new-forms lab's Movie Maker clips (tests/vfx_new_forms.gd, VFX_SCENE=nf_reel, one form per run) into one video.

Each clip is SEGDIR/<form>.avi with its log SEGDIR/<form>.log; every "CUT in frame N (moment)" / "CUT out frame M (moment)"
pair in the log is one moment to keep (one school's spell, from the cast to the end of its last beat). The clips already
carry their captions (the spells' game names, drawn in the lab from the grammar's own builder); this adds only a small
form label in the corner.

As tools/vfx_wall_edit.py: every piece is cut from the uncompressed AVI (PCM audio) in ONE ffmpeg filter graph, its audio
trimmed by sample count to its video length, joined with the concat filter and encoded once (H.264 yuv420p crf 20, AAC),
so the sound stays in sync across the joins.

  python3 tools/vfx_new_forms_edit.py SEGDIR OUT.mp4 FPS form [form ...]
"""
import re
import subprocess
import sys

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
RATE = 48000
LABEL = {"mark": "Mark form", "tether": "Tether form", "orbit": "Orbit form"}


def main() -> None:
    seg, out, fps = sys.argv[1], sys.argv[2], int(sys.argv[3])
    forms = sys.argv[4:]
    inputs, chains, labels = [], [], []
    k = 0
    for i, form in enumerate(forms):
        log = open(f"{seg}/{form}.log").read()
        ins = re.findall(r"CUT in frame (\d+) \((\S+)\)", log)
        outs = dict((n, int(f)) for f, n in re.findall(r"CUT out frame (\d+) \((\S+)\)", log))
        inputs += ["-i", f"{seg}/{form}.avi"]
        tf = f"{seg}/_{form}_label.txt"
        open(tf, "w").write(f"{LABEL.get(form, form)}  {i + 1}/{len(forms)}")
        for a_s, name in ins:
            if name not in outs:
                continue
            a, b = int(a_s), outs[name]
            s0 = round(a / fps * RATE)
            s1 = s0 + round((b - a) / fps * RATE)
            chains.append(
                f"[{i}:v]trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,fps={fps},"
                f"drawtext=fontfile={FONT}:textfile={tf}:x=24:y=20:fontsize=h/42:fontcolor=white@0.75:box=1:boxcolor=black@0.35:boxborderw=6,"
                f"format=yuv420p[v{k}];"
                f"[{i}:a]aresample={RATE},atrim=start_sample={s0}:end_sample={s1},asetpts=PTS-STARTPTS,apad=whole_len={s1 - s0}[a{k}]")
            labels.append(f"[v{k}][a{k}]")
            print(form, name, a, b, round((b - a) / fps, 2))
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
