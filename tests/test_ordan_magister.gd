extends Node
## Build step 2 (docs/DESIGN.md "סדר בנייה" row 2; "כיוון, מצלמה וידיים": "מצלמת המגיסטר", "כוון, ואז צייר", "היריב עדיין
## קורא את הקסם"): the magister camera behind and above the wizard, aim-lock-draw-release through the real input path
## (Input.parse_input_event of mouse buttons, mouse motion and keys), the Stroke it records, the walk slowed while drawing,
## and the glowing trace in the world in front of the wand, facing the locked point and readable to the foe; it fades
## after the release.

var t

func _steps(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _court() -> Courtyard:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = true
	return c

func _done(c: Courtyard) -> void:
	if c.caster != null and c.caster.drawing:
		c.caster.release()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	c.queue_free()
	Physique.forced = ""

## A mouse button through Input (the real path: CasterInput._input).
func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(800, 450)
	Input.parse_input_event(ev)
	await _frames(1)

## The window's pixels per viewport pixel (headless, the window is tiny and the viewport 1600 wide: events are scaled up
## by the stretch on their way in, as a real mouse's are).
func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0

func _move(rel_vp: Vector2) -> void:
	var rel := rel_vp * _win_k()
	var ev := InputEventMouseMotion.new()
	ev.relative = rel
	ev.position = Vector2(get_window().size) * 0.5 + rel
	Input.parse_input_event(ev)
	await _frames(1)

func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)
	await _frames(1)

## An M glyph drawn in `n` moves per leg (4 legs), then a flick up and right: relative mouse moves, one a frame.
static func m_path(size: float, n: int) -> Array:
	var legs := [Vector2(0, -1), Vector2(0.5, 0.6), Vector2(0.5, -0.6), Vector2(0, 1)]
	var out := []
	for leg: Vector2 in legs:
		for i in n:
			out.append(leg * size / float(n))
	for i in 3:
		out.append(Vector2(0.35, -0.3) * size / 3.0)
	return out

func _horiz_speed(w: Wizard, frames: int) -> float:
	var a := w.f.torso.global_position
	await _steps(frames)
	var b := w.f.torso.global_position
	return Vector2(b.x - a.x, b.z - a.z).length() / (float(frames) / 120.0)


func test_the_camera_sits_behind_and_above_the_wizard_with_the_foe_in_frame() -> void:
	var c := _court()
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var b: Wizard = c.wizards[1]
	var cam := c.magister
	t.check(cam != null and cam.current, "the courtyard's default camera is the magister camera")
	var tor := a.f.torso.global_position
	var fwd := Vector3(sin(a.face_yaw), 0.0, cos(a.face_yaw))
	var rel := cam.global_position - tor
	t.check(rel.dot(fwd) < -2.0, "behind him (%.2f m)" % -rel.dot(fwd))
	t.check(cam.global_position.y > a.f.head.global_position.y + 0.6, "above his head (%.2f m)" % (cam.global_position.y - a.f.head.global_position.y))
	var vs := cam.get_viewport().get_visible_rect().size
	var head_s := cam.unproject_position(a.f.head.global_position)
	var foe_s := cam.unproject_position(b.f.torso.global_position)
	t.check(head_s.y > vs.y * 0.5 and head_s.y < vs.y * 0.75, "his head in the lower part of the picture (%.2f of the height)" % (head_s.y / vs.y))
	var hip_s := cam.unproject_position(tor)
	t.check(hip_s.y > head_s.y and hip_s.y < vs.y * 0.95, "his trunk below his head, on the screen (%.2f)" % (hip_s.y / vs.y))
	for sd in ["R", "L"]:
		var hs := cam.unproject_position(a.f.hand_world(sd))
		t.check(hs.x > 0.0 and hs.x < vs.x and hs.y > vs.y * 0.5 and hs.y < vs.y and not cam.is_position_behind(a.f.hand_world(sd)), "his %s hand is in sight (%.0f, %.0f)" % [sd, hs.x, hs.y])
	t.check(not cam.is_position_behind(b.f.torso.global_position) and absf(foe_s.x - vs.x * 0.5) < vs.x * 0.2 and foe_s.y > 0.0 and foe_s.y < vs.y, "the foe 12 m off is in the frame near the crosshair (%.0f, %.0f)" % [foe_s.x, foe_s.y])
	t.check(c.debug_click == false, "build step 1's debug click is off (the buttons are hands)")
	_done(c)


