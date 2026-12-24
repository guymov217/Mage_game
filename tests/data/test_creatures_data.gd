extends OrdanTest
## The chapter-1 creatures' data (docs/DESIGN.md "הבסטיארי הקסום": "טיפות דיו: העיצוב המלא", "קיפולית: העיצוב המלא"):
## data/creatures/ink_drops.json and data/creatures/folding.json parse, carry no bare number (every number is
## {value, doc, impl?}), answer every MVP school and form, keep DESIGN's numbers (ink: accuracy -0.1 for 5 s; caps 6 / 24),
## read from the foe's camera at 12 m, keep the style guide's palette rules (a dark creature carries a bright accent;
## only magic is saturated), fold every sheet cell exactly once in every form (never hollow: the box is folded solid),
## give every attack a readable telegraph, and name everything in all 16 languages (i18n/creatures, no Hebrew).

const FILES := ["res://data/creatures/ink_drops.json", "res://data/creatures/folding.json"]
const LANGS := ["zh_CN", "ru", "es", "es_419", "pt_BR", "de", "ja", "fr", "pl", "ko", "zh_TW", "tr", "it", "uk", "th"]
const TELEGRAPH_MIN_S := 0.3   # a human reads a coil or a crouch in about a quarter second; every attack gives more
const READ_DELAY_MIN_S := 0.25  # a creature never answers a glyph faster than a human foe could


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _creature(i: int) -> Dictionary:
	var d: Variant = _json(FILES[i])
	return d if d is Dictionary else {}


func _design() -> String:
	var f := FileAccess.open("res://docs/DESIGN.md", FileAccess.READ)
	return f.get_as_text() if f else ""


## The text of a "### " subsection of DESIGN.md, up to the next heading of level 2 or 3.
func _section(title: String) -> String:
	var doc := _design()
	var at := doc.find("### " + title)
	if at < 0:
		return ""
	var body := doc.substr(at + 4 + title.length())
	var ends: Array[int] = [body.find("\n### "), body.find("\n## ")]
	var cut := body.length()
	for e in ends:
		if e >= 0 and e < cut:
			cut = e
	return body.substr(0, cut)


func _v(entry: Variant) -> Variant:
	return (entry as Dictionary).get("value") if entry is Dictionary else entry


func _floats(entry: Variant) -> Array[float]:
	var out: Array[float] = []
	var v: Variant = _v(entry)
	if v is Array:
		for x in v:
			out.append(float(x))
	elif v != null:
		out.append(float(v))
	return out


func _hebrew(s: String) -> bool:
	for i in s.length():
		var c := s.unicode_at(i)
		if c >= 0x0590 and c <= 0x05FF:
			return true
	return false


## sRGB hex -> [L*, C*] (CIELAB, D65).
func _lab(hex: String) -> Array[float]:
	var c := Color(hex)
	var lin := func(u: float) -> float:
		return u / 12.92 if u <= 0.04045 else pow((u + 0.055) / 1.055, 2.4)
	var r: float = lin.call(c.r)
	var g: float = lin.call(c.g)
	var b: float = lin.call(c.b)
	var x := (0.4124 * r + 0.3576 * g + 0.1805 * b) / 0.95047
	var y := 0.2126 * r + 0.7152 * g + 0.0722 * b
	var z := (0.0193 * r + 0.1192 * g + 0.9505 * b) / 1.08883
	var f := func(t: float) -> float:
		return pow(t, 1.0 / 3.0) if t > 0.008856 else 7.787 * t + 16.0 / 116.0
	var fx: float = f.call(x)
	var fy: float = f.call(y)
	var fz: float = f.call(z)
	var l := 116.0 * fy - 16.0
	var a := 500.0 * (fx - fy)
	var bb := 200.0 * (fy - fz)
	return [l, sqrt(a * a + bb * bb)]


