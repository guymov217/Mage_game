extends "res://tests/duel_a_kit.gd"
## Draw-then-aim, the aim (docs/DESIGN.md "צייר, ואז כוון" 3-5; docs/style/hud_hub.md A4; docs/tech/duel_core.md package A
## items 3-5): the camera turns freely once the glyph is released; the spell goes to the crosshair's point at the fire;
## an arc is decided at the draw; a held Beam follows the crosshair no faster than aim.beam_follow_deg_s and ends when its
## button comes up (fired by itself: after aim.autofire_beam_s); the reticle shows the charged form with its fuse; the
## world ghosts show where a Wall will stand (and which wall falls for a third) and where a Rune will REALLY be carved
## (back from a ledge, and which waiting rune goes out). Strokes DRAWN through the virtual controller.


func _view(c: Courtyard) -> ChargeView:
	return c.casting.charge.view as ChargeView if c.casting.charge != null else null


func test_the_camera_is_free_after_the_release_and_the_spell_goes_to_the_crosshair_then() -> void:
	var c := court(true, true)
	await frames(60)
	var cs := c.casting
	var cam := c.magister
	var got: Array = []
	var at_fire := {}
	cs.cast.connect(func(ev: CastEvent) -> void:
		got.append(ev)
		at_fire["p"] = cam.aim_hit().point)
	c.caster.press(R)
	await frames(1)
	t.check(cam.frozen, "drawing: the camera is frozen")
	c.caster.cancel("button")
	await frames(30)
	await charge_bolt(c)
	t.check(cs.charge != null and not cam.frozen, "charged: the camera is free")
	var yaw0 := cam.yaw
	c.caster.look(turn_px(-40.0) + Vector2(0.0, 30.0))
	await frames(2)
	t.check(absf(angle_difference(yaw0, cam.yaw)) > deg_to_rad(30.0), "the mouse turns it while the spell waits")
	t.check(c.wizards[0].aim_point is Vector3 and (c.wizards[0].aim_point as Vector3).distance_to(cam.aim_hit().point) < 0.5, "the wand arm follows the crosshair")
	await tap(c)
	if t.check(got.size() == 1, "fired"):
		var ev: CastEvent = got[0]
		t.check(ev.lock_point.distance_to(at_fire.p) < 0.05, "it goes to the crosshair's point at the fire")
		t.check(ev.aim_dir.dot((ev.lock_point - ev.tip).normalized()) > 0.999, "along the line from the tip to it")
	await frames(40)
	# the arc is decided while drawing ("שחרור מעל הכוונת יוצר קשת")
	await charge_bolt(c, "bolt", {"arc": true})
	var v := _view(c)
	t.check(cs.charge != null and cs.charge.ev.spec.arc, "released above the crosshair: an arc")
	await frames(2)
	t.eq(v.ghost_kind if v != null else "", "arc", "an arc's ghost: its dotted path and landing ring")
	await tap(c)
	await frames(40)
	# (the pen starts on the crosshair, so a glyph that ends above where it began is an arc: a C ends level with its start)
	cs.pool.mana = Tuning.f("mana.max")
	await draw(c, stroke("C", "bolt"))
	await frames(2)
	v = _view(c)
	t.check(cs.charge != null and not cs.charge.ev.spec.arc and v != null and v.ghost_kind == "", "a straight Bolt: no ghost")
	await tap(c)
	done(c)


