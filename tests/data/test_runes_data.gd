extends OrdanTest
## data/runes.json: one rune per school, every rune its own (docs/DESIGN.md "הרונות: כל רונה אחרת (החלטה של גיא)").
## Every school has a rune; what each leaves is classed (control or mark) with a family, one control at most, inside the control
## immunity; no two runes share (dir, family); every dir is a real impulse spec; every rune pushes with a strength of its own and a
## great one knocks down; the tiers are KnockbackModel's (docs/tech/knockback.md 2.10), payload runes included; air and telekinesis
## differ in their push spec; no rune severs; and DESIGN's tables say what the data says.

const M := 59.3   # (a wizard, kg: docs/tech/knockback.md, as tests/data/test_knockback_math.gd)
const SIZES := ["tier_small", "tier_medium", "tier_great"]
const SECTION := "### הרונות: כל רונה אחרת (החלטה של גיא)"
const TIER_HE := {"נדנוד": "rock", "צעד": "stagger", "הפלה": "knockdown", "עף": "fly"}
const CLASS_HE := {"שליטה": "control", "סימן": "mark"}
## A vec that can be undefined (on the centre, standing still, nothing to conduct) needs a fallback.
const NEEDS_FALLBACK := ["from_centre", "to_centre", "own_step", "against_step", "to_conductor"]


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _data() -> Dictionary:
	var d: Variant = _json("res://data/runes.json")
	return d if d is Dictionary else {}


func _runes() -> Dictionary:
	return _data().get("runes", {})


func _tier_index(name_: String) -> int:
	return KnockbackModel.TIER_NAMES.find(name_)


## The school's own power before the channels (blood x blood.power), as the grammar gives it.
func _base(id: String) -> float:
	return Tuning.f("blood.power") if bool(Grammar.school(id).get("casts_with_blood", false)) else 1.0


## The tier KnockbackModel gives a push factor `k` at `size` (0..2) and `power`: gain_hit x rune.burst_J[size] x power x k,
## soft-capped, over a 59.3 kg wizard standing, no Ward.
func _model_tier(k: float, size: int, power: float) -> int:
	var J: float = float(Tuning.arr("rune.burst_J")[size]) * power
	return KnockbackModel.tier_of(KnockbackModel.soft_dv(KnockbackModel.hit_P(J, k) / M))


## The payload rule (DESIGN rule 11): the subject's k x (1 + school_push_k x combo.payload_share x |payload push|).
func _payload_k(subject: String, payload: String) -> float:
	var p := absf(float((Grammar.school(payload).get("element", {}) as Dictionary).get("push", 0.0)))
	return float(_runes()[subject]["knock"]["k"]) * (1.0 + Tuning.f("knockback.school_push_k") * Tuning.f("combo.payload_share") * p)


## The family that names what a rune does: its control's, else its first status's.
func _family(r: Dictionary) -> String:
	var st: Dictionary = _data().get("statuses", {})
	var first := ""
	for s: Dictionary in r["statuses"]:
		var e: Dictionary = st.get(String(s["id"]), {})
		if first == "":
			first = String(e.get("family", ""))
		if String(e.get("class", "")) == "control":
			return String(e["family"])
	return first


func test_every_school_has_one_rune() -> void:
	var runes := _runes()
	var want: Array = []
	for s: Dictionary in (_json("res://data/schools.json") as Dictionary)["schools"]:
		want.append(String(s["id"]))
	eq(want.size(), 28, "28 schools in data/schools.json (the blades included)")
	want.sort()
	var have: Array = runes.keys()
	have.sort()
	eq(have, want, "the runes are exactly the schools")


