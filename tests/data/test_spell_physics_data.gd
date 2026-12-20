extends OrdanTest
## EVERY SPELL IS PHYSICAL (docs/tech/spell_physics.md 1 and 10.1 "test_spell_physics_data"): data/spell_physics.json maps every
## school in schools.json to a matter class that exists (blades optional until it lands in schools.json, M10), no school is
## "pass", every class carries every field the law reads, air and telekinesis are different classes, and every
## spell_physics.* tuning key is read by the code (the keys of parts not built yet are named here, each with its reason, and
## the list may only shrink: a pending key that the code reads fails, so it is struck off).

const FIELDS := ["schools", "mass_unit", "hardness", "restitution", "friction", "absorb", "verbs", "spray", "e_own", "action"]

## spell_physics.* keys whose parts are not built yet (spell_physics.md 7, 8, 9): network, perf budgets, beam reflection and
## struggle, media wrap. The build report lists them as missing.
const PENDING := {
	"bodies_max": "perf budget (9): live energy bodies per scene, test_spell_budget",
	"cosmetic_max": "perf budget (9): the cosmetic scatter's particle cap per scene (SprayDraw uses draw.particles_max)",
	"cost_ms_step": "perf budget (9)",
	"front_rays": "Nova's sector front (6): Nova uses Burst's target rays",
	"live_max_per_contact": "perf budget (9)",
	"live_max_scene": "perf budget (9)",
	"near_m": "sphere casts near bodies (2.4): the bolt sweeps with SolidPieces' own query",
	"net_beam_hz": "network (8): needs the lead's NetMsg fields",
	"net_quantize": "network (8): needs the lead's NetMsg fields",
	"rays_per_step": "perf budget (9)",
	"reflect_len_m": "a Beam's reflected rays (6): not built",
	"reflect_max": "a Beam's reflected rays (6): not built",
	"shape_casts_per_step": "perf budget (9)",
	"struggle_mps": "beam struggle (5): not built",
	"ward_deflect_e": "the counter-glyph deflect (4.4): the counter glyph is not in the game yet",
	"wrap_hull_m": "energy wrapping round a body (3.3): drawn by SprayDraw's crown, no hull query",
}


func test_every_school_has_a_class() -> void:
	var d := SpellContact.data()
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json"))
	var n := 0
	for s: Dictionary in raw.schools:
		var id := String(s.id)
		var cls := SpellContact.class_of(id)
		check((d.schools as Dictionary).has(id), "%s is in spell_physics.json" % id)
		check((d.classes as Dictionary).has(cls), "%s's class %s exists" % [id, cls])
		check(cls != "pass" and cls != "", "%s never passes" % id)
		n += 1
	at_least(float(n), 27.0, "every school (%d)" % n)
	check(SpellContact.class_of("air") != SpellContact.class_of("telekinesis"), "air and telekinesis are different matter")


func test_every_class_has_every_field() -> void:
	for cls: String in SpellContact.classes():
		var c := SpellContact.klass(cls)
		if cls == "borrow":
			continue
		for k: String in FIELDS:
			check(c.has(k), "%s has %s" % [cls, k])
		var mu: Array = c.get("mass_unit", [])
		check(mu.size() == 2 and float(mu[0]) <= float(mu[1]), "%s: mass_unit is a range" % cls)
		for k: String in ["hardness", "restitution", "friction", "absorb"]:
			var v := float(c.get(k, -1.0))
			check(v >= 0.0 and v <= 1.0, "%s.%s in [0, 1] (%s)" % [cls, k, v])
		if c.get("spray") is Dictionary:
			for k: String in ["n", "cone_deg", "speed_keep", "life_s"]:
				check((c.spray as Dictionary).has(k), "%s.spray has %s" % [cls, k])
	for s: String in ["robe", "skin", "stone", "wood", "ward"]:
		check(not SpellContact.surface(s).is_empty(), "surface %s exists" % s)


func test_every_tuning_key_is_read() -> void:
	var tun: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/tuning.json"))
	var code := ""
	for dir: String in ["res://scripts/spells", "res://scripts/ordan/vfx", "res://scripts/casting/grammar", "res://tools"]:
		code += _read_dir(dir)
	var keys := 0
	for k: String in tun.keys():
		if not k.begins_with("spell_physics."):
			continue
		keys += 1
		var short := k.substr(14)
		var used := code.contains('"%s"' % k) or code.contains('t("%s")' % short) or code.contains('ta("%s")' % short)
		if PENDING.has(short):
			check(not used, "%s is read now: strike it off PENDING" % k)
		else:
			check(used, "%s is read by the code" % k)
		var doc := String((tun[k] as Dictionary).get("doc", ""))
		check(doc != "", "%s has its doc" % k)
	at_least(float(keys), 30.0, "the spell_physics keys exist (%d)" % keys)


func _read_dir(path: String) -> String:
	var out := ""
	var d := DirAccess.open(path)
	if d == null:
		return out
	for f: String in d.get_files():
		if f.ends_with(".gd"):
			out += FileAccess.get_file_as_string(path + "/" + f)
	for sub: String in d.get_directories():
		out += _read_dir(path + "/" + sub)
	return out
