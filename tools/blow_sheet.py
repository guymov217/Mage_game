#!/usr/bin/env python3
"""Lays tests/film_blows.gd's stills out: blow_sheet.py <pictures> <near.jpg> <far.jpg> [row,row...]
Near: the hit, 0.3 s, 2 s and the weave, two blows a line. Far: the man at the size a 1080p screen shows him from 10 m, cut out of the still at its own pixels."""
import os
import sys
from PIL import Image, ImageDraw, ImageFont

src, near, far = sys.argv[1:4]
have = {f[: -len("_near_hit.jpg")]: os.path.getmtime(os.path.join(src, f)) for f in os.listdir(src) if f.endswith("_near_hit.jpg")}
rows = sys.argv[4].split(",") if len(sys.argv) > 4 else sorted(have, key=have.get)
rows = [r for r in rows if r in have]
try:
    font = ImageFont.truetype("DejaVuSans-Bold.ttf", 17)
except OSError:
    font = ImageFont.load_default()


def sheet(out, shots, cell, blocks, crop=None):
    w, h = cell
    head = 24
    lines = (len(rows) + blocks - 1) // blocks
    im = Image.new("RGB", (blocks * (len(shots) * w + 8), lines * (h + head)), (24, 24, 28))
    d = ImageDraw.Draw(im)
    for k, r in enumerate(rows):
        x0 = (k % blocks) * (len(shots) * w + 8)
        y0 = (k // blocks) * (h + head)
        d.text((x0 + 4, y0 + 2), r.replace("_", " ").upper() + "   " + " | ".join(s[1] for s in shots), fill=(240, 235, 220), font=font)
        for i, (name, _) in enumerate(shots):
            p = os.path.join(src, f"{r}_{name}.jpg")
            if not os.path.exists(p):
                continue
            a = Image.open(p)
            if crop:
                cx, cy = a.width // 2, a.height // 2
                a = a.crop((cx - crop[0] // 2, cy - crop[1] // 2, cx + crop[0] // 2, cy + crop[1] // 2))
            im.paste(a.resize((w - 2, h - 2), Image.LANCZOS) if a.size != (w - 2, h - 2) else a, (x0 + i * w, y0 + head))
    im.save(out, quality=88)
    print(out, im.size)


sheet(near, [("near_hit", "hit"), ("near_soon", "0.3 s"), ("near_after", "2 s"), ("weave_after", "close")], (246, 270), 2)
sheet(far, [("far_hit", "hit"), ("far_soon", "0.3 s"), ("far_after", "2 s")], (220, 252), 3, (218, 250))
