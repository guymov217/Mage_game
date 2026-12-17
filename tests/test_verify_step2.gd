extends Node
## Independent verifier's checks on build step 2 (not the builder's): the wizard drawn in the step-2 courtyard
## (Courtyard.open: magister camera + CasterInput) is never hollow while he draws, and a cut on the exposed wand arm opens
## onto flesh and bone; the foe's own magister camera sees the trace but not the caster's lock rune; edge cases of the
## aim-lock-draw-release path (a tap, a lock straight down, a lock into the sky, a left-handed wizard, the wand arm lost
## mid-stroke, a lock through rubble); how the play clock stamps several mouse samples that arrive in one frame.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court(frame_clock := true) -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = frame_clock
	return c

func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.release()
	c.queue_free()
	Physique.forced = ""

func _button(b: int, down: bool, wait := true) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)
	if wait:
		await _frames(1)

func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0

func _move(rel_vp: Vector2, wait := true) -> void:
	var rel := rel_vp * _win_k()
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.position = Vector2(get_window().size) * 0.5 + rel
	Input.parse_input_event(ev)
	if wait:
		await _frames(1)

func _of(p: VoxelPart, organ: int) -> int:
	var n := 0
	for i in p.organ.size():
		if p.organ[i] == organ and p.alive[i]:
			n += 1
	return n

func _bone(p: VoxelPart) -> int:
	var n := 0
	for i in p.bone.size():
		if p.bone[i] != 0 and p.alive[i]:
			n += 1
	return n

func _key(p: VoxelPart, i: int) -> Vector3i:
	return Vector3i(p.fx[i], p.fy[i], p.fz[i])

func _inner(p: VoxelPart) -> Dictionary:
	var at := {}
	for i in p.fx.size():
		if p.alive[i]:
			at[_key(p, i)] = i
	var out := {}
	for k in at:
		var c: Vector3i = k
		var all6 := true
		for d in [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.FORWARD, Vector3i.BACK]:
			if not at.has(c + d):
				all6 = false
		if all6:
			out[at[k]] = true
	return out