## Every number sits in a {value, doc} entry with a doc section; returns the paths of bare numbers or doc-less values.
func _bare(node: Variant, path: String, out: Array[String]) -> void:
	if node is Dictionary:
		var d: Dictionary = node
		if d.has("value"):
			if String(d.get("doc", "")) == "":
				out.append(path + " (no doc)")
			return
		for k: String in d.keys():
			if k.begins_with("_"):
				continue
			_bare(d[k], path + "." + k, out)
	elif node is Array:
		var i := 0
		for x in node:
			_bare(x, "%s[%d]" % [path, i], out)
			i += 1
	elif node is float or node is int:
		out.append(path)


func test_files_parse_and_design_sections() -> void:
	for i in FILES.size():
		var d := _creature(i)
		check(not d.is_empty(), "%s parses" % FILES[i])
		check(String(d.get("doc", "")).begins_with("הבסטיארי הקסום"), "%s doc points into the bestiary chapter" % FILES[i])
		var sec := _section(String(d.get("design_section", "?")))
		check(sec.length() > 2000, "DESIGN.md has the full subsection \"%s\"" % d.get("design_section", "?"))
		check(String((d.get("body", {}) as Dictionary).get("inside", "")).contains("never hollow"), "%s says what is inside (never hollow)" % d.get("id", "?"))
		eq(int(_v(d.get("chapter"))), 1, "%s is a chapter-1 creature" % d.get("id", "?"))
		eq(d.get("teaches", []), ["fire", "earth", "bolt", "burst"], "%s: chapter 1 teaches" % d.get("id", "?"))


func test_no_bare_numbers() -> void:
	for path: String in FILES + ["res://data/creatures/encounters.json", "res://data/creatures/boss_ai.json",
			"res://data/creatures/creature_ai.json", "res://data/creatures/creature_spells.json",
			"res://data/creatures/joints.json", "res://data/creatures/fold_map.json", "res://data/creatures/trial_view.json",
			"res://data/creatures/body.json", "res://data/creatures/trial_guidance.json", "res://data/creatures/trial_ending.json"]:
		var bad: Array[String] = []
		var table: Variant = _json(path)
		check(table is Dictionary, "%s parses" % path)
		_bare(table, "", bad)
		check(bad.is_empty(), "%s: numbers without {value, doc}: %s" % [path, ", ".join(bad)])


func test_every_mvp_school_and_form_answered() -> void:
	var schools: Dictionary = _json("res://data/schools.json")
	var endings: Dictionary = _json("res://data/endings.json")
	for i in FILES.size():
		var d := _creature(i)
		var sc: Dictionary = d.get("schools", {})
		for s: Dictionary in schools["schools"]:
			if s.get("mvp", false):
				var e: Dictionary = sc.get(s["id"], {})
				check(String(e.get("does", "")).length() > 40, "%s: what %s does to it" % [d.get("id"), s["id"]])
		var fm: Dictionary = d.get("spell_forms", {})
		for e: Dictionary in endings["endings"]:
			if e.get("mvp", false):
				check(String((fm.get(e["id"], {}) as Dictionary).get("does", "")).length() > 30, "%s: what a %s does to it" % [d.get("id"), e["id"]])


func test_ink_numbers_are_designs() -> void:
	near(Tuning.f("creature.ink.accuracy_minus"), 0.1, 1e-6, "ink accuracy (DESIGN: הדיוק יורד ב-0.1)")
	near(Tuning.f("creature.ink.accuracy_s"), 5.0, 1e-6, "ink seconds (DESIGN: למשך 5 שניות)")
	var dis: Dictionary = _creature(0).get("disrupt", {})
	eq(dis.get("accuracy_minus_key"), "creature.ink.accuracy_minus", "ink reads its accuracy from tuning")
	eq(dis.get("accuracy_s_key"), "creature.ink.accuracy_s", "ink reads its time from tuning")
	eq(dis.get("stack"), "refresh", "ink refreshes, never stacks")
	var sec := _section("טיפות דיו: העיצוב המלא")
	check(sec.contains("0.1") and sec.contains("5 שניות"), "the ink subsection states -0.1 for 5 s")
	# The line is the timer: blots shrink over the 5 s and there is always clean line between them.
	var blot: Array[float] = _floats(dis.get("trace_blot_len_m"))
	check(blot.size() == 2 and blot[1] < _floats(dis.get("trace_blot_every_m"))[0], "blots leave clean line between them")


