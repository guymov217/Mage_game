extends OrdanTest
## data/runes.json: one rune per school, every rune its own (docs/DESIGN.md "הרונות: כל רונה אחרת (החלטה של גיא)").
## Every school has a rune; what each leaves is classed (control or mark) with a family of its own, one control at most, the whole
## helpless window inside the cap; no two controls take the same things away and only ice holds him in place; every rune pushes with
## its own impulse spec, and two pushes that are alike land in different body zones with a strength and a travel a player can tell
## apart (not only different labels); the tiers are KnockbackModel's (docs/tech/knockback.md 2.10), payload and chaos runes included;
## air launches highest, telekinesis hangs low and briefly; no rune throws anyone off the map (the ledge lip); no rune severs; and
## DESIGN's tables say what the data says.

const M := 59.3   # (a wizard, kg: docs/tech/knockback.md, as tests/data/test_knockback_math.gd)
const SIZES := ["tier_small", "tier_medium", "tier_great"]
const SECTION := "### הרונות: כל רונה אחרת (החלטה של גיא)"
const TIER_HE := {"נדנוד": "rock", "צעד": "stagger", "הפלה": "knockdown", "עף": "fly"}
const CLASS_HE := {"שליטה": "control", "סימן": "mark"}
## A vec that can be undefined (on the centre, standing still, nothing to conduct) needs a fallback.
const NEEDS_FALLBACK := ["from_centre", "to_centre", "own_step", "against_step", "to_conductor", "ring_tangent"]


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


func _dir(id: String) -> Dictionary:
	return (_data()["dirs"] as Dictionary)[String(_runes()[id]["knock"]["dir"])]


func _tier_index(name_: String) -> int:
	return KnockbackModel.TIER_NAMES.find(name_)


## The school's own power before the channels (blood x blood.power), as the grammar gives it.
func _base(id: String) -> float:
	return Tuning.f("blood.power") if bool(Grammar.school(id).get("casts_with_blood", false)) else 1.0


## The push's speed (m/s) KnockbackModel gives a push factor `k` at `size` (0..2) and `power`: gain_hit x rune.burst_J[size] x power
## x k, soft-capped, over a 59.3 kg wizard standing, no Ward (x knockback.air_k when he is in the air).
func _model_dv(k: float, size: int, power: float, airborne := false) -> float:
	var J: float = float(Tuning.arr("rune.burst_J")[size]) * power
	return KnockbackModel.soft_dv(KnockbackModel.hit_P(J, k, airborne) / M)


func _model_tier(k: float, size: int, power: float) -> int:
	return KnockbackModel.tier_of(_model_dv(k, size, power))


## How far a push of `dv` m/s carries his trunk on open ground: knockback.travel_measured (docs/tech/knockback.md 8.3), linear
## between the measured points and on past the last one.
func _travel(dv: float) -> float:
	var pts: Array = Tuning.arr("knockback.travel_measured")
	var px := 0.0
	var py := 0.0
	for p: Array in pts:
		if dv <= float(p[0]):
			return py + (float(p[1]) - py) * (dv - px) / (float(p[0]) - px)
		px = float(p[0])
		py = float(p[1])
	var a: Array = pts[pts.size() - 2]
	return py + (py - float(a[1])) * (dv - px) / (px - float(a[0]))


func _g() -> float:
	return float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8))


## The upward speed a rune's push may give: knockback.vy_max, except the air rune's own rune.air_vy_max.
func _vy_cap(id: String) -> float:
	return Tuning.f("rune.air_vy_max") if id == "air" else Tuning.f("knockback.vy_max")


## [travel along the floor (m), rise of the trunk (m)] of rune `id` at `size` and `power`: lift is the sine of the push's elevation.
func _effect(id: String, size: int, power := 1.0) -> Array:
	var lift := float(_dir(id)["lift"])
	var dv := _model_dv(float(_runes()[id]["knock"]["k"]) * _base(id), size, power)
	var vy := minf(dv * maxf(lift, 0.0), _vy_cap(id))
	return [_travel(dv * sqrt(maxf(0.0, 1.0 - lift * lift))), vy * vy / (2.0 * _g())]


## The body zone of a place on the body (vocab.zones).
func _zone(at: String) -> String:
	var zones: Dictionary = (_data()["vocab"] as Dictionary)["zones"]
	for z: String in zones:
		if (zones[z] as Array).has(at):
			return z
	return ""


