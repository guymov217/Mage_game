class_name LookData
extends RefCounted
## A wizard's look as the player designed it (docs/style/title_and_maker.md 4, 7): a small versioned Dictionary of ids
## from the catalogue data/wizard_options.json (tools/gen_wizard_options.py), never colours or numbers that reach a
## fight. The same `clean` reads a save and a look from the wire, and never throws (7.2): unknown keys dropped, a bad
## value takes its key's default, the house-pair rule fixed, the name cleaned.
## Drawing only (spec 4.1): every id leads to a build, a head, a hat or a palette colour that WizardLook draws; the
## body's voxels, organs, bones, colliders, masses and height are the same for every wizard.
## Pure (no autoloads): the pure suites (tests/data/test_look_data.gd) and the network read it as they are.

const FILE := "res://data/wizard_options.json"
const MAX_BYTES := 2048
const NAME_MIN := 3
const NAME_MAX := 16
## The swatch set each colour key draws from ("" allowed where the key says "derived": beard as the hair, felt as the robe).
const SETS := {"skin": ["skin"], "hair_c": ["hair"], "beard_c": ["hair"], "iris": ["iris"], "robe": ["robe"],
	"trim": ["trim"], "lining": ["lining"], "sash": ["sash"], "boots": ["boots"], "felt": ["robe"], "band": ["trim", "sash"],
	"wood": ["wood"]}
const DERIVED := ["beard_c", "felt"]
## The shape keys and the catalogue list each draws from.
const SHAPES := {"frame": "frames", "face": "faces", "hat": "hats"}

static var _cat := {}


static func catalog() -> Dictionary:
	if _cat.is_empty():
		var f := FileAccess.open(FILE, FileAccess.READ)
		var parsed: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
		_cat = parsed if parsed is Dictionary else {}
	return _cat


static func version() -> int:
	return int(catalog().get("v", 1))


static func keys() -> Array:
	return catalog().get("keys", [])


## The default look: the apprentice (spec 4.7), named.
static func default_look() -> Dictionary:
	var d: Dictionary = (catalog().get("default", {}) as Dictionary).duplicate(true)
	d["name"] = default_name()
	d["v"] = version()
	return d


static func default_name() -> String:
	var n: Dictionary = catalog().get("names", {})
	var first: Array = n.get("first", ["Aldric"])
	var last: Array = n.get("last", ["Venn"])
	return "%s %s" % [first[0], last[0]]


## A generated academy name from the catalogue's two original syllable lists (never a name from a wizard book or film).
## `woman`: a first name from the women's list (a woman's face). Never longer than the name's limit (NAME_MAX).
static func random_name(seed_: int, woman := false) -> String:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var n: Dictionary = catalog().get("names", {})
	var first: Array = n.get("first_f" if woman else "first", n.get("first", ["Aldric"]))
	var last: Array = n.get("last", ["Venn"])
	var out := "Aldric Venn"
	for i in 8:
		out = "%s %s" % [first[rng.randi() % first.size()], last[rng.randi() % last.size()]]
		if out.length() <= NAME_MAX:
			break
	return out


## True for a face drawn as a woman's (its hair hangs below the beard row: data/wizard_options.json "hair_below").
static func womans_face(face: String) -> bool:
	return bool(shape("face", face).get("hair_below", false))


## True when `n` is a name the generator could have made (a first and a last name of the catalogue's lists): the
## maker's Randomise draws a new one for it, and keeps any other name (the player's own).
static func generated_name(n: String) -> bool:
	var parts := n.strip_edges().split(" ", false)
	if parts.size() != 2:
		return false
	var lists: Dictionary = catalog().get("names", {})
	var first := (lists.get("first", []) as Array) + (lists.get("first_f", []) as Array)
	return first.has(parts[0]) and (lists.get("last", []) as Array).has(parts[1])


# ================================================================================================ the catalogue

## The ids a key can take, in the catalogue's order ("" first for a derived key).
static func options(key: String) -> Array:
	var out: Array = []
	if SHAPES.has(key):
		for e: Dictionary in catalog().get(SHAPES[key], []):
			out.append(String(e.id))
	elif SETS.has(key):
		if DERIVED.has(key):
			out.append("")
		var seen := {}
		for set_name: String in SETS[key]:
			for e: Dictionary in (catalog().get("swatches", {}) as Dictionary).get(set_name, []):
				if not seen.has(String(e.id)):
					seen[String(e.id)] = true
					out.append(String(e.id))
	return out


## The trims allowed beside `robe` (the house-pair rule): what the panel shows for that robe.
static func trims_for(robe: String) -> Array:
	var out: Array = []
	for t: String in options("trim"):
		if not forbidden(robe, t):
			out.append(t)
	return out


