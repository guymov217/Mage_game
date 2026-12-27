extends "res://tests/pair_robe_kit.gd"
const BATCH := ["hat_wick"]


func test_hat_wick_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.hat_wick), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "psychic+fire")
	await forms_on_a_man(BATCH)


func test_hat_wick_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("hat_wick")


func test_hat_wick_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "psychic" and c.spec.payload == "fire" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "psychic+fire":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "depth": h.get_meta(&"depth_k",0.0), "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_hat_wick_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.hat_wick)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_hat_wick_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var d: Vector3 = me.pos - foe.pos
		foe.facing = atan2(d.x, d.z)
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "psychic+fire")
		t.check(offered.call(), "a visible viewer in a clear lane")
		foe.facing += PI
		t.check(not offered.call(), "the rival turned away")
		foe.facing -= PI
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_hat_wick_consumes_actual_felt_before_the_brow_catches() -> void:
	var m := await duel()
	await lane(m, 6.2)
	var f := m.wizard(1).f
	var surface := ClothLayer.hat_surface(f)
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.hat_wick, "bolt", f.torso.global_position)
	if _paid(c) and t.check(surface != null, "a living hat surface"):
		var marks: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ, func(): return marks.has("wick")), "the wick lit"):
			var w: Dictionary = c.wicks.front()
			var start := float(w.height)
			var gone := surface.gone_count()
			t.check(not marks.has("scalp") and not Fire.is_burning(f), "the first spark is on the cone")
			await Kit.steps(self, HZ / 3)
			t.check(w.height < start - 0.045 and surface.gone_count() > gone, "a falling flame opens real rows of felt")
			var art := []
			if is_instance_valid(c):
				c.paint(art)
				t.check(art.size() > 25 and not c.glows().is_empty(), "a flame, ash and light travel with the hat")
			if t.check(await until(6 * HZ, func(): return marks.has("scalp")), "the fire reaches the wearer"):
				t.check(Fire.is_burning(f) and marks.scalp == f.head and not surface.hat.flown, "a live head spot")
				await Kit.steps(self, 5)
				var spent := 0.0
				for hit: Dictionary in hits:
					spent += float(hit.j)
					t.check(not hit.sever and hit.safe, "no sever")
				t.check(f.alive and spent <= budget + 0.001, "the lens and burn use one allowance")
	await Kit.close(self, m)


func test_hat_wick_dash_throws_the_hat_or_water_saves_it() -> void:
	for action: String in ["dash", "water"]:
		var m := await duel()
		await lane(m, 6.1)
		var f := m.wizard(1).f
		var hat := m.wizard(1).hat
		var c := await cast_pair(m, BOOK.hat_wick, "bolt", f.torso.global_position)
		if _paid(c):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("wick")), "a real hat about to burn"):
				if action == "dash":
					var dodge := DuelDodge.of_fighter(f)
					if t.check(dodge != null and await until(HZ / 2, func(): return dodge.can_dash()), "a dash is available"):
						t.check(dodge.dodge(Vector3.BACK), "ordinary dash")
						await Kit.steps(self, 4)
						t.check(marks.has("thrown_hat") and hat.flown and is_instance_valid(hat.body_) and hat.body_.linear_velocity.length() > 0.5, "the hat flies as a physical object")
				else:
					pairs_of(m).touch("water", "blunt", c.wicks[0].at)
					t.check(marks.has("doused") and not hat.flown and c.wicks.is_empty(), "water saves the remaining felt")
				await Kit.steps(self, HZ * 4)
				t.check(not marks.has("scalp") and not Fire.is_burning(f), "no delayed ignition after a counter")
		await Kit.close(self, m)


func test_hat_wick_light_deflects_and_an_averted_viewer_is_skipped() -> void:
	for action: String in ["light", "away"]:
		var m := await duel()
		await lane(m, 7.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.hat_wick, "bolt", f.torso.global_position)
		if _paid(c) and t.check(not c.thrown.is_empty(), "a moving lens"):
			var marks: Dictionary = c.told
			var p: SolidPieces.Piece = c.thrown.front()
			if action == "light":
				var before := p.vel
				pairs_of(m).touch("light", "blunt", p.pos)
				t.check(marks.has("deflected") and p.vel.angle_to(before) > 0.9, "the ripple changes course")
			else:
				aim_at(m, f.torso.global_position + Vector3.RIGHT * 10.0, 1)
				t.check(await until(HZ, func(): return marks.has("passed")), "the target looked away after release")
				t.check(p.in_flight() and p.vel.x > 0.0, "the ripple continues")
			await Kit.steps(self, HZ)
			t.check(not marks.has("brow") and not marks.has("wick") and not marks.has("paid_off"), "no contact effect")
		await Kit.close(self, m)


func test_hat_wick_without_a_hat_the_brow_catches_immediately() -> void:
	var m := await duel()
	await lane(m, 6.3)
	var f := m.wizard(1).f
	m.wizard(1).hat.fly()
	var c := await cast_pair(m, BOOK.hat_wick, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("scalp")), "the hatless brow takes the flame"):
			t.check(not marks.has("wick") and Fire.is_burning(f), "no invisible hat timer")
			await Kit.steps(self, 5)
			pairs_of(m).touch("water", "blunt", f.head.global_position)
			t.check(not Fire.is_burning(f) and marks.has("doused"), "water still works")
	await Kit.close(self, m)


func test_hat_wick_held_beam_accelerates_only_the_wick() -> void:
	var m := await duel()
	await lane(m, 5.8)
	var f := m.wizard(1).f
	var hits := _observe(m, f)
	var c := await cast_pair(m, BOOK.hat_wick, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("wick")), "the held lens found a hat"):
			var w: Dictionary = c.wicks.front()
			var height := float(w.height)
			for i in 18:
				aim_at(m, f.torso.global_position)
				await Kit.steps(self, 1)
			var pace := (height - float(w.height)) * HZ / 18.0
			t.check(pace > Tuning.f("combo.hat_wick.mps") * 1.6 and pace <= Tuning.f("combo.hat_wick.mps") * 2.1, "continued contact burns the wick twice as fast")
			t.check(hits.size() == 1, "no repeated brow strike")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)
