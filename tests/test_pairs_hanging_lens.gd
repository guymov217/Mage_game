extends "res://tests/size_wind_kit.gd"
const ID := "hanging_lens"
const ORDER := "levitation+size"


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
	await gauge_bot(ORDER)
	await friendly_flue(ID, ORDER)


func _seed(m: DuelMatch, who: Fighter, pos: Vector3, d: Vector3) -> SolidPieces.Piece:
	return m.court.solid.spawn({"school":"earth","mat":"stone_pebble","form":"bolt","cast":584 + who.slot,
		"size_m":0.078,"thick_m":0.064,"mass_kg":0.32,"g":0.0,"vel":d * 13.4,"pos":pos,
		"caster":who,"can_sever":false,"cubes":[VoxelShape.cube(Vector3.ZERO, 0.068, Color.WHITE, 0.31)]})


func test_a_real_shot_threads_three_parked_lenses_from_either_side() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[ID], "burst", m.wizard(1).f.torso.global_position + UP * 0.67)
	if windy_paid(c, ID, "burst") and t.check(await until(HZ, func(): return c.gates.size() == 3 and c.gates.all(func(q): return q.mode == "park")), "the three stops are live"):
		var a: Vector3 = c.gates[0].at
		var b: Vector3 = c.gates[2].at
		var n := a.direction_to(b)
		t.check(a.distance_to(b) > 2.4, "separate apertures")
		for i in 2:
			var start := a - n * 0.48 if i == 0 else b + n * 0.48
			var dir := n if i == 0 else -n
			var who := m.wizard(i).f
			var piece := _seed(m, who, start, dir)
			var half := piece.half
			var rad := piece.radius
			var cube := float(piece.cubes[0][1])
			if t.check(await until(HZ, func(): return float(piece.get_meta(&"lens_factor",1.0)) >= Tuning.f("size.max_scale") - 0.001), "the actual sweep reached all three"):
				t.check(piece.caster == who and piece.in_flight() and piece.hits == 0 and piece.cast == 584 + i, "same unspent shot, same owner")
				t.check(piece.radius > rad and is_equal_approx(piece.draw_s,2.0) and piece.half.is_equal_approx(half * 2.0), "both visible matter and collision grow")
				t.check(is_equal_approx(piece.mass_kg, 0.32 * Tuning.f("size.max_mass_mult")) and is_equal_approx(piece.cubes[0][1], cube), "bounded mass without editing shared cells")
				t.check(is_equal_approx(piece.vel.length(),13.4), "the lens never accelerates the shot")
			piece.state = SolidPieces.GONE
		var miss := _seed(m,m.wizard(0).f,a - n * 0.34 + n.cross(UP).normalized() * 1.35,n)
		await Kit.steps(self, 12)
		t.check(not miss.has_meta(&"lens_factor") and is_equal_approx(miss.mass_kg,0.32), "aim beside the discs")
		miss.state = SolidPieces.GONE
	await Kit.close(self,m)


func test_paid_waxing_keeps_its_size_counter_across_a_live_lens() -> void:
	var m := await duel()
	await lane(m, 8.4, 5.0)
	var lens := await cast_pair(m, BOOK[ID], "burst", m.wizard(1).f.torso.global_position)
	if not windy_paid(lens, ID, "burst") or not t.check(await until(HZ, func(): return is_instance_valid(lens) and lens.gates.size() == 3 and lens.gates.all(func(q): return q.mode == "park")), "live apertures"):
		await Kit.close(self,m)
		return
	var edge := await rival_casts(m, BOOK["waxing"])
	if not windy_paid(edge, "waxing", "bolt") or not t.check(is_instance_valid(lens) and lens.gates.size() == 3 and edge.thrown.size() == 1, "opposing shot during the opening"):
		await Kit.close(self,m)
		return
	var p: SolidPieces.Piece = edge.thrown[0]
	var motion := p.vel.normalized() * 6.0
	var cut: Dictionary = lens.cross_piece(p,motion)
	if not t.check(not cut.is_empty() and p.caster == m.wizard(1).f, "the real opposing trajectory would cross an aperture"):
		await Kit.close(self,m)
		return
	var at: Vector3 = cut.at
	var speed := p.vel.length()
	var dir := p.vel.normalized()
	# Only the counter contact is supplied. The lens, projectile, and sweep are live.
	pairs_of(m).touch("size","bolt",p.pos)
	var native: Dictionary = p.get_meta(&"waxing_lens")
	var rad := p.radius
	var kg := p.mass_kg
	t.check(p.has_meta(&"ord_pinched") and is_equal_approx(native.k,Tuning.f("size.min_scale")) and lens.gates.size() == 3, "Size contracted the blade alone")
	t.check(lens.cross_piece(p,motion).is_empty(), "the locked blade cannot offer a cut")
	t.check(not lens.intercept(p,cut), "a crossing queried before the counter is stale")
	t.check(await until(HZ,func(): return p.in_flight() and (p.pos - at).dot(dir) > 0.1), "the blade really passed the plane")
	t.check(is_instance_valid(lens) and lens.gates.size() == 3 and not lens.told.has("refracted") and not p.has_meta(&"lens_factor") and not p.has_meta(cut.key), "no phantom stop or flash")
	t.check(is_equal_approx(p.vel.length(),speed) and is_equal_approx(p.radius,rad) and is_equal_approx(p.mass_kg,kg) and is_equal_approx(native.k,Tuning.f("size.min_scale")), "same speed, reduced hull and mass all the way through")
	await Kit.close(self,m)


