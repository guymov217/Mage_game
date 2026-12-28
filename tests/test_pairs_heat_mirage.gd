extends "res://tests/glare_kit.gd"
const BATCH := ["heat_mirage"]


func test_heat_mirage_full_book() -> void:
	t.eq(Pairs.forms_of(BOOK.heat_mirage), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "light+water")
	await forms_on_a_man(BATCH)


func _check_flying_target() -> void:
	# Trace the same paid spell in the actual airborne encounter.
	var d := await room("moth_mother")
	var moth: Creature = d.active[0]
	var before: int = moth.visual.cell_count()
	var c := await cast_at(d, moth, BOOK.heat_mirage, "bolt")
	if light_paid(c, "heat_mirage", "bolt"):
		var ev: CastEvent = c.ev
		var seen: Dictionary = c.told
		var trace: Array = c.streaks.duplicate()
		var start := moth.pos()
		var speed := 0.0
		for k in roundi(2.5 * HZ):
			await get_tree().physics_frame
			if not is_instance_valid(moth) or not moth.alive:
				break
			speed = maxf(speed, float(moth.last_knock.get("dv", 0.0)))
		var after: int = moth.visual.cell_count() if is_instance_valid(moth) and moth.alive else 0
		print("   mirage path ", ev.tip, " aim ", ev.aim_dir, " lock ", ev.lock_point,
			" moth ", start, " rays ", trace, " effects ", seen.keys(), " cells ", before - after)
		t.check(not trace.is_empty() and seen.has("damp"), "the optical path contacts a real part of the moth")
		t.check(after < before and (speed > 0.0 or after == 0), "a wound and a physical response on the flying target")
	await shut(d)


func test_heat_mirage_creatures() -> void:
	await _check_flying_target()
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("heat_mirage")


func test_heat_mirage_other_seat_and_ward() -> void:
	await from_the_other_seat(BATCH)
	await light_ward("heat_mirage")


func test_heat_mirage_bot() -> void:
	await light_decision("light+water", false)


func test_heat_mirage_freehand_bolts() -> void:
	await noisy_bolts(BATCH)


func test_heat_mirage_sunlight_and_ordinary_matter() -> void:
	var m := await lab_match(BOOK.heat_mirage)
	await lane(m, 8.6, 5.0)
	var me := m.wizard(0).f
	var spot := foot_of(me) + Vector3.RIGHT * 3.47
	var c := await cast_pair(m, BOOK.heat_mirage, "raise", spot)
	if light_paid(c, "heat_mirage", "raise") and t.check(not c.pools.is_empty(), "column rises from wet stone"):
		var e: Dictionary = c.pools[0]
		var floor_: Vector3 = e.at
		var a := floor_ + UP * 1.0 - Vector3.RIGHT * 1.84
		var b := a + Vector3.RIGHT * 4.0
		var route := preload("res://scripts/duel/pairs/light_path.gd").trace(c, a, b)
		t.check(route.turn.is_finite() and route.dir.y > 0.3 and route.to.y > b.y, "low light leaves the hot column on an upward course")
		t.check(absf(a.distance_to(route.turn) + route.turn.distance_to(route.to) - a.distance_to(b)) < 0.01, "bending consumes the remaining path")
		t.check(not c.intersection(a + UP * 3.47, b + UP * 3.47).is_finite(), "above the column the ray flies straight")
		t.check(not c.intersection(floor_ + UP * 4.11, floor_ + UP * 0.25).is_finite(), "a steep incoming ray passes through")
		var stone := stone_at(m, me.torso.global_position)
		var before := stone.vel
		if t.check(await until(HZ, func(): return stone.pos.x < floor_.x - float(e.r)), "the rival's stone crossed the same column"):
			t.check(stone.vel.normalized().y < before.normalized().y + 0.1, "the stone has no extra lift")
		pairs_of(m).touch("lightning", "bolt", floor_)
		t.check(c.home.water_floor.wet_at(floor_) and e.pool.charge > 0.0, "the pool really conducts")
		pairs_of(m).touch("ice", "bolt", floor_)
		t.check(e.pool.chill > 0.0 and c.panels.is_empty(), "freezing removes the hot panel")
		t.check(not c.intersection(a, b).is_finite(), "light no longer bends in cold air")
	await Kit.close(self, m)


func test_heat_mirage_drips_from_a_hit() -> void:
	var m := await _pair_match("heat_mirage")
	await lane(m, 5.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.heat_mirage, "bolt", f.torso.global_position)
	if light_paid(c, "heat_mirage", "bolt") and t.check(not c.pools.is_empty(), "a puddle under the rival"):
		light_limit(c, f)
		var at: Vector3 = c.pools[0].at
		t.check(c.told.has("damp") and c.told.has("shimmer") and c.home.water_floor.wet_at(at), "one hit wets the body and floor")
		pairs_of(m).touch("fire", "bolt", at)
		t.check(not c.home.water_floor.wet_at(at) and not c.hazard(at).is_finite(), "dry ground has no invisible hazard")
	await Kit.close(self, m)
