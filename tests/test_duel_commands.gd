extends "res://tests/duel_a_kit.gd"
## Stage 4: feed a host real 30 Hz inputs, without opening network sockets.
const Commands := preload("res://scripts/duel/duel_commands.gd")
const MatchKit := preload("res://tests/duel_c_kit.gd")
const NET := {"mode": "net", "round_s": 24.0, "final_test_at_s": 18.0}


func test_remote_stroke_charges_and_fires_at_the_fresh_aim() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var host := Commands.new()
	var cs: Caster = m.casters[1]
	var ci: CasterInput = m.inputs[1]
	var fired: Array[CastEvent] = []
	cs.cast.connect(func(ev: CastEvent) -> void: fired.append(ev))
	guest.press(R)
	guest.unpress(R)
	t.check(host.apply(m, guest.sample(m.round_i)), "remote bow")
	t.check(m.bowed[1] and not m.bowed[0], "only guest bowed")
	m.inputs[0].press(R)
	m.inputs[0].unpress(R)
	await MatchKit.steps(self, 50)
	t.eq(m.phase, "fight", "both bowed")
	var mana := cs.pool.mana
	var path := stroke("M", "bolt", 0.25, 0.15, -1, {"screen": Vector2(1280, 720)})
	t.check(guest.stroke(path), "scripted hand starts")
	var packets := 0
	while guest.stroke_running() and packets < 100:
		var wire := guest.sample(m.round_i)
		t.check(host.apply(m, wire), "motion batch received")
		t.check(not host.apply(m, wire), "duplicate rejected")
		packets += 1
		await MatchKit.steps(self, 4)
	if t.check(cs.charge != null and cs.events.size() == 1, "one charged spell after %d batches" % packets):
		var ev := cs.charge.ev
		t.check(ev.slot == 1 and ev.spec.subject == "fire" and ev.spec.form == "bolt", "recognized by host")
		t.check(cs.pool.mana < mana and m.casters[0].events.is_empty(), "only guest paid")
		t.check(fired.is_empty() and not ci.drawing, "awaiting the second press")
		var paid := cs.pool.mana
		guest.aim(ci.cam.yaw + 0.42, ci.cam.pitch)
		guest.press(R)
		var packet := guest.sample(m.round_i)
		t.check(host.apply(m, packet) and not host.apply(m, packet), "one release")
		t.check(fired == [ev] and cs.charge == null and ci.fire_held, "charged event fired")
		t.check(ev.lock_point.distance_to(ev.press_point) > 0.6, "new aim at fire")
		t.eq(cs.pool.mana, paid, "only charged once")
		guest.unpress(R)
		host.apply(m, guest.sample(m.round_i))
		t.check(not ci.fire_held, "beam hold released on button up")
	await MatchKit.close(self, m)


func test_remote_walk_ward_and_dodge_take_the_existing_controller_path() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var host := Commands.new()
	var ci: CasterInput = m.inputs[1]
	await MatchKit.fight(self, m)
	await MatchKit.steps(self, 48)
	guest.move(Vector2(1.0, 1.0))
	guest.press(L)
	host.apply(m, guest.sample(m.round_i))
	await MatchKit.steps(self, 4)
	t.check(ci.ward_held() and not m.inputs[0].ward_held(), "guest alone guards")
	t.check(ci.move_axis.length() <= 1.0 and ci.wizard.move_world.length() < 1.0 and ci.wizard.move_world.length() > 0.0, "ward walk")
	guest.unpress(L)
	guest.move(Vector2.ZERO)
	host.apply(m, guest.sample(m.round_i))
	await MatchKit.steps(self, 4)  # DuelWard lowers on its next physics tick.
	guest.press(R)
	host.apply(m, guest.sample(m.round_i))
	t.check(ci.drawing and not ci.ward_held(), "wand draws after lowering guard")
	guest.look(Vector2(64, -24))
	guest.dodge()
	guest.unpress(R)
	host.apply(m, guest.sample(m.round_i))
	t.check(not ci.drawing and ci.caster.events.is_empty(), "dodge drops a stroke without casting it")
	t.eq(DuelDodge.of(ci.wizard).charges, 1, "one native dash charge spent")
	await MatchKit.close(self, m)


