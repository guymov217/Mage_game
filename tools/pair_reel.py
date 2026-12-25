#!/usr/bin/env python3
"""One film of many unique pairs, every one filmed the same way (tests/film_pairs.gd, the standard take).

    tools/pair_reel.py --out reel.mp4 --work DIR water+fire fire+water ...     (names on the picture)
    tools/pair_reel.py --out blind.mp4 --work DIR --blind --shuffle 7 ...      (no names, no drawing; the key goes to DIR/key.txt)

    tools/pair_reel.py ... water+earth:2                                       (only that take of the pair: 0 the lane, 1 close by, 2 the Wall)

Takes that are already in --work are not filmed again, so the named reel and the blind one come from the same frames.
"""
import argparse, os, random, re, subprocess, sys

FPS = 24
ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def film(pair, work, godot):
    pair, _, take = pair.partition(":")
    only, name = take, pair + ("_" + take if take else "")
    mp4, log = (os.path.join(work, name + e) for e in (".mp4", ".log"))
    if os.path.exists(mp4):
        return mp4, log
    avi = os.path.join(work, name + ".avi")
    env = dict(os.environ, PAIR=pair, CAST=only)
    with open(log, "w") as out:
        subprocess.run(["xvfb-run", "-a", "-s", "-screen 0 1600x900x24", godot, "--path", ROOT, "--resolution", "1600x900", "--fixed-fps", str(FPS),
                        "--write-movie", avi, "--", "--probe", "film_pairs"], env=env, stdout=out, stderr=subprocess.STDOUT, timeout=5400)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", avi, "-c:v", "libx264", "-crf", "17", "-g", "12", "-pix_fmt", "yuv420p", "-c:a", "aac", mp4], check=True)
    os.remove(avi)
    return mp4, log


def takes(log):
    text = open(log, errors="replace").read()
    for bad in re.findall(r"FILM BAD .*|SCRIPT ERROR.*", text):
        print(os.path.basename(log), bad)
    return [tuple(map(int, t)) for t in re.findall(r"FILM take \d+ (\d+) (\d+) (\d+)", text)]


def title(pair):
    import json
    pair = pair.partition(":")[0]
    row = json.load(open(os.path.join(ROOT, "data/pairs.json")))[pair]
    name = os.path.basename(row["script"])[:-3].replace("_", " ").capitalize()
    a, b = (s.capitalize() for s in pair.split("+"))
    return "%s + %s   %s" % (a, b, name)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("pairs", nargs="+")
    p.add_argument("--out", required=True)
    p.add_argument("--work", required=True)
    p.add_argument("--blind", action="store_true")
    p.add_argument("--shuffle", type=int)
    p.add_argument("--godot", default=os.environ.get("GODOT", "/opt/godot/Godot_v4.7.2-stable_linux.x86_64"))
    a = p.parse_args()
    os.makedirs(a.work, exist_ok=True)
    pairs = list(a.pairs)
    if a.shuffle is not None:
        random.Random(a.shuffle).shuffle(pairs)
    parts = []
    for n, pair in enumerate(pairs, 1):
        mp4, log = film(pair, a.work, a.godot)
        for i, (began, fired, end) in enumerate(takes(log)):
            start = fired + 1 if a.blind or i > 0 or ":" in pair else began + 4     # (between two takes the picture is switched off)
            text = "%d" % n if a.blind else title(pair)
            part = os.path.join(a.work, "part_%02d_%d.mp4" % (n, i))
            cut = "trim=start_frame=%d:end_frame=%d,setpts=PTS-STARTPTS,drawtext=text='%s':fontsize=40:fontcolor=white:borderw=3:bordercolor=black@0.8:x=(w-text_w)/2:y=h-90" % (start, end, text)
            snd = "atrim=start=%f:end=%f,asetpts=PTS-STARTPTS" % (start / FPS, end / FPS)
            subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", mp4, "-vf", cut, "-af", snd, "-r", str(FPS), "-c:v", "libx264", "-crf", "19",
                            "-pix_fmt", "yuv420p", "-c:a", "aac", part], check=True)
            parts.append(part)
    lst = os.path.join(a.work, "parts.txt")
    open(lst, "w").write("".join("file '%s'\n" % os.path.abspath(x) for x in parts))
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-c:v", "libx264", "-crf", "20", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-movflags", "+faststart", a.out], check=True)
    if a.blind:
        open(os.path.join(a.work, "key.txt"), "w").write("".join("%d %s\n" % (n, x) for n, x in enumerate(pairs, 1)))


if __name__ == "__main__":
    sys.exit(main())
