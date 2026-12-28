extends Control
## The academy's brass and slate. Keep the middle 40 percent of the image
## clear for aiming. The chalk example uses the recognizer's actual path.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const PAPER := HubUI.PARCHMENT
const GOLD := HubUI.BRASS
const DARK := HubUI.SLATE
const MUTE := Color("a1b3c1")
const MINT := Color("97dfca")
const NAMES := ["Fire Burst", "Water Bolt", "Earth Wall", "Air Burst", "Ward", "Dodge",
	"Fire then water", "Water then fire", "Lesson complete"]
const MATERIALS := ["Wizard", "Oak", "Stone"]
var lab: Variant
var _time := 0.0
var _next := 0.0
var _font: Font
var _bold: Font
var _width := 0.0


## Keep the original five practice examples in place for the story guards.
## G and PgDown move forward through extra forms. PgUp goes back.
const ENDING := ["mark", "tether", "orbit", "tether", "mark"]
const FORMS := ENDING + ["nova", "imbue", "mark", "mark", "orbit", "orbit", "tether", "mark", "tether"]
const SCHOOL := ["Fire", "Earth", "Ice", "Earth", "Water", "Fire", "Fire", "Air", "Telekinesis",
	"Earth", "Air", "Air", "Ice", "Ice"]
const GLYPH := ["M", "square", "triangle", "square", "wave", "M", "M", "spiral", "C",
	"square", "spiral", "spiral", "triangle", "triangle"]
const STRUT := 3
const WATER_MARK := 4
const AIR_MARK := 7
const TK_MARK := 8
const EARTH_ORBIT := 9
const AIR_ORBIT := 10
const AIR_TETHER := 11
const ICE_MARK := 12
const ICE_TETHER := 13
var _skipped_mark := 0
var _skipped_orbit := 0
var practice: Courtyard
var _example := 0
var _started := 0.0
var _samples: Array[Stroke] = []


static func example(index: int) -> Stroke:
	if FORMS[index] in ["nova", "imbue"]:
		return StrokeSynth.new(94023).draw({"symbol": GLYPH[index], "ending": FORMS[index],
				"noise": 0.0, "charge_s": 0.65, "events": true})
	return StrokeSynth.new(12).draw({"symbol":GLYPH[index], "ending":FORMS[index],
		"size":0.39 if FORMS[index]=="tether" else 0.23, "speed":1.2, "noise":0.0,
		"polarity":"reversed" if index==STRUT else "normal",
		"tick_side":1, "tick_pause_s":0.23, "events":true})


static func mark_slot(school: String) -> int:
	match school:
		"water": return WATER_MARK
		"air": return AIR_MARK
		"telekinesis": return TK_MARK
		"ice": return ICE_MARK
		_: return 0


## One short reminder above the reticle, full effect beside the drawing.
static func mark_hint(slot: int, short_line := false) -> String:
	if slot == WATER_MARK:
		return Loc.t("Hit the wet mark with one Bolt. Fire clears it.")
	if slot == ICE_MARK:
		if short_line:
			return Loc.t("Ice") + "   ·   " + Loc.t("Mark") + "    →    " + Loc.t("Water Bolt")
		return Loc.t("With mana to spare, a Water Bolt stiffens one limb for 1 s. Earth shatters the ice. Fire clears the mark.")
	if slot != AIR_MARK and slot != TK_MARK:
		return Loc.t("Hit the mark with a single Bolt. Water releases steam.")
	var hit := Loc.t("Hit the mark with one basic Bolt.")
	if short_line:
		return Loc.t(SCHOOL[slot]) + "   ·   " + hit
	if slot == AIR_MARK:
		return hit + " " + Loc.t("A gust blows out from the surface and clears nearby steam. An Earth Bolt disarms the mark.")
	return hit + " " + Loc.t("The target flies in the direction of your shot.")


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo or ev.is_command_or_control_pressed() or ev.alt_pressed:
		return
	var step := 0
	if ev.physical_keycode == KEY_PAGEUP or ev.keycode == KEY_PAGEUP:
		step = -1
	elif ev.physical_keycode in [KEY_G, KEY_PAGEDOWN] or ev.keycode in [KEY_G, KEY_PAGEDOWN]:
		step = 1
	if step == 0:
		return
	var court: Courtyard = practice if practice != null else lab.court
	if not is_instance_valid(court) or court.caster.drawing or court.caster.charged():
		return
	if lab != null and (lab.lesson or lab._suspended):
		return
	var tip := _suggestion(court)
	if tip.get("waiting", false):
		return
	if not tip.is_empty():
		var marks: Node = court.get_node_or_null("SchoolMarks")
		if marks != null and marks.armed():
			_skipped_mark = marks.active_stamp().get_instance_id()
		var orbit: Node = court.get_node_or_null("SchoolOrbit")
		if orbit != null and orbit.left() > 0 and is_instance_valid(orbit.fx):
			_skipped_orbit = orbit.fx.get_instance_id()
		_example = tip.slot
	_example = posmod(_example + step, FORMS.size())
	_started = _time
	queue_redraw()
	get_viewport().set_input_as_handled()


