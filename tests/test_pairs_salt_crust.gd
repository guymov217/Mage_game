extends "res://tests/tide_clock_kit.gd"
const ID := "salt_crust"


func test_a_salt_crust_in_every_form() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "time then water")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await tide_coat(ID)


func test_rival_ward_and_neutral_ground() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await stop_tide(ID, "chaos")
	await tide_ally(ID)


func test_bot_alternatives() -> void:
	await tide_bot(false)


func test_chaos_spends_the_unaged_splash_and_releases_the_clock() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("bubble")), "bubble opened"):
			var at: Vector3 = marks.bubble
			t.check(c.clockwork.rate(at) < 1.0 and c.clockwork.speed(f) < 1.0 and not RuneTrap.claim_control(f, 0.1), "one timed control")
			pairs_of(m).touch("chaos", "blunt", at)
			t.check(marks.has("popped") and c.clockwork.speed(f) == 1.0 and not f.has_meta(&"hour_grip"), "clock released immediately")
			await Kit.steps(self, HZ)
			t.check(not marks.has("salt") and not marks.has("brine"), "no crust or late water payload")
	await Kit.close(self, m)


func test_one_clock_no_new_grip_and_no_wet_after_the_hiss() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("bubble")), "the splash is still aging"):
			var centre: Vector3 = marks.bubble
			var base := foot_of(f)
			var factor: float = c.cfg.factor
			Fire.add_spot(f.torso, "fire", 2.0, f.torso.global_position)
			Matter.current.add_part(f.torso, "wet", 0.14)
			t.check(is_equal_approx(c.clockwork.speed(f), factor) and is_equal_approx(c.clockwork.rate(centre, true), factor), "body and matter both use local time")
			if t.check(await until(HZ / 2, func(): return marks.has("dry") and marks.has("salt")), "contact inside the clock"):
				t.check(not f.torso.spots.any(func(s): return s.kind == "fire") and float(Matter.current.read(f.torso).wet) <= 0.01, "fire out, water boiled away")
				t.check(marks.has("brine") and marks.brine == f and not RuneTrap.claim_control(f, 0.1), "real splash without an extra control")
				f.teleport(base + Vector3.BACK * 3.1, true)
				await Kit.steps(self, 3)
				t.check(c.clockwork.speed(f) == 1.0 and not f.has_meta(&"hour_grip"), "full rate outside the bubble")
				await Kit.steps(self, HZ + 8)
				f.teleport(base, true)
				await Kit.steps(self, 5)
				t.check(c.salted(base) and not f.has_meta(&"hour_grip") and not RuneTrap.claim_control(f, 0.05), "the crust outlives the slow without renewing it")
				await Kit.steps(self, 2 * HZ)
				t.check(RuneTrap.claim_control(f, 0.05), "control clock expires")
	await Kit.close(self, m)


func test_ordinary_floor_ice_loses_traction_effect_then_a_real_pool_dissolves_salt() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 5.8, 5.0)
	var own := m.wizard(0).f
	var rival := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "imbue", rival.torso.global_position, 0.16)
	if winter_paid(c, ID, "imbue") and t.check(_story_receipt(c, ID, "imbue"), "paid Time coat in the full book"):
		await Kit.steps(self, HZ / 4)
		var foot := foot_of(own)
		var home := pairs_of(m)
		var grip := float(own.mods.get("accel", 1.0))
		var floor_ := Forms.IceFloor.new(c, 7.0)
		floor_.pour(foot, 1.0)
		floor_.ride(0.1)
		t.check(c.dry_steps(own) and c.salted(foot) and not floor_.has(foot) and is_equal_approx(float(own.mods.get("accel", 1.0)), grip), "even the caster cannot freeze salt")
		pairs_of(m).touch("ice", "blunt", foot)
		t.check(c.salted(foot), "cold is not a fresh puddle")
		var dry: Vector3 = foot + Vector3.RIGHT * 1.45
		floor_.pour(dry, 0.27)
		t.check(floor_.has(dry), "ice still forms off the patch")
		floor_.let_go()
		var pool: Dictionary = home.water_floor.lay(foot, 0.84, 1.15)
		t.check(not pool.is_empty() and c.told.has("washed") and not c.salted(foot) and home.soaked(foot), "real new water dissolves the floor crust")
		winter_hit(own, own.torso, 8.0)
		t.check(c.told.has("shed") and c.struck.is_empty() and c.coat > 0.0, "no distant retaliation")
		c.retire()
		t.check(not c.dry_steps(own) and not c.salted(foot) and not own.has_meta(&"hour_grip"), "retirement removes the boots and all fields")
	await Kit.close(self, m)


