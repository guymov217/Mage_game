#!/usr/bin/env python3
"""The WALL lab's deliverable sheets from its tiles (tests/vfx_wall.gd, VFX_SCENE=wall_matrix / wall_lineup).

  python3 tools/vfx_wall_sheets.py matrix SHOTDIR OUT.png   schools x rise / hold / damaged / break / aftermath
  python3 tools/vfx_wall_sheets.py lineup SHOTDIR OUT.png   the six walls as the foe sees them at 12 m, the band enlarged,
                                                            and the colour-vision gate shown (bible 2.3): the same band
                                                            under deuteranopia, protanopia and tritanopia (Machado 2009,
                                                            severity 1.0) and in greyscale (CIELAB L*)
The names come from wall_names.json, which the lab writes from the grammar's own builder (never typed here).
"""
import json
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

FONTS = Path(__file__).resolve().parents[1] / "art" / "fonts"
FB = str(FONTS / "AlegreyaSans-Bold.ttf")
FR = str(FONTS / "AlegreyaSans-Regular.ttf")
SCHOOLS = ["fire", "water", "earth", "air", "ice", "telekinesis"]
BEATS = [("rise", "Rise"), ("hold", "Standing"), ("damaged", "After three hits (33% left)"),
         ("break", "Collapse"), ("tail", "Aftermath")]
# Machado, Oliveira and Fernandes 2009, severity 1.0, on linear RGB.
CVD = {
    "deuteranopia": [[0.367322, 0.860646, -0.227968], [0.280085, 0.672501, 0.047413], [-0.011820, 0.042940, 0.968881]],
    "protanopia": [[0.152286, 1.052583, -0.204868], [0.114503, 0.786281, 0.099216], [-0.003882, -0.048116, 1.051998]],
    "tritanopia": [[1.255528, -0.076749, -0.178779], [-0.078411, 0.930809, 0.147602], [0.004733, 0.691367, 0.303900]],
}


def _lin(a):
    return np.where(a <= 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)


def _srgb(a):
    a = np.clip(a, 0.0, 1.0)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * a ** (1 / 2.4) - 0.055)


def cvd(im, mode):
    a = _lin(np.asarray(im).astype(np.float64) / 255.0)
    b = a @ np.array(CVD[mode]).T
    return Image.fromarray((_srgb(b) * 255.0 + 0.5).astype(np.uint8))


def grey_lstar(im):
    a = _lin(np.asarray(im).astype(np.float64) / 255.0)
    y = a @ np.array([0.2126, 0.7152, 0.0722])
    lstar = np.where(y > 216 / 24389, 116 * np.cbrt(y) - 16, y * 24389 / 27)
    g = np.clip(lstar / 100.0, 0.0, 1.0) * 255.0
    return Image.fromarray(g.astype(np.uint8)).convert("RGB")


