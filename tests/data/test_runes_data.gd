extends OrdanTest
## data/runes.json: one rune per school, every rune its own (docs/DESIGN.md "הרונות: כל רונה אחרת (החלטה של גיא)").
## Every school has a rune; no two share mechanic and knockback; air and telekinesis differ in both; no rune severs; the
## knockback tiers grow with size and are what KnockbackModel gives for the rune's push (docs/tech/knockback.md 2.10).

const M := 59.3   # (a wizard, kg: docs/tech/knockback.md, as tests/data/test_knockback_math.gd)
const SIZES := ["tier_small", "tier_medium", "tier_great"]


func _json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _runes() -> Dictionary:
	var d: Variant = _json("res://data/runes.json")
	if not (d is Dictionary):
		return {}
	return (d as Dictionary).get("runes", {})


func _tier_index(name_: String) -> int:
	return KnockbackModel.TIER_NAMES.find(name_)


## The tier KnockbackModel gives a rune of `school` at `size` (0..2) and `power`: gain_hit x rune.burst_J[size] x power x
## school_k x knock.push_scale, soft-capped, over a 59.3 kg wizard standing, no Ward.
func _model_tier(school: String, r: Dictionary, size: int, power: float) -> int:
	var J: float = float(Tuning.arr("rune.burst_J")[size]) * power
	var k := KnockbackModel.school_k(school) * float((r["knock"] as Dictionary)["push_scale"])
	return KnockbackModel.tier_of(KnockbackModel.soft_dv(KnockbackModel.hit_P(J, k) / M))


func test_every_school_has_one_rune() -> void:
	var runes := _runes()
	eq(runes.size(), 28, "one rune per school (28)")
	var want: Array = []
	for s: Dictionary in (_json("res://data/schools.json") as Dictionary)["schools"]:
		want.append(String(s["id"]))
	# The blades school is in DESIGN (אסכולת הלהבים) and in schools.json on design/combinations; once merged it is in the list.
	if not want.has("blades"):
		want.append("blades")
	want.sort()
	var have: Array = runes.keys()
	have.sort()
	eq(have, want, "the runes are exactly the schools")


func test_every_rune_is_its_own() -> void:
	var runes := _runes()
	var dirs: Dictionary = (_json("res://data/runes.json") as Dictionary).get("dirs", {})
	var mech := {}
	var pair := {}
	var sig := {}
	var hooks := {}
	for id: String in runes:
		var r: Dictionary = runes[id]
		var kn: Dictionary = r["knock"]
		var m := String(r["mechanic"])
		var d := String(kn["dir"])
		check(dirs.has(d), "%s: knock.dir %s is in the dirs list" % [id, d])
		check(not mech.has(m), "%s: mechanic %s already used by %s" % [id, m, mech.get(m, "")])
		mech[m] = id
		var p := m + "|" + d
		check(not pair.has(p), "%s: (mechanic, dir) %s shared with %s" % [id, p, pair.get(p, "")])
		pair[p] = id
		# Knockback depends on the rune's type: no two runes push the same way at the same tiers.
		var s := "%s|%s|%s|%s" % [d, kn["tier_small"], kn["tier_medium"], kn["tier_great"]]
		check(not sig.has(s), "%s: knockback %s identical to %s" % [id, s, sig.get(s, "")])
		sig[s] = id
		var h := String(r.get("hook", ""))
		check(h != "" and not hooks.has(h), "%s: a hook of its own" % id)
		hooks[h] = id
	report("%d runes, %d mechanics, %d knock signatures, %d dirs used" % [runes.size(), mech.size(), sig.size(), _dirs_used(runes)])


func _dirs_used(runes: Dictionary) -> int:
	var u := {}
	for id: String in runes:
		u[String((runes[id]["knock"] as Dictionary)["dir"])] = true
	return u.size()


