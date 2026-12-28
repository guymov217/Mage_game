extends "res://tests/gravity_kit.gd"
const ID := "cairn"
const ORDER := "earth+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)


func test_debris_moves_and_is_ammo_again() -> void:
	await well_ammo(ID)


func test_crosswind_deflects_a_real_flying_rock() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.thrown.size() == 1, "one stone"):
		var p: SolidPieces.Piece = c.thrown[0]
		var way := p.vel
		pairs_of(m).touch("air", "bolt", p.pos)
		var across := p.vel
		pairs_of(m).touch("air", "bolt", p.pos)
		t.check(c.told.has("deflected") and way.angle_to(across) > 0.6 and across.is_equal_approx(p.vel), "turned once without growing")
		t.check(is_equal_approx(way.length(), across.length()), "no free momentum")
		await Kit.steps(self, HZ)
		t.check(hits.is_empty(), "intended victim clear")
	await Kit.close(self, m)


func test_pull_without_crush_and_lift_releases_the_same_ammo() -> void:
	var m := await duel()
	# At z=5 the toe and loose piece straddle the courtyard column at (3,3.5).
	# Keep the real throw distance, rim offset and stock spacing in an open lane.
	await lane(m, 6.1, 6.96)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var at := foot_of(f) + Vector3.FORWARD * 1.04
	var p := hour_stone(m, at + UP * 0.17 + Vector3.FORWARD * 1.46)
	var before := f.torso.global_position
	var c := await cast_pair(m, BOOK[ID], "bolt", at)
	if windy_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		var ready := await until(HZ, func(): return events.get("caught") == f and events.get("gathered") == p)
		if t.check(ready, "body and stone in reach"):
			var centre: Vector3 = events.heap
			var first := f.torso.global_position
			t.check(p.get_meta(&"hour_debris",0)==c.get_instance_id() and (first-centre).slide(UP).length()>float(c.cfg.bolt_m), "same paid well owns the rubble outside its blast")
			await Kit.steps(self, HZ / 5)
			t.check((f.torso.global_position-first).dot((centre-first).slide(UP).normalized())>0.035,"motion measured from the instant of capture")
			t.check((f.torso.global_position - before).dot(Vector3.FORWARD) > 0.035, "drawn toward the heap")
			t.check(not p.is_in_group(&"ammo"), "moving stone reserved")
			pairs_of(m).touch("levitation", "bolt", centre)
			t.check(events.has("unstacked") and c.pulls.is_empty() and p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris"), "the same stone drops and the pull ends")
			await Kit.steps(self, HZ)
			t.check(hits.is_empty(), "the heap cannot crush a bystander")
	await Kit.close(self, m)


func test_empty_floor_never_fabricates_a_bolt_heap() -> void:
	var m := await duel()
	await lane(m, 8.1, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var events: Dictionary = c.told
		t.check(await until(HZ, func(): return events.has("heap")), "well on the floor")
		t.check(c.rocks.is_empty() and not events.has("rubble"), "no fabricated stones from the spell")
	await Kit.close(self, m)
