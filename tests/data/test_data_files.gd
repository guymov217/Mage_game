extends OrdanTest
## The data files parse, every number points to a doc section, and the MVP set matches the doc's MVP table.


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func test_tuning_has_doc_refs() -> void:
	var keys := Tuning.keys()
	at_least(keys.size(), 50, "tuning entries")
	for k: String in keys:
		var e := Tuning.entry(k)
		check(e.has("value"), "%s has no value" % k)
		check(String(e.get("doc", "")) != "", "%s has no doc section" % k)


func test_doc_numbers() -> void:
	near(Tuning.f("casting.comma_pause_s"), 0.4, 1e-6, "comma pause")
	near(Tuning.f("quality.clean_min"), 0.65, 1e-6, "clean cast")
	near(Tuning.f("quality.perfect_min"), 0.85, 1e-6, "perfect cast")
	near(Tuning.f("casting.full_charge_s"), 1.2, 1e-6, "full charge")
	eq(Tuning.i("duel.spawn_distance_m"), 12, "spawn distance")


func test_mvp_schools() -> void:
	var d: Dictionary = _json("res://data/schools.json")
	var mvp: Array = []
	var all_ids: Array = []
	for s: Dictionary in d["schools"]:
		all_ids.append(s["id"])
		if s.get("mvp", false):
			mvp.append(s["id"])
	mvp.sort()
	eq(mvp, ["air", "blades", "earth", "fire", "ice", "telekinesis", "water"], "MVP schools (the blades: Guy's decision)")
	eq(all_ids.size(), 28, "17 launch + 11 academy schools")


func test_mvp_endings() -> void:
	var d: Dictionary = _json("res://data/endings.json")
	var mvp: Array = []
	for e: Dictionary in d["endings"]:
		if e.get("mvp", false):
			mvp.append(e["id"])
	mvp.sort()
	eq(mvp, ["beam", "bolt", "burst", "rune", "wall"], "MVP endings")


func test_blades_school() -> void:
	# docs/DESIGN.md "אסכולת הלהבים": cut damage, forces family, the cut-and-barb glyph, earth deflects it
	var d: Dictionary = _json("res://data/schools.json")
	var blades: Dictionary = {}
	var symbols: Dictionary = {}
	for s: Dictionary in d["schools"]:
		check(not symbols.has(s["symbol"]), "symbol %s used twice" % s["symbol"])
		symbols[s["symbol"]] = true
		if s["id"] == "blades":
			blades = s
	check(not blades.is_empty(), "blades school")
	eq(String(blades.get("symbol", "")), "barb", "symbol: cut and barb")
	eq(String(blades.get("family", "")), "forces", "family")
	eq(String(blades.get("damage", "")), "cut", "damage kind")
	eq(String(blades.get("counter", "")), "earth", "earth deflects a blade")
	eq(int(blades.get("base_cost", 0)), 13, "base cost")
	check(not blades.get("academy", false), "a launch school")
	near(float(blades["element"]["mass"]), 0.2, 1e-6, "mass")
	near(float(blades["element"]["push"]), 0.15, 1e-6, "push")
	var g: Dictionary = _json("res://data/glyphs.json")
	check((g["symbols"] as Dictionary).has("barb"), "barb templates generated")
	eq(String(g["symbols"]["barb"]["mirror"]), "polarity", "the mirror image is the reaping blade (polarity)")
	eq(((g["symbols"]["barb"]["templates"]) as Array).size(), int(g["templates_per_symbol"]), "template count")
	var inter: Dictionary = _json("res://data/interactions.json")
	eq(String(inter["subject_adjectives"]["blades"]), "Razor", "school adjective")
	var named: Dictionary = {}
	for p: Dictionary in inter["pairs"]:
		if p["a"] == "blades":
			named[p["b"]] = p
	eq(String((named.get("fire", {}) as Dictionary).get("name", "")), "Searing", "blades then fire")
	eq(String((named.get("ice", {}) as Dictionary).get("name", "")), "Frostbite", "blades then ice")
	check(bool(named["fire"]["mvp"]) and bool(named["ice"]["mvp"]), "both MVP interactions")
	near(Tuning.f("blades.sharpness"), 0.9, 1e-6, "sharpness")
	near(Tuning.f("blades.hard_material_damage"), 0.25, 1e-6, "25% on stone")
	eq(Tuning.arr("blades.cut_depth_cm"), [2.0, 5.0, 10.0], "cut depth by size")
	eq(Tuning.arr("blades.bleed"), [0.3, 1.0, 2.5], "bleed by size")
	eq(Tuning.arr("blades.clot_s"), [6.0, 20.0, -1.0], "clotting by size (a great blade's cut does not clot)")
