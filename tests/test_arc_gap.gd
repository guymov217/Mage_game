extends "res://tests/pair_robe_kit.gd"
const BATCH := ["arc_gap"]


func test_arc_gap_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.arc_gap), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+lightning")
	await forms_on_a_man(BATCH)


func test_arc_gap_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("arc_gap")


func test_arc_gap_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "lightning" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "blades+lightning":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_arc_gap_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.arc_gap)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_arc_gap_bot_waits_for_conduction() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "blades+lightning")
		t.check(not offered.call(), "dry ground")
		pairs_of(m).water_floor.lay(foot_of(m.wizard(0).f), 0.8, 3.0)
		t.check(offered.call(), "conductive puddle")
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_dry_forearm_intercepts_before_the_wet_chest() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso, 0.98), CONNECT_ONE_SHOT)
	var c := await cast_pair(m, BOOK.arc_gap, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		if t.check(hits.size() == 1, "one physical interception"):
			t.check(hits[0].part.part_name in ["forearmR", "forearmL"], "the real forearm in this lane stops the edge")
		t.check(marks.has("cut") and not marks.has("jump"), "no remote damage through the dry arm")
	await Kit.close(self, m)


func test_arc_gap_blade_spends_its_charge_once_on_a_wet_chest() -> void:
	var m := await duel()
	await lane(m, 5.6)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	m.casters[0].cast.connect(func(_ev: CastEvent): Matter.current.wet_part(f.torso, 0.98), CONNECT_ONE_SHOT)
	# The lower centre line meets the dry forearm first. Aim through the
	# exposed upper chest instead, compensating for the falling blade.
	var aim := f.torso.global_position + UP * 0.32 + Vector3.BACK * 0.23
	var c := await cast_pair(m, BOOK.arc_gap, "bolt", aim)
	if _paid(c):
		var marks: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("jump")), "charged blade leaves the sweep"):
			t.check(c.sparks.size() == 1 and marks.has("limp"), "one snap and one short jolt")
			var art := []
			c.paint(art)
			t.check(art.size() > 15, "lightning crosses to the wound")
			await Kit.steps(self, 14)
			if t.check(hits.size() == 1, "the blade cannot land a second physical hit"):
				t.check(hits[0].part == f.torso, "the arc bridges to wet skin on the chest")
				t.check(hits[0].charge > 0.0 and hits[0].safe and not hits[0].sever and hits[0].j <= cap, "shallow, charged and within budget")
	await Kit.close(self, m)


func test_arc_gap_dry_target_needs_contact() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.arc_gap, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("cut") and not marks.has("jump") and not marks.has("limp"), "the dry body only feels an actual cut")
	await Kit.close(self, m)


func test_arc_gap_the_same_near_miss_requires_a_live_conductor() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var p := f.torso
	var c := await cast_pair(m, BOOK.arc_gap, "bolt", p.global_position)
	if _paid(c):
		var sites := preload("res://scripts/duel/pairs/arc_gap_sites.gd")
		var r := Tuning.f("combo.arc_gap.reach_m")
		var offset := Vector3.RIGHT * (p.half_ext.x + r * 0.74)
		var a := p.to_global(offset + Vector3.BACK)
		var b := p.to_global(offset + Vector3.FORWARD)
		t.check(sites.nearest(c, f, a, b, r, p).is_empty(), "no homing on dry clothing")
		Matter.current.wet_part(p, 0.98)
		var near_miss := sites.nearest(c, f, a, b, r, p)
		t.check(near_miss.get("kind") == "wet", "the same line reaches a wet cell")
		t.check(sites.nearest(c, f, a, b, 0.5 * r, p).is_empty(), "the gap has a hard limit")
	await Kit.close(self, m)


func test_arc_gap_earth_deflects_the_unspent_edge() -> void:
	var m := await duel()
	await lane(m, 7.0)
	var c := await cast_pair(m, BOOK.arc_gap, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(c.thrown.size() == 1, "one crescent in flight"):
		var p: SolidPieces.Piece = c.thrown.front()
		var v := p.vel
		pairs_of(m).touch("earth", "blunt", p.pos)
		t.check(p.has_meta(&"blunted") and p.vel.angle_to(v) > 0.1 and p.vel.length() < v.length(), "earth blunts and turns the edge")
		t.check(c.cross_piece(p, p.vel * 0.01).is_empty(), "the grounded blade cannot jump")
	await Kit.close(self, m)
