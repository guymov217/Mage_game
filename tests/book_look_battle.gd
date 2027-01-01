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
		await _shot(v[0], 2)
	await _rack(eye, w, fwd)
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
	await _shot("battle", 4)
	get_tree().quit()


const Stand := preload("res://scripts/ordan/book/book_stand.gd")
const Sheet := preload("res://tests/book_look.gd")
const Relics := preload("res://scripts/ordan/maps/relic_models.gd")


## Twelve spells on the pages of six such books on a rack in the square, in its evening light; then the book among the map's own things.
func _rack(eye: Camera3D, w: Wizard, fwd: Vector3) -> void:
	var rack := Node3D.new()
	rack.add_child(Worn.Model.Art.make("spellbook_rack"))
	m.court.add_child(rack)
	var turn := Basis.looking_at(fwd, Vector3.UP)
	var feet := Vector3(w.f.torso.global_position.x, 0, w.f.torso.global_position.z)
	rack.transform = Transform3D(turn * Basis(Vector3.RIGHT, -0.20), feet + fwd * 3.9 + Vector3.UP * 1.36)
	for i in 6:
		var b := Worn.Model.new()
		rack.add_child(b)
		b.position = Vector3((i % 3 - 1) * 1.165, 0.445 - 0.87 * (i / 3), 0.155)
		for side in 2:
			var e: Array = Sheet.TWELVE[i * 2 + side]
			b.show_one(side, {"school_a": e[0], "school_b": e[1], "form": e[2]}, Stand.spoken(e[0], e[1], e[2]))
	eye.fov = 42
	eye.look_at_from_position(rack.to_global(Vector3(0, 0.02, 2.66)), rack.to_global(Vector3(0, -0.02, 0)))
	await _shot("symbols", 3)
	rack.queue_free()
	var row := Node3D.new()
	m.court.add_child(row)
	row.transform = Transform3D(turn, feet + fwd * 4.2)
	var cabinet := Worn.Model.Art.make("party_study")
	if cabinet != null:
		row.add_child(cabinet)
		cabinet.position = Vector3(-1.75, 0, 0)
	var sign := Node3D.new()
	row.add_child(sign)
	Relics.dress(sign, "sign_bell_market")
	sign.position = Vector3(1.9, 1.3, 0)
	sign.scale = Vector3.ONE * 0.7
	var stand := Stand.new()
	row.add_child(stand)
	stand.book.show_spell(panel.cards[1])
	stand.book.set_ribbons(panel.cards, 1)
	eye.look_at_from_position(row.to_global(Vector3(0, 1.75, 3.1)), row.to_global(Vector3(0, 1.05, 0)))
	await _shot("beside", 3)
	row.queue_free()