func test_what_a_rune_leaves_is_classed() -> void:
	var d := _data()
	var st: Dictionary = d.get("statuses", {})
	var used := {}
	var controls := 0
	for id: String in st:
		var e: Dictionary = st[id]
		check(["control", "mark"].has(String(e.get("class", ""))), "%s: class is control or mark" % id)
		check(String(e.get("family", "")) != "" and String(e.get("what", "")) != "", "%s: a family and what it does" % id)
	var cap := Tuning.f("rune.control_max_s")
	at_most(cap, Tuning.f("defense.cc_immunity_s"), "rune.control_max_s within the control immunity")
	var runes := _runes()
	for rid: String in runes:
		var n := 0
		for s: Dictionary in runes[rid]["statuses"]:
			var sid := String(s["id"])
			if not check(st.has(sid), "%s: status %s is classed in statuses" % [rid, sid]):
				continue
			check(not used.has(sid), "%s: status %s already left by %s (each status is one rune's)" % [rid, sid, used.get(sid, "")])
			used[sid] = rid
			check(float(s["s"]) >= 0.0, "%s.%s: s >= 0" % [rid, sid])
			if String(st[sid]["class"]) == "control":
				n += 1
				check(float(s["s"]) > 0.0 and float(s["s"]) <= cap, "%s: control %s lasts %.2f s, within (0, %.2f]" % [rid, sid, float(s["s"]), cap])
		check(n <= 1, "%s: at most one control (has %d)" % [rid, n])
		controls += n
		if rid != "chaos":
			check((runes[rid]["statuses"] as Array).size() > 0, "%s: leaves something" % rid)
	for sid: String in st:
		check(used.has(sid), "status %s is left by some rune" % sid)
	report("%d statuses classed; %d runes give a control, each <= %.1f s" % [st.size(), controls, cap])


func test_every_rune_is_its_own() -> void:
	var runes := _runes()
	var dirs: Dictionary = _data().get("dirs", {})
	var mech := {}
	var pair := {}
	var hooks := {}
	var fams := {}
	for id: String in runes:
		var r: Dictionary = runes[id]
		var m := String(r["mechanic"])
		var d := String(r["knock"]["dir"])
		check(dirs.has(d), "%s: knock.dir %s is in the dirs list" % [id, d])
		check(not mech.has(m), "%s: mechanic %s already used by %s" % [id, m, mech.get(m, "")])
		mech[m] = id
		# What it does to the player: no two runes push the same way AND leave the same kind of thing.
		var fam := _family(r) if id != "chaos" else "rolled"
		check(fam != "", "%s: a family" % id)
		var p := d + "|" + fam
		check(not pair.has(p), "%s: (dir, family) %s shared with %s" % [id, p, pair.get(p, "")])
		pair[p] = id
		fams[fam] = true
		var h := String(r.get("hook", ""))
		check(h != "" and not hooks.has(h), "%s: a hook of its own" % id)
		hooks[h] = id
	report("%d runes, %d mechanics, %d (dir, family) pairs, %d families, %d dirs" % [runes.size(), mech.size(), pair.size(), fams.size(), dirs.size()])


func test_every_dir_is_a_push() -> void:
	var d := _data()
	var dirs: Dictionary = d.get("dirs", {})
	var vocab: Dictionary = d.get("vocab", {})
	var used := {}
	for id: String in _runes():
		used[String(_runes()[id]["knock"]["dir"])] = true
	for name_: String in dirs:
		var e: Dictionary = dirs[name_]
		check(used.has(name_), "dir %s is used by a rune" % name_)
		if name_ == "rolled":
			continue
		check((vocab.get("vec", []) as Array).has(String(e.get("vec", ""))), "%s: vec %s is a direction rule" % [name_, e.get("vec", "")])
		check((vocab.get("at", []) as Array).has(String(e.get("at", ""))), "%s: at %s is a place on the body" % [name_, e.get("at", "")])
		check(["burst", "release", "status", "exit"].has(String(e.get("when", ""))), "%s: when %s" % [name_, e.get("when", "")])
		check(e.get("lift") is float and absf(float(e["lift"])) <= 1.0, "%s: lift in -1..1" % name_)
		check(String(e.get("rule", "")) != "", "%s: a rule in words" % name_)
		if NEEDS_FALLBACK.has(String(e["vec"])):
			check(String(e.get("fallback", "")) != "", "%s: a fallback where %s is undefined" % [name_, e["vec"]])
		# A vertical vec is all up or all down; a floor vec is never more than half lift (it is a push, not a launch).
		if String(e["vec"]) == "up":
			eq(float(e["lift"]), 1.0, "%s: up is lift 1" % name_)
		elif String(e["vec"]) == "down":
			eq(float(e["lift"]), -1.0, "%s: down is lift -1" % name_)
		else:
			at_most(absf(float(e["lift"])), 0.5, "%s: a floor push lifts at most half" % name_)


