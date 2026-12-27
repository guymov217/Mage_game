extends "res://tests/pair_robe_kit.gd"
const BATCH := ["shadow_stake"]
const ShadowSun := preload("res://scripts/duel/pairs/shadow_projection.gd")


func test_shadow_stake_eight_paid_forms() -> void:
	t.eq(Pairs.forms_of(BOOK.shadow_stake), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "telekinesis+shadow")
	await forms_on_a_man(BATCH)


func test_shadow_stake_director() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("shadow_stake")


func test_shadow_stake_rival() -> void:
	await from_the_other_seat(BATCH)


func _paid(c: Node) -> bool:
	return t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before
		and c.spec.subject == "telekinesis" and c.spec.payload == "shadow" and c.spec.form == "bolt", "the live pen paid for Stake")


func _lamp(m: DuelMatch, delta: Vector3) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	m.court.add_child(lamp)
	lamp.global_position = m.wizard(1).f.torso.global_position + delta
	lamp.omni_range = 15.0
	lamp.light_energy = 14.0
	return lamp


func _staked(c: Node) -> bool:
	var stake: WeakRef = weakref(c)
	var seen := await until(HZ, func():
		var live: Node = stake.get_ref()
		return is_instance_valid(live) and not live.pins.is_empty())
	return t.check(seen, "a floor pin from a visible source")


func test_shadow_stake_market_moon_reaches_the_lane() -> void:
	# Only the academy boundary is between this patch of ground and
	# the moon. Real cover must still block that same light.
	for headless: bool in [true, false]:
		var m := await duel({"arena": "bell_market", "headless": headless})
		await lane(m, 5.4, 0.9)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.shadow_stake, "bolt", f.torso.global_position)
		if _paid(c):
			var lights := ShadowSun.fixtures(m.court)
			var moons := lights.filter(func(l): return l is DirectionalLight3D and l.name == &"Moon")
			if t.check(moons.size() == 1, "one physical moon even without scenery"):
				var point: Vector3 = c._floor(f) + UP * 0.98
				var sky: Vector3 = point + moons[0].global_basis.z * 18.0
				var hit := m.court.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point, sky, VoxelPart.LAYER_WORLD))
				t.check(hit.get("collider") == m.court.ward, "the boundary still stops physical objects")
				if await _staked(c):
					var pin: Dictionary = c.pins[0]
					t.eq(pin.light.key, moons[0].get_instance_id(), "moon projects the real shadow")
					var roof := StaticBody3D.new()
					roof.collision_layer = VoxelPart.LAYER_WORLD
					roof.collision_mask = 0
					var slab := CollisionShape3D.new()
					slab.shape = BoxShape3D.new()
					(slab.shape as BoxShape3D).size = Vector3(5.0, 0.2, 5.0)
					roof.add_child(slab)
					m.court.add_child(roof)
					roof.global_position = point.lerp(sky, 0.2)
					var marks: Dictionary = c.told
					t.check(await until(HZ / 3, func(): return marks.has("dark")), "solid overhead cover releases the pin")
		await Kit.close(self, m)


func test_shadow_stake_a_moving_fixture_sets_the_slack_then_frees_the_body() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	# Project along the clear lane. Across it the parapet clips
	# the long shadow and blocks the light on the return swing.
	var lamp := _lamp(m, Vector3(0.44, 3.0, 0.0))
	var c := await cast_pair(m, BOOK.shadow_stake, "bolt", f.torso.global_position)
	if _paid(c) and await _staked(c):
		var q: Dictionary = c.pins[0]
		var short: float = q.slack
		var end_time: float = q.end
		t.check(q.light.key == lamp.get_instance_id(), "this fixture actually wins")
		lamp.global_position = f.torso.global_position + Vector3(2.6, 0.91, 0.0)
		await Kit.steps(self, HZ / 8)
		var long_shade: Dictionary = ShadowSun.sample(c, c._floor(f), float(c.cfg.cast_height))
		t.check(long_shade.get("key", 0) == lamp.get_instance_id() and long_shade.tip.distance_to(long_shade.foot) > short + 0.7,
			"the fixture paints a longer shadow on uninterrupted ground")
		t.check(not c.pins.is_empty() and q.slack > short + 0.7 and is_equal_approx(q.end, end_time), "low sidelight lengthens the leash without renewing it")
		lamp.global_position = f.torso.global_position + Vector3(-2.6, 0.91, 0.0)
		var marks: Dictionary = c.told
		t.check(await until(HZ / 4, func(): return marks.has("swung")), "a swung lamp pulls the shadow off the spike")
	await Kit.close(self, m)


