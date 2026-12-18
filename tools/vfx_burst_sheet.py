#!/usr/bin/env python3
"""Labelled contact sheets of the BURST lab's tiles (tests/vfx_burst.gd; bible 4.2).

    python3 tools/vfx_burst_sheet.py matrix <tiles dir> <out.png>   # schools (+ the spark floor) x gather/release/body/tail
    python3 tools/vfx_burst_sheet.py sizes  <tiles dir> <out.png>   # a fire Burst small / medium / great

The names on the sheet are the game's own, written by the lab into burst_names.json (the grammar's name builder); the
beat frames are the lab's (data/vfx_burst.json "burst.lab"). Deterministic: the same tiles give the same sheet.
"""
import json
import os
import sys

from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
BG = (14, 15, 22)
INK = (243, 234, 210)
DIM = (170, 164, 150)


def _font(name, size):
    return ImageFont.truetype(os.path.join(ROOT, "art", "fonts", name), size)


def _lab():
    with open(os.path.join(ROOT, "data", "vfx_burst.json")) as f:
        return json.load(f)["burst.lab"]["value"]


def _tile(path, w, h):
    if not os.path.exists(path):
        im = Image.new("RGB", (w, h), (40, 20, 20))
        ImageDraw.Draw(im).text((12, 12), "missing: " + os.path.basename(path), fill=(255, 120, 120), font=_font("AlegreyaSans-Regular.ttf", 18))
        return im
    return Image.open(path).convert("RGB").resize((w, h), Image.LANCZOS)


def matrix(tiles, out):
    lab = _lab()
    with open(os.path.join(tiles, "burst_names.json")) as f:
        names = json.load(f)
    tw, th, lw, hh, top = 480, 270, 250, 46, 64
    cols = [("gather", "gather: N-%d (glyph pours in, motes spiral)" % (6 - int(lab["gather_at"]))),
            ("release", "release + front: N+%d" % int(lab["release_after"])),
            ("body", "cone body: N+%d (held at 70%%)" % int(lab["body_after"])),
            ("tail", "tail: N+%d" % int(lab["tail_after"]))]
    rows = [(sc, names[sc], sc) for sc in SCHOOLS] + [("spark", names["spark"], "spark floor: zero mana, 50% size, no light"),
                                                      ("blades", "Blades", "no spell name yet: the school is\nnot in the grammar")]
    sheet = Image.new("RGB", (lw + tw * len(cols), top + hh + th * len(rows)), BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 14), "BURST (bible 4.2): the short cone in front of the caster, every MVP school, on a dummy wizard and props, in the courtyard", fill=INK, font=_font("Cinzel.ttf", 28))
    for i, (_, label) in enumerate(cols):
        d.text((lw + i * tw + 10, top + 10), label, fill=DIM, font=_font("AlegreyaSans-Medium.ttf", 21))
    for j, (key, name, note) in enumerate(rows):
        y = top + hh + j * th
        d.text((14, y + th // 2 - 34), name, fill=INK, font=_font("Cinzel.ttf", 25))
        d.multiline_text((14, y + th // 2 + 4), note.replace(": ", ":\n", 1), fill=DIM, font=_font("AlegreyaSans-Regular.ttf", 18))
        if key == "blades":
            # (the 7th MVP school is still being designed: its row says so instead of hiding the gap)
            d.rectangle((lw, y + 8, lw + tw * len(cols) - 8, y + th - 8), outline=(90, 86, 80), width=2)
            d.text((lw + 40, y + th // 2 - 40), "Blades: pending lookdev", fill=INK, font=_font("Cinzel.ttf", 34))
            d.text((lw + 40, y + th // 2 + 10), "the school is still being designed; its Burst (a fan of thin edge-lit slashes from the wand tip) lands with it in the VFX toolkit (TODO(blades) in burst_fx.gd)",
                   fill=DIM, font=_font("AlegreyaSans-Regular.ttf", 21))
            continue
        for i, (beat, _) in enumerate(cols):
            sheet.paste(_tile(os.path.join(tiles, "burst_%s_%s.png" % (key, beat)), tw, th), (lw + i * tw, y))
    sheet.save(out)
    print("saved", out, sheet.size)


def sizes(tiles, out):
    lab = _lab()
    with open(os.path.join(tiles, "burst_names.json")) as f:
        names = json.load(f)
    tw, th, lw, hh, top = 640, 360, 190, 64, 64
    strokes = ["small stroke", "medium stroke", "large stroke"]
    rows = [("release", "release + front\nN+%d" % (int(lab["release_after"]) + 2)), ("body", "cone body\nN+%d" % int(lab["body_after"]))]
    sheet = Image.new("RGB", (lw + tw * 3, top + hh + th * len(rows)), BG)
    d = ImageDraw.Draw(sheet)
    d.text((16, 14), "BURST sizes: the cone is 1.6 m x the stroke's size (spell.size_radius 1.0 / 1.5 / 2.2), its voxels step up with it", fill=INK, font=_font("Cinzel.ttf", 26))
    for s in range(3):
        d.text((lw + s * tw + 12, top + 6), names["size%d" % s], fill=INK, font=_font("Cinzel.ttf", 26))
        d.text((lw + s * tw + 12, top + 38), strokes[s], fill=DIM, font=_font("AlegreyaSans-Regular.ttf", 19))
    for j, (beat, label) in enumerate(rows):
        y = top + hh + j * th
        d.multiline_text((14, y + th // 2 - 24), label, fill=DIM, font=_font("AlegreyaSans-Medium.ttf", 22))
        for s in range(3):
            sheet.paste(_tile(os.path.join(tiles, "burst_size%d_%s.png" % (s, beat)), tw, th), (lw + s * tw, y))
    sheet.save(out)
    print("saved", out, sheet.size)


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] not in ("matrix", "sizes"):
        print(__doc__)
        sys.exit(2)
    {"matrix": matrix, "sizes": sizes}[sys.argv[1]](sys.argv[2], sys.argv[3])
