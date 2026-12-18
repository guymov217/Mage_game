extends CanvasLayer
## A book that can be opened mid-fight. Only this layer processes while it is
## open. Closing it returns to the same simulation tick and crosshair.
signal chosen(room: int)

const View = preload("res://scripts/creatures/trial_view.gd")
const ROWS := 10
const PAGE := Color("111a30")
const EDGE := Color("423950")
const DIM := Color("adb9cc")
var director: CreatureDirector
var selected := 0
var _canvas: Control
var _font: Font
var _text := {}
var _book := {}
var _closing := false
var _titles: Array[String] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 30
	selected = director.room
	for row: Dictionary in CreatureDirector.encounters():
		_titles.append(director.label_for(row.id))
	_font = OrdanFonts.name_font()
	_text = View.strings()
	_book = Save.get_value("ordan_bestiary", {})
	_canvas = Control.new()
	add_child(_canvas)
	_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_canvas.draw.connect(_paint)
	for key: String in director.yard.caster.keys:
		director.yard.caster.keys[key] = false
	director.guard_button = 0
	director.squeezing = false
	get_tree().paused = true


func _exit_tree() -> void:
	get_tree().paused = false


func _input(event: InputEvent) -> void:
	if _closing or not event is InputEventKey or not event.pressed:
		return
	get_viewport().set_input_as_handled()
	var count := CreatureDirector.encounters().size()
	match event.keycode:
		KEY_TAB, KEY_ESCAPE:
			if not event.echo:
				_closing = true
				queue_free()
		KEY_ENTER, KEY_KP_ENTER:
			if not event.echo:
				_closing = true
				chosen.emit(selected)
				queue_free()
		KEY_UP: selected = wrapi(selected - 1, 0, count)
		KEY_DOWN: selected = wrapi(selected + 1, 0, count)
		KEY_LEFT, KEY_RIGHT:
			selected = selected - ROWS if selected >= ROWS else mini(selected + ROWS, count - 1)
		KEY_HOME: selected = 0
		KEY_END: selected = count - 1
	if not _closing:
		_canvas.queue_redraw()


func _word(key: String) -> String:
	return _text.get(key, key)


func _line(s: String, at: Vector2, height: int, width: float, tint: Color, center := false) -> void:
	var required := _font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, height).x
	if required > width:
		height = maxi(12, floori(height * width / required))
	var align := HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	_canvas.draw_string(_font, at, s, align, width, height, tint)


func _paint() -> void:
	if _closing:
		return
	var size := _canvas.size
	var rows := CreatureDirector.encounters()
	var factor := minf(size.x / 1160.0, size.y / 820.0)
	_canvas.draw_rect(Rect2(Vector2.ZERO, size), Color("030513cc"))
	_canvas.draw_set_transform(size * 0.5 - Vector2(540, 370) * factor, 0.0, Vector2.ONE * factor)
	_canvas.draw_rect(Rect2(0, 0, 1080, 740), PAGE)
	_canvas.draw_rect(Rect2(0, 0, 1080, 740), View.GOLD, false, 2)
	_canvas.draw_line(Vector2(540, 103), Vector2(540, 606), EDGE, 2)
	_line(_word("Bestiary"), Vector2(46, 64), 43, 530, View.GOLD)
	_line("%s    %02d / %02d" % [_word("Clear"), _book.size(), rows.size()], Vector2(744, 60), 25, 284, View.MINT, true)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var point := Vector2(32 + (i / ROWS) * 514, 99 + (i % ROWS) * 51)
		if i == selected:
			_canvas.draw_rect(Rect2(point, Vector2(500, 47)), Color("333653"))
			_canvas.draw_rect(Rect2(point, Vector2(4, 47)), View.GOLD)
		var symbol := point + Vector2(30, 24)
		var clear := _book.has(row.id)
		var ink := View.MINT if clear else (View.GOLD if row.boss else DIM)
		if row.boss:
			var diamond := PackedVector2Array([symbol + Vector2.UP * 10, symbol + Vector2.RIGHT * 10,
				symbol + Vector2.DOWN * 10, symbol + Vector2.LEFT * 10, symbol + Vector2.UP * 10])
			if clear:
				_canvas.draw_colored_polygon(diamond, ink)
			else:
				_canvas.draw_polyline(diamond, ink, 2, true)
		else:
			_canvas.draw_circle(symbol, 6, ink, clear, 2, true)
		_line("%02d" % int(row.stats.chapter.value), point + Vector2(56, 32), 20, 40, ink)
		_line(_word(_titles[i]), point + Vector2(102, 33), 25, 386, View.WHITE if i == selected else ink)
	_canvas.draw_line(Vector2(44, 623), Vector2(1036, 623), EDGE, 2)
	_line(_word(rows[selected].lesson), Vector2(44, 665), 25, 992, View.WHITE, true)
	_line("↑ ↓  ·  ← →        Enter   ·   %s        Tab   ·   %s" % [_word("Start"), _word("Return")], Vector2(44, 709), 22, 992, View.GOLD, true)
