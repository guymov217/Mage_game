extends "res://tests/size_wind_kit.gd"
const AQ := "wand_scale"


func _rig(rod: Weapon) -> Array:
	var state := [rod.mass, rod.reach, rod.grip_main]
	for child in rod.get_children():
		if child is CollisionShape3D and child.shape is BoxShape3D and child.has_meta("box"):
			state.append([child.position, child.shape.size])
	return state


func test_staff_twig_trace_and_exact_restore() -> void:
	for tiny: bool in [false, true]:
		var m := await lab_match(BOOK[AQ])
		await lane(m, 6.2, 5.0)
		var w := m.wizard(1)
		var rod := w.held_wand()
		var before := _rig(rod)
		var aim := w.f.torso.global_position
		var c := await small_cast(m, AQ, aim) if tiny else await cast_pair(m, BOOK[AQ], "bolt", aim)
		if windy_paid(c, AQ, "bolt"):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("twig" if tiny else "staff")), "payload polarity"):
				await Kit.steps(self, 27)
				var origin := rod.to_global(rod.grip_main)
				var ratio := origin.distance_to(w.tip()) / origin.distance_to(rod.tip_world())
				t.check(ratio < 0.95 if tiny else ratio > 1.1, "launch moves with the crystal")
				t.check(rod.mass < before[0] if tiny else rod.mass > before[0], "physical handling")
				t.check(before.size() > 3 and _rig(rod)[3] != before[3], "collision follows the grip")
				var stroke_path := pair_stroke(m, BOOK[AQ], "bolt")
				var samples := stroke_path.points.duplicate()
				var ink := WandTrace.start(w, m.wizard(0).f.torso.global_position, stroke_path)
				for p in samples:
					ink.add_point(p)
				var baseline := ink.basis
				await Kit.steps(self, 3)
				t.check(ink.basis.is_equal_approx(baseline.scaled(Vector3.ONE * ratio)), "visible ribbon follows length")
				t.eq(stroke_path.points, samples, "pen samples untouched")
				if tiny:
					pairs_of(m).touch("size", "blunt", w.tip())
					t.check(marks.has("restored"), "size contact at twig")
				else:
					await Kit.steps(self, 2 * HZ)
				t.eq(ink.basis, baseline, "ribbon restored")
				t.eq(_rig(rod), before, "exact physical snapshot")
				t.check(not rod.has_meta(&"aq_grip") and not w.f.has_meta(&"aq_wand_scale"), "no stale owner")
		await Kit.close(self, m)


func test_sustained_ray_one_payment_one_control() -> void:
	var m := await duel()
	await lane(m, 5.8)
	var w := m.wizard(1)
	var before := _rig(w.held_wand())
	var hits := []
	m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, _p: VoxelPart, _r: Dictionary):
		if f == w.f and h.get_meta(&"pair", "") == "psychic+size":
			hits.append(h))
	var c := await cast_pair(m, BOOK[AQ], "beam", w.f.torso.global_position)
	if windy_paid(c, AQ, "beam"):
		var marks: Dictionary = c.told
		for i in HZ:
			aim_at(m, w.f.torso.global_position)
			await get_tree().physics_frame
		m.court.caster.unpress(m.court.caster.wand_hand())
		t.check(marks.has("staff") and marks.has("second"), "steady sight deepens the first step")
		t.eq(hits.size(), 1, "one paid brow")
		t.check(not RuneTrap.claim_control(w.f, 0.1), "no second control")
		await Kit.steps(self, HZ)
		t.eq(_rig(w.held_wand()), before, "no refreshed deadline")
	await Kit.close(self, m)


func test_turned_viewer_and_light_in_flight() -> void:
	for light: bool in [false, true]:
		var m := await duel()
		await lane(m, 8.0, 5.0)
		var w := m.wizard(1)
		if not light:
			aim_at(m, w.f.torso.global_position + Vector3.RIGHT * 6.0, 1)
		var c := await cast_pair(m, BOOK[AQ], "bolt", w.f.torso.global_position)
		if windy_paid(c, AQ, "bolt"):
			var marks: Dictionary = c.told
			if light and t.check(not c.thrown.is_empty(), "travelling lens"):
				var p: SolidPieces.Piece = c.thrown[0]
				c.lit_segment(p.pos - UP, p.pos + UP, 0.05, null)
			await Kit.steps(self, HZ)
			t.check(marks.has("deflected" if light else "passed") and not marks.has("paid_off"), "no hostile contact " + str(marks.keys()))
			t.check(not w.f.has_meta(&"aq_wand_scale"), "wand free")
		await Kit.close(self, m)


