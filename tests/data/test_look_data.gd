extends OrdanTest
## The wizard maker's catalogue and look data (docs/style/title_and_maker.md 4.6, 4.7, 7; scripts/ordan/look/look_data.gd):
## every swatch measured against the 27 school accents and the Ward, the house-pair rule, presets and Randomise always
## clean, the save's round trip, the cleaner against garbage (10 000 seeded random Variants), the name rules.

const WARD := "#f3ead2"
const DARK := ["water", "shadow", "gravity"]
## FineBody.FRESH, MUSCLE and BLOOD (scripts/fighter/fine_body.gd; copied: the pure runner has no autoloads FineBody needs).
const WOUND := [Color(0.78, 0.04, 0.035), Color(0.72, 0.08, 0.065), Color(0.6, 0.04, 0.035)]


func _schools() -> Array:
	var f := FileAccess.open("res://data/schools.json", FileAccess.READ)
	var d: Dictionary = JSON.parse_string(f.get_as_text())
	var out: Array = []
	for s: Dictionary in d.schools:
		out.append([String(s.id), Color.html(String(s.color))])
	return out


func _min_de(c: Color, only := []) -> float:
	var m := INF
	for s: Array in _schools():
		if only.is_empty() or only.has(s[0]):
			m = minf(m, LookColour.de(c, s[1]))
	return m


func test_cie_de2000_matches_the_reference_pairs() -> void:
	# Sharma, Wu and Dalal (2005), pairs 1 and 17 of their table: the formula as published.
	near(_de_lab(Vector3(50.0, 2.6772, -79.7751), Vector3(50.0, 0.0, -82.7485)), 2.0425, 0.001, "pair 1")
	near(_de_lab(Vector3(50.0, 2.5, 0.0), Vector3(73.0, 25.0, -18.0)), 27.1492, 0.001, "pair 17")
	near(LookColour.de(Color.html("#50535f"), Color.html("#5b4a8a")), 15.5, 0.2, "the adjusted slate against the shadow school")


## (CIEDE2000 on Lab values directly: LookColour.de takes sRGB, so this goes through a colour that is that Lab.)
func _de_lab(a: Vector3, b: Vector3) -> float:
	return LookColour.de(_from_lab(a), _from_lab(b))


func _from_lab(l: Vector3) -> Color:
	var fy := (l.x + 16.0) / 116.0
	var fx := fy + l.y / 500.0
	var fz := fy - l.z / 200.0
	var inv := func(t: float) -> float: return t * t * t if t * t * t > 0.008856 else (t - 16.0 / 116.0) / 7.787
	var x: float = inv.call(fx) * 0.95047
	var y: float = inv.call(fy)
	var z: float = inv.call(fz) * 1.08883
	var r := 3.2404542 * x - 1.5371385 * y - 0.4985314 * z
	var g := -0.9692660 * x + 1.8760108 * y + 0.0415560 * z
	var bb := 0.0556434 * x - 0.2040259 * y + 1.0572252 * z
	var enc := func(c: float) -> float: return 12.92 * c if c <= 0.0031308 else 1.055 * pow(c, 1.0 / 2.4) - 0.055
	return Color(enc.call(r), enc.call(g), enc.call(bb))


func test_every_robe_swatch_reads_against_every_school_and_the_ward() -> void:
	var ward := Color.html(WARD)
	for id: String in LookData.options("robe"):
		var c := LookData.color("robe", id)
		var l := LookColour.lch(c)
		check(l.x >= 24.0 and l.x <= 58.0, "robe %s L* %.1f in 24..58" % [id, l.x])
		check(l.y <= 25.0, "robe %s C* %.1f <= 25" % [id, l.y])
		check(_min_de(c) >= 12.0, "robe %s %.1f from the nearest school accent (>= 12)" % [id, _min_de(c)])
		check(_min_de(c, DARK) >= 15.0, "robe %s %.1f from the dark accents (>= 15)" % [id, _min_de(c, DARK)])
		check(LookColour.de(c, ward) >= 25.0, "robe %s from the Ward" % id)
		var felt := Color(c.r * 0.7, c.g * 0.7, c.b * 0.7)
		check(_min_de(felt) >= 12.0, "the hat felt of robe %s %.1f from every accent" % [id, _min_de(felt)])
	eq(LookData.options("robe").size(), 24, "24 robes")