func test_push_strength_is_the_runes_own() -> void:
	var runes := _runes()
	var gap := Tuning.f("rune.k_min_gap")
	var ids: Array = []
	for id: String in runes:
		if id != "chaos":
			ids.append(id)
	var line := ""
	for a in ids.size():
		var ka := float(runes[ids[a]]["knock"]["k"]) * _base(ids[a])
		check(ka > 0.0, "%s: k > 0" % ids[a])
		check(String(runes[ids[a]]["knock"].get("why", "")) != "", "%s: why the push is what it is" % ids[a])
		check(float(runes[ids[a]]["knock"].get("push_s", -1.0)) >= 0.0, "%s: push_s >= 0" % ids[a])
		for b in range(a + 1, ids.size()):
			var kb := float(runes[ids[b]]["knock"]["k"]) * _base(ids[b])
			check(absf(ka - kb) >= gap - 1e-6, "%s (%.3f) and %s (%.3f) push alike (gap < %.2f)" % [ids[a], ka, ids[b], kb, gap])
		line += " %s %.2f" % [ids[a], ka]
	report("k x school power:" + line)


func test_great_knocks_down() -> void:
	# Great hits knock you off your feet (CLAUDE.md knockback rule): every rune, the holds and the blades included.
	var runes := _runes()
	for id: String in runes:
		if id == "chaos":
			continue
		at_least(float(_tier_index(String(runes[id]["knock"]["tier_great"]))), float(KnockbackModel.DOWN), "%s: a great rune knocks down" % id)


func test_air_and_telekinesis_never_alike() -> void:
	var runes := _runes()
	var d := _data()
	var dirs: Dictionary = d.get("dirs", {})
	var st: Dictionary = d.get("statuses", {})
	var air: Dictionary = runes["air"]
	var tk: Dictionary = runes["telekinesis"]
	var da: Dictionary = dirs[String(air["knock"]["dir"])]
	var dt: Dictionary = dirs[String(tk["knock"]["dir"])]
	check(String(air["mechanic"]) != String(tk["mechanic"]), "air and telekinesis: different mechanics")
	check(String(air["knock"]["dir"]) != String(tk["knock"]["dir"]), "air and telekinesis: different dirs")
	# Air: a gust: one impulse at the burst, under the whole body, all of it up, and no grip at all.
	eq([da["vec"], da["at"], da["when"], float(da["lift"])], ["up", "whole", "burst", 1.0], "air: straight up on every part at the burst")
	eq(float(air["knock"]["push_s"]), 0.0, "air: one impulse")
	for s: Dictionary in air["statuses"]:
		check(String(st[String(s["id"])]["class"]) != "control", "air never holds")
	# Telekinesis: a hand: grips one part and holds him (a control), then throws as one piece at release, not straight up.
	eq([dt["at"], dt["when"]], ["gripped_ankle", "release"], "telekinesis: gripped by one ankle, thrown at release")
	check(float(dt["lift"]) < float(da["lift"]), "telekinesis throws, it does not launch")
	eq(_family(tk), "hang", "telekinesis hangs him (a control)")
	check(float(tk["knock"]["k"]) != float(air["knock"]["k"]), "air and telekinesis push with different strength")


func test_no_rune_severs() -> void:
	var runes := _runes()
	for id: String in runes:
		eq(runes[id].get("can_sever", true), false, "%s: traps never sever" % id)


