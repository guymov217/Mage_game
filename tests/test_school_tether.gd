extends "res://tests/duel_a_kit.gd"
const Line := preload("res://scripts/duel/school_tether.gd")
const Lab := preload("res://scripts/ordan/book/spell_lab.gd")
const Kit := preload("res://tests/duel_c_kit.gd")
const LAB := {"mode":"bot", "party":true, "school_lab":true, "probe":true,
	"clear_lane":true, "round_s":120.0, "final_test_at_s":110.0, "school_symbols":["square"]}


func _lasso(size := 0.23, symbol := "square") -> Stroke:
	return StrokeSynth.new(12).draw({"symbol":symbol, "ending":"tether", "noise":0.0,
		"size":size, "speed":1.2, "events":true})


func _room() -> DuelMatch:
	var m := Kit.start(self, LAB)
	t.check(await Kit.fight(self, m), "school lab open")
	await Kit.steps(self, 48)
	return m


func _event(c: Courtyard, start: Vector3, target: Vector3) -> CastEvent:
	var st := _lasso()
	var read := c.casting.recognizer.recognize(st, {"symbols":["square"]})
	var ctx := CastContext.new()
	ctx.mana = Tuning.f("mana.max")
	ctx.focus = Tuning.f("focus.max")
	var e := CastEvent.new()
	e.spec = Grammar.compose(read, ctx)
	e.result = read
	e.stroke = st
	e.slot = 0
	e.caster = c.wizards[0]
	e.tip = start
	e.lock_point = target
	e.aim_dir = start.direction_to(target)
	t.eq([e.spec.subject, e.spec.form, e.spec.quality], ["earth", "tether", RecognitionResult.Quality.CLEAN], "a clean drawn square and lasso")
	return e


func _fire(c: Courtyard, start: Vector3, target: Vector3) -> void:
	(c.get_node("DuelSpells") as DuelSpells).execute(_event(c, start, target))


func _aim(c: Courtyard, target: Vector3) -> void:
	var cam := c.magister
	for i in 7:
		var v := target - cam.global_position
		cam.yaw = atan2(v.x, v.z)
		cam.pitch = atan2(v.y, Vector2(v.x, v.z).length())
		cam.place(0.0)


func test_draw_aim_and_second_tap_are_one_cast_and_reel_the_target() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	t.check(room.select_target(0), "face wizard")
	await draw(c, _lasso(0.39))
	if t.check(c.casting.charge != null and c.casting.charge.ev.spec.form == "tether", "actual Earth lasso charges"):
		t.check(c.casting.charge.ev.spec.mana_cost > 0.0, "paid")
		await tap(c)
		t.check(line.state == "fly" and line.window == 0.0, "no countdown before latch")
		for i in 145:
			if line.state != "fly":
				break
			await Kit.steps(self, 1)
		var foe: Fighter = c.wizards[1].f
		if t.check(line.state == "waiting" and line.a.fighter == foe and line.window > 1.45, "full window starts on torso contact"):
			var visual := line.fx.nf as TetherFx
			t.check(visual.state == "latched" and visual.a_node == line.a.host and line.peak == 0.0, "visible line is still slack")
			var paid := c.casting.events.size()
			var charges := room.dodge.charges
			await tap(c, L)
			t.check(line.state == "waiting", "opposite hand is not end B")
			await Kit.steps(self, 6)
			_aim(c, Vector3(6.0, 0, 1.1))
			var before := foe.torso.global_position
			await tap(c)
			if t.check(line.state == "tied" and line.b.fighter == null, "floor under reticle is the second anchor"):
				t.eq(room.dodge.charges, charges, "no self pull, no dash fee")
				t.eq(c.casting.events.size(), paid, "same hand tap is not an Echo or a new spell")
				t.check(not c.casting.echo_pending() and not c.casting.has_meta(&"tether_tap"), "tap was consumed once")
				await Kit.steps(self, 135)
				t.check(line.peak > 0.0 and line.peak <= float(line.cfg.pull_n) + 0.001, "spring force has a hard cap")
				var travel := before.z - foe.torso.global_position.z
				t.check(travel > 0.55 and travel < 3.1, "visible bounded pull toward the anchor (%.2f m)" % travel)
	room.queue_free()
	await Kit.steps(self, 3)


func test_timeout_costs_a_dash_and_a_missed_or_broken_anchor_does_not_pull() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 55)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	var wood := room.target_point(1)
	var from: Vector3 = c.wizards[0].tip()
	var count := room.dodge.charges
	_fire(c, from, wood)
	await Kit.steps(self, 60)
	if t.check(line.state == "waiting" and line.a.host == room.screen, "first anchor is real wood"):
		t.eq(room.dodge.charges, count, "free while slack")
		await Kit.steps(self, ceili(line.window * 120.0) + 3)
		if t.check(line.state == "tied" and line.b.fighter == c.wizards[0].f, "default end B is caster (%s, %s, rest %.2f, count %d, charges %d, ok %s)" % [line.state, line.last_reason, line.rest, line.tied_count, room.dodge.charges, room.dodge.can_dash()]):
			t.eq(room.dodge.charges, count - 1, "one charge spent")
			t.eq(room.dodge.refill.size(), 1, "one recharge queued")
			room.screen.struck(wood, 999.0, from.direction_to(wood))
			await Kit.steps(self, 3)
			t.check(line.state == "off" and not c.casting.has_meta(&"tether_tap"), "destroyed anchor stops the line")
	room.queue_free()
	await Kit.steps(self, 3)


