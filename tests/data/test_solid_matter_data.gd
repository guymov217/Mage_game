extends OrdanTest
## SPELL MATTER IS SOLID (Guy's order, CLAUDE.md; docs/DESIGN.md "חומר של קסם הוא מוצק"; data/solid_matter.json):
## every school is classified; every physical school Guy named has matter (or carries it) in every form; energy schools
## have none; every material entry is valid and documented; fluids only splash; no material ever passes through; the
## lodge numbers keep a stub out of the body and never come out the far side; the limits, the network split and the 12 m
## read hold; alchemy maps every Forge material; and the rule (SolidMatter.resolve) gives the cases Guy saw: the Stone
## Burst's chunks stop and drop at his feet, grit, shards, needles and thorns lodge, water splashes, the mark sticks.

## Guy's list (CLAUDE.md "SPELL MATTER IS SOLID"): the schools of physical matter, and the pure-energy ones.
const PHYSICAL := ["earth", "ice", "metal", "blades", "necromancy", "life", "nature", "alchemy", "animation", "beasts",
	"gravity", "telekinesis", "water", "blood"]
const ENERGY := ["fire", "light", "air", "lightning", "sound", "psychic", "shadow", "arcane"]
const FLUIDS := ["water", "blood"]
const CLASSES := ["matter", "fluid", "carrier", "energy", "borrow"]
const STATES := ["solid", "fluid", "wrap", "creature"]
const BLOWS := ["point", "edge", "blunt"]
const STAY_MODES := ["timed", "knock"]
## Forms that are on their own branches (design/new-forms) and schools that are (design/blades).
const PENDING_FORMS := ["mark", "tether", "orbit"]
const PENDING_SCHOOLS := ["blades"]


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _d() -> Dictionary:
	return SolidMatter.data()


func _school_ids() -> Array:
	var out: Array = []
	for s: Dictionary in (_json("res://data/schools.json") as Dictionary)["schools"]:
		out.append(String(s["id"]))
	return out


func _form_ids() -> Array:
	var out: Array = []
	for e: Dictionary in (_json("res://data/endings.json") as Dictionary)["endings"]:
		out.append(String(e["id"]))
	for f: String in PENDING_FORMS:
		if not out.has(f):
			out.append(f)
	return out


func test_file_parses_and_is_documented() -> void:
	var d := _d()
	check(not d.is_empty(), "data/solid_matter.json parses")
	eq(String(d.get("doc", "")), "חומר של קסם הוא מוצק", "the file names its DESIGN section")
	var design := FileAccess.get_file_as_string("res://docs/DESIGN.md")
	check(design.find("### חומר של קסם הוא מוצק") >= 0, "DESIGN.md has the section")
	var rules: Dictionary = d["rules"]
	at_least(rules.size(), 30, "rules")
	for k: String in rules:
		var e: Dictionary = rules[k]
		check(e.has("value"), "%s has a value" % k)
		check(String(e.get("doc", "")).find("חומר של קסם הוא מוצק") >= 0, "%s points to its DESIGN section" % k)
	for id: String in d["materials"]:
		var m: Dictionary = d["materials"][id]
		check(String(m.get("doc", "")).find("חומר של קסם הוא מוצק") >= 0, "%s points to its DESIGN section" % id)
		check(bool(m.get("impl", false)), "%s is marked impl (chosen in design, calibrated in phase 3)" % id)


func test_every_school_is_classified() -> void:
	var schools: Dictionary = _d()["schools"]
	var ids := _school_ids()
	# (A pending school that has landed in data/schools.json, as the blades have with the runes, counts on top of the 27.)
	var landed := PENDING_SCHOOLS.filter(func(p: String) -> bool: return ids.has(p)).size()
	eq(ids.size(), 27 + landed, "27 schools in data/schools.json (+%d pending school(s) landed)" % landed)
	for id: String in ids + PENDING_SCHOOLS:
		check(schools.has(id), "%s is classified" % id)
	for id: String in schools:
		check(ids.has(id) or PENDING_SCHOOLS.has(id), "%s is a real school" % id)
		check(String((schools[id] as Dictionary).get("class", "")) in CLASSES, "%s has a known class" % id)