## The swatch's colour for `key` = `id` ("" for a derived key: what it derives from in `look`).
static func color(key: String, id: String, look := {}) -> Color:
	if id == "" and key == "beard_c":
		return color("hair_c", String(look.get("hair_c", "")), look)
	if id == "" and key == "felt":
		return color("robe", String(look.get("robe", "")), look)
	if SETS.has(key):
		for set_name: String in SETS[key]:
			for e: Dictionary in (catalog().get("swatches", {}) as Dictionary).get(set_name, []):
				if String(e.id) == id:
					return Color.html(String(e.hex))
	return Color(0.5, 0.5, 0.5)


## The shape's catalogue entry (frames, faces, hats).
static func shape(key: String, id: String) -> Dictionary:
	for e: Dictionary in catalog().get(SHAPES.get(key, ""), []):
		if String(e.id) == id:
			return e
	var all: Array = catalog().get(SHAPES.get(key, ""), [])
	return all[0] if not all.is_empty() else {}


## The label (an English catalog line, Loc) of a shape option.
static func label(key: String, id: String) -> String:
	return String(shape(key, id).get("label", id))


static func preset_ids() -> Array:
	var out: Array = []
	for p: Dictionary in catalog().get("presets", []):
		out.append(String(p.id))
	return out


static func preset_label(id: String) -> String:
	for p: Dictionary in catalog().get("presets", []):
		if String(p.id) == id:
			return String(p.label)
	return id


## A preset (spec 4.7), keeping `name` when given.
static func preset(id: String, name_ := "") -> Dictionary:
	for p: Dictionary in catalog().get("presets", []):
		if String(p.id) == id:
			var d: Dictionary = (p.look as Dictionary).duplicate(true)
			d["name"] = name_ if name_ != "" else default_name()
			return clean(d)
	return default_look()


## The house pairs (wizard_detail.md 1.3, spec 4.6): a robe and a trim that read as a house of the wizard books.
static func forbidden(robe: String, trim: String) -> bool:
	return pair_reason(robe, trim) != ""


static func pair_reason(robe: String, trim: String) -> String:
	var r := LookColour.lch(color("robe", robe))
	var t := LookColour.lch(color("trim", trim))
	for p: Dictionary in catalog().get("pairs", []):
		var pr: Dictionary = p.robe
		var pt: Dictionary = p.trim
		if pr.has("h") and not LookColour.hue_in(r.z, pr.h):
			continue
		if r.y < float(pr.get("c_min", 0.0)):
			continue
		if pt.has("h") and not LookColour.hue_in(t.z, pt.h):
			continue
		if t.y < float(pt.get("c_min", 0.0)) or t.y > float(pt.get("c_max", 999.0)):
			continue
		if t.x < float(pt.get("l_min", 0.0)) or t.x > float(pt.get("l_max", 999.0)):
			continue
		return String(p.get("why", "house"))
	return ""


## The allowed trim nearest to `trim` beside `robe` (CIEDE2000): where a robe change moves a forbidden trim (no message).
static func nearest_trim(robe: String, trim: String) -> String:
	var best := ""
	var bd := INF
	var c := color("trim", trim)
	for t: String in trims_for(robe):
		var d := LookColour.de(c, color("trim", t))
		if d < bd:
			bd = d
			best = t
	return best


# ================================================================================================ cleaning (7.2)

## The look from anything (a save, the wire, a test's garbage): always a valid look, never an error.
static func clean(v: Variant) -> Dictionary:
	var out := default_look()
	if not (v is Dictionary):
		return out
	var src: Dictionary = v
	if src.size() > 64 or JSON.stringify(src).to_utf8_buffer().size() > MAX_BYTES:
		return out
	for k: String in keys():
		if not src.has(k) or k == "v":
			continue
		var val: Variant = src[k]
		if k == "name":
			out["name"] = clean_name(val)
			continue
		if not (val is String or val is StringName):
			continue
		var s := String(val)
		if options(k).has(s):
			out[k] = s
	out["v"] = version()
	if forbidden(String(out.robe), String(out.trim)):
		out["trim"] = nearest_trim(String(out.robe), String(out.trim))
	if String(out.band) != "" and options("trim").has(String(out.band)) and forbidden(String(out.robe), String(out.band)):
		out["band"] = nearest_trim(String(out.robe), String(out.band))
	return out


## A look of an older or a newer version brought to this build's (7.1): the keys this build knows, the rest defaulted.
static func migrate(v: Variant) -> Dictionary:
	return clean(v)


const _BAD_CH := [[0x0000, 0x001F], [0x007F, 0x009F], [0x00AD, 0x00AD], [0x034F, 0x034F], [0x061C, 0x061C],
	[0x115F, 0x1160], [0x17B4, 0x17B5], [0x180E, 0x180E], [0x2000, 0x206F], [0x2190, 0x2BFF], [0x3164, 0x3164],
	[0xD800, 0xF8FF], [0xFE00, 0xFE0F], [0xFEFF, 0xFEFF], [0xFFA0, 0xFFA0], [0xFFF0, 0xFFFF], [0x1F000, 0x10FFFF]]