func test_no_free_grapple_and_cannot_latch_beyond_reach() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	# Fire along an empty lane below the solid AcademyWard lid.
	_fire(c, Vector3(-7, 6.8, -5.5), Vector3(7, 6.8, 5.5))
	await Kit.steps(self, 185)
	t.check(line.state == "off" and line.last_reason == "range" and line.tied_count == 0, "head expires in clear air (%s, %s, %.2f m)" % [line.state, line.last_reason, line.distance])
	room.dodge.charges = 0
	_fire(c, c.wizards[0].tip(), room.target_point(1))
	await Kit.steps(self, 65)
	if t.check(line.state == "waiting", "anchor without any charges"):
		line.window = 0.01
		await Kit.steps(self, 4)
		t.check(line.state == "off" and line.last_reason == "no_dash" and line.peak == 0.0, "no free self grapple (%s, %s, rest %.2f)" % [line.state, line.last_reason, line.rest])
	room.queue_free()
	await Kit.steps(self, 3)


func test_ward_dodge_and_shared_control_protect_the_other_wizard() -> void:
	var m := await _room()
	var c := m.court
	var foe := m.wizard(1)
	var line := c.get_node("SchoolTether") as Line
	var pane := DuelWard.of(foe)
	var ci: CasterInput = m.inputs[1]
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 3)
	var at := foe.f.torso.global_position
	_fire(c, at + pane.facing() * 2.1, at)
	await Kit.steps(self, 26)
	t.check(line.state == "off" and pane.strikes.size() == 1, "facing Ward catches the hook")
	ci.unpress(1 - ci.wand_hand())
	await Kit.steps(self, 7)
	at = foe.f.torso.global_position
	_fire(c, at + pane.facing() * 2.1, at)
	await Kit.steps(self, 23)
	if t.check(line.state == "waiting" and line.a.fighter == foe.f, "direct hit on body"):
		var anchor := Line.End.new()
		anchor.host = c.floor_body
		anchor.local = c.floor_body.to_local(at + pane.facing() * 2.2 + Vector3.UP * 0.25)
		line._tie(anchor, false)
		if t.check(line.state == "tied", "chain engages"):
			t.check(not RuneTrap.claim_control(foe.f, 0.1), "cannot stack control")
			t.check(DuelDodge.of(foe).dodge(pane.facing()), "opponent still has the dodge action")
			await Kit.steps(self, 2)
			t.check(line.state == "off" and line.last_reason == "dodge", "a medium chain snaps")
			t.check(not RuneTrap.claim_control(foe.f, 0.1), "immunity survives the snap")
			await Kit.steps(self, ceili(120.0 * Tuning.f("defense.cc_immunity_s")) + 5)
			t.check(RuneTrap.claim_control(foe.f, 0.1), "immunity starts at snap, not nominal expiry")
	await Kit.close(self, m)


func test_stone_links_resist_a_light_hit_but_break_on_a_heavy_crossing_and_cover() -> void:
	var room := Lab.open(self, true) as Lab
	await Kit.steps(self, 50)
	var c := room.court
	var line := c.get_node("SchoolTether") as Line
	for attempt in 2:
		_fire(c, Vector3(6, 1.3, 0), Vector3(6, 0, 0))
		await Kit.steps(self, 25)
		if not t.check(line.state == "waiting", "floor accepts the hook"):
			break
		line.window = 0.01
		await Kit.steps(self, 24)
		if not t.check(line.state == "tied", "caster grapple linked before crossing"):
			break
		if attempt == 0:
			for mass in [0.04, 1.0]:
				if line.state != "tied":
					break
				var mid := line.a.at().lerp(line.b.at(), 0.5)
				c.solid.spawn({"pos":mid + Vector3.LEFT * 0.4, "vel":Vector3.RIGHT * 20.0, "g":0.0,
					"form":"bolt", "school":"earth", "kind":"blunt", "mass_kg":mass, "size_m":0.15})
				await Kit.steps(self, 6)
				if mass < 1.0:
					t.check(line.state == "tied", "an 8 J pebble cannot break stone links")
			t.check(line.state == "off" and line.last_reason == "cut", "a 200 J stone breaks the chain")
		else:
			var center := line.a.at().lerp(line.b.at(), 0.5)
			c.add_wood_screen(Vector3(center.x, 0, center.z), 0.0)
			await Kit.steps(self, 5)
			t.check(line.state == "off" and line.last_reason == "cover", "a new obstacle interrupts the pull")
	room.queue_free()
	await Kit.steps(self, 3)


func test_gate_admits_only_single_earth_lassos_offline() -> void:
	var m := await _room()
	var cs := m.court.casting
	var r := cs.recognizer.recognize(_lasso(), {"symbols":["square"]})
	t.check(cs.form_allowed("tether", r) and cs.will_charge(r), "live Earth lasso")
	var water := cs.recognizer.recognize(_lasso(0.23, "wave"), {"symbols":["wave"]})
	t.check(not cs.form_allowed("tether", water), "no water chain")
	r.subject().dots = 1
	t.check(not cs.form_allowed("tether", r), "no copy holds")
	r.subject().dots = 0
	r.subject().polarity = RecognitionResult.Polarity.REVERSED
	t.check(not cs.form_allowed("tether", r), "no Strut")
	r.subject().polarity = RecognitionResult.Polarity.NORMAL
	r.echo = true
	t.check(not cs.form_allowed("tether", r), "no repeated control")
	r.echo = false
	m.opts.ranked = true
	t.check(not cs.form_allowed("tether", r) and Line.attach(m.court) == null, "rated gate")
	m.opts.ranked = false
	m.networked = true
	t.check(not cs.form_allowed("tether", r) and Line.attach(m.court) == null, "network gate")
	m.networked = false
	await Kit.close(self, m)
