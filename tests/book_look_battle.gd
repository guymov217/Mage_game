extends "res://tests/favourites_sketch.gd"
## The duel of the sketch with the book of the new look in his hand.   -- --probe book_look_battle look | strip      ARENA, SHOT_DIR
const Worn := preload("res://tests/book_look_hand.gd")


func _carried() -> Held:
	return Worn.new()


func _run() -> void:
	if not OS.get_cmdline_user_args().has("look"):
		await super()
		return
	await _stage()
	await _spot()
	_open(1)
	await frames(90)
	# From close by: over his shoulder, from his left, from the foe's side.
	var his := get_viewport().get_camera_3d()
	var eye := Camera3D.new()
	m.court.add_child(eye)
	eye.current = true
	eye.fov = 42
	(panel.get_parent() as CanvasLayer).visible = false
	var w := m.wizard(0)
	var fwd := Vector3(sin(w.face_yaw), 0, cos(w.face_yaw))
	var left := -fwd.cross(Vector3.UP)
	for v: Array in [["close_a", -fwd * 1.55 + left * 0.10 + Vector3.UP * 0.22, left * 0.02], ["close_b", -fwd * 1.15 + left * 0.75 + Vector3.UP * 0.05, left * -0.05],
			["close_c", fwd * 1.3 + left * 0.45 - Vector3.UP * 0.20, Vector3.ZERO], ["close_d", -fwd * 1.5 + left * 0.35 + Vector3.UP * 0.12, left * 0.10 - Vector3.UP * 0.06]]:
		var mid := book.global_position - Vector3.UP * 0.14
		eye.look_at_from_position(mid + v[1], mid + v[2])
		book.model._clock = 0.9
		await _shot(v[0], 2)
	eye.queue_free()
	(panel.get_parent() as CanvasLayer).visible = true
	his.current = true
	get_viewport().disable_3d = true
	var ci: CasterInput = m.inputs[1]
	m.casters[1].symbols = ["M"]
	m.casters[1].pool.mana = Tuning.f("mana.max")
	_face()
	await _pen(ci, pair_stroke(m, ["M"], "bolt", 0.23, 0, 1))
	aim_at(m, m.wizard(0).f.torso.global_position, 1)
	await frames(20)
	book.model._clock = 0.9
	await _shot("battle", 4)
	get_tree().quit()