## What a push is like: its vec, the sign of its lift and when it lands.
func _push_class(id: String) -> String:
	var d := _dir(id)
	return "%s|%d|%s" % [d["vec"], int(signf(float(d["lift"]))), d["when"]]


## The payload rule (DESIGN rule 11): the subject's k x (1 + school_push_k x combo.payload_share x |payload push|), unless the
## subject destroys the payload's mass (push_lost).
func _payload_k(subject: String, payload: String, lost := false) -> float:
	var p := 0.0 if lost else absf(float((Grammar.school(payload).get("element", {}) as Dictionary).get("push", 0.0)))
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


## The control a rune leaves ({} if none), with its time.
func _control(id: String) -> Dictionary:
	var st: Dictionary = _data().get("statuses", {})
	for s: Dictionary in _runes()[id]["statuses"]:
		var e: Dictionary = st.get(String(s["id"]), {})
		if String(e.get("class", "")) == "control":
			return e.merged({"id": s["id"], "s": s["s"]})
	return {}


func _status_s(id: String, sid: String) -> float:
	for s: Dictionary in _runes()[id]["statuses"]:
		if String(s["id"]) == sid:
			return float(s["s"])
	return -1.0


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
	var caps: Dictionary = (d["vocab"] as Dictionary)["takes"]
	var used := {}
	var controls := 0
	for id: String in st:
		var e: Dictionary = st[id]
		check(["control", "mark"].has(String(e.get("class", ""))), "%s: class is control or mark" % id)
		check(String(e.get("family", "")) != "" and String(e.get("what", "")) != "", "%s: a family and what it does" % id)
		if String(e.get("class", "")) == "control":
			var t: Array = e.get("takes", [])
			check(not t.is_empty(), "%s: a control takes something away" % id)
			for c: String in t:
				check(caps.has(c), "%s: takes %s is a capability (vocab.takes)" % [id, c])
		else:
			check(not e.has("takes"), "%s: a mark takes nothing away" % id)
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


## Controls by what they take away: no two take the same set, and only one holds him in place (takes his steps and leaves him
## his turn, his drawing and no other mover: ice).
func test_controls_take_different_things() -> void:
	var runes := _runes()
	var sets := {}
	var holds: Array = []
	var line := ""
	for id: String in runes:
		var c := _control(id)
		if c.is_empty():
			continue
		var t: Array = (c["takes"] as Array).duplicate()
		t.sort()
		var key := ",".join(t)
		check(not sets.has(key), "%s: its control takes {%s}, as %s's does" % [id, key, sets.get(key, "")])
		sets[key] = id
		if t.has("step") and not t.has("stand") and not t.has("turn") and not t.has("draw"):
			holds.append(id)
		line += " %s{%s}" % [id, key]
	eq(holds, ["ice"], "one rune holds you in place and lets you act: ice")
	report("%d controls, %d distinct sets:%s" % [sets.size(), sets.size(), line])


func test_every_rune_is_its_own() -> void:
	var runes := _runes()
	var dirs: Dictionary = _data().get("dirs", {})
	var mech := {}
	var dir_of := {}
	var hooks := {}
	var fams := {}
	for id: String in runes:
		var r: Dictionary = runes[id]
		var m := String(r["mechanic"])
		var d := String(r["knock"]["dir"])
		check(dirs.has(d), "%s: knock.dir %s is in the dirs list" % [id, d])
		check(not mech.has(m), "%s: mechanic %s already used by %s" % [id, m, mech.get(m, "")])
		mech[m] = id
		check(not dir_of.has(d), "%s: dir %s already %s's (every rune pushes its own way)" % [id, d, dir_of.get(d, "")])
		dir_of[d] = id
		var fam := _family(r) if id != "chaos" else "rolled"
		check(fam != "" and not fams.has(fam), "%s: family %s of its own (already %s's)" % [id, fam, fams.get(fam, "")])
		fams[fam] = id
		var h := String(r.get("hook", ""))
		check(h != "" and not hooks.has(h), "%s: a hook of its own" % id)
		hooks[h] = id
	report("%d runes, %d mechanics, %d dirs, %d families" % [runes.size(), mech.size(), dir_of.size(), fams.size()])


