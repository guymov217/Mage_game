extends "res://tests/pair_robe_kit.gd"
const BATCH := ["shackle"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("shackle")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.shackle)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_one_ankle_loses_the_jump_only_until_thawed() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var w := m.wizard(1)
	var f := w.f
	var spot := foot_of(f)
	f.teleport(spot + Vector3.FORWARD * 4.4, true)
	var c := await cast_pair(m, BOOK.shackle, "rune", spot)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid ankle trap"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		if t.check(is_instance_valid(c) and not c.trap.is_empty(), "the weight stays buried while nobody stands on it"):
			f.teleport(spot, true)
			if t.check(await until(HZ, func(): return events.has("shackled")), "a boot trips the real trap"):
				var q: Dictionary = c.lock.active[0]
				var p: VoxelPart = q.p
				var heavy := p.mass
				await Kit.steps(self, 6)
				t.check(q.boot and f.has_meta(&"shackle_boot") and not w.jump(), "the clasp blocks a jump")
				t.check(f.state == "stand" and f.slow_timer > 0.0 and f.slow_factor > 0.5 and f.slow_factor < 1.0, "he still walks")
				w.sprint = true
				w.move_world = Vector3.RIGHT
				t.check(not w.drive_input().get("sprint", false), "the ankle cuts off sprint")
				t.check(p.frozen_until > VoxelPart.clock() and events.has("stage"), "the joint itself is stiff")
				pairs_of(m).touch("lightning", "charge", q.on.at())
				t.check(events.has("insulated") and is_equal_approx(p.mass, heavy) and p.has_meta(&"shackle_weight"), "lightning has no grip on welded iron")
				pairs_of(m).touch("fire", "burn", q.on.at())
				t.check(w.drive_input().get("sprint", false), "the boot is released immediately")
				w.sprint = false
				w.move_world = Vector3.ZERO
				await Kit.steps(self, 5)
				t.check(events.has("thawed") and is_equal_approx(p.mass, heavy - float(q.kg)), "heat takes back exactly the added mass")
				t.check(not f.has_meta(&"shackle_boot") and not p.has_meta(&"shackle_weight") and p.frozen_until <= VoxelPart.clock(), "the joint and the jump are free")
				t.check(f.slow_timer <= 0.0 and f.state == "stand", "there is no lingering drag")
	await Kit.close(self, m)


func test_the_airborne_slug_is_vulnerable_to_both_counters() -> void:
	for school: String in ["lightning", "fire"]:
		var m := await duel()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.shackle, "bolt", f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "one paid, airborne clasp"):
			var p: SolidPieces.Piece = c.thrown[0]
			var way := p.vel
			var events: Dictionary = c.told
			pairs_of(m).touch(school, "charge" if school == "lightning" else "burn", p.pos)
			if school == "lightning":
				t.check(events.has("deflected") and p.vel.angle_to(way) > 0.5 and p.get_meta(&"lightning_bent", false), "lightning spoils the moving iron's aim")
				await Kit.steps(self, HZ)
				t.check(not events.has("paid_off"), "the missile missed")
			else:
				t.check(events.has("stripped") and p.in_flight(), "the metal carries on without the ice")
				t.check(await until(HZ, func(): return events.has("bare")), "bare iron lands")
				await Kit.steps(self, 6)
				t.check(events.has("paid_off") and not events.has("shackled"), "without ice, no frozen weight")
		await Kit.close(self, m)


func test_the_crab_actually_crosses_the_floor_and_can_be_killed_on_the_way() -> void:
	for burn: bool in [false,true]:
		var m := await lab_match(BOOK.shackle)
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var spot := foot_of(f) - Vector3(2.95, 0.0, 0.55)
		var c := await cast_pair(m, BOOK.shackle, "raise", spot)
		if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before and not c.crab.is_empty(), "a paid raised crab"):
			var events: Dictionary = c.told
			var start: Vector3 = c.crab.at
			if t.check(await until(HZ, func(): return events.has("walked")), "claws advance before they lock"):
				await Kit.steps(self, 8)
				if t.check(is_instance_valid(c) and not c.crab.is_empty(), "a visible approach before the bite"):
					var now: Vector3 = c.crab.at
					t.check(start.distance_to(now) > 0.1 and absf(start.y - now.y) < 0.1, "real floor travel")
					if burn:
						pairs_of(m).touch("fire", "burn", now + UP * 0.28)
						await Kit.steps(self, 2 * HZ)
						t.check(events.has("steamed") and not events.has("pinched") and not events.has("paid_off"), "a melted crab never lands a hit")
					else:
						t.check(await until(2 * HZ, func(): return events.has("shackled")), "the moving crab catches a live ankle")
						t.check(events.has("pinched") and f.has_meta(&"shackle_boot"), "one bite, one ankle")
						await Kit.steps(self, 2 * HZ)
						t.check(not f.has_meta(&"shackle_boot") and f.alive and f.state == "stand", "control expires on its own")
		await Kit.close(self, m)


func test_three_cuffs_share_a_deadline_and_at_most_one_break() -> void:
	var m := await duel()
	await lane(m, 1.5)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.shackle, "burst", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid spray"):
		var events: Dictionary = c.told
		await Kit.steps(self, 29)
		if t.check(is_instance_valid(c) and c.lock.active.size() == 3, "a boot and two wrists"):
			var marks: Array = c.lock.active.duplicate()
			var sum := 0.0
			for q: Dictionary in marks:
				sum += float(q.kg)
				t.check(q.end == marks[0].end and q.on.holds(), "one deadline and a live anchor")
			t.check(sum > 0.0 and sum <= Tuning.f("metal.lodge_mass") + 0.001, "three share the weight of one")
			var p: VoxelPart = marks[1].p
			var h := HitEvent.new()
			h.caster_id = 0
			h.kind = "blunt"
			h.spell_name = "bolt"
			h.school = "earth"
			h.mass_kg = 1.0
			h.point = marks[1].on.at()
			h.normal = Vector3.LEFT
			h.velocity = Vector3.RIGHT * float(Tuning.value("lab.frostbite").medium_J)
			h.can_sever = true
			HitQueue.current.push(h, f, p, h.momentum(), h.point, 551, Vector3.RIGHT)
			t.check(await until(HZ / 2, func(): return events.has("snapped")), "a separate hammer can shatter the exposed wrist")
			t.check(p.severed and SpellHits.severed_once(h) and not p.has_meta(&"shackle_weight"), "break belongs to the follow-up and the weight is gone")
			t.check(not marks[0].p.severed and not marks[2].p.severed, "no chain sever on the other two cuffs")
	await Kit.close(self, m)