func test_the_named_runes_keep_their_nature() -> void:
	var runes := _runes()
	var dirs: Dictionary = _data().get("dirs", {})
	eq(_family(runes["ice"]), "hold", "ice roots the feet")
	eq(String(dirs[String(runes["ice"]["knock"]["dir"])]["when"]), "release", "ice pushes when the root lets go")
	eq(String(runes["earth"]["knock"]["dir"]), "up_away", "earth spikes knock up and away")
	eq(String(runes["water"]["knock"]["dir"]), "lift_drop", "the water geyser lifts and drops")
	eq(_family(runes["water"]), "wet", "the geyser leaves him wet")
	eq(_family(runes["fire"]), "burn", "the fire pillar sets him alight")
	eq(String(runes["fire"]["knock"]["tier_small"]), "rock", "the fire pillar's shove is small")
	eq(String(runes["blades"]["knock"]["dir"]), "fold", "the blades ring folds the legs where he stands")
	eq(String(dirs["fold"]["vec"]), "up", "fold: no travel, the rise at the shins")
	eq(_family(runes["blades"]), "wound", "the blades ring leaves a limp")
	# The pairs a player would lump together are apart (the critic's list).
	check(String(runes["nature"]["knock"]["dir"]) != String(runes["animation"]["knock"]["dir"]), "nature drags, animation dances")
	check(_family(runes["lightning"]) != _family(runes["sound"]) and String(runes["lightning"]["knock"]["dir"]) != String(runes["sound"]["knock"]["dir"]), "lightning and sound")
	check(_family(runes["ice"]) != _family(runes["necromancy"]) and _family(runes["necromancy"]) != "hold", "necromancy is no second ice root")
	check(_family(runes["alchemy"]) != _family(runes["gravity"]) and _family(runes["alchemy"]) != "heavy", "alchemy is no second gravity")
	for id: String in runes:
		var r: Dictionary = runes[id]
		# Every hit takes voxels at the impact point and knocks back: no rune deals no damage.
		check(String(r["damage_kind"]) != "none" and String(r["voxels"]) != "", "%s: takes voxels at the feet and legs" % id)
		check(not String(r["hook"]).contains("Guillotine"), "%s: no undefined names" % id)


func test_tiers_grow_with_size() -> void:
	var runes := _runes()
	for id: String in runes:
		var kn: Dictionary = runes[id]["knock"]
		if String(kn["dir"]) == "rolled":
			eq(id, "chaos", "only chaos rolls its rune")
			continue
		var t := [_tier_index(kn["tier_small"]), _tier_index(kn["tier_medium"]), _tier_index(kn["tier_great"])]
		check(t[0] >= 0 and t[1] >= 0 and t[2] >= 0, "%s: tiers are rock / stagger / knockdown / fly" % id)
		check(t[0] <= t[1] and t[1] <= t[2], "%s: tiers never fall with size %s" % [id, str(t)])


func test_tiers_are_the_knockback_models() -> void:
	var runes := _runes()
	var J: Array = Tuning.arr("rune.burst_J")
	eq(J.size(), 3, "rune.burst_J: small / medium / great")
	check(float(J[0]) < float(J[1]) and float(J[1]) < float(J[2]), "a bigger rune pushes more")
	var profiles := {}
	for id: String in runes:
		var kn: Dictionary = runes[id]["knock"]
		if String(kn["dir"]) == "rolled":
			continue
		var base := _base(id)
		var k := float(kn["k"])
		var line := "%-12s %-12s k %.2f:" % [id, kn["dir"], k * base]
		for i in 3:
			var want := _tier_index(kn[SIZES[i]])
			# A plain cast and a standing one (casting.standing_power) land in the same tier: the table holds for both.
			for p: float in [1.0, Tuning.f("casting.standing_power")]:
				eq(_model_tier(k, i, base * p), want, "%s %s at power %.2f" % [id, SIZES[i], base * p])
			line += " " + String(kn[SIZES[i]])
		profiles["%s/%s/%s" % [kn["tier_small"], kn["tier_medium"], kn["tier_great"]]] = true
		report(line)
	report("%d tier profiles (the strength in between is k's)" % profiles.size())
	# Charge raises the push like any spell: a great fire rune fully charged throws; a great air one throws to the cap.
	var full := Tuning.f("casting.charge_power_max")
	check(_model_tier(float(runes["fire"]["knock"]["k"]), 2, full) > _tier_index(runes["fire"]["knock"]["tier_great"]), "a charged fire rune pushes a tier harder")
	eq(_model_tier(float(runes["air"]["knock"]["k"]), 2, full), KnockbackModel.FLY, "a charged great air rune throws")