func test_the_mouse_turns_the_camera_and_wasd_walks_relative_to_it() -> void:
	var c := _court()
	await _steps(60)
	var cam := c.magister
	var y0 := cam.yaw
	var p0 := cam.pitch
	await _move(Vector2(200, 0))
	t.check(cam.yaw < y0 - 0.1, "the mouse to the right turns the view right (%.3f -> %.3f)" % [y0, cam.yaw])
	await _move(Vector2(0, -60))
	t.check(cam.pitch > p0 + 0.05, "the mouse up looks up (%.3f -> %.3f)" % [p0, cam.pitch])
	await _move(Vector2(0, 5000))
	t.check(is_equal_approx(cam.pitch, deg_to_rad(Tuning.f("camera.pitch_min_deg"))), "the pitch is held at camera.pitch_min_deg")
	await _move(Vector2(0, -5000 + 0.0))
	await _move(Vector2(-200, 0))
	# Turned 90 degrees to the right of the line to the foe, W walks that way (not toward the foe).
	var k := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	await _move(Vector2(PI * 0.5 / k, 0))
	await _steps(60)
	var a: Wizard = c.wizards[0]
	t.check(absf(angle_difference(a.face_yaw, cam.yaw)) < 0.05, "he turns to face where the camera looks (%.2f vs %.2f)" % [a.face_yaw, cam.yaw])
	var from := a.f.torso.global_position
	await _key(KEY_W, true)
	await _steps(150)
	await _key(KEY_W, false)
	var d := a.f.torso.global_position - from
	d.y = 0.0
	t.check(d.length() > 0.8 and d.normalized().dot(cam.flat_forward()) > 0.9, "W walks him the way the camera looks (%.2f m, %.2f)" % [d.length(), d.normalized().dot(cam.flat_forward())])
	await _steps(90)
	from = a.f.torso.global_position
	await _key(KEY_D, true)
	await _steps(150)
	await _key(KEY_D, false)
	d = a.f.torso.global_position - from
	d.y = 0.0
	t.check(d.length() > 0.5 and d.normalized().dot(cam.flat_right()) > 0.85, "D walks him to the camera's right (%.2f m, %.2f)" % [d.length(), d.normalized().dot(cam.flat_right())])
	_done(c)


func test_the_camera_stops_short_of_walls_and_bodies() -> void:
	var c := _court()
	var a: Wizard = c.wizards[0]
	var b: Wizard = c.wizards[1]
	await _steps(30)
	var cam := c.magister
	# The perimeter's west wall is 0.6 m behind his back once he is put by it facing east (2 m off the door's recess).
	var wall_x := -Tuning.f("court.size_x_m") * 0.5
	a.f.teleport(Vector3(wall_x + 0.9, 0.0, -2.0), true)
	await _steps(30)
	cam.yaw = PI * 0.5
	cam.pitch = 0.0
	await _frames(3)
	var want := cam.wanted(cam.pivot())
	t.check(want.x < wall_x, "(the place it wants is behind the wall: %.2f)" % want.x)
	t.check(cam.global_position.x > wall_x + Tuning.f("camera.probe_radius_m") * 0.9, "it stops short of the wall (x %.2f, the wall's face at %.2f)" % [cam.global_position.x, wall_x])
	var head := a.f.head.global_position
	t.check(cam.global_position.y > head.y + 0.6, "pulled in against the wall, the camera still sees over the wizard")
	var sight := (Vector3(cam.aim_hit().point) - cam.global_position).normalized()
	t.check(sight.dot(cam.look_dir()) > 0.9999, "the spell aims from the elevated camera")
	# A low fragment overhead with the wall behind him. Both high sweeps
	# stop by his face. Only the lateral sweep clears his head.
	var slab := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.0, 0.1, 2.0)
	shape.shape = box
	slab.add_child(shape)
	slab.collision_layer = Breakable.LAYER_RUBBLE
	slab.collision_mask = 0
	c.add_child(slab)
	var pivot := cam.pivot()
	slab.global_position = pivot + Vector3.UP * (Tuning.f("camera.probe_radius_m") + 0.12)
	await _steps(1)
	cam.arm_k = 0.0
	var eye := cam._eye(pivot, cam.wanted(pivot))
	t.check(eye.distance_to(pivot) > Tuning.f("camera.probe_radius_m"), "the eye clears the caster under rubble")
	t.check(eye.y < slab.global_position.y - 0.05, "the eye stays below the fallen slab")
	slab.queue_free()
	# Back in the open, the foe stood right behind him: the camera is never inside him.
	a.f.teleport(Vector3(0.0, 0.0, 4.5), true)
	b.f.teleport(Vector3(0.0, 0.0, 2.5), true)
	await _steps(20)
	cam.yaw = PI
	cam.pitch = deg_to_rad(-15.0)
	for i in 30:
		await _frames(1)
		var inside := false
		for p: VoxelPart in b.f.parts:
			if (p.global_transform.affine_inverse() * cam.global_position).abs() < p.half_ext:
				inside = true
		if inside:
			t.check(false, "the camera went inside the foe's body (frame %d)" % i)
			break
	var ray := cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(cam.pivot(), cam.global_position, VoxelPart.LAYER_BODY | VoxelPart.LAYER_WORLD, cam.own_rids()))
	t.check(ray.is_empty(), "nothing between his head and the camera")
	_done(c)