func test_remote_rejects_malformed_foreign_and_excess_packets_before_dispatch() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var host := Commands.new()
	guest.press(R)
	var wire := guest.sample(m.round_i)
	for invalid in [{"round": 0}, {"seq": 0}, {"seq": 1.0}, {"move": Vector2(NAN, 0)},
			{"move": Vector2(1, 1)}, {"ops": []}, {"time": 0}, {"slot": 0}, {"spec": "fire"},
			{"ops": PackedVector3Array([Vector3(Commands.DOWN, R, 0), Vector3(99, 0, 0)])},
			{"ops": PackedVector3Array([Vector3(Commands.DOWN, 5, 0)])},
			{"ops": PackedVector3Array([Vector3(Commands.LOOK, 0, INF)])}]:
		var bad := wire.duplicate()
		bad.merge(invalid, true)
		t.check(not host.apply(m, bad), "bad packet blocked")
	var oversized := wire.duplicate()
	var ops := PackedVector3Array()
	ops.resize(Commands.LIMIT + 1)
	oversized.ops = ops
	t.check(not host.apply(m, oversized) and not m.bowed[1], "no partial application")
	t.check(host.apply(m, wire) and m.bowed[1], "rejections leave first good sequence available")
	for i in int(Commands.BURST) - 1:
		t.check(host.apply(m, guest.sample(m.round_i)), "within burst")
	t.check(not host.apply(m, guest.sample(m.round_i)), "no unbounded same-tick stream")
	await MatchKit.steps(self, 4)
	t.check(host.apply(m, guest.sample(m.round_i)), "host clock restores credit")
	await MatchKit.close(self, m)


func test_guest_preview_is_immediate_but_cannot_cast_locally() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var ci: CasterInput = m.inputs[1]
	var turn := InputEventMouseMotion.new()
	turn.relative = Vector2(90, 0)
	var yaw := ci.cam.yaw
	guest.input(turn, ci)
	t.check(not is_equal_approx(ci.cam.yaw, yaw), "immediate camera")
	yaw = ci.cam.yaw
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	guest.input(button, ci)
	guest.input(turn, ci)
	t.eq(ci.cam.yaw, yaw, "pen motion leaves aim fixed")
	t.check(ci.cam.overlay.dim and guest._ink.get_point_count() == 2, "cursor and chalk")
	t.check(not ci.drawing and ci.caster.events.is_empty() and not m.bowed[1], "preview does not simulate")
	guest.clear_input(ci)
	t.check(not ci.cam.overlay.dim and ci.cam.overlay.pen == null and guest._ink == null, "focus loss clears ink")
	await MatchKit.close(self, m)


func test_remote_swaps_then_cancels_an_actual_left_hand_drawing() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var host := Commands.new()
	var ci: CasterInput = m.inputs[1]
	await MatchKit.fight(self, m)
	await MatchKit.steps(self, 40)
	guest.swap()
	host.apply(m, guest.sample(m.round_i))
	await MatchKit.steps(self, ceili(Tuning.f("casting.hand_swap_s") * Engine.physics_ticks_per_second) + 2)
	t.eq(ci.wand_hand(), L, "guest J swaps actual equipment")
	guest.press(L)
	host.apply(m, guest.sample(m.round_i))
	await MatchKit.steps(self, 4)
	var yaw := ci.cam.yaw
	guest.aim(yaw + 0.8, ci.cam.pitch)
	for i in 120:
		guest.look(Vector2(1, 0))
	var packet := guest.sample(m.round_i)
	t.check(packet.ops.size() <= Commands.LIMIT, "dense samples fit one packet")
	host.apply(m, packet)
	if t.check(ci.drawing and ci.stroke.hand == L, "real left-hand stroke"):
		t.eq(ci.cam.yaw, yaw, "absolute aim cannot turn a locked camera")
		t.check(is_equal_approx(ci.pen.x - ci.stroke.crosshair.x, 120.0), "merged motion keeps its endpoint")
		t.check(ci.stroke.times[-1] <= ci.stroke_time() + 0.0001 and ci.stroke.times[1] > 0.0, "host-clock interpolation")
	guest.clear_input(ci)
	host.apply(m, guest.sample(m.round_i))
	t.check(not ci.drawing and not ci.charged() and not ci.ward_held(), "focus loss cancels, no release cast")
	await MatchKit.close(self, m)


