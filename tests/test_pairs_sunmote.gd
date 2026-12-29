extends "res://tests/pair_wave_kit.gd"
## No decorative drift. Watch real body parts, lighting and the room's
## swept contacts through paid releases and the normal input pipeline.
const BATCH := ["sunmote"]


func test_every_form_reaches_him() -> void:
	await forms_on_a_man(BATCH)


func test_every_form_on_a_beast() -> void:
	await forms_on_a_beast(BATCH)


func test_the_rival_has_them_too() -> void:
	await from_the_other_seat(BATCH)


func _lamp(m: DuelMatch, at: Vector3, energy: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_energy = energy
	l.omni_range = 6.1
	m.court.add_child(l)
	l.global_position = at
	return l


func _fixture_pressure(mote: Dictionary, lamp: OmniLight3D) -> float:
	for v: Dictionary in mote.from:
		if v.kind == "lamp" and (v.at as Vector3).is_equal_approx(lamp.global_position):
			return float(v.k)
	return 0.0


func test_a_lamp_steers_the_lift_until_shade_or_gravity_intervenes() -> void:
	var m := await lab_match(BOOK.sunmote)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var lamp := _lamp(m, f.torso.global_position + Vector3.FORWARD * 1.63, 1.28)
	var c := await cast_pair(m, BOOK.sunmote, "bolt", f.torso.global_position)
	if t.check(c != null and c.motes.size() == 1 and c.thrown.is_empty() and c.ev.mana_before > c.ev.mana_after,
			"a paid instant needle lifts a wizard"):
		var mote: Dictionary = c.motes[0]
		var told: Dictionary = c.told
		var base: Vector3 = mote.start
		await Kit.steps(self, 9)
		var dim := _fixture_pressure(mote, lamp)
		lamp.light_energy = 10.5
		await Kit.steps(self, 11)
		t.check(dim > 0.0 and _fixture_pressure(mote, lamp) > dim * 2.0, "an actual brighter lamp pushes harder")
		t.check(f.torso.global_position.y > base.y + 0.064 and (mote.force as Vector3).z > 0.0,
			"the wizard is airborne and the light bends the push sideways")
		var art := []
		c.paint(art)
		t.check(art.size() > 85 and not c.glows().is_empty(), "unmistakable lilac vanes and a moving light")
		await Kit.steps(self, 13)
		t.check(f.torso.global_position.z > base.z + 0.018, "the body moves away from the lamp")
		pairs_of(m).touch("shadow", "blunt", f.torso.global_position)
		await Kit.steps(self, 3)
		t.check(told.has("sheltered") and (mote.force as Vector3).is_zero_approx() and mote.from.is_empty(),
			"shade stops every pressure source without a second control")
		pairs_of(m).touch("gravity", "blunt", f.torso.global_position + UP * 4.0)
		t.check(c.motes.size() == 1, "Gravity must reach the body")
		var height := f.torso.global_position.y
		pairs_of(m).touch("gravity", "blunt", f.torso.global_position)
		t.check(c.motes.is_empty() and told.has("gravity"), "Gravity immediately releases the actual body")
		await Kit.steps(self, HZ)
		t.check(f.alive and f.torso.global_position.y < height and is_equal_approx(f.torso.gravity_scale, 1.0),
			"weight returns, with no persistent gravity override")
	await Kit.close(self, m)


func test_embers_and_a_single_masonry_impact_share_the_bolt() -> void:
	var m := await lab_match(BOOK.sunmote)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(0.27, 3.6, 3.6)
	var shape := CollisionShape3D.new()
	shape.shape = box
	wall.add_child(shape)
	m.court.add_child(wall)
	wall.global_position = f.torso.global_position + Vector3.RIGHT * 1.84
	_lamp(m, f.torso.global_position + Vector3.LEFT * 1.3, 22.0)
	var hits := []
	var receivers := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, _p: VoxelPart, _res: Dictionary) -> void:
		if who == f and h.get_meta(&"pair", "") == "light+levitation":
			receivers.append(_p)
			hits.append(h))
	var c := await cast_pair(m, BOOK.sunmote, "bolt", f.torso.global_position)
	if t.check(c != null and not c.motes.is_empty(), "he has room to lift and reach solid masonry"):
		var told: Dictionary = c.told
		var budget: float = c.budget
		t.check(not Fire.add_spot(f.torso, "fire", 2.0, f.torso.global_position + Vector3.LEFT * 0.15).is_empty(),
			"an actual flame on the far side of his robe")
		await Kit.steps(self, HZ * 2)
		t.check(told.has("flame"), "the robe's own fire adds pressure")
		t.check(told.has("slam") and float(told.get("slam", 0.0)) >= 2.4,
			"only a moving body hitting the stone receives the second blow")
		if t.check(hits.size() == 2, "one pinpoint and one wall contact, no other paid blows"):
			var contact: Dictionary = told.get("slam_contact", {})
			if t.check(not contact.is_empty() and contact.wall == wall, "the actual masonry contact is retained"):
				t.check(contact.part == receivers[1] and hits[1].part == String(contact.part.part_name), "no second search for a nearby limb")
				t.eq(hits[1].point, contact.body_at, "the wall wound is at the solver's body point")
				t.check(absf(contact.at.x - (wall.global_position.x - box.size.x * 0.5)) < 0.03, "impact sound and particles originate on the near wall face")
			t.check(hits[0].kind == "burn" and hits[0].heat > 0.0 and hits[1].kind == "blunt"
					and hits[1].school == "levitation" and hits[0].momentum() + hits[1].momentum() <= budget,
				"the speed-scaled impact spends only the reserve")
		t.check(f.alive, "the wizard lives through the capped slam")
	await Kit.close(self, m)


