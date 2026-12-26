extends "res://tests/pair_robe_kit.gd"
const BATCH := ["ore"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("ore")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.ore)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func test_chest_carries_real_weight_but_down_time_is_capped_and_does_not_refresh() -> void:
	var m := await lab_match(BOOK.ore)
	await lane(m, 5.5)
	var f := m.wizard(1).f
	var mass := f.torso.mass
	var c := await cast_pair(m, BOOK.ore, "raise", foot_of(f) - Vector3(1.6, 0.0, 0.8))
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "paid iron fist"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ * 2, func(): return marks.has("bowled")), "the uppercut hit a standing chest"):
			t.check(marks.lodged == f.torso and f.torso.mass > mass and f.state == "down", "a real heavy core on the chest")
			t.check(float(marks.bowled) < 0.23 and f.down_timer <= 0.23, "including the core only a beat is lost")
			t.check(not RuneTrap.claim_control(f, 0.05), "no second control during the load")
			var ammo := 0
			for p: Variant in Breakable.pieces:
				if is_instance_valid(p) and p.get_meta(&"ore_cast", -1) == c.get_instance_id() and p.is_in_group("ammo") and p.mass > 0.0 and p.collision_layer != 0:
					ammo += 1
			t.check(ammo > 0 and ammo <= int(c.cfg.shell_pieces), "the shell became bounded physical ammo")
			t.check(await until(HZ / 2, func(): return f.state != "down"), "getting back up with the core still on")
			t.check(f.torso.mass > mass, "weight stays through the first beat of rising")
			t.check(await until(HZ * 3, func(): return marks.has("released") and f.state == "stand"), "back on his feet and freed on expiry")
			t.check(is_equal_approx(f.torso.mass, mass) and not f.torso.has_meta(&"ore_burden"), "no permanent load")
	await Kit.close(self, m)


func test_shin_drag_and_lightning_release() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var spot := foot_of(f)
	f.teleport(spot + Vector3.FORWARD * 4.4, true)
	var c := await cast_pair(m, BOOK.ore, "rune", spot)
	if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before, "live paid buried ore"):
		var marks: Dictionary = c.told
		await Kit.steps(self, HZ)
		if t.check(is_instance_valid(c) and not c.trap.is_empty(), "rune still buried away from any shin"):
			f.teleport(spot, true)
			if t.check(await until(HZ, func(): return marks.has("drag")), "approach puts weight in one shin"):
				var p: VoxelPart = marks.lodged
				var heavy := p.mass
				await Kit.steps(self, 5)
				t.check(marks.shin == p and not marks.has("bowled") and f.state == "stand", "a shin hit cannot knock him flat")
				t.check(f.slow_timer > 0.0 and f.slow_factor > 0.4 and f.slow_factor < 1.0, "drag slows the walk without rooting")
				pairs_of(m).touch("lightning", "charge", c._point(c.cores[0]))
				await Kit.steps(self, 5)
				t.check(marks.has("ejected") and p.mass < heavy and not p.has_meta(&"ore_burden"), "the arc knocks the physical core out")
				t.check(f.slow_timer <= 0.0 and f.state == "stand", "he walks normally again")
	await Kit.close(self, m)


func test_wind_strips_only_the_shell_but_lightning_interrupts_flight() -> void:
	for school: String in ["air", "lightning"]:
		var m := await duel()
		await lane(m, 6.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m, BOOK.ore, "bolt", f.torso.global_position)
		if t.check(is_instance_valid(c) and c.ev.mana_after < c.ev.mana_before and not c.thrown.is_empty(), "one paid ore slug"):
			var p: SolidPieces.Piece = c.thrown[0]
			var way := p.vel
			var mass := p.mass_kg
			var marks: Dictionary = c.told
			pairs_of(m).touch(school, "push", p.pos)
			if school == "air":
				t.check(marks.has("peeled") and p.mass_kg < mass and p.vel.angle_to(way) < 0.01, "lighter iron still heading forward")
				t.check(await until(HZ, func(): return marks.has("naked")), "core reaches the live body after its shell drops")
				await Kit.steps(self, 6)
				t.check(marks.has("lodged") and not marks.has("bowled") and f.state == "stand", "no shell, no fall")
			else:
				t.check(marks.has("deflected") and p.vel.angle_to(way) > 0.5 and p.get_meta(&"lightning_bent", false), "lightning breaks the lock and turns the slug")
				await Kit.steps(self, HZ)
				t.check(not marks.has("paid_off"), "the arc diverted the shot before it reached him")
		await Kit.close(self, m)
