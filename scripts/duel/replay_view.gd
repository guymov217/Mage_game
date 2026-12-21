extends Control
## The results page and its local film strip. The live match has ended
## before this surface is created. Escape from the film always returns
## to the same score page. Continue never requires watching the film.

const Archive := preload("res://scripts/duel/replay_archive.gd")
const Stage := preload("res://scripts/duel/replay_stage.gd")
const INK := Color("101724")
const EDGE := Color("876940")
const GOLD := Color("efb95f")
const PAPER := Color("ffefd1")
const SMOKE := Color("b3bed2")
const SLOT := [Color("77e5dc"), Color("f1b475")]
const RAIL := Rect2(132, 606, 1016, 33)
const VIEW := Vector2(1280, 720)

var stage := Stage.new()
var reviewing := false
var _m: DuelMatch
var _exit: Callable
var _standalone := false
var _drag := false
var _resume := false
var _leaving := false
var _hit := {}
var _pointer := Vector2(-1, -1)
var _text: Font
var _styles := {}
var _local := 0


static func open(m: DuelMatch, done: Callable, standalone := false) -> Control:
	var layer := CanvasLayer.new()
	layer.name = "DuelReview"
	layer.layer = 18
	m.add_child(layer)
	var view := new()
	view.name = "Review"
	view._m = m
	view._local = int(m.opts.get("local_slot", 0))
	view._exit = done
	view._standalone = standalone
	layer.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view._text = OrdanFonts.name_font(Loc.code())
	view.stage.attach(m)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	return view


func _scale_k() -> float:
	return maxf(0.001, minf(size.x / VIEW.x, size.y / VIEW.y))


func _local_point(point: Vector2) -> Vector2:
	return (point - size * 0.5) / _scale_k() + VIEW * 0.5


func _process(dt: float) -> void:
	if reviewing and stage.playing:
		stage.advance(dt)
		queue_redraw()


func _input(ev: InputEvent) -> void:
	if _leaving:
		return
	if ev is InputEventMouseMotion:
		_pointer = _local_point(ev.position)
		if _drag:
			_scrub()
		queue_redraw()
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_pointer = _local_point(ev.position)
		if not ev.pressed:
			if _drag:
				_scrub()
				stage.playing = _resume and stage.clock < stage.length_s()
				_drag = false
		elif reviewing and RAIL.has_point(_pointer):
			_drag = true
			_resume = stage.playing
			stage.playing = false
			_scrub()
		else:
			for id: String in _hit:
				if _hit[id].has_point(_pointer):
					_act(id)
					break
		queue_redraw()
	elif ev is InputEventKey and ev.pressed and not ev.echo:
		var code: Key = ev.physical_keycode
		if code == KEY_NONE:
			code = ev.keycode
		var controls := {KEY_ESCAPE: "back", KEY_BACKSPACE: "back", KEY_SPACE: "play", KEY_R: "play",
			KEY_ENTER: "enter", KEY_KP_ENTER: "enter", KEY_LEFT: "rewind", KEY_RIGHT: "skip",
			KEY_HOME: "home", KEY_END: "end", KEY_1: "cam0", KEY_2: "cam1", KEY_3: "cam2",
			KEY_C: "camera", KEY_TAB: "round", KEY_S: "speed"}
		if not controls.has(code):
			return
		_act(controls[code])
	elif ev is InputEventJoypadButton and ev.pressed:
		var pad := {JOY_BUTTON_B: "back", JOY_BUTTON_A: "enter", JOY_BUTTON_X: "play",
			JOY_BUTTON_Y: "camera", JOY_BUTTON_DPAD_LEFT: "rewind", JOY_BUTTON_DPAD_RIGHT: "skip",
			JOY_BUTTON_RIGHT_SHOULDER: "round", JOY_BUTTON_LEFT_SHOULDER: "speed"}
		if not pad.has(ev.button_index):
			return
		_act(pad[ev.button_index])
	else:
		return
	get_viewport().set_input_as_handled()


func _scrub() -> void:
	stage.seek(((_pointer.x - RAIL.position.x) / RAIL.size.x) * stage.length_s())


