"""The wizard maker's catalogue (docs/style/title_and_maker.md sections 4 and 7): writes data/wizard_options.json and
prints every swatch's measurement against the rules of 4.6 (CIEDE2000 on sRGB D65 against the 27 school accents of
data/schools.json and the Ward #f3ead2). The test tests/data/test_look_data.gd measures the same again in the game and is
the authority; this tool refuses to write a catalogue that fails.

What the catalogue offers is what the game can draw and break today (spec 4.2): the three wizard builds (frame and
robe cut together until the 12 frame x cut builds are generated), the three wizard heads (each with its own hair and
beard shapes, recoloured by role: hair, beard, brows, skin, iris), the three hats, and every colour as a palette slot.
Height, size, mass, voxels, joints, organs and colliders are never a choice (spec 4.1).

    python3 tools/gen_wizard_options.py
"""
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from colour_de import lab, de2000, hex2rgb  # noqa: E402

ROOT = os.path.join(os.path.dirname(__file__), "..")
OUT = os.path.join(ROOT, "data", "wizard_options.json")

ROBE = [("slate", "#50535f"), ("umber", "#5b4a3f"), ("moss", "#3f5446"), ("brick", "#6e3b38"), ("wine", "#5c303e"),
        ("mauve", "#684750"), ("dusty_rose", "#825f68"), ("clay", "#835f5b"), ("peat", "#503929"), ("ash_brown", "#5b4d45"),
        ("oat", "#8d7e75"), ("olive", "#594f37"), ("stone", "#6e685b"), ("bran", "#878173"), ("lichen", "#4c533a"),
        ("sage", "#646b51"), ("forest", "#22452c"), ("fern", "#546e5a"), ("sea", "#30574f"), ("juniper", "#487068"),
        ("deep_teal", "#144449"), ("storm", "#426f75"), ("heather", "#62505c"), ("pewter", "#696673")]
TRIM = [("parchment", "#8f8a76"), ("old_gold", "#a08a62"), ("copper", "#9a6a40"), ("pewter", "#8d8f8c"), ("ash", "#a39d94"),
        ("slate_blue", "#6f7f8f"), ("plum", "#7a6070"), ("teal_grey", "#5f807a"), ("umber", "#6e5440"), ("rust", "#8a5a44"),
        ("moss_gold", "#8a8457"), ("verdigris", "#6f8a7a")]
LINING = [("ochre_grey", "#8a7f5e"), ("green_grey", "#46524a"), ("rust_brown", "#6a4232"), ("indigo_grey", "#3c4058"),
          ("wine", "#5a3440"), ("teal", "#3a5452"), ("oat", "#9c9178"), ("plum", "#4e3c4c")]
SASH = [("night", "#2d3040"), ("peat", "#3a2c24"), ("pine", "#2a3a30"), ("wine", "#3c2a2e"), ("deep_blue", "#2c3a44"),
        ("olive", "#403a28"), ("ash", "#33302c"), ("plum", "#3a2d3c"), ("ochre", "#5e4f32"), ("rust", "#5a3a2c")]
BOOTS = [("black_brown", "#2b2420"), ("dark_brown", "#2a201a"), ("umber", "#241c16"), ("tan", "#4a3626"),
         ("chestnut", "#3b2a1e"), ("grey", "#2e2a28")]
SKIN = [("s1", "#f2d6c2"), ("s2", "#e8c4a8"), ("s3", "#d8b49a"), ("s4", "#c99d7c"), ("s5", "#b98d6a"), ("s6", "#a57653"),
        ("s7", "#8a5d40"), ("s8", "#734a32"), ("s9", "#5a3a2a"), ("s10", "#46291b")]
HAIR = [("black", "#14100e"), ("dark_brown", "#2a1f18"), ("brown", "#3d2a1c"), ("chestnut", "#5a3a22"), ("auburn", "#6e4428"),
        ("dark_blond", "#7a5a3a"), ("ash_blond", "#9a8a6a"), ("sandy", "#a38458"), ("grey_brown", "#6e665c"),
        ("iron_grey", "#8f877c"), ("silver", "#a39a8c"), ("white", "#d8d4cc")]
IRIS = [("dark_brown", "#3a2a1e"), ("brown", "#4b3a2a"), ("hazel", "#5e5a3a"), ("green_grey", "#4a5a48"),
        ("blue_grey", "#3c4a52"), ("grey", "#5a5e62")]
WOOD = [("ash", "#c8b48e"), ("oak", "#9a7a52"), ("walnut", "#5e4330"), ("yew", "#8a4f34"), ("blackthorn", "#3a2e2a"),
        ("birch", "#d6cfc0")]

