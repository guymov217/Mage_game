#!/usr/bin/env python3
"""Assemble tests/vfx_rune.gd stills. Run with VFX_SCENE=rune_matrix.

  python tools/vfx_rune_matrix.py SHOT_DIR OUT.png [tile_w] [--range]

The complete sheet includes casting, reaction and opponent views.
--range pairs each full 12 m view with a matching native-pixel crop.
The camera looks at the engraved centre. Both crops use the same box.
"""
import argparse
import json
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
BEATS = [
    ("carve", "Carving", "Three-quarter view"),
    ("wait", "Armed", "Three-quarter view"),
    ("trigger", "Warning", "Before impact"),
    ("burst", "Burst", "At the footfall"),
    ("reaction", "Body response", "Wide view"),
    ("aftermath", "Aftermath", "Three-quarter view"),
    ("foe_wait", "Approach", "Opponent’s eye"),
    ("foe_burst", "Burst", "Opponent’s eye"),
    ("wait_8m", "Armed", "8 m"),
    ("foe_12m", "Armed", "12 m"),
    ("trigger_12m", "Warning", "12 m"),
    ("caster_wait", "Armed", "Caster’s camera"),
]
RANGE = [
    ("foe_12m", "Armed", "Full frame"),
    ("foe_12m", "Armed", "Native pixels"),
    ("trigger_12m", "Warning", "Full frame"),
    ("trigger_12m", "Warning", "Native pixels"),
]
FONTS = Path(__file__).resolve().parents[1] / "art" / "fonts"


def font(size: int, bold: bool = False) -> ImageFont.FreeTypeFont:
    face = "Bold" if bold else "Regular"
    return ImageFont.truetype(str(FONTS / f"AlegreyaSans-{face}.ttf"), size)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("shots", type=Path)
    parser.add_argument("out", type=Path)
    parser.add_argument("tile_w", nargs="?", type=int, default=360)
    parser.add_argument("--range", action="store_true")
    args = parser.parse_args()
    d = args.shots
    cols = RANGE if args.range else BEATS
    names = json.loads((d / "rune_names.json").read_text(encoding="utf-8"))
    gp = d / "rune_glyph.json"
    glyph = json.loads(gp.read_text(encoding="utf-8")) if gp.exists() else {}
    # A run restricted to a single school still produces a complete row.
    schools = [sc for sc in SCHOOLS if any(d.glob(f"rune_{sc}_*.png"))]
    if not schools:
        parser.error("No Rune stills in the supplied folder")
    for sc in schools:
        for key, _, _ in cols:
            if not (d / f"rune_{sc}_{key}.png").is_file():
                parser.error(f"Missing {sc} {key} still")
            if key.endswith("_12m"):
                dist = glyph[f"rune_{sc}_{key}"]["dist_m"]
                if abs(dist - 12.0) > 0.01:
                    parser.error(f"{sc} {key} camera is {dist:.2f} m from the rune")
    with Image.open(d / f"rune_{schools[0]}_{cols[0][0]}.png") as first:
        w, h = first.size
    tw = min(w, args.tile_w)
    th = round(tw * h / w)
    left, top, gap = 246, 86, 5
    sheet = Image.new("RGB", (left + len(cols) * (tw + gap), top + len(schools) * (th + gap)), "#0E111B")
    dr = ImageDraw.Draw(sheet)
    title, label, small = font(29, True), font(24, True), font(19)
    ink, quiet, gold = "#F7F3E9", "#B9C7DA", "#F1CF90"
    dr.text((18, 28), "ORDAN", font=title, fill=gold, anchor="lm")
    dr.text((18, 57), "Rune warning at 12 m" if args.range else "Rune sequences", font=small, fill=quiet, anchor="lm")
    for j, (_, heading, view) in enumerate(cols):
        x = left + j * (tw + gap) + tw // 2
        dr.text((x, 28), heading, font=label, fill=ink, anchor="mm")
        dr.text((x, 57), view, font=small, fill=quiet, anchor="mm")
    for i, sc in enumerate(schools):
        y = top + i * (th + gap)
        dr.text((18, y + th // 2 - 15), names.get(sc, sc), font=label, fill=ink, anchor="lm")
        dr.text((18, y + th // 2 + 15), sc.capitalize(), font=small, fill=quiet, anchor="lm")
        for j, (key, _, view) in enumerate(cols):
            path = d / f"rune_{sc}_{key}.png"
            with Image.open(path) as source:
                if source.size != (w, h):
                    parser.error(f"Mismatched frame size for {path.name}")
                image = source.convert("RGB")
            if view == "Native pixels":
                x0, y0 = (w - tw) // 2, (h - th) // 2
                tile = image.crop((x0, y0, x0 + tw, y0 + th))
            else:
                tile = image.resize((tw, th), Image.Resampling.LANCZOS)
            sheet.paste(tile, (left + j * (tw + gap), y))
    sheet.save(args.out)
    print(args.out, sheet.size, len(schools), "schools")


if __name__ == "__main__":
    main()
