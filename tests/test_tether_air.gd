extends "res://tests/duel_a_kit.gd"
const Line := preload("res://scripts/duel/school_tether.gd")
const Draft := preload("res://scripts/duel/air_draft.gd")
const Demo := preload("res://scripts/ordan/book/lab_slate.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const Mix := preload("res://scripts/spells/spell_mix.gd")


func _aim(c: Courtyard, target: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var v := target - cam.global_position
		cam.yaw = atan2(v.x, v.z)
		cam.pitch = atan2(v.y, Vector2(v.x, v.z).length())
		cam.place(0.0)


func _scrap(c: Courtyard, at: Vector3, kg: float) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = 0
	p.gravity_scale = 0.0
	p.mass = kg
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.05
	cs.shape = box
	p.add_child(cs)
	c.add_child(p)
	p.global_position = at
	Breakable.pieces.append(p)
	return p


func test_paid_air_guide_reels_a_target_carries_pages_and_opens_a_sight_line() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	t.check(room.select_target(0), "face wizard")
	await draw(c, Demo.example(Demo.AIR_TETHER))
	if t.check(c.casting.charge != null and c.casting.charge.ev.spec.form == "tether", "G spiral lasso charges"):
		t.check(c.casting.charge.ev.spec.mana_cost > 0.0, "paid")
		await tap(c)
		for i in 145:
			if line.state != "fly":
				break
			await Kit.steps(self, 1)
		var foe: Fighter = c.wizards[1].f
		if t.check(line.state == "waiting" and line.a.fighter == foe and line.window > 1.45, "window opens at contact"):
			t.eq([line.spec.subject, line.head.school, (line.fx.nf as TetherFx).school], ["air","air","air"], "guide, physical head and visible spirals agree")
			t.check(is_equal_approx(float(line.cfg.reel_mps), 6.0) and not line.brace, "fast reel")
			var paid := c.casting.events.size()
			var charges := room.dodge.charges
			await Kit.steps(self, 6)
			_aim(c, Vector3(6.0, 0, 1.1))
			var before := foe.torso.global_position
			await tap(c)
			if t.check(line.state == "tied" and line.b.fighter == null, "tap visible floor"):
				t.eq([room.dodge.charges, c.casting.events.size()], [charges, paid], "one paid cast without grapple fee")
				var mid := line.a.at().lerp(line.b.at(), 0.5)
				var axis := line.a.at().direction_to(line.b.at())
				var page := _scrap(c, mid, 0.8)
				var brick := _scrap(c, mid + Vector3.LEFT * 0.12, 2.0)   # (clear of the way the struck limb swings: a brick in the line is cover)
				c.matter.surface._cloud(c.matter, 91001, mid)
				c.matter.surface._cloud(c.matter, 91002, mid + Vector3.LEFT * 4.0)
				t.check(c.matter.obscures(mid - axis, mid + axis), "steam hid this lane")
				await Kit.steps(self, 42)
				t.check(not c.matter.obscures(mid - axis, mid + axis), "reeling opens the lane")
				t.check(c.matter.clouds.size() == 1 and c.matter.clouds[0].id == 91002, "distant steam remains")
				var speed := page.linear_velocity.dot(axis)
				t.check(speed > 0.1 and speed <= 6.01 and brick.linear_velocity.is_zero_approx(), "only the page rides the stream (%.2f m/s)" % speed)
				await Kit.steps(self, 42)
				t.check(line.peak > 0.0 and line.peak <= float(line.cfg.pull_n) + 0.001, "bounded force")
				var travel := before.z - foe.torso.global_position.z
				t.check(travel > 0.08 and travel < 3.1, "target moves toward second anchor (%.2f m)" % travel)
	room.queue_free()
	await Kit.steps(self, 3)


func test_air_grapple_passes_a_hard_crossing_but_cover_breaks_it() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	await draw(c, Demo.example(Demo.AIR_TETHER))
	# The first case exercises both player clicks. Here lock the release
	# itself to a known patch of floor, independent of the shoulder camera.
	t.check(c.casting.fire({"point":Vector3(6, 0, 0)}), "paid release at floor")
	for i in 125:
		if line.state != "fly":
			break
		await Kit.steps(self, 1)
	# floor_body is the buried bedrock. Only the intact, exposed
	# courtyard flagstones from Masonry's floor list are targets here.
	var tile := line.a.host as Breakable if line.a != null else null
	if t.check(line.state == "waiting" and tile != null and c.ids("floor").has(tile.node),
			"head catches paving (%s, %s, %.2f m)" % [line.state, line.last_reason, line.distance]):
		var charges := room.dodge.charges
		line.window = 0.01
		await Kit.steps(self, 24)
		if t.check(line.state == "tied" and line.b.fighter == c.wizards[0].f, "timeout ties caster"):
			t.eq(room.dodge.charges, charges - Tuning.i("tether.grapple_dodge_cost"), "same fee as stone")
			var mid := line.a.at().lerp(line.b.at(), 0.5)
			c.solid.spawn({"pos":mid + Vector3.LEFT * 0.4, "vel":Vector3.RIGHT * 20.0, "g":0.0,
				"form":"bolt", "school":"earth", "kind":"blunt", "mass_kg":1.0, "size_m":0.15})
			await Kit.steps(self, 6)
			if t.check(line.state == "tied", "the 200 J hit that breaks Earth passes through Air"):
				c.add_wood_screen(Vector3(mid.x, 0, mid.z), 0.0)
				await Kit.steps(self, 5)
				t.check(line.state == "off" and line.last_reason == "cover", "a wall stops the draft")
	room.queue_free()
	await Kit.steps(self, 3)


func test_draft_intersects_rising_mixed_steam_away_from_endpoints() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 12)
	var c := room.court
	var mix := Mix.new()
	c.get_node("DuelSpells").add_child(mix)
	mix.set_physics_process(false)
	mix.set_process(false)
	mix.cfg = Tuning.value("combo.duel")
	mix.kind = "steam_lane"
	var lane := mix._add(Vector3.LEFT * 3, Vector3.RIGHT * 3, "corridor", 0.2, 6.0, 0.0, null)
	mix.age = float(mix.cfg.steam_rise_delay_s) + 0.6 / float(mix.cfg.steam_bottom_mps)
	var from := Vector3.FORWARD * 2
	var to := Vector3.BACK * 2
	var rise := Vector3.UP * 0.6
	Draft.clear(c, from, to, 0.1)
	t.check(mix.obscures(from + rise, to + rise), "a low draft misses risen steam")
	Draft.clear(c, from + rise, to + rise, 0.1)
	t.check(not mix.obscures(from + rise, to + rise) and lane["until"] == mix.age, "crossing at height clears the actual obscurer")
	mix.kind = "blizzard"
	var snow := mix._add(Vector3.LEFT, Vector3.RIGHT, "cloud", 0.5, 3.0, 0.0, null)
	Draft.clear(c, from, to, 0.1)
	t.check(float(snow["until"]) > mix.age, "Tether does not clear snow")
	Draft.clear(c, Vector3.ZERO, Vector3.ZERO, 0.1, true)
	t.eq(snow["until"], mix.age, "Air Mark retains its powder counter")
	room.queue_free()
	await Kit.steps(self, 3)


func test_local_only_one_normal_air_cord() -> void:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["spiral"]})
	t.check(await Kit.fight(self, m), "lab ready")
	var cs := m.court.casting
	var r := cs.recognizer.recognize(Demo.example(Demo.AIR_TETHER), {"symbols":["spiral"]})
	if t.check(cs.form_allowed("tether", r) and cs.will_charge(r), "normal Air is admitted"):
		r.subject().polarity = RecognitionResult.Polarity.REVERSED
		t.check(not cs.form_allowed("tether", r), "no reverse")
		r.subject().polarity = RecognitionResult.Polarity.NORMAL
		r.subject().dots = 1
		t.check(not cs.form_allowed("tether", r), "no extra cords")
		r.subject().dots = 0
		r.echo = true
		t.check(not cs.form_allowed("tether", r), "no repeat")
		r.echo = false
		m.opts.ranked = true
		t.check(not cs.form_allowed("tether", r), "no ranked Air Tether")
		m.opts.ranked = false
		m.networked = true
		t.check(not cs.form_allowed("tether", r), "no network Air Tether")
		m.networked = false
	await Kit.close(self, m)
