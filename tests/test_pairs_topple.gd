extends "res://tests/weather_kit.gd"
const ID := "topple"


func test_all_eight_forms() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], "air then gravity")
	await forms_on_a_man([ID])


func test_moving_beast_and_real_coat() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)
	await story_contact(ID)
	await story_contact(ID, true)
	await story_contact(ID, false, "shed", true)


func test_rival_ward_and_friend() -> void:
	await from_the_other_seat([ID])
	await winter_ward(ID)
	await quarry_friends(ID)


func test_bot_alternatives_and_prior_control() -> void:
	await weather_bot(true)
	await guarded_caster(ID, "air+gravity")


func test_a_fall_accelerates_until_lifted() -> void:
	var m := await duel()
	await lane(m, 5.3, 5.0)
	var f := m.wizard(1).f
	var hits := quarry_hits(m, f, "air+gravity")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		var key := f.get_instance_id()
		if t.check(await until(HZ, func(): return notes.has("accelerated")), "acceleration follows the travelling front"):
			var s: Dictionary = c.falling[key]
			t.check(f.state == "down" and c.claims.size() == 1 and notes.tipped == f, "one physical fall")
			t.check(is_equal_approx(s.span, Tuning.f("combo.topple.s")) and float(s.gain) > 0.0 and float(s.v) <= Tuning.f("combo.max_push"), "bounded sideways gravity")
			t.check((s.way as Vector3).dot(Vector3.RIGHT) > 0.91 and Knockback.com_velocity(f).dot(s.way) > 0.09, "down points away from the wand")
			pairs_of(m).touch("levitation", "burst", f.torso.global_position)
			t.check(c.falling.is_empty() and notes.has("lifted"), "levitation ends the acceleration")
			await Kit.steps(self, HZ)
			t.check(not notes.has("crash") and hits.size() == 1 and f.alive, "no delayed imaginary collision")
			check_quarry_cap(hits, budget)
	await Kit.close(self, m)


func test_reserve_spent_only_at_the_supporting_wall() -> void:
	var m := await duel()
	await lane(m, 5.1, 5.0)
	var f := m.wizard(1).f
	var hits := quarry_hits(m, f, "air+gravity")
	var b := weather_obstacle(m.court, foot_of(f) + Vector3(1.17, 1.5, 0.0), Vector3(0.18, 3, 3))
	await Kit.steps(self, 4)
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var budget: float = c.budget
		var threshold: float = c.cfg.safe_mps
		var notes: Dictionary = c.told
		await Kit.steps(self, HZ * 2)
		if t.check(notes.has("crash"), "reported a real wall impact after the fall"):
			t.eq(notes.crash.wall, b, "the collider that arrested the sideward fall")
			t.check(notes.crash.speed >= threshold and notes.crash.speed <= Tuning.f("combo.max_push") + 0.001, "reserved blow scales with actual incoming speed")
			t.check(hits.size() == 2 and hits[1].part == notes.crash.part and f.alive, "one front and one contact on the reported part")
			check_quarry_cap(hits, budget)
	await Kit.close(self, m)


func test_earth_catches_the_moving_front() -> void:
	var m := await duel()
	await lane(m, 6.2, 5.0)
	var f := m.wizard(1).f
	var hits := quarry_hits(m, f, "air+gravity")
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if winter_paid(c, ID, "bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(32, func(): return not c.wind.gusts.is_empty() and c.wind.head(c.wind.gusts[0]) >= 1.35), "a front in transit"):
			var g: Dictionary = c.wind.gusts[0]
			pairs_of(m).touch("earth", "wall", g.from + g.dir * (c.wind.head(g) * 0.82))
			t.check(c.wind.gusts.is_empty() and notes.has("stopped"), "caught at the actual position")
			await Kit.steps(self, HZ)
			t.check(hits.is_empty() and not notes.has("tipped"), "nothing reached the target")
	await Kit.close(self, m)


func test_a_burst_spends_and_slides_resting_debris() -> void:
	var m := await duel()
	# The old line at z=5 parked the pebble almost on the courtyard
	# pillar at (-3,3.5). Move both rigs, keeping the same lateral shot.
	await lane(m, 5.6, 6.98)
	var at := foot_of(m.wizard(0).f) + Vector3.FORWARD * 1.46 + UP * 0.11
	var p: SolidPieces.Piece = m.court.solid.spawn({"mat":"stone_pebble", "school":"earth", "cast":771, "mass_kg":0.4, "size_m":0.11, "pos":at, "vel":Vector3.ZERO})
	p.state = SolidPieces.REST
	p.rest_t = -9.0
	var c := await cast_pair(m, BOOK[ID], "burst", m.wizard(1).f.torso.global_position)
	if winter_paid(c, ID, "burst"):
		var start: Vector3 = c.feet_point() + UP * 0.46
		var angle: float = rad_to_deg(c.flat_aim().angle_to((at - start).slide(UP)))
		print("TOPPLE STONE origin ",start," stone ",at," angle ",angle," clear ",c.sees(start,at)," state ",p.state," receipts ",c.told.keys())
		t.check(c.sees(start,at) and angle>float(c.cfg.fan_deg) and start.distance_to(at)<float(c.cfg.burst_m), "visible side target beyond the gust and inside the radial sweep")
		t.check(p.hits == 1 and c.loose.has(p.id) and c.told.has("skating"), "spent stone caught outside the forward cone")
		await Kit.steps(self, HZ / 2)
		var moved := p.pos - at
		t.check(moved.dot(Vector3.FORWARD) > 0.065 and moved.length() < Tuning.f("combo.max_push"), "actual stone slid out without rearming")
		t.check(p.hits>=1 and p.bounces==0 and p.cast==771,"same spent pebble and no new attack budget")
	await Kit.close(self, m)
