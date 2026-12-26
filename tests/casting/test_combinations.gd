extends OrdanTest
## The combination matrix (docs/DESIGN.md "דקדוק הקסמים" / "מטריצת השילובים"; data/interactions.json "matrix"): every
## ordered pair of the 28 schools (subject = glyph 1, the body; payload = glyph 2, the contact), the 28 doubles included,
## resolves to a defined result, a name and an MVP flag. Order matters where the matrix says so, the doc's 15 pairs and 2
## order rules keep their names, and the MVP pairs are flagged. Every combination is unique (Guy's decision): each pair
## has its own hook, and no two hooks are the same.

const Ex := preload("res://tests/casting/spell_examples.gd")
const S := RecognitionResult.Size
const KINDS := ["double", "named", "plain"]
const FIELDS := ["result", "mechanic", "forms", "counter", "vfx", "risk", "hook"]


func _json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	var d: Variant = JSON.parse_string(f.get_as_text()) if f != null else null
	return d if d is Dictionary else {}


func _schools() -> Array:
	var out: Array = []
	for s: Dictionary in _json("res://data/schools.json")["schools"]:
		out.append(s)
	return out


func _ids() -> Array:
	var out: Array = []
	for s: Dictionary in _schools():
		out.append(String(s["id"]))
	return out


func _mvp_ids() -> Array:
	var out: Array = []
	for s: Dictionary in _schools():
		if bool(s.get("mvp", false)):
			out.append(String(s["id"]))
	return out


func _symbol(id: String) -> String:
	for s: Dictionary in _schools():
		if String(s["id"]) == id:
			return String(s["symbol"])
	return ""


func _cast(subject: String, payload: String, form: String = "bolt", size: int = S.MEDIUM) -> SpellSpec:
	var glyphs: Array = [Ex.glyph(_symbol(subject), subject)]
	if payload != "":
		glyphs.append(Ex.glyph(_symbol(payload), payload))
	var ctx := CastContext.new()
	ctx.stance = CastContext.STANDING
	return Grammar.compose(Ex.result(glyphs, form, size), ctx)


func test_every_pair_resolves() -> void:
	var ids := _ids()
	eq(ids.size(), 28, "28 schools")
	eq(Grammar.matrix_size(), 784, "28 x 28 ordered pairs, the doubles included")
	var bad: Array = []
	var n := 0
	for subj: String in ids:
		for pay: String in ids:
			n += 1
			var m := Grammar.matrix_entry(subj, pay)
			if m.is_empty():
				bad.append("%s>%s missing" % [subj, pay])
				continue
			if String(m["subject"]) != subj or String(m["payload"]) != pay:
				bad.append("%s>%s is filed as %s>%s" % [subj, pay, m["subject"], m["payload"]])
			var kind := String(m.get("kind", ""))
			if not KINDS.has(kind):
				bad.append("%s>%s kind '%s'" % [subj, pay, kind])
			if (kind == "double") != (subj == pay):
				bad.append("%s>%s: a double is exactly a school then itself" % [subj, pay])
			if (kind != "plain") != m.has("name"):
				bad.append("%s>%s: named and double entries have a name, plain ones do not" % [subj, pay])
			if not ["plain", "control"].has(String(m.get("tier", ""))):
				bad.append("%s>%s tier" % [subj, pay])
			for f: String in FIELDS:
				if String(m.get(f, "")).strip_edges() == "":
					bad.append("%s>%s has no %s" % [subj, pay, f])
			# the grammar names it from the matrix: the reaction's name, or the two adjectives of a plain pair
			var parts := Grammar.name_parts(subj, pay, "bolt", false)
			var main: Array = parts["main"]
			var nm := Grammar.reaction_name(subj, pay)
			if kind == "plain" and nm == "":
				if main != [Grammar.adjective(subj), Grammar.adjective(pay)] or String(parts["main_kind"]) != "pair":
					bad.append("%s>%s plain name %s" % [subj, pay, str(main)])
			elif main != [nm]:
				bad.append("%s>%s named %s, parts %s" % [subj, pay, nm, str(main)])
			if kind == "double" and String(parts["main_kind"]) != "double":
				bad.append("%s>%s main_kind %s" % [subj, pay, parts["main_kind"]])
	check(bad.is_empty(), "every pair resolves (%d of %d wrong: %s)" % [bad.size(), n, ", ".join(bad.slice(0, 4))])


