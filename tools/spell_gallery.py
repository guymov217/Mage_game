#!/usr/bin/env python3
"""Strips and sheets of the spells' pictures (tests/spell_gallery.gd): one strip a pair, its name below, twelve strips a sheet.

    tools/spell_gallery.py plan [--form bolt]                 the order in which the 756 pairs are taken, one a line
    tools/spell_gallery.py strips --raw DIR --out DIR         a strip of every pair that has pictures and none yet, then the sheets

The plan takes the 28 first schools in turn, each time with the next partner, so that every school is seen first AND second early.
"""
import argparse, json, os, sys
from PIL import Image, ImageChops, ImageDraw, ImageFont, ImageStat

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
W, H, BAR = 480, 270, 34


def names():
    rows = json.load(open(os.path.join(ROOT, "data/pairs.json")))
    return {k: v for k, v in rows.items() if "+" in k and not k.endswith("+")}


def plan(form):
    rows = names()
    schools = sorted({k.split("+")[0] for k in rows})
    n = len(schools)
    out = []
    for step in range(1, n):
        for i, first in enumerate(schools):
            pair = first + "+" + schools[(i + step) % n]
            if pair in rows and form in rows[pair]["forms"]:
                out.append(pair)
    return out


def font(size, bold=False):
    for f in (["DejaVuSans-Bold.ttf"] if bold else []) + ["DejaVuSans.ttf"]:
        try:
            return ImageFont.truetype(f, size)
        except OSError:
            pass
    return ImageFont.load_default(size)


def change(a, b):
    """How much of the picture is another one now, in per cent of its area."""
    d = ImageChops.difference(a.convert("RGB").resize((320, 180)), b.convert("RGB").resize((320, 180))).convert("L")
    return round(100.0 * ImageStat.Stat(d.point(lambda v: 255 if v > 24 else 0)).mean[0] / 255.0, 1)


def strip(raw, pair, title, out):
    row = json.load(open(f"{raw}/{pair}.json"))
    shots = [f"{raw}/{pair}_{i}.png" for i in range(1, 5)]
    shots = [Image.open(s).convert("RGB") for s in shots if os.path.exists(s)]
    at = ["%.2f s" % v for v in row["at"]]
    if len(shots) == 3 and os.path.exists(f"{raw}/{pair}_0.png"):          # (it touched him before anything could be taken in flight)
        shots.insert(0, Image.open(f"{raw}/{pair}_0.png").convert("RGB"))
        at.insert(0, "before the release")
    if len(shots) < 4:
        return row, False
    pic = Image.new("RGB", (W * 4 + 6, H + BAR), (16, 16, 18))
    pen = ImageDraw.Draw(pic)
    for i, s in enumerate(shots):
        pic.paste(s.resize((W, H), Image.LANCZOS), (i * (W + 2), 0))
        pen.text((i * (W + 2) + 6, H - 18), at[i], fill=(255, 255, 255), font=font(12), stroke_width=2, stroke_fill=(0, 0, 0))
    a, b = pair.split("+")
    pen.text((8, H + 5), f"{a} + {b}   {title}", fill=(255, 240, 205), font=font(20, True))
    met = "touched him at %.2f s (%s)" % (row["contact"], row["how"]) if row["contact"] >= 0 else "NEVER TOUCHED HIM"
    note = f"{row['form']}   {met}   hits {row['hits']}   voxels lost {row['voxels_lost']}   moved {row['moved']} m   {row['state']}"
    pen.text((W * 4 - 4 - pen.textlength(note, font=font(14)), H + 9), note, fill=(180, 180, 186), font=font(14))
    pic.save(out, quality=88)
    before = f"{raw}/{pair}_0.png"
    if os.path.exists(before):
        row["seen_in_flight"] = change(Image.open(before), shots[0])
    for i in range(5):                                        # (the disk is small: the strip is what is kept)
        if os.path.exists(f"{raw}/{pair}_{i}.png"):
            os.remove(f"{raw}/{pair}_{i}.png")
    return row, True


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("what", choices=["plan", "strips"])
    ap.add_argument("--form", default="bolt")
    ap.add_argument("--raw")
    ap.add_argument("--out")
    a = ap.parse_args()
    order = plan(a.form)
    if a.what == "plan":
        print("\n".join(order))
        return
    rows = names()
    os.makedirs(a.out + "/sheets", exist_ok=True)
    tail = "" if a.form == "bolt" else "_" + a.form
    facts_at = f"{a.out}/facts{tail}.json"
    facts = json.load(open(facts_at)) if os.path.exists(facts_at) else {}
    have = []
    for pair in order:
        jpg = f"{a.out}/{pair}{tail}.jpg"
        if not os.path.exists(jpg) and os.path.exists(f"{a.raw}/{pair}.json"):
            title = os.path.basename(rows[pair]["script"])[:-3].replace("_", " ").title()
            facts[pair], _ = strip(a.raw, pair, title, jpg)
        if os.path.exists(jpg):
            have.append(jpg)
    json.dump(facts, open(facts_at, "w"), indent=0)
    for k in range(0, len(have), 12):
        sheet = f"{a.out}/sheets/sheet{tail}_{k // 12 + 1:02d}.jpg"
        if os.path.exists(sheet) and (k + 12 <= len(have)) and os.path.getmtime(sheet) >= max(map(os.path.getmtime, have[k:k + 12])):
            continue
        tiles = [Image.open(p) for p in have[k:k + 12]]
        w, h = tiles[0].size
        pic = Image.new("RGB", (w, (h + 6) * len(tiles)), (0, 0, 0))
        for i, tile in enumerate(tiles):
            pic.paste(tile, (0, i * (h + 6)))
        pic.save(sheet, quality=82)
    print(f"{len(have)} strips, {len(facts)} pairs with facts")


if __name__ == "__main__":
    sys.exit(main())
