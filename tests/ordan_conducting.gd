extends "res://tests/ordan_magister.gd"
## The conducting wand's probe (main.gd --probe ordan_conducting): build step 2's probe (ordan_magister: the same synthetic
## mouse through the real input path, the same M and flick, standing and then walking), seen from the side-front, about
## where a foe at an angle stands (3-4 m off, a little above the arm): the wand's tip tracing the glyph small, the thread of
## light to the line, the release and the arm settling back.
##   MOVIE=1        the side-front view only (for --write-movie), quits at 8 s
##   SHOT_DIR=dir   stills at the middle of the first M: stage2b_magister_conducting (the player's own view, from behind)
##                  and stage2b_side_conducting (the side-front view)
## Prints the tip's offset from where the wand points and the wand's angle off the locked point (CONDUCT lines).

var front: Camera3D
var _front_at := Vector3.INF
const MID_M := 0.5   # s into the M: the stills (on its second leg, the tip well off the middle)


func _ready() -> void:
	super._ready()
	front = Camera3D.new()
	front.name = "SideFront"
	front.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	front.cull_mask = MagisterCam.ALL_LAYERS & ~(MagisterCam.caster_layer(0) | MagisterCam.caster_layer(1))
	front.fov = 42.0
	add_child(front)
	_place_front(1.0)
	if movie:
		front.current = true


## 2.4 m ahead of him toward the foe and 2.4 m out to his wand's side, 0.55 m over his shoulders, looking at his wand
## hand and the glyph in front of it; it follows him as he walks.
func _place_front(k: float) -> void:
	if a == null or a.f == null or a.f.torso == null:
		return
	var tor := a.f.torso.global_position
	var fwd := Vector3(sin(a.face_yaw), 0.0, cos(a.face_yaw))
	var side := fwd.cross(Vector3.UP)   # (his right, facing fwd)
	if lefty:
		side = -side
	var want := tor + fwd * 2.4 - side * 2.4 + Vector3(0, 0.75, 0)
	_front_at = want if _front_at == Vector3.INF else _front_at.lerp(want, k)
	front.global_position = _front_at
	front.look_at(tor + fwd * 0.55 + Vector3(0, 0.25, 0) - side * 0.1)


func _process(dt: float) -> void:
	super._process(dt)
	if busy:
		return
	_place_front(clampf(dt * 2.0, 0.0, 1.0))
	if a != null and a.conduct != null and a.aim_point != null and Engine.get_process_frames() % 4 == 0:
		print("CONDUCT t=%.2f tip_off %.3f m hold %.2f off_lock %.1f deg" % [t, a.conduct.off.length(), a.conduct.hold, a.conduct.off_deg])


func _stills() -> void:
	if t >= DRAW_1 + MID_M and not done.has("stage2b"):
		done["stage2b"] = true
		_snap(["stage2b_magister_conducting", "stage2b_side_conducting"])
	if t >= DRAW_1 + MID_M + 0.4 and not done.has("quit"):
		done["quit"] = true
		print("LOG stills done")
		Physique.forced = ""
		get_tree().quit(0)


func _use(nm: String) -> void:
	cam.overlay.get_parent().visible = nm == "" or nm == "stage2b_magister_conducting"
	foe_cam.overlay.get_parent().visible = false
	if nm == "stage2b_side_conducting":
		front.current = true
	elif movie:
		front.current = true
	else:
		cam.current = true
