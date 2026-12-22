extends Control
## A keepsake for this visit. Only a known, locally recorded stroke
## qualifies. An opponent's demonstration cannot earn a spell on the page.
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const PAPER := Color("fff2d1")
const HONEY := Color("f2bd73")
const SKY := Color("93d7d5")
const NIGHT := Color("121829")
var score_text := ""
var spell := {}


func mount(parent: Control, scores: Array) -> void:
	name = "last_page"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_text = "%d  –  %d" % [scores[0], scores[1]]
	# Most successful discovery of the visit, with the freshest first
	# on equal hit counts. Preserve the same orientation as the book.
	for entry: Dictionary in Book.entries():
		if entry.state == "known" and entry.trace.size() >= 2 and entry.hits > int(spell.get("hits", 0)):
			spell = entry
	parent.add_child(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _line(text: String, baseline: float, nominal: float, ink: Color, bold := true) -> void:
	var font := HubFonts.face(bold)
	var px := HubFonts.size_for(nominal)
	var width := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	px = maxi(1, floori(px * minf(1.0, 486.0 / maxf(width, 1.0))))
	draw_string(font, Vector2(-248, baseline), text, HORIZONTAL_ALIGNMENT_CENTER, 496, px, ink)


func _spark(at: Vector2, radius: float, ink: Color) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(at + Vector2.from_angle(i * TAU / 8) * radius * (0.28 if i%2 else 1.0))
	draw_colored_polygon(points, ink)


func _draw() -> void:
	var fit := minf(size.x / 1600.0, size.y / 900.0)
	if fit <= 0.0:
		return
	draw_set_transform(size * Vector2(0.66, 0.50), 0, Vector2.ONE * fit)
	var panel := Rect2(-300, -323, 600, 646)
	draw_rect(panel.grow(7), Color("070818b0"))
	draw_rect(panel, NIGHT)
	draw_rect(panel, HONEY, false, 2.0)
	draw_rect(panel.grow(-13), Color(HONEY, 0.47), false, 1.2)
	for x in [-287,287]:
		for y in [-310,310]:
			_spark(Vector2(x,y), 11, HONEY)
	var at := Vector2(0, 41)
	for i in 48:
		var radial := Vector2.from_angle(i * TAU / 48.0)
		draw_line(at + radial*139, at + radial*(150 if i%4==0 else 142), HONEY, 1.4, true)
		if i%12 == 0:
			_spark(at + radial*148, 8, PAPER)
	for r in [130,136]:
		draw_arc(at,r,0,TAU,128,Color(HONEY,0.64),1.3,true)
	_line(Loc.t("Training against the academy"), -243, 31, HONEY)
	_line(score_text, -151, 84, PAPER)
	if spell.is_empty():
		_spark(at, 95, HONEY)
		_spark(at, 72, NIGHT)
		_spark(at, 30, SKY)
		_line(Loc.t("First lesson"), 247, 31, SKY)
	else:
		var trace := PackedVector2Array()
		for pair: Array in spell.trace:
			trace.append(at + (Vector2(pair[0], pair[1]) - Vector2.ONE * 0.5) * 164.0)
		var tint := Caster.school_color(spell.subject).lerp(PAPER, 0.18)
		draw_polyline(trace, Color(tint, 0.18), 18.0, true)
		draw_polyline(trace, tint, 6.0, true)
		draw_circle(trace[0], 9, NIGHT)
		draw_circle(trace[0], 6, HONEY)
		_spark(trace[-1], 11, PAPER)
		_line(Book.caption(spell), 244, 36, PAPER)
		_line(Loc.t("The Spellbook"), 282, 24, SKY, false)
