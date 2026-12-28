extends "res://scripts/ordan/hub/lesson_panel.gd"
## A single, optional page between scenes. The drawing is practice, with
## neither a combat ending nor a deadline. Only the story notebook is updated.
signal learned(school: String)

const Story := preload("res://scripts/ordan/hub/story_glyphs.gd")
const Scrolls := preload("res://scripts/ordan/book/ink_scrolls.gd")
const START := Color("ff796c")
const CENTRE := Vector2(942,365)
const SPAN := 294.0
const CONTINUE := Rect2(961,623,246,56)
var chapter := -1
var school := ""
var pen := MOUSE_BUTTON_LEFT
var passed := false
var drawing := false
var retry := false
var stroke := PackedVector2Array()
var stencil := PackedVector2Array()
var _clock := 0.0
# Only a visual cursor. Scoring always consumes the original screen points.
var _guide_index := -1
var _guide_view := Vector2.ZERO
var _tone := GOLD
var _hint := ""
var _unit := PackedVector2Array()
static var _reader: QPointRecognizer


func setup(index: int, requested := "") -> void:
	if index < 0 or index >= Story.CHAPTERS.size():
		leave()
		return
	chapter = index
	school = Story.next_school(index) if requested.is_empty() else requested
	if school.is_empty() or Grammar.school(school).is_empty():
		leave()
		return
	process_mode = Node.PROCESS_MODE_ALWAYS
	var prefs: Variant = Save.get_value("settings", {})
	if prefs is Dictionary:
		pen = MOUSE_BUTTON_RIGHT if prefs.get("swap_buttons") == true else MOUSE_BUTTON_LEFT
		set_process(prefs.get("camera_motion") not in ["off", "reduced"])
	var symbol := String(Grammar.school(school).symbol)
	_tone = GlyphBank.color_of(symbol).lerp(PAPER, 0.36)
	_hint = Story.line(school)
	_unit = Scrolls._unit(GlyphBank.canonical_path(symbol))
	for point in _unit:
		stencil.append(CENTRE + point * SPAN)
	# Every other school's example competes. This compact, read-only bank
	# also accepts earlier drawings and never alters a player's combat calibration.
	if _reader == null:
		_reader = QPointRecognizer.new(Tuning.f("casting.qscore_zero_rms"))
		for glyph: String in GlyphShapes.all_symbols():
			_reader.add_template(GlyphBank.school_of(glyph), GlyphBank.canonical_path(glyph), GlyphBank.is_closed(glyph))
			var previous := GlyphBank.legacy_path(glyph)
			if not previous.is_empty():
				_reader.add_template(GlyphBank.school_of(glyph), previous, GlyphBank.is_closed(glyph))
	queue_redraw()


func _sample(at: Vector2) -> void:
	if not at.is_finite() or (not stroke.is_empty() and stroke[-1].distance_squared_to(at) < 1.0):
		return
	if stroke.size() >= 4096:
		stroke = QPointRecognizer.resample(stroke,512)
	stroke.append(at)
	_follow_example(at)
	queue_redraw()


func _follow_example(at: Vector2) -> void:
	if stroke.size()==1:
		_guide_index = -1
		_guide_view = size
	if _last_size!=size or _guide_view!=size or scale_ui<=0.0 or stencil.is_empty():
		_guide_index = -1
		return
	var local := (get_global_transform_with_canvas().affine_inverse() * at - corner) / scale_ui
	if stroke.size()==1:
		if local.distance_to(stencil[0])<=26.0:
			_guide_index = 0
		return
	if _guide_index<0:
		return
	# Look just ahead. A crossing, the pupil of the eye or the return
	# along the stem of a T must not advance to a later part of the stroke.
	var best := _guide_index
	var distance := local.distance_to(stencil[best])
	for i in range(best+1,mini(best+5,stencil.size())):
		var d := local.distance_to(stencil[i])
		if d < distance:
			best = i
			distance = d
	_guide_index = best if distance<=44.0 else -1