func test_physical_schools_have_matter_in_every_form() -> void:
	var d := _d()
	var schools: Dictionary = d["schools"]
	var mats: Dictionary = d["materials"]
	var forms := _form_ids()
	eq(forms.size(), 11, "the 8 endings and the 3 new forms")
	for id: String in PHYSICAL:
		var s: Dictionary = schools.get(id, {})
		var cls := String(s.get("class", ""))
		check(cls in ["matter", "fluid", "carrier"], "%s is physical (%s)" % [id, cls])
		if cls == "carrier":
			var carries: Array = s.get("carries", [])
			check(not carries.is_empty(), "%s carries matter" % id)
			for c: String in carries:
				check(c == "*" or mats.has(c), "%s carries a known material %s" % [id, c])
			continue
		var own: Array = s.get("materials", [])
		check(not own.is_empty(), "%s has its materials" % id)
		for mid: String in own:
			check(mats.has(mid), "%s's material %s exists" % [id, mid])
			check(((mats.get(mid, {}) as Dictionary).get("schools", []) as Array).has(id), "%s lists %s among its schools" % [mid, id])
		var fm: Dictionary = s.get("forms", {})
		for f: String in forms:
			check(fm.has(f), "%s says what its %s throws" % [id, f])
			var v: Variant = fm.get(f, [])
			if v is String:
				eq(String(v), "by_target", "%s %s: only alchemy's 'by_target'" % [id, f])
				eq(id, "alchemy", "only alchemy throws by target")
				continue
			check(not (v as Array).is_empty(), "%s's %s throws matter (Guy: every form of a physical school)" % [id, f])
			for mid: String in v:
				check(own.has(mid), "%s's %s throws its own material %s" % [id, f, mid])


func test_energy_schools_have_no_matter() -> void:
	var d := _d()
	var schools: Dictionary = d["schools"]
	for id: String in ENERGY:
		var s: Dictionary = schools.get(id, {})
		eq(String(s.get("class", "")), "energy", "%s is pure energy" % id)
	for id: String in schools:
		var s: Dictionary = schools[id]
		var cls := String(s.get("class", ""))
		if cls in ["energy", "borrow"]:
			check(not s.has("materials") and not s.has("forms") and not s.has("carries"), "%s has no matter of its own" % id)
		if cls in ["energy", "carrier"]:
			check(String(s.get("energy_contact", "")) in ["pass", "wrap", "dissolve"], "%s says how its energy meets a body" % id)
	for mid: String in d["materials"]:
		for sc: String in (d["materials"][mid] as Dictionary).get("schools", []):
			var cls := String((schools.get(sc, {}) as Dictionary).get("class", ""))
			check(cls in ["matter", "fluid"], "%s is made by %s, a school of matter (%s)" % [mid, sc, cls])
			check(not ENERGY.has(sc), "no energy school (%s) makes %s" % [sc, mid])


func test_every_material_is_valid() -> void:
	var d := _d()
	var mats: Dictionary = d["materials"]
	at_least(mats.size(), 25, "materials")
	var used := {}
	for id: String in d["schools"]:
		var s: Dictionary = d["schools"][id]
		for mid: String in s.get("materials", []):
			used[mid] = true
		for mid: String in s.get("carries", []):
			used[mid] = true
	for id: String in mats:
		var m: Dictionary = mats[id]
		check(used.has(id), "%s is made or carried by some school" % id)
		var st := String(m.get("state", ""))
		check(st in STATES, "%s state %s" % [id, st])
		check(String(m.get("blow", "")) in BLOWS, "%s blow type" % id)
		check(float(m.get("density", 0)) > 0.0, "%s density" % id)
		var sz: Array = m.get("size_m", [])
		check(sz.size() == 2 and float(sz[0]) > 0.0 and float(sz[0]) < float(sz[1]), "%s size range" % id)
		check(String(m.get("read_12m", "")) != "", "%s says how the foe reads it from 12 m" % id)
		var contact: Array = m.get("contact", [])
		check(not contact.is_empty(), "%s has outcomes" % id)
		check(not contact.has("pass"), "%s never passes through (SPELL MATTER IS SOLID)" % id)
		for c: String in contact:
			check(c in SolidMatter.OUTCOMES, "%s outcome %s is known" % [id, c])
		match st:
			"solid":
				check(contact.has("deflect"), "%s can at least stop and drop" % id)
				check(not contact.has("splash") and not contact.has("wrap"), "%s: a solid neither splashes nor wraps" % id)
				var h := float(m.get("hardness", -1.0))
				var sh := float(m.get("sharpness", -1.0))
				check(h >= 0.0 and h <= 1.0 and sh >= 0.0 and sh <= 1.0, "%s hardness and sharpness in 0..1" % id)
				var df: Dictionary = m.get("deflect", {})
				check(float(df.get("restitution", -1)) >= 0.0 and float(df.get("restitution", 2)) <= 1.0, "%s restitution" % id)
				check(float(df.get("friction", -1)) >= 0.0 and float(df.get("friction", 2)) <= 1.0, "%s friction" % id)
				eq(contact.has("lodge"), m.has("lodge"), "%s: lodge outcome iff lodge numbers" % id)
				eq(contact.has("glance"), m.has("lodge"), "%s: a sharp piece can glance, a blunt one cannot" % id)
				eq(contact.has("shatter"), m.has("shatter"), "%s: shatter outcome iff shatter numbers" % id)
				if m.has("lodge"):
					_check_lodge(id, m)
				else:
					check(sh <= 0.3, "%s: only blunt matter has no lodge" % id)
				if m.has("shatter"):
					var s: Dictionary = m["shatter"]
					check(float(s["e_min_j"]) > 0.0, "%s shatter energy" % id)
					check(mats.has(String(s["into"])), "%s shatters into a known material" % id)
					check(int(s["pieces"][0]) >= 2 and int(s["pieces"][0]) <= int(s["pieces"][1]), "%s shatter pieces" % id)
			"wrap":
				eq(contact, ["wrap"], "%s only wraps" % id)
				var w: Dictionary = m.get("wrap", {})
				check(float(w.get("grip_s", 0)) > 0.0 and float(w.get("grip_s", 9)) <= 2.5, "%s grip is a short control (<= 2.5 s)" % id)
				check(float(w.get("break_j", 0)) > 0.0, "%s can be broken" % id)
				check(String(w.get("how", "")).find("outside the robe") >= 0 or String(w.get("how", "")).find("round") >= 0, "%s grows round the part, never through" % id)
			"creature":
				check(contact.has("bump"), "%s collides as a body" % id)
				eq(String((m.get("creature", {}) as Dictionary).get("layer", "")), "BODY", "%s is on the body layer" % id)