func test_a_cast_pair_carries_its_entry() -> void:
	var steam := _cast("fire", "water")
	var ex := Grammar.extras(steam)
	eq(steam.combo, "Steam", "fire then water")
	eq(String(ex.get("combo_kind", "")), "named", "a named reaction")
	eq(String(ex.get("combo_tier", "")), "control", "a cloud that blinds: the control tier")
	check(bool(ex.get("combo_mvp", false)), "an MVP pair")
	var plain := _cast("fire", "lightning")
	eq(plain.combo, "", "fire then lightning has no reaction name")
	eq(plain.name, "Fire-Shock Lance", "the two adjectives (lightning's part is Shock)")
	eq(String(Grammar.extras(plain).get("combo_kind", "")), "plain", "a plain pair")
	check(not bool(Grammar.extras(plain).get("combo_mvp", true)), "lightning is not MVP")
	eq(Grammar.spell_name("sound", "fire", "bolt", false), "Resounding-Fire Lance", "sound's part is Resounding")
	var thaw := _cast("fire", "ice")
	eq(thaw.name, "Thaw Lance", "fire with ice is Thaw (the matrix)")
	eq(String(Grammar.extras(thaw).get("combo_result", "")), String(Grammar.matrix_entry("fire", "ice")["result"]), "its result")


func test_doubles() -> void:
	var names := {}
	for id: String in _ids():
		var m := Grammar.matrix_entry(id, id)
		eq(String(m.get("kind", "")), "double", "%s then %s" % [id, id])
		var nm := String(m.get("name", ""))
		check(nm != "" and not names.has(nm), "%s's double has its own name (%s)" % [id, nm])
		names[nm] = true
		check(nm != Grammar.adjective(id), "%s's double is not just the adjective" % id)
	eq(names.size(), 28, "28 doubles")
	var one := _cast("fire", "")
	var two := _cast("fire", "fire")
	eq(two.name, "Inferno Lance", "fire then fire")
	eq(two.combo, "Inferno", "the double's word")
	check(bool(Grammar.extras(two).get("double", false)), "marked a double")
	near(two.power / one.power, Tuning.f("combo.double_power"), 1e-4, "power x combo.double_power")
	var two_tier := float(Grammar.extras(two)["cost_parts"]["tier"])
	near(two.mana_cost / one.mana_cost, Tuning.f("mana.payload_cost") * two_tier, 1e-4, "cost x mana.payload_cost (x its tier), like any payload")
	check(Tuning.f("combo.double_power") < Tuning.f("mana.payload_cost"), "a double is never more efficient than a mixed pair")
	eq(Grammar.spell_name("size", "size", "bolt", false, "", S.LARGE), "Outsize Lance", "Outsize drops the size word")
	eq(Grammar.spell_name("size", "size", "bolt", true, "", S.MEDIUM), "Inverse Outsize Lance", "reversed: to the scale floor")
	eq(Grammar.spell_name("earth", "earth", "raise", false, "", S.LARGE), "Great Landslide Rising", "other doubles keep it")


