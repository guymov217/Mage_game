"""The Great Library's top-down rules sheet (docs/style/environment_bar.md, "fixed shots": lane box, camera cylinders,
cover, spawns, water, hazards, drawn from the real colliders). Reads the JSON the probe writes headless:

    godot --headless --path . -- --probe env_library_probe   (with COLLIDERS=/path/colliders.json)
    python3 tools/lib_rules_sheet.py colliders.json out.png

Every box is a collision shape's world AABB as built (statics by their structure mark, Breakables by kind).
"""
import json
import sys

from PIL import Image, ImageDraw

PX = 40           # pixels per metre
X0, X1, Z0, Z1 = -12.5, 12.5, -10.5, 10.5
LEG = 330

COL = {
    "bedrock": None, "floor_top": None,
    "wall": (92, 92, 100), "pier": (120, 120, 128), "parapet": (150, 150, 158), "stair": (110, 110, 118),
    "cistern": (140, 140, 150), "gallery_floor": (70, 58, 46),
}


def main():
    d = json.load(open(sys.argv[1]))
    out = sys.argv[2]
    W = int((X1 - X0) * PX) + LEG
    H = int((Z1 - Z0) * PX) + 40
    im = Image.new("RGB", (W, H), (22, 24, 30))
    dr = ImageDraw.Draw(im, "RGBA")

    def P(x, z):
        return ((x - X0) * PX, (z - Z0) * PX + 30)

    def box(b, fill, outline, w=1):
        a = P(b["min"][0], b["min"][2])
        c = P(b["max"][0], b["max"][2])
        if b.get("cyl"):
            dr.ellipse([a, c], fill=fill, outline=outline, width=w)
        else:
            dr.rectangle([a, c], fill=fill, outline=outline, width=w)

    # The floor (top layer over bedrock): the walkable nave lighter.
    dr.rectangle([P(-11, -9), P(11, 9)], fill=(48, 50, 56))
    dr.rectangle([P(-11, -6.3), P(11, 6.3)], fill=(62, 64, 70))
    for b in d["bodies"]:
        if b["kind"] == "static":
            c = COL.get(b["structure"], (100, 100, 100))
            if c is None:
                continue
            if b["structure"] == "gallery_floor":
                box(b, c + (90,), (160, 120, 80, 255))
            else:
                box(b, c + (255,), (200, 200, 210, 255))
    lx, lz = d["lane"]
    dr.rectangle([P(-lx, -lz), P(lx, lz)], outline=(255, 230, 90), width=3)
    for (sx, sz) in d["spawns"]:
        r = d["cam_r"]
        dr.ellipse([P(sx - r, sz - r), P(sx + r, sz + r)], outline=(120, 200, 255), width=2)
    wx, wz, wr = d["water"]
    dr.ellipse([P(wx - wr, wz - wr), P(wx + wr, wz + wr)], fill=(40, 110, 190, 255), outline=(150, 200, 255))
    for b in d["bodies"]:
        if b["kind"] == "cover":
            box(b, (230, 130, 40, 220), (255, 200, 120, 255), 2)
            if b["hazard"]:
                a = P(b["min"][0], b["min"][2])
                c = P(b["max"][0], b["max"][2])
                dr.line([a, c], fill=(255, 60, 60), width=3)
                dr.line([(a[0], c[1]), (c[0], a[1])], fill=(255, 60, 60), width=3)
        elif b["kind"] == "breakable":
            box(b, (190, 160, 90, 200) if b["paper"] else (150, 110, 70, 200), (230, 210, 160, 255))
    for i, (sx, sz) in enumerate(d["spawns"]):
        dr.ellipse([P(sx - 0.35, sz - 0.35), P(sx + 0.35, sz + 0.35)], fill=(255, 255, 255), outline=(0, 0, 0))
        dr.text(P(sx - 0.25, sz + 0.5), "A" if i == 0 else "B", fill=(255, 255, 255))
    for k in range(-11, 12):
        dr.line([P(k, Z1 - 0.3), P(k, Z1)], fill=(120, 120, 120))
    dr.text((8, 6), "Great Library: rules sheet from the real colliders (top-down, x right, z down; 1 m ticks at the bottom)", fill=(235, 235, 235))
    lx0 = W - LEG + 16
    items = [
        ((255, 230, 90), "lane box |x|<=9, |z|<=3 (0.25-2.4 m high)"),
        ((120, 200, 255), "magister camera cylinders r 3.9 m"),
        ((230, 130, 40), "cover (6): falls in two strong hits"),
        ((255, 60, 60), "bookcase: leans after one hit (hazard:"),
        (None, "   pale dust, sliding books, creak)"),
        ((190, 160, 90), "breakable, holds paper (burns 2.5x)"),
        ((150, 110, 70), "breakable wood"),
        ((40, 110, 190), "water source: the cistern"),
        ((150, 150, 158), "masonry (walls, piers, parapets, stairs,"),
        (None, "   cistern curb): marked for the structure"),
        (None, "   system, static until it lands"),
        ((160, 120, 80), "wooden gallery floor (breaks through)"),
        ((62, 64, 70), "floor top layer (craters) over bedrock"),
        ((255, 255, 255), "spawns A and B, 12 m apart"),
    ]
    y = 40
    for c, t in items:
        if c is not None:
            dr.rectangle([lx0, y + 2, lx0 + 14, y + 14], fill=c)
        dr.text((lx0 + 22, y + 2), t, fill=(225, 225, 225))
        y += 22
    n = {}
    for b in d["bodies"]:
        n[b["kind"]] = n.get(b["kind"], 0) + 1
    dr.text((lx0, y + 12), "shapes: %d (static %d, cover %d, other breakables %d)" % (len(d["bodies"]), n.get("static", 0), n.get("cover", 0), n.get("breakable", 0)), fill=(200, 200, 200))
    im.save(out)
    print("rules sheet:", out)


if __name__ == "__main__":
    main()
