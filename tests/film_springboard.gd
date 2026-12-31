extends "res://tests/pair_duel_kit.gd"
## A film of the Springboard (main.gd -- --probe film_springboard, at 120 frames a second): the caster's own drawn pad throws him up,
## then his rival walks onto the next one. Not in the gate. Only every fourth frame is drawn: the lines "FILM a b" name the frames.
var cam: Camera3D
var who: Fighter
var foe: Fighter
var rolling := false
var _spot := Vector3.INF


func _ready() -> void:
	t = self
	process_priority = 1000
	get_viewport().disable_3d = true
	_run.call_deferred()


func check(ok: bool, what: String) -> bool:
	if not ok:
		print("FILM not so: ", what)
	return ok


func _run() -> void:
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 52.0
	add_child(cam)
	await _shot(0)
	await _shot(1)
	get_tree().quit()


func _shot(seat: int) -> void:
	var m := await duel({"headless": false})
	await lane(m, 9.0, 3.2)
	for col: Node3D in m.court.columns:
		col.global_position.x = signf(col.global_position.x) * 8.6     # (out of the picture: he walks past just behind one)
	for layer: Node in m.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	who = m.wizard(seat).f
	foe = m.wizard(1 - seat).f
	var toward := 1.0 if seat == 0 else -1.0
	_spot = Vector3.INF
	var c := await cast_pair(m, BOOK.springboard, "bolt", who.torso.global_position.slide(UP) + Vector3(toward * 2.7, 0, 0))
	if not check(is_instance_valid(c), "the pad was cast"):
		return
	rolling = true
	var a := Engine.get_frames_drawn()
	await Kit.steps(self, 20)
	aim_at(m, foe.torso.global_position, seat)
	m.inputs[seat].move_axis = Vector2(0,1)
	for i in 420:
		await get_tree().physics_frame
		if who.torso.global_position.y > 1.9:
			m.inputs[seat].move_axis = Vector2.ZERO
	rolling = false
	get_viewport().disable_3d = true
	print("FILM ", a, " ", Engine.get_frames_drawn(), " ", c.told.keys() if is_instance_valid(c) else [])
	await Kit.close(self, m)


func _process(dt: float) -> void:
	if cam == null or not is_instance_valid(who) or not is_instance_valid(who.torso):
		return
	var at := who.torso.global_position
	var near := Vector3(at.x, 1.0 + (at.y - 1.0) * 0.62, at.z)
	_spot = near if not _spot.is_finite() else _spot.lerp(near, 1.0 - exp(-7.0 * dt))
	cam.global_position = Vector3(_spot.x - signf(_spot.x) * 0.7, 1.35, _spot.z + 4.3)   # (just inside the court's wall, looking across it)
	cam.look_at(_spot)
	cam.current = true
	get_viewport().disable_3d = not rolling or Engine.get_frames_drawn() % 4 != 0