func test_order_matters_where_defined() -> void:
	var cases := [
		["air", "fire", "Firestorm", "fire", "air", "Blastfire"],
		["blades", "fire", "Searing", "fire", "blades", "Cinder"],
		["blades", "telekinesis", "Hook", "telekinesis", "blades", "Talons"],
		["gravity", "earth", "Meteor", "earth", "gravity", "Cairn"],
		["water", "blades", "Jetcut", "blades", "water", ""],
		["space", "water", "Cascade", "water", "space", ""],
		["light", "ice", "Prism", "ice", "light", "Snowblind"],
		["air", "earth", "Grit", "earth", "air", "Shrapnel"],
		["water", "lightning", "Charged", "lightning", "water", "Pulse"],
		["fire", "necromancy", "Pyre", "necromancy", "fire", "Emberhold"],
		["fire", "gravity", "Furnace", "gravity", "fire", "Slag"],
		["lightning", "sound", "Thunderclap", "sound", "lightning", "Static"],
		["ice", "blades", "", "blades", "ice", "Frostbite"],
	]
	for c: Array in cases:
		eq(Grammar.reaction_name(c[0], c[1]), String(c[2]), "%s then %s" % [c[0], c[1]])
		eq(Grammar.reaction_name(c[3], c[4]), String(c[5]), "%s then %s" % [c[3], c[4]])
	# a reaction of either order keeps one name, but each order keeps its subject's body
	for pr: Array in [["fire", "ice", "Thaw"], ["sound", "ice", "Splinter"], ["alchemy", "ice", "Glaze"], ["nature", "fire", "Wildfire"],
			["water", "air", "Spindrift"], ["alchemy", "fire", "Molten Bronze"], ["necromancy", "nature", "Corpse Bloom"], ["water", "nature", "Grove"]]:
		eq(Grammar.reaction_name(pr[0], pr[1]), String(pr[2]), "%s then %s" % [pr[0], pr[1]])
		eq(Grammar.reaction_name(pr[1], pr[0]), String(pr[2]), "%s then %s" % [pr[1], pr[0]])
	var ab := _cast("sound", "ice")
	var ba := _cast("ice", "sound")
	eq(ab.subject, "sound", "the wave is the body")
	eq(ba.subject, "ice", "the shard is the body")
	check(ab.damage_kind != ba.damage_kind or ab.mass_kg != ba.mass_kg, "two orders, two bodies")
	# how many ordered pairs differ by order
	var ids := _ids()
	var differ := 0
	for i in ids.size():
		for j in range(i + 1, ids.size()):
			if Grammar.spell_name(ids[i], ids[j], "bolt", false) != Grammar.spell_name(ids[j], ids[i], "bolt", false):
				differ += 1
	report("unordered pairs whose two orders are two names: %d of %d" % [differ, ids.size() * (ids.size() - 1) / 2])


func test_existing_names_unchanged() -> void:
	# the doc's 15 pairs and 2 order rules (אינטראקציות בין אלמנטים, הסדר קובע, the blades chapter)
	var inter := _json("res://data/interactions.json")
	eq((inter["pairs"] as Array).size(), 15, "15 pairs")
	eq((inter["order_rules"] as Array).size(), 3, "three order rules including the two floating water deliveries")
	for p: Dictionary in inter["pairs"]:
		var a := String(p["a"])
		var b := String(p["b"])
		if Grammar.order_entry(a, b).is_empty():
			eq(Grammar.reaction_name(a, b), String(p["name"]), "%s then %s" % [a, b])
			eq(String(Grammar.matrix_entry(a, b).get("name", "")), String(p["name"]), "the matrix repeats it")
		if String(p["order"]) == "any" and Grammar.order_entry(b, a).is_empty():
			eq(Grammar.reaction_name(b, a), String(p["name"]), "%s then %s" % [b, a])
	for o: Dictionary in inter["order_rules"]:
		eq(Grammar.reaction_name(String(o["subject"]), String(o["payload"])), String(o["name"]), "order rule")
		eq(Grammar.matrix_entry(o["subject"], o["payload"]).get("name"), o["name"], "order rule and book agree")
	var names := [
		["fire", "water", "Steam Lance"], ["water", "fire", "Steam Lance"], ["water", "ice", "Freezing Lance"],
		["water", "lightning", "Charged Lance"], ["air", "fire", "Firestorm Lance"], ["fire", "air", "Blastfire Lance"],
		["earth", "fire", "Magma Lance"], ["water", "earth", "Mud Lance"], ["ice", "air", "Blizzard Lance"],
		["earth", "telekinesis", "Hurled Stone Lance"], ["necromancy", "earth", "Bone and Stone Lance"],
		["fire", "necromancy", "Pyre Lance"], ["psychic", "necromancy", "Puppet Lance"],
		["water", "levitation", "Rain Veil Lance"], ["levitation", "water", "Floating Water Lance"], ["lightning", "metal", "Conduction Lance"],
		["blades", "fire", "Searing Lance"], ["blades", "ice", "Frostbite Lance"], ["ice", "blades", "Frost-Razor Lance"],
	]
	for c: Array in names:
		eq(Grammar.spell_name(c[0], c[1], "bolt", false), String(c[2]), "%s then %s" % [c[0], c[1]])
	# one-school names are untouched
	eq(Grammar.spell_name("fire", "", "bolt", false, "", S.LARGE), "Great Fire Lance", "no payload")
	eq(Grammar.spell_name("earth", "", "raise", true), "Stone Pit", "reversed noun")


