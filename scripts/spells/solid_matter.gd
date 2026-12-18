class_name SolidMatter
extends RefCounted
## SPELL MATTER IS SOLID (Guy's order, CLAUDE.md; docs/DESIGN.md "חומר של קסם הוא מוצק"; data/solid_matter.json).
## The pure rule that decides what one piece of spell matter does at its first contact: LODGE (stays in the part),
## SNAP (a long sharp piece: its tip lodges, the rest falls), GLANCE (too oblique or edge-first: a shallow blow and it skids
## off), DEFLECT (stops against him and drops at his feet), SHATTER (breaks on him into smaller pieces), SPLASH (fluids),
## WRAP (vines, roots, bone hands, frost), BUMP and LATCH (creature bodies collide; bites hold on), STICK (the Mark's dart: no blow). Never "pass".
## No nodes, no physics: the sweep finds the contact, this decides the outcome, HitQueue carries the blow.
##   SolidMatter.resolve("stone_chunk", 0.15, 5.0, 6.0, 10.0)  -> {kind = "deflect", blow_k = ...}

const DATA := "res://data/solid_matter.json"
const OUTCOMES := ["lodge", "snap", "glance", "deflect", "shatter", "splash", "wrap", "bump", "latch", "stick"]

static var _d: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var fa := FileAccess.open(DATA, FileAccess.READ)
		if fa == null:
			push_error("SolidMatter: %s missing" % DATA)
			return {}
		var parsed: Variant = JSON.parse_string(fa.get_as_text())
		if parsed is Dictionary:
			_d = parsed
	return _d


static func rule(key: String) -> Variant:
	var rules: Dictionary = data().get("rules", {})
	if not rules.has(key):
		push_error("SolidMatter: no rule '%s'" % key)
		return null
	return (rules[key] as Dictionary).get("value")


static func material(id: String) -> Dictionary:
	return (data().get("materials", {}) as Dictionary).get(id, {})


static func school(id: String) -> Dictionary:
	return (data().get("schools", {}) as Dictionary).get(id, {})


## True when the school throws matter of its own or carries matter (everything but pure energy and chaos's borrowing).
static func is_physical(school_id: String) -> bool:
	return String(school(school_id).get("class", "")) in ["matter", "fluid", "carrier"]


static func energy_j(mass_kg: float, speed_mps: float) -> float:
	return 0.5 * mass_kg * speed_mps * speed_mps


## The outcome of one piece meeting one surface.
##   size_m: the piece's longest dimension; mass_kg; speed_mps: relative to the struck part; angle_deg: between the piece's
##   velocity and the surface's inward normal (0 = square on); leading: what leads ("point", "edge", "flat");
##   target: "body", "world" or "ward"; target_hardness: the struck material's (body = lodge.body_hardness);
##   part_thick_m: the struck part's thickness along the path; form: the spell's form ("mark" sticks).
static func resolve(mat_id: String, size_m: float, mass_kg: float, speed_mps: float, angle_deg: float, leading := "point",
		target := "body", target_hardness := -1.0, part_thick_m := 0.2, form := "") -> Dictionary:
	var m := material(mat_id)
	if m.is_empty():
		return {"kind": "none"}
	var cosv := cos(deg_to_rad(clampf(angle_deg, 0.0, 90.0)))
	var e := energy_j(mass_kg, speed_mps)
	if form == "mark":
		return {"kind": "stick", "depth_m": 0.0, "blow_k": 0.0, "energy_j": e}
	match String(m.get("state", "")):
		"fluid":
			return {"kind": "splash", "blow_k": 1.0, "energy_j": e}
		"wrap":
			return {"kind": "wrap", "blow_k": 0.5 * cosv, "energy_j": e}
		"creature":
			return {"kind": "bump", "blow_k": 1.0, "energy_j": e}
	var contact: Array = m.get("contact", [])
	if target_hardness < 0.0:
		target_hardness = float(rule("lodge.body_hardness")) if target == "body" else 1.0
	var can_lodge := contact.has("lodge") and target != "ward" \
			and float(m.get("hardness", 0.0)) >= target_hardness + float(rule("lodge.hardness_margin")) - 1e-6
	if can_lodge:
		var l: Dictionary = m["lodge"]
		if l.has("needs") and leading != String(l["needs"]):
			return {"kind": "glance", "blow_k": cosv, "energy_j": e}
		if angle_deg > float(l["angle_max_deg"]):
			return {"kind": "glance", "blow_k": cosv, "energy_j": e}
		if e >= float(l["e_min_j"]):
			var tip := size_m
			var kind := "lodge"
			if size_m > float(l["size_max_m"]):
				tip = float(l.get("snap_tip_m", 0.0))
				kind = "snap"
			if tip > 0.0:
				var dm: Array = l["depth_m"]
				var depth := clampf(float(dm[0]) + float(l["depth_per_j"]) * (e - float(l["e_min_j"])), float(dm[0]), float(dm[1]))
				depth = minf(depth, (1.0 - float(l["proud_min"])) * tip)
				depth = minf(depth, float(rule("lodge.part_depth_share")) * part_thick_m)
				return {"kind": kind, "depth_m": depth, "tip_m": tip, "proud_m": tip - depth, "blow_k": 1.0, "energy_j": e}
	if m.has("shatter") and e >= float((m["shatter"] as Dictionary)["e_min_j"]):
		return {"kind": "shatter", "pieces": (m["shatter"] as Dictionary)["pieces"], "into": (m["shatter"] as Dictionary)["into"], "blow_k": 1.0, "energy_j": e}
	var rest := float((m.get("deflect", {}) as Dictionary).get("restitution", 0.2))
	return {"kind": "deflect", "blow_k": minf(1.3, (1.0 + rest) * cosv), "restitution": rest,
		"friction": float((m.get("deflect", {}) as Dictionary).get("friction", 0.5)), "energy_j": e}


## The materials a school throws in a form ("by_target" for alchemy: what it changed, through alchemy_targets).
static func form_matter(school_id: String, form: String) -> Variant:
	var s := school(school_id)
	var f: Variant = s.get("forms", {})
	if f is Dictionary:
		return (f as Dictionary).get(form, [])
	return []


## Alchemy: the material a Forge material (data/materials.json) becomes as a piece of size_m.
static func alchemy_material(forge_id: String, size_m: float) -> String:
	var a: Dictionary = data().get("alchemy_targets", {})
	var e: Variant = (a.get("map", {}) as Dictionary).get(forge_id, null)
	if not (e is Dictionary):
		return ""
	return String((e as Dictionary)["small" if size_m < float(a.get("split_m", 0.06)) else "large"])
