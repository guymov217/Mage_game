extends "res://tests/pair_robe_kit.gd"
const BATCH := ["floating_screen"]


func test_eight_forms_in_a_duel() -> void:
	await forms_on_a_man(BATCH)


func test_eight_paid_forms_against_a_moving_creature() -> void:
	await forms_on_a_beast(BATCH)
	await beast_bolt_and_coat("floating_screen")


func test_opposing_wand() -> void:
	await from_the_other_seat(BATCH)


func test_facing_ward_blocks_the_other_seat() -> void:
	var m := await plain({"book": wide()})
	await lane(m, 6.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 20)
	var c := await rival_casts(m, BOOK.floating_screen)
	if t.check(is_instance_valid(c) and c.ev.stroke != null and c.ev.mana_after < c.ev.mana_before, "a paid cast from the other seat"):
		var events: Dictionary = c.told
		await Kit.steps(self, HZ)
		t.check(events.has("ward") and not events.has("paid_off"), "facing Ward absorbs the pair before contact")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)


func _stone(m: DuelMatch, at: Vector3, slot: int, id: int) -> SolidPieces.Piece:
	var f := m.wizard(slot).f
	var start := f.torso.global_position
	return SpellPhysics.bolt({"cast":id, "school":"earth", "caster":f,
		"from":start.move_toward(at, 0.87), "to":at, "size":1, "speed":19.0, "J":21.0, "draw":false})


func test_one_bead_one_bolt_in_either_direction_and_then_a_real_hole() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var spot := foot_of(f).lerp(foot_of(m.wizard(0).f), 0.5)
	var c := await cast_pair(m, BOOK.floating_screen, "wall", spot)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after and c.beads.size() >= 8, "a paid hanging screen"):
		var n: int = c.beads.size()
		var centre := n / 2
		var spot_a: Vector3 = c.beads[centre].at
		var spot_b: Vector3 = c.beads[centre - 4].at
		var left := _stone(m, spot_a, 0, 1961)
		var right := _stone(m, spot_b, 1, 1962)
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.get("absorbed", 0) == 2), "the same screen paid for the caster and rival shots"):
			t.check(left.state == SolidPieces.GONE and right.state == SolidPieces.GONE and c.beads.size() == n - 2, "two holes, two spent shots")
			var through := _stone(m, spot_a, 0, 1963)
			var axis := (spot_a - m.wizard(0).f.torso.global_position).normalized()
			t.check(await until(HZ, func(): return (through.pos - spot_a).dot(axis) > 0.28), "the next shot crosses the empty slot")
			t.check(through.outcome != "screen" and events.get("absorbed") == 2, "no invisible wall")
			t.check(await until(HZ, func(): return events.has("pool")), "each bead falls to the real floor")
	await Kit.close(self, m)


func test_a_paid_jet_lifts_briefly_and_gravity_ends_it() -> void:
	var m := await duel()
	await lane(m, 5.0)
	var f := m.wizard(1).f
	var start_y := f.torso.global_position.y
	var c := await cast_pair(m, BOOK.floating_screen, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and c.ev.mana_before > c.ev.mana_after, "a water jet"):
		var events: Dictionary = c.told
		if t.check(await until(HZ, func(): return events.has("weightless")), "one control window"):
			t.check(c.rises.size() == 1 and c.beads.size() > 2, "separate water beads")
			t.check(await until(HZ, func(): return f.torso.global_position.y > start_y + 0.12), "the target comes off the floor")
			pairs_of(m).touch("gravity", "blunt", f.torso.global_position)
			t.check(c.rises.is_empty() and events.has("grounded"), "gravity cancels the lift immediately")
	await Kit.close(self, m)


func test_ice_turns_the_live_jet_and_a_hanging_bead_falls_frozen() -> void:
	var m := await duel()
	await lane(m, 8.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.floating_screen, "bolt", f.torso.global_position)
	if t.check(is_instance_valid(c) and not c.thrown.is_empty(), "one travelling jet"):
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel
		var events: Dictionary = c.told
		pairs_of(m).touch("ice", "stab", p.pos)
		t.check(events.has("veered") and old.angle_to(p.vel) > 0.5, "Ice turned it away")
		await Kit.steps(self, HZ)
		t.check(not events.has("weightless"), "the intended victim was not hit")
	await Kit.close(self, m)
	m = await duel()
	await lane(m, 7.0)
	var centre := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	c = await cast_pair(m, BOOK.floating_screen, "wall", centre)
	if t.check(is_instance_valid(c) and not c.beads.is_empty(), "hanging beads"):
		var before: int = c.beads.size()
		var at: Vector3 = c.beads[0].at
		var floor_at: Vector3 = c.ground(at, 6.0)
		t.check(floor_at.is_finite() and at.y - floor_at.y > float(c.beads[0].r), "bead clears the low shelf")
		pairs_of(m).touch("ice", "stab", at)
		t.check(c.beads.size() < before and c.told.has("iced"), "frozen beads stop screening")
		var frozen: Array = c.falls.filter(func(q: Dictionary) -> bool: return q.ice and q.from.is_equal_approx(at))
		if t.check(frozen.size() == 1, "the struck bead falls once, independently of earlier splashes"):
			t.check(frozen[0].to.is_equal_approx(floor_at) and frozen[0].to.y < at.y, "ice falls down to the first surface")
			t.check(await until(HZ, func(): return not c.falls.has(frozen[0])), "the frozen bead lands")
	await Kit.close(self, m)