func test_lock_draw_release_through_the_mouse() -> void:
	var c := _court()
	await _steps(90)
	var ci := c.caster
	var cam := c.magister
	var got := []
	ci.stroke_released.connect(func(s: Stroke, at: Vector3) -> void: got.append([s, at]))
	var started := []
	ci.stroke_started.connect(func(h: int, at: Vector3) -> void: started.append(h))
	# The right button guards with the empty hand, it does not draw.
	await _button(MOUSE_BUTTON_RIGHT, true)
	t.check(not ci.drawing, "the right button (the empty left hand) does not draw")
	await _button(MOUSE_BUTTON_RIGHT, false)
	var expect: Vector3 = cam.aim_hit().point
	await _button(MOUSE_BUTTON_LEFT, true)
	t.check(ci.drawing and started == [Stroke.Hand.RIGHT], "the left button (the wand's hand) locks and starts the stroke")
	t.check(ci.lock_point.distance_to(expect) < 0.05, "locked on the point under the crosshair (%s vs %s)" % [ci.lock_point, expect])
	t.check(ci.rune.visible and ci.rune.global_position.distance_to(ci.lock_point) < 0.1, "the rune is on the locked point")
	t.check(ci.rune.layers == MagisterCam.caster_layer(0) and (cam.cull_mask & ci.rune.layers) != 0, "on the caster's own layer, which his camera draws")
	var lock0 := ci.lock_point
	var yaw0 := cam.yaw
	var pitch0 := cam.pitch
	var basis0 := cam.global_transform.basis
	var path := m_path(240.0, 6)
	var moved := 0.0
	for rel: Vector2 in path:
		await _move(rel)
		moved = maxf(moved, ci.lock_point.distance_to(lock0))
		if absf(cam.yaw - yaw0) > 1e-6 or absf(cam.pitch - pitch0) > 1e-6:
			t.check(false, "the camera turned while drawing")
			break
	t.check(moved < 1e-6, "the locked point does not move while drawing (%.6f)" % moved)
	t.check(cam.global_transform.basis.is_equal_approx(basis0), "the camera did not rotate")
	var s: Stroke = ci.stroke
	t.eq(s.size(), path.size() + 1, "a sample per mouse move and the press")
	var mono := true
	for k in range(1, s.size()):
		if s.times[k] < s.times[k - 1]:
			mono = false
	t.check(mono and s.times[s.size() - 1] > 0.1, "timestamps run forward from the press (%.3f s)" % s.times[s.size() - 1])
	var end := s.crosshair
	for rel: Vector2 in path:
		end += rel
	t.check(s.points[0] == s.crosshair and s.points[s.size() - 1].distance_to(end) < 0.01, "the pen starts at the crosshair and follows the mouse")
	t.check(s.hand == Stroke.Hand.RIGHT and s.dominant_hand == Stroke.Hand.RIGHT and s.screen_size == cam.get_viewport().get_visible_rect().size, "hand, dominant hand and screen size")
	t.check(s.caster_screen.y > s.crosshair.y, "his body below the crosshair on the screen (%.0f)" % s.caster_screen.y)
	await _frames(6)
	await _button(MOUSE_BUTTON_LEFT, false)
	t.check(not ci.drawing and got.size() == 1 and got[0][0] == s, "the release ends it and hands the stroke on")
	t.check(s.released_at >= s.times[s.size() - 1] and s.released_at > 0.0 and s.end_hold() > 0.03, "released_at set, after the last sample (hold %.3f s)" % s.end_hold())
	t.check((got[0][1] as Vector3).distance_to(lock0) < 1e-6, "with the locked point")
	t.check(not ci.rune.visible, "the rune goes")
	await _move(Vector2(100, 0))
	t.check(cam.yaw < yaw0 - 0.05, "the camera turns again after the release")
	# Accessibility: the buttons swapped, the right button is the right hand.
	ci.swap_buttons = true
	await _button(MOUSE_BUTTON_RIGHT, true)
	t.check(ci.drawing and ci.stroke.hand == Stroke.Hand.RIGHT, "swapped, the right button draws with the wand's (right) hand")
	await _move(Vector2(30, 30))
	await _button(MOUSE_BUTTON_RIGHT, false)
	t.check(not ci.drawing and got.size() == 2, "and its release ends it")
	_done(c)