func _check_lodge(id: String, m: Dictionary) -> void:
	var l: Dictionary = m["lodge"]
	var smax := float(l.get("size_max_m", 0))
	check(smax > 0.0, "%s lodge size" % id)
	check(float(l.get("e_min_j", 0)) > 0.0, "%s lodge energy threshold" % id)
	check(float(l.get("angle_max_deg", 0)) > 0.0 and float(l.get("angle_max_deg", 99)) <= 90.0, "%s lodge angle" % id)
	var dm: Array = l.get("depth_m", [0, 0])
	check(float(dm[0]) > 0.0 and float(dm[0]) < float(dm[1]), "%s depth range" % id)
	check(float(l.get("depth_per_j", 0)) > 0.0, "%s depth grows with energy" % id)
	var proud := float(l.get("proud_min", 0))
	check(proud >= 0.3 and proud <= 0.9, "%s keeps a stub out of the body" % id)
	at_most(float(dm[1]), (1.0 - proud) * smax + 1e-6, "%s: the deepest lodge leaves its stub out" % id)
	var tip := float(l.get("snap_tip_m", 0))
	eq((m["contact"] as Array).has("snap"), tip > 0.0, "%s: snap outcome iff a snap tip" % id)
	if tip > 0.0:
		check(tip < smax, "%s snaps to a tip smaller than what lodges whole" % id)
	var st: Dictionary = l.get("stay", {})
	check(String(st.get("mode", "")) in STAY_MODES, "%s says how long it stays" % id)
	if String(st.get("mode", "")) == "timed":
		var s: Array = st.get("s", [0, 0])
		check(float(s[0]) > 0.0 and float(s[0]) < float(s[1]), "%s stays a while" % id)
	else:
		check(float(st.get("hold_dv", 0)) > 0.0, "%s falls out on a hard knock" % id)
	check(String(l.get("while", "")) != "", "%s says what it does while stuck" % id)
	check(String(l.get("out", "")) != "", "%s says what it leaves behind" % id)
	check(float(m.get("hardness", 0)) >= float(SolidMatter.rule("lodge.body_hardness")) + float(SolidMatter.rule("lodge.hardness_margin")) - 1e-6,
		"%s is hard enough to lodge in a body" % id)


func test_fluids_splash_only() -> void:
	var d := _d()
	var mats: Dictionary = d["materials"]
	for sc: String in FLUIDS:
		eq(String((d["schools"][sc] as Dictionary)["class"]), "fluid", "%s is a fluid school" % sc)
	var fluids := 0
	for id: String in mats:
		var m: Dictionary = mats[id]
		if String(m["state"]) != "fluid":
			continue
		fluids += 1
		eq(m["contact"], ["splash"], "%s only splashes" % id)
		check(not m.has("lodge") and not m.has("deflect") and not m.has("shatter") and not m.has("wrap"), "%s has no solid outcome" % id)
		var sp: Dictionary = m.get("splash", {})
		check(bool(sp.get("never_through", false)), "%s never passes through" % id)
		check(float(sp.get("wet", -1)) >= 0.0 and String(sp.get("then", "")) != "" and String(sp.get("floor", "")) != "", "%s soaks, then drips or sets, and pools" % id)
	at_least(fluids, 4, "water, blood, mud, magma (and glue)")
	for id: String in ["water", "blood"]:
		eq(String((mats[id] as Dictionary)["state"]), "fluid", "%s is a fluid" % id)
	check(bool(SolidMatter.rule("splash.never_through")), "the rule: fluids never through")


