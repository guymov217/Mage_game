extends "res://tests/measure_kit.gd"
const ID := "fuelwood"
const ORDER := "fire+size"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await measure_bot(ORDER)
	await friendly_flue(ID, ORDER)


func test_two_directions_two_fuels_and_inverse_counter() -> void:
	await volume(ID, true)


func test_a_solid_doorstep_rises_with_ignition_and_washes_off() -> void:
	var m := await duel()
	await lane(m, 8.13, 5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.57)
	var wood := kiln_wood(m, at + UP * 0.56, Vector3(0.85, 1.12, 0.76))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", at + UP * 0.76)
	if windy_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("palisade")), "the burning timber has gained real volume"):
			var b: Breakable = notes.palisade
			t.check(Matter.current.prop_state(wood).burning and b.collision_layer != 0 and not b.broken, "both support and flame are real")
			t.check(Matter.current.surface.fires[wood.pid].life > Tuning.f("matter.burn_spot_s"), "more fuel on a larger surface")
			pairs_of(m).touch("water", "bolt", at + UP * 1.12)
			t.check(notes.has("spent_wood") and not Matter.current.prop_state(wood).burning and b.broken and not wood.broken, "only the addition disappears on a wash")
	await Kit.close(self, m)


func test_late_immunity_before_drain_denies_each_secondary_effect() -> void:
	for id: String in ["steel_seam", "bristle", "fuelwood", "bonfire", "waterline", "engulf"]:
		var m := await duel()
		await lane(m, 8.87 if id in ["bonfire", "engulf"] else 6.37, 5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK[id], "bolt", f.torso.global_position)
		if windy_paid(c, id, "bolt") and t.check(c.thrown.size() == 1, id + " paid one projectile"):
			var marks: Dictionary = c.told
			var shot: SolidPieces.Piece = c.thrown[0]
			var event := {}
			var effects := []
			var order: String = c.spec.subject + "+" + c.spec.payload
			c.body_affected.connect(func(who: Fighter): effects.append(who.get_instance_id()))
			m.court.solid.contacted.connect(func(p: SolidPieces.Piece, hit: Dictionary) -> void:
				if p == shot and hit.get("first", false) and hit.get("fighter") == f:
					event["limb"] = hit.part
					event["early"] = marks.has("pressure") or marks.has("paid_off")
					f.untouchable = true)
			m.court.hits.landed.connect(func(h: HitEvent, target: Fighter, limb: VoxelPart, result: Dictionary) -> void:
				if target == f and h.get_meta(&"pair", "") == order:
					event["part"] = limb
					event["blocked"] = result.is_empty() or result.get("blocked", false))
			if t.check(await until(2 * HZ, func(): return event.has("part")), id + " physical contact at the real target"):
				t.check(event.get("limb") == event.part and event.blocked and not event.get("early", true), id + " original limb refused the blow")
				await Kit.steps(self, 18)
				t.check(effects.is_empty(), id + " never announced a body effect")
				for key: String in ["pressure", "paid_off", "sewn", "spurred", "measured", "engulfed", "fuel", "scale_hit", "soaked", "bonfire"]:
					t.check(not marks.has(key), id + " no " + key + " through protection")
			f.untouchable = false
		await Kit.close(self, m)


func test_paid_screen_checks_side_clearance_and_shares_one_wall_slot() -> void:
	var m := await duel()
	await lane(m, 7.2, 5.0)
	var f := m.wizard(1).f
	var at := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.5)
	var c := await cast_pair(m, BOOK.fuelwood, "wall", at)
	if windy_paid(c, "fuelwood", "wall") and t.check(c.marks.size() >= 3, "real pending planks"):
		var a: Vector3 = c.marks[c.marks.size() >> 1].at
		var side: Vector3 = c.flat_aim().cross(UP).normalized()
		var obstacle := StaticBody3D.new()
		obstacle.collision_layer = VoxelPart.LAYER_WORLD
		obstacle.collision_mask = 0
		var plate := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.125, 0.36, 0.125)
		plate.shape = box
		obstacle.add_child(plate)
		m.court.add_child(obstacle)
		obstacle.global_position = a + side * (float(c.cfg.panel_m) * 0.41) + UP * 0.57
		await Kit.steps(self, 3)
		t.check(c.sees(a + UP * 0.06, a + UP * 1.55) and c.timbers.is_empty(), "side obstacle misses the centre line during warning")
		if t.check(await until(HZ, func(): return is_instance_valid(c) and c.timbers.size() >= 2), "other planks rose"):
			var ids := {}
			for q: Dictionary in c.timbers:
				t.check(a.distance_to(q.at) > 0.31, "no overlap with the late side obstruction")
				t.check(q.b.pid >= 130000000 and not ids.has(q.b.pid), "separate physical fuel records")
				ids[q.b.pid] = true
			var boards: Array = c.timbers
			if t.check(is_instance_valid(c._board_slot), "one normal cover slot for the paid screen"):
				c._board_slot.finish_now()
				await Kit.steps(self, 3)
				t.check(boards.is_empty() and is_instance_valid(obstacle), "slot expiry removes only this spell's planks")
	await Kit.close(self, m)