func test_a_held_beam_follows_at_most_its_turn_rate_and_ends_when_let_go() -> void:
	var c := court()
	await frames(60)
	var cs := c.casting
	var got: Array = []
	cs.cast.connect(func(ev: CastEvent) -> void: got.append(ev))
	await charge_bolt(c, "beam")
	t.check(cs.charge != null and cs.charge.form == "beam", "a Beam waits charged")
	c.caster.press(R)   # fired, the button held
	await frames(1)
	if not t.check(got.size() == 1 and cs.beam_state().size() > 0, "fired: it streams"):
		done(c)
		return
	var ev: CastEvent = got[0]
	t.check(ev.held_fn.is_valid() and ev.aim_fn.is_valid() and bool(ev.held_fn.call()), "held_fn: the button is held")
	c.caster.look(turn_px(90.0))
	var room := Tuning.f("aim.beam_follow_deg_s") / 120.0
	var prev: Vector3 = cs.beam_state().dir
	var worst := 0.0
	var turned := 0.0
	for k in 120:
		await frames(1)
		if cs.beam_state().is_empty():
			break
		var d: Vector3 = cs.beam_state().dir
		var step := rad_to_deg(prev.angle_to(d))
		worst = maxf(worst, step)
		turned += step
		prev = d
		var p: Vector3 = ev.aim_fn.call()
		t.check(p.distance_to(c.wizards[0].tip() + d * float(cs.beam_state().dist)) < 1e-3 if k == 60 else true, "aim_fn is the beam's point")
	t.check(worst <= room + 0.05, "it turns at most %.2f deg a step (worst %.2f)" % [room, worst])
	t.check(turned > 60.0, "and follows the camera round (%.0f deg)" % turned)
	c.caster.unpress(R)
	await frames(1)
	t.check(not bool(ev.held_fn.call()) and cs.beam_state().is_empty(), "let go: held_fn false, the stream ends")
	await frames(60)
	# fired by itself: it streams aim.autofire_beam_s
	await charge_bolt(c, "beam")
	var waited := 0
	while got.size() < 2 and waited < 300:
		await frames(1)
		waited += 1
	if t.check(got.size() == 2 and (got[1] as CastEvent).auto_fired, "an untouched Beam fires itself"):
		var e2: CastEvent = got[1]
		var n := 0
		while bool(e2.held_fn.call()) and n < 300:
			await frames(1)
			n += 1
		t.check(absf(float(n) / 120.0 - Tuning.f("aim.autofire_beam_s")) <= 2.0 / 120.0, "and streams aim.autofire_beam_s (%.3f s)" % (float(n) / 120.0))
	done(c)


func test_the_reticle_shows_the_charged_form_and_its_fuse() -> void:
	var c := court(true, true)
	await frames(60)
	var cs := c.casting
	var ov := c.magister.overlay
	t.eq(ov.form, "", "idle: the rune crosshair")
	for form: String in ["bolt", "beam", "wall", "rune"]:
		await charge_bolt(c, form)
		await frames(1)
		t.eq(ov.form, RuneCrosshair.reticle_of(form), "%s charged: its reticle" % form)
		var f0 := ov.fuse
		t.check(f0 > 0.8 and f0 <= 1.0, "%s: the fuse ring full (%.2f)" % [form, f0])
		t.check(ov.fuse_color.is_equal_approx(Caster.school_color("fire")), "%s: in the school's colour" % form)
		await frames(60)
		t.check(ov.fuse < f0 - 0.3, "%s: it burns down (%.2f -> %.2f)" % [form, f0, ov.fuse])
		t.check(ov.shown == ov.form, "%s: the morph is done" % form)
		var v := _view(c)
		t.check(v != null and v.ghost.layers == MagisterCam.caster_layer(0), "%s: the ghost is on the caster's own layer" % form)
		c.caster.press(R)
		await frames(1)
		c.caster.unpress(R)
		await frames(1)
		t.check(ov.form == "" and ov.fuse < 0.0, "%s fired: back to the crosshair, no fuse" % form)
		await frames(40)
	done(c)


