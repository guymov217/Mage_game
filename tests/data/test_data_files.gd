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


func test_new_forms() -> void:
	# docs/DESIGN.md "שלוש צורות חדשות: סימן, קשירה, מסלול" (Guy's decision): three designed endings, not MVP, every
	# school's behaviour per form, the numbers in tuning and the nouns in the name catalog.
	var ends: Dictionary = {}
	for e: Dictionary in _json("res://data/endings.json")["endings"]:
		ends[e["id"]] = e
	var want := {"mark": ["Mark", 1.0], "tether": ["Tether", 1.1], "orbit": ["Orbit", 1.3]}
	for id: String in want:
		check(ends.has(id), "%s ending" % id)
		var e: Dictionary = ends.get(id, {})
		eq(String(e.get("noun", "")), String(want[id][0]), "%s noun" % id)
		near(float(e.get("cost", 0.0)), float(want[id][1]), 1e-6, "%s cost" % id)
		check(not e.get("mvp", true), "%s is not MVP" % id)
		eq(String(e.get("status", "")), "designed", "%s: designed, not played by the spell runtime yet" % id)
		for v: Variant in (e.get("gesture", {}) as Dictionary).values():
			var k := str(v)
			if k.begins_with("ending.") or k.begins_with("casting."):
				check(Tuning.keys().has(k), "%s gesture threshold %s in tuning" % [id, k])
	eq(String(ends["tether"].get("noun_reversed", "")), "Brace", "a reversed tether is a Brace")
	var schools: Array = []
	for s: Dictionary in _json("res://data/schools.json")["schools"]:
		schools.append(s["id"])
	var forms: Dictionary = _json("res://data/interactions.json")["forms"]
	var fields := {"mark": ["sigil", "detonate", "clear"], "tether": ["cord", "pull", "break", "reel", "cut_by"],
		"orbit": ["bodies", "intercept", "intercept_does", "strike"]}
	for f: String in fields:
		var per: Dictionary = forms[f]["schools"]
		eq(per.size(), 28, "%s: every school" % f)
		for sid: String in schools:
			check(per.has(sid), "%s: %s" % [f, sid])
			for fld: String in fields[f]:
				check((per.get(sid, {}) as Dictionary).has(fld), "%s.%s.%s" % [f, sid, fld])
	# a Tether always pulls (every school at least tether.min_school_pull), a leash and never a lock
	for sid: String in schools:
		var t: Dictionary = (forms["tether"]["schools"] as Dictionary).get(sid, {})
		check(float(t.get("pull", 0.0)) >= Tuning.f("tether.min_school_pull") - 1e-6, "tether.%s pulls" % sid)
	check(Tuning.f("tether.rigid_max_s") <= Tuning.f("defense.cc_immunity_s"), "a rigid cord is a short control")
	check(Tuning.f("tether.tk_lift_max_s") <= Tuning.f("tether.rigid_max_s"), "telekinesis lifts briefly")
	eq(int(Tuning.f("tether.max_held_foes_per_cast")), 2, "one cast holds two foes at most (main cord only)")
	check(Tuning.f("tether.short_hold_max_s") < Tuning.f("spell.duration_s.tether"), "a cord never holds a foe short for its whole time")
	check(Tuning.f("tether.second_end_s") >= 1.5 - 1e-6, "the second click has time (measured from the anchor)")
	for f: String in ["mark", "tether", "orbit"]:
		check((forms[f].get("rules", []) as Array).size() > 0, "%s: the rules every school keeps" % f)
	# every orbit body that stuns, staggers, blinds, roots, lifts or slows is a control (Tether + Orbit is no stun-lock),
	# and the levitation mark's weightlessness is a control
	for sid: String in ["lightning", "levitation", "psychic", "shadow", "time", "gravity", "sound", "nature", "light", "beasts"]:
		check(bool(((forms["orbit"]["schools"] as Dictionary).get(sid, {}) as Dictionary).get("control", false)), "orbit.%s controls" % sid)
	check(bool(((forms["mark"]["schools"] as Dictionary).get("levitation", {}) as Dictionary).get("control", false)), "the levitation mark controls")
	near(Tuning.f("mark.detonate_mult"), 2.0, 1e-6, "a mark doubles (about x2)")
	check(Tuning.f("mark.detonate_mult") <= Tuning.f("casting.channel_power_cap"), "the mark stays inside the channel cap")
	eq(Tuning.arr("orbit.bodies"), [3.0, 4.0, 5.0], "3-5 orbiting bodies")
	check(Tuning.f("tether.min_length_m") > 0.0, "a tether is a leash, never a lock")
	for k: String in ["spell.radius_m.mark", "spell.radius_m.tether", "spell.radius_m.orbit", "spell.duration_s.mark",
			"spell.duration_s.tether", "spell.duration_s.orbit"]:
		check(Tuning.keys().has(k), k)
	var cat: Dictionary = _json("res://i18n/spells/catalog.json")
	for n: String in ["Mark", "Tether", "Brace", "Orbit"]:
		check(cat.has(n), "catalog noun %s" % n)