func _act(id: String) -> void:
	if _leaving:
		return
	_drag = false
	if id.begins_with("clip"):
		stage.choose_round(id.right(1).to_int())
		stage.playing = true
		reviewing = true
	elif not reviewing:
		if id == "play":
			reviewing = true
			stage.choose_round(0)
			stage.playing = true
		elif id in ["enter", "back"]:
			_leaving = true
			stage.restore()
			get_parent().queue_free()
			if _exit.is_valid():
				_exit.call_deferred()
			return
	else:
		match id:
			"back":
				reviewing = false
				stage.playing = false
				stage.camera = Stage.WIDE
				stage.choose_round(0)
			"play", "enter":
				stage.toggle()
			"speed":
				stage.speed = (stage.speed + 1) % Stage.SPEEDS.size()
			"camera":
				stage.camera = (stage.camera + 1) % 3
				stage.seek(stage.clock)
			"cam0", "cam1", "cam2":
				stage.camera = id.right(1).to_int()
				stage.seek(stage.clock)
			"round":
				stage.choose_round((stage.index + 1) % stage.reels.size())
			"rewind", "skip":
				stage.seek(stage.clock + (-5.0 if id == "rewind" else 5.0))
			"home":
				stage.seek(0.0)
			"end":
				stage.playing = false
				stage.seek(stage.length_s())
	_hit.clear()
	queue_redraw()


func _draw() -> void:
	if _leaving or not is_instance_valid(stage.eye):
		return
	_hit.clear()
	var k := _scale_k()
	if reviewing:
		_spells(k)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), Color("070c17a6"))
	draw_set_transform((size - VIEW * k) * 0.5, 0.0, Vector2.ONE * k)
	if reviewing:
		_transport()
	else:
		_results()


func _plate(r: Rect2, selected := false, hovered := false) -> void:
	var key := int(selected) * 2 + int(hovered)
	if not _styles.has(key):
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("394459f7") if hovered else (Color("3c3328f5") if selected else Color("111a2af1"))
		sb.border_color = GOLD if selected or hovered else EDGE
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(6)
		sb.shadow_size = 4
		sb.shadow_color = Color("05091588")
		_styles[key] = sb
	draw_style_box(_styles[key], r)