func test_forms_and_limits() -> void:
	var d := _d()
	var forms: Dictionary = d["forms"]
	for f: String in _form_ids():
		check(forms.has(f), "form %s has its contact rule" % f)
		check(String((forms.get(f, {}) as Dictionary).get("how", "")) != "", "form %s says how" % f)
	eq(String(forms["mark"]["contact"]), "stick", "the mark's dart sticks (no blow: Guy's mark rule)")
	eq(String(forms["rune"]["contact"]), "rising", "rune matter rises and halts at the body")
	check(String(forms["rune"]["how"]).find("never sever") >= 0, "traps never sever")
	var per_w := int(SolidMatter.rule("lodge.max_per_wizard"))
	var per_part: Dictionary = SolidMatter.rule("lodge.max_per_part")
	at_least(per_part.size(), 8, "a cap for every kind of part")
	for k: String in per_part:
		check(int(per_part[k]) >= 1 and int(per_part[k]) <= per_w, "part cap %s" % k)
	at_least(int(SolidMatter.rule("lodge.scene_drawn_max")), per_w * 4, "a duel of 4 can show every wizard's lodged pieces")
	at_most(6 * 4, int(SolidMatter.rule("sweep.particle_colliders_scene_max")), "particle colliders fit 4 wizards")
	near(float(SolidMatter.rule("lodge.part_depth_share")), 0.5, 1e-6, "never past half the part: never out the far side")
	eq(String(SolidMatter.rule("lodge.severed")), "goes_with_part", "lodged pieces go with a severed part")
	eq(String(SolidMatter.rule("blow.sever")), "form", "matter never severs by itself")
	var auth: Array = SolidMatter.rule("net.authoritative")
	var cosm: Array = SolidMatter.rule("net.cosmetic")
	check(auth.has("outcome") and auth.has("lodge transform in part space") and auth.has("fall-out tick"), "the host owns the outcome")
	for c: String in cosm:
		check(not auth.has(c), "%s is either authoritative or cosmetic" % c)
	at_least(float(SolidMatter.rule("read.stub_m")) * float(SolidMatter.rule("read.px_per_m_12m")) + 0.2, float(SolidMatter.rule("read.min_px")),
		"a lodged stub reads from 12 m")
	at_least(float(SolidMatter.rule("read.pile_m")) * float(SolidMatter.rule("read.px_per_m_12m")), float(SolidMatter.rule("read.min_px")), "the pile reads from 12 m")


func test_alchemy_maps_every_forge_material() -> void:
	var d := _d()
	var a: Dictionary = d["alchemy_targets"]
	var amap: Dictionary = a["map"]
	var forge: Dictionary = (_json("res://data/materials.json") as Dictionary)["materials"]
	for fid: String in forge:
		check(amap.has(fid), "alchemy knows what %s becomes" % fid)
		var e: Variant = amap.get(fid)
		if fid in ["ember", "air", "mind"]:
			check(e == null, "%s is a spell's energy body: no matter" % fid)
			continue
		check(e is Dictionary, "%s maps to matter" % fid)
		if e is Dictionary:
			for k: String in ["small", "large"]:
				check((d["materials"] as Dictionary).has(String((e as Dictionary).get(k, ""))), "%s %s is a known material" % [fid, k])
			for k: String in ((e as Dictionary).get("override", {}) as Dictionary):
				check(k in ["hardness", "density", "restitution"], "%s overrides a known field %s" % [fid, k])
	eq(SolidMatter.alchemy_material("lead", 0.1), "lead_slug", "lead becomes a slug")
	eq(SolidMatter.alchemy_material("ice", 0.03), "ice_shard", "small ice is a shard")
	eq(SolidMatter.alchemy_material("water", 0.2), "water", "water splashes")


