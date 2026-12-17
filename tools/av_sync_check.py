#!/usr/bin/env python3
"""Check that every sound in an edited VFX video starts on its picture's frame (bible 1.1: key frames in sync within 1 frame).

Reads OUT.json from tools/vfx_reel_edit.py, the lab logs it lists ("CUE <cue> frame <director frame> want <frame> <file>"
and "FRAMES lab <n> director <m>", which maps the director's frames to the movie's), and the edited video's audio. For each
cue that played a file inside a segment's cut it finds the audio onset (5 ms hops, a rise of RISE_DB over the hops before
it) near the cue's frame and reports the lag in video frames. Exit 1 if any lag is over MAX_LAG frames.

  python3 tools/av_sync_check.py OUT.mp4 [--max-lag 1]
"""
import json
import re
import subprocess
import sys

import numpy as np

HOP_S = 0.005
RISE_DB = 10.0
FLOOR_DB = -60.0
SEARCH = (-2, 8)       # frames round the cue's frame to look for the onset in


def envelope(path: str, rate: int) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", path, "-vn", "-ac", "1", "-ar", str(rate), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    x = np.frombuffer(raw, dtype=np.float32)
    hop = int(rate * HOP_S)
    n = len(x) // hop
    rms = np.sqrt(np.mean(x[: n * hop].reshape(n, hop) ** 2, axis=1) + 1e-12)
    return 20.0 * np.log10(rms)


def main() -> int:
    mp4 = sys.argv[1]
    max_lag = float(sys.argv[sys.argv.index("--max-lag") + 1]) if "--max-lag" in sys.argv else 1.0
    man = json.load(open(mp4.rsplit(".", 1)[0] + ".json"))
    fps, rate = man["fps"], man["rate"]
    db = envelope(mp4, rate)
    worst = 0.0
    rows = []
    for sg in man["segments"]:
        log = open(sg["log"]).read()
        m = re.search(r"FRAMES lab (\d+) director (\d+)", log)
        if not m:
            print(f"{sg['name']}: no FRAMES line (re-render with the current tests/vfx_bolts.gd)")
            continue
        off = int(m.group(1)) - int(m.group(2))
        seen = set()
        for cue, df, path in re.findall(r"CUE (\S+) frame (\d+) want \d+ ?(\S*)", log):
            if not path:
                continue                      # a gap: nothing played
            movie_f = int(df) + off - 1       # (the movie's frame 0 is the lab's frame 1)
            if not (sg["cut_in"] <= movie_f < sg["cut_out"]) or movie_f in seen:
                continue
            seen.add(movie_f)
            t = (sg["out_start"] + movie_f - sg["cut_in"]) / fps
            h0 = max(1, int((t + SEARCH[0] / fps) / HOP_S))
            h1 = min(len(db) - 1, int((t + SEARCH[1] / fps) / HOP_S))
            onset = None
            for h in range(h0, h1 + 1):
                base = np.min(db[max(0, h - 6): h])
                if db[h] > FLOOR_DB and db[h] - base >= RISE_DB:
                    onset = h * HOP_S
                    break
            if onset is None:
                rows.append((sg["name"], cue, movie_f, t, None))
                continue
            lag = (onset - t) * fps
            worst = max(worst, abs(lag))
            rows.append((sg["name"], cue, movie_f, t, lag))
    for name, cue, mf, t, lag in rows:
        print(f"{name:12s} {cue:16s} movie frame {mf:5d}  t {t:7.3f} s  " + ("no onset found" if lag is None else f"lag {lag:+.2f} frames"))
    found = [r for r in rows if r[4] is not None]
    print(f"{len(found)}/{len(rows)} cues measured; worst |lag| {worst:.2f} frames (max {max_lag})")
    return 0 if worst <= max_lag else 1


if __name__ == "__main__":
    sys.exit(main())
