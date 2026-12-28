extends "res://tests/gravity_kit.gd"
const ID := "crease"
const ORDER := "blades+gravity"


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



func test_a_missed_edge_pulls_only_across_and_can_be_left() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m, f, ORDER)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(f), 0.64)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("ridge")), "actual floor contact"):
			var q: Dictionary = c.lines[0]
			var centre: Vector3 = q.a.lerp(q.b, 0.61)
			var side: Vector3 = q.side
			f.teleport(centre + side * 0.53, true)
			if t.check(await until(HZ / 2, func(): return marks.get("caught") == f.get_instance_id()), "first crossing"):
				await Kit.steps(self, HZ / 5)
				var delta := (f.torso.global_position - centre).slide(UP)
				t.check(delta.dot(side) < 0.49 and delta.slide(side).length() < 0.24, "pull is normal to the seam")
				pairs_of(m).touch("levitation", "bolt", f.torso.global_position)
				t.check(marks.has("released") and c.drawing_in.is_empty(), "lifting off breaks the grip")
				f.teleport(centre - side * 0.46, true)
				await Kit.steps(self, HZ / 3)
				t.check(c.drawing_in.is_empty() and hits.is_empty(), "no repeat lease or extra cutting damage")
	await Kit.close(self, m)


func test_loose_cover_physically_slides_to_a_finite_ridge() -> void:
	var m := await duel()
	await lane(m, 8.6, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ, func(): return marks.has("pressure") and marks.has("ridge")), "body strike leaves the seam"):
			var q: Dictionary = c.lines[0]
			var centre: Vector3 = q.a.lerp(q.b, 0.5)
			var side: Vector3 = q.side
			var p := hour_stone(m, centre + side * 0.61 + UP * 0.14)
			var outside := hour_stone(m, centre - side * 1.19 + UP * 0.14)
			if t.check(await until(HZ / 2, func(): return marks.get("stone") == p), "only close rubble adopted"):
				t.check(p.has_meta(&"hour_debris") and not p.is_in_group(&"ammo"), "exclusive pickup")
				if t.check(await until(HZ * 2, func(): return marks.get("settled") == p), "stone settles"):
					t.check(absf((p.global_position - centre).dot(side)) < 0.16, "physical cover at the line")
					t.check(p.is_in_group(&"ammo") and not p.has_meta(&"hour_debris") and p.collision_layer == Breakable.LAYER_RUBBLE, "cover is immediately usable")
					t.check(outside.freeze and outside.is_in_group(&"ammo") and not outside.has_meta(&"hour_debris"), "outside the width")
	await Kit.close(self, m)


func test_crease_arms_the_cut_and_pull_together() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK.crease, "wall", foot_of(f))
	if windy_paid(c, "crease", "wall") and t.check(_story_receipt(c, "crease", "wall") and not c.posts.is_empty(), "paid barricade"):
		var notes: Dictionary = c.told
		var wait := floori(float(HZ) * (float(c.cfg.arm_s) - float(c.age)) * 0.5)
		if t.check(wait > 2, "the warning is still visible"):
			await Kit.steps(self, wait)
			var art := []
			c.paint(art)
			t.check(c.flat_gap(f, c.posts[c.posts.size() >> 1]) <= float(c.cfg.wall_half_m), "exposed in the curtain")
			t.check(not art.is_empty() and c.age < float(c.cfg.arm_s) and c.struck.is_empty() and c.lines.is_empty(), "no early slice or ridge")
			t.check(not notes.has("pressure") and not notes.has("caught") and not notes.has("stone"), "no early pull or cargo")
			t.check(await until(HZ, func(): return notes.has("ridge") and notes.get("pressure") == f.get_instance_id()), "cut and pull use the same live warning")
			t.check(c.age >= float(c.cfg.arm_s) and c.struck.has(f.get_instance_id()), "real contact on the exposed rival")
	await Kit.close(self, m)