func test_mvp_pairs_flagged() -> void:
	var mvp := _mvp_ids()
	eq(mvp.size(), 7, "7 MVP schools")
	var ids := _ids()
	var count := 0
	var named := 0
	for subj: String in ids:
		for pay: String in ids:
			var m := Grammar.matrix_entry(subj, pay)
			var want := mvp.has(subj) and mvp.has(pay)
			eq(bool(m.get("mvp", false)), want, "%s>%s mvp flag" % [subj, pay])
			if want:
				count += 1
				if String(m["kind"]) != "plain":
					named += 1
	eq(count, 49, "49 MVP ordered pairs (42 mixed + 7 doubles)")
	eq(named, 43, "43 of them named (the doubles included; Magma and Blizzard are MVP, Guy's decision)")
	# the doc's own pairs: both schools MVP means an MVP pair (Magma and Blizzard included)
	for p: Dictionary in _json("res://data/interactions.json")["pairs"]:
		eq(bool(p["mvp"]), mvp.has(String(p["a"])) and mvp.has(String(p["b"])), "%s mvp" % p["name"])


func test_reaction_names_are_parts() -> void:
	# each name is one catalog part (translated once), names one reaction, and is never a school adjective
	var inter := _json("res://data/interactions.json")
	var adjectives := {}
	for k: String in inter["subject_adjectives"]:
		adjectives[String(inter["subject_adjectives"][k])] = true
	var old := {}
	for p: Dictionary in inter["pairs"]:
		old[String(p["name"])] = true
	for o: Dictionary in inter["order_rules"]:
		old[String(o["name"])] = true
	var owners := {}
	for m: Dictionary in inter["matrix"]:
		if not m.has("name"):
			continue
		var nm := String(m["name"])
		var key := [String(m["subject"]), String(m["payload"])]
		key.sort()
		if not owners.has(nm):
			owners[nm] = {}
		(owners[nm] as Dictionary)["%s+%s" % key] = true
		check(not adjectives.has(nm), "%s is not a school adjective" % nm)
		check(SpellNames.catalog().has(nm), "%s is a catalog part" % nm)
		if not old.has(nm):
			for w: String in nm.split(" "):
				check(not adjectives.has(w), "%s holds no school adjective (%s)" % [nm, w])
	for nm: String in owners:
		eq((owners[nm] as Dictionary).size(), 1, "%s names one pair of schools (both orders at most)" % nm)
	report("reaction names: %d (%d new parts)" % [owners.size(), owners.size() - old.size()])


func test_combo_tuning() -> void:
	near(Tuning.f("combo.payload_share"), 0.6, 1e-6, "payload share")
	near(Tuning.f("combo.double_power"), 1.3, 1e-6, "double power")
	near(Tuning.f("combo.tier_cost_control"), 1.15, 1e-6, "control tier cost")
	eq(Tuning.i("combo.max_zones_per_player"), 2, "zones per player")