func test_resolve_cases_guy_saw() -> void:
	# The Stone Burst's chunks (the video): a 15 cm chunk of ~5 kg at 6 m/s stops on his shins and drops.
	var r := SolidMatter.resolve("stone_chunk", 0.15, 5.0, 6.0, 10.0)
	eq(String(r.kind), "deflect", "a Burst stone chunk stops and drops")
	at_most(float(r.blow_k), 1.3, "its blow carries its momentum, never more")
	# A great earth bolt's stone cracks on him.
	eq(String(SolidMatter.resolve("stone_chunk", 0.3, 15.0, 25.0, 0.0).kind), "shatter", "a great stone cracks on him into pieces")
	# Burst grit: fast grit lodges, slow grit bounces off.
	eq(String(SolidMatter.resolve("stone_pebble", 0.03, 0.07, 10.0, 20.0).kind), "lodge", "fast grit studs the robe")
	eq(String(SolidMatter.resolve("stone_pebble", 0.03, 0.07, 6.0, 20.0).kind), "deflect", "slow grit bounces off")
	# An ice Burst shard lodges, shallow, with its stub out.
	var ice := SolidMatter.resolve("ice_shard", 0.06, 0.012, 20.0, 15.0)
	eq(String(ice.kind), "lodge", "an ice shard lodges")
	check(float(ice.depth_m) > 0.0 and float(ice.proud_m) >= 0.4 * 0.06 - 1e-6, "with a stub out")
	# A medium ice bolt (49.7 N s at 22 m/s): the lance is too long, its tip breaks off in him.
	var lance := SolidMatter.resolve("ice_shard", 0.45, 2.26, 22.0, 5.0)
	eq(String(lance.kind), "snap", "an ice lance snaps: the tip lodges")
	near(float(lance.tip_m), 0.15, 1e-6, "a 15 cm tip")
	at_most(float(lance.depth_m), 0.5 * 0.2 + 1e-6, "never deeper than half a 20 cm part")
	# Too oblique: it skids off.
	eq(String(SolidMatter.resolve("ice_shard", 0.06, 0.012, 20.0, 70.0).kind), "glance", "an oblique shard glances")
	# A blade lodges point first and glances edge first.
	eq(String(SolidMatter.resolve("blade", 0.3, 0.4, 25.0, 10.0, "point").kind), "lodge", "a blade point-first lodges")
	eq(String(SolidMatter.resolve("blade", 0.3, 0.4, 25.0, 10.0, "edge").kind), "glance", "a blade edge-first cuts and falls")
	eq(String(SolidMatter.resolve("metal_needle", 0.1, 0.05, 30.0, 10.0).kind), "lodge", "a needle lodges")
	eq(String(SolidMatter.resolve("thorn", 0.03, 0.002, 25.0, 10.0).kind), "lodge", "a thorn lodges")
	eq(String(SolidMatter.resolve("bone_splinter", 0.1, 0.03, 20.0, 10.0).kind), "lodge", "a bone splinter lodges")
	eq(String(SolidMatter.resolve("wood_stake", 0.5, 1.0, 20.0, 10.0).kind), "snap", "a long stake snaps")
	# Armour and the Ward take nothing.
	eq(String(SolidMatter.resolve("metal_needle", 0.1, 0.05, 30.0, 10.0, "point", "body", 0.85).kind), "deflect", "iron armour stops a needle")
	eq(String(SolidMatter.resolve("ice_shard", 0.06, 0.012, 20.0, 0.0, "point", "ward").kind), "deflect", "the Ward stops matter")
	# Fluids, wraps, creatures, the mark.
	eq(String(SolidMatter.resolve("water", 0.3, 2.0, 15.0, 0.0).kind), "splash", "water splashes")
	eq(String(SolidMatter.resolve("blood", 0.1, 0.3, 10.0, 0.0).kind), "splash", "blood splashes")
	eq(String(SolidMatter.resolve("vine", 0.04, 0.2, 3.0, 0.0).kind), "wrap", "a vine wraps")
	eq(String(SolidMatter.resolve("creature_body", 0.5, 4.0, 5.0, 0.0).kind), "bump", "a beast collides")
	eq(String(SolidMatter.resolve("stone_pebble", 0.03, 0.07, 20.0, 0.0, "point", "body", -1.0, 0.2, "mark").kind), "stick", "the mark sticks, no blow")
	# Nothing ever passes, for every material at every energy and angle.
	for id: String in _d()["materials"]:
		for v: float in [0.5, 5.0, 40.0]:
			for ang: float in [0.0, 45.0, 85.0]:
				var o := SolidMatter.resolve(id, 0.1, 0.5, v, ang)
				check(String(o.kind) in SolidMatter.OUTCOMES, "%s at %.1f m/s, %d deg: %s" % [id, v, int(ang), o.kind])
				if o.has("depth_m"):
					at_most(float(o.depth_m), 0.5 * 0.2 + 1e-6, "%s never past half the part" % id)