func test_never_hollow_while_drawing_and_a_cut_on_the_wand_arm_opens_onto_flesh() -> void:
	var c := _court()
	await _steps(90)
	await _button(MOUSE_BUTTON_RIGHT, true)
	for i in 10:
		await _move(Vector2(6, -8))
	t.check(c.caster.drawing, "drawing (the wand arm out toward the lock)")
	for w: Wizard in c.wizards:
		var f := w.f
		t.eq(String(f.get_meta("physique", "")), "human", "%s: detailed physique" % w.name)
		var line := "%s:" % w.name
		for o in [Anatomy.HEART, Anatomy.LUNG_R, Anatomy.LUNG_L, Anatomy.LIVER, Anatomy.GUTS, Anatomy.SPINE, Anatomy.RIBS]:
			t.check(_of(f.torso, o) >= 8, "%s trunk has %s (%d)" % [w.name, Anatomy.organ_name(o), _of(f.torso, o)])
			line += " %s=%d" % [Anatomy.organ_name(o), _of(f.torso, o)]
		t.check(_of(f.head, Anatomy.BRAIN) >= 40, "%s brain (%d)" % [w.name, _of(f.head, Anatomy.BRAIN)])
		line += " brain=%d" % _of(f.head, Anatomy.BRAIN)
		for pn in ["upperArmR", "forearmR", "upperArmL", "forearmL"]:
			var p: VoxelPart = f.by_name[pn]
			t.check(_bone(p) > 10, "%s %s bone (%d)" % [w.name, pn, _bone(p)])
			line += " %s.bone=%d" % [pn, _bone(p)]
		print("     ", line)
	# A cut across the wand's upper arm while it points at the foe (the exposed arm the doc warns about).
	var f := (c.wizards[0] as Wizard).f
	var ua: VoxelPart = f.by_name["upperArmR"]
	var inner0 := _inner(ua)
	var alive0 := ua.alive.duplicate()
	var k := 0
	var opened := 0
	while k < 6 and opened < 6:
		ua.hp = 1000.0
		var gt := ua.global_transform
		var bz := gt.basis.orthonormalized()
		var side := (ua.global_position - f.torso.global_position)
		side.y = 0.0
		side = side.normalized()
		var p := ua.global_position + side * (maxf(ua.half_ext.x, ua.half_ext.z) + 0.01)
		f.apply_hit(ua, {"impulse": 40.0, "type": "edge", "hardness": 0.9, "sharpness": 1.0, "point": p, "dir": -side, "axis": bz.y, "edge": -side, "weapon": true})
		k += 1
		await _steps(3)
		opened = 0
		var i1 := _inner(ua)
		for i in inner0:
			if ua.alive[i] and not i1.has(i):
				opened += 1
	var dead := 0
	var codes := [0, 0, 0, 0]
	var g := ua.grid
	var has_sub := ua.fine.has("sub")
	for i in ua.fx.size():
		if alive0[i] and not ua.alive[i]:
			dead += 1
			if has_sub:
				var s: int = (ua.fine.sub as PackedInt32Array)[(ua.fx[i] * g.y + ua.fy[i]) * g.z + ua.fz[i]]
				for b in 8:
					codes[(s >> (2 * b)) & 3] += 1
	var bone := 0
	var flesh := 0
	var i2 := _inner(ua)
	for i in inner0:
		if ua.alive[i] and not i2.has(i):
			if ua.bone[i] != 0:
				bone += 1
			else:
				flesh += 1
	print("     wand upper arm cut x%d: %d voxels gone; half cells skin %d fat %d flesh %d; opened onto flesh %d bone %d" % [k, dead, codes[1], codes[2], codes[3], flesh, bone])
	t.check(dead > 0 and flesh + bone > 0, "the cut opens the arm onto inner flesh/bone (%d/%d)" % [flesh, bone])
	t.check(codes[3] > 0, "flesh half cells under the sleeve (%d)" % codes[3])
	await _button(MOUSE_BUTTON_RIGHT, false)
	t.check(not c.caster.drawing, "release after the cut still ends the stroke")
	_done(c)


func test_the_foe_camera_sees_the_trace_but_not_the_casters_rune() -> void:
	var c := _court()
	await _steps(60)
	var foe_cam := MagisterCam.attach(c.wizards[1], false)
	await _frames(2)
	await _button(MOUSE_BUTTON_RIGHT, true)
	for i in 8:
		await _move(Vector2(10, -10))
	var ci := c.caster
	t.check((foe_cam.cull_mask & ci.rune.layers) == 0, "the foe's camera does not draw A's lock rune")
	t.check((c.magister.cull_mask & ci.rune.layers) != 0, "A's camera does")
	t.check((foe_cam.cull_mask & ci.trace.core.layers) != 0 and (foe_cam.cull_mask & ci.trace.halo.layers) != 0, "the foe's camera draws the trace")
	var ctr := ci.trace.global_position
	t.check(not foe_cam.is_position_behind(ctr), "the trace is in front of the foe's camera")
	var sp := foe_cam.unproject_position(ctr)
	var vs := foe_cam.get_viewport().get_visible_rect().size
	print("     trace on the foe's screen at (%.0f, %.0f) of %s" % [sp.x, sp.y, vs])
	t.check(sp.x > 0 and sp.x < vs.x and sp.y > 0 and sp.y < vs.y, "and on his screen")
	foe_cam.queue_free()
	_done(c)


func test_a_tap_is_a_one_sample_stroke_and_leaves_nothing_behind() -> void:
	var c := _court()
	await _steps(60)
	var got := []
	c.caster.stroke_released.connect(func(s: Stroke, _at: Vector3) -> void: got.append(s))
	_button(MOUSE_BUTTON_RIGHT, true, false)
	_button(MOUSE_BUTTON_RIGHT, false, false)
	await _frames(1)
	t.check(got.size() == 1 and not c.caster.drawing and not c.magister.frozen, "a press and release in one frame: one stroke, camera free")
	if got.size() == 1:
		var s: Stroke = got[0]
		t.check(s.size() == 1 and s.released_at >= 0.0, "one sample, released_at %.3f" % s.released_at)
	var tr := c.caster.last_trace
	await _frames(60)
	t.check(not is_instance_valid(tr), "its (empty) trace is gone 0.5 s on")
	_done(c)


