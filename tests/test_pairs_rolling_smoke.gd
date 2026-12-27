extends "res://tests/pair_robe_kit.gd"
const BATCH := ["rolling_smoke"]


func test_rolling_smoke_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.rolling_smoke), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air+shadow")
	await forms_on_a_man(BATCH)


func test_rolling_smoke_director() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("rolling_smoke")


func test_rolling_smoke_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "air" and c.spec.payload == "shadow" and c.spec.form == form, "paid Air then Shadow " + form)


func test_rolling_smoke_a_facing_ward_keeps_your_eyes_clear() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.rolling_smoke)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("veiled"), "the shield intercepts both pressure and veil")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_rolling_smoke_bot_targets_a_busy_wand() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3.ZERO}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "air+shadow")
		t.check(offered.call(), "the rival is drawing")
		foe.drawing = false
		t.check(not offered.call(), "the smokescreen has no busy wand to cover")
		foe.drawing = true
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_rolling_smoke_drifts_beyond_the_gust_and_loses_its_grip_on_exit() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var reader := m.wizard(0)
	var author := m.wizard(1)
	var f := author.f
	var id := f.get_instance_id()
	var c := await cast_pair(m, BOOK.rolling_smoke, "bolt", f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("released")), "the narrow launch gives way to rolling smoke"):
			var e: Dictionary = c.banks[0]
			var dir: Vector3 = e.dir
			var a: Vector3 = e.at
			var born: float = c.age
			var width: float = e.half
			await Kit.steps(self, HZ / 5)
			var travel: Vector3 = e.at - a
			t.check(absf(travel.dot(dir) - (c.age - born) * Tuning.f("combo.air_shadow.drift_mps")) < 0.08, "cruises at walking speed")
			t.check(is_equal_approx(width, e.half) and c.wind.gusts.is_empty(), "fixed width after the pressure wave")
			t.check(not c.obscures(a - dir * 2.5 + UP, a + dir * 2.5 + UP), "neither reader nor writer is inside")
			if t.check(await until(2 * HZ, func(): return marks.has("veiled")), "the drifting edge catches a distant wizard"):
				t.check(marks.has("pressure") and marks.has("paid_off") and c.eyes.has(id), "one push and one veil")
				t.check(not m.court.can_read_trace(reader, author) and m.court.can_read_trace(author, author), "only other readers lose the sign")
				var danger: Vector3 = c.hazard(f.torso.global_position)
				t.check(danger.is_finite() and absf(dir.dot(danger - f.torso.global_position)) < 0.01, "bot sidesteps across the front")
				var paid: float = c._given.get(id, 0.0)
				f.teleport(e.at + dir.cross(UP) * 3.1, true)
				await Kit.steps(self, HZ / 6)
				t.check(marks.has("clear") and not c.eyes.has(id) and m.court.can_read_trace(reader, author), "step clear to see at once")
				f.teleport(e.at + dir * 0.31, true)
				await Kit.steps(self, HZ / 10)
				t.check(c.hazard(f.torso.global_position).is_finite(), "actually back inside")
				t.check(not c.eyes.has(id) and c.claims.has(id) and is_equal_approx(paid, c._given.get(id, 0.0)), "no repeat veil or hit")
				pairs_of(m).touch("light", "flash", e.at + UP * 0.78)
				t.check(marks.has("lit") and not c.hazard(e.at).is_finite() and m.court.can_read_trace(reader, author), "light opens this lane at once")
	await Kit.close(self, m)


