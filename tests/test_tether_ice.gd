extends "res://tests/duel_a_kit.gd"
const Line := preload("res://scripts/duel/school_tether.gd")
const Slate := preload("res://scripts/ordan/book/lab_slate.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")


func _draw_ice(c: Courtyard, line: Line) -> bool:
	await draw(c, Slate.example(Slate.ICE_TETHER), c.caster.wand_hand())
	if not t.check(c.casting.charge != null, "G triangle and lasso charge through the live reader"):
		return false
	var ev: CastEvent = c.casting.charge.ev
	t.eq([ev.spec.subject, ev.spec.form], ["ice", "tether"], "the diagram charges Ice Tether")
	t.check(ev.mana_before > ev.mana_after, "paid on the draw")
	t.check(line.launch(ev, []) == null and line.state == "off", "a held charge cannot launch early")
	return true


func _latch(line: Line) -> bool:
	for i in 145:
		if line.state != "fly":
			break
		await Kit.steps(self, 1)
	return t.check(line.state == "waiting", "hook latches (%s, %s, %.2f m)" % [line.state, line.last_reason, line.distance])


func test_paid_ice_lasso_pins_the_foe_from_the_active_card() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	t.check(room.select_target(0), "face practice wizard")
	if await _draw_ice(c, line):
		await tap(c)
		if await _latch(line):
			var foe: Fighter = c.wizards[1].f
			t.check(line.a.fighter == foe and not line.brace, "normal hook catches the wizard")
			var slate := Slate.new()
			var tip := slate._suggestion(c)
			t.check(tip.get("waiting", false) and tip.get("slot", -1) == Slate.ICE_TETHER, "second click shows Ice")
			slate.free()
			var ev := c.casting.last_event
			t.check(line.launch(ev, []) == null and line.state == "waiting", "no reuse of a paid event")
			t.check(is_equal_approx(float(line.cfg.reel_mps), 3.6), "Ice reels at nine tenths of normal")
			var mana_events := c.casting.events.size()
			var charges := room.dodge.charges
			var cam := c.magister
			for i in 7:
				var v := Vector3(6, 0, 1.1) - cam.global_position
				cam.yaw = atan2(v.x, v.z)
				cam.pitch = atan2(v.y, Vector2(v.x, v.z).length())
				cam.place(0.0)
			var before := foe.torso.global_position
			await tap(c)
			if t.check(line.state == "tied" and line.b.fighter == null, "pin to the visible floor"):
				t.eq([c.casting.events.size(), room.dodge.charges], [mana_events, charges], "no duplicate cost or dash")
				t.check(not RuneTrap.claim_control(foe, 0.1), "shares the control clock")
				await Kit.steps(self, 100)
				var travel := before.z - foe.torso.global_position.z
				t.check(travel > 0.15 and travel < 3.0, "foe follows the hook (%.2f m)" % travel)
	room.queue_free()
	await Kit.steps(self, 3)


func _paving(c: Courtyard, line: Line) -> bool:
	if not await _draw_ice(c, line):
		return false
	if not t.check(c.casting.fire({"point":Vector3(6, 0, 0)}), "release the charge toward the paving"):
		return false
	return await _latch(line)