func test_mouse_events_roundtrip_as_bounded_batches_without_a_guest_spell() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var host := Commands.new()
	# A separate camera provides a guest viewport. Its caster never sees
	# a button, press, release or spell. All authority lives in slot 1.
	var preview: CasterInput = m.inputs[0]
	var ci: CasterInput = m.inputs[1]
	await MatchKit.fight(self, m)
	await MatchKit.steps(self, 45)
	var st := stroke("M", "bolt", 0.25, 0.15)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	guest.input(button, preview)
	host.apply(m, guest.sample(m.round_i))
	var motion := InputEventMouseMotion.new()
	var i := 1
	var frame := 0
	while frame < 360:
		frame += 4
		await MatchKit.steps(self, 4)
		var tt := float(frame) / Engine.physics_ticks_per_second
		while i < st.size() and st.times[i] <= tt:
			motion.relative = st.points[i] - st.points[i - 1]
			guest.input(motion, preview)
			i += 1
		var released := i == st.size() and tt >= st.duration()
		if released:
			button.pressed = false
			guest.input(button, preview)
		var packet: Dictionary = bytes_to_var(var_to_bytes(guest.sample(m.round_i)))
		t.check(host.apply(m, packet), "serialized gesture packet")
		if released:
			break
	t.check(preview.cam.overlay.pen == null and preview.caster.events.is_empty(), "no local spell")
	t.check(ci.charged() and ci.caster.charge.ev.spec.form == "bolt", "host reads the mouse path")
	guest.charged = ci.charged()
	button.pressed = true
	guest.input(button, preview)
	t.check(preview.cam.overlay.pen == null, "click to fire opens no local stroke")
	button.pressed = false
	guest.input(button, preview)
	host.apply(m, guest.sample(m.round_i))
	t.check(not ci.charged() and not ci.fire_held and ci.caster.events.size() == 1, "one guest cast")
	await MatchKit.close(self, m)


func test_large_guest_motion_scales_the_preview_and_keeps_host_samples() -> void:
	var m := MatchKit.start(self, NET)
	var guest := Commands.new()
	var host := Commands.new()
	var preview: CasterInput = m.inputs[0]
	var ci: CasterInput = m.inputs[1]
	await MatchKit.fight(self, m)
	await MatchKit.steps(self, 45)
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	guest.input(button, preview)
	host.apply(m, guest.sample(m.round_i))
	var motion := InputEventMouseMotion.new()
	var ov := preview.cam.overlay
	var size := preview.get_viewport().get_visible_rect().size
	var offsets := [Vector2(1.2, -1.1), Vector2(-1.7, 0.8), Vector2.ZERO]
	var last := Vector2.ZERO
	for p: Vector2 in offsets:
		await MatchKit.steps(self, 4)
		motion.relative = (p - last) * size.y
		guest.input(motion, preview)
		var packet: Dictionary = bytes_to_var(var_to_bytes(guest.sample(m.round_i)))
		t.check(host.apply(m, packet), "the host accepts a bounded relative sample beyond the window")
		var target := ci.stroke.crosshair + p * ci.stroke.screen_height()
		t.check(ci.stroke.points[-1].distance_to(target) < 0.01, "raw sampled position survives the roundtrip")
		t.check(ov.pen_fit < 1.0 and ov.pen_fit > 0.0 and Rect2(Vector2.ZERO, size).has_point(ov.pen), "cursor stays in view")
		t.check(guest._ink.scale.is_equal_approx(Vector2.ONE * ov.pen_fit), "one scale for the entire preview")
		var end := guest._ink.transform * guest._ink.get_point_position(guest._ink.get_point_count() - 1)
		t.check(end.distance_to(ov.pen) < 0.01, "chalk and pen agree after zoom")
		last = p
	t.check(ci.pen.distance_to(ci.stroke.crosshair) < 0.01, "return to centre has no clipping drift")
	var bad := guest.sample(m.round_i)
	bad.ops = PackedVector3Array([Vector3(Commands.PEN, 9.0, 0.0)])
	t.check(not host.apply(m, bad), "the per-packet motion bound is unchanged")
	guest.clear_input(preview)
	host.apply(m, guest.sample(m.round_i))
	t.check(ov.pen == null and ov.pen_fit == 1.0, "guest fit reset on cancel")
	await MatchKit.close(self, m)