func test_a_lock_straight_down_keeps_the_glyph_above_the_floor() -> void:
	var c := _court()
	await _steps(60)
	await _move(Vector2(0, 5000))   # the lowest pitch
	await _frames(3)
	await _button(MOUSE_BUTTON_RIGHT, true)
	for i in 20:
		await _move(Vector2(4, -10))
	var ci := c.caster
	var tr := ci.trace
	var a: Wizard = c.wizards[0]
	var lo := 1e9
	for p in tr.pts:
		lo = minf(lo, tr.world_of(p).y)
	print("     pitch %.0f deg: lock %s (%.2f m from his feet), trace centre y %.2f, lowest glyph point y %.2f, plane normal %s" % [rad_to_deg(c.magister.pitch), ci.lock_point, Vector2(ci.lock_point.x - a.f.torso.global_position.x, ci.lock_point.z - a.f.torso.global_position.z).length(), tr.global_position.y, lo, tr.normal])
	t.check(tr.global_position.y > 0.3, "the glyph's centre is above the floor (%.2f)" % tr.global_position.y)
	t.check(lo > 0.0, "no part of the glyph under the floor (%.2f)" % lo)
	await _button(MOUSE_BUTTON_RIGHT, false)
	_done(c)


func test_a_lock_into_the_sky_goes_on_the_ray_at_range() -> void:
	var c := _court()
	await _steps(60)
	await _move(Vector2(0, -5000))   # the highest pitch
	await _frames(3)
	var h := c.magister.aim_hit()
	await _button(MOUSE_BUTTON_RIGHT, true)
	for i in 6:
		await _move(Vector2(10, 0))
	var ci := c.caster
	print("     pitch %.0f deg: lock %s collider %s, trace normal %s" % [rad_to_deg(c.magister.pitch), ci.lock_point, h.collider, ci.trace.normal])
	t.check(ci.drawing and ci.trace != null, "it locks and draws")
	t.check(ci.trace.normal.dot((ci.lock_point - ci.trace.global_position).normalized()) > 0.95, "the glyph faces the point")
	await _button(MOUSE_BUTTON_RIGHT, false)
	_done(c)


func test_a_left_handed_wizard_draws_from_the_wand_in_his_left_hand() -> void:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	c.caster.dominant_hand = Stroke.Hand.LEFT
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var wl = a.f.weapons.get("L")
	t.check(wl != null and a.f.weapons.get("R") == null, "the wand went to his left hand")
	await _button(MOUSE_BUTTON_RIGHT, true)
	t.check(not c.caster.drawing, "the right button (his empty right hand) does not draw")
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _button(MOUSE_BUTTON_LEFT, true)
	t.check(c.caster.drawing and c.caster.stroke.hand == Stroke.Hand.LEFT, "the left button draws with the left hand")
	if wl != null:
		var ltip: Vector3 = (wl as Weapon).tip_world()
		var rhand := a.f.hand_world("R")
		print("     Wizard.tip() %s, the wand's real tip (L) %s (%.2f m apart), his empty right hand %s" % [a.tip(), ltip, a.tip().distance_to(ltip), rhand])
		t.check(a.tip().distance_to(ltip) < 0.05, "the trace is set from the wand's tip in his LEFT hand (Wizard.tip() is %.2f m from it)" % a.tip().distance_to(ltip))
		var tr := c.caster.trace
		var want := ltip + tr.normal * Tuning.f("trace.distance_m")
		print("     trace centre %s, a metre in front of the real wand tip would be ~%s (%.2f m off)" % [tr.global_position, want, tr.global_position.distance_to(want)])
	await _steps(60)
	if wl != null:
		var ang := rad_to_deg(((wl as Weapon).tip_world() - (wl as Weapon).global_transform * Vector3.ZERO).normalized().angle_to((c.caster.lock_point - (wl as Weapon).tip_world()).normalized()))
		print("     left wand to the locked point: %.1f deg" % ang)
		t.check(ang < 30.0, "the left wand points at the locked point (%.1f deg)" % ang)
	await _button(MOUSE_BUTTON_LEFT, false)
	_done(c)


