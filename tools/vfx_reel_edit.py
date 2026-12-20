#!/usr/bin/env python3
"""Cut the VFX lab's Movie Maker segments into one labelled video, keeping picture and sound in sync.

Each segment is one run of tests/vfx_bolts.gd under --write-movie (VFX_SCENE=reel or feel): SEGDIR/<name>.avi with its log
SEGDIR/<name>.log, whose "CUT in frame N" / "CUT out frame M" lines mark the part to keep.

Sync (fix round 1): every segment is cut from the uncompressed AVI (PCM audio) in ONE ffmpeg filter graph: its audio is
trimmed by sample count to exactly its video length (frames / fps x 48000), the segments are joined with the concat filter,
and the result is encoded to H.264 + AAC once. (Encoding each segment to AAC and joining them with -c copy added the
encoder's priming padding at every join: the sound drifted 0 -> 133 ms late across the six bolts.)

It also writes OUT.json: per segment its log, its cut and the frame it starts at in OUT, for tools/av_sync_check.py.

  python3 tools/vfx_reel_edit.py SEGDIR OUT.mp4 FPS name:label [name@a-b:label] ...
"""
import json
import re
import subprocess
import sys

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
RATE = 48000


def main() -> None:
    seg, out, fps = sys.argv[1], sys.argv[2], int(sys.argv[3])
    items = [a.split(":", 1) for a in sys.argv[4:]]
    inputs, chains, labels, manifest = [], [], [], []
    at = 0
    for name, lab in items:
        rng = None
        if "@" in name:
            name, r = name.split("@")
            rng = [int(x) for x in r.split("-")]
        log = open(f"{seg}/{name}.log").read()
        ins = [int(x) for x in re.findall(r"CUT in frame (\d+)", log)]
        outs = [int(x) for x in re.findall(r"CUT out frame (\d+)", log)]
        if rng:
            ins, outs = [rng[0]], [rng[1]]
        for k, (a, b) in enumerate(zip(ins, outs)):
            idx = len(inputs)
            inputs += ["-i", f"{seg}/{name}.avi"]
            txt = lab.split("|")[k] if "|" in lab else lab
            tf = f"{seg}/_{name}_{k}.txt"
            open(tf, "w").write(txt)
            n = b - a
            s0 = round(a / fps * RATE)
            s1 = s0 + round(n / fps * RATE)
            chains.append(
                f"[{idx}:v]trim=start_frame={a}:end_frame={b},setpts=PTS-STARTPTS,fps={fps},"
                f"drawtext=fontfile={FONT}:textfile={tf}:x=28:y=24:fontsize=h/36:fontcolor=white@0.8:box=1:boxcolor=black@0.4:boxborderw=6,"
                f"format=yuv420p[v{idx}];"
                f"[{idx}:a]aresample={RATE},atrim=start_sample={s0}:end_sample={s1},asetpts=PTS-STARTPTS,"
                f"apad=whole_len={s1 - s0}[a{idx}]")
            labels.append(f"[v{idx}][a{idx}]")
            manifest.append({"log": f"{seg}/{name}.log", "name": name, "seg": k, "cut_in": a, "cut_out": b, "out_start": at, "frames": n})
            print(name, k, a, b, n / fps)
            at += n
    graph = ";".join(chains) + ";" + "".join(labels) + f"concat=n={len(labels)}:v=1:a=1[v][a]"
    cmd = ["ffmpeg", "-v", "error", "-y"] + inputs + ["-filter_complex", graph, "-map", "[v]", "-map", "[a]", "-r", str(fps),
           "-c:v", "libx264", "-preset", "medium", "-crf", "18", "-pix_fmt", "yuv420p",
           "-c:a", "aac", "-b:a", "192k", "-ac", "2", "-ar", str(RATE), "-movflags", "+faststart", out]
    subprocess.run(cmd, check=True)
    json.dump({"fps": fps, "rate": RATE, "segments": manifest}, open(out.rsplit(".", 1)[0] + ".json", "w"), indent=1)
    print(subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", out],
                         capture_output=True, text=True).stdout.strip())


if __name__ == "__main__":
    main()
