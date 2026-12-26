extends "res://tests/duel_a_kit.gd"
## Aligned with test_school_floor: paid, recognized gestures, live player bodies.
const Kit := preload("res://tests/duel_c_kit.gd")
const Ground := preload("res://scripts/duel/ordered_ground.gd")
const Rising := preload("res://scripts/spells/duel_raise.gd")
const AT := Vector3(6, 0, -1.5)


func test_order_scope_and_bounded_budget() -> void:
	var keys := []
	for a: String in GlyphShapes.all_symbols():
		for b: String in GlyphShapes.all_symbols():
			var k := Ground.pattern(GlyphBank.school_of(a), GlyphBank.school_of(b))
			if k != "":
				keys.append(a + "+" + b + "=" + k)
	keys.sort()
	t.eq(keys, ["anchor+omega=counterweight", "omega+anchor=carousel"], "only the deliberate pair")
	var cfg: Dictionary = Tuning.value("lab.ordered_ground")
	var arc := deg_to_rad(float(cfg.arc_deg))
	t.check(cfg.budget_k * (1.0 + cfg.tangent_k * arc) <= 1.0, "integrated orbit fits one budget")
	t.check(cfg.torque_k + cfg.press_k <= 1.0, "maximal limb impulse fits one budget")
	t.check(cfg.turn_s < Tuning.f("defense.cc_immunity_s"), "shorter than immunity")


func test_readable_shapes_and_bounded_pool() -> void:
	var counts := []
	for orbit: bool in [true, false]:
		var art := Ground.Art.new()
		art.setup(orbit, 0.7, Vector3.FORWARD, false)
		art.draw_beat(0.8, -0.1, 0.34)
		counts.append(art.used)
		t.check(art.visible and art.used > 0 and art.used < Ground.Art.CAP, "no clipping in the warning")
		t.eq(art.multimesh.visible_instance_count, art.used, "one batch")
		art.draw_beat(1.0, 0.5, 0.34)
		t.check(not art.visible, "spent field disappears")
		art.free()
	t.check(counts[0] != counts[1], "opposite orders have different sculptures")


func _draw_ground(m: DuelMatch, reverse: bool, form: String, miss: bool) -> Ground:
	var symbols := ["anchor", "omega"] if reverse else ["omega", "anchor"]
	var pen := StrokeSynth.new(643)
	var cs: Caster = m.casters[0]
	m.inputs[0].frame_clock = true
	m.inputs[0].human = false
	m.cams[0].frame_clock = true
	var path: Stroke
	for attempt in 48:
		var sample := pen.draw({"symbols":symbols, "ending":form, "noise":0.0,
			"size":0.23, "speed":1.2, "comma_s":0.60, "events":true})
		var rec := cs.recognizer.recognize(sample, cs.read_opts())
		if rec.ending == form and rec.quality == RecognitionResult.Quality.CLEAN and rec.glyphs.size() == 2 \
				and rec.subject().symbol == symbols[0] and rec.payload().symbol == symbols[1] \
				and rec.subject().polarity == RecognitionResult.Polarity.NORMAL:
			path = sample
			break
	if not t.check(path != null, "recognized pair " + str(symbols) + " " + form):
		return null
	await draw(m.court, path)
	# Stance settling after teleport can move the soles more than 0.6 m.
	# The small Raise has a 0.58 m radius. Aim from the observed feet at
	# release, preserving the real marker size and deterministic misses.
	var mark := AT
	if not miss:
		var feet := RuneTrap.feet_of(m.wizard(1).f)
		if not t.check(feet.size() == 2, "both soles present at release"):
			return null
		mark = ((feet[0] as Vector3) + (feet[1] as Vector3)) * 0.5
		mark.y = AT.y
	if not t.check(cs.charge != null and cs.fire({"point":mark}), "charge then release at the target's feet"):
		return null
	var s := cs.last_event.spec
	t.eq([s.subject, s.payload, s.form], [GlyphBank.school_of(symbols[0]), GlyphBank.school_of(symbols[1]), form], "ordered reading")
	t.check(cs.pool.mana < Tuning.f("mana.max"), "paid cast")
	for child in m.court.get_children():
		if child is RuneTrap and child.caster == m.wizard(0).f and child.school == s.subject:
			return child.ordered
		if child is Rising and child.spec == s:
			return child.ordered
	return null