static func card_hint(slot: int) -> String:
	match slot:
		0: return Loc.t("For a Fire Mark, draw M, pause briefly, then go down-right and up-right.")
		1: return Loc.t("For an Earth Tether, draw a clockwise square, a straight line and a small loop at its tip.")
		2: return Loc.t("Draw a triangle, then a wide flat loop below it. Release to orbit ice shards.")
		STRUT: return Loc.t("For a Strut, draw a counterclockwise square, a straight line and a small loop. It pushes the ends apart.")
		WATER_MARK: return Loc.t("For a Water Mark, draw a wave, pause briefly, then go down-right and up-right.")
		5: return Loc.t("Draw M and keep holding. You can pause to charge. Circle the whole M once and release.")
		6: return Loc.t("Draw M and keep holding. You can pause to charge. Go up a little, hook back toward your wizard and release.")
		AIR_MARK: return Loc.t("Draw a clockwise spiral, pause briefly, then go down-right and up-right.")
		TK_MARK: return Loc.t("Draw C, pause briefly, then go down-right and up-right.")
		EARTH_ORBIT: return Loc.t("Draw a clockwise square, then a wide flat loop below it.")
		AIR_ORBIT: return Loc.t("Draw a clockwise spiral, then a wide flat loop below it.")
		ICE_MARK: return Loc.t("Draw a triangle, pause briefly, then go down-right and up-right.")
		AIR_TETHER: return Loc.t("Draw a clockwise spiral, a straight line and a small loop at its tip. The wind clears steam.")
		ICE_TETHER: return Loc.t("Draw a triangle, a straight line and a small loop. The short cord pushes back for 1 s. Fire melts it.")
	return ""


static func orbit_slot(school: String) -> int:
	match school:
		"earth": return EARTH_ORBIT
		"air": return AIR_ORBIT
	return 2


static func orbit_hint(slot: int) -> String:
	match slot:
		EARTH_ORBIT: return Loc.t("Stones block weak shots and deflect stronger ones. Air knocks them away.")
		AIR_ORBIT: return Loc.t("Whirlwinds lift light shots, weaken heavy ones and clear steam.")
	return Loc.t("Move close to attack. Shards also catch bolts. Fire melts them.")


## A waiting anchor needs an immediate decision. Other effects suggest a
## card once, then let the player turn to a different spell during the cast.
func _suggestion(court: Courtyard) -> Dictionary:
	var tether: Node = court.get_node_or_null("SchoolTether")
	var marks: Node = court.get_node_or_null("SchoolMarks")
	var orbit: Node = court.get_node_or_null("SchoolOrbit")
	if tether != null and tether.state == "waiting":
		var page := STRUT if tether.brace else 1
		if tether.spec != null and tether.spec.subject == "air":
			page = AIR_TETHER
		elif tether.spec != null and tether.spec.subject == "ice":
			page = ICE_TETHER
		var hint := Loc.t("Click a second point now. Wait to push yourself away for one dash.") if tether.brace \
			else Loc.t("Click a second point now. Wait to pull yourself for one dash.")
		return {"slot": page, "hint": hint,
			"active": "%.1f s" % tether.window, "waiting": true}
	if marks != null and marks.armed():
		var stamp = marks.active_stamp()
		if stamp.get_instance_id() != _skipped_mark:
			var slot := mark_slot(stamp.dart.school)
			return {"slot": slot, "hint": mark_hint(slot), "active": "%.1f s" % stamp.remaining}
	if orbit != null and orbit.left() > 0 and is_instance_valid(orbit.fx) and orbit.fx.get_instance_id() != _skipped_orbit:
		var slot := orbit_slot(orbit.school)
		return {"slot": slot, "hint": orbit_hint(slot),
			"active": "× %d    %.1f s" % [orbit.left(), orbit.remaining]}
	return {}