static func _bad_char(c: int) -> bool:
	if c < 0x80:
		var ok := (c >= 0x30 and c <= 0x39) or (c >= 0x41 and c <= 0x5A) or (c >= 0x61 and c <= 0x7A) or c == 0x20 or c == 0x27 or c == 0x2D
		return not ok
	for r: Array in _BAD_CH:
		if c >= int(r[0]) and c <= int(r[1]):
			return true
	return false


## A name the player typed (spec 4.5): letters of any script, digits, a space, an apostrophe or a hyphen; control,
## bidi, zero-width and symbol characters stripped; no two spaces in a row; trimmed; at most 16; fewer than 3 left
## -> the default name.
static func clean_name(v: Variant) -> String:
	if not (v is String or v is StringName):
		return default_name()
	var src := String(v).left(NAME_MAX * 8)
	var t := ""
	for i in src.length():
		var c := src.unicode_at(i)
		if _bad_char(c):
			continue
		if c == 0x20 and (t == "" or t.ends_with(" ")):
			continue
		t += String.chr(c)
	t = t.strip_edges().left(NAME_MAX).strip_edges()
	return t if t.length() >= NAME_MIN else default_name()


# ================================================================================================ random (4.7)

## A seeded random look in harmony: the robe first; the trim among the robe's 4 best-contrasting allowed trims; the
## lining and the sash near the robe's hue or neutral; the felt as the robe most of the time. Keeps `name_`.
static func random(seed_: int, name_ := "") -> Dictionary:
	var rng := RandomNumberGenerator.new()
	# (mixed first: near seeds, as 7919 * n + c, otherwise gave near first draws, the same frame most of the time)
	rng.seed = hash([seed_, "look"])
	var d := default_look()
	for k: String in ["frame", "face", "hat", "skin", "iris", "robe", "boots", "wood"]:
		var o := options(k)
		d[k] = o[rng.randi() % o.size()]
	var hair := options("hair_c")
	d["hair_c"] = hair[rng.randi() % hair.size()]
	d["beard_c"] = "" if rng.randf() < 0.7 else hair[rng.randi() % hair.size()]
	var robe := String(d.robe)
	var rc := color("robe", robe)
	var trims := trims_for(robe)
	trims.sort_custom(func(a: String, b: String) -> bool: return LookColour.de(rc, color("trim", a)) > LookColour.de(rc, color("trim", b)))
	d["trim"] = trims[rng.randi() % mini(4, trims.size())]
	var rh := LookColour.lch(rc).z
	for k: String in ["lining", "sash"]:
		var near: Array = []
		for id: String in options(k):
			var l := LookColour.lch(color(k, id))
			var dh := absf(fposmod(l.z - rh + 180.0, 360.0) - 180.0)
			if dh <= 20.0 or l.y < 8.0:
				near.append(id)
		var pool: Array = near if not near.is_empty() else options(k)
		d[k] = pool[rng.randi() % pool.size()]
	d["felt"] = "" if rng.randf() < 0.7 else options("robe")[1 + rng.randi() % (options("robe").size() - 1)]
	d["band"] = d.trim if rng.randf() < 0.6 else options("sash")[rng.randi() % options("sash").size()]
	# (no name given: a generated one of its own, so every Randomise is someone new: the lead's review)
	d["name"] = name_ if name_ != "" else random_name(rng.randi(), womans_face(String(d.face)))
	return clean(d)


# ================================================================================================ what is drawn

## The identity build (data/wizard_body.json) of the look's frame.
static func build_id(look: Dictionary) -> String:
	return String(shape("frame", String(look.get("frame", ""))).get("build", "adept"))


## The head file (data/fine_head_wizard_<id>.json) of the look's face.
static func head_id(look: Dictionary) -> String:
	return String(shape("face", String(look.get("face", ""))).get("head", "adept"))


## The hat file (the "hat" of data/fine_head_wizard_<id>.json) of the look's hat.
static func hat_id(look: Dictionary) -> String:
	return String(shape("hat", String(look.get("hat", ""))).get("hat", "adept"))


## The face's own colours as its head file was generated (what the head's cells are recoloured from).
static func face_base(look: Dictionary) -> Dictionary:
	return shape("face", String(look.get("face", ""))).get("base", {})


## Everything the look draws, as one string: two wizards with the same key are drawn the same, cell for cell (the
## clothes ops' anchor cells match: spec 7.4). The name is not drawn on the wizard, so it is not in the key.
static func build_key(look: Dictionary) -> String:
	var c := clean(look)
	var parts: Array = []
	for k: String in keys():
		if k != "name" and k != "v":
			parts.append("%s=%s" % [k, c.get(k, "")])
	return ",".join(parts)


## The look as a message's payload (the wire, spec 7.3): the cleaned dictionary.
static func to_wire(look: Dictionary) -> Dictionary:
	return clean(look)


static func from_wire(v: Variant) -> Dictionary:
	return clean(v)