func test_a_third_walls_ghost_marks_the_wall_that_will_fall() -> void:
	var c := court(true, true)
	await frames(60)
	var cs := c.casting
	var walls: Array = []
	cs.cast.connect(func(ev: CastEvent) -> void: walls.append(ev.lock_point))
	var max_w := Tuning.i("duel.max_walls")
	for k in max_w:
		await charge_bolt(c, "wall")
		await frames(2)
		var v := _view(c)
		t.check(v != null and v.ghost_kind == "wall" and (v.ghost_info.falls as Array).is_empty(), "wall %d: its footprint, no wall falls" % (k + 1))
		c.caster.look(turn_px(25.0))
		await frames(2)
		await tap(c)
		await frames(40)
	t.eq(cs.walls_standing().size(), max_w, "his walls stand")
	await charge_bolt(c, "wall")
	await frames(2)
	var v3 := _view(c)
	if t.check(v3 != null and v3.ghost_kind == "wall", "a third wall's ghost"):
		var falls: Array = v3.ghost_info.falls
		t.check(falls.size() == 1 and walls.size() >= 1 and Vector2((falls[0] as Vector3).x, (falls[0] as Vector3).z).distance_to(Vector2((walls[0] as Vector3).x, (walls[0] as Vector3).z)) < 0.05,
			"marks the FIRST wall as the one that falls")
		# the footprint turns with the view
		var a0: Vector3 = v3.ghost_info.at
		c.caster.look(turn_px(20.0))
		await frames(2)
		t.check((v3.ghost_info.at as Vector3).distance_to(a0) > 0.2, "the footprint follows the crosshair")
	await tap(c)
	await frames(2)
	t.eq(cs.walls_standing().size(), max_w, "the third wall stands and the first fell (duel.max_walls)")
	done(c)


func test_a_runes_ghost_is_where_it_will_be_carved_and_marks_the_rune_that_goes_out() -> void:
	var c := court(true, true)
	await frames(60)
	var cs := c.casting
	var f: Fighter = (c.wizards[0] as Wizard).f
	# a raised platform far from the duel: its edges are ledges (a drop past rune.ledge_drop_m)
	var plat := StaticBody3D.new()
	plat.collision_layer = VoxelPart.LAYER_WORLD
	var sh := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(12.0, 1.0, 12.0)
	sh.shape = box
	plat.add_child(sh)
	c.add_child(plat)
	plat.global_position = Vector3(60.0, 2.5, 0.0)
	await frames(2)
	await charge_bolt(c, "rune")
	await frames(2)
	var v := _view(c)
	if not t.check(v != null and v.ghost_kind == "rune", "a Rune's ground circle"):
		done(c)
		return
	t.check(absf(float(v.ghost_info.radius) - RuneTrap.radius_of("fire", cs.charge.ev.spec.size_class)) < 1e-4, "of the rune's own radius")
	var at := Vector3(65.0, 3.0, 0.0)
	var ghost_at := v.carve_point(at)
	var real := RuneTrap.carve(c, "fire", at, 1, 1.0, f, Vector3(1, 0, 0))
	t.check(ghost_at.distance_to(at) > 1.0, "near a ledge the ghost moves back (%.2f m)" % ghost_at.distance_to(at))
	t.check(ghost_at.distance_to(real.global_position) < 0.05, "to where RuneTrap really carves it (%s vs %s)" % [ghost_at, real.global_position])
	real.put_out("test")
	real.queue_free()
	var open_at := Vector3(60.0, 3.0, 0.0)
	t.check(v.carve_point(open_at).distance_to(open_at) < 1e-4, "far from any ledge: where the crosshair is")
	# his runes waiting: the oldest of them goes out when this one is carved (rune.max_waiting)
	var mine: Array = []
	var p := f.torso.global_position
	for k in Tuning.i("rune.max_waiting"):
		mine.append(RuneTrap.carve(c, "fire", Vector3(p.x + 3.0 + 2.5 * k, 0.0, p.z + 6.0), 1, 1.0, f, Vector3(0, 0, 1)))
	await frames(2)
	var goes: Variant = v.ghost_info.get("goes_out")
	t.check(goes is Vector3 and (goes as Vector3).distance_to((mine[0] as RuneTrap).global_position) < 0.05, "the oldest waiting rune is marked to go out")
	for r: RuneTrap in mine:
		if is_instance_valid(r):
			r.put_out("test")
	await tap(c)
	done(c)


## Match main.gd's P entry. No test override of draw_then_aim or charge length.
func _practice_court() -> Courtyard:
	var c := Courtyard.open(self, true, true)
	c.caster.frame_clock = true
	preload("res://scripts/ordan/spell_practice.gd").attach(c)
	DuelSpells.attach(c)
	return c