func _next_segment(tint: Color) -> void:
	var cursor := _guide_index
	var travel := 0.0
	while cursor+1<stencil.size() and travel<62.0:
		travel += stencil[cursor].distance_to(stencil[cursor+1])
		cursor += 1
	if cursor==_guide_index:
		return
	var ahead := stencil.slice(_guide_index,cursor+1)
	# Retracing a line (Light, Nature, Animation) puts the cue on top
	# of already drawn ink. A narrow dark edging keeps it legible.
	draw_polyline(ahead,INK,12.0,true)
	draw_polyline(ahead,tint,5.5,true)
	var tip := ahead[-1]
	if cursor==stencil.size()-1:
		draw_circle(tip,7.0,PAPER)
		return
	var forward := (tip-ahead[-2]).normalized()
	var wing := forward.orthogonal()*8.0
	var base := tip-forward*10.0
	draw_colored_polygon(PackedVector2Array([tip+forward*10.0,base-forward*3.0+wing*1.55,base-forward*3.0-wing*1.55]),INK)
	draw_colored_polygon(PackedVector2Array([tip+forward*6.0,base+wing*1.2,base-wing*1.2]),PAPER)


func _matches() -> bool:
	if stroke.size() < 3:
		return false
	var copy := Scrolls._unit(stroke)
	if copy.is_empty() or copy.size() != _unit.size():
		return false
	# Use the scroll's directional limits as well as the game's shape
	# comparison. Reversing the stroke would otherwise make the same cloud.
	if not Scrolls.follows(school, _unit, copy):
		return false
	var result := _reader.recognize(stroke, {"mirror":false, "min_score":0.44})
	return result.label == school


func _release() -> void:
	drawing = false
	_guide_index = -1
	passed = _matches()
	retry = not passed
	_clock = 0.0
	queue_redraw()
	if passed:
		Story.note(school)
		Sfx.ui("tick",0.24)
		learned.emit(school)


func handle_input(ev: InputEvent) -> bool:
	if leaving:
		return true
	if ev is InputEventJoypadButton or ev is InputEventKey or ev is InputEventMouseButton:
		queue_redraw()
	if ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_A:
		leave()
		return true
	if ev is InputEventMouseButton and ev.button_index == pen and not passed:
		if ev.pressed:
			if pen == MOUSE_BUTTON_LEFT and hit(ev.position) >= 0:
				return super.handle_input(ev)
			stroke.clear()
			retry = false
			drawing = true
			_sample(ev.position)
		elif drawing:
			_sample(ev.position)
			_release()
		return true
	if drawing and ev is InputEventMouseMotion:
		_sample(ev.position)
		return true
	return super.handle_input(ev)


func leave(action := "", target := -1) -> void:
	drawing = false
	_guide_index = -1
	stroke.clear()
	super.leave(action, target)


func key_press(key: Key) -> void:
	if key in [KEY_ENTER, KEY_KP_ENTER]:
		leave()


func choose(id: int) -> void:
	if id == 0:
		leave()


func _process(dt: float) -> void:
	if passed or drawing or leaving or stencil.is_empty():
		return
	var previous := floori(_clock * 30.0)
	_clock = fposmod(_clock + dt, 3.4)
	if previous != floori(_clock * 30.0):
		queue_redraw()


func _guide() -> void:
	var tint := MINT if passed else _tone
	var from := stencil[0]
	if drawing and _guide_index>=0:
		draw_polyline(stencil,Color(tint,0.32),6.0,true)
		return
	draw_polyline(stencil,Color(tint,0.30),8.0,true)
	var progress := clampf((_clock - 0.32) / 2.4, 0.0, 1.0)
	if passed or drawing or not is_processing():
		progress = 1.0
	var travel := progress * (stencil.size() - 1)
	var k := mini(floori(travel),stencil.size()-2)
	var nib := stencil[k].lerp(stencil[k+1], travel-k)
	var ink := stencil.slice(0,k+1)
	ink.append(nib)
	if progress > 0.0:
		draw_polyline(ink,Color(tint,0.15),16.0,true)
		draw_polyline(ink,tint,6.0,true)
	if passed:
		return
	# A fixed arrow near the start preserves the direction in reduced motion.
	var point := stencil[4]
	var step := (point-stencil[2]).normalized()
	var back := point-step*14.0
	draw_colored_polygon(PackedVector2Array([point+step*3.0,back+step.orthogonal()*9.0,back-step.orthogonal()*9.0]), GOLD)
	draw_circle(from, 13.0, INK)
	draw_circle(from, 9.0, START)
	if progress > 0.0 and progress < 1.0 and nib.distance_squared_to(from) > 225.0:
		draw_circle(nib, 17.0, Color(tint,0.2))
		draw_circle(nib, 9.0, INK)
		draw_circle(nib, 6.0, PAPER)