func test_accent_swatches_are_never_a_school_colour() -> void:
	var ward := Color.html(WARD)
	for set_name: String in ["trim", "lining", "sash"]:
		for id: String in LookData.options(set_name):
			var c := LookData.color(set_name, id)
			var l := LookColour.lch(c)
			check(l.x >= 14.0 and l.x <= 72.0 and l.y <= 35.0, "%s %s L*%.1f C*%.1f" % [set_name, id, l.x, l.y])
			check(_min_de(c) >= 5.0, "%s %s %.1f from every accent (>= 5)" % [set_name, id, _min_de(c)])
			check(LookColour.de(c, ward) >= 20.0, "%s %s from the Ward" % [set_name, id])
	for id: String in LookData.options("boots"):
		var l2 := LookColour.lch(LookData.color("boots", id))
		check(l2.x >= 8.0 and l2.x <= 40.0 and l2.y <= 25.0, "boots %s" % id)
	for id: String in LookData.options("hair_c"):
		check(LookColour.lch(LookData.color("hair_c", id)).y <= 40.0, "hair %s C* <= 40" % id)


func test_every_skin_tone_keeps_a_wound_red() -> void:
	for id: String in LookData.options("skin"):
		var c := LookData.color("skin", id)
		var v := Vector3(c.r, c.g, c.b)
		for w: Color in WOUND:
			check(v.distance_to(Vector3(w.r, w.g, w.b)) >= 0.33, "skin %s %.2f from a wound's red" % [id, v.distance_to(Vector3(w.r, w.g, w.b))])
	eq(LookData.options("skin").size(), 10, "10 skin tones")


func test_no_house_pairs_and_every_robe_keeps_six_trims() -> void:
	for r: String in LookData.options("robe"):
		var ok := LookData.trims_for(r)
		at_least(ok.size(), 6, "robe %s keeps %d trims" % [r, ok.size()])
	# The rule catches the four pairs.
	check(LookData.forbidden("brick", "old_gold"), "red robe and gold trim")
	check(LookData.forbidden("forest", "pewter"), "green robe and silver trim")
	check(not LookData.forbidden("slate", "parchment"), "the apprentice's own pair is fine")


func test_presets_and_the_default_are_already_clean() -> void:
	var d := LookData.default_look()
	eq(LookData.clean(d), d, "the default")
	eq(String(d.robe), "slate", "the default is the apprentice's slate")
	near(LookData.color("robe", "slate").to_rgba32() >> 8, 0x50535f, 0.5, "the slate adjusted to #50535f")
	eq(LookData.preset_ids().size(), 6, "six presets")
	var keys := {}
	for id: String in LookData.preset_ids():
		var p := LookData.preset(id)
		eq(LookData.clean(p), p, "preset %s" % id)
		keys[LookData.build_key(p)] = true
	eq(keys.size(), 6, "the six presets draw six different wizards")


func test_randomise_always_yields_a_valid_distinct_look() -> void:
	var keys := {}
	for s in 300:
		var r := LookData.random(s * 7919 + 13, "Kesten Vale")
		eq(LookData.clean(r), r, "random %d is clean" % s)
		eq(String(r.name), "Kesten Vale", "Randomise keeps the name")
		check(not LookData.forbidden(String(r.robe), String(r.trim)), "random %d keeps the house rule" % s)
		keys[LookData.build_key(r)] = true
	at_least(keys.size(), 290, "300 seeds give %d different wizards" % keys.size())
	eq(LookData.random(42), LookData.random(42), "the same seed, the same look")