# Shapes: what each id draws (the build in data/wizard_body.json, the head and the hat in data/fine_head_wizard_<id>.json).
FRAMES = [("lean", "adept"), ("soft", "scholar"), ("spare", "master")]
FACES = [("young_narrow", "adept", {"hair": "#2a1f18", "beard": "#2a1f18", "brows": "#241a14", "iris": "#4a5a48", "skin": "#d8b49a"}),
         ("middle_broad", "scholar", {"hair": "#4a3f36", "beard": "#6e665c", "brows": "#3a322b", "iris": "#4b3a2a", "skin": "#b98d6a"}),
         ("old_long", "master", {"hair": "#d8d4cc", "beard": "#e2ded6", "brows": "#ece9e2", "iris": "#3c4a52", "skin": "#8a5d40"}),
         # The women's faces (tools/gen_wizard_head.py fair, braid, crone): no beard; their hair falls below the beard
         # row, so it takes the hair's colour there too ("hair_below").
         ("fair_long", "fair", {"hair": "#3d2a1c", "beard": "#3d2a1c", "brows": "#2e2016", "iris": "#4b3a2a", "skin": "#e8c4a8"}),
         ("braided", "braid", {"hair": "#6e4428", "beard": "#6e4428", "brows": "#4a2e1c", "iris": "#5e5a3a", "skin": "#a57653"}),
         ("old_fine", "crone", {"hair": "#a39a8c", "beard": "#a39a8c", "brows": "#8a8276", "iris": "#5a5e62", "skin": "#c99d7c"})]
HAIR_BELOW = {"fair_long", "braided", "old_fine"}
HATS = [("cone", "adept"), ("wide_fold", "scholar"), ("crooked", "master"), ("wide_brim", "fair"), ("low_crown", "braid"),
        ("long_droop", "crone")]

LABELS = {
    "frame": {"lean": "Lean", "soft": "Soft", "spare": "Spare"},
    "face": {"young_narrow": "Young", "middle_broad": "Broad", "old_long": "Elder", "fair_long": "Long-haired",
             "braided": "Braided", "old_fine": "Silver-haired"},
    "hat": {"cone": "Tall cone", "wide_fold": "Folded tip", "crooked": "Crooked", "wide_brim": "Wide brim",
            "low_crown": "Low crown", "long_droop": "Long droop"},
}

DEFAULT = {"v": 1, "frame": "lean", "face": "young_narrow", "hat": "cone", "skin": "s3", "hair_c": "dark_brown",
           "beard_c": "", "iris": "green_grey", "robe": "slate", "trim": "parchment", "lining": "ochre_grey",
           "sash": "night", "boots": "black_brown", "felt": "", "band": "parchment", "wood": "oak", "name": ""}

PRESETS = [
    ("apprentice", "Apprentice", {}),
    ("scholar", "Scholar", {"frame": "soft", "face": "middle_broad", "hat": "wide_fold", "skin": "s5", "hair_c": "brown",
                            "beard_c": "grey_brown", "iris": "brown", "robe": "umber", "trim": "old_gold",
                            "lining": "rust_brown", "sash": "peat", "boots": "dark_brown", "band": "peat", "wood": "walnut"}),
    ("old_master", "Old master", {"frame": "spare", "face": "old_long", "hat": "crooked", "skin": "s7", "hair_c": "white",
                                  "iris": "blue_grey", "robe": "moss", "trim": "copper", "lining": "green_grey",
                                  "sash": "pine", "boots": "umber", "band": "copper", "wood": "yew"}),
    ("duellist", "Duellist", {"skin": "s6", "hair_c": "black", "iris": "dark_brown", "robe": "brick", "trim": "pewter",
                              "lining": "wine", "sash": "ash", "boots": "tan", "band": "pewter", "wood": "blackthorn"}),
    ("hermit", "Hermit", {"frame": "spare", "face": "old_long", "hat": "long_droop", "skin": "s4", "hair_c": "iron_grey",
                          "iris": "grey", "robe": "ash_brown", "trim": "ash", "lining": "oat", "sash": "olive",
                          "boots": "chestnut", "felt": "peat", "band": "ash", "wood": "ash"}),
    # (the Witch: the spec's young woman with a long braid, in heather and teal grey, the tallest bent hat; on the Lean
    # frame until the Fine frame is generated)
    ("witch", "Witch", {"frame": "lean", "face": "braided", "hat": "wide_brim", "skin": "s6", "hair_c": "auburn",
                        "iris": "hazel", "robe": "heather", "trim": "teal_grey", "lining": "plum", "sash": "plum",
                        "boots": "chestnut", "band": "teal_grey", "wood": "birch"}),
]

# Harry Potter house pairs, never robe + trim (spec 4.6; wizard_detail.md 1.3): [robe hue lo, hi, robe C* min,
# trim hue lo, hi, trim C* min, trim C* max, trim L* min, trim L* max] (hue in degrees; a range may wrap past 360).
PAIRS = [
    {"why": "red and gold", "robe": {"h": [350, 40], "c_min": 12}, "trim": {"h": [60, 95], "c_min": 15}},
    {"why": "green and silver", "robe": {"h": [120, 170], "c_min": 10}, "trim": {"c_max": 6, "l_min": 55}},
    {"why": "blue and bronze", "robe": {"h": [230, 280], "c_min": 10}, "trim": {"h": [40, 70]}},
    {"why": "yellow and black", "robe": {"h": [75, 100], "c_min": 14}, "trim": {"l_max": 30}},
]


