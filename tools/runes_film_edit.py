#!/usr/bin/env python3
"""Join the per-school tests/runes_film.gd clips (D/<school>.avi + .log, one school per run: ONLY=<school>) into the reel, and build the contact sheet.
  python3 edit.py D OUT.mp4 SHEET.png"""
import json
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONTB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
SHEET_S = [0.0, 0.15, 0.35, 0.6, 0.9, 1.25, 1.65, 2.0]
FPS = 30
LEAD_S = 1.4

d, out_mp4, out_png = sys.argv[1], sys.argv[2], sys.argv[3]
clips = []
for sc in SCHOOLS:
    log = open(f"{d}/{sc}.log").read()
    a = int(re.findall(r"CUT in frame (\d+)", log)[0])
    b = int(re.findall(r"CUT out frame (\d+)", log)[0])
    sh = [int(f) for _s, _i, f, _t in re.findall(r"SHEET (\w+) (\d+) (\d+) ([\d.]+)", log)]
    m = json.loads(re.findall(r"MEASURE \w+ (\{.*\})", log)[0])
    # (fix round 7, the critic's pacing: the take opens LEAD_S before his step: the living glyph and his walk onto it, not the
    # carve's whole wait)
    if sh:
        a = max(a, sh[0] - int(LEAD_S * FPS))
    clips.append({"school": sc, "a": a, "b": b, "sheet": sh, "m": m})
    print(sc, a, b, round((b - a) / FPS, 2), "s", sh, json.dumps(m))
json.dump(clips, open(f"{d}/cuts.json", "w"), indent=1)
# (fix round 8, the critic: the waiting rune far away was never shown) D/range.avi + range.log (RANGE_SHOW=1): opens the reel
rng = None
try:
	rl = open(f"{d}/range.log").read()
	rng = (int(re.findall(r"RANGE in frame (\d+)", rl)[0]), int(re.findall(r"RANGE out frame (\d+)", rl)[0]))
	print("range", rng)
except (OSError, IndexError):
	pass

# Each school: the take, then a slow-motion replay of its push (fix round 6, the critic's pacing: the waits trimmed in the
# film, the saved time on the push). The replay runs from REPLAY_PRE before the push (the step; the release for the holds:
# ice's root, telekinesis's hang) to REPLAY_POST after it, at REPLAY_SPEED, captioned.
REPLAY_PRE, REPLAY_POST, REPLAY_SPEED = 0.2, 1.2, 0.4
inputs, chains, labels = [], [], []
for k, c in enumerate(clips):
    inputs += ["-i", f"{d}/{c['school']}.avi"]
    step = c["sheet"][0] if c["sheet"] else c["a"]
    push = step + int(round(float(c["m"].get("hold", 0.0)) * FPS))
    r0 = max(c["a"], push - int(REPLAY_PRE * FPS))
    r1 = min(c["b"], push + int(REPLAY_POST * FPS))
    tf = f"{d}/_replay.txt"
    open(tf, "w").write("replay  x%.1f" % REPLAY_SPEED)
    chains.append(f"[{k}:v]split[s{k}a][s{k}b]")
    chains.append(f"[s{k}a]trim=start_frame={c['a']}:end_frame={c['b']},setpts=PTS-STARTPTS,fps={FPS},format=yuv420p[v{k}]")
    chains.append(f"[s{k}b]trim=start_frame={r0}:end_frame={r1},setpts=(PTS-STARTPTS)/{REPLAY_SPEED},fps={FPS},"
                  f"drawtext=fontfile={FONT}:textfile={tf}:x=w-tw-28:y=24:fontsize=h/30:fontcolor=white@0.85:box=1:boxcolor=black@0.4:boxborderw=8,"
                  f"format=yuv420p[r{k}]")
    labels.append(f"[v{k}][r{k}]")
nseg = 2 * len(clips)
if rng:
	inputs += ["-i", f"{d}/range.avi"]
	k = len(clips)
	chains.append(f"[{k}:v]trim=start_frame={rng[0]}:end_frame={rng[1]},setpts=PTS-STARTPTS,fps={FPS},format=yuv420p[rg]")
	labels.insert(0, "[rg]")
	nseg += 1
graph = ";".join(chains) + ";" + "".join(labels) + f"concat=n={nseg}:v=1:a=0[v]"
subprocess.run(["ffmpeg", "-v", "error", "-y"] + inputs + ["-filter_complex", graph, "-map", "[v]", "-r", str(FPS), "-c:v", "libx264",
                "-preset", "medium", "-crf", "20", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out_mp4], check=True)

TW, TH, LW, CAP = 360, 168, 300, 22  # (TW:TH = the crop's 2.14)
CROP = "crop=1600:747:0:90"  # (the 4.6 m side camera: the whole width, the sky and the caption trimmed)
GAME = {"fire": "Fire Snare", "water": "Water Snare", "earth": "Stone Snare", "air": "Wind Snare", "ice": "Frost Snare", "telekinesis": "Mind-Hand Snare", "blades": "Razor Snare"}
img = Image.new("RGB", (LW + TW * 8, 30 + (TH + CAP) * len(clips)), (18, 18, 22))
dr = ImageDraw.Draw(img)
fb, fs, ft = ImageFont.truetype(FONTB, 20), ImageFont.truetype(FONT, 15), ImageFont.truetype(FONT, 14)
dr.text((8, 6), "Runes in play: a medium rune, the foe steps on it. 8 frames from the step to 2 s after (cropped to the action). Push = change of his centre-of-mass speed at the push.", font=fs, fill=(230, 230, 230))
for r, c in enumerate(clips):
    y = 30 + r * (TH + CAP)
    for i, f in enumerate(c["sheet"][:8]):
        p = f"{d}/_t.png"
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f"{d}/{c['school']}.avi", "-vf", f"select=eq(n\\,{f}),{CROP},scale={TW}:{TH}",
                        "-vsync", "0", "-frames:v", "1", p], check=True)
        img.paste(Image.open(p), (LW + i * TW, y))
        dr.text((LW + i * TW + 4, y + TH + 3), f"+{SHEET_S[i]:.2f} s", font=ft, fill=(200, 200, 200))
    m = c["m"]
    name = GAME[c["school"]]
    lines = [f"push {m['push_mps']:.2f} m/s", f"rise {m['rise']:.2f} m, travel {m['travel']:.2f} m", f"tier {m['tier_name']}",
             f"hold {m['hold']:.2f} s" if m["hold"] > 0 else "hold -", f"leaves {', '.join(m['statuses'])}",
             f"leg voxels off {m['lost']}, severed {'yes' if m['severed'] else 'no'}"]
    dr.text((8, y + 4), name, font=fb, fill=(255, 255, 255))
    dr.text((8 + dr.textlength(name, font=fb) + 8, y + 9), f"({c['school']})", font=ft, fill=(170, 170, 170))
    for j, t in enumerate(lines):
        dr.text((8, y + 32 + j * 21), t, font=fs, fill=(220, 220, 220))
img.save(out_png)
print(img.size)