func test_save_round_trip_and_versions() -> void:
	var looks: Array = [LookData.default_look()]
	for id: String in LookData.preset_ids():
		looks.append(LookData.preset(id))
	for s in 200:
		looks.append(LookData.random(s + 1))
	for l: Dictionary in looks:
		var text := JSON.stringify({"look": l, "hub_place": "court"})
		var back: Dictionary = JSON.parse_string(text)
		eq(LookData.clean(back.look), l, "round trip")
		at_most(JSON.stringify(l).to_utf8_buffer().size(), 700, "a look is small")
	# A newer build's look: known keys kept, unknown dropped.
	var newer := LookData.preset("hermit")
	newer["v"] = 2
	newer["wings"] = "large"
	newer["hair"] = "braid"
	var m := LookData.migrate(newer)
	eq(String(m.robe), "ash_brown", "known keys kept")
	check(not m.has("wings") and not m.has("hair"), "unknown keys dropped")
	eq(int(m.v), LookData.version(), "brought to this build's version")


func test_bad_values_take_their_key_default() -> void:
	var d := LookData.default_look()
	for k: String in LookData.keys():
		if k == "v" or k == "name":
			continue
		for bad: Variant in [12, 3.5, null, true, [1], {"a": 1}, "no_such_id", ""]:
			if bad is String and String(bad) == "" and LookData.DERIVED.has(k):
				continue
			var l := LookData.default_look()
			l[k] = bad
			eq(LookData.clean(l)[k], d[k], "%s = %s -> its default" % [k, str(bad)])
	var big := LookData.default_look()
	big["name"] = "x".repeat(5000)
	eq(LookData.clean(big), LookData.default_look(), "over 2 KB -> the default look")
	var trim_bad := LookData.default_look()
	trim_bad["robe"] = "brick"
	trim_bad["trim"] = "old_gold"
	var c := LookData.clean(trim_bad)
	check(not LookData.forbidden(String(c.robe), String(c.trim)), "a forbidden trim is moved (to %s)" % c.trim)


func test_the_name_rules() -> void:
	eq(LookData.clean_name("  Aldric   Venn  "), "Aldric Venn", "trimmed, no two spaces")
	eq(LookData.clean_name("Al\u202edric\u200b"), "Aldric", "bidi and zero-width stripped")
	eq(LookData.clean_name("O'Rourke-Vale"), "O'Rourke-Vale", "apostrophe and hyphen")
	eq(LookData.clean_name("<b>x</b>[y]"), "bxby", "markup characters stripped")
	eq(LookData.clean_name("ab"), LookData.default_name(), "under 3 -> the default")
	eq(LookData.clean_name(12345), LookData.default_name(), "not a string -> the default")
	eq(LookData.clean_name("Абвгдежзийклмнопрст").length(), 16, "16 at most")
	eq(LookData.clean_name("魔法使いの弟子"), "魔法使いの弟子", "any script's letters")
	eq(LookData.clean_name("ทดสอบ"), "ทดสอบ", "Thai")
	check(not LookData.clean_name("Zed😀").contains("😀"), "no emoji")


func test_ten_thousand_garbage_values_always_clean() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261219
	var bad := 0
	for i in 10000:
		var v: Variant = _garbage(rng, 0)
		var c := LookData.clean(v)
		if c.size() != LookData.keys().size() or LookData.clean(c) != c:
			if bad == 0:
				report("first bad: %s -> %s" % [str(v).left(200), str(c)])
			bad += 1
	eq(bad, 0, "10 000 random Variants -> a valid look every time")


func _garbage(rng: RandomNumberGenerator, depth: int) -> Variant:
	var keys := LookData.keys()
	match rng.randi() % (9 if depth < 3 else 6):
		0:
			return rng.randi() - 2147483648
		1:
			return [NAN, INF, -INF, rng.randf() * 1e30, -0.0][rng.randi() % 5]
		2:
			return "x".repeat(rng.randi() % 3000)
		3:
			var opts := LookData.options(keys[rng.randi() % keys.size()])
			return opts[rng.randi() % opts.size()] if not opts.is_empty() else "slate"
		4:
			return null
		5:
			return rng.randf() < 0.5
		6:
			var a: Array = []
			for j in rng.randi() % 5:
				a.append(_garbage(rng, depth + 1))
			return a
		_:
			var d := {}
			for j in rng.randi() % 20:
				var k: Variant = keys[rng.randi() % keys.size()] if rng.randf() < 0.7 else str(rng.randi())
				d[k] = _garbage(rng, depth + 1)
			return d
