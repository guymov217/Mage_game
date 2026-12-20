#!/usr/bin/env python3
"""The spell look audit's contact sheets (docs/style/spell_look_audit.md) from the labs' stills.

  python3 tools/spell_look_audit_sheet.py SHOTS_ROOT OUT_DIR OUT_PNG

SHOTS_ROOT holds one folder per run (the labs write their tiles there with SHOT_DIR):
  bolt/   tests/vfx_bolts.gd  VFX_SCENE=look            <school>_<orb|release|travel|stone|stone_after|body|wound>.png
  burst/  tests/vfx_burst.gd  VFX_SCENE=burst_matrix    burst_<school>_<gather|release|body|tail>.png
  beam/   tests/vfx_beam.gd   VFX_SCENE=matrix          beam_<school>_<charge|strike|sustain|contact_body|foe_sustain>.png
  nova/   tests/vfx_nova.gd   VFX_SCENE=matrix          nova_<school>_<start|expand|hit|fade|aura>.png
  wall/   tests/vfx_wall.gd   VFX_SCENE=wall_matrix     wall_<school>_<rise|hold|damaged|break>.png
  rune/   tests/vfx_rune.gd   VFX_SCENE=rune_matrix     rune_<school>_<carve|wait|trigger|burst|aftermath>.png
  staged/ tests/spell_look_staged.gd                    staged_<school>_<sigil|runetrap>_<caster|foe>.png, _missile.png
  trial/  tests/spell_look_trial.gd                     trial_<school>_<form>_<i>.png
  film/   tests/runes_film.gd (a frame of the movie)    film_mark_crop.png
Writes OUT_DIR/<form>.jpg (one sheet per form, full size) and OUT_PNG (every sheet on one page). A missing tile is a red
"not rendered" box (the shared machine's out-of-memory killer stopped some in-play runs).
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

FB = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
FR = "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
SIX = ["fire", "water", "earth", "air", "ice", "telekinesis"]
BG = (14, 14, 18)


def sheet(title, cols, rows, tw):
    """rows: [(label, sub, [paths])]"""
    first = None
    for _, _, ps in rows:
        for p in ps:
            if p and os.path.exists(p):
                first = Image.open(p)
                break
        if first:
            break
    th = round(tw * 9 / 16)
    nc = max(len(ps) for _, _, ps in rows)
    left, top, gap = 190, 74, 3
    im = Image.new("RGB", (left + nc * (tw + gap), top + len(rows) * (th + gap)), BG)
    dr = ImageDraw.Draw(im)
    fb, fr, fs = ImageFont.truetype(FB, 22), ImageFont.truetype(FR, 16), ImageFont.truetype(FR, 14)
    dr.text((10, 10), title, fill=(240, 230, 210), font=fb)
    for j, c in enumerate(cols):
        dr.text((left + j * (tw + gap) + 6, 46), c, fill=(200, 200, 200), font=fr)
    for i, (lab, sub, ps) in enumerate(rows):
        y = top + i * (th + gap)
        dr.text((10, y + 8), lab, fill=(235, 225, 200), font=ImageFont.truetype(FB, 18))
        for k, line in enumerate(sub.split("\n") if sub else []):
            dr.text((10, y + 34 + k * 18), line, fill=(255, 150, 120), font=fs)
        for j, p in enumerate(ps):
            x = left + j * (tw + gap)
            if p and os.path.exists(p):
                t = Image.open(p).convert("RGB")
                # (fit by height, centre-crop the width: tiles of other aspects keep their middle)
                k2 = th / t.height
                t = t.resize((max(tw, round(t.width * k2)), th), Image.LANCZOS)
                if t.width > tw:
                    o = (t.width - tw) // 2
                    t = t.crop((o, 0, o + tw, th))
                im.paste(t, (x, y))
            elif p:
                dr.rectangle([x, y, x + tw, y + th], fill=(46, 12, 12))
                dr.text((x + 8, y + 8), "not rendered", fill=(255, 120, 120), font=fr)
    return im


def main(root, out_dir, out_png):
    J = lambda *a: os.path.join(root, *a)
    sheets = {}
    sheets["in_play"] = sheet(
        "IN PLAY TODAY (trial executor art and the duel rune's lit glyph; not the VFX lab's look)",
        ["rune/nova mark, caster", "same, from the foe", "duel rune glyph, caster", "same, from the foe", "bolt (side, 4 m)"],
        [("trial room", "real game: fire bolt\n+ runes film's duel rune",
          [J("trial", "trial_fire_bolt_0.png"), J("trial", "trial_fire_bolt_1.png"), J("film", "film_mark_crop.png"), None, None])]
        + [(sc, "", [J("staged", f"staged_{sc}_sigil_caster.png"), J("staged", f"staged_{sc}_sigil_foe.png"),
                     J("staged", f"staged_{sc}_runetrap_caster.png"), J("staged", f"staged_{sc}_runetrap_foe.png"),
                     J("staged", f"staged_{sc}_missile.png")]) for sc in ["fire", "air", "telekinesis", "blades"]],
        340)
    sheets["rune"] = sheet("RUNE (VFX lab, RuneFx; the blades have none)", ["carve", "wait", "trigger", "burst", "aftermath"],
        [(sc, "", [J("rune", f"rune_{sc}_{b}.png") for b in ["carve", "wait", "trigger", "burst", "aftermath"]]) for sc in SIX], 340)
    sheets["bolt"] = sheet("BOLT (VFX lab)", ["charged orb", "release", "flight", "impact stone", "stone +0.5 s", "impact body", "wound"],
        [(sc, "", [J("bolt", f"{sc}_{b}.png") for b in ["orb", "release", "travel", "stone", "stone_after", "body", "wound"]]) for sc in SIX], 300)
    sheets["burst"] = sheet("BURST (VFX lab)", ["gather", "release", "body", "tail"],
        [(sc, "", [J("burst", f"burst_{sc}_{b}.png") for b in ["gather", "release", "body", "tail"]]) for sc in SIX], 380)
    sheets["beam"] = sheet("BEAM (VFX lab)", ["charge", "strike", "sustain", "contact on body", "the foe's view (12 m)"],
        [(sc, "", [J("beam", f"beam_{sc}_{b}.png") for b in ["charge", "strike", "sustain", "contact_body", "foe_sustain"]]) for sc in SIX], 340)
    sheets["nova"] = sheet("NOVA (VFX lab; the aura tiles came out empty)", ["start", "expand", "hit", "fade", "aura (held)"],
        [(sc, "", [J("nova", f"nova_{sc}_{b}.png") for b in ["start", "expand", "hit", "fade", "aura"]]) for sc in SIX], 340)
    sheets["wall"] = sheet("WALL (VFX lab)", ["rise", "hold", "damaged (33%)", "break"],
        [(sc, "", [J("wall", f"wall_{sc}_{b}.png") for b in ["rise", "hold", "damaged", "break"]]) for sc in SIX], 380)
    os.makedirs(out_dir, exist_ok=True)
    for k, im in sheets.items():
        im.save(os.path.join(out_dir, k + ".jpg"), quality=88)
    # One page: two columns of sheets, each scaled to the same width.
    order = ["in_play", "rune", "bolt", "burst", "beam", "nova", "wall"]
    cw = 900
    sc_ims = [sheets[k].resize((cw, round(sheets[k].height * cw / sheets[k].width)), Image.LANCZOS) for k in order]
    colh = [0, 0]
    place = []
    for im in sc_ims:
        c = 0 if colh[0] <= colh[1] else 1
        place.append((c, colh[c]))
        colh[c] += im.height + 8
    head = 60
    page = Image.new("RGB", (2 * cw + 8, head + max(colh)), BG)
    dr = ImageDraw.Draw(page)
    dr.text((12, 14), "Ordan spell look audit, 20 Dec 2026 (docs/style/spell_look_audit.md)", fill=(240, 230, 210),
            font=ImageFont.truetype(FB, 26))
    for im, (c, y) in zip(sc_ims, place):
        page.paste(im, (c * (cw + 8), head + y))
    page.save(out_png, optimize=True)
    print(out_png, page.size, os.path.getsize(out_png))


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2], sys.argv[3])