func test_reverse_shrinks_the_recipient_and_the_returning_shot_then_size_cancels() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 6.41, 5.0)
	var f := m.wizard(1).f
	var mass := Knockback.body_mass(f)
	var hits := gravity_hits(m, f, ORDER)
	var c := await small_cast(m, ID, f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(await until(2 * HZ,func(): return not hits.is_empty()), "a real size contact"):
		var marks: Dictionary = c.told
		t.check(float(marks.scale_hit) < 1.0 and Knockback.body_mass(f) < mass, "a temporarily lighter rival")
		if t.check(c.gates.size() == 1 and c.gates[0].mode == "park", "the contacted orb stayed behind"):
			var gate: Dictionary = c.gates[0]
			var a: Vector3 = gate.at
			var n: Vector3 = gate.n
			var side := n.cross(UP).normalized() * 0.62
			var p := _seed(m, f, a + n * 0.21 + side, -n)
			t.check(await until(12,func(): return p.has_meta(&"lens_factor")), "the rival can use this same aperture")
			t.check(p.draw_s < 1.0 and p.half.x < 0.034 and p.mass_kg < 0.32, "a smaller return shot")
			p.state = SolidPieces.GONE
			pairs_of(m).touch("size", "bolt", a)
			t.check(c.gates.is_empty() and marks.has("cancelled_lens"), "counter clears the opening immediately")
			pairs_of(m).touch("size", "bolt", f.torso.global_position)
			t.check(is_equal_approx(Knockback.body_mass(f), mass) and hits.size() == 1, "one hit and no leftover mass")
	await Kit.close(self,m)


func test_gravity_drops_a_live_lens_and_excludes_new_shots() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 7.3, 5.0)
	var c := await cast_pair(m, BOOK[ID], "bolt", m.wizard(1).f.torso.global_position)
	if windy_paid(c, ID, "bolt") and t.check(c.gates.size() == 1, "a travelling orb"):
		var gate: Dictionary = c.gates[0]
		var a: Vector3 = gate.at
		var n: Vector3 = gate.n
		pairs_of(m).touch("gravity","bolt",a)
		t.check(gate.mode == "fall", "gravity interrupts flight")
		var p := _seed(m,m.wizard(0).f,a - n * 0.12,n)
		await Kit.steps(self, 6)
		t.check(gate.at.y < a.y and not p.has_meta(&"lens_factor"), "a falling lens cannot lend size")
		p.state = SolidPieces.GONE
		await Kit.steps(self,HZ)
		t.check(not is_instance_valid(c) or c.gates.is_empty(), "no suspended ghost")
	await Kit.close(self,m)


func test_cover_in_the_same_step_beats_the_lens() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m, 8.4, 5.0)
	var c := await cast_pair(m, BOOK[ID], "burst", m.wizard(1).f.torso.global_position + UP * 0.67)
	if windy_paid(c, ID, "burst") and t.check(await until(HZ, func(): return c.gates.size() == 3 and c.gates.all(func(q): return q.mode == "park")), "the three apertures are open"):
		var first: Dictionary = c.gates[0]
		var a: Vector3 = first.at
		var n: Vector3 = first.n
		# Insert real world cover after the aperture has opened.
		var obstacle := StaticBody3D.new()
		obstacle.collision_layer = VoxelPart.LAYER_WORLD
		obstacle.collision_mask = 0
		var face := CollisionShape3D.new()
		var block := BoxShape3D.new()
		block.size = Vector3.ONE * 0.17
		face.shape = block
		obstacle.add_child(face)
		m.court.add_child(obstacle)
		obstacle.global_position = a - n * 0.28
		await Kit.steps(self, 3)
		var p := _seed(m, m.wizard(0).f, a - n * 0.52, n)
		p.vel = n * float(HZ) * 0.78
		t.check(not c.cross_piece(p, p.vel / float(HZ)).is_empty(), "the unobstructed segment would cross the aperture")
		t.check(await until(6, func(): return p.contacts > 0), "the shot struck cover")
		t.check(not p.has_meta(&"lens_factor") and is_equal_approx(p.draw_s, 1.0), "nearer cover prevented any change of size")
		obstacle.queue_free()
	await Kit.close(self, m)