func test_practice_mouse_release_waits_for_the_retargeted_shot() -> void:
	var c := _practice_court()
	await frames(60)
	var cs := c.casting
	var cam := c.magister
	var shots: Array = []
	var at_fire := {}
	DuelSpells.current.released.connect(func(ev: CastEvent, _effects: Array) -> void:
		shots.append(ev)
		at_fire["point"] = cam.aim_hit().point)
	await mouse_draw(stroke("M", "bolt"), MOUSE_BUTTON_LEFT)
	await frames(2)
	if not t.check(cs.charge != null and cs.charge.form == "bolt" and shots.is_empty(), "practice release charges a Bolt"):
		done(c)
		return
	var ev := cs.charge.ev
	var yaw := cam.yaw
	var pitch := cam.pitch
	t.check(not cam.frozen and not c.caster.drawing and cam.overlay.pen == null, "the mouse is free to aim")
	# Wait longer than a duel would allow. The practice ring and hum must
	# still count the actual remaining time, independently of the duel fuse.
	var limit := Tuning.f("casting.practice_aim_s")
	t.check(limit > Tuning.f("casting.charge_max_s"), "practice gives extra time")
	await frames(ceili(Tuning.f("casting.charge_max_s") * Engine.physics_ticks_per_second) + 10)
	if not t.check(cs.charge != null and shots.is_empty(), "the practice Bolt still waits for its click"):
		done(c)
		return
	var left := limit - (cs.clock - ev.charged_at)
	t.check(absf(cam.overlay.fuse_left_s - left) < 0.02 and absf(cam.overlay.fuse - left / limit) < 0.02, "reticle uses the practice timer")
	# The final motion and click may arrive in a single input batch.
	motion_ev(turn_px(40.0) + Vector2(0, -30))
	await button_ev(MOUSE_BUTTON_LEFT, true)
	await button_ev(MOUSE_BUTTON_LEFT, false)
	await frames(2)
	t.check(absf(angle_difference(yaw, cam.yaw)) > deg_to_rad(30.0) and cam.pitch > pitch, "free yaw and pitch")
	if t.check(shots == [ev] and not ev.auto_fired, "one manual shot, no second glyph"):
		t.check(ev.lock_point.distance_to(ev.press_point) > 1.0, "the old aim point was discarded")
		t.check(ev.lock_point.distance_to(at_fire.point) < 0.05, "the shot goes to the new crosshair")
		t.check(ev.aim_dir.dot(ev.tip.direction_to(ev.lock_point)) > 0.999, "physical launch direction")
	t.check(cam.overlay.fuse_left_s < 0.0 and not cs.echo_pending(), "the ring cleared without an Echo")
	done(c)


func test_practice_keeps_close_burst_instant_and_auto_fires_an_unattended_wall() -> void:
	var c := _practice_court()
	await frames(60)
	var shots: Array = []
	c.casting.cast.connect(func(ev: CastEvent) -> void: shots.append(ev))
	await mouse_draw(stroke("M", "burst"), MOUSE_BUTTON_LEFT)
	await frames(2)
	t.check(shots.size() == 1 and shots[0].spec.form == "burst" and c.casting.charge == null, "close Burst remains instant")
	await frames(40)
	await mouse_draw(stroke("square", "wall"), MOUSE_BUTTON_LEFT)
	await frames(2)
	var view := _view(c)
	if not t.check(view != null and view.ghost_kind == "wall", "a placeable Wall has a practice preview"):
		done(c)
		return
	var first: Vector3 = view.ghost_info.at
	motion_ev(turn_px(-30.0))
	await frames(3)
	t.check(first.distance_to(view.ghost_info.at) > 1.0, "the preview follows the mouse")
	var duration := Tuning.f("casting.practice_aim_s")
	await frames(ceili(duration * Engine.physics_ticks_per_second))
	if t.check(shots.size() == 2 and shots[1].auto_fired, "unattended Wall still fires once"):
		var ev: CastEvent = shots[1]
		t.check(absf(ev.fired_at - ev.charged_at - duration) < 0.01, "practice auto-fire uses its own duration")
	done(c)