func test_rolling_smoke_headwind_turns_it_once_and_a_crosswind_shreds_it() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var c := await cast_pair(m, BOOK.rolling_smoke, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c):
		await Kit.steps(self, HZ / 7)
		var e: Dictionary = c.banks[0]
		var a: Vector3 = e.at
		var dir: Vector3 = e.dir
		var width: float = e.half
		var expiry: float = e.ends
		var mid := a + UP * 0.78
		pairs_of(m).touch("air", "gust", mid, 0.0, mid + dir * 0.44)
		t.check(e.turned and c.told.has("reversed") and dir.dot(e.dir) < -0.97, "direct gust and area callback reverse once")
		t.check(e.ends < expiry and is_equal_approx(e.half, width), "returning pressure does not grant fresh lifetime")
		await Kit.steps(self, HZ / 5)
		t.check(dir.dot(e.at - a) < -0.35, "the bank travels back towards its owner")
		mid = e.at + UP * 0.78
		var side := dir.cross(UP)
		pairs_of(m).touch("air", "gust", mid, 0.0, mid - side * 0.55)
		t.check(c.told.has("sheared") and side.dot(e.dir) > 0.97 and e.half < width * 0.5, "crosswind tears the bank open")
		t.check(e.ends - c.age <= float(c.cfg.fray_s) + 0.01, "tatters expire quickly")
		await Kit.steps(self, HZ)
		t.check(not is_instance_valid(c) or c.banks.is_empty(), "no lingering bank")
	await Kit.close(self, m)


func test_rolling_smoke_breaks_against_a_thin_barricade() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var c := await cast_pair(m, BOOK.rolling_smoke, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		var e: Dictionary = c.banks[0]
		var block := StaticBody3D.new()
		block.collision_layer = VoxelPart.LAYER_WORLD
		var slab := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(0.22, 3.3, 6.0)
		slab.shape = box
		block.add_child(slab)
		m.court.add_child(block)
		block.global_position = e.at + e.dir * 2.8 + UP * 1.58
		await Kit.steps(self, HZ)
		t.check(marks.has("broken") and not marks.has("pressure") and not marks.has("veiled"), "a real wall stops pressure and sight loss")
	await Kit.close(self, m)


func test_rolling_smoke_returning_curl_costs_its_owner_sight_but_not_a_second_hit() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var f := m.wizard(0).f
	var id := f.get_instance_id()
	var c := await cast_pair(m, BOOK.rolling_smoke, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c):
		await Kit.steps(self, HZ / 7)
		var e: Dictionary = c.banks[0]
		var mid: Vector3 = e.at + UP * 0.78
		t.check(not c.eyes.has(id), "the outgoing bank spares the caster")
		pairs_of(m).touch("air", "gust", mid, 0.0, mid + e.dir * 0.55)
		if t.check(await until(2 * HZ, func(): return is_instance_valid(c) and c.eyes.has(id)), "a headwind rolls smoke over the caster"):
			t.check(not c.struck.has(id) and not c._given.has(id), "no free self damage")
			var face: Dictionary = c.eyes[id]
			t.check(face.end - face.born <= float(c.cfg.blind_s) + 0.01, "control is brief even on a return")
			pairs_of(m).touch("light", "flash", f.torso.global_position)
			t.check(c.told.has("lit") and not c.eyes.has(id) and not c.hazard(f.torso.global_position).is_finite(), "a flash clears active sight loss immediately")
	await Kit.close(self, m)


func test_rolling_smoke_only_the_intersecting_ray_opens_the_bank() -> void:
	var m := await duel()
	await lane(m, 7.5, 5.0)
	var c := await cast_pair(m, BOOK.rolling_smoke, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.banks.is_empty(), "a travelling bank"):
		var e: Dictionary = c.banks[0]
		if t.check(await until(HZ, func(): return is_instance_valid(c) and c.age >= e.release), "the bank cleared the nozzle"):
			var mid: Vector3 = e.at + UP * (c.height(e) * 0.5)
			var side: Vector3 = e.dir.cross(UP) * 1.52
			c.lit_segment(mid - side + UP * 5.0, mid + side + UP * 5.0, 0.11, null)
			t.check(not e.gone, "overhead light leaves the bank")
			c.lit_segment(mid - side, mid + side, 0.11, null)
			t.check(e.gone and c.told.has("lit"), "a low optical segment disperses the bank")
	await Kit.close(self, m)