## Mud on the arm, poppy, a turned head: the host says how much of his hand arrives, his own camera and ink take it, and
## his absolute aim is not slowed a second time.
func test_what_slows_a_guest_slows_his_own_screen_and_the_host_sees_the_same() -> void:
	var px := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	for row: Array in [["mud", 0.42, 0.58], ["poppy", 0.0, Tuning.f("combo.poppy.slow_mult")]]:
		var opts := NET.merged({"foe": "dummy", "headless": true, "seed": 441})
		var m := MatchKit.start(self, opts)
		await MatchKit.fight(self, m)
		var slow := func(on: DuelMatch) -> void:
			on.inputs[1].arm_load = row[1]
			if row[0] == "poppy":
				on.wizard(1).f.set_meta(&"ord_poppy", true)
		var pose := preload("res://scripts/duel/duel_pose.gd").new()
		var clean: Dictionary = bytes_to_var(var_to_bytes(pose.capture(m, 1)))
		slow.call(m)
		var snap: Dictionary = bytes_to_var(var_to_bytes(pose.capture(m, 1)))
		t.check(not clean.fighters[1].has("share") and is_equal_approx(snap.fighters[1].get("share", 1.0), row[2]) and not snap.fighters[0].has("share"), "%s: told to him alone" % row[0])
		m.inputs[1].arm_load = 0.0
		await MatchKit.close(self, m)
		m = MatchKit.start(self, opts.merged({"local_slot": 1, "replica": true}, true))
		pose = preload("res://scripts/duel/duel_pose.gd").new()
		pose.freeze(m, 1)
		var ci: CasterInput = m.inputs[1]
		if not t.check(pose.apply(m, snap) and is_equal_approx(ci.told_share, row[2]), "his screen knows"):
			await MatchKit.close(self, m)
			continue
		ci.cam.yaw = 0.3
		ci.cam.pitch = 0.0
		var guest := Commands.new()
		var turn := InputEventMouseMotion.new()
		turn.relative = Vector2(deg_to_rad(60.0) / px, 0.0)
		guest.input(turn, ci)
		var his := ci.cam.yaw
		var expected := deg_to_rad(60.0) * float(row[2])
		t.check(absf(absf(his - 0.3) - expected) < 0.002, "%s: his own eye comes round that much less" % row[0])
		var packet := guest.sample(snap.round)
		for bad in [null, NAN, "0.5"]:
			var broken := snap.duplicate(true)
			broken.fighters[1].erase("share")
			if bad != null:
				broken.fighters[1].share = bad
			t.check(pose.apply(m, broken) and ci.told_share == 1.0, "nothing said, nothing slowed")
		await MatchKit.close(self, m)
		m = MatchKit.start(self, opts)
		await MatchKit.fight(self, m)
		slow.call(m)
		m.inputs[1].cam.yaw = 0.3
		t.check(Commands.new().apply(m, packet) and absf(wrapf(m.inputs[1].cam.yaw - his, -PI, PI)) < 0.0001, "%s: the host's copy looks where he looks" % row[0])
		m.inputs[1].arm_load = 0.0
		m.wizard(1).f.remove_meta(&"ord_poppy")
		await MatchKit.close(self, m)