func test_payload_examples() -> void:
	var ex: Array = _data().get("payload_examples", [])
	eq(ex.size(), 6, "DESIGN's six MVP payload runes")
	var doc := _doc_rows(2)
	for e: Dictionary in ex:
		var s := String(e["subject"])
		var p := String(e["payload"])
		var k := _payload_k(s, p)
		near(float(e["k"]), k, 0.001, "%s > %s: k by the payload rule" % [s, p])
		for i in 3:
			for pw: float in [1.0, Tuning.f("casting.standing_power")]:
				eq(_model_tier(k, i, pw), _tier_index(String(e[SIZES[i]])), "%s > %s %s at power %.2f" % [s, p, SIZES[i], pw])
		# A pushing payload pushes harder than the subject alone, never softer.
		check(k >= float(_runes()[s]["knock"]["k"]), "%s > %s: the payload never softens the push" % [s, p])
		var row: Dictionary = doc.get(s + ">" + p, {})
		if check(not row.is_empty(), "%s > %s: in DESIGN's payload table" % [s, p]):
			near(float(row["k"]), k, 0.006, "%s > %s: DESIGN's k" % [s, p])
			eq(row["tiers"], [e["tier_small"], e["tier_medium"], e["tier_great"]], "%s > %s: DESIGN's tiers" % [s, p])
		report("%s > %s (%s): k %.3f %s / %s / %s" % [s, p, e["name"], k, e["tier_small"], e["tier_medium"], e["tier_great"]])


## DESIGN's tables in the runes section: 0 = the runes, 1 = the dirs, 2 = the payload examples; rows keyed by id.
func _doc_rows(which: int) -> Dictionary:
	var f := FileAccess.open("res://docs/DESIGN.md", FileAccess.READ)
	if f == null:
		return {}
	var lines := f.get_as_text().split("\n")
	var start := lines.find(SECTION)
	if start < 0:
		return {}
	var tables: Array = []
	var cur: Array = []
	for i in range(start + 1, lines.size()):
		var l := String(lines[i])
		if l.begins_with("### ") or l.begins_with("## "):
			break
		if l.begins_with("|"):
			cur.append(l)
		elif not cur.is_empty():
			tables.append(cur)
			cur = []
	if not cur.is_empty():
		tables.append(cur)
	if tables.size() <= which:
		return {}
	var out := {}
	var re_id := RegEx.create_from_string("\\(([a-z_]+)\\)\\s*$")
	var re_st := RegEx.create_from_string("\\(([a-z_]+)\\): (שליטה|סימן), ([0-9.]+) שנ'")
	var re_k := RegEx.create_from_string("^k ([0-9.]+)[^;]*; הרמה (-?[0-9.]+)")
	var re_pay := RegEx.create_from_string("\\(([a-z]+) > ([a-z]+),")
	var re_pk := RegEx.create_from_string("k ([0-9.]+): (.+)$")
	for l: String in (tables[which] as Array).slice(2):
		var cells: Array = []
		for c in l.split("|"):
			cells.append(String(c).strip_edges())
		cells = cells.slice(1, cells.size() - 1)
		if which == 0 and cells.size() >= 9:
			var m := re_id.search(cells[0])
			if m == null:
				continue
			var st: Array = []
			for sm in re_st.search_all(cells[2]):
				st.append([sm.get_string(1), CLASS_HE[sm.get_string(2)], float(sm.get_string(3))])
			var dm := re_id.search(cells[4])
			var km := re_k.search(cells[5])
			out[m.get_string(1)] = {"statuses": st, "dir": dm.get_string(1) if dm else "",
				"k": float(km.get_string(1)) if km else -1.0, "lift": float(km.get_string(2)) if km else -9.0, "tiers": _tiers_he(cells[6])}
		elif which == 1 and cells.size() >= 6:
			out[cells[0]] = {"lift": float(cells[2]), "users": Array(cells[5].split(", "))}
		elif which == 2 and cells.size() >= 3:
			var pm := re_pay.search(cells[0])
			var km2 := re_pk.search(cells[2])
			if pm and km2:
				out[pm.get_string(1) + ">" + pm.get_string(2)] = {"k": float(km2.get_string(1)), "tiers": _tiers_he(km2.get_string(2))}
	return out


func _tiers_he(cell: String) -> Array:
	var out: Array = []
	for t in cell.split(" / "):
		out.append(TIER_HE.get(String(t).strip_edges(), "?"))
	return out