## Behaviour, not labels: two runes whose pushes are alike (the same vec, sign of lift and when) land in different body zones,
## differ in k by rune.k_min_ratio, and at some size land rune.travel_gap_m apart in travel or rise.
func test_pushes_differ_in_behaviour() -> void:
	var runes := _runes()
	var ratio := Tuning.f("rune.k_min_ratio")
	var gap := Tuning.f("rune.travel_gap_m")
	var by := {}
	for id: String in runes:
		if id == "chaos":
			continue
		var c := _push_class(id)
		if not by.has(c):
			by[c] = []
		(by[c] as Array).append(id)
	var shared := 0
	for c: String in by:
		var ids: Array = by[c]
		if ids.size() < 2:
			continue
		shared += 1
		var line := "%s:" % c
		for a in ids.size():
			for b in range(a + 1, ids.size()):
				var A := String(ids[a])
				var B := String(ids[b])
				var za := _zone(String(_dir(A)["at"]))
				var zb := _zone(String(_dir(B)["at"]))
				check(za != zb, "%s and %s push alike (%s) in the same body zone %s" % [A, B, c, za])
				var ka := float(runes[A]["knock"]["k"]) * _base(A)
				var kb := float(runes[B]["knock"]["k"]) * _base(B)
				at_least(maxf(ka, kb) / minf(ka, kb), ratio - 1e-6, "%s (%.2f) and %s (%.2f) push alike and as hard" % [A, ka, B, kb])
				var best := 0.0
				for s in 3:
					var ea := _effect(A, s)
					var eb := _effect(B, s)
					best = maxf(best, maxf(absf(float(ea[0]) - float(eb[0])), absf(float(ea[1]) - float(eb[1]))))
				at_least(best, gap, "%s and %s land apart (travel or rise) at some size" % [A, B])
				line += " %s/%s %s-%s x%.2f %.2f m;" % [A, B, za, zb, maxf(ka, kb) / minf(ka, kb), best]
		report(line)
	report("%d push classes, %d shared by more than one rune" % [by.size(), shared])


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
		check(_zone(String(e.get("at", ""))) != "", "%s: at %s is in a body zone" % [name_, e.get("at", "")])
		check(["burst", "release", "status", "exit"].has(String(e.get("when", ""))), "%s: when %s" % [name_, e.get("when", "")])
		check(e.get("lift") is float and absf(float(e["lift"])) <= 1.0, "%s: lift in -1..1" % name_)
		check(String(e.get("rule", "")) != "", "%s: a rule in words" % name_)
		if NEEDS_FALLBACK.has(String(e["vec"])):
			check(String(e.get("fallback", "")) != "", "%s: a fallback where %s is undefined" % [name_, e["vec"]])
		# A vertical vec is all up or all down; a floor vec always keeps a floor share (lift is the sine of its elevation).
		if String(e["vec"]) == "up":
			eq(float(e["lift"]), 1.0, "%s: up is lift 1" % name_)
		elif String(e["vec"]) == "down":
			eq(float(e["lift"]), -1.0, "%s: down is lift -1" % name_)
		else:
			check(absf(float(e["lift"])) < 1.0, "%s: a floor push keeps a floor share" % name_)


## The strength is the rune's: the tiers use every profile the model allows, none holds half the runes, and every rune says why.
func test_push_strength_is_the_runes_own() -> void:
	var runes := _runes()
	var profiles := {}
	var n := 0
	var line := ""
	for id: String in runes:
		if id == "chaos":
			continue
		n += 1
		var kn: Dictionary = runes[id]["knock"]
		check(float(kn["k"]) > 0.0, "%s: k > 0" % id)
		check(String(kn.get("why", "")) != "", "%s: why the push is what it is" % id)
		check(float(kn.get("push_s", -1.0)) >= 0.0, "%s: push_s >= 0" % id)
		var p := "%s/%s/%s" % [kn["tier_small"], kn["tier_medium"], kn["tier_great"]]
		profiles[p] = int(profiles.get(p, 0)) + 1
		line += " %s %.2f" % [id, float(kn["k"]) * _base(id)]
	at_least(float(profiles.size()), 4.0, "the runes use the four tier profiles a single push factor allows")
	for p: String in profiles:
		check(int(profiles[p]) * 2 < n, "profile %s holds %d of %d runes (under half)" % [p, profiles[p], n])
	report("k x school power:" + line)
	report("profiles: %s" % str(profiles))


