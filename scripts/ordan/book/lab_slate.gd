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
	if not is_instance_valid(lab) or not is_instance_valid(lab.court) or size.x <= 0.0 or size.y <= 0.0:
		return
	var k := minf(size.x / 1280.0, size.y / 900.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE * k)
	var area := size / k
	_width = minf(380.0, area.x * 0.285)
	_lesson(Vector2(24, 26))
	var right := Vector2(area.x - 24 - _width, 26)
	_targets(right)
	_outcome(right + Vector2.DOWN * 105)
	_footer(area)


func _lesson(corner: Vector2) -> void:
	var glyphs: Array = lab.lesson_glyphs()
	var title := Loc.t(NAMES[lab.lesson_step]) if lab.lesson else Loc.t("Spell laboratory")
	var text: String = lab.instruction()
	var w := _width - 40.0
	var glyph_h := 90.0 if not glyphs.is_empty() else 0.0
	var h := 96.0 + glyph_h + _size(text, 21, w)
	var tip: String = lab.notice
	if not tip.is_empty():
		h += 10.0 + _size(tip, 19, w)
	_panel(Rect2(corner, Vector2(_width, h)))
	var pos := corner + Vector2(20, 28)
	var heading := Loc.t("Free practice")
	if lab.lesson:
		heading = Loc.t("First lesson") + "    %02d / %02d" % [mini(lab.lesson_step + 1, lab.LESSON.size()), lab.LESSON.size()]
	_line(pos, heading.to_upper(), 16, GOLD, true)
	_line(pos + Vector2.DOWN * 34, title, 30, PAPER, true)
	if not glyphs.is_empty():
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
	if lab.last.is_empty():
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
