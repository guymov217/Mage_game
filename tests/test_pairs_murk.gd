extends "res://tests/pair_robe_kit.gd"
const BATCH := ["murk"]


func test_murk_all_eight() -> void:
	t.eq(Pairs.forms_of(BOOK.murk), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "ice+shadow")
	await forms_on_a_man(BATCH)


func test_murk_trial() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("murk")


func test_murk_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node, form := "bolt") -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "ice" and c.spec.payload == "shadow" and c.spec.form == form, "paid " + form)


func test_murk_ward_keeps_the_floor_clear() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.murk)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("murk"), "the pane stops both the shot and its stain")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_murk_bot_opportunity() -> void:
	var m := await duel({"foe": "bot", "bot_tier": 5})
	await lane(m, 9.0, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live opposing book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos": m.wizard(0).f.torso.global_position, "slot": 0, "ward": false,
			"airborne": false, "down": false, "drawing": true, "vel": Vector3(5.0, 0.0, 0.0)}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "ice+shadow")
		t.check(offered.call(), "the runner will have to brake")
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "standing still")
		foe.vel = Vector3(5.0, 0.0, 0.0)
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_murk_light_exposes_ice_without_restoring_grip() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(0).f
	var before := float(f.mods.get("accel", 1.0))
	var c := await cast_pair(m, BOOK.murk, "nova", m.wizard(1).f.torso.global_position)
	if _paid(c, "nova"):
		await Kit.steps(self, HZ / 3)
		var a: Vector3 = c.feet_point()
		var toe := a + UP * 0.14
		t.check(c.hides_floor(toe) and not c.hides_floor(a + UP), "ankles disappear, torso stays clear")
		t.check(not c.home.blinded(f), "no face effect")
		t.check(c.ice.has(a) and f.has_meta(&"pair_ice") and float(f.mods.accel) < before, "the caster also loses grip")
		var art := []
		c.paint(art)
		t.check(art.size() > 30, "the fog has a visible rolling top")
		c.felt("light", a, 1.5, 0.0, Vector3.INF)
		t.check(not c.hides_floor(toe) and c.ice.has(a) and float(f.mods.accel) < before, "light reveals the hazard, leaving its effect")
		c.flame(a, 1.5)
		await Kit.steps(self, 2)
		t.check(not c.ice.has(a) and not f.has_meta(&"pair_ice") and is_equal_approx(float(f.mods.accel), before), "fire restores grip")
	await Kit.close(self, m)


func test_murk_fire_first_leaves_only_the_low_mist() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var c := await cast_pair(m, BOOK.murk, "nova", m.wizard(1).f.torso.global_position)
	if _paid(c, "nova"):
		await Kit.steps(self, HZ / 3)
		var a: Vector3 = c.feet_point()
		c.home.touch("fire", "burn", a)
		await Kit.steps(self, HZ / 5)
		t.check(c.hides_floor(a) and not c.ice.has(a), "no fresh ice springs back behind the flame")
		c.lit_segment(a + Vector3.LEFT, a + Vector3.RIGHT, 0.45, null)
		t.check(not c.hides_floor(a), "a lit path cuts the remaining fog")
	await Kit.close(self, m)


func test_murk_leaving_and_returning_never_chains_the_slide() -> void:
	var m := await duel()
	await lane(m, 7.0, 5.0)
	var f := m.wizard(0).f
	var before := float(f.mods.get("accel", 1.0))
	var c := await cast_pair(m, BOOK.murk, "nova", m.wizard(1).f.torso.global_position)
	if _paid(c, "nova"):
		await Kit.steps(self, HZ / 3)
		var a: Vector3 = c.feet_point()
		t.check(f.has_meta(&"pair_ice"), "first crossing slides")
		f.teleport(a + Vector3.RIGHT * 4.76, true)
		await Kit.steps(self, HZ / 4)
		t.check(not f.has_meta(&"pair_ice"), "safe outside")
		f.teleport(a, true)
		await Kit.steps(self, HZ / 4)
		t.check(c.ice.has(a) and c.hides_floor(a), "same sheet is still live")
		t.check(not f.has_meta(&"pair_ice") and is_equal_approx(float(f.mods.accel), before), "second crossing of the same cast is safe")
	await Kit.close(self, m)


func test_murk_fire_takes_the_flying_shard_before_it_can_sprout() -> void:
	var m := await duel()
	await lane(m, 10.0, 5.0)
	var c := await cast_pair(m, BOOK.murk, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c) and t.check(not c.thrown.is_empty(), "real flying shard"):
		var marks: Dictionary = c.told
		c.home.touch("fire", "burn", c.thrown.front().pos)
		await Kit.steps(self, HZ)
		t.check(marks.has("melted_flight") and not marks.has("paid_off") and not marks.has("murk"), "melted before impact")
	await Kit.close(self, m)


func test_murk_ink_silhouettes() -> void:
	await distinct_walls(["ink", "murk"])