func test_great_knocks_down() -> void:
	# Great hits knock you off your feet (CLAUDE.md knockback rule): every rune, the holds and the blades included.
	var runes := _runes()
	for id: String in runes:
		if id == "chaos":
			continue
		at_least(float(_tier_index(String(runes[id]["knock"]["tier_great"]))), float(KnockbackModel.DOWN), "%s: a great rune knocks down" % id)


func test_air_and_telekinesis_never_alike() -> void:
	var runes := _runes()
	var st: Dictionary = _data().get("statuses", {})
	var air: Dictionary = runes["air"]
	var tk: Dictionary = runes["telekinesis"]
	var da := _dir("air")
	var dt := _dir("telekinesis")
	check(String(air["mechanic"]) != String(tk["mechanic"]), "air and telekinesis: different mechanics")
	# Air: a gust: one impulse at the burst, under the whole body, up and out, and no grip at all.
	eq([da["vec"], da["at"], da["when"]], ["from_centre", "whole", "burst"], "air: up and out on every part at the burst")
	eq(float(air["knock"]["push_s"]), 0.0, "air: one impulse")
	for s: Dictionary in air["statuses"]:
		check(String(st[String(s["id"])]["class"]) != "control", "air never holds")
	# Telekinesis: a hand: grips one part and holds him (a control), then throws as one piece at release, lower than air.
	eq([dt["at"], dt["when"]], ["gripped_ankle", "release"], "telekinesis: gripped by one ankle, thrown at release")
	check(float(dt["lift"]) < float(da["lift"]), "telekinesis throws, air launches")
	eq(_family(tk), "hang", "telekinesis hangs him (a control)")
	at_least(float(air["knock"]["k"]) / float(tk["knock"]["k"]), Tuning.f("rune.k_min_ratio"), "air and telekinesis push with strengths apart")


## Air launches: higher than anything else a rune does to him, and a charge still raises a medium one.
func test_air_launches_highest() -> void:
	var runes := _runes()
	var great := float(_effect("air", 2)[1])
	var others := 0.0
	for id: String in runes:
		if id != "air" and id != "chaos":
			others = maxf(others, float(_effect(id, 2, Tuning.f("casting.charge_power_max"))[1]))
	at_least(great, others + Tuning.f("rune.travel_gap_m"), "a plain great air rune rises above any other rune's push, charged")
	at_least(great, float(runes["water"]["params"]["lift_m"]) + Tuning.f("rune.travel_gap_m"), "above the geyser's lift")
	at_least(great, float(runes["telekinesis"]["params"]["hang_m"]) + Tuning.f("rune.travel_gap_m"), "above the telekinetic hang")
	at_least(great, float(runes["levitation"]["params"]["float_mps"]) * _status_s("levitation", "floating"), "at least the float's height")
	var drops: Array = runes["space"]["params"]["drop_m"]
	at_least(great, float(drops[drops.size() - 1]) + Tuning.f("rune.travel_gap_m"), "above space's drop")
	check(Tuning.f("rune.air_vy_max") > Tuning.f("knockback.vy_max"), "air's own lift cap is the documented exception")
	var med := float(_effect("air", 1)[1])
	var med_charged := float(_effect("air", 1, Tuning.f("casting.charge_power_max"))[1])
	at_least(med_charged - med, Tuning.f("rune.travel_gap_m"), "a charged medium air rune launches visibly higher")
	report("air rise small / medium / great: %.2f / %.2f / %.2f m (charged great %.2f); best other rune charged %.2f m" % [
		float(_effect("air", 0)[1]), med, great, float(_effect("air", 2, Tuning.f("casting.charge_power_max"))[1]), others])


func test_no_rune_severs() -> void:
	var runes := _runes()
	for id: String in runes:
		eq(runes[id].get("can_sever", true), false, "%s: traps never sever" % id)