func test_shadow_stake_off_axis_light_and_arcane() -> void:
	for school: String in ["light", "arcane"]:
		var m := await duel()
		await lane(m, 5.0, 5.0)
		var f := m.wizard(1).f
		var lamp := _lamp(m, Vector3(0.0, 1.6, 2.41))
		lamp.light_energy = 5.0
		var c := await cast_pair(m, BOOK.shadow_stake, "bolt", f.torso.global_position)
		if _paid(c) and await _staked(c):
			var at := f.torso.global_position
			pairs_of(m).touch("light", "flash", at, 0.0, lamp.global_position)
			t.check(not c.pins.is_empty(), "a brighter beam from the same lamp leaves the pin")
			var mid: Vector3 = c.pins[0].at if not c.pins.is_empty() else at
			pairs_of(m).touch(school, "bolt", at if school == "light" else mid, 0.0, at + Vector3.LEFT * 2.2 + UP)
			t.check(c.pins.is_empty() and c.told.has("swung" if school == "light" else "opened"), "a turned beam or Arcane opens the hand")
		await Kit.close(self, m)


func test_shadow_stake_darkness_keeps_only_impact() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	for lamp: Light3D in ShadowSun.fixtures(m.court):
		lamp.visible = false
	var c := await cast_pair(m, BOOK.shadow_stake, "bolt", m.wizard(1).f.torso.global_position)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("paid_off") and marks.has("puff") and not marks.has("pinned"), "no light gives no grip and no free immunity to a blunt strike")
	await Kit.close(self, m)


func test_shadow_stake_tensions_once_and_times_out() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	_lamp(m, Vector3(0.44, 3.5, 0.0))
	var c := await cast_pair(m, BOOK.shadow_stake, "bolt", f.torso.global_position)
	if _paid(c) and await _staked(c):
		var q: Dictionary = c.pins[0]
		var marks: Dictionary = c.told
		var paid: float = c._given[f.get_instance_id()]
		t.check(q.end - q.born <= Tuning.f("combo.stake.hold_s"), "one bounded control window")
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.RIGHT * p.mass * 2.15)
		if t.check(await until(HZ, func(): return marks.has("taut")), "the outward step reaches the elastic stop"):
			t.check(is_instance_valid(c) and is_equal_approx(c._given[f.get_instance_id()], paid), "tension is not another wound")
		await Kit.steps(self, 2 * HZ)
		t.check((not is_instance_valid(c) or c.pins.is_empty()) and f.alive and not f.torso.freeze, "no frozen body or lasting catch")
	await Kit.close(self, m)


func test_shadow_stake_ward() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK.shadow_stake)
	if _paid(c):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and not marks.has("paid_off") and not marks.has("pinned"), "intercept the hand before it grips the shadow")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_shadow_stake_bot_opportunity() -> void:
	var m := await duel({"foe":"bot", "bot_tier":5})
	await lane(m, 8.1, 5.0)
	if t.check(await until(HZ, func(): return m.bot._pairs != null), "live rival book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1), m.casters[1])
		var foe := {"pos":m.wizard(0).f.torso.global_position, "slot":0, "ward":false,
			"airborne":false, "down":false, "drawing":false, "vel":Vector3(5.0, 0.0, 0.0)}
		var offered := func(): return m.bot._pairs.reasons(me, foe, ["bolt"]).any(func(r): return r.pair == "telekinesis+shadow")
		t.check(offered.call(), "catch a runner")
		foe.vel = Vector3.ZERO
		t.check(not offered.call(), "keep the pin for movement")
		foe.vel = Vector3(5.0, 0.0, 0.0)
		foe.ward = true
		t.check(not offered.call(), "respect Ward")
	await Kit.close(self, m)


func test_shadow_stake_a_clipped_ray_must_reach_the_subject() -> void:
	var m := await duel()
	await lane(m, 5.0, 5.0)
	var f := m.wizard(1).f
	var lamp := _lamp(m, Vector3(0.0, 1.6, 2.41))
	lamp.light_energy = 5.0
	var c := await cast_pair(m, BOOK.shadow_stake, "bolt", f.torso.global_position)
	if _paid(c) and await _staked(c):
		var at := f.torso.global_position
		var from := at + Vector3.LEFT * 2.2 + UP
		c.lit_segment(from, from.lerp(at, 0.25), 0.11, null)
		t.check(not c.pins.is_empty(), "a clipped ray cannot free the target")
		c.lit_segment(from, at, 0.11, f)
		t.check(c.pins.is_empty() and c.told.has("swung"), "an off-axis ray reaching the torso swings the shadow")
	await Kit.close(self, m)