func test_the_wand_arm_lost_mid_stroke() -> void:
	var c := _court()
	await _steps(60)
	var a: Wizard = c.wizards[0]
	await _button(MOUSE_BUTTON_RIGHT, true)
	await _move(Vector2(20, -20))
	var fo: VoxelPart = a.f.arm.R.fore
	var k := 0
	while not fo.severed and k < 16:
		fo.hp = 1000.0
		var side := (fo.global_position - a.f.torso.global_position)
		side.y = 0.0
		side = side.normalized().rotated(Vector3.UP, float(k) * 2.4)
		var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
		a.f.apply_hit(fo, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -side, "blast": p, "blast_r": 0.14, "blast_power": 40.0, "blast_radius": 1.0})
		k += 1
		await _steps(3)
		await _move(Vector2(3, 3))
	print("     forearm severed=%s after %d blasts; still drawing=%s; wand R=%s" % [fo.severed, k, c.caster.drawing, a.f.weapons.get("R")])
	await _button(MOUSE_BUTTON_RIGHT, false)
	t.check(not c.caster.drawing and not c.magister.frozen, "the release ends the stroke after the arm is gone")
	await _steps(30)
	await _button(MOUSE_BUTTON_RIGHT, true)
	print("     with no wand: right button drawing=%s (wand_hand %d)" % [c.caster.drawing, c.caster.wand_hand()])
	if c.caster.drawing:
		print("     a stroke began with no wand in hand: trace from %s" % a.tip())
	await _button(MOUSE_BUTTON_RIGHT, false)
	t.check(not c.caster.drawing, "and nothing is stuck")
	_done(c)


func test_a_lock_through_fallen_rubble() -> void:
	var c := _court()
	await _steps(60)
	var a: Wizard = c.wizards[0]
	var b: Wizard = c.wizards[1]
	var mid := (a.f.torso.global_position + b.f.torso.global_position) * 0.5
	var box := StaticBody3D.new()
	box.collision_layer = Breakable.LAYER_RUBBLE   # the layer of a fallen column's pieces
	box.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.0, 3.0, 3.0)
	cs.shape = bs
	box.add_child(cs)
	c.add_child(box)
	box.global_position = Vector3(mid.x, 1.5, mid.z)
	await _steps(2)
	var h := c.magister.aim_hit()
	var hit_box: bool = h.collider == box
	print("     a 1x3x3 m rubble block between them: the crosshair's ray hits %s at %s" % [h.collider, h.point])
	# (Observation, not a failure: the task asked for a ray against LAYER_WORLD|LAYER_BODY; rubble is LAYER_RUBBLE.)
	print("     OBSERVATION: rubble blocks the lock ray: %s" % hit_box)
	t.check(h.collider != null, "the ray hits something")
	box.queue_free()
	_done(c)


func test_play_clock_stamps_of_samples_arriving_in_one_frame() -> void:
	var c := _court(false)
	await _steps(60)
	await _button(MOUSE_BUTTON_RIGHT, true)
	await _frames(2)
	var s := c.caster.stroke
	var n0 := s.size()
	for i in 8:
		_move(Vector2(5, 0), false)
	await _frames(1)
	var n1 := s.size()
	var spread := s.times[n1 - 1] - s.times[n0]
	print("     %d samples delivered in one frame got times spread over %.6f s" % [n1 - n0, spread])
	t.check(n1 - n0 == 8, "all 8 samples recorded")
	await _button(MOUSE_BUTTON_RIGHT, false)
	_done(c)