## Guy's decision ("שכל צירוף יהיה ייחודי"; DESIGN "מטריצת השילובים" rule 12): every one of the 784 pairs has a hook of its
## own, the one thing it does that no other pair does, and no two hooks are the same (compared after case, spacing and
## punctuation are folded away, so a copy with a changed comma still fails).
func test_every_combination_is_unique() -> void:
	var seen := {}
	var empty: Array = []
	var dup: Array = []
	for m: Dictionary in _json("res://data/interactions.json")["matrix"]:
		var key := "%s>%s" % [m["subject"], m["payload"]]
		var hook := String(m.get("hook", "")).strip_edges()
		if hook.length() < 20:
			empty.append(key)
			continue
		var folded := RegEx.create_from_string("[^a-z0-9]+").sub(hook.to_lower(), " ", true).strip_edges()
		if seen.has(folded):
			dup.append("%s = %s" % [key, seen[folded]])
		else:
			seen[folded] = key
	check(empty.is_empty(), "every pair has a hook of its own (%d without: %s)" % [empty.size(), ", ".join(empty.slice(0, 4))])
	check(dup.is_empty(), "no two pairs share a hook (%d do: %s)" % [dup.size(), ", ".join(dup.slice(0, 4))])
	eq(seen.size(), 784, "784 different hooks")


## Every reaction name in the matrix is a part of i18n/spells/catalog.json with a translator's note (a new name is one part,
## translated once), and the counts of DESIGN's numbers table hold.
func test_named_pairs_and_counts() -> void:
	var inter := _json("res://data/interactions.json")
	var cat := _json("res://i18n/spells/catalog.json")
	var kinds := {"double": 0, "named": 0, "plain": 0}
	var names := {}
	var control := 0
	var missing: Array = []
	var no_note: Array = []
	for m: Dictionary in inter["matrix"]:
		kinds[String(m["kind"])] += 1
		if String(m["tier"]) == "control":
			control += 1
		if String(m["kind"]) != "named":
			continue
		var nm := String(m["name"])
		names[nm] = true
		if not cat.has(nm):
			missing.append(nm)
		elif not (cat[nm] as Dictionary).has("note") and not _doc_pair_name(inter, nm):
			no_note.append(nm)
	check(missing.is_empty(), "every named pair's name is a catalog part (%d are not: %s)" % [missing.size(), ", ".join(missing.slice(0, 4))])
	check(no_note.is_empty(), "every new name carries a translator's note (%s)" % ", ".join(no_note.slice(0, 4)))
	eq(int(kinds["double"]), 28, "28 doubles")
	eq(int(kinds["named"]), 237, "237 named mixed pairs (DESIGN: target 150-250)")
	eq(int(kinds["plain"]), 519, "519 plain pairs")
	eq(names.size(), 209, "209 names on mixed pairs (28 kept by both orders)")
	eq(control, 448, "448 pairs in the control tier")
	# the two retired school parts (DESIGN "שני תארים שהוחלפו")
	eq(Grammar.adjective("lightning"), "Shock", "lightning's part")
	eq(Grammar.adjective("sound"), "Resounding", "sound's part (not Echo: that is the recast tap)")
	check(not cat.has("Storm") and not cat.has("Thunder"), "Storm and Thunder are no longer parts")
	report("named mixed pairs %d (%d names), plain %d, doubles %d" % [kinds["named"], names.size(), kinds["plain"], kinds["double"]])


func _doc_pair_name(inter: Dictionary, nm: String) -> bool:
	for p: Dictionary in inter["pairs"]:
		if String(p["name"]) == nm:
			return true
	for o: Dictionary in inter["order_rules"]:
		if String(o["name"]) == nm:
			return true
	return false


## No pair keeps an exception that a part can never be severed (CLAUDE.md: every part, the head included, can be severed,
## with DESIGN's two-stage and one-part-per-spell guards; a great cut can split the trunk).
func test_no_part_is_never_severed() -> void:
	var bad: Array = []
	var rx := RegEx.create_from_string("(?i)(never (takes|severs|cuts off) the (neck|head)|neck is never|head is never (severed|taken)|never the (neck|head)|no (neck|head) sever|without severing the (neck|head))")
	for m: Dictionary in _json("res://data/interactions.json")["matrix"]:
		for f: String in FIELDS:
			if rx.search(String(m.get(f, ""))) != null:
				bad.append("%s>%s %s" % [m["subject"], m["payload"], f])
	check(bad.is_empty(), "no head or neck exception (%s)" % ", ".join(bad.slice(0, 4)))

