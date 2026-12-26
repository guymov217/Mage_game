extends "res://tests/pair_robe_kit.gd"
const BATCH := ["ceiling_press"]


func test_ceiling_press_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.ceiling_press), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis+levitation")
	await forms_on_a_man(BATCH)


func test_ceiling_press_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("ceiling_press")


func test_ceiling_press_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "telekinesis" and c.spec.payload == "levitation" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "telekinesis+levitation":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_ceiling_press_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.ceiling_press)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_a_blocked_telekinetic_burst_cannot_grab_through_the_pane() -> void:
	var m := await duel()
	await lane(m, 1.65)
	var victim := m.wizard(1).f
	var guard: CasterInput = m.inputs[1]
	guard.press(1 - guard.wand_hand())
	await Kit.steps(self, 22)
	var c := await cast_pair(m, BOOK.ceiling_press, "burst", victim.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "paid burst aimed at the guarded wizard"):
		var marks: Dictionary = c.told
		var held := Knockback.current.gripped(victim)
		for i in HZ:
			await Kit.steps(self, 1)
			held = held or Knockback.current.gripped(victim)
		t.check(marks.has("ward") and not marks.has("seized") and not marks.has("paid_off"), "Ward absorbs both halves")
		t.check(not held, "no ordinary throw can start behind Ward")
	guard.unpress(1 - guard.wand_hand())
	await Kit.close(self, m)


func test_an_unblocked_telekinetic_push_still_takes_hold() -> void:
	var m := await duel()
	await lane(m, 4.0)
	var victim := m.wizard(1).f
	var p := Knockback.push_only(victim, 30.0, Vector3.FORWARD, victim.torso.global_position, "telekinesis")
	t.check(p > 0.0 and Knockback.current.gripped(victim), "an open target can still be grabbed")
	await Kit.close(self, m)


func test_ceiling_press_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "telekinesis+levitation")
		t.check(offered.call(), "planted and unguarded")
		foe.airborne = true
		t.check(not offered.call(), "do not press a jumper")
		foe.airborne = false
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_ceiling_press_lifts_straight_then_releases_without_gravity_flags() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.ceiling_press, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var scale := f.torso.gravity_scale
		if t.check(await until(HZ, func(): return marks.has("lifting")), "a real hand takes hold"):
			var start := f.torso.global_position
			var high := start.y
			for i in HZ:
				await Kit.steps(self, 1)
				high = maxf(high, f.torso.global_position.y)
			var drift := (f.torso.global_position - start).slide(UP).length()
			t.check(high - start.y > 0.32 and high - start.y <= Tuning.f("telekinesis.reach") + 0.24, "rise bounded by reach")
			t.check(drift < 0.88, "no wind drift")
			t.check(not Knockback.current.gripped(f) and marks.has("seized"), "only the vertical hand held him")
			t.check(await until(2 * HZ, func(): return marks.has("released")), "the grip ends")
			t.check(f.torso.gravity_scale == scale and not f.torso.freeze, "no lingering physics override")
	await Kit.close(self, m)


func test_ceiling_press_a_real_roof_shortens_the_rise_and_arcane_lets_go() -> void:
	var m := await duel()
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var lift := preload("res://scripts/duel/pairs/press_lift.gd")
	var c := await cast_pair(m, BOOK.ceiling_press, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		# Keep the roof clear of the nearby column, with the defender
		# under the overhanging part of the real collision surface.
		var over := f.torso.global_position + UP * 1.68
		t.check(lift.platform(c, over) == null, "the nearby column prevents materialising through stone")
		var ceiling := lift.platform(c, over + Vector3.FORWARD * 0.74)
		if t.check(is_instance_valid(ceiling), "a solid shelf overhead"):
			var top := ceiling.global_position.y
			if t.check(await until(HZ, func(): return marks.has("lifting")), "he was grabbed"):
				await Kit.steps(self, HZ / 3)
				if is_instance_valid(c) and t.check(not c.grips.is_empty(), "still held"):
					t.check(c.grips[0].roof.is_finite() and c.grips[0].top < top, "the roof overrides open-sky reach")
					var art := []
					c.paint(art)
					t.check(art.size() > 100, "violet hand and floating facets")
					pairs_of(m).touch("arcane", "blunt", f.torso.global_position)
					t.check(marks.has("opened") and c.grips.is_empty(), "arcane opens the hand at once")
	await Kit.close(self, m)


func test_ceiling_press_raise_is_a_solid_ledge_and_gravity_removes_it() -> void:
	var m := await lab_match(BOOK.ceiling_press)
	await lane(m, 7.0)
	var at := foot_of(m.wizard(1).f) - Vector3.RIGHT * 3.0
	var c := await cast_pair(m, BOOK.ceiling_press, "raise", at)
	if _paid(c, "raise") and t.check(is_instance_valid(c.ledge), "walkable surface placed in free air"):
		var where: Vector3 = c.ledge.global_position
		await Kit.steps(self, 4)
		var query := PhysicsRayQueryParameters3D.create(where + UP, where - UP, VoxelPart.LAYER_WORLD)
		var hit := m.court.get_world_3d().direct_space_state.intersect_ray(query)
		t.check(hit.get("collider") == c.ledge, "the ledge is actual collision geometry")
		pairs_of(m).touch("gravity", "blunt", where)
		t.check(c.ledge == null and c.told.has("weight"), "gravity removes the ledge")
	await Kit.close(self, m)


func test_ceiling_press_burst_reserves_three_columns_then_opens_together() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var c := await cast_pair(m, BOOK.ceiling_press, "burst", m.wizard(1).f.torso.global_position)
	if _paid(c, "burst"):
		var marks: Dictionary = c.told
		t.check(c.weights.size() + c.loose.size() == 3, "three columns, with real loose objects preferred")
		t.check(await until(2 * HZ, func(): return marks.has("released_objects")), "columns drop together")
	await Kit.close(self, m)


func test_ceiling_press_imbue_lifts_its_owner_and_gravity_cancels_the_vantage() -> void:
	var m := await lab_match(BOOK.ceiling_press)
	await lane(m, 5.6)
	var me := m.wizard(0).f
	var y := me.torso.global_position.y
	var c := await cast_pair(m, BOOK.ceiling_press, "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if _paid(c, "imbue"):
		await Kit.steps(self, HZ / 4)
		t.check(me.torso.global_position.y > y + 0.12 and c.struck.is_empty(), "the caster rises without striking himself")
		pairs_of(m).touch("gravity", "blunt", me.torso.global_position)
		t.check(c.grips.is_empty() and c.coat <= 0.0 and c.told.has("weight"), "the vantage ends on contact with gravity")
	await Kit.close(self, m)