def lch(h):
    L, a, b = lab(h)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


def main():
    schools = [(s["id"], s["color"]) for s in json.load(open(os.path.join(ROOT, "data", "schools.json")))["schools"]]
    ward = "#f3ead2"
    dark = ["water", "shadow", "gravity"]

    def near(h, ids=None):
        return min(de2000(lab(h), lab(c)) for i, c in schools if ids is None or i in ids)
    bad = []
    for k, h in ROBE:
        L, C, _ = lch(h)
        felt = "#%02x%02x%02x" % tuple(int(c * 255 * 0.7) for c in hex2rgb(h))
        m, md, w, mf = near(h), near(h, dark), de2000(lab(h), lab(ward)), near(felt)
        print("robe %-11s %s L%5.1f C%5.1f accent %5.1f dark %5.1f ward %5.1f felt %5.1f" % (k, h, L, C, m, md, w, mf))
        if not (24 <= L <= 58 and C <= 25 and m >= 12 and md >= 15 and w >= 25 and mf >= 12):
            bad.append(k)
    for nm, st in (("trim", TRIM), ("lining", LINING), ("sash", SASH)):
        for k, h in st:
            L, C, _ = lch(h)
            m, w = near(h), de2000(lab(h), lab(ward))
            if not (14 <= L <= 72 and C <= 35 and m >= 5 and w >= 20):
                bad.append(nm + ":" + k)
    for k, h in BOOTS:
        L, C, _ = lch(h)
        if not (8 <= L <= 40 and C <= 25):
            bad.append("boots:" + k)
    if bad:
        sys.exit("swatches failing the rules: %s" % bad)
    sw = lambda lst: [{"id": k, "hex": h} for k, h in lst]
    out = {
        "_about": "The wizard maker's catalogue (docs/style/title_and_maker.md 4, 7): every choice is an id here; a look stores "
                  "ids, never colours, so no look saved or received can carry an illegal colour. Written by "
                  "tools/gen_wizard_options.py, measured by tests/data/test_look_data.gd. Drawing only: nothing here changes "
                  "a voxel, an organ, a bone, a collider, a mass or a height (spec 4.1).",
        "doc": "האקדמיה כתפריט",
        "v": 1,
        "keys": list(DEFAULT.keys()),
        "default": DEFAULT,
        "frames": [{"id": k, "build": b, "label": LABELS["frame"][k]} for k, b in FRAMES],
        "faces": [dict({"id": k, "head": b, "label": LABELS["face"][k], "base": base}, **({"hair_below": True} if k in HAIR_BELOW else {}))
                  for k, b, base in FACES],
        "hats": [{"id": k, "hat": b, "label": LABELS["hat"][k]} for k, b in HATS],
        "swatches": {"robe": sw(ROBE), "trim": sw(TRIM), "lining": sw(LINING), "sash": sw(SASH), "boots": sw(BOOTS),
                     "skin": sw(SKIN), "hair": sw(HAIR), "iris": sw(IRIS), "wood": sw(WOOD)},
        "pairs": PAIRS,
        "presets": [{"id": k, "label": lbl, "look": dict(DEFAULT, **d)} for k, lbl, d in PRESETS],
        "names": {
            # (first: men's and either; first_f: women's and either, for the women's faces)
            "first": ["Aldric", "Corvan", "Edric", "Halden", "Ilmar", "Jorund", "Kesten", "Lioren", "Maddoc", "Norwen",
                      "Orrin", "Pellam", "Quill", "Sabran", "Ulric", "Wendel", "Yarrow", "Brannoc", "Ferrin", "Merrit",
                      "Rowan", "Teodor"],
            "first_f": ["Rhoswen", "Tamsin", "Vesna", "Elowen", "Isolde", "Odile", "Seraphel", "Ysolde", "Maren", "Wenna",
                        "Ilse", "Corra", "Brisa", "Quill", "Rowan", "Yarrow"],
            "last": ["Venn", "Ashgrove", "Brightwater", "Coldmere", "Duskhollow", "Emberly", "Fallowmere", "Greyholt",
                     "Hollin", "Ironwood", "Kettleby", "Larkspire", "Mossgate", "Northam", "Oakhallow", "Pennick",
                     "Quarrel", "Redfern", "Stonemoor", "Thistlewood", "Underhill", "Vale", "Whitlock", "Yewmont"],
        },
    }
    with open(OUT, "w") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print("wrote", OUT)


if __name__ == "__main__":
    main()