func test_air_and_telekinesis_never_alike() -> void:
	var runes := _runes()
	var air: Dictionary = runes.get("air", {})
	var tk: Dictionary = runes.get("telekinesis", {})
	check(String(air.get("mechanic", "")) != String(tk.get("mechanic", "")), "air and telekinesis: different mechanics")
	check(String(air["knock"]["dir"]) != String(tk["knock"]["dir"]), "air and telekinesis: different knockback directions")
	eq(String(air["knock"]["dir"]), "up", "air launches straight up (a gust, no hold)")
	eq(String(tk["knock"]["dir"]), "hang_throw", "telekinesis grips, hangs, then throws")
	check(not String(air["mechanic"]).contains("hang") and not String(air["mechanic"]).contains("grip"), "air never holds")
	check(not String(tk["mechanic"]).contains("gust") and not String(tk["mechanic"]).contains("launch"), "telekinesis is never a gust")


func test_no_rune_severs() -> void:
	var runes := _runes()
	for id: String in runes:
		eq(runes[id].get("can_sever", true), false, "%s: traps never sever" % id)


func test_the_named_runes_keep_their_nature() -> void:
	var runes := _runes()
	eq(String(runes["ice"]["knock"]["dir"]), "hold", "ice roots the feet: no throw")
	eq(String(runes["ice"]["knock"]["tier_great"]), "rock", "ice: a push only rocks the rooted foe")
	eq(String(runes["earth"]["knock"]["dir"]), "up_away", "earth spikes knock up and away")
	eq(String(runes["water"]["knock"]["dir"]), "lift_drop", "the water geyser lifts and drops")
	eq(String(runes["water"]["status"]), "soaked", "the geyser leaves him wet")
	eq(String(runes["fire"]["knock"]["dir"]), "up", "the fire pillar shoves up")
	eq(String(runes["fire"]["knock"]["tier_small"]), "rock", "the fire pillar's shove is small")
	eq(String(runes["blades"]["knock"]["dir"]), "none", "the blades ring does not push")
	eq(String(runes["blades"]["status"]), "limp", "the blades ring leaves a limp")
	for id: String in runes:
		var r: Dictionary = runes[id]
		# Every hit takes voxels at the impact point and knocks back: no rune deals no damage.
		check(String(r["damage_kind"]) != "none" and String(r["voxels"]) != "", "%s: takes voxels at the feet and legs" % id)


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
		var r: Dictionary = runes[id]
		var kn: Dictionary = r["knock"]
		if String(kn["dir"]) == "rolled":
			continue
		var base := Tuning.f("blood.power") if bool(Grammar.school(id).get("casts_with_blood", false)) else 1.0
		var line := "%-12s %-10s x%.2f:" % [id, kn["dir"], KnockbackModel.school_k(id) * float(kn["push_scale"])]
		for i in 3:
			var want := _tier_index(kn[SIZES[i]])
			# A plain cast and a standing one (casting.standing_power) land in the same tier: the table holds for both.
			for p: float in [1.0, Tuning.f("casting.standing_power")]:
				eq(_model_tier(id, r, i, base * p), want, "%s %s at power %.2f" % [id, SIZES[i], base * p])
			line += " " + String(kn[SIZES[i]])
		report(line)
	# Charge raises the push like any spell: a great air rune fully charged still flies, a great fire one now knocks down.
	var full := Tuning.f("casting.charge_power_max")
	check(_model_tier("fire", runes["fire"], 2, full) > _tier_index(runes["fire"]["knock"]["tier_great"]), "a charged fire rune pushes a tier harder")
	eq(_model_tier("air", runes["air"], 2, full), KnockbackModel.FLY, "a charged great air rune throws")


func test_numbers_are_documented() -> void:
	var runes := _runes()
	for id: String in runes:
		var r: Dictionary = runes[id]
		check(String(r.get("doc", "")) != "", "%s: doc section" % id)
		eq(r.get("impl", false), true, "%s: impl (a design number)" % id)
		check(float(r["status_s"]) >= 0.0, "%s: status_s >= 0" % id)
		check(float(r["radius_scale"]) > 0.0, "%s: radius_scale > 0" % id)
		check(float((r["knock"] as Dictionary)["push_scale"]) > 0.0, "%s: push_scale > 0" % id)
		for k: String in (r.get("params", {}) as Dictionary):
			var v: Variant = r["params"][k]
			check(v is float or v is int or v is Array, "%s.params.%s is a number" % [id, k])
	for k: String in ["rune.burst_J", "rune.warning_s", "rune.ward_pitch_deg", "rune.ward_status_k", "rune.payload_blast_push", "chaos.power"]:
		check(Tuning.keys().has(k), "tuning %s" % k)