## Only describe the schools already coloured on the player's line.
## An optional example does not tell us which ending they intend.
static func brush_label(court: Courtyard) -> String:
	if not court.caster.drawing:
		return ""
	var names: PackedStringArray = []
	for id: String in court.casting.part_schools:
		if not id.is_empty():
			names.append(Loc.t(id.capitalize()))
			if names.size() >= 2:
				break
	return "  ›  ".join(names)


static func example_matches(court: Courtyard, slot: int) -> bool:
	if not court.caster.drawing:
		return true
	var parts := court.casting.part_schools
	return parts.is_empty() or ((parts[0] == "" or parts[0] == SCHOOL[slot].to_lower()) and (parts.size() < 2 or parts[1].is_empty()))


func _guide(at: Vector2, court: Courtyard) -> void:
	var tip := _suggestion(court)
	var slot: int = tip.get("slot", _example)
	if tip.is_empty() and not example_matches(court, slot):
		return
	var hint: String = card_hint(slot) if tip.is_empty() else tip.hint
	var active: String = tip.get("active", "")
	var w := _width - 40.0
	_panel(Rect2(at, Vector2(_width, 179.0 + _size(hint, 19, w))))
	var pos := at + Vector2(20, 28)
	var form := Loc.t("Strut") if slot == STRUT else Loc.t(FORMS[slot].capitalize())
	_line(pos, Loc.t(SCHOOL[slot]).to_upper() + "   /   " + form, 18, MINT, true, w * 0.59)
	var next := "PgUp < %02d/%02d > G" % [slot + 1, FORMS.size()] if active.is_empty() else active
	_line(pos + Vector2(w * 0.61, 0), next, 17, GOLD, true, w * 0.39)
	_trace(pos + Vector2(w * 0.5, 61), slot, court.hud.reduce_motion)
	_wrap(pos + Vector2(0, 137), hint, 19, w, PAPER)


## Slow the two movements separately for the demonstration. Keep the optional
## rest at its sampled duration. This clock never controls the player's input.
static func _hold_split(st: Stroke, mark := false) -> int:
	# Mark examples pause for 0.23 s before the tick, shorter than a comma.
	var gap := 0.2 if mark else Tuning.f("casting.comma_pause_s")
	for i in st.size() - 1:
		if st.times[i + 1] - st.times[i] >= gap:
			return i
	return -1


static func _held_time(st: Stroke, split: int, elapsed: float) -> float:
	var pause := st.times[split + 1] - st.times[split]
	var phase := fposmod(elapsed, 3.4 + pause)
	if phase < 1.3:
		return st.times[split] * phase / 1.3
	if phase < 1.3 + pause:
		return st.times[split] + phase - 1.3
	return lerpf(st.times[split + 1], st.released_at, clampf(phase - 1.3 - pause, 0.0, 1.0))