func test_the_named_runes_keep_their_nature() -> void:
	var runes := _runes()
	eq(_family(runes["ice"]), "hold", "ice roots the feet")
	eq(String(_dir("ice")["when"]), "release", "ice pushes when the root lets go")
	eq(String(runes["earth"]["knock"]["dir"]), "up_away", "earth spikes knock up and away")
	eq(String(runes["water"]["knock"]["dir"]), "lift_drop", "the water geyser lifts and drops")
	eq(_family(runes["water"]), "wet", "the geyser leaves him wet")
	eq(_family(runes["fire"]), "burn", "the fire pillar sets him alight")
	eq(String(runes["fire"]["knock"]["tier_small"]), "rock", "the fire pillar's shove is small")
	eq(_family(runes["blades"]), "wound", "the blades ring leaves a limp")
	# Life trips, alchemy skids: opposite pushes at the feet, so he falls opposite ways (face down, on his back).
	eq([_dir("life")["vec"], _zone(String(_dir("life")["at"]))], ["against_step", "feet"], "trip: the feet stopped, he pitches forward")
	eq([_dir("alchemy")["vec"], _zone(String(_dir("alchemy")["at"]))], ["own_step", "feet"], "skid: the feet shoot ahead, he falls back")
	check(_family(runes["life"]) != _family(runes["alchemy"]), "thorns (stand still) and glass (cannot stop) are different marks")
	# Necromancy folds the knees down where he stands; blades shear the shins round: no straight-up fold.
	eq([_dir("necromancy")["vec"], _dir("necromancy")["at"]], ["down", "knees"], "necromancy: down at the knees")
	eq([_dir("blades")["vec"], _zone(String(_dir("blades")["at"]))], ["ring_tangent", "legs"], "blades: along the ring at the shins")
	at_least(float(runes["blades"]["params"]["twist_deg"]), 45.0, "blades turn him, not only sway him")
	# Air and space: space takes him out of the fight (a control), air launches him (a mark); no second airborne mark.
	eq(_family(runes["space"]), "void", "space: between the portals")
	check(_family(runes["air"]) != _family(runes["space"]), "air and space leave different things")
	# The pairs a player would lump together are apart (the critics' lists).
	check(String(runes["nature"]["knock"]["dir"]) != String(runes["animation"]["knock"]["dir"]), "nature drags, animation walks him")
	check(_family(runes["lightning"]) != _family(runes["sound"]), "lightning locks, sound silences")
	check(_family(runes["alchemy"]) != _family(runes["gravity"]), "alchemy is no second gravity")
	for id: String in runes:
		var r: Dictionary = runes[id]
		# Every hit takes voxels at the impact point and knocks back: no rune deals no damage.
		check(String(r["damage_kind"]) != "none" and String(r["voxels"]) != "", "%s: takes voxels at the feet and legs" % id)


## The holds that could feed a free bolt are bounded (DESIGN rules 9 and 14).
func test_holds_and_free_bolts() -> void:
	var runes := _runes()
	var cap := Tuning.f("rune.control_max_s")
	# Telekinesis: the grip reaches the hang height in its own time; the whole helpless window is the status, inside the cap.
	var tkp: Dictionary = runes["telekinesis"]["params"]
	var hung := _status_s("telekinesis", "hung")
	check(float(tkp["hang_rise_s"]) > 0.0 and float(tkp["hang_rise_s"]) < hung, "telekinesis: the hand lifts him to hang_m in hang_rise_s, inside the hang")
	at_most(float(tkp["hang_m"]) / float(tkp["hang_rise_s"]), Tuning.f("rune.air_vy_max") * 0.25, "telekinesis: a slow lift (grip then throw), never air's gust")
	at_least(hung, Tuning.f("knockback.tk_grip_s"), "telekinesis: the hang counts the grip")
	at_most(hung, cap, "telekinesis: grip and hang inside rune.control_max_s")
	# Lightning: the lock is shorter than the fastest bolt's flight across duel range, so a bolt fired at the trigger meets a Ward.
	var fastest := 0.0
	for v in Tuning.arr("spell.bolt_speed_mps"):
		fastest = maxf(fastest, float(v))
	at_most(_status_s("lightning", "paralysed"), Tuning.f("duel.spawn_distance_m") / fastest, "lightning: paralysis ends before a bolt crosses duel range")
	# Metal: the wand comes back inside the disarm; the disarm never outlasts the cap.
	var dis := _status_s("metal", "disarmed")
	at_most(dis, cap, "metal: the disarm inside the cap")
	check(float(runes["metal"]["params"]["wand_return_s"]) > 0.0 and float(runes["metal"]["params"]["wand_return_s"]) < dis, "metal: the wand flies back inside the disarm")
	report("hung %.2f s (lift %.2f m), paralysed %.2f s (< %.2f s bolt), disarmed %.2f s" % [hung, float(runes["telekinesis"]["params"]["hang_m"]),
		_status_s("lightning", "paralysed"), Tuning.f("duel.spawn_distance_m") / fastest, dis])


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
			var e := _effect(id, i)
			line += " %s (%.2f m, up %.2f)" % [kn[SIZES[i]], float(e[0]), float(e[1])]
		report(line)
	# Charge raises the push like any spell: a great fire rune fully charged pushes a tier harder.
	var full := Tuning.f("casting.charge_power_max")
	check(_model_tier(float(runes["fire"]["knock"]["k"]), 2, full) > _tier_index(runes["fire"]["knock"]["tier_great"]), "a charged fire rune pushes a tier harder")