func test_the_held_orb_has_no_impact_or_flight_before_the_firing_click() -> void:
	var c := _practice_court()
	await frames(60)
	await charge_bolt(c)
	var v := _view(c)
	if not t.check(v != null, "charging a Bolt in the practice lane"):
		done(c)
		return
	# Headless play normally hides this one visual. Run the real presenter
	# on a separate visual clock, past the old preview's impact frame.
	var d := SpellPresenter.director(c)
	d.manual = true
	v.orb = SpellPresenter.orb(d, c.casting.charge.ev.spec, c.casting.wizard.tip)
	var orb := v.orb
	if not t.check(orb != null, "a practice orb was created"):
		done(c)
		return
	var n := floori(Tuning.f("casting.practice_aim_s") * SpellFx.FPS)
	for i in n:
		d.step(1.0 / SpellFx.FPS)
		if orb.done or orb.phase != "charge":
			break
	t.check(orb.phase == "charge" and not orb.done and orb._orb != null, "the visual orb stays at the tip until its owner fires")
	t.check(not orb.beats.has("impact") and not orb.beats.has("release"), "no phantom impact or release while aiming")
	await tap(c)
	t.check(orb.done and not orb.beats.has("impact"), "the firing click retires the preview without striking")
	done(c)


func test_practice_oversized_glyph_preserves_pen_path_and_recognition() -> void:
	var c := _practice_court()
	await frames(60)
	var ci := c.caster
	var ov := ci.cam.overlay
	var st := stroke("M", "bolt", 0.25, 0.15)
	# Expand the entire gesture, keeping the relative sample times. Its
	# starting point is the crosshair and several strokes leave the screen.
	for i in range(1, st.size()):
		st.points[i] = st.points[0] + 6.0 * (st.points[i] - st.points[0])
	await mouse_draw(st, MOUSE_BUTTON_LEFT)
	await frames(2)
	var raw := ci.last_stroke
	if not t.check(raw != null and raw.size() == st.size(), "all relative motions reached the recognizer"):
		done(c)
		return
	var outside := false
	var error := 0.0
	for i in raw.size():
		var expected := raw.crosshair + st.points[i] - st.points[0]
		outside = outside or not Rect2(Vector2.ZERO, raw.screen_size).has_point(expected)
		error = maxf(error, raw.points[i].distance_to(expected))
	t.check(outside and error < 0.1, "no edge clipping or lost motion on the way back (%.3f px)" % error)
	t.check(ci.charged() and c.casting.charge.school == "fire" and c.casting.charge.form == "bolt", "the oversized M still charges a Fire Bolt")
	t.check(ci.last_trace.m_per_px < Tuning.f("trace.size_m_per_screen_h") / raw.screen_height(), "only the world ink was reduced")
	t.check(ov.pen == null and ov.pen_fit == 1.0, "pen scale resets on release")
	done(c)


func test_practice_left_draws_right_guards_even_after_transferring_the_wand() -> void:
	var c := Courtyard.open(self, true, true)
	var kit: Variant = preload("res://scripts/ordan/spell_practice.gd").attach(c)
	DuelSpells.attach(c)
	var ci := c.caster
	ci.frame_clock = true
	await frames(45)
	for side in [R, L]:
		t.eq(ci.wand_hand(), side, "physical wand hand")
		await button_ev(MOUSE_BUTTON_RIGHT, true)
		t.check(kit.ward.up and not ci.drawing, "right holds the real pane")
		await button_ev(MOUSE_BUTTON_RIGHT, false)
		t.check(not kit.ward.up, "the pane lowers on release")
		await button_ev(MOUSE_BUTTON_LEFT, true)
		t.check(ci.drawing and ci.stroke.hand == side, "left still draws with the actual wand")
		await button_ev(MOUSE_BUTTON_MIDDLE, true)
		await button_ev(MOUSE_BUTTON_LEFT, false)
		await button_ev(MOUSE_BUTTON_MIDDLE, false)
		if side == R:
			t.check(ci.swap_hand(), "transfer to the other hand")
			await frames(ceili(Tuning.f("casting.hand_swap_s") * 120.0) + 6)
	done(c)
	await frames(3)