func test_three_motes_separate_and_the_wand_steers_an_imbue() -> void:
	for form: String in ["burst", "imbue"]:
		var m := await lab_match(BOOK.sunmote)
		await lane(m, 5.0)
		var f := m.wizard(1).f
		var me := m.wizard(0).f
		var c := await cast_pair(m, BOOK.sunmote, form, f.torso.global_position, 0.16 if form == "imbue" else 0.23)
		if t.check(c != null, "a paid " + form):
			if form == "burst" and t.check(c.lights.size() == 3, "the fan has three real sources"):
				var start := (c.lights[0].at as Vector3).distance_to(c.lights[2].at)
				await Kit.steps(self, 24)
				t.check((c.lights[0].at as Vector3).distance_to(c.lights[2].at) > start + 0.16,
					"the sources move apart as they travel")
			elif form == "imbue" and t.check(c.motes.size() == 1 and c.motes[0].f == me, "the caster floats"):
				var mote: Dictionary = c.motes.front()
				var before: Vector3 = mote.dir
				aim_at(m, me.torso.global_position + Vector3.BACK * 6.0)
				await Kit.steps(self, 18)
				t.check(before.dot(mote.dir) < 0.67, "moving the aim turns the pressure without a second cast")
				var fog := {"centre": me.torso.global_position, "origin": me.torso.global_position,
					"radius": 2.4, "density": 1.0, "kind": "steam", "t": 0.0, "id": 170, "life": 1.0}
				Matter.current.clouds.append(fog)
				await Kit.steps(self, 12)
				t.check(mote.shade and (mote.force as Vector3).is_zero_approx(), "an actual Matter cloud cancels steering")
				Matter.current.clouds.erase(fog)
				c.retire()
				t.check(c.motes.is_empty() and c.glows().is_empty() and c.coat == 0.0, "retiring releases the caster and every light")
		await Kit.close(self, m)


func test_beam_shadow_intersection_and_live_ward() -> void:
	var m := await lab_match(BOOK.sunmote)
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.sunmote, "beam", f.torso.global_position)
	if t.check(c != null and not c.rays.is_empty() and c.motes.size() == 1, "the paid beam lifts once"):
		var first: Dictionary = c.rays[0]
		var end: float = c.motes[0].ends
		pairs_of(m).touch("shadow", "blunt", (first.a as Vector3).lerp(first.b, 0.5))
		var told: Dictionary = c.told
		t.check(await until(26, func(): return told.has("deflected")), "Shadow takes the next ray before it can reach the body")
		t.check(c.motes.size() == 1 and is_equal_approx(float(c.motes[0].ends), end), "no renewed hold")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)
	var duel_room := await plain({"book": wide()})
	await lane(duel_room, 6.0)
	var ci := duel_room.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var rival := await rival_casts(duel_room, BOOK.sunmote)
	t.check(rival != null and rival.told.has("ward") and not rival.told.has("pit") and rival.motes.is_empty(),
		"a real Ward in the other seat stops the lift")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, duel_room)


func test_a_light_mote_on_a_real_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var way := (d.player() - a.pos()).slide(UP).normalized()
	d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * 5.0, true)
	await Kit.steps(self, 20)
	var cells: int = a.visual.cell_count()
	var c := await cast_at(d, a, BOOK.sunmote)
	if t.check(c != null and c.told.has("pit") and c.motes.size() == 1, "a paid pinpoint on the beast"):
		var mote: Dictionary = c.motes[0]
		await Kit.steps(self, 17)
		t.check(a.alive and a.visual.cell_count() < cells and a.last_spell_id == c.trial_id, "real story damage to the contacted skin")
		t.check(mote.f == a and (mote.force as Vector3).length() > 0.01, "the surviving body takes the light's pressure")
		pairs_in(d).touch("gravity", "blunt", a.torso.global_position)
		t.check(c.told.has("gravity") and c.motes.is_empty(), "Gravity frees the same creature")
	await shut(d)


func test_bot_uses_the_seen_flame_not_a_hidden_state() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 7.0)
	await until(HZ, func(): return m.bot._pairs != null)
	m.bot.set_physics_process(false)
	var me := {"pos": m.wizard(1).f.torso.global_position, "mana": 100.0, "down": false}
	var foe := {"slot": 0, "pos": m.wizard(0).f.torso.global_position, "vel": Vector3.ZERO, "airborne": true,
		"down": false, "drawing": false, "ward": false}
	var offer := func(seen: Dictionary, forms: Array) -> bool:
		var choices: Array = m.bot._pairs.reasons(me, seen, forms)
		return choices.any(func(q): return q.pair == "light+levitation")
	var burning := foe.merged({"flames": true})
	t.check(not offer.call(foe, ["bolt"]) and offer.call(burning, ["bolt"]), "the sighted flame gives a reason for the needle")
	t.check(not offer.call(burning.merged({"ward": true}, true), ["bolt"]) and not offer.call(burning, ["beam"]),
		"the same reason never bypasses the Ward or the book's allowed forms")
	await Kit.close(self, m)