func test_caps_and_summons() -> void:
	eq(Tuning.i("creature.cap_per_wizard"), 6, "DESIGN זימון יתר: 6 per wizard")
	eq(Tuning.i("creature.cap_arena"), 24, "DESIGN זימון יתר: 24 in the arena")
	eq(Tuning.i("duel.max_summons"), 2, "DESIGN זימונים בלי גבול: two summons per player")
	for i in FILES.size():
		var d := _creature(i)
		var pvp: Dictionary = d.get("pvp", {})
		eq(int(_v(pvp.get("counts_as"))), 1, "%s counts once toward the caps" % d.get("id"))
		eq(pvp.get("cap_per_wizard_key"), "creature.cap_per_wizard", "%s caps from tuning" % d.get("id"))
		for n in _floats((d.get("trial", {}) as Dictionary).get("room_count")):
			at_most(n, Tuning.f("creature.cap_arena"), "%s per room within the arena cap" % d.get("id"))
	at_most(float(_v((_creature(0)["body"] as Dictionary)["max_units"])), Tuning.f("creature.cap_per_wizard"), "a great drop holds no more drops than a wizard may own")


func test_readable_from_12m() -> void:
	var ink := _creature(0)
	var look: Dictionary = ink["look"]
	var ppm: float = _v(look["read_12m_px_per_m"])
	var vox: float = _v(look["voxel_m"])
	var dims: Array[float] = _floats(look["small_dims_vox"])
	var small_w := minf(dims[0], dims[2]) * vox
	at_least(small_w * ppm, float(_v(look["read_min_px"])), "a small ink drop's width in px at 12 m")
	var great_w := small_w * pow(float(_v(ink["body"]["max_units"])), float(_v(look["great_scale_exp"])))
	at_least(great_w / small_w, 1.7, "a great drop reads clearly bigger than a small one")
	report("ink drop at 12 m: small %.1f px, great %.1f px" % [small_w * ppm, great_w * ppm])
	var fold := _creature(1)
	var fl: Dictionary = fold["look"]
	for form: String in (fold["forms"] as Dictionary).keys():
		var sz: Array[float] = _floats(fold["forms"][form]["size_m"])
		var w := minf(sz[0], sz[1])
		at_least(w * float(_v(fl["read_12m_px_per_m"])), float(_v(fl["read_min_px"])), "Foldling %s in px at 12 m" % form)
		report("Foldling %s at 12 m: %.0f x %.0f px" % [form, sz[0] * 48.6, sz[1] * 48.6])


func test_palette_rules() -> void:
	var ink: Dictionary = _creature(0)["look"]
	var ip: Dictionary = ink["palette"]
	at_least(_lab(ip["stroke"])[0], float(_v(ink["stroke_lstar_min"])), "the ink's gilded stroke L* (bible 1.3)")
	at_least(float(_v(ink["stroke_cover"])), 0.08, "the bright accent covers 8% of a dark creature (bible 1.3)")
	at_most(_lab(ip["body"])[0], 20.0, "ink is dark")
	at_least(_lab(ip["sheen"])[0] - _lab(ip["body"])[0], 8.0, "the gloss shows on the ink's upper facets")
	at_least(_lab(ip["body"])[0] - _lab(ip["heart"])[0], 3.0, "the heart ink is darker than the body")
	var fl: Dictionary = _creature(1)["look"]
	var fp: Dictionary = fl["palette"]
	for k: String in ["paper", "paper_shade", "print", "crease", "torn_edge", "char", "ash", "wet"]:
		at_most(_lab(fp[k])[1], float(_v(fl["paper_chroma_max"])), "paper colour %s is not saturated (only magic is)" % k)
	at_least(_lab(fp["paper"])[0], 75.0, "paper is light against the night")
	at_least(_lab(fp["paper"])[0] - _lab(fp["print"])[0], 20.0, "the printed rows read on the page")
	at_least(_lab(fp["knot_glow"])[0], 85.0, "the knot's gold lines are bright")
	for k: String in ip.keys():
		check(String(ip[k]).begins_with("#") and Color.html_is_valid(ip[k]), "ink colour %s" % k)
	for k: String in fp.keys():
		check(String(fp[k]).begins_with("#") and Color.html_is_valid(fp[k]), "paper colour %s" % k)