func test_walking_slows_to_seventy_percent_while_drawing() -> void:
	var c := _court()
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var ci := c.caster
	await _key(KEY_D, true)
	await _steps(120)
	var free := await _horiz_speed(a, 120)
	t.check(is_equal_approx(a.move_world.length(), 1.0), "walking: the full pace asked")
	await _button(MOUSE_BUTTON_LEFT, true)
	await _steps(2)
	t.check(absf(a.move_world.length() - 0.7) < 1e-4 and absf(Tuning.f("casting.walk_speed_while_drawing") - 0.7) < 1e-6, "drawing: 0.7 of it asked (%.3f)" % a.move_world.length())
	await _steps(100)
	var drawing := await _horiz_speed(a, 120)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _key(KEY_D, false)
	var ratio := drawing / maxf(0.01, free)
	print("   walk %.3f m/s, drawing %.3f m/s, ratio %.3f" % [free, drawing, ratio])
	t.check(free > 1.0, "he walks (%.2f m/s)" % free)
	t.check(absf(ratio - 0.7) < 0.08, "drawing he walks at 0.7 of his pace (%.3f)" % ratio)
	_done(c)


func test_the_trace_tracks_the_mouse_from_both_sides_and_fades() -> void:
	var c := _court()
	await _steps(90)
	var ci := c.caster
	var a: Wizard = c.wizards[0]
	var b: Wizard = c.wizards[1]
	await _button(MOUSE_BUTTON_LEFT, true)
	var tr := ci.trace
	t.check(tr != null and is_instance_valid(tr) and tr.is_inside_tree(), "a trace in the world from the lock")
	t.check(tr.get_parent() == a.get_parent() and tr.core.layers == 1, "in the world (the scene, visual layer 1): every camera sees it")
	var path := m_path(240.0, 6)
	var n_mid := 0
	for i in path.size():
		await _move(path[i])
		if i == 10:
			n_mid = tr.pts.size()
	t.check(tr.pts.size() > n_mid and n_mid > 3, "it grows while drawing (%d then %d points)" % [n_mid, tr.pts.size()])
	t.check(tr.core.mesh != null and tr.core.mesh.get_surface_count() == 1 and tr.halo.mesh.get_surface_count() == 1, "its line is a mesh")
	var tip := a.tip()
	var centre := tr.global_position
	var d_tip := centre.distance_to(tip)
	t.check(d_tip > 0.7 and d_tip < 1.5, "about a metre in front of the wand (%.2f m)" % d_tip)
	var n := tr.global_transform.basis.z.normalized()
	t.check(n.dot((ci.lock_point - centre).normalized()) > 0.97, "it faces the locked point (%.3f)" % n.dot((ci.lock_point - centre).normalized()))
	# The foe's eye, looking back at the caster: the stroke's left-to-right is his left-to-right, up is up.
	var foe_eye := Camera3D.new()
	foe_eye.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(foe_eye)
	foe_eye.global_position = b.f.head.global_position + Vector3(0, 0.1, 0)
	foe_eye.look_at(centre)
	var mine := Camera3D.new()
	mine.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(mine)
	mine.global_transform = c.magister.global_transform
	var last := tr.pts[tr.pts.size() - 1]
	var vee := tr.pts[tr.pts.size() - 4]
	var samples := tr.pts.duplicate()
	var basis := tr.global_transform.basis
	for eye: Camera3D in [mine, foe_eye, mine]:
		eye.current = true
		await _frames(2)
		var lft := tr.world_of(Vector2(700, 450))
		var rgt := tr.world_of(Vector2(900, 450))
		var top := tr.world_of(Vector2(800, 350))
		var bot := tr.world_of(Vector2(800, 550))
		t.check(eye.unproject_position(rgt).x > eye.unproject_position(lft).x, "pen goes right from either view")
		t.check(eye.unproject_position(top).y < eye.unproject_position(bot).y, "up remains up")
		t.check(eye.unproject_position(tr.world_of(last)).x > eye.unproject_position(tr.world_of(vee)).x, "right flick reads right")
		t.check(tr.sparks.global_position.distance_to(tr.world_of(last)) < 0.001, "lit tip follows displayed ink")
		t.check(tr.pts == samples and tr.global_transform.basis == basis, "changing the view cannot change the spell or wand")
	c.magister.current = true
	await _button(MOUSE_BUTTON_LEFT, false)
	t.check(is_instance_valid(tr) and tr.released, "released, it is still there, fading")
	var c_after := tr.global_position
	await _frames(int(0.2 * 120))
	t.check(is_instance_valid(tr) and tr.fade < 0.7 and tr.fade > 0.2, "half way out at 0.2 s (%.2f)" % (tr.fade if is_instance_valid(tr) else -1.0))
	t.check(not is_instance_valid(tr) or tr.global_position.distance_to(c_after) < 1e-4, "it stays where it was drawn")
	await _frames(int(0.3 * 120))
	t.check(not is_instance_valid(tr), "gone 0.5 s after the release")
	# A colour once the school is known (the recognizer's hook).
	await _button(MOUSE_BUTTON_LEFT, true)
	var tr2 := ci.trace
	tr2.set_trace_color(Color(1.0, 0.35, 0.1))
	t.check(tr2.color.is_equal_approx(Color(1.0, 0.35, 0.1)), "set_trace_color tints it")
	await _button(MOUSE_BUTTON_LEFT, false)
	foe_eye.queue_free()
	mine.queue_free()
	_done(c)