func _exercise(reverse: bool, form: String, block := "") -> void:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true, "clear_lane":true,
		"round_s":120.0, "final_test_at_s":110.0, "school_symbols":["omega", "anchor"]})
	if not t.check(await Kit.fight(self, m), "the local laboratory opens"):
		await Kit.close(self, m)
		return
	var foe := m.wizard(1).f
	foe.teleport(AT if block != "miss" else AT + Vector3.FORWARD * 2.7, true)
	m.wizard(0).f.teleport(Vector3(6, 0, 3), true)
	await Kit.steps(self, 48)
	var effect := await _draw_ground(m, reverse, form, block == "miss")
	if not t.check(effect != null, "live ordered field " + form + " " + str(reverse)):
		await Kit.close(self, m)
		return
	t.eq(effect.kind, Ground.PRESS if reverse else Ground.TURN, "reading order selects the physical response")
	t.check(not effect.spent and effect.target == null and effect.first_dv.is_zero_approx(), "telegraph precedes response")
	var original := Knockback.rune_ward_check
	if block == "ward":
		Knockback.rune_ward_check = func(f: Fighter) -> float: return 80.0 if f == foe else -INF
	if block == "immune":
		t.check(RuneTrap.claim_control(foe, 0.25), "a separate cast has already claimed control")
	if form == "raise":
		t.eq(effect._on_mark(foe), block != "miss", "feet really inside or clear of the marker at release")
	if block == "ceiling":
		var roof := StaticBody3D.new()
		var slab := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(2.0, 0.10, 2.0)
		slab.shape = box
		roof.add_child(slab)
		roof.collision_layer = VoxelPart.LAYER_WORLD
		m.court.add_child(roof)
		roof.global_position = effect.at + Vector3.UP * 2.32
	var peak := -INF
	var upward := -INF
	var applied_at := -1
	var collided := false
	var caught := false
	var extra_push := false
	var at_rest := foe.torso.global_position.y
	for frame in 164:
		await Kit.steps(self, 1)
		if effect.target == foe:
			if applied_at < 0:
				applied_at = frame
			peak = maxf(peak, foe.torso.global_position.y - at_rest)
			upward = maxf(upward, Knockback.com_velocity(foe).y)
		if is_instance_valid(effect.rise):
			collided = collided or is_instance_valid(effect.rise.column)
		if is_instance_valid(effect.trap):
			var contacts: Array = effect.trap.record.get("bodies", [])
			caught = caught or (contacts.size() == 1 and contacts[0].blows > 0)
			extra_push = extra_push or not effect.trap._spreads.is_empty()
		if frame == 104 and block == "miss":
			t.check(effect.spent, "empty mark resolves on time")
			foe.teleport(AT, true)
	Knockback.rune_ward_check = original
	t.check(not collided, "no invisible telekinesis cover")
	if form == "rune":
		t.check(caught, "one real rune leg contact")
		t.check(not extra_push, "no extra subject push")
	if block != "":
		t.check(effect.target == null and effect.spent_mps == 0.0, block + " prevents the launch")
	else:
		t.check(effect.spent and effect.target == foe and applied_at > 0, "one live enemy, after the tell")
		t.check(effect.spent_mps > 0.0 and effect.spent_mps <= effect.strength + 0.0001, "single shared budget")
		t.check(not RuneTrap.claim_control(foe, 0.1), "still immune to juggling")
		if reverse:
			t.check(effect.first_dv.y < 0.0 and effect.spin > 0.0 and effect.turn_t == 0.0, "downward press and counter-rotation")
		else:
			t.check(effect.first_dv.y > 0.0 and upward > 0.0 and peak > 0.01, "feet actually lift")
			t.check(effect.turn_t > 0.0 and effect.turn_dv.is_zero_approx(), "gravity arc releases")
			t.check(effect.spent_mps > effect.first_dv.length(), "deflection after launch")
		print("   ", form, " ", effect.kind, " frame ", applied_at, " budget ", effect.spent_mps, " height ", peak)
	await Kit.close(self, m)


func test_runes_replace_the_subject_push_after_leg_contact() -> void:
	await _exercise(false, "rune")
	await _exercise(true, "rune")


func test_raises_lift_and_press_instead_of_making_a_platform() -> void:
	await _exercise(false, "raise")
	await _exercise(true, "raise")


func test_ward_and_control_immunity_prevent_relaunch() -> void:
	await _exercise(false, "rune", "ward")
	await _exercise(true, "raise", "immune")


func test_real_cover_and_moving_out_of_the_footprint() -> void:
	await _exercise(true, "raise", "ceiling")
	await _exercise(false, "raise", "miss")