def matrix(d, out, names):
    tw, th, lw, hh = 480, 270, 230, 44
    W, H = lw + len(BEATS) * tw, hh + len(SCHOOLS) * th + 34
    S = Image.new("RGB", (W, H), (14, 14, 18))
    g = ImageDraw.Draw(S)
    fb, fr, fs = ImageFont.truetype(FB, 22), ImageFont.truetype(FR, 18), ImageFont.truetype(FR, 15)
    for j, (k, lab) in enumerate(BEATS):
        g.text((lw + j * tw + tw // 2, hh // 2), lab, font=fr, fill=(230, 222, 200), anchor="mm")
    for i, sc in enumerate(SCHOOLS):
        y = hh + i * th
        g.text((lw // 2, y + th // 2 - 12), names.get(sc, sc), font=fb, fill=(243, 234, 210), anchor="mm")
        g.text((lw // 2, y + th // 2 + 16), sc, font=fs, fill=(160, 152, 140), anchor="mm")
        for j, (k, _) in enumerate(BEATS):
            im = Image.open(f"{d}/wall_{sc}_{k}.png").convert("RGB")
            # Keep the floor in view, including the forward wash and the melt. Scale relative to the source.
            crop = (round(im.width * 0.05), round(im.height * 0.05), round(im.width * 0.95), round(im.height * 0.95))
            im = im.crop(crop).resize((tw, th), Image.LANCZOS)
            S.paste(im, (lw + j * tw, y))
    g.text((W // 2, H - 17), "Night academy   /   Medium walls   /   Three %s hits followed by natural expiry   /   View from the attacker's side" % names.get("shot", "earth bolt"),
           font=fs, fill=(170, 165, 150), anchor="mm")
    S.save(out)


def lineup(d, out, names):
    im = Image.open(f"{d}/wall_lineup.png").convert("RGB")
    W, H = im.size
    pos = json.loads(Path(d, "wall_lineup_px.json").read_text(encoding="utf-8"))
    if not all(sc in pos for sc in SCHOOLS):
        raise ValueError("Incomplete 12 m lineup. Capture all six schools together.")
    xs = [p[0] for p in pos.values()]
    ys = [p[1] for p in pos.values() if len(p) > 1 and p[1] > 0]
    cy = int(sum(ys) / len(ys)) if ys else H // 2
    margin = round(110 * W / 1600)
    x0, x1 = max(0, int(min(xs)) - margin), min(W, int(max(xs)) + margin)
    zh = int((x1 - x0) * 0.16)
    k = W / (x1 - x0)
    band = im.crop((x0, cy - zh // 2, x1, cy + zh // 2))
    zoom = band.resize((W, int(zh * k)), Image.NEAREST)
    small = band.resize((W // 2, int(zh * k / 2)), Image.NEAREST)
    strips = [("deuteranopia", cvd(band, "deuteranopia")), ("protanopia", cvd(band, "protanopia")),
              ("tritanopia", cvd(band, "tritanopia")), ("greyscale (CIELAB L*)", grey_lstar(band))]
    sh = small.height
    S = Image.new("RGB", (W, H + 30 + zoom.height + 50 + 30 + 2 * (sh + 34) + 40), (14, 14, 18))
    S.paste(im, (0, 0))
    S.paste(zoom, (0, H + 30))
    g = ImageDraw.Draw(S)
    fb, fs, fl = ImageFont.truetype(FB, 22), ImageFont.truetype(FR, 17), ImageFont.truetype(FR, 15)
    g.text((W // 2, H + 15), "the same frame, the walls' band enlarged %.2fx (nearest neighbour: the pixels the foe gets)" % k, font=fs, fill=(170, 165, 150), anchor="mm")
    for sc in SCHOOLS:
        x = (pos.get(sc, [0])[0] - x0) * k
        g.text((x, H + 30 + zoom.height + 22), names.get(sc, sc), font=fb, fill=(243, 234, 210), anchor="mm")
    y = H + 30 + zoom.height + 50
    g.text((W // 2, y + 12), "colour-vision gate (bible 2.3): the same band under each deficiency (Machado 2009, severity 1.0) and in value alone", font=fs, fill=(170, 165, 150), anchor="mm")
    y += 30
    for i, (lab, st) in enumerate(strips):
        cx, cy2 = (i % 2) * (W // 2), y + (i // 2) * (sh + 34)
        S.paste(st.resize((W // 2, sh), Image.NEAREST), (cx, cy2))
        g.text((cx + W // 4, cy2 + sh + 14), lab, font=fl, fill=(200, 195, 180), anchor="mm")
    g.text((W // 2, S.height - 18), f"The six walls at the night academy, seen by the attacker at 12 m ({W} x {H})", font=fs, fill=(170, 165, 150), anchor="mm")
    S.save(out)


def main() -> None:
    mode, d, out = sys.argv[1], sys.argv[2], sys.argv[3]
    path = Path(d, "wall_names.json")
    names = json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}
    {"matrix": matrix, "lineup": lineup}[mode](d, out, names)


if __name__ == "__main__":
    main()
