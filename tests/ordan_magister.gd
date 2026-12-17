extends Node3D
## Build step 2's probe (main.gd --probe ordan_magister): the courtyard through the first wizard's magister camera. A
## synthetic mouse drives the REAL input path (Input.parse_input_event of mouse buttons, mouse motion and keys, into
## CasterInput): the player sweeps the crosshair onto the foe, holds the right button (the wand's hand) to lock, draws an
## M and a flick, holds a moment and lets go; the trace fades. Then he strafes right (D) and casts the same again while
## walking at 0.7 of his pace. Deterministic: seeded, the caster on the physics clock, the pen a function of time.
##   SHOT_DIR=dir   stills: stage2_magister_view (aiming, before the lock), stage2_drawing (the flick just drawn, before the
##                  release) and, at that same paused moment, stage2_foe_view (from the foe's side, on his line of sight:
##                  he reads the M the right way round) and stage2_foe_magister (the foe's own magister camera, 12 m off)
##   MOVIE=1        no stills, the player's view only (for --write-movie), quits at 8 s
##   LEFTY=1        the caster left-handed (his wand in his left hand, the left button draws): stills named stage2_lefty_*
## Prints LOG lines (times, the lock, the stroke) and the STROKE as JSON at each release.

var court: Courtyard
var cam: MagisterCam
var ci: CasterInput
var a: Wizard
var b: Wizard
var foe_cam: MagisterCam
var side_cam: Camera3D
var t := 0.0
var shot_dir := OS.get_environment("SHOT_DIR")
var movie := OS.get_environment("MOVIE") == "1"
var lefty := OS.get_environment("LEFTY") == "1"
var done := {}
var busy := false
var pen_prev := Vector2.ZERO
var strokes := 0

## The timeline (s).
const AIM_FROM := 0.9           # the crosshair starts off to the left and up, then sweeps onto the foe
const AIM_TO := 2.1
const LOCK_1 := 2.4             # the right button down
const DRAW_1 := 2.5             # the pen starts moving
const RELEASE_HOLD := 0.15      # held still this long after the flick, then let go
const WALK_ON := 4.6            # D down (strafe right)
const LOCK_2 := 5.3
const DRAW_2 := 5.4
const WALK_OFF := 6.9
const END_MOVIE := 8.0
const END_STILLS := 4.6
const AIM_OFF := Vector2(-150.0, -60.0)   # the sweep's start, px of mouse from the foe (to the left and up)
## The M and the flick on the screen (px at 900 high, from the crosshair; y down), with the time each point is reached
## from the start of the drawing: four legs, a short stop, the flick up and to the right.
## (The pen starts at the crosshair, where the lock leaves it: the M's left foot.)
const GLYPH := [[0.0, Vector2(0, 0)], [0.22, Vector2(0, -210)], [0.44, Vector2(95, -80)], [0.66, Vector2(190, -210)], [0.88, Vector2(190, 0)],
	[0.98, Vector2(190, 0)], [1.10, Vector2(280, -75)]]


func _ready() -> void:
	seed(7)
	process_mode = Node.PROCESS_MODE_ALWAYS
	court = Courtyard.new()
	court.process_mode = Node.PROCESS_MODE_PAUSABLE   # (the probe runs on while a still pauses the courtyard)
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	court.play()
	cam = court.magister
	ci = court.caster
	ci.frame_clock = true
	ci.capture_mouse = false
	if lefty:
		ci.dominant_hand = Stroke.Hand.LEFT
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE   # (xvfb has no mouse to capture: the probe is the mouse)
	a = court.wizards[0]
	b = court.wizards[1]
	ci.stroke_released.connect(_on_released)
	foe_cam = MagisterCam.attach(b, false)
	side_cam = Camera3D.new()
	side_cam.name = "FoeSide"
	side_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	side_cam.cull_mask = MagisterCam.ALL_LAYERS & ~(MagisterCam.caster_layer(0) | MagisterCam.caster_layer(1))
	add_child(side_cam)
	print("LOG start fov %.0f dist %.2f height %.2f pitch %.1f" % [cam.fov, Tuning.f("camera.distance_m"), Tuning.f("camera.height_m"), rad_to_deg(cam.pitch)])


## Window pixels per viewport pixel (events are scaled by the stretch on their way in).
func _win_k() -> float:
	var vs := get_viewport().get_visible_rect().size
	var ws := Vector2(get_window().size)
	return ws.x / vs.x if vs.x > 0.0 else 1.0


func _motion(rel_vp: Vector2) -> void:
	if rel_vp.length_squared() < 1e-8:
		return
	var ev := InputEventMouseMotion.new()
	ev.relative = rel_vp * _win_k()
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)


func _button(down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT if lefty else MOUSE_BUTTON_RIGHT
	ev.pressed = down
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)


func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)


