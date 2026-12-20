extends Node3D
## The sound's demo (main.gd --probe ordan_sound_demo, for --write-movie: Godot's Movie Maker records the audio into the
## AVI): the courtyard at night through the first wizard's magister camera (3.4 m behind his head, so he is heard close).
## He walks a few steps, turns to a column and aims at it, locks, draws an M while murmuring, releases (the cast; the
## column takes the blow: a crack), draws again and cancels (the fizzle), and the column is struck down (crack, groan,
## crash, rubble). A synthetic mouse and keys drive the REAL input path (CasterInput), as in ordan_magister.
##   SOUND_LOG=path   writes the events heard (time, event, who) as JSON at the end (the spectrogram's labels)
##   BUS_WAV=dir      records the Voices, SFX and Ambience buses (AudioEffectCapture) into dir/<bus>.wav (the mix's levels)
## Quits at END.

var court: Courtyard
var cam: MagisterCam
var ci: CasterInput
var a: Wizard
var col: Breakable
var t := 0.0
var done := {}
var pen_prev := Vector2.ZERO
var turn_had := Vector2.ZERO
var caps := {}                     # bus -> [AudioEffectCapture, [PackedVector2Array chunks]]

const WALK_ON := 0.7
const WALK_OFF := 1.7
const TURN_FROM := 2.15            # the mouse swings him round to the column
const TURN_TO := 2.6
const LOCK_1 := 3.0
const DRAW_1 := 3.1
const HOLD_1 := 0.3
const STRIKE_1 := 0.22             # after the release: the cast lands on the column (a crack)
const LOCK_2 := 6.1
const DRAW_2 := 6.2
const CANCEL_2 := 7.0
const STRIKE_2 := 8.1              # the column struck down
const END := 12.2
const DUMP := 11.4                  # the log and the buses are written here too (a render killed near its end still has them)
const COLUMN := 0
## The M (px at 900 high from the crosshair; y down) with the time each point is reached: slower than a duel's, so the
## murmur has time; a short stop and the flick.
const GLYPH := [[0.0, Vector2(0, 0)], [0.32, Vector2(0, -210)], [0.64, Vector2(95, -80)], [0.96, Vector2(190, -210)],
	[1.28, Vector2(190, 0)], [1.4, Vector2(190, 0)], [1.56, Vector2(280, -75)]]
## The second stroke, given up: a wave begun and dropped.
const GLYPH2 := [[0.0, Vector2(0, 0)], [0.25, Vector2(-70, -60)], [0.5, Vector2(-10, -120)], [0.8, Vector2(-90, -170)]]


func _ready() -> void:
	seed(11)
	court = Courtyard.new()
	add_child(court)
	court.build(DisplayServer.get_name() == "headless")
	court.spawn_duelists()
	court.play()
	cam = court.magister
	ci = court.caster
	ci.frame_clock = true
	ci.capture_mouse = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	a = court.wizards[0]
	col = court.columns[COLUMN]
	if OS.get_environment("BUS_WAV") != "":
		for b: String in ["Voices", "SFX", "Ambience"]:
			var cap := AudioEffectCapture.new()
			cap.buffer_length = 1.0
			AudioServer.add_bus_effect(AudioServer.get_bus_index(b), cap)
			caps[b] = [cap, []]
	print("LOG start wizard at %s column at %s" % [a.f.torso.global_position, col.global_position])


func _physics_process(dt: float) -> void:
	t += dt


func _process(_dt: float) -> void:
	_drive()
	for b: String in caps:
		var cap: AudioEffectCapture = caps[b][0]
		var n := cap.get_frames_available()
		if n > 0:
			(caps[b][1] as Array).append(cap.get_buffer(n))
	if t >= DUMP and not done.has("dump"):
		done["dump"] = true
		_dump()
	if t >= END and not done.has("end"):
		done["end"] = true
		_finish()


func _drive() -> void:
	if t >= WALK_ON and not done.has("walk_on"):
		done["walk_on"] = true
		_key(KEY_W, true)
	if t >= WALK_OFF and not done.has("walk_off"):
		done["walk_off"] = true
		_key(KEY_W, false)
	# The turn: smoothly onto the column's middle (computed from where the camera stands), then a last fix.
	if t >= TURN_FROM and t <= TURN_TO + 0.05:
		if not done.has("turn_goal"):
			done["turn_goal"] = _aim_delta()
		var u := clampf((t - TURN_FROM) / (TURN_TO - TURN_FROM), 0.0, 1.0)
		u = u * u * (3.0 - 2.0 * u)
		var want: Vector2 = (done["turn_goal"] as Vector2) * u
		_motion(want - turn_had)
		turn_had = want
	for k in 3:
		if t >= TURN_TO + 0.12 + 0.12 * k and not done.has("aim_fix%d" % k):
			done["aim_fix%d" % k] = true
			_motion(_aim_delta())
	_stroke(1, LOCK_1, DRAW_1, GLYPH, -1.0)
	_stroke(2, LOCK_2, DRAW_2, GLYPH2, CANCEL_2)
	if done.has("rel1") and t >= float(done["rel1"]) + STRIKE_1 and not done.has("strike1"):
		done["strike1"] = true
		_strike(Tuning.f("cover.strong_hit_J"))
	if t >= STRIKE_2 and not done.has("strike2"):
		done["strike2"] = true
		_strike(Tuning.f("cover.strong_hit_J"))