func _trace(mid: Vector2, slot: int, still: bool) -> void:
	if _samples.is_empty():
		for i in GLYPH.size():
			_samples.append(example(i))
	var st := _samples[slot]
	var bounds := Rect2(st.points[0], Vector2.ZERO)
	for point in st.points:
		bounds = bounds.expand(point)
	var scale_px := minf(92.0 / bounds.size.y, 225.0 / bounds.size.x)
	var pts := PackedVector2Array()
	var ink := GlyphBank.color_of(GLYPH[slot]).lerp(PAPER, 0.35)
	var progress := fposmod(_time - _started, 3.3) / 2.35
	var now := st.released_at * progress
	var split := _hold_split(st, FORMS[slot] == "mark") if FORMS[slot] in ["nova", "imbue", "mark"] else -1
	if split >= 0:
		now = _held_time(st, split, _time - _started)
	var head := 0
	for i in st.size():
		pts.append(mid + (st.points[i] - bounds.get_center()) * scale_px)
		if still or st.times[i] <= now:
			head = i
	draw_polyline(pts, Color(ink, 0.42), 3.0, true)
	if head > 0:
		draw_polyline(pts.slice(0, head + 1), ink, 4.0, true)
	if split >= 0:
		draw_polyline(pts.slice(split), Color(MINT, 0.6), 3.0, true)
		if head > split:
			draw_polyline(pts.slice(split, head + 1), MINT, 4.0, true)
		var back := pts[-1].direction_to(pts[-2]) * 9.0
		draw_polyline([pts[-1] + back.rotated(0.55), pts[-1], pts[-1] + back.rotated(-0.55)], MINT, 3.0, true)
		draw_circle(pts[split], 3.0, GOLD)
	draw_circle(pts[0], 5.0, GOLD)
	draw_circle(pts[head], 3.6, Color.WHITE)
	if head < st.size() - 1 and st.times[head + 1] - st.times[head] > 0.12:
		_pause_ring(pts[head], inverse_lerp(st.times[head], st.times[head + 1], now), 12)


func _ready() -> void:
	name = "CombinationSlate"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_font = HubFonts.face()
	_bold = HubFonts.face(true)


func _process(dt: float) -> void:
	_time += dt
	if _time >= _next:
		_next = _time + 1.0 / 24.0
		queue_redraw()


func _panel(rect: Rect2) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = DARK
	style.border_color = Color(GOLD, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(5)
	style.shadow_color = Color(0,0,0,0.4)
	style.shadow_size = 7
	draw_style_box(style, rect)
	var a := rect.position + Vector2(14, 0)
	draw_line(a, a + Vector2(52, 0), GOLD, 3.0)
	draw_colored_polygon(PackedVector2Array([a + Vector2(-5, 0), a + Vector2(0, -5),
		a + Vector2(5, 0), a + Vector2(0, 5)]), GOLD)


func _line(at: Vector2, words: String, px: int, colour: Color, strong := false, limit := -1.0) -> void:
	var face := _bold if strong else _font
	var width := limit if limit > 0.0 else _width - 34.0
	while px > 13 and face.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > width:
		px -= 1
	draw_string(face, at, words, HORIZONTAL_ALIGNMENT_LEFT, width, px, colour)


func _size(words: String, px: int, width: float, strong := false) -> float:
	var font := _bold if strong else _font
	return font.get_multiline_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, width, px).y