func _label(center: Vector2, content: String, px: int, color: Color, maximum: float) -> void:
	var width := _text.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if width > maximum:
		px = maxi(1, floori(float(px) * maximum / width))
		width = _text.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var baseline := (_text.get_ascent(px) - _text.get_descent(px)) * 0.5
	var p := (center + Vector2(-width * 0.5, baseline)).round()
	draw_string(_text, p, content, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _button(id: String, r: Rect2, caption: String, active := false, tint := PAPER) -> void:
	_hit[id] = r
	var hover := r.has_point(_pointer)
	_plate(r, active, hover)
	if caption != "":
		_label(r.get_center(), caption, 21, GOLD if hover else tint, r.size.x - 18)


func _diamond(p: Vector2, extent: float, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([p+Vector2.UP*extent, p+Vector2.RIGHT*extent,
		p+Vector2.DOWN*extent, p+Vector2.LEFT*extent]), tint)


static func _time(seconds: float) -> String:
	var n := maxi(0, floori(seconds + 0.0001))
	return "%d:%02d" % [floori(n / 60.0), n % 60]


func _results() -> void:
	var n := stage.reels.size()
	var box := Rect2(320, 195, 640, 330)
	_plate(box)
	for side in [-1.0, 1.0]:
		draw_line(Vector2(640 + side * 20, 195), Vector2(640 + side * 146, 195), GOLD, 2)
	_diamond(Vector2(640, 195), 9, GOLD)
	var outcome := "Draw" if _m.winner < 0 else ("Victory" if _m.winner == _local else "Defeat")
	_label(Vector2(640, 246), Loc.t(outcome), 49, PAPER, 520)
	_label(Vector2(640, 302), "%d   ·   %d" % [_m.score[_local], _m.score[1-_local]], 39, GOLD, 480)
	var step := 560.0 / n
	for i in n:
		var winner: int = _m.rounds[i].get("winner_slot", -1) if i < _m.rounds.size() else -1
		var chip := Rect2(364 + step * i, 349, step - 8, 65)
		_button("clip%d" % i, chip, "")
		var tint: Color = SMOKE if winner < 0 else SLOT[clampi(winner, 0, 1)]
		_label(chip.get_center() + Vector2.UP * 11, Loc.t("Round %d") % (i + 1), 21, tint, chip.size.x - 14)
		_label(chip.get_center() + Vector2.DOWN * 12, _time(Archive.duration(stage.reels[i])), 17, SMOKE, 110)
	_button("play", Rect2(364, 444, 268, 50), "R    " + Loc.t("Replay"), true, GOLD)
	var leave := Loc.t("Quit") if _standalone else Loc.t("Continue")
	_button("enter", Rect2(648, 444, 268, 50), "Enter    " + leave)


func _transport() -> void:
	_plate(Rect2(108, 558, 1064, 146))
	for i in stage.reels.size():
		_button("clip%d" % i, Rect2(130 + 157 * i, 566, 148, 34),
			Loc.t("Round %d") % (i+1), i == stage.index, GOLD if i == stage.index else PAPER)
	var d := maxf(0.001, stage.length_s())
	var now := "%s   /   %s" % [_time(stage.clock), _time(d)]
	_label(Vector2(879, 583), now, 21, PAPER, 160)
	_button("back", Rect2(970, 566, 178, 34), "Esc   " + Loc.t("Back"))
	var start := Vector2(RAIL.position.x, RAIL.get_center().y)
	draw_line(start, start + Vector2.RIGHT * RAIL.size.x, Color("475465"), 4.0)
	var cursor := start + Vector2.RIGHT * RAIL.size.x * stage.clock / d
	draw_line(start, cursor, GOLD, 4.0)
	var hover_event := ""
	var closest := 12.0
	for s in 2:
		for ev: Dictionary in stage.reel().casts[s]:
			var x := RAIL.position.x + RAIL.size.x * clampf(float(ev.t) / d, 0, 1)
			var marker := Vector2(x, start.y + (-7 if s == 0 else 7))
			_diamond(marker, 3.4, SLOT[s])
			var distance := marker.distance_to(_pointer)
			if distance < closest:
				closest = distance
				hover_event = ("A   " if s == 0 else "B   ") + String(ev.title)
	_diamond(cursor, 9.0, PAPER)
	_diamond(cursor, 4.0, GOLD)
	if RAIL.has_point(_pointer) or _drag:
		var hover_t := clampf((_pointer.x - RAIL.position.x) / RAIL.size.x, 0, 1) * d
		var half := 48.0 if hover_event.is_empty() else 190.0
		var center := Vector2(clampf(_pointer.x, half + 12, VIEW.x - half - 12), 535)
		_plate(Rect2(center - Vector2(half, 18), Vector2(half * 2, 36)))
		_label(center, (_time(hover_t) + "     " + hover_event).strip_edges(), 19, GOLD, half * 2 - 18)
	_button("play", Rect2(130, 648, 137, 42), "", true)
	var p := Vector2(157, 669)
	if stage.playing:
		for x in [-6, 2]:
			draw_rect(Rect2(p + Vector2(x, -8), Vector2(4, 16)), GOLD)
	else:
		draw_colored_polygon(PackedVector2Array([p+Vector2(-5,-9), p+Vector2(8,0), p+Vector2(-5,9)]), GOLD)
	_label(Vector2(214, 669), "Space", 19, PAPER, 76)
	_button("rewind", Rect2(276, 648, 65, 42), "−5")
	_button("skip", Rect2(350, 648, 65, 42), "+5")
	_button("speed", Rect2(424, 648, 120, 42), "S    %s×" % str(Stage.SPEEDS[stage.speed]))
	# Framed lens and two seats. The third camera follows both.
	draw_rect(Rect2(790, 661, 22, 16), GOLD, false, 1.8)
	draw_circle(Vector2(801, 669), 5.2, GOLD, false, 1.7, true)
	draw_rect(Rect2(796, 658, 10, 3), GOLD)
	_button("cam0", Rect2(829, 648, 88, 42), "1    A", stage.camera == 0, SLOT[0])
	_button("cam1", Rect2(926, 648, 88, 42), "2    B", stage.camera == 1, SLOT[1])
	_button("cam2", Rect2(1023, 648, 125, 42), "3    A + B", stage.camera == 2)


func _trail(points: PackedVector2Array, color: Color, k: float, opacity := 1.0) -> void:
	if points.size() < 2:
		return
	draw_polyline(points, Color(INK, 0.88 * opacity), 7.0 * k, true)
	draw_polyline(points, Color(color, 0.32 * opacity), 10.0 * k, true)
	draw_polyline(points, Color(color.lightened(0.26), opacity), 3.0 * k, true)


func _project(points: PackedVector3Array) -> PackedVector2Array:
	var line := PackedVector2Array()
	for p in points:
		if not p.is_finite() or stage.eye.is_position_behind(p):
			return PackedVector2Array()
		var v := stage.eye.unproject_position(p)
		if not v.is_finite() or not Rect2(-size, size * 3).has_point(v):
			return PackedVector2Array()
		line.append(v)
	return line


func _spells(k: float) -> void:
	var reel := stage.reel()
	var pair := stage.pair
	var captions := []
	var colors := []
	for s in 2:
		var tr: Dictionary = pair.a.traces[s]
		var ev := Archive.spell_at(reel, s, stage.clock, not tr.is_empty())
		colors.append(ev.get("color", tr.get("color", SLOT[s])))
		captions.append(ev)
	for i in range(maxi(0, int(pair.index) - 4), int(pair.index) + 1):
		var shots: PackedFloat32Array = reel.frames[i].shots
		for j in range(0, shots.size(), Archive.SHOT_SIZE):
			var kind := int(shots[j+1])
			var fresh: bool = i == pair.index
			if kind == 1 and not fresh:
				continue
			var line := _project(PackedVector3Array([Vector3(shots[j+2], shots[j+3], shots[j+4]),
				Vector3(shots[j+5], shots[j+6], shots[j+7])]))
			if line.is_empty():
				continue
			var color: Color = colors[int(shots[j])]
			var fade := 1.0 - 0.19 * (int(pair.index) - i)
			_trail(line, color, k, fade)
			if fresh:
				draw_circle(line[-1], 10.0 * k, Color(color, 0.46), true, -1.0, true)
				draw_circle(line[-1], 4.0 * k, PAPER, true, -1.0, true)
			if kind == 2:
				draw_arc(line[-1], (8 + (int(pair.index) - i) * 4) * k, 0, TAU, 28, Color(color, fade), 2*k, true)
	var occupied := Rect2()
	for s in 2:
		var trace: Dictionary = pair.a.traces[s]
		var stroke := _project(trace.get("pts", PackedVector3Array()))
		var tint: Color = colors[s]
		_trail(stroke, tint, k)
		var caption: Dictionary = captions[s]
		if caption.is_empty():
			continue
		var anchor := Vector2(size.x * (0.22 if s == 0 else 0.78), 82.0*k)
		if not stroke.is_empty():
			var bounds := Rect2(stroke[0], Vector2.ZERO)
			for p in stroke:
				bounds = bounds.expand(p)
			anchor = Vector2(bounds.get_center().x, bounds.position.y - 42*k)
		else:
			var world := stage.torso(s) + Vector3.UP * 1.35
			if not stage.eye.is_position_behind(world):
				anchor = stage.eye.unproject_position(world) + Vector2.UP * 28*k
		anchor.x = clampf(anchor.x, 188*k, size.x-188*k)
		anchor.y = clampf(anchor.y, 36*k, size.y-218*k)
		var rect := Rect2(anchor - Vector2(177, 25)*k, Vector2(354, 50)*k)
		if occupied.intersects(rect):
			rect.position.y += (56.0 if rect.position.y < 75*k else -56.0) * k
		occupied = rect
		_plate(rect)
		var chip := rect.position + Vector2(24, 25) * k
		_label(chip, "A" if s == 0 else "B", maxi(1, roundi(22*k)), SLOT[s], 23*k)
		var glyph: PackedVector2Array = caption.glyph
		if glyph.size() > 1:
			var box := Rect2(glyph[0], Vector2.ZERO)
			for p in glyph:
				box = box.expand(p)
			var scale_k := 31.0*k / maxf(1.0, maxf(box.size.x, box.size.y))
			var marks := PackedVector2Array()
			for p in glyph:
				marks.append(chip + Vector2.RIGHT * 34*k + (p - box.get_center()) * scale_k)
			_trail(marks, tint, 0.65*k)
		_label(rect.get_center() + Vector2.RIGHT * 36*k, caption.title, maxi(1, roundi(21*k)), tint.lightened(0.45), 252*k)