## Chaos plays the rolled school's rune at chaos.power: push and damage only, never a duration.
func test_chaos() -> void:
	var runes := _runes()
	eq(runes["chaos"].get("chaos_scales", []), ["push", "damage"], "chaos scales push and damage only")
	var pw := Tuning.f("chaos.power")
	for id: String in runes:
		if id == "chaos":
			continue
		var kn: Dictionary = runes[id]["knock"]
		var k := float(kn["k"])
		var line := "chaos as %-12s:" % id
		for i in 3:
			var t := _model_tier(k, i, _base(id) * pw)
			at_least(float(t), float(_tier_index(kn[SIZES[i]])), "chaos %s %s: never softer than the school's own" % [id, SIZES[i]])
			line += " " + String(KnockbackModel.TIER_NAMES[t])
		# Durations are the rolled rune's: its control still inside the cap.
		var c := _control(id)
		if not c.is_empty():
			at_most(float(c["s"]), Tuning.f("rune.control_max_s"), "chaos as %s: the control keeps its time" % id)
		report(line)


func test_payload_examples() -> void:
	var ex: Array = _data().get("payload_examples", [])
	eq(ex.size(), 6, "DESIGN's six MVP payload runes")
	var doc := _doc_rows(2)
	for e: Dictionary in ex:
		var s := String(e["subject"])
		var p := String(e["payload"])
		var lost := e.has("push_lost")
		var k := _payload_k(s, p, lost)
		near(float(e["k"]), k, 0.001, "%s > %s: k by the payload rule" % [s, p])
		for i in 3:
			for pw: float in [1.0, Tuning.f("casting.standing_power")]:
				eq(_model_tier(k, i, pw), _tier_index(String(e[SIZES[i]])), "%s > %s %s at power %.2f" % [s, p, SIZES[i], pw])
		# A pushing payload pushes harder than the subject alone, never softer; a payload whose mass is gone adds nothing.
		check(k >= float(_runes()[s]["knock"]["k"]), "%s > %s: the payload never softens the push" % [s, p])
		if lost:
			near(k, float(_runes()[s]["knock"]["k"]), 0.0001, "%s > %s: its mass gone, no push added" % [s, p])
		var row: Dictionary = doc.get(s + ">" + p, {})
		if check(not row.is_empty(), "%s > %s: in DESIGN's payload table" % [s, p]):
			near(float(row["k"]), k, 0.006, "%s > %s: DESIGN's k" % [s, p])
			eq(row["tiers"], [e["tier_small"], e["tier_medium"], e["tier_great"]], "%s > %s: DESIGN's tiers" % [s, p])
		report("%s > %s (%s): k %.3f %s / %s / %s%s" % [s, p, e["name"], k, e["tier_small"], e["tier_medium"], e["tier_great"], " (mass lost)" if lost else ""])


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