func test_the_wand_arm_points_at_the_locked_point() -> void:
	var c := _court()
	await _steps(90)
	var ci := c.caster
	var a: Wizard = c.wizards[0]
	var cam := c.magister
	var wand: Weapon = a.f.weapons.R
	var calm := _wand_angle(wand, c.wizards[1].f.torso.global_position)
	# Aimed a little up, at the far wall's top: the arm lifts the wand toward it.
	await _move(Vector2(0, -90))
	await _steps(30)
	await _button(MOUSE_BUTTON_LEFT, true)
	await _steps(90)
	var ang := _wand_angle(wand, ci.lock_point)
	var hand_y := a.f.hand_world("R").y
	print("   wand to the locked point %.1f deg (calm stance to the foe %.1f deg), hand at %.2f m" % [ang, calm, hand_y])
	t.check(ang < 30.0, "the wand points at the locked point within 30 degrees (%.1f)" % ang)
	await _button(MOUSE_BUTTON_LEFT, false)
	await _steps(90)
	t.check(a.aim_point == null and a.f.hand_world("R").y < hand_y, "released, the arm goes back to the calm stance")
	_done(c)

func _wand_angle(w: Weapon, at: Vector3) -> float:
	var tip := w.tip_world()
	var foot := w.global_transform * Vector3.ZERO
	return rad_to_deg((tip - foot).normalized().angle_to((at - tip).normalized()))


