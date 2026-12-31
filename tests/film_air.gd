extends "res://tests/air_kit.gd"
## The body in the air, from the side (main.gd -- --probe film_air at --fixed-fps 120, every fifth frame drawn; not in the gate).
## SHOT=was:toss,is:spring,... ; FILM lines name the frames of each. "was": the body as it was before.
const SHOTS := {
	"push": ["push", Vector3(1, 0.35, 0), 270, PI * -0.5],
	"spring": ["spring", Vector3.ZERO, 330, PI * 0.5],
	"lift": ["lift", Vector3.ZERO, 450, PI * 0.5],
	"hands": ["toss", Vector3(3.2, 6.4, 0), 230, PI * 0.5],
	"seat": ["toss", Vector3(-2.6, 6.2, 0), 230, PI * 0.5],
	"side": ["toss", Vector3(2.4, 6.6, 0), 230, 0.0],
	"wall": ["wall", Vector3(1, 0.3, 0), 260, PI * -0.5]}
var cam: Camera3D
var rolling := false
var _spot := Vector3.INF
var _side := Vector3(0, 0, 4.7)


func _ready() -> void:
	process_priority = 1000
	get_viewport().disable_3d = true
	_run.call_deferred()


func _run() -> void:
	cam = Camera3D.new()
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cam.fov = 46.0
	add_child(cam)
	for s: String in OS.get_environment("SHOT").split(","):
		await _shot(s.split(":")[1], s.split(":")[0] == "is")
	get_tree().quit()


func _light() -> void:
	# (An open lamp by the camera: the court is a night, and this film is about a body.)
	for e: Array in [[Vector3(-3, 6, 7), 2.2], [Vector3(6, 5, 5), 1.4], [Vector3(6, 3.5, -8), 1.6]]:
		var o := OmniLight3D.new()
		o.light_energy = float(e[1])
		o.omni_range = 16.0
		o.omni_attenuation = 0.7
		o.light_color = Color(1.0, 0.93, 0.82)
		o.shadow_enabled = e[1] > 2.0
		m.court.add_child(o)
		o.global_position = e[0]


func _shot(id: String, on: bool) -> void:
	var sh: Array = SHOTS[id]
	AirBody.on = on
	await open({"headless": false})
	for layer: Node in m.find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	_light()
	for b: Node in m.court.find_children("*", "", true, false):
		if b is Breakable and (str(b.name).begins_with("CourtBell") or b.has_meta(&"ord_lantern")):
			(b as Node3D).global_position.y -= 40.0     # (nothing small between him and the camera)
	m.wizard(0).f.teleport(Vector3(-7.0, 0, -3.0))
	var at := Vector3(-1.6, 0, 2.4)
	_side = Vector3(0, 0, 4.7)
	cam.fov = 46.0
	if id == "wall":
		at = Vector3(7.0, 0, -4.8)
		_side = Vector3(-0.5, 0.1, -2.9)
		cam.fov = 58.0
	await put(at, sh[3])
	_spot = Vector3.INF
	rolling = true
	var a := Engine.get_frames_drawn()
	await steps(36)
	await throw(sh[0], sh[1], sh[2])
	rolling = false
	get_viewport().disable_3d = true
	print("FILM ", "is" if on else "was", ":", id, " ", a, " ", Engine.get_frames_drawn(), " ", f.air.landings)
	await Kit.close(self, m)


func _process(dt: float) -> void:
	if cam == null or not is_instance_valid(f) or not is_instance_valid(f.torso):
		return
	var at := f.torso.global_position
	var near := Vector3(at.x, maxf(0.8, at.y - 0.05), at.z)
	_spot = near if not _spot.is_finite() else _spot.lerp(near, 1.0 - exp(-16.0 * dt))
	cam.global_position = Vector3(_spot.x, 0.45 + _spot.y * 0.6, _spot.z) + _side
	cam.look_at(_spot)
	cam.current = true
	get_viewport().disable_3d = not rolling or Engine.get_frames_drawn() % 5 != 0
