extends Node
const Slate := preload("res://scripts/ordan/hub/lesson_slate.gd")
var t


class Pen extends Slate:
	var now := 0.0

	func _clock() -> float:
		return now

	func mouse(at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT) -> bool:
		var event := InputEventMouseButton.new()
		event.position = at
		event.pressed = pressed
		event.button_index = button
		return handle_input(event)

	func motion(at: Vector2) -> void:
		var move := InputEventMouseMotion.new()
		move.position = at
		move.button_mask = MOUSE_BUTTON_MASK_LEFT
		handle_input(move)

	func follow(path: PackedVector2Array, tip: Vector2, bolt: bool) -> void:
		var at := path[0]
		mouse(at, true)
		for i in range(1, path.size()):
			now += 1.49 / (path.size() - 1)
			at = path[i]
			motion(at)
		if bolt:
			for i in 18:
				now += 0.22 / 18.0
				at = path[-1].lerp(tip, (i + 1) / 18.0)
				motion(at)
		mouse(at, false)


func test_the_displayed_path_is_itself_a_real_spell_anywhere_on_screen() -> void:
	var pen := Pen.new()
	add_child(pen)
	var heard := []
	pen.learned.connect(func(s: String, form: String) -> void: heard.append([s, form]))
	for school in ["fire","earth","water","air"]:
		for form in ["bolt","burst"]:
			pen.setup(school,form)
			var before := heard.size()
			var offset := Vector2(-68, 405) if form == "bolt" else Vector2(701, 185)
			var path: PackedVector2Array = Transform2D(0.0, offset) * pen._path
			pen.follow(path, pen._arrow + offset, form == "bolt")
			t.check(heard.size() == before + 1 and heard.back() == [school,form], school + " " + form + " read " + pen._detected + " " + pen._feedback)
			t.check(pen._trace.points[0] == path[0] and pen._trace.points[39] == path[39], "no viewport mirroring or box clamp")
	pen.free()


func test_release_retry_and_clear_respect_the_requested_spell() -> void:
	var pen := Pen.new()
	add_child(pen)
	var heard := []
	pen.learned.connect(func(s: String, f: String) -> void: heard.append([s, f]))
	pen.setup("water","bolt")
	var wave := pen._path.duplicate()
	pen.setup("fire","bolt")
	var at := pen._path[0]
	t.check(not pen.mouse(at, true, MOUSE_BUTTON_RIGHT), "right mouse belongs to Ward")
	pen.mouse(at, true)
	pen.mouse(at, false)
	t.check(not pen._feedback.is_empty(), "a click alone needs a larger drawing")
	pen.follow(wave, at, false)
	t.check(not pen._feedback.is_empty(), "wrong school")
	pen.follow(pen._path, at, false)
	t.check(not pen._feedback.is_empty() and heard.is_empty(), "wrong ending")
	pen.mouse(at, true)
	pen.reset()
	pen.mouse(at, false)
	t.check(heard.is_empty() and pen._trace == null, "leaving cancels a stroke")
	for i in 2:
		pen.follow(pen._path, pen._arrow, true)
	t.eq(heard, [["fire","bolt"],["fire","bolt"]], "fresh attempts each award once")
	pen.free()


func test_taking_a_breath_during_a_single_shape_preserves_the_gesture() -> void:
	var pen := Pen.new()
	add_child(pen)
	pen.setup("fire","burst")
	var attempts := 0
	var denied := 0
	var path := pen._path
	for seconds in [0.,0.012,0.06,0.2,0.4,0.5,0.8]:
		for cut in [24,40,64,80,104,120,144,152]:
			var shape := Stroke.new()
			for i in path.size():
				shape.add(Vector2(496,540)+2.14*(path[i]-Vector2(239,122)),1.49*i/160.0+(seconds if i>cut else 0.0))
			shape.released_at = 1.49+seconds
			pen._trace = shape
			var raw := pen._reader.recognize(shape)
			if not pen._matches(raw):
				denied += 1
			t.check(pen._matches(pen._read_lesson()),"pause %.3f after sample %d" % [seconds,cut])
			t.check(is_equal_approx(shape.times[-1],shape.released_at),"no changes to original timestamps")
			attempts += 1
	t.eq(attempts,56,"timing and position sweep")
	t.check(denied>0,"exercised the ordinary comma detector")
	pen.setup("fire","bolt")
	pen.follow(path,path[-1],false)
	t.check(not pen._success,"an absent flick is never invented")
	pen.free()
