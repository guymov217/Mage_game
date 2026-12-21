extends Control
## The example is a reference, never a tracing constraint. Coordinates stay
## in the viewport's x-right, y-down space all the way into the recognizer.
signal learned(school: String, form_id: String)

const GOLD := Color("ffc462")
const PAPER := Color("f8e7c9")
const MINT := Color("94e9da")
const ROSE := Color("ff796c")
const INK := Color("121627f5")
const MUTED := Color("b5bed4")
const PANEL := Vector2(478, 270)
const MARGIN := Vector2(15, 14)
var _reader: Recognizer
var _school := ""
var _form := ""
var _symbol := ""
var _path := PackedVector2Array()
var _arrow := Vector2.ZERO
var _tint := PAPER
var _trace: Stroke
var _drawing := false
var _origin := 0.0
var _beat := 0.0
var _shown := 0.0
var _success := false
var _feedback := ""
var _detected := ""
var _next_live := 0.0


func setup(school: String, form_id: String) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_school = school
	_form = form_id
	_symbol = Grammar.school(school).symbol
	_tint = GlyphBank.color_of(_symbol).lerp(PAPER, 0.32)
	if _reader == null:
		# Keep the other known shapes in the running so a different
		# school can never pass merely because this lesson asks for one.
		_reader = Recognizer.new(GlyphBank.mvp_symbols())
	_build_guide()
	reset()


func reset() -> void:
	_trace = null
	_drawing = false
	_success = false
	_feedback = ""
	_detected = ""
	_beat = 0.0
	_shown = 0.0
	queue_redraw()


func _build_guide() -> void:
	var points := GlyphShapes.build(_symbol)
	var bounds := Rect2(points[0], Vector2.ZERO)
	var length := 0.0
	for i in points.size():
		bounds = bounds.expand(points[i])
		if i > 0:
			length += points[i].distance_to(points[i - 1])
	var end := points[-1]
	var direction := Vector2(1, -1) if _school == "fire" else Vector2(-1, -1)
	var tip := end + direction.normalized() * bounds.size.length() * 0.65 if _form == "bolt" else end
	bounds = bounds.expand(tip)
	var scale_px := minf(328.0 / bounds.size.x, 130.0 / bounds.size.y)
	var offset := Vector2(PANEL.x * 0.5, 122.0) - bounds.get_center() * scale_px
	_arrow = offset + tip * scale_px
	# Equal arc length makes the animated pen move at constant speed,
	# including long square sides and the centre of the spiral.
	_path.clear()
	var cursor := 1
	var covered := 0.0
	for i in 161:
		var at := length * i / 160.0
		var span := points[cursor - 1].distance_to(points[cursor])
		while cursor + 1 < points.size() and covered + span < at:
			covered += span
			cursor += 1
			span = points[cursor - 1].distance_to(points[cursor])
		var fraction := clampf((at - covered) / maxf(span, 0.000001), 0.0, 1.0)
		_path.append(offset + points[cursor - 1].lerp(points[cursor], fraction) * scale_px)
	_path[-1] = offset + end * scale_px


func _clock() -> float:
	return Time.get_ticks_usec() / 1000000.0


func handle_input(event: InputEvent) -> bool:
	if _reader == null or not visible:
		return false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			reset()
			_origin = _clock()
			_trace = Stroke.new()
			_trace.screen_size = get_viewport_rect().size.max(Vector2.ONE)
			_trace.crosshair = _trace.screen_size * 0.5
			_trace.caster_screen = _trace.screen_size * Vector2(0.5, 0.845)
			_trace.add(event.position, 0.0)
			_drawing = true
			_next_live = 0.08
		elif _drawing:
			_sample(event.position)
			_release()
		return true
	if event is InputEventMouseMotion and _drawing:
		_sample(event.position)
		return true
	return false


func _sample(at: Vector2) -> void:
	if at != _trace.points[-1]:
		_trace.add(at, maxf(_trace.times[-1], _clock() - _origin))
	queue_redraw()


func _matches(r: RecognitionResult) -> bool:
	var g := r.subject()
	return not r.echo and r.quality == RecognitionResult.Quality.CLEAN and r.glyphs.size() == 1 \
			and g.school == _school and g.polarity == RecognitionResult.Polarity.NORMAL and r.ending == _form


## One-symbol lessons have no commas. If a pupil paused in the middle of
## the shape, try the SAME path again with idle gaps shortened. Only do so
## between closely spaced samples, never speed up a jump to fake a flick.
## No changes to the real stroke or to normal casting and combos.
func _read_lesson() -> RecognitionResult:
	var raw := _reader.recognize(_trace)
	if _matches(raw) or raw.echo or _trace.size() < 2:
		return raw
	var pause := Tuning.f("casting.comma_pause_s")
	var limit := Tuning.f("casting.dot_pause_min_s")
	var times := _trace.times.duplicate()
	var cut := 0.0
	var typical := _trace.points[0].distance_to(_trace.points[1])
	for i in range(1, times.size()):
		var gap := _trace.times[i] - _trace.times[i-1]
		var dist := _trace.points[i].distance_to(_trace.points[i-1])
		# A large motion is intentional. A long gap in an otherwise
		# continuous line may also be a delayed mouse event.
		if gap >= pause - limit and dist <= typical * 2.0:
			cut += gap - limit
		else:
			typical = lerpf(typical,dist,0.25)
		times[i] = _trace.times[i] - cut
	if cut <= 0:
		return raw
	var joined := Stroke.new()
	joined.points = _trace.points
	joined.times = times
	joined.screen_size = _trace.screen_size
	joined.caster_screen = _trace.caster_screen
	joined.crosshair = _trace.crosshair
	joined.released_at = _trace.released_at - cut
	var again := _reader.recognize(joined)
	return again if _matches(again) else raw