## (Verifier, step 2) A left-hander's wand is in his left hand: the left button draws, the trace is set from THAT wand's
## tip, and the glow sits on it.
func test_a_left_handed_wizard_draws_from_the_wand_in_his_left_hand() -> void:
	var c := _court()
	c.caster.dominant_hand = Stroke.Hand.LEFT
	await _steps(90)
	var a: Wizard = c.wizards[0]
	var wl = a.f.weapons.get("L")
	t.check(wl != null and a.f.weapons.get("R") == null, "the wand went to his left hand")
	if wl == null:
		_done(c)
		return
	var ltip: Vector3 = (wl as Weapon).tip_world()
	t.check(ltip.y > a.f.torso.global_position.y - 0.3, "standing, he holds the left wand up ahead, not hanging at the floor (tip y %.2f)" % ltip.y)
	t.check(a.tip().distance_to(ltip) < 0.01, "Wizard.tip() is the left wand's tip (%.3f m off)" % a.tip().distance_to(ltip))
	t.check(a.held_wand() == wl, "the wand he holds is the left one")
	await _button(MOUSE_BUTTON_RIGHT, true)
	t.check(not c.caster.drawing, "the right button (his empty right hand) does not draw")
	await _button(MOUSE_BUTTON_RIGHT, false)
	await _button(MOUSE_BUTTON_LEFT, true)
	t.check(c.caster.drawing and c.caster.stroke.hand == Stroke.Hand.LEFT, "the left button draws with the left hand")
	var tr := c.caster.trace
	var want := (wl as Weapon).tip_world() + tr.normal * Tuning.f("trace.distance_m")
	var off := tr.global_position - want
	off -= off.dot(Vector3.UP) * Vector3.UP   # (the glyph is lifted above the tip: trace.lift_m)
	t.check(off.length() < 0.25, "the glyph is a metre in front of the LEFT wand (%.2f m across)" % off.length())
	await _button(MOUSE_BUTTON_LEFT, false)
	_done(c)


## (Verifier, step 2) Cancelling is not casting: the middle button (and Esc, which lets the mouse go) drop the stroke
## with stroke_cancelled, never stroke_released, and the trace greys as it fades.
func test_the_middle_button_cancels_the_stroke_without_casting() -> void:
	var c := _court()
	await _steps(60)
	var ci := c.caster
	var rel := []
	var can := []
	ci.stroke_released.connect(func(s: Stroke, at: Vector3) -> void: rel.append(s))
	ci.stroke_cancelled.connect(func(s: Stroke, at: Vector3) -> void: can.append(s))
	await _button(MOUSE_BUTTON_LEFT, true)
	await _move(Vector2(30, -40))
	var tr := ci.trace
	await _button(MOUSE_BUTTON_MIDDLE, true)
	t.check(not ci.drawing and not c.magister.frozen and not ci.rune.visible, "the middle button ends the stroke and frees the camera")
	t.check(rel.is_empty() and can.size() == 1, "cancelled, not released (released %d, cancelled %d)" % [rel.size(), can.size()])
	var grey := Color.hex((Tuning.i("trace.cancel_hex") << 8) | 0xff)
	t.check(is_instance_valid(tr) and tr.color.is_equal_approx(grey), "the trace turns grey")
	await _button(MOUSE_BUTTON_MIDDLE, false)
	await _button(MOUSE_BUTTON_LEFT, false)
	t.check(rel.is_empty(), "the button coming up afterwards casts nothing")
	# Esc's path (letting the mouse go) calls the same cancel.
	await _button(MOUSE_BUTTON_LEFT, true)
	ci.cancel()
	t.check(not ci.drawing and rel.is_empty() and can.size() == 2, "cancel() drops a stroke without releasing it")
	await _button(MOUSE_BUTTON_LEFT, false)
	_done(c)


## (Verifier, step 2) No wand, no stroke: the wand's forearm cut off mid-stroke drops the stroke (nothing to cast from),
## and afterwards neither button draws (an empty hand is the Ward's, a later step).
func test_the_wand_lost_mid_stroke_cancels_and_an_empty_hand_never_draws() -> void:
	var c := _court()
	await _steps(60)
	var a: Wizard = c.wizards[0]
	var ci := c.caster
	var rel := []
	var can := []
	ci.stroke_released.connect(func(s: Stroke, at: Vector3) -> void: rel.append(s))
	ci.stroke_cancelled.connect(func(s: Stroke, at: Vector3) -> void: can.append(s))
	await _button(MOUSE_BUTTON_LEFT, true)
	await _move(Vector2(20, -20))
	t.check(ci.drawing, "drawing")
	# (Blasts on the forearm, as the verifier's test does, until it is off and the wand with it.)
	var fo: VoxelPart = a.f.arm.R.fore
	var k := 0
	while a.f.weapons.get("R") != null and k < 16:
		fo.hp = 1000.0
		var side := (fo.global_position - a.f.torso.global_position)
		side.y = 0.0
		side = side.normalized().rotated(Vector3.UP, float(k) * 2.4)
		var p := fo.global_position + side * (maxf(fo.half_ext.x, fo.half_ext.z) + 0.02)
		a.f.apply_hit(fo, {"impulse": 30.0, "type": "blunt", "hardness": 0.6, "point": p, "dir": -side, "blast": p, "blast_r": 0.14, "blast_power": 40.0, "blast_radius": 1.0})
		k += 1
		await _steps(3)
		if ci.drawing:
			await _move(Vector2(3, 3))
	t.check(a.f.weapons.get("R") == null, "the wand left his right hand")
	await _steps(2)
	t.check(not ci.drawing and not c.magister.frozen, "the stroke is dropped with the wand")
	t.check(rel.is_empty() and can.size() == 1, "cancelled, not cast (released %d, cancelled %d)" % [rel.size(), can.size()])
	await _button(MOUSE_BUTTON_LEFT, false)
	t.eq(ci.wand_hand(), -1, "no wand hand")
	for b in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		await _button(b, true)
		t.check(not ci.drawing, "with no wand, button %d draws nothing" % b)
		await _button(b, false)
	_done(c)