func test_design_tables_match_the_data() -> void:
	var runes := _runes()
	var st: Dictionary = _data().get("statuses", {})
	var doc := _doc_rows(0)
	eq(doc.size(), runes.size(), "DESIGN's rune table has a row per rune")
	for id: String in runes:
		var r: Dictionary = runes[id]
		var row: Dictionary = doc.get(id, {})
		if not check(not row.is_empty(), "%s: a row in DESIGN's table" % id):
			continue
		eq(row["dir"], String(r["knock"]["dir"]), "%s: DESIGN's dir" % id)
		var want_st: Array = []
		for s: Dictionary in r["statuses"]:
			want_st.append([String(s["id"]), String(st[String(s["id"])]["class"]), float(s["s"])])
		eq(row["statuses"], want_st, "%s: DESIGN's statuses (id, class, s)" % id)
		if id == "chaos":
			continue
		near(float(row["k"]), float(r["knock"]["k"]), 0.0001, "%s: DESIGN's k" % id)
		eq(float(row["lift"]), float(_data()["dirs"][String(r["knock"]["dir"])]["lift"]), "%s: DESIGN's lift" % id)
		eq(row["tiers"], [r["knock"]["tier_small"], r["knock"]["tier_medium"], r["knock"]["tier_great"]], "%s: DESIGN's tiers" % id)
	var drows := _doc_rows(1)
	var dirs: Dictionary = _data()["dirs"]
	for name_: String in dirs:
		if name_ == "rolled":
			continue
		var row: Dictionary = drows.get(name_, {})
		if not check(not row.is_empty(), "dir %s: a row in DESIGN's dir table" % name_):
			continue
		eq(float(row["lift"]), float(dirs[name_]["lift"]), "dir %s: DESIGN's lift" % name_)
		var users: Array = []
		for id: String in runes:
			if String(runes[id]["knock"]["dir"]) == name_:
				users.append(id)
		eq(row["users"], users, "dir %s: DESIGN's runes" % name_)


func test_caps_and_ledges() -> void:
	at_least(float(Tuning.i("rune.max_waiting")), 1.0, "rune.max_waiting")
	at_most(float(Tuning.i("rune.max_waiting")), 3.0, "a few runes wait, never a minefield")
	at_most(Tuning.f("rune.control_max_s"), Tuning.f("defense.cc_immunity_s"), "a rune's control ends inside the immunity")
	# No rune carries a foe further than its ledge clearance: the drag and the prototype's furthest throw (3.7 m).
	check(Tuning.f("rune.ledge_clear_m") > float(_runes()["nature"]["params"]["drag_m"]), "the nature drag stops short of a ledge")
	check(Tuning.f("rune.ledge_drop_m") > 0.0, "a ledge is a drop deeper than rune.ledge_drop_m")
	var lb: Dictionary = _runes()["size"]["params"]
	at_most(float(lb["next_hit_push_k"]), 2.0, "size: the light body at most doubles one push")


func test_numbers_are_documented() -> void:
	var runes := _runes()
	for id: String in runes:
		var r: Dictionary = runes[id]
		check(String(r.get("doc", "")) != "", "%s: doc section" % id)
		eq(r.get("impl", false), true, "%s: impl (a design number)" % id)
		check(float(r["radius_scale"]) > 0.0, "%s: radius_scale > 0" % id)
		var times := [float(r["knock"]["push_s"])]
		for s: Dictionary in r["statuses"]:
			times.append(float(s["s"]))
		for k: String in (r.get("params", {}) as Dictionary):
			var v: Variant = r["params"][k]
			check(v is float or v is int or v is Array, "%s.params.%s is a number" % [id, k])
			# A param is never a second copy of a status time or the push time (one number, one place).
			if k.ends_with("_s") and not k.ends_with("_per_s") and (v is float or v is int):
				check(not times.has(float(v)), "%s.params.%s repeats a status or push time" % [id, k])
	for k: String in ["rune.burst_J", "rune.warning_s", "rune.ward_pitch_deg", "rune.ward_status_k", "rune.payload_blast_push",
			"rune.max_waiting", "rune.control_max_s", "rune.ledge_drop_m", "rune.ledge_clear_m", "rune.k_min_gap", "combo.payload_share", "chaos.power"]:
		check(Tuning.keys().has(k), "tuning %s" % k)