# A folded page, with a school-coloured bookmark matching the ink.
func _page_mark(at: Vector2, tint: Color) -> void:
	var paper := PackedVector2Array([at, at+Vector2(25,0), at+Vector2(36,11),
		at+Vector2(36,44),at+Vector2(0,44)])
	draw_colored_polygon(paper, PAPER)
	draw_colored_polygon(PackedVector2Array([at+Vector2(25,0),at+Vector2(36,11),at+Vector2(25,11)]), GOLD)
	for i in 3:
		draw_line(at+Vector2(7,17+6*i),at+Vector2(28 if i<2 else 15,17+6*i),INK,2.0,true)
	draw_colored_polygon(PackedVector2Array([at+Vector2(21,27),at+Vector2(30,27),
		at+Vector2(30,50),at+Vector2(25.5,45),at+Vector2(21,50)]),tint.darkened(0.25))


func _draw() -> void:
	if stencil.is_empty() or size.x <= 0.0 or size.y <= 0.0:
		return
	begin()
	draw_rect(Rect2(-corner/scale_ui,size/scale_ui),Color("070d1894"))
	plate(Rect2(150,81,1100,638))
	var tint := MINT if passed else _tone
	var heading := Loc.t("Chapter %d") % (chapter+1)
	_page_mark(Vector2(207,110),tint)
	line(heading + "    ·    " + Loc.t("Field notes"),Vector2(262,144),341,25,GOLD,true)
	draw_line(Vector2(205,175),Vector2(560,175),Color("755d42"),1.5)
	line(Loc.t(school.capitalize()),Vector2(204,260),410,58,tint,true)
	paragraph(_hint,Vector2(206,317),391,115,30,PAPER)
	if passed:
		line(Loc.t("Lesson complete"),Vector2(206,501),406,33,MINT,true)
	else:
		line(Loc.t("Practice glyph"),Vector2(206,475),403,24,GOLD,true)
		var hand := Loc.t("right") if pen==MOUSE_BUTTON_RIGHT else Loc.t("left")
		paragraph(Loc.t("Hold the %s mouse button and copy the glyph in one stroke.") % hand,Vector2(206,514),403,80,24,PAPER)
	draw_line(Vector2(636,134),Vector2(636,565),Color("61513f"),1.2)
	plate(Rect2(687,121,519,456),Color("182238"),tint.darkened(0.4))
	if passed:
		draw_circle(Vector2(942,171),19.0,MINT)
		draw_polyline(PackedVector2Array([Vector2(933,171),Vector2(940,178),Vector2(952,164)]),INK,4.0,true)
	elif not drawing:
		line(Loc.t("Start at the red dot"),Vector2(714,176),457,24,PAPER,true,true)
	_guide()
	draw_line(Vector2(205,600),Vector2(1206,600),Color("755d42"),1.5)
	var footer := Loc.t("Practice only. No mana spent.")
	if retry:
		footer = Loc.t("Draw a larger shape.") if stroke.size()<3 else Loc.t("Try the shape again.")
	line(footer, Vector2(207,660),705,25,GOLD if retry else DIM,true)
	var pad := get_parent() is HubUI and (get_parent() as HubUI).pad
	var shortcut := ("A   " if pad else "Enter   ") if passed else ("B   " if pad else "Esc   ")
	button(0,CONTINUE,shortcut + Loc.t("Continue"),passed)
	if drawing and not stroke.is_empty():
		draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
		if stroke.size() > 1:
			draw_polyline(stroke,INK,10.0,true)
			draw_polyline(stroke,GOLD,4.5,true)
		if _guide_index>=0:
			draw_set_transform(corner,0,Vector2.ONE*scale_ui)
			_next_segment(tint)
			draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
		draw_circle(stroke[0],5.5,START)
		draw_circle(stroke[-1],4.0,PAPER)
