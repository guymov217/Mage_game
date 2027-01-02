#!/usr/bin/env python3
"""Lays out the drawing of docs/tech/funny_injuries.md from the stills of tests/draw_injuries.gd.
   python3 tools/injury_sheet.py <folder with the stills> <drawing.png> row,row,... (eight)"""
import sys
from PIL import Image, ImageDraw, ImageFont

TEXT = {
    "table": ("WEARS THE TABLE", "Fell through it, feet first."),
    "hat": ("HAT OVER THE EYES", "Head first into a wall."),
    "pole": ("SCARECROW", "Flew through a stall. The pole stayed in his sleeves."),
    "print": ("HIMSELF IN THE WALL", "Hit the plaster with all of him."),
    "bump": ("THE BUMP", "Hard stone, soft head. It lifts the hat."),
    "beard": ("FROZEN BEARD", "It froze the way the wind blew."),
    "seat": ("SAT IN THE EMBERS", "His long drawers, seen by all."),
    "pot": ("POT ON THE WAND HAND", "Hand first into the flowers. He casts with it."),
    "hand": ("SWOLLEN HAND", "The boiler's lid came down on it."),
    "pumpkin": ("PUMPKIN HEAD", "Head first into the market stall."),
}
W, PAD, COLS = 1920, 24, 4
BG, INK, GOLD, GREY = (24, 23, 28), (244, 240, 228), (226, 184, 96), (190, 186, 178)


def font(path, size):
    return ImageFont.truetype("art/fonts/" + path, size)


def main(src, dst, rows):
    import glob
    head = next(iter(glob.glob("art/fonts/*inzel*.ttf") + glob.glob("art/fonts/*.ttf")))
    body = next(iter(glob.glob("art/fonts/*legreya*ans*.ttf") + glob.glob("art/fonts/*.ttf")))
    f1, f2, f3, f4 = (ImageFont.truetype(head, 50), ImageFont.truetype(body, 26), ImageFont.truetype(head, 29), ImageFont.truetype(body, 23))
    w = (W - PAD * (COLS + 1)) // COLS
    h = int(w * 1.22)
    top, cap = 132, 84
    lines = (len(rows) + COLS - 1) // COLS
    im = Image.new("RGB", (W, top + lines * (h + cap + PAD)), BG)
    d = ImageDraw.Draw(im)
    d.text((W / 2, 46), "AMUSING INJURIES", font=f1, fill=INK, anchor="mm")
    d.text((W / 2, 96), "What he hit decides what he keeps. Small picture: what you see from 10 metres.", font=f2, fill=GREY, anchor="mm")
    for i, id_ in enumerate(rows):
        x, y = PAD + (i % COLS) * (w + PAD), top + (i // COLS) * (h + cap + PAD)
        near = Image.open(f"{src}/{id_}.png").convert("RGB")
        cw = int(near.height / 1.22)
        near = near.crop(((near.width - cw) // 2, 0, (near.width - cw) // 2 + cw, near.height)) if cw < near.width else near.crop((0, 0, near.width, int(near.width * 1.22)))
        im.paste(near.resize((w, h), Image.LANCZOS), (x, y + cap))
        far = Image.open(f"{src}/{id_}_far.png").convert("RGB")
        fw, fh = 118, 142          # pixel for pixel, as on a 1080p screen
        cx, cy = far.width // 2, far.height // 2
        far = far.crop((cx - fw // 2, cy - fh // 2 - 6, cx + fw // 2, cy + fh // 2 - 6))
        im.paste(INK, (x + w - fw - 14, y + cap + h - fh - 14, x + w - 8, y + cap + h - 8))
        im.paste(far, (x + w - fw - 11, y + cap + h - fh - 11))
        name, why = TEXT[id_]
        size = 29
        f = f3
        while d.textlength(name, font=f) > w:
            size -= 1
            f = ImageFont.truetype(head, size)
        d.text((x, y + 22), name, font=f, fill=GOLD, anchor="lm")
        size, f = 23, f4
        while d.textlength(why, font=f) > w:
            size -= 1
            f = ImageFont.truetype(body, size)
        d.text((x, y + 58), why, font=f, fill=INK, anchor="lm")
    im.save(dst)
    im.resize((im.width // 4, im.height // 4), Image.LANCZOS).resize((im.width // 2, im.height // 2), Image.NEAREST).save(dst.replace(".png", "_quarter.jpg"))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3].split(","))