## A hat knocked off his head is felt in the air behind him, no wall: the lens keeps its distance and the aim goes through it.
func test_his_flying_hat_does_not_pull_the_camera_in() -> void:
	var c := _court()
	await _steps(30)
	var cam := c.caster.cam
	t.check(cam.arm_k > 0.99, "the lens stands at its full distance: %.2f" % cam.arm_k)
	var hat: WizardHat = c.wizards[0].hat
	hat.fly()
	var least := 1.0
	for i in 200:
		await _steps(1)
		least = minf(least, cam.arm_k)
	t.check(is_instance_valid(hat.body_), "the hat is off")
	t.check(least > 0.99, "and the lens never comes in: %.2f" % least)
	t.check(hat.body_.global_position.y < 0.6, "it falls to the floor: %.2f m" % hat.body_.global_position.y)
	_done(c)
	await _frames(2)


## (Verifier, step 2) Fallen rubble is cover: the crosshair's ray stops on it, and so does the camera's ball.
func test_fallen_rubble_blocks_the_lock_and_the_camera() -> void:
	var c := _court()
	await _steps(60)
	var a: Wizard = c.wizards[0]
	var b: Wizard = c.wizards[1]
	var mid := (a.f.torso.global_position + b.f.torso.global_position) * 0.5
	var box := StaticBody3D.new()
	box.collision_layer = Breakable.LAYER_RUBBLE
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
	t.check(h.collider == box, "the lock ray stops on the rubble (%s)" % h.collider)
	var from := mid - (b.f.torso.global_position - a.f.torso.global_position).normalized() * 2.0
	from.y = 1.5
	var k := c.magister.clear_k(from, from + (mid - from) * 2.0)
	t.check(k < 0.6, "the camera's ball stops short of it (k %.2f)" % k)
	box.queue_free()
	_done(c)


## (Verifier, step 2) Play clock: the samples the OS hands over in one frame are spread over that frame, in order, not
## stamped all at once (the recognizer's speed and pauses read the times).
func test_play_clock_spreads_a_frames_batch_of_samples_over_the_frame() -> void:
	var c := Courtyard.open(self, true)
	c.caster.frame_clock = false
	await _steps(60)
	await _button(MOUSE_BUTTON_LEFT, true)
	await _frames(2)
	var s := c.caster.stroke
	var n0 := s.size()
	var t_prev := s.times[n0 - 1]
	for i in 8:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(5, 0) * _win_k()
		ev.position = Vector2(get_window().size) * 0.5
		Input.parse_input_event(ev)
	OS.delay_msec(4)
	await _frames(2)
	var n1 := s.size()
	t.eq(n1 - n0, 8, "all 8 samples recorded")
	var steps := []
	var mono := true
	for k in range(n0 + 1, n1):
		steps.append(s.times[k] - (s.times[k - 1]))
		if s.times[k] <= s.times[k - 1]:
			mono = false
	var lo: float = steps.min()
	var hi: float = steps.max()
	print("     8 samples in one frame: %.5f..%.5f s apart, spread %.5f s after the previous at %.5f" % [lo, hi, s.times[n1 - 1] - t_prev, t_prev])
	t.check(mono and s.times[n0] > t_prev, "each later than the one before")
	t.check(s.times[n1 - 1] - s.times[n0] > 0.001, "spread over the frame (%.5f s), not stamped at once" % (s.times[n1 - 1] - s.times[n0]))
	t.check(hi - lo < 1e-4 + 0.05 * hi, "evenly")
	await _button(MOUSE_BUTTON_LEFT, false)
	t.check(s.released_at >= s.times[n1 - 1], "released after the last")
	_done(c)