func test_fold_maps_keep_every_cell() -> void:
	var d := _creature(1)
	var look: Dictionary = d["look"]
	var sheet: Array[float] = _floats(look["sheet_cells"])
	var cells := int(sheet[0] * sheet[1])
	var forms: Dictionary = d["forms"]
	var ids := forms.keys()
	ids.sort()
	eq(ids, ["box", "crane", "frog", "sheet"], "the four shapes (DESIGN: עגור, צפרדע, תיבה, דף)")
	for form: String in forms.keys():
		var f: Dictionary = forms[form]
		var total := 0
		var knots := 0
		for p: Dictionary in _v(f["parts"]):
			var c := int(p["cells"])
			var pl := int(p["plies"])
			total += c
			check(pl >= 1 and c % pl == 0, "%s.%s: cells fold evenly into its plies" % [form, p["part"]])
			if p.get("knot", false):
				knots += 1
		eq(total, cells, "%s folds every sheet cell exactly once" % form)
		eq(knots, 1, "%s holds the knot in exactly one part" % form)
		check(String(f.get("resists", "")) != "" and String(f.get("beaten_by", "")) != "", "%s says what it resists and what beats it" % form)
	# The box is folded solid (never hollow): its outer size is exactly its plies of cells.
	var vox: float = _v(look["voxel_m"])
	var bs: Array[float] = _floats(forms["box"]["size_m"])
	var blk: Dictionary = (_v(forms["box"]["parts"]) as Array)[0]
	eq(roundi(bs[0] / vox) * roundi(bs[1] / vox) * roundi(bs[2] / vox), int(blk["cells"]), "the box's volume is all paper")
	eq(roundi(bs[2] / vox), int(blk["plies"]), "the box is its plies stacked")
	var kn: Array[float] = _floats(look["knot_vox"])
	check(kn[0] * vox < bs[0] and kn[2] * vox < bs[2], "the knot sits inside the box's plies")
	# Sheet: one ply, the whole page.
	var ss: Array[float] = _floats(forms["sheet"]["size_m"])
	near(ss[0], sheet[0] * vox, 1e-6, "sheet length")
	near(ss[1], sheet[1] * vox, 1e-6, "sheet width")


func test_folding_timing() -> void:
	var fo: Dictionary = _creature(1)["folding"]
	var fold_s: float = _v(fo["fold_s"])
	near(fold_s / float(_v(fo["fold_steps"])), 0.1, 1e-6, "one crease step per 0.1 s")
	at_least(float(_v(fo["refold_cooldown_s"])), fold_s * 4.0, "the refold cooldown leaves a feint window")
	at_least(float(_v(fo["read_delay_s"])), READ_DELAY_MIN_S, "it answers a glyph no faster than a human")
	at_least(float(_v(fo["sheet_refold_s"])), 2.0, "air buys a real vulnerable window")
	var spread: Array[float] = _floats(_creature(1)["schools"]["fire"]["spread_mps"])
	eq(spread.size(), 4, "fire spread per ply count")
	for i in range(1, spread.size()):
		check(spread[i] < spread[i - 1], "fire is slower through more plies (%d)" % i)
	at_most(float(_v(_creature(1)["schools"]["fire"]["burn_catch_s"])), 0.2, "paper catches fast")


