extends "res://tests/pair_robe_kit.gd"
const BATCH := ["spinning_top"]


func test_spinning_top_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.spinning_top), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "blades+levitation")
	await forms_on_a_man(BATCH)


func test_spinning_top_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("spinning_top")


func test_spinning_top_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "blades" and c.spec.payload == "levitation" and c.spec.form == form, "paid " + form)


func _observe(m: DuelMatch, victim: Fighter) -> Array:
	var blows := []
	m.court.hits.landed.connect(func(h: HitEvent, who: Fighter, p: VoxelPart, _result: Dictionary) -> void:
		if victim == who and h.get_meta(&"pair", "") == "blades+levitation":
			blows.append({"part": p, "school": h.school, "charge": h.charge_e, "j": h.momentum(),
				"kind": h.kind, "sever": h.can_sever, "safe": h.get_meta(&"bone_safe", false)}))
	return blows


func test_spinning_top_ward_blocks_both_schools() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.spinning_top)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, 2 * HZ)
		t.check(marks.has("ward") and not marks.has("paid_off"), "the live pane stops both schools")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_spinning_top_bot_reads_a_tactical_opening() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "blades+levitation")
		t.check(offered.call(), "the rival is drawing")
		foe.drawing = false
		t.check(not offered.call(), "no casting arm to turn")
		foe.drawing = true
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_spinning_top_a_real_turn_in_open_air_without_spinning_the_camera() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(0).f
	var c := await rival_casts(m, BOOK.spinning_top)
	if _paid(c):
		var marks: Dictionary = c.told
		var start := f.torso.global_position
		var forward := f.torso.global_basis.z.slide(UP).normalized()
		var old_gravity := f.torso.gravity_scale
		var cam: Variant = m.inputs[0].cam
		var yaw := float(cam.yaw)
		if t.check(await until(HZ, func(): return marks.has("spin")), "the paid cut begins the lift"):
			var height := 0.0
			var angle := 0.0
			var camera := 0.0
			for i in HZ:
				await Kit.steps(self, 1)
				height = maxf(height, f.torso.global_position.y - start.y)
				angle = maxf(angle, forward.angle_to(f.torso.global_basis.z.slide(UP).normalized()))
				camera = maxf(camera, absf(angle_difference(yaw, float(cam.yaw))))
			t.check(height > 0.10 and height < 1.1, "a brief rise in place")
			t.check(angle > 0.12 and angle < PI * 0.75, "measured trunk turn without a full revolution")
			t.check(camera < 0.035, "the local camera keeps its own heading")
			t.check(await until(HZ, func(): return marks.has("land")), "weight returned")
			t.check(not marks.has("braced") and int(marks.spin) == 1, "no second turn")
			t.check(f.torso.gravity_scale == old_gravity and not f.torso.freeze, "physics settings restored")
	await Kit.close(self, m)


func test_spinning_top_pearls_hang_in_the_world_then_gravity_ends_the_turn() -> void:
	var m := await duel()
	await lane(m, 6.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.spinning_top, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(2 * HZ, func(): return is_instance_valid(c) and c.pearls.size() > 3), "the cut left beads"):
			var first: Dictionary = c.pearls.front()
			var at: Vector3 = first.at
			await Kit.steps(self, HZ / 5)
			var shown := []
			c.paint(shown)
			t.check(first.at == at and c.pearls.back().at.distance_to(at) > 0.18, "earlier beads stay put as the necklace grows")
			t.check(shown.size() > 40 and not c.glows().is_empty(), "the live spindle and necklace are visible")
			pairs_of(m).touch("gravity", "blunt", f.torso.global_position)
			t.check(c.tops.is_empty() and marks.has("grounded") and first.fall <= c.age, "weight ends the turn and the beads fall")
			await Kit.steps(self, HZ / 2)
			t.check(not is_instance_valid(c) or c.pearls.is_empty(), "no leftover pearls")
	await Kit.close(self, m)


func test_spinning_top_a_short_rail_stops_the_turn() -> void:
	var m := await duel()
	await lane(m, 5.4)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.spinning_top, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("spin")), "caught in the open"):
			await Kit.steps(self, HZ / 5)
			var rail := StaticBody3D.new()
			rail.collision_layer = VoxelPart.LAYER_WORLD
			rail.collision_mask = 0
			var box := BoxShape3D.new()
			box.size = Vector3(0.044, 0.62, 0.74)
			var shape := CollisionShape3D.new()
			shape.shape = box
			rail.add_child(shape)
			m.court.add_child(rail)
			rail.global_transform = f.torso.global_transform.translated_local(Vector3(f.torso.half_ext.x + 0.066, 0, 0))
			t.check(await until(HZ / 5, func(): return marks.has("braced")), "he finds the solid rail")
			t.check(marks.has("land") and not marks.has("grounded"), "solid contact can end the spin without a spell")
	await Kit.close(self, m)


func test_spinning_top_beam_does_not_renew_control() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var cuts := _observe(m, f)
	var c := await cast_pair(m, BOOK.spinning_top, "beam", f.torso.global_position)
	if _paid(c, "beam"):
		var marks: Dictionary = c.told
		var cap: float = c.budget
		for i in 2 * HZ:
			aim_at(m, f.torso.global_position)
			await Kit.steps(self, 1)
		t.check(int(marks.get("spin", 0)) == 1 and marks.has("land"), "one bounded window during the whole saw")
		var j := 0.0
		for h: Dictionary in cuts:
			j += float(h.j)
		t.check(cuts.size() > 1 and j <= cap + 0.001, "repeated real cuts respect one allowance")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self, m)


func test_spinning_top_earth_actually_deflects_the_live_blade() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.spinning_top, "bolt", f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "visible flight"):
		var blade: SolidPieces.Piece = c.thrown.front()
		var before := blade.vel
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth", "blunt", blade.pos)
		t.check(marks.has("blunted") and blade.vel.length() < before.length() * 0.5 and blade.vel.angle_to(before) > 0.4, "earth blunts and turns the blade")
		await Kit.steps(self, HZ)
		t.check(not marks.has("spin"), "no lift from a dulled edge")
	await Kit.close(self, m)


func test_spinning_top_burst_is_faster_but_keeps_the_same_ceiling() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.spinning_top, "burst", f.torso.global_position)
	if _paid(c, "burst"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return is_instance_valid(c) and not c.tops.is_empty()), "the fan catches him"):
			var s: Dictionary = c.tops.front()
			var base := deg_to_rad(float(c.cfg.spin_dps)) * clampf(float(c.spec.power), 0.46, 1.2)
			t.check(absf(float(s.rate)) > base * 2.8, "a faster start")
			t.check(absf(float(s.turn)) <= deg_to_rad(float(c.cfg.angle_deg)) + 0.001 and s.end - s.born <= float(c.cfg.spin_s) + 0.001, "same turn and duration limits")
			await Kit.steps(self, 2 * HZ)
			t.check(int(marks.spin) == 1 and marks.has("land"), "one spin for all three edges")
	await Kit.close(self, m)