func _wrap(at: Vector2, words: String, px: int, width: float, colour: Color, strong := false) -> void:
	draw_multiline_string(_bold if strong else _font, at, words, HORIZONTAL_ALIGNMENT_LEFT, width, px, -1, colour)


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var k := minf(size.x / 1280.0, size.y / 900.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	var area := size / k
	_width = minf(380.0, area.x * 0.285)
	if is_instance_valid(practice):
		_guide(Vector2(24, 26), practice)
		return
	if not is_instance_valid(lab) or not is_instance_valid(lab.court):
		return
	_lesson(Vector2(24, 26))
	var right := Vector2(area.x - 24 - _width, 26)
	_targets(right)
	_outcome(right + Vector2.DOWN * 105)
	_footer(area)
	if lab.lesson and lab.lesson_step in [6, 7] and lab.court.caster.drawing:
		var pen: Variant = lab.court.magister.overlay.pen
		if pen is Vector2:
			var point: Vector2 = pen / k + Vector2(30, -32)
			_pause_ring(point.clamp(Vector2.ONE * 22.0, area - Vector2.ONE * 22.0), lab.pause_progress(), 14.0)


func _lesson(corner: Vector2) -> void:
	var glyphs: Array = lab.lesson_glyphs()
	var title: String = lab.title()
	var text: String = lab.instruction()
	if not lab.lesson and not lab.court.caster.charged():
		text = Loc.t("Draw with right click") if lab.court.caster.swap_buttons else Loc.t("Draw with left click")
		var live := brush_label(lab.court)
		if not live.is_empty():
			text = live
	var w := _width - 40.0
	var sequence: bool = lab.lesson and lab.lesson_step in [1, 6, 7]
	var glyph_h := 124.0 if sequence else (90.0 if not glyphs.is_empty() else 0.0)
	var h := 96.0 + glyph_h + _size(text, 21, w)
	var tip: String = lab.notice
	if not lab.lesson and not lab.court.caster.charged():
		_guide(corner + Vector2(0, h + (10.0 + _size(tip, 19, w) if not tip.is_empty() else 0.0) + 16.0), lab.court)
	if tip.is_empty() and glyphs.size() == 2 and not lab.court.caster.charged():
		tip = Loc.t("Any ending works. For a Bolt, follow the arrow.")
	if not tip.is_empty():
		h += 10.0 + _size(tip, 19, w)
	_panel(Rect2(corner, Vector2(_width, h)))
	var pos := corner + Vector2(20, 28)
	var heading := Loc.t("Free practice")
	if lab.lesson:
		heading = Loc.t("First lesson") + "    %02d / %02d" % [mini(lab.lesson_step + 1, lab.LESSON.size()), lab.LESSON.size()]
	_line(pos, heading.to_upper(), 16, GOLD, true)
	_line(pos + Vector2.DOWN * 34, title, 30, PAPER, true)
	if sequence:
		_sequence(pos, w, glyphs)
	elif not glyphs.is_empty():
		var stride := w / float(glyphs.size())
		for i in glyphs.size():
			var sym: String = glyphs[i]
			var mid := pos + Vector2(stride * (i + 0.5), 87)
			_glyph(mid, 62.0, sym, true)
			if i > 0:
				var arrow := mid - Vector2(stride * 0.5, 0)
				draw_line(arrow - Vector2(11,0), arrow + Vector2(10,0), GOLD, 2.0)
				draw_polyline([arrow + Vector2(4,-5), arrow + Vector2(10,0), arrow + Vector2(4,5)], GOLD, 2.0)
	var body := pos + Vector2.DOWN * (62.0 + glyph_h)
	_wrap(body, text, 21, w, MINT if lab.court.caster.charged() else PAPER)
	if not tip.is_empty():
		_wrap(body + Vector2.DOWN * (_size(text, 21, w) + 10.0), tip, 19, w, GOLD)


## Demonstrate one continuous stroke. The second path starts exactly
## where the first ends. A live gauge replaces the demo during input.
func _sequence(pos: Vector2, width: float, symbols: Array) -> void:
	var pair := symbols.size() == 2
	var ci: CasterInput = lab.court.caster
	var pause_s := Tuning.f("casting.comma_pause_s")
	var period := 1.05
	var second_at := period + pause_s
	var tail_at := (second_at if pair else 0.0) + period
	var beat := fposmod(_time, tail_at + 1.1)
	var pause := clampf((beat - period) / pause_s, 0.0, 1.0)
	if ci.drawing and pair:
		pause = lab.pause_progress()
		beat = period if pause < 1.0 else second_at + fposmod(ci.stroke_time(), period)
	if ci.charged():
		pause = 1.0
		beat = tail_at + 1.0
	var span := 73.0
	var here := pos + Vector2(width * 0.37 - span * (1.0 if pair else 0.5), 120.0 if pair else 100.0)
	var joint := here
	for i in symbols.size():
		var path := GlyphBank.canonical_path(symbols[i])
		if path.size() < 2:
			return
		var col := GlyphBank.color_of(symbols[i]).lerp(PAPER, 0.28)
		var points := PackedVector2Array()
		for p in path:
			points.append(here + (p - path[0]) * span)
		var t := clampf((beat - (second_at if i else 0.0)) / period, 0.0, 1.0)
		draw_polyline(points, Color(col, 0.50), 3.0, true)
		var end := int(t * (points.size() - 1))
		if end > 0:
			draw_polyline(points.slice(0, end + 1), col, 4.0, true)
		if i == 0:
			draw_circle(points[0], 5.0, GOLD)
			joint = points[-1]
		if t > 0.0 and t < 1.0:
			draw_circle(points[end], 4.0, Color.WHITE)
		here = points[-1]
	if pair:
		_pause_ring(joint, pause, 13.0)
		_line(pos + Vector2(6, 161), "%.1f s" % pause_s, 17, MINT if pause >= 1.0 else GOLD, true, 66)
		draw_line(pos + Vector2(57, 155), joint + Vector2(-8, 16), Color(GOLD, 0.65), 1.5, true)
	# Equal horizontal and vertical components put the stroke between
	# the Wall and Raise sectors. A vertical arrow would teach Raise.
	var end := pos + Vector2(width - 20, 121)
	var tip := end - Vector2(42, 42)
	var f := clampf((beat - tail_at) / 0.2, 0.0, 1.0)
	draw_line(pos + Vector2(width - 91, 74), pos + Vector2(width - 91, 159), Color(PAPER, 0.18), 1.0)
	draw_line(end, tip, Color(MINT, 0.6), 3.0, true)
	draw_circle(end, 4, GOLD)
	draw_polyline([tip + Vector2(0, 16), tip, tip + Vector2(16, 0)], MINT, 3, true)
	if f > 0.0:
		draw_line(end, end.lerp(tip, f), MINT, 4, true)
	_line(pos + Vector2(width - 72, 152), Loc.t("Bolt"), 17, MINT, true, 72)


func _pause_ring(at: Vector2, progress: float, radius: float) -> void:
	draw_circle(at, radius + 3.0, Color(DARK, 0.9))
	draw_arc(at, radius, 0, TAU, 36, Color(GOLD, 0.5), 2.0, true)
	if progress > 0.0:
		draw_arc(at, radius, -PI/2, -PI/2 + TAU * progress, 40, MINT, 3.5, true)
	if progress >= 1.0:
		draw_polyline([at + Vector2(-6,0), at + Vector2(-2,4), at + Vector2(6,-4)], MINT, 2.5, true)
	else:
		for x in [-3, 3]:
			draw_line(at + Vector2(x, -5), at + Vector2(x, 5), GOLD, 2.5)


func _glyph(mid: Vector2, span: float, symbol: String, moving: bool) -> void:
	var path := GlyphBank.canonical_path(symbol)
	if path.size() < 2:
		return
	var col := GlyphBank.color_of(symbol).lerp(PAPER, 0.25)
	var points := PackedVector2Array()
	for v in path:
		points.append(mid + (v - Vector2.ONE * 0.5) * span)
	draw_polyline(points, Color(col, 0.55 if moving else 1.0), 3.0, true)
	if moving:
		var end := maxi(1, roundi(minf(1.0, fposmod(_time, 2.9) / 2.25) * float(path.size() - 1)))
		draw_polyline(points.slice(0, end + 1), col, 4.0, true)
		draw_circle(points[0], 5.0, GOLD)
		draw_circle(points[end], 4.0, Color.WHITE)


func _targets(at: Vector2) -> void:
	_panel(Rect2(at, Vector2(_width, 90)))
	var target: Vector3 = lab.target_point(lab.selected)
	var status := Loc.t("Press R to rebuild")
	if target.is_finite():
		var source: Fighter = lab.court.wizards[0].f
		if is_instance_valid(source.torso):
			status = Loc.t("Targets") + "    %.1f m" % target.distance_to(source.torso.global_position)
	_line(at + Vector2(20, 28), status.to_upper(), 16, GOLD, true)
	for i in MATERIALS.size():
		var x := 20.0 + i * (_width - 32.0) / 3.0
		var pos := at + Vector2(x, 65)
		var col := MINT if i == lab.selected else PAPER
		_line(pos, str(i + 1), 18, GOLD, true)
		_line(pos + Vector2(18, 0), Loc.t(MATERIALS[i]), 20, col, true, (_width - 32) / 3.0 - 20)
		if i == lab.selected:
			draw_line(pos + Vector2(0, 8), pos + Vector2(60, 8), col, 2.0)


func _outcome(at: Vector2) -> void:
	if lab.last.is_empty() or (not lab.comparing and (lab.court.caster.drawing or lab.court.caster.charged())):
		return
	var rows: Array = lab.comparison if lab.comparing else [lab.last]
	for row: Dictionary in rows:
		var title := Book.caption(row)
		var text := Book.effect(row)
		if title != Book.title(row):
			text = Book.title(row)
			var rule: Dictionary = Tuning.value("combo.duel_profiles")[row.subject + "+" + row.payload]
			if float(rule.life_s) > 0.0:
				text += "    /    %.1f s" % float(rule.life_s)
		if text == "":
			text = Loc.t("Try again and land the spell to identify it.")
		var w := _width - 40.0
		var heading := "%s   /   %s" % [Loc.t(String(row.subject).capitalize()), Loc.t(String(row.form).capitalize())]
		if row.payload != "":
			heading = Loc.t(String(row.subject).capitalize()) + "  ›  " + Loc.t(String(row.payload).capitalize()) + "   /   " + Loc.t(String(row.form).capitalize())
		var stats: Array[String] = []
		if row.has("cost"):
			stats.append(Loc.t("Mana") + " %.1f" % row.cost)
		if row.has("momentum"):
			stats.append("%.1f N·s" % row.momentum)
		if row.get("surface", "") not in ["", "none"]:
			stats.append(Loc.t(String(row.surface).capitalize()))
		var title_h := _size(title, 25, w, true)
		var h := 96.0 + title_h + _size(text, 19, w)
		_panel(Rect2(at, Vector2(_width, h)))
		var pos := at + Vector2(20, 30)
		_line(pos, heading, 18, GOLD, true, _width - 105.0)
		_wrap(pos + Vector2(0, 33), title, 25, w, PAPER, true)
		_wrap(pos + Vector2(0, 39 + title_h), text, 19, w, PAPER)
		_line(at + Vector2(20, h - 16), "    ·    ".join(stats), 17, MINT, true)
		if lab.SYMBOL.has(row.subject):
			_glyph(at + Vector2(_width - (63 if row.payload != "" else 28), 24), 20, lab.SYMBOL[row.subject], false)
		if lab.SYMBOL.has(row.payload):
			_glyph(at + Vector2(_width - 28, 24), 20, lab.SYMBOL[row.payload], false)
		at.y += h + 14.0
	if lab.comparing and rows.size() == 1:
		var hint := Loc.t("Reverse the glyphs with the same ending.")
		_panel(Rect2(at, Vector2(_width, 30 + _size(hint, 19, _width - 40))))
		_wrap(at + Vector2(20, 30), hint, 19, _width - 40, GOLD)


func _footer(area: Vector2) -> void:
	var items := [["R", "Reset"], ["L", "Lesson"], ["C", "Compare"], ["B", "Book"],
		["Enter", "Duel"], ["Esc", "Leave"]]
	var width := minf(area.x * 0.72, 880.0)
	var at := Vector2(area.x * 0.975 - width, area.y - 73.0)
	_panel(Rect2(at, Vector2(width, 49)))
	for i in items.size():
		var pos := at + Vector2(17 + float(i) * (width - 20.0) / float(items.size()), 31)
		var key: String = items[i][0]
		_line(pos, key, 18, GOLD, true)
		var space := _bold.get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		_line(pos + Vector2(space + 9.0, 0), Loc.t(items[i][1]), 19, PAPER, (width - 20.0) / items.size() - space - 18.0)


## Beside the player's trace, chalk faces the caster. The physical trace uses
## the opponent's orientation, hence the mirrored x coordinate in its frame.
static func chalk(trace: WandTrace, symbols: Array) -> void:
	var mesh := ImmediateMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 0.97, 0.89, 0.25)
	mesh.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for i in symbols.size():
		var path := GlyphBank.canonical_path(symbols[i])
		for j in range(0, path.size() - 1, 2):
			for k in [j, j + 1]:
				var p := path[k]
				mesh.surface_add_vertex(Vector3(0.39 - float(i) * 0.25 - p.x * 0.19, 0.55 - p.y * 0.19, 0.0))
	mesh.surface_end()
	var guide := MeshInstance3D.new()
	guide.mesh = mesh
	guide.layers = MagisterCam.caster_layer(0)
	guide.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	trace.add_child(guide)