func test_attacks_telegraph() -> void:
	for i in FILES.size():
		var d := _creature(i)
		var atk: Dictionary = d.get("attacks", {})
		check(not atk.is_empty(), "%s has attacks" % d.get("id"))
		for a: String in atk.keys():
			var e: Dictionary = atk[a]
			var tg: Array[float] = _floats(e.get("telegraph_s"))
			check(not tg.is_empty(), "%s.%s has a telegraph" % [d.get("id"), a])
			for t in tg:
				at_least(t, TELEGRAPH_MIN_S, "%s.%s telegraph" % [d.get("id"), a])
			check(String(e.get("dodge", "")) != "", "%s.%s says how to dodge it" % [d.get("id"), a])
	var ai: Dictionary = _creature(0)["ai"]
	check(float(_v(ai["merge_touch_m"])) < float(_v(ai["merge_seek_m"])), "drops seek before they touch")
	check(float(_v(ai["merge_telegraph_s"])) <= float(_v(ai["merge_s"])), "the merge bridge shows before the roll ends")


func test_names_in_16_languages() -> void:
	var names: Array[String] = []
	for i in FILES.size():
		for k: String in (_creature(i).get("names", {}) as Dictionary).keys():
			names.append(String(_creature(i)["names"][k]))
	eq(names.size(), 8, "chapter one creature and form names")
	var models: Array = _json("res://art/creatures/catalog.json")
	for model: Dictionary in models:
		# The existing chapter-one keys cover every drop and Foldling form.
		if model.id in ["ink_drops", "great_ink_drop", "ink_drop"] or String(model.id).begins_with("foldling_"):
			continue
		names.append(model.en)
	eq(names.size(), 25, "all 19 encounters and chapter one variants")
	names.append_array(["Academy trials", "Retry", "Next", "Previous", "Clear", "Return", "Defeat", "Draw", "Ward", "Bestiary", "Start"])
	eq(names.size(), 36, "creature and trial labels")
	var cat: Dictionary = _json("res://i18n/creatures/catalog.json")
	var listed: Array = cat.keys().filter(func(k: String) -> bool: return not k.begins_with("_"))
	var trials: Array = _json("res://data/creatures/encounters.json").encounters
	eq(trials.size(), 19, "nineteen trials")
	var unique := {}
	var bosses := 0
	for row: Dictionary in trials:
		unique[row.id] = true
		bosses += int(row.boss)
		names.append(row.lesson)
		for k: String in row.hints:
			if not names.has(k.capitalize()):
				names.append(k.capitalize())
	eq(unique.size(), 19, "unique encounter ids")
	eq(bosses, 7, "seven bosses")
	for key: String in listed:
		if cat[key].kind == "notice":
			names.append(key)
	for n in names:
		check(cat.has(n), "catalog has \"%s\"" % n)
		check(not _hebrew(n), "\"%s\" is not Hebrew" % n)
	eq(listed.size(), names.size(), "catalog lists exactly the data's names")
	for c: String in LANGS:
		var path := "res://i18n/creatures/%s.json" % c
		var f := FileAccess.open(path, FileAccess.READ)
		if not check(f != null, "%s is there" % path):
			continue
		var text := f.get_as_text()
		check(not _hebrew(text), "%s has no Hebrew" % path)
		var lex: Variant = JSON.parse_string(text)
		if not check(lex is Dictionary, "%s parses" % path):
			continue
		for n in names:
			var translation := String((lex as Dictionary).get(n, ""))
			check(translation != "", "%s: missing %s" % [c, n])
			if n.contains("%") or translation.contains("%"):
				eq(_arguments(translation), _arguments(n), "%s format arguments: %s" % [c, n])
		eq((lex as Dictionary).size(), names.size(), "%s carries no stray names" % c)


func _arguments(message: String) -> String:
	var args := ""
	for i in message.length():
		if message[i] == "%":
			args += message.substr(i, 2)
	return args