## No rune throws anyone off the map (DESIGN rule 13). The furthest any rune can carry a body (great, fully charged, standing,
## perfect, chaos, in the air, the strongest payload: knockback.travel_measured at the dv it reaches, plus the widest trigger
## radius) is past rune.ledge_clear_m, so the ledge lip (rune.ledge_lip_m) must stop it; the clearance only keeps every circle
## off the edge.
func test_caps_and_ledges() -> void:
	var runes := _runes()
	at_least(float(Tuning.i("rune.max_waiting")), 1.0, "rune.max_waiting")
	at_most(float(Tuning.i("rune.max_waiting")), 3.0, "a few runes wait, never a minefield")
	at_most(Tuning.f("rune.control_max_s"), Tuning.f("defense.cc_immunity_s"), "a rune's control ends inside the immunity")
	check(Tuning.f("rune.ledge_drop_m") > 0.0, "a ledge is a drop deeper than rune.ledge_drop_m")
	var sizes: Array = Tuning.arr("spell.size_radius")
	var rs_max := 0.0
	for id: String in runes:
		rs_max = maxf(rs_max, float(runes[id]["radius_scale"]))
	var r_max := Tuning.f("spell.radius_m.rune") * float(sizes[sizes.size() - 1]) * rs_max
	at_least(Tuning.f("rune.ledge_clear_m"), r_max, "the clearance keeps the widest circle off the edge")
	var pmax := Tuning.f("casting.charge_power_max") * Tuning.f("casting.standing_power") * Tuning.f("knockback.perfect_push") * Tuning.f("chaos.power")
	var payk := 1.0 + Tuning.f("knockback.school_push_k") * Tuning.f("combo.payload_share")   # (the strongest payload: |push| 1, air)
	var furthest := 0.0
	var who := ""
	for id: String in runes:
		if id == "chaos":
			continue
		var k := float(runes[id]["knock"]["k"]) * _base(id) * payk
		var dv := absf(_model_dv(k, 2, pmax, true))
		var d := _travel(dv) + Tuning.f("spell.radius_m.rune") * float(sizes[sizes.size() - 1]) * float(runes[id]["radius_scale"])
		if d > furthest:
			furthest = d
			who = id
	var moves := [float(runes["nature"]["params"]["drag_m"]), float(runes["space"]["params"]["exit_m"])]
	for m: float in moves:
		furthest = maxf(furthest, m)
	if furthest > Tuning.f("rune.ledge_clear_m"):
		check(Tuning.f("rune.ledge_lip_m") > 0.0, "a rune throws %.1f m (%s), past the %.1f m clearance: the ledge lip must stop it" % [furthest, who, Tuning.f("rune.ledge_clear_m")])
		at_most(Tuning.f("rune.ledge_lip_m"), Tuning.f("rune.ledge_clear_m"), "the lip stands at the edge, inside the clearance")
	report("furthest rune throw %.2f m (%s, great, charged, chaos, airborne, air payload, dv %.1f m/s cap); clearance %.1f m keeps circles up to %.2f m off the edge; the lip (%.1f m) stops every throw" % [
		furthest, who, Tuning.arr("knockback.dv_soft")[2], Tuning.f("rune.ledge_clear_m"), r_max, Tuning.f("rune.ledge_lip_m")])
	var lb: Dictionary = runes["size"]["params"]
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
			"rune.max_waiting", "rune.control_max_s", "rune.ledge_drop_m", "rune.ledge_clear_m", "rune.ledge_lip_m", "rune.k_min_ratio",
			"rune.travel_gap_m", "rune.air_vy_max", "knockback.travel_measured", "combo.payload_share", "chaos.power"]:
		check(Tuning.keys().has(k), "tuning %s" % k)
	check(not Tuning.keys().has("rune.k_min_gap"), "rune.k_min_gap (a 2% gap nobody feels) is gone")


## Every param of the 7 built runes (RuneTrap.MVP) is read by the code that plays them (scripts/spells/rune_trap.gd, which also
## hands the effect its look: fire's pillar height): a number in data/runes.json no code reads would be a design presented as
## built. The 21 academy runes' own mechanics are not built yet, so their params are design only.
func test_built_runes_read_their_params() -> void:
	var src := ""
	for path in ["res://scripts/spells/rune_trap.gd"]:
		var f := FileAccess.open(path, FileAccess.READ)
		check(f != null, "%s readable" % path)
		if f != null:
			src += f.get_as_text()
	var runes := _runes()
	for id: String in ["fire", "water", "earth", "air", "ice", "telekinesis", "blades"]:
		for k: String in (runes[id].get("params", {}) as Dictionary):
			check(src.contains("\"%s\"" % k) or src.contains(".%s" % k), "%s.params.%s is read by RuneTrap" % [id, k])
