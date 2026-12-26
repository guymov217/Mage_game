extends "res://tests/pair_robe_kit.gd"
const BATCH := ["water_globe"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("water_globe")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.water_globe)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		# Let the travelling body reach the guard before checking for a leak.
		await until(2 * HZ, func(): return events.has("ward") or events.has("paid_off"))
		await Kit.steps(self, HZ / 2)
		print("BLOCK water_globe ", events.keys())
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _shot(m: DuelMatch, at: Vector3, school: String, id: int, slot := 1) -> SolidPieces.Piece:
	var f := m.wizard(slot).f
	var a := f.torso.global_position
	return SpellPhysics.bolt({"cast": id, "school": school, "from": a.move_toward(at, 0.78), "to": at, "size": 1,
		"charge": 1.0, "speed": 18.0, "J": 21.0, "caster": f, "draw": false})


func _wall(m: DuelMatch) -> Node:
	await lane(m, 8.0)
	var centre := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK.water_globe, "wall", centre)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_before > c.ev.mana_after and c.beads.size() == 4, "a paid reservoir"):
		return c
	return null


func test_physical_rock_hangs_in_ice_then_falls_under_gravity() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var b: Dictionary = c.beads[1]
		var p := _shot(m, b.at, "earth", 1921)
		var log_: Dictionary = c.told
		if t.check(await until(HZ, func(): return log_.has("caught")), "a real rock reached a globe"):
			t.check(p.has_meta(&"water_globe") and p.state == SolidPieces.LOOSE and p.vel.is_zero_approx(), "spent matter still exists")
			pairs_of(m).touch("ice", "stab", b.at)
			await Kit.steps(self, 12)
			if t.check(log_.has("frozen") and b.icy and b.hold.size() == 1, "ice holds the same rock"):
				t.check(b.hold[0].piece == p and p.pos.distance_to(b.at) < b.r, "actual stone in the ice")
				var y := p.pos.y
				pairs_of(m).touch("gravity", "blunt", b.at)
				t.check(log_.has("gravity") and not p.has_meta(&"water_globe") and p.vel.y < 0.0, "gravity drops it without rearming")
				t.check(await until(HZ, func(): return p.pos.y < y - 0.11), "height really decreased")
				t.check(await until(HZ, func(): return log_.has("puddle")), "water reached the floor")
	await Kit.close(self, m)


func test_do_not_keep_a_fire_body_or_reignite_it_on_release() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var b: Dictionary = c.beads[2]
		var fire := _shot(m, b.at, "fire", 1922)
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("steam")), "a fire shot turns to steam"):
			t.check(fire.state == SolidPieces.GONE and b.hold.is_empty() and not c.steam.parcels.is_empty(), "the original shot is extinguished")
			pairs_of(m).touch("earth", "blunt", b.at, 80.0)
			t.check(events.has("blunt") and b not in c.beads and fire.state == SolidPieces.GONE, "a heavy blow pops that globe without rearming fire")
	await Kit.close(self, m)


func test_retiring_the_zone_releases_the_casters_own_caught_shot() -> void:
	var m := await duel()
	var c := await _wall(m)
	if is_instance_valid(c):
		var p := _shot(m, c.beads[2].at, "metal", 1923, 0)
		if t.check(await until(HZ, func(): return p.has_meta(&"water_globe")), "the caster's own projectile was also caught"):
			c.retire()
			t.check(c.beads.is_empty() and not p.has_meta(&"water_globe") and p.vel.y < 0.0 and not p.in_flight(), "retirement frees spent matter")
	await Kit.close(self, m)


func test_imbue_slows_the_incoming_projectile_but_does_not_eat_it() -> void:
	var m := await lab_match(BOOK.water_globe)
	await lane(m, 6.0)
	var point := m.wizard(0).f.torso.global_position
	var c := await cast_pair(m, BOOK.water_globe, "imbue", point, 0.16)
	if t.check(is_instance_valid(c) and c.coat > 0.0 and c.spec.form == "imbue", "a paid coat"):
		var log_: Dictionary = c.told
		var p := _shot(m, point, "earth", 1924)
		var speed := p.vel.length()
		if t.check(await until(HZ, func(): return log_.has("burst_coat")), "incoming projectile met the skin"):
			t.check(p.in_flight() and p.vel.length() < speed and p.vel.length() > 0.0 and c.beads.is_empty(), "one slower live projectile")
	await Kit.close(self, m)