func test_time_already_claimed_still_allows_a_material_hit() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		t.check(RuneTrap.claim_control(f, 0.6), "earlier control owns this body")
		if t.check(await until(HZ, func(): return c.told.has("salt")), "the splash still arrives"):
			t.check(c.told.has("paid_off") and not f.has_meta(&"hour_grip") and c.clockwork.speed(f) == 1.0, "no slow through immunity")
	await Kit.close(self, m)


func test_a_real_swept_carrier_advances_at_the_slowest_rate_once() -> void:
	var m := await duel()
	await lane(m, 8.0, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "wall", foot_of(f) - Vector3.RIGHT * 3.34)
	if winter_paid(c, ID, "wall") and t.check(await until(HZ, func(): return c.pockets.size() >= 3), "overlapping real bubbles"):
		var q: Dictionary = c.pockets[c.pockets.size() >> 1]
		var at: Vector3 = q.a
		var p := SpellPhysics.bolt({"cast":411690, "school":"earth", "size":1, "charge":1.0, "from":at - Vector3.RIGHT * 0.68,
			"to":at + Vector3.RIGHT, "speed":8.0, "J":8.0, "draw":false, "caster":f})
		if t.check(p != null, "a physical shot"):
			var before := p.pos
			var vapour := Forms.Steam.new(c)
			c.add_child(vapour)
			vapour.puff(at, Vector3.ZERO, 0.26, 1.0)
			await Kit.steps(self, HZ / 5)
			var elapsed := float(vapour.parcels[0].t)
			t.check(elapsed > 0.099 and elapsed < 0.148, "loose steam ages under the same local clock")
			var moved := p.pos.distance_to(before)
			t.check(moved > 0.79 and moved < 1.17 and is_equal_approx(p.vel.x, 8.0), "overlap slows the real path once and preserves momentum")
	await Kit.close(self, m)


func test_a_real_grip_cannot_bank_a_stale_push() -> void:
	var m := await duel()
	await lane(m, 5.2, 5.0)
	var holder := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt") and t.check(_story_receipt(c, ID, "bolt"), "one paid time field"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("bubble") and f.has_meta(&"hour_grip")), "active lease on the struck body"):
			var clock: Node = c.clockwork
			var id := f.get_instance_id()
			var kick := Vector3.RIGHT * 1.8
			clock.pace(f, kick)
			t.check((clock._inside[id].carry as Vector3).length() > 0.1, "an unheld body keeps a horizontal remainder")
			holder.teleport(foot_of(f) - Vector3.RIGHT * 1.18, true)
			var social := Social.new(m)
			var joint := social.hand_joint(holder, "L", f.torso)
			holder.holding = {"side":"L", "target":{"f":f}, "part":f.torso, "joint":joint, "t":0.0, "extra":null, "limb":null}
			f.grabbed_by = holder
			clock.step(0.0)
			t.check(is_instance_valid(joint) and clock.speed(f) < 1.0 and (clock._inside[id].carry as Vector3).is_zero_approx(), "the grip spends the remainder without extending the clock")
			clock.pace(f, kick)
			t.check((clock._inside[id].carry as Vector3).is_zero_approx(), "a second shove cannot charge a gripped body")
			social.let_go(holder)
			pairs_of(m).touch("chaos", "blunt", marks.bubble)
			t.check(not f.has_meta(&"hour_grip") and not clock._inside.has(id), "neither grip owns the released body")
	await Kit.close(self, m)
