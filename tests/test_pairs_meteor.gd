extends "res://tests/gravity_kit.gd"
const ID := "meteor"
const ORDER := "gravity+earth"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await gravity_bot(ORDER)


func test_warning_and_sky_counters() -> void:
	await gravity_warning(ID, ORDER)


func test_loose_stone_keeps_its_identity_and_takes_gust_once() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
	var c := await cast_pair(m, BOOK[ID], "bolt", mid)
	if windy_paid(c, ID, "bolt"):
		var marks: Dictionary = c.told
		var prior := Debris._lying_n()
		if t.check(await until(HZ, func(): return marks.has("rubble")), "real crater debris"):
			var p: Breakable.Piece = marks.rubble
			t.check(is_instance_valid(p) and p in Breakable.pieces and p.is_in_group(&"ammo") and p.collision_layer == Breakable.LAYER_RUBBLE, "solid and retrievable")
			t.check(Debris._lying_n() > prior and Debris._lying_n() <= Tuning.i("duel.loose_pieces_cap"), "accounted against normal limit")
			pairs_of(m).touch("air", "bolt", p.global_position - Vector3.RIGHT * 0.16)
			t.check(c.scattered.has(p.get_instance_id()) and p.linear_velocity.x > 0.1, "gust scatters the stone")
			var v := p.linear_velocity
			pairs_of(m).touch("air", "bolt", p.global_position + Vector3.RIGHT * 0.16)
			t.check(v.is_equal_approx(p.linear_velocity), "the same chip cannot build up speed")
	await Kit.close(self, m)


func test_wall_and_pillar_stay_as_cover_on_both_sides() -> void:
	for form: String in ["wall", "raise"]:
		var m := await lab_match(BOOK[ID])
		await lane(m, 8.2, 5.0)
		var mid := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f), 0.5)
		var c := await cast_pair(m, BOOK[ID], form, mid)
		if windy_paid(c, ID, form):
			var marks: Dictionary = c.told
			if t.check(await until(HZ, func(): return marks.has("built")), "actual solid " + form):
				var p: Breakable.Piece = marks.built
				await Kit.steps(self, 4)
				var offset: Vector3 = c.flat_aim()
				var start := p.global_position - offset
				var end := p.global_position + offset
				t.check(not c.sees(start, end) and not c.sees(end, start), "sight blocked in either direction")
				var shape := p.get_child(0) as CollisionShape3D
				var h := (shape.shape as BoxShape3D).size.y
				t.check(h > 1.5 if form == "raise" else h < 1.1, "distinct heights")
				c.retire()
				t.check(is_instance_valid(p) and p.is_in_group(&"ammo") and not c.sees(start, end), "cover survives its field")
		await Kit.close(self, m)