func test_toad_reach_and_counter() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d, a, BOOK[AQ])
	if t.check(_story_receipt(c, AQ, "bolt"), "trial paid"):
		if t.check(await until(HZ * 2, func(): return a.has_meta(&"aq_jaw")), "confirmed reach"):
			await Kit.steps(self, 25)
			t.check(float(a.get_meta(&"aq_jaw", 1.0)) < 1.0 and a.last_spell_id == c.trial_id, "only this paid brow can load the jaw")
			pairs_in(d).touch("size", "blunt", a.part_target("head"))
			t.check(not a.has_meta(&"aq_jaw") and not a.has_meta(&"aq_wand_scale"), "size restores attack")
	await shut(d)


func test_tactical_reader() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live reader"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":me.pos + Vector3.LEFT * 8.0, "slot":0, "ward":false, "facing":PI / 2,
			"airborne":false, "down":false, "drawing":true, "vel":Vector3.ZERO}
		var choice := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me, foe):
				if row.pair == "psychic+size":
					return row.form
			return ""
		t.eq(choice.call(), "bolt", "wand raised")
		foe.drawing = false
		t.eq(choice.call(), "beam", "stationary viewer")
		foe.vel = Vector3.RIGHT * 4.2
		t.eq(choice.call(), "wall", "moving viewer")
		foe.pos = me.pos + Vector3.LEFT * 1.8
		t.eq(choice.call(), "nova", "near viewer")
		foe.ward = true
		t.eq(choice.call(), "", "ward")
		foe.ward = false
		foe.facing += PI
		t.eq(choice.call(), "", "turned")
	await Kit.close(self, m)


func test_trial_changes_side_between_impact_and_receipt() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var w := _watch_sweep(pairs_in(d), d.caster, a, AQ, "bolt")
	var switched := []
	d.impact_landed.connect(func(_hit: HitEvent, beast: Creature, _p: VoxelPart, result: Dictionary, trial: int):
		if beast == a and trial == w.trial and not result.is_empty():
			switched.append(trial)
			a.memory["summoner"] = d.wizard.f.slot)
	var c := await cast_at(d, a, BOOK[AQ])
	if _paid_sweep(w, d.caster, c, AQ):
		var marks: Dictionary = c.told
		t.check(await until(2 * HZ, func(): return not switched.is_empty()), "real director receipt")
		await Kit.steps(self, 45)
		t.check(not w.affected and not marks.has("paid_off") and not a.has_meta(&"aq_wand_scale"), "no stale hostile effect")
	await shut(d)


func test_existing_immunity_rejects_the_payload() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var w := m.wizard(1)
	var before := _rig(w.held_wand())
	var c := await cast_pair(m, BOOK[AQ], "bolt", w.f.torso.global_position)
	if windy_paid(c, AQ, "bolt"):
		var marks: Dictionary = c.told
		t.check(c.struck.is_empty() and RuneTrap.claim_control(w.f, 0.2), "independent control before the lens arrives")
		t.check(await until(HZ, func(): return marks.has("paid_off")), "actual brow hit")
		await Kit.steps(self, 25)
		t.check(not marks.has("staff") and not w.f.has_meta(&"aq_wand_scale"), "no grip through immunity")
		t.eq(_rig(w.held_wand()), before, "no load or collision change")
	await Kit.close(self, m)


func test_drop_releases_the_original_weapon() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var w := m.wizard(1)
	var rod := w.held_wand()
	var before := _rig(rod)
	var c := await cast_pair(m, BOOK[AQ], "bolt", w.f.torso.global_position)
	if windy_paid(c, AQ, "bolt"):
		if t.check(await until(HZ, func(): return rod.mass > before[0]), "carrying a staff"):
			t.check(w.f.release(w.wand_side()) == rod, "real weapon release")
			await Kit.steps(self, 3)
			t.check(not rod.has_meta(&"aq_grip") and not w.f.has_meta(&"aq_wand_scale"), "drop cancels the lease")
			t.eq(_rig(rod), before, "loose wand regains its own physics")
	await Kit.close(self, m)
