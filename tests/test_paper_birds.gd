extends "res://tests/duel_a_kit.gd"
const Kit := preload("res://tests/duel_c_kit.gd")
const Flight := preload("res://scripts/duel/paper_birds.gd")
const FloorCast := preload("res://scripts/duel/school_floor.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")
const AT := Vector3(6,0,-1.5)


func test_only_two_orders_have_a_paper_flight() -> void:
	var keys := []
	for one: String in GlyphShapes.all_symbols():
		for two: String in GlyphShapes.all_symbols():
			if Flight.accepts(GlyphBank.school_of(one), GlyphBank.school_of(two), 1.0):
				keys.append(one + "+" + two)
	keys.sort()
	t.eq(keys, ["claws+spiral", "spiral+claws"], "only two physical studies")
	t.check(not Flight.accepts("beasts", "air", NAN) and not Flight.accepts("air", "beasts", 0.0), "finite paid power")


func test_warning_and_model_are_a_single_paper_mesh() -> void:
	var counts := []
	for dive: bool in [true, false]:
		var art := Flight.Art.new()
		art.setup(dive, Vector3.FORWARD, 1.1, 0.48, dive)
		art.pose(Vector3.UP * 1.4, 0.75, 0.0, 0.0)
		counts.append(art.facets)
		t.check(art.visible and art.facets > 30 and art.facets < 64, "bounded folded warning")
		t.eq(art.mesh.get_surface_count(), 1, "one surface")
		art.pose(Vector3.UP, 1.0, 1.0, 1.0)
		t.check(not art.visible, "fades out")
		art.free()
	t.check(counts[0] != counts[1], "different wings and footprints")


func _path(m: DuelMatch, symbols: Array, form: String) -> Stroke:
	var cs: Caster = m.casters[0]
	var pen := StrokeSynth.new(643)
	for _i in 48:
		var sample := pen.draw({"symbols":symbols, "ending":form, "noise":0.0, "size":0.23,
			"speed":1.2, "comma_s":0.60, "events":true})
		var rec := cs.recognizer.recognize(sample, cs.read_opts())
		if rec.ending == form and rec.quality == RecognitionResult.Quality.CLEAN and rec.glyphs.size() == 2 \
				and rec.subject().symbol == symbols[0] and rec.payload().symbol == symbols[1] \
				and rec.subject().polarity == RecognitionResult.Polarity.NORMAL:
			return sample
	return null


func _obstacle(m: DuelMatch, bird: Flight) -> void:
	var wall := StaticBody3D.new()
	var slab := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.10, 2.0) if bird.crane else Vector3(2.0, 1.8, 0.1)
	slab.shape = box
	wall.add_child(slab)
	wall.collision_layer = VoxelPart.LAYER_WORLD
	m.court.add_child(wall)
	wall.global_position = bird.at + (Vector3.UP * 2.55 if bird.crane else Vector3.UP * 0.9 - bird.axis * 1.1)
	if not bird.crane:
		wall.global_basis = Basis.looking_at(bird.axis)