## Where the pen is `s` seconds into the glyph (px from the crosshair, scaled to the screen's height).
func glyph_at(s: float) -> Vector2:
	var k := get_viewport().get_visible_rect().size.y / 900.0
	var prev: Array = GLYPH[0]
	for q: Array in GLYPH:
		if s <= float(q[0]):
			var span := float(q[0]) - float(prev[0])
			var u := 1.0 if span <= 0.0 else clampf((s - float(prev[0])) / span, 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return (prev[1] as Vector2).lerp(q[1], u) * k
		prev = q
	return (GLYPH[GLYPH.size() - 1][1] as Vector2) * k


func glyph_len() -> float:
	return float(GLYPH[GLYPH.size() - 1][0])


func _physics_process(dt: float) -> void:
	if busy:
		return
	t += dt


func _process(_dt: float) -> void:
	if busy:
		return
	_drive()
	if not movie and shot_dir != "":
		_stills()
	if t >= (END_MOVIE if movie or shot_dir == "" else END_STILLS):
		print("LOG end t=%.2f strokes=%d A=%s B=%s" % [t, strokes, a.f.state, b.f.state])
		Physique.forced = ""
		get_tree().quit(0)


## The player's hand on the mouse and keys at time t (one event batch per drawn frame; the pen a function of time).
func _drive() -> void:
	# Aim: the mouse goes off to the left and up, then sweeps back onto the foe.
	if t >= AIM_FROM - 0.4 and not done.has("aim_off"):
		done["aim_off"] = true
		_motion(AIM_OFF)
	if t >= AIM_FROM and t <= AIM_TO + 0.05:
		var u := clampf((t - AIM_FROM) / (AIM_TO - AIM_FROM), 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		var want := -AIM_OFF * u
		var had: Vector2 = done.get("aim_had", Vector2.ZERO)
		_motion(want - had)
		done["aim_had"] = want
	# Then onto his chest exactly (the player's last small correction; computed from where the camera stands).
	for k in 4:
		var fix_t: float = [AIM_TO + 0.08, AIM_TO + 0.18, LOCK_2 - 0.3, LOCK_2 - 0.12][k]
		if t >= fix_t and not done.has("aim_fix%d" % k):
			done["aim_fix%d" % k] = true
			var want_d := (b.f.torso.global_position + Vector3(0, 0.12, 0) - cam.global_position).normalized()
			var want_yaw := atan2(want_d.x, want_d.z)
			var want_pitch := asin(clampf(want_d.y, -1.0, 1.0))
			var px := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
			_motion(Vector2(-angle_difference(cam.yaw, want_yaw) / px, -(want_pitch - cam.pitch) / px))
	for c in [[LOCK_1, DRAW_1, 1], [LOCK_2, DRAW_2, 2]]:
		var lock_t: float = c[0]
		var draw_t: float = c[1]
		var id: int = c[2]
		if t >= lock_t and not done.has("lock%d" % id):
			done["lock%d" % id] = true
			_button(true)
			pen_prev = Vector2.ZERO
			print("LOG t=%.2f lock %d" % [t, id])
		if t >= draw_t and t <= draw_t + glyph_len() + 0.05 and done.has("lock%d" % id):
			var p := glyph_at(t - draw_t)
			_motion(p - pen_prev)
			pen_prev = p
		if t >= draw_t + glyph_len() + RELEASE_HOLD and not done.has("rel%d" % id):
			done["rel%d" % id] = true
			_button(false)
	if t >= WALK_ON and not done.has("walk_on"):
		done["walk_on"] = true
		_key(KEY_D, true)
	if t >= WALK_OFF and not done.has("walk_off"):
		done["walk_off"] = true
		_key(KEY_D, false)


func _on_released(s: Stroke, at: Vector3) -> void:
	strokes += 1
	print("LOG t=%.2f release: %d points, %.3f s, released_at %.3f, lock (%.2f, %.2f, %.2f), walk %.2f" % [t, s.size(), s.times[s.size() - 1], s.released_at, at.x, at.y, at.z, a.move_world.length()])
	print("STROKE ", JSON.stringify(s.to_dict()))


func _stills() -> void:
	if t >= LOCK_1 - 0.15 and not done.has("stage2_magister_view"):
		done["stage2_magister_view"] = true
		print("LOG crosshair on: %s" % [cam.aim_hit().collider])
		_snap(["stage2_magister_view"])
	if t >= DRAW_1 + glyph_len() + 0.03 and not done.has("stage2_drawing"):
		done["stage2_drawing"] = true
		_snap(["stage2_drawing", "stage2_foe_view", "stage2_foe_magister"])


## The moment, paused: each named still from its camera (the player's, the foe's side, the foe's own magister camera).
func _snap(names: Array) -> void:
	busy = true
	get_tree().paused = true
	for nm: String in names:
		_use(nm)
		for i in 3:
			await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img == null:
			print("NO IMAGE ", nm)
			continue
		DirAccess.make_dir_recursive_absolute(shot_dir)
		img.save_png(shot_dir.path_join((nm.replace("stage2_", "stage2_lefty_") if lefty else nm) + ".png"))
		print("SHOT %s t=%.2f" % [nm, t])
	_use("")
	get_tree().paused = false
	busy = false


func _use(nm: String) -> void:
	cam.overlay.get_parent().visible = nm == "" or nm.begins_with("stage2_magister") or nm == "stage2_drawing"
	foe_cam.overlay.get_parent().visible = nm == "stage2_foe_magister"
	if nm == "stage2_foe_view":
		# On the foe's line of sight to the caster, nearer (5 m off the caster's trace) and at a man's eye height: the
		# glyph as the foe reads it, the caster behind it with his wand on the locked point.
		var tr: WandTrace = ci.trace if ci.trace != null else ci.last_trace
		var c: Vector3 = tr.global_position if tr != null and is_instance_valid(tr) else a.f.torso.global_position
		var eye: Vector3 = b.f.head.global_position
		var dir := (eye - c)
		dir.y = 0.0
		var at := c + dir.normalized() * 3.2 + Vector3(0, 0.4, 0) + dir.normalized().cross(Vector3.UP) * 0.5
		side_cam.global_position = at
		side_cam.look_at(c + Vector3(0, -0.12, 0))
		side_cam.fov = 50.0
		side_cam.current = true
	elif nm == "stage2_foe_magister":
		foe_cam.place(0.0)
		foe_cam.current = true
	else:
		cam.current = true
