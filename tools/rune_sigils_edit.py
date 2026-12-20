#!/usr/bin/env python3
"""The rune sigils film and sheets (tests/rune_sigils_film.gd; docs/style/rune_sigils.md).

  python3 tools/rune_sigils_edit.py D OUT.mp4 SHEET.png [BEFORE_DIR AFTER_DIR BEFORE_AFTER.png]

D holds one Movie Maker clip per school (D/<school>.avi + D/<school>.log, ONLY=<school>); each log's "CUT in frame N" /
"CUT out frame M" marks the take and its "SHEET <school> <beat> <frame> <t>" lines the contact sheet's frames. The takes
are joined in school order into one H.264 yuv420p (crf 20) film with a small English title card in the corner; the sheet
has one row per school: carve, idle close, idle 12 m (a 2x crop round the sigil), trigger, scar.
BEFORE_DIR / AFTER_DIR: the waiting rune at 4 m from tests/runes_film.gd GLYPH_RANGE=1 RANGE_DIR (glyph_<school>_04m.png),
the old flat ring (before the sigils) and the carved sigil, side by side per school.
"""
import os
import re
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
FONTB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]
TITLE = {"fire": "Fire", "water": "Water", "earth": "Stone", "air": "Air", "ice": "Frost", "telekinesis": "Mind-hand",
         "blades": "Razor"}
BEATS = [("carve", "carve"), ("idle", "idle, close"), ("far12", "idle, 12 m (2x crop)"), ("trigger", "trigger"),
         ("scar", "scar")]
FPS = 30
W, H = 1600, 900


def frame(avi: str, n: int) -> Image.Image:
    out = subprocess.run(["ffmpeg", "-v", "error", "-i", avi, "-vf", f"select=eq(n\\,{n})", "-vframes", "1", "-f", "image2pipe",
                          "-vcodec", "png", "-"], capture_output=True, check=True).stdout
    from io import BytesIO
    return Image.open(BytesIO(out)).convert("RGB")


def main() -> None:
    d, out_mp4, out_png = sys.argv[1], sys.argv[2], sys.argv[3]
    clips = []
    for sc in SCHOOLS:
        log = open(f"{d}/{sc}.log").read()
        a = int(re.findall(r"CUT in frame (\d+)", log)[0])
        b = int(re.findall(r"CUT out frame (\d+)", log)[0])
        sh = {beat: int(f) for _s, beat, f, _t in re.findall(r"SHEET (\w+) (\w+) (\d+) ([\d.]+)", log)}
        clips.append({"school": sc, "a": a, "b": b, "sheet": sh})
        print(sc, a, b, round((b - a) / FPS, 2), "s", sh)
    # the film: every take cut from its AVI, a title card in the corner, joined, encoded once
    inputs, chains = [], []
    for k, c in enumerate(clips):
        inputs += ["-i", f"{d}/{c['school']}.avi"]
        label = f"{k + 1}/7  {TITLE[c['school']]} rune sigil"
        chains.append(f"[{k}:v]trim=start_frame={c['a']}:end_frame={c['b']},setpts=PTS-STARTPTS,scale={W}:{H},"
                      f"drawbox=x=24:y=ih-84:w=430:h=60:color=black@0.55:t=fill,"
                      f"drawtext=fontfile={FONTB}:text='{label}':x=40:y=h-70:fontsize=30:fontcolor=white[v{k}]")
    graph = ";".join(chains) + ";" + "".join(f"[v{k}]" for k in range(len(clips))) + f"concat=n={len(clips)}:v=1:a=0[out]"
    subprocess.run(["ffmpeg", "-y", "-v", "error", *inputs, "-filter_complex", graph, "-map", "[out]", "-r", str(FPS),
                    "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", "-movflags", "+faststart", out_mp4], check=True)
    # the contact sheet
    tw, th = 400, 225
    head = 40
    lab = 150
    sheet = Image.new("RGB", (lab + tw * len(BEATS), head + th * len(clips)), (14, 15, 20))
    dr = ImageDraw.Draw(sheet)
    fb = ImageFont.truetype(FONTB, 20)
    fn = ImageFont.truetype(FONT, 16)
    for j, (_k, name) in enumerate(BEATS):
        dr.text((lab + j * tw + 10, 10), name, font=fb, fill=(230, 230, 230))
    for i, c in enumerate(clips):
        dr.text((10, head + i * th + th // 2 - 12), TITLE[c["school"]], font=fb, fill=(230, 230, 230))
        for j, (k, _name) in enumerate(BEATS):
            if k not in c["sheet"]:
                dr.text((lab + j * tw + 10, head + i * th + 10), "(no frame)", font=fn, fill=(200, 80, 80))
                continue
            im = frame(f"{d}/{c['school']}.avi", c["sheet"][k])
            if k == "far12":
                # (a 2x crop round the sigil: the camera looks at it, a little above the frame's centre)
                cx, cy = im.width // 2, int(im.height * 0.53)
                im = im.crop((cx - im.width // 4, cy - im.height // 4, cx + im.width // 4, cy + im.height // 4))
            sheet.paste(im.resize((tw, th), Image.LANCZOS), (lab + j * tw, head + i * th))
    sheet.save(out_png)
    print("wrote", out_mp4, out_png)
    if len(sys.argv) >= 7:
        before_after(sys.argv[4], sys.argv[5], sys.argv[6])


def before_after(bd: str, ad: str, out: str) -> None:
    t = 420
    head = 44
    lab = 150
    img = Image.new("RGB", (lab + 2 * t, head + t * len(SCHOOLS)), (14, 15, 20))
    dr = ImageDraw.Draw(img)
    fb = ImageFont.truetype(FONTB, 20)
    fn = ImageFont.truetype(FONT, 16)
    dr.text((lab + 10, 12), "before: the flat ring (4 m)", font=fb, fill=(230, 230, 230))
    dr.text((lab + t + 10, 12), "after: the carved sigil (4 m)", font=fb, fill=(230, 230, 230))
    for i, sc in enumerate(SCHOOLS):
        dr.text((10, head + i * t + t // 2 - 12), TITLE[sc], font=fb, fill=(230, 230, 230))
        for j, dd in enumerate([bd, ad]):
            p = f"{dd}/glyph_{sc}_04m.png"
            if not os.path.exists(p):
                dr.text((lab + j * t + 10, head + i * t + 10), "(missing)", font=fn, fill=(200, 80, 80))
                continue
            im = Image.open(p).convert("RGB")
            s = min(t / im.width, t / im.height)
            im = im.resize((max(1, int(im.width * s)), max(1, int(im.height * s))), Image.LANCZOS)
            img.paste(im, (lab + j * t + (t - im.width) // 2, head + i * t + (t - im.height) // 2))
    img.save(out)
    print("wrote", out)


if __name__ == "__main__":
    main()