func _exercise(dive: bool, block := "") -> void:
	var symbols := ["claws", "spiral"] if dive else ["spiral", "claws"]
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
		"round_s":120.0, "final_test_at_s":110.0, "school_symbols":symbols})
	if not t.check(await Kit.fight(self, m), "local lab"):
		await Kit.close(self, m)
		return
	var f := m.wizard(1).f
	f.teleport(AT, true)
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	await Kit.steps(self, 48)
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	var cs: Caster = m.casters[0]
	var path := _path(m, symbols, "raise")
	if not t.check(path != null, "clean two-glyph Raise " + str(symbols)):
		await Kit.close(self, m)
		return
	await draw(m.court, path)
	var feet := RuneTrap.feet_of(f)
	var at := ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
	at.y = 0.0
	if block == "miss":
		at.x += 2.6
	var hat: RigidBody3D
	if block == "hat":
		var worn := m.wizard(0).hat
		worn.fly()
		hat = worn.body_
		if not t.check(is_instance_valid(hat), "real detached hat"):
			await Kit.close(self, m)
			return
		hat.global_basis = Basis.IDENTITY
		hat.global_position = at + Vector3.UP * 0.09
		hat.angular_velocity = Vector3.ZERO
		hat.linear_velocity = Vector3.ZERO
		hat.sleeping = true
	if not t.check(cs.charge != null and cs.fire({"point":at}), "manual aim and paid release"):
		await Kit.close(self, m)
		return
	var spell := cs.last_event.spec
	t.eq([spell.subject, spell.payload, spell.form], [GlyphBank.school_of(symbols[0]), GlyphBank.school_of(symbols[1]), "raise"], "real order")
	t.check(cs.pool.mana < Tuning.f("mana.max"), "paid spell")
	var field: FloorCast
	for node in m.court.get_children():
		if node is Rising and node.spec == spell:
			field = node.coupling
	if not t.check(field != null and field.replaces and field.bird != null, "flight owns the live Raise"):
		await Kit.close(self, m)
		return
	var bird := field.bird
	t.eq(bird.crane, dive, "order selects silhouette")
	t.check(not field.spent and bird.applied.is_zero_approx(), "no early hit")
	var ward := Knockback.rune_ward_check
	if block == "cover":
		_obstacle(m, bird)
	elif block == "ward":
		Knockback.rune_ward_check = func(who: Fighter) -> float: return 80.0 if who == f else -INF
	elif block == "immune":
		t.check(RuneTrap.claim_control(f, 0.25), "another cast already claimed control")
	var first_tick := -1
	var first_motion := Vector3.ZERO
	var baseline := f.torso.global_position.y
	var peak := 0.0
	var hat_speed := 0.0
	var extra := false
	var hidden_column := false
	for tick in 210:
		await Kit.steps(self, 1)
		if is_instance_valid(field.rise):
			hidden_column = hidden_column or is_instance_valid(field.rise.column)
		if not bird.applied.is_zero_approx() and first_tick < 0:
			first_tick = tick
			first_motion = bird.applied
		if first_tick >= 0:
			peak = maxf(peak, f.torso.global_position.y - baseline)
		if is_instance_valid(hat):
			hat_speed = maxf(hat_speed, hat.linear_velocity.dot(bird.axis))
		extra = extra or not field.lab.contact.pending.is_empty() or bird.applied != first_motion
	Knockback.rune_ward_check = ward
	t.check(field.spent and not hidden_column and not extra, "no native updraft, stand-in cover or second contact")
	if block == "cover":
		t.check(bird.blocked, "solid geometry ends the pass")
	if block in ["cover", "ward", "immune", "miss"]:
		t.check(first_tick < 0, block + " prevents the launch")
	else:
		t.check(first_tick > 0 and bird.applied.dot(bird.axis) > 0.0, "downwind impulse after warning")
		t.check(bird.applied.length() <= bird.budget + 0.0001, "one bounded impulse")
		t.check(not RuneTrap.claim_control(f, 0.1), "real immunity prevents juggling")
		if dive:
			t.check(bird.applied.y < 0.0, "crane presses down")
		else:
			t.check(bird.applied.y > 0.0 and peak > 0.01, "gull lifts living torso")
		if block == "hat":
			t.check(bird.lifted_hat and hat_speed > 0.05, "existing loose hat skips downwind")
	print("   ", symbols, " ", block, " tick ", first_tick, " dv ", bird.applied, " rise ", peak, " hat ", hat_speed)
	await Kit.close(self, m)


func test_live_raises_crane_down_gull_up() -> void:
	await _exercise(true)
	await _exercise(false)


func test_roof_and_cross_wall_actually_stop_the_flight() -> void:
	await _exercise(true, "cover")
	await _exercise(false, "cover")


func test_ward_immunity_and_side_exit() -> void:
	await _exercise(true, "ward")
	await _exercise(false, "immune")
	await _exercise(false, "miss")


func test_gull_carries_a_previously_dropped_hat() -> void:
	await _exercise(false, "hat")
