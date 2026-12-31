extends "res://tests/duel_a_kit.gd"
## Guy: "Left button draws, Ward is on the right. What I draw is painted the way my hand went, no mirror, and no frame limits how
## big I draw." The shipped defaults, with real mouse events, seen through the real camera.


func _press(code: MouseButton, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = code
	e.pressed = down
	e.position = get_viewport().get_visible_rect().size * 0.5
	get_viewport().push_input(e, true)


func _move(v: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.relative = v
	e.position = get_viewport().get_visible_rect().size * 0.5
	get_viewport().push_input(e, true)


## Where the pen's point `p` is painted, on the screen.
func _painted(c: Courtyard, p: Vector2) -> Vector2:
	return c.caster.cam.unproject_position(c.caster.trace.world_of(p))


func test_left_draws_and_right_wards() -> void:
	var c := court()
	await frames(45)
	var ci := c.caster
	var wards := []
	ci.ward_button.connect(func(down: bool) -> void: wards.append(down))
	t.check(not ci.swap_buttons, "the buttons as shipped")
	_press(MOUSE_BUTTON_RIGHT, true)
	t.check(not ci.drawing and wards == [true], "right raises the Ward and draws nothing %s" % [wards])
	_press(MOUSE_BUTTON_RIGHT, false)
	t.eq(wards, [true, false], "and lowers it")
	await frames(20)
	_press(MOUSE_BUTTON_LEFT, true)
	t.check(ci.drawing and wards.size() == 2, "left draws, and is no Ward")
	ci.cancel("button")
	_press(MOUSE_BUTTON_LEFT, false)
	done(c)
	await frames(2)


func test_the_line_goes_where_the_hand_goes() -> void:
	for wand_side in [1, 0]:
		var c := court()
		c.caster.dominant_hand = wand_side
		await frames(45)
		var ci := c.caster
		_press(MOUSE_BUTTON_LEFT, true)
		if not t.check(ci.drawing, "a stroke with the hand %d" % wand_side):
			done(c)
			return
		for v: Vector2 in [Vector2(90, 0), Vector2(0, -90), Vector2(-60, 0), Vector2(0, 70), Vector2(50, -50)]:
			var from := ci.pen
			_move(v)
			await frames(4)
			var line := _painted(c, ci.pen) - _painted(c, from)
			t.check(line.length() > 3.0 and line.normalized().dot(v.normalized()) > 0.96,
				"hand %d: moved %s, painted %s" % [wand_side, v, line])
		ci.cancel("button")
		_press(MOUSE_BUTTON_LEFT, false)
		done(c)
		await frames(2)


## Two screens wide: every sample is kept as drawn, and the painted line stays whole on the screen, one shape at one scale.
func test_no_frame_limits_the_size() -> void:
	var c := court()
	await frames(45)
	var ci := c.caster
	var screen := get_viewport().get_visible_rect().size
	_press(MOUSE_BUTTON_LEFT, true)
	var start := ci.pen
	var way := PackedVector2Array([start])
	for corner: Vector2 in [Vector2(1, 0), Vector2(0, 1), Vector2(-2, 0), Vector2(0, -2), Vector2(2, 0)]:
		for i in 10:
			_move(corner * screen.y * 0.1)
			way.append(ci.pen)
		await frames(3)
	t.check(ci.drawing, "still one stroke")
	t.check(absf(ci.pen.x - start.x - screen.y) < 1.0, "the pen is a whole screen's height to the right")
	t.check(absf(ci.pen.y - start.y + screen.y) < 1.0, "and one up: nothing stopped it")
	var kept := ci.stroke.points
	var far := 0.0
	for p in kept:
		far = maxf(far, (p - start).length())
	t.check(far > screen.y * 1.35, "the reader gets the full size (%.0f px)" % far)
	var a := _painted(c, way[10])
	var across := _painted(c, way[40]).distance_to(_painted(c, way[20]))
	var down := _painted(c, way[40]).distance_to(_painted(c, way[60]) if way.size() > 60 else a)
	for p in way:
		var q := _painted(c, p)
		if not t.check(Rect2(Vector2.ZERO, screen).grow(2.0).has_point(q), "painted on the screen %s" % q):
			break
	t.check(across > 40.0 and down > 0.0, "and large (%.0f px)" % across)
	ci.cancel("button")
	_press(MOUSE_BUTTON_LEFT, false)
	done(c)
	await frames(2)