func _release() -> void:
	_drawing = false
	_trace.released_at = maxf(_trace.times[-1], _clock() - _origin)
	var r := _read_lesson()
	_detected = ""
	var glyph := r.subject()
	if glyph != null:
		_detected = Loc.t(glyph.school.capitalize()) + "   /   " + Loc.t(r.ending.capitalize())
	if r.echo:
		_feedback = Loc.t("Draw a larger shape.")
	elif r.glyphs.size() > 1:
		_feedback = Loc.t("One glyph")
	elif glyph != null and glyph.polarity != RecognitionResult.Polarity.NORMAL:
		_feedback = Loc.t("Start at the red dot")
	elif glyph == null or r.quality != RecognitionResult.Quality.CLEAN or glyph.school != _school:
		_feedback = Loc.t("Try the shape again.")
	elif r.ending != _form:
		_feedback = _finish_hint()
	else:
		_success = true
		_feedback = Loc.t("Spell learned")
	_shown = 1.2
	_beat = 0.0
	queue_redraw()
	# The teacher may call setup() with the next exercise in this signal.
	if _success:
		learned.emit(_school, _form)


func _finish_hint() -> String:
	return Loc.t("Follow the gold arrow quickly, then release.") if _form == "bolt" else Loc.t("Release at the end of the shape.")


func _process(dt: float) -> void:
	if not is_visible_in_tree() or _reader == null:
		return
	_beat = fposmod(_beat + dt, 2.45)
	_shown = maxf(0.0, _shown - dt)
	if _drawing and _clock() - _origin >= _next_live:
		_next_live = _clock() - _origin + 0.11
		var live := _reader.live(_trace)
		_detected = Loc.t(live.school.capitalize()) if live.confidence >= 0.55 else ""
	queue_redraw()


func _line(value: String, rect: Rect2, px: int, color: Color, alignment := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := HubFonts.face(true)
	px = HubFonts.size_for(px)
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	px = mini(px, maxi(11, floori(px * rect.size.x / maxf(width, 1.0))))
	draw_string(font, rect.position, value, alignment, int(rect.size.x), px, color)


func _draw() -> void:
	if _path.is_empty():
		return
	var vs := get_viewport_rect().size
	var factor := minf(vs.x / 1400.0, vs.y / 790.0)
	draw_set_transform(Vector2(vs.x - (PANEL.x + MARGIN.x) * factor, MARGIN.y * factor), 0.0, Vector2.ONE * factor)
	draw_rect(Rect2(Vector2.ZERO, PANEL), INK)
	draw_rect(Rect2(Vector2.ZERO, PANEL), Color("956e37"), false, 1.5)
	draw_line(Vector2(16, 43), Vector2(462, 43), Color("364057"), 1.0)
	draw_line(Vector2(16, 201), Vector2(462, 201), Color("364057"), 1.0)
	_line(Loc.t(_school.capitalize()) + "   /   " + Loc.t(_form.capitalize()), Rect2(17, 30, 225, 24), 23, PAPER)
	var status := _detected if not _detected.is_empty() else Loc.t("Start at the red dot")
	var ink := MINT if _success else (ROSE if not _feedback.is_empty() else GOLD)
	_line(status, Rect2(248, 29, 212, 22), 18, ink, HORIZONTAL_ALIGNMENT_RIGHT)
	_guide()
	_line(Loc.t("Hold the left mouse button. Draw anywhere."), Rect2(16, 227, 446, 24), 19, MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_line(_feedback if not _feedback.is_empty() else _finish_hint(), Rect2(16, 253, 446, 24), 20, ink, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform_matrix(get_global_transform_with_canvas().affine_inverse())
	if _trace == null or (not _drawing and _shown <= 0.0):
		return
	var a := 1.0 if _drawing else minf(1.0, _shown * 2.0)
	var color := _tint if _drawing else ink
	if _trace.size() > 1:
		draw_polyline(_trace.points, Color(INK, a * 0.7), maxf(4.5, 8.0 * factor), true)
		draw_polyline(_trace.points, Color(color, a), maxf(2.0, 4.0 * factor), true)
	draw_circle(_trace.points[0], 5.0 * factor, Color(ROSE, a), true, -1, true)
	draw_circle(_trace.points[-1], 4.0 * factor, Color(PAPER, a), true, -1, true)


func _guide() -> void:
	var progress := clampf((_beat - 0.22) / 1.49, 0.0, 1.0)
	var idx := int((_path.size() - 1) * progress)
	var pen := _path[idx]
	draw_polyline(_path, Color(_tint, 0.32), 4.0, true)
	if idx > 0:
		draw_polyline(_path.slice(0, idx + 1), _tint, 4.5, true)
	if _form == "bolt":
		var flick := clampf((_beat - 1.71) / 0.22, 0.0, 1.0)
		var dir := _path[-1].direction_to(_arrow)
		var base := _arrow - dir * 13.0
		var wing := dir.orthogonal() * 7.0
		draw_line(_path[-1], _arrow, Color(GOLD, 0.55), 3.0, true)
		draw_colored_polygon(PackedVector2Array([_arrow, base + wing, base - wing]), GOLD)
		if flick > 0.0:
			pen = _path[-1].lerp(_arrow, flick)
			draw_line(_path[-1], pen, GOLD, 4.0, true)
	draw_circle(_path[0], 8.0, INK, true, -1, true)
	draw_circle(_path[0], 6.0, ROSE, true, -1, true)
	if _beat > 0.22:
		draw_circle(pen, 9.0, Color(PAPER, 0.14), true, -1, true)
		draw_circle(pen, 4.0, PAPER, true, -1, true)
