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
    stem = os.path.basename(row["script"])[:-3]
    # These two internal keys predate the second wave. Black Ice is
    # Shadow then Ice in the spell book, never Water then Ice.
    name = {"water+ice": "Freezing", "shadow+ice": "Black Ice"}.get(pair, stem.replace("_", " ").title())
    a, b = (s.capitalize() for s in pair.split("+"))
    return "%s + %s   %s" % (a, b, name)


def batch_reel(args):
    """Cut a standard PAIR=a+b,c+d recording in one decode, preserving the game audio."""
    with open(args.session_log, encoding="utf8", errors="replace") as stream:
        log = stream.read()
    if re.search(r"FILM BAD|SCRIPT ERROR|^ERROR: (?!\d+ resources still in use at exit)", log, re.M):
        raise ValueError("failed take, see " + args.session_log)
    rate = re.search(r"@ (\d+) FPS", log)
    if not rate:
        raise ValueError("no recording frame rate")
    fps = int(rate.group(1))
    sessions = re.split(r"^FILM session (\S+)\s*$", log, flags=re.M)
    if sessions[1::2] != args.pairs:
        raise ValueError("log does not match requested pair order")
    labels, select, cuts, ids = [], [], [], []
    last_end = 0
    for n, (pair, session) in enumerate(zip(args.pairs, sessions[2::2]), 1):
        shots = re.findall(r"FILM take (\d+) (\d+) (\d+) (\d+)", session)
        clean = re.findall(r"FILM ok clean (\S+) (\S+)", session)
        if len(shots) != 3 or clean != [(pair, "bolt"), (pair, "bolt"), (pair, "wall")]:
            raise ValueError("expected two clean bolts and a wall from " + pair)
        label = str(n) if args.blind else title(pair)
        if not re.fullmatch(r"[a-zA-Z0-9 +]+", label):
            raise ValueError("invalid caption")
        first = int(shots[0][1])
        for i, shot in enumerate(shots, 1):
            number, began, fired, end = map(int, shot)
            if not (number == i and last_end <= began < fired < end):
                raise ValueError("invalid take boundaries")
            start = fired + 1 if args.blind or i > 1 else began + 4
            select.append(f"between(n,{start},{end - 1})")
            idx = len(ids)
            dur = (end - start) / fps
            cuts.append(f"[0:a]atrim=start={start/fps}:end={end/fps},asetpts=PTS-STARTPTS,"
                        f"afade=t=in:d=0.025,afade=t=out:st={dur - 0.045}:d=0.045[a{idx}]")
            ids.append(f"[a{idx}]")
            last_end = end
        font = ""
        if args.font:
            name = os.path.abspath(args.font).replace("\\", "/").replace(":", "\\:")
            if "'" in name:
                raise ValueError("invalid font path")
            font = f"fontfile='{name}':"
        labels.append(f"drawtext={font}text='{label}':fontsize=31:fontcolor=white:box=1:boxcolor=0x141325@0.85:"
                      f"boxborderw=13:x=(w-text_w)/2:y=h-72:enable='between(n,{first},{last_end-1})'")
    filters = ",".join(labels + ["select='" + "+".join(select) + "'", f"setpts=N/({fps}*TB)"])
    audio = ";".join(cuts + ["".join(ids) + f"concat=n={len(ids)}:v=0:a=1[a]"])
    cmd = [args.ffmpeg, "-nostdin", "-hide_banner", "-loglevel", "error", "-xerror", "-n"]
    subprocess.run(cmd + ["-i", args.recording, "-vf", filters, "-filter_complex", audio,
                         "-map", "0:v", "-map", "[a]", "-c:v", "libx264", "-preset", "veryfast", "-threads", "4",
                         "-crf", "16", "-pix_fmt", "yuv420p", "-c:a", "aac", "-b:a", "192k",
                         "-movflags", "+faststart", args.out], check=True)
    subprocess.run(cmd + ["-i", args.out, "-f", "null", "-"], check=True)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("pairs", nargs="+")
    p.add_argument("--out", required=True)
    p.add_argument("--work")
    p.add_argument("--recording", help="one standard AVI from film_pairs with comma-separated PAIR")
    p.add_argument("--session-log", help="Godot log for the same recording")
    p.add_argument("--font", help="optional caption font file for a recording")
    p.add_argument("--ffmpeg", default="ffmpeg")
    p.add_argument("--blind", action="store_true")
    p.add_argument("--shuffle", type=int)
    p.add_argument("--godot", default=os.environ.get("GODOT", "/opt/godot/Godot_v4.7.2-stable_linux.x86_64"))
    a = p.parse_args()
    if a.recording or a.session_log:
        if not a.recording or not a.session_log or a.shuffle is not None:
            p.error("give the recording and its log in original take order")
        return batch_reel(a)
    if not a.work:
        p.error("give --work for separate films")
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
