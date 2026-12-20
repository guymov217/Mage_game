#!/usr/bin/env python3
"""Compare a complete vfx_variants run, optionally with a second ONLY=grade pass.

    python tools/vfx_variants_sheet.py <SHOT_DIR> <output-dir> [grade-dir]
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[1]
FONTS = ROOT / "art/fonts"
GOLD = "#ecc68a"
IVORY = "#e5e7ea"
QUIET = "#a5b6ce"


def sheet(src, schools, kind, title, hint, columns, output):
    width = {"mix": 288, "grade": 352, "charge": 400, "size": 448}[kind]
    height = width * 9 // 16
    dx, dy = width + 6, height + 6
    left, top = 184, 156
    paper = Image.new("RGB", (left + dx * len(columns) + 18, top + dy * len(schools) + 20), "#0b111d")
    draw = ImageDraw.Draw(paper)
    heading = ImageFont.truetype(str(FONTS / "Cinzel.ttf"), 38)
    label = ImageFont.truetype(str(FONTS / "AlegreyaSans-Bold.ttf"), 25)
    body = ImageFont.truetype(str(FONTS / "AlegreyaSans-Medium.ttf"), 24)
    draw.text((24, 14), "ORDAN   /   " + title, fill=GOLD, font=heading)
    draw.text((26, 70), hint, fill=QUIET, font=body)
    for i, (_, name) in enumerate(columns):
        draw.text((left + i * dx + width // 2, 129), name, fill=IVORY, font=label, anchor="mm")
    for j, school in enumerate(schools):
        y = top + j * dy
        draw.text((22, y + height // 2), school.title(), fill=GOLD, font=label, anchor="lm")
        for i, (suffix, _) in enumerate(columns):
            x = left + i * dx
            with Image.open(src / f"{kind}_{school}_{suffix}.png") as tile:
                paper.paste(tile.resize((width, height), Image.Resampling.LANCZOS), (x, y))
            if kind == "mix" and i == j:
                draw.rectangle((x - 2, y - 2, x + width + 1, y + height + 1), outline="#b59864", width=2)
    paper.save(output)
    print(output.name, paper.size)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tiles", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("grades", type=Path, nargs="?")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    schools = json.loads((ROOT / "data/vfx.json").read_text("utf-8"))["vfx.bolt_schools"]["value"]
    sheet(args.tiles, schools, "size", "Gesture size", "Same camera and charge, six animation frames before release.",
          list(enumerate(["Small", "Medium", "Large"])), args.out / "spell_sizes.png")
    sheet(args.tiles, schools, "charge", "Charge", "Medium bolt held at the same point before release. The multiplier measures energy.",
          [(n, f"{n/10:.1f}x") for n in (10, 15, 20, 25)], args.out / "spell_charge.png")
    sheet(args.grades or args.tiles, schools, "grade", "Release", "Three animation frames after release. Recoil and echoes are easier to read in motion.",
          [(n, n.title()) for n in ("clean", "perfect", "crumble", "backfire", "echo")], args.out / "spell_quality.png")
    sheet(args.tiles, schools, "mix", "Ordered pairs", "Rows show the first school. Columns add the second. Gold outlines mark same-school controls.",
          [(s, s.title()) for s in schools], args.out / "spell_mixes_matrix.png")


if __name__ == "__main__":
    main()