func test_reeling_frost_rebounds_a_moving_load_once_then_thaws() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	if await _paving(c, line):
		# Controlled second anchor. Gravity and external collisions are off
		# so any outward speed here can only come from the short cord.
		var load_body := RigidBody3D.new()
		load_body.mass = 15.0
		load_body.gravity_scale = 0.0
		load_body.collision_layer = Breakable.LAYER_RUBBLE
		load_body.collision_mask = 0
		var shape := CollisionShape3D.new()
		shape.shape = BoxShape3D.new()
		(shape.shape as BoxShape3D).size = Vector3.ONE * 0.1
		load_body.add_child(shape)
		c.add_child(load_body)
		load_body.global_position = line.a.at() + Vector3.BACK * 1.5 + Vector3.UP * 0.4
		var end := line._anchor(load_body, load_body.global_position, Vector3.FORWARD, Vector3.ZERO)
		line._tie(end, false)
		if t.check(line.state == "tied", "the paid hook takes a mobile anchor"):
			var view := line.fx.nf as TetherFx
			var frames_rigid := 0
			var thawed := false
			var shortest := INF
			var fastest := 0.0
			var outward := 0.0
			for i in 400:
				await Kit.steps(self, 1)
				if line.state != "tied":
					break
				var speed := load_body.linear_velocity.z
				fastest = maxf(fastest, absf(speed))
				if line.rigid:
					if frames_rigid == 0:
						var cuffs := []
						view._frost_cuffs(cuffs)
						t.check(line.fx.has_meta(&"ice_rigid") and cuffs.size() == 24, "three visible crystals")
					frames_rigid += 1
					shortest = minf(shortest, (line.b.at() - line.a.at()).z)
					outward = maxf(outward, speed)
				elif frames_rigid > 0 and not thawed:
					thawed = true
					t.check(not line.fx.has_meta(&"ice_rigid"), "now a leash again, crystals gone")
			t.check(shortest < 1.19 and outward > 0.1, "real rebound (%.2f m, %.2f m/s)" % [shortest, outward])
			t.check(fastest <= float(line.cfg.reel_mps) + 0.01 and line.peak <= float(line.cfg.pull_n) + 0.01,
					"same force and speed caps in both directions")
			t.check(thawed and frames_rigid == roundi(float(line.cfg.rigid_max_s) * 120.0), "one rigid second (%d ticks)" % frames_rigid)
			t.check(line.state == "off" and line.last_reason == "loose" and not line.rigid, "short hold still expires")
	room.queue_free()
	await Kit.steps(self, 3)


func test_crossing_fire_melts_and_heavy_stone_shatters() -> void:
	for counter: String in ["fire", "earth"]:
		var room := Lab.open(self, true) as Lab
		await Kit.steps(self, 50)
		var c := room.court
		var line := c.get_node("SchoolTether") as Line
		if await _paving(c, line):
			var charges := room.dodge.charges
			line.window = 0.01
			await Kit.steps(self, 24)
			if t.check(line.state == "tied" and line.b.fighter == c.wizards[0].f, "timeout ties the caster"):
				t.eq(room.dodge.charges, charges - Tuning.i("tether.grapple_dodge_cost"), "same self grapple fee")
				for i in 2:
					var mid := (line.fx.nf as TetherFx).mid()
					c.solid.spawn({"pos":mid + Vector3.LEFT * 0.4, "vel":Vector3.RIGHT * 20.0, "g":0.0,
						"form":"bolt", "school":"earth" if i == 0 else counter, "size_m":0.15,
						"kind":"stab" if i == 1 and counter == "fire" else "blunt",
						"mass_kg":1.0 if i == 1 and counter == "earth" else 0.04})
					await Kit.steps(self, 6)
					if i == 0 and not t.check(line.state == "tied", "8 J stone cannot break the cord"):
						break
				t.eq(line.last_reason, "melt" if counter == "fire" else "shatter", "8 J Fire or 200 J stone")
		room.queue_free()
		await Kit.steps(self, 3)


func test_ice_tether_is_a_single_local_lasso_only() -> void:
	var m := Kit.start(self, {"mode":"bot", "party":true, "school_lab":true, "probe":true,
		"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["triangle"]})
	t.check(await Kit.fight(self, m), "F2 lab ready")
	var cs := m.court.casting
	var r := cs.recognizer.recognize(Slate.example(Slate.ICE_TETHER), cs.read_opts())
	if t.check(cs.form_allowed("tether", r) and cs.will_charge(r), "F2 accepts the practice stroke"):
		r.echo = true
		t.check(not cs.form_allowed("tether", r), "no repeated control")
		r.echo = false
		r.subject().dots = 1
		t.check(not cs.form_allowed("tether", r), "no copy")
		r.subject().dots = 0
		r.subject().polarity = RecognitionResult.Polarity.REVERSED
		t.check(not cs.form_allowed("tether", r), "Earth still owns Strut")
		r.subject().polarity = RecognitionResult.Polarity.NORMAL
		m.opts.ranked = true
		t.check(not cs.form_allowed("tether", r), "no ranked play")
		m.opts.ranked = false
		m.networked = true
		t.check(not cs.form_allowed("tether", r), "no network play")
		m.networked = false
	await Kit.close(self, m)