func _stroke(id: int, lock_t: float, draw_t: float, glyph: Array, cancel_t: float) -> void:
	if t >= lock_t and not done.has("lock%d" % id):
		done["lock%d" % id] = true
		_button(MOUSE_BUTTON_RIGHT, true)
		pen_prev = Vector2.ZERO
		print("LOG t=%.2f lock %d at %s (on %s) from %s" % [t, id, ci.lock_point, cam.aim_hit().get("collider"), a.f.torso.global_position])
	var glen := float(glyph[glyph.size() - 1][0])
	var stop_t := draw_t + glen if cancel_t < 0.0 else minf(draw_t + glen, cancel_t)
	if t >= draw_t and t <= stop_t + 0.05 and done.has("lock%d" % id) and not done.has("rel%d" % id):
		var p := _glyph_at(glyph, t - draw_t)
		_motion(p - pen_prev)
		pen_prev = p
	if cancel_t >= 0.0:
		if t >= cancel_t and not done.has("rel%d" % id):
			done["rel%d" % id] = t
			_button(MOUSE_BUTTON_MIDDLE, true)
			_button(MOUSE_BUTTON_MIDDLE, false)
			_button(MOUSE_BUTTON_RIGHT, false)
			print("LOG t=%.2f cancel %d" % [t, id])
	elif t >= draw_t + glen + HOLD_1 and not done.has("rel%d" % id):
		done["rel%d" % id] = t
		_button(MOUSE_BUTTON_RIGHT, false)
		print("LOG t=%.2f release %d" % [t, id])


## The camera's turn (in mouse px of the viewport) that puts the crosshair on the column's middle.
func _aim_delta() -> Vector2:
	var target := col.global_position + Vector3(0.0, 2.0, 0.0)
	var d := (target - cam.global_position).normalized()
	var want_yaw := atan2(d.x, d.z)
	var want_pitch := asin(clampf(d.y, -1.0, 1.0))
	var px := deg_to_rad(Tuning.f("camera.sensitivity_deg_per_px"))
	return Vector2(-angle_difference(cam.yaw, want_yaw) / px, -(want_pitch - cam.pitch) / px)


func _strike(J: float) -> void:
	if not is_instance_valid(col) or col.broken:
		return
	var dir := col.global_position - a.f.torso.global_position
	dir.y = 0.0
	dir = dir.normalized()
	col.struck(col.global_position + Vector3(0.0, 1.6, 0.0) - dir * 0.3, J, dir)
	print("LOG t=%.2f strike broken=%s" % [t, col.broken])


func _glyph_at(glyph: Array, s: float) -> Vector2:
	var k := get_viewport().get_visible_rect().size.y / 900.0
	var prev: Array = glyph[0]
	for q: Array in glyph:
		if s <= float(q[0]):
			var span := float(q[0]) - float(prev[0])
			var u := 1.0 if span <= 0.0 else clampf((s - float(prev[0])) / span, 0.0, 1.0)
			u = u * u * (3.0 - 2.0 * u)
			return (prev[1] as Vector2).lerp(q[1], u) * k
		prev = q
	return (glyph[glyph.size() - 1][1] as Vector2) * k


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


func _button(b: int, down: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = b
	ev.pressed = down
	ev.position = Vector2(get_window().size) * 0.5
	Input.parse_input_event(ev)


func _key(k: Key, down: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = k
	ev.physical_keycode = k
	ev.pressed = down
	Input.parse_input_event(ev)


func _finish() -> void:
	_dump()
	var sd := court.sound
	if sd != null:
		print("LOG heard %d events: %s" % [sd.events_log.size(), ", ".join(sd.played())])
	print("LOG end t=%.2f column=%s pieces=%d" % [t, "down" if not is_instance_valid(col) or col.broken else "standing", Breakable.pieces.size()])
	Physique.forced = ""
	get_tree().quit(0)


func _dump() -> void:
	var sd := court.sound
	var path := OS.get_environment("SOUND_LOG")
	if path != "" and sd != null:
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify(sd.events_log, " "))
		f.close()
	var dir := OS.get_environment("BUS_WAV")
	if dir != "":
		DirAccess.make_dir_recursive_absolute(dir)
		for b: String in caps:
			var all := PackedVector2Array()
			for chunk: PackedVector2Array in caps[b][1]:
				all.append_array(chunk)
			_write_wav(dir.path_join(b + ".wav"), all)


## 32-bit float stereo WAV at the mix rate.
func _write_wav(path: String, frames: PackedVector2Array) -> void:
	var rate := int(AudioServer.get_mix_rate())
	var f := FileAccess.open(path, FileAccess.WRITE)
	var n := frames.size()
	f.store_buffer("RIFF".to_ascii_buffer())
	f.store_32(36 + n * 8)
	f.store_buffer("WAVEfmt ".to_ascii_buffer())
	f.store_32(16)
	f.store_16(3)
	f.store_16(2)
	f.store_32(rate)
	f.store_32(rate * 8)
	f.store_16(8)
	f.store_16(32)
	f.store_buffer("data".to_ascii_buffer())
	f.store_32(n * 8)
	for v in frames:
		f.store_float(v.x)
		f.store_float(v.y)
	f.close()
	print("LOG wrote %s (%d frames, %.2f s)" % [path, n, float(n) / rate])
