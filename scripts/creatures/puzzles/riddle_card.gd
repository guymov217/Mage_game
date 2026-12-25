extends CanvasLayer
## What a puzzle shows on screen. Chapter 1 keeps its riddle, says what a failed try did and offers a hint; every later
## puzzle shows one small sign that asking is possible. The first two hints appear here when asked for. The third is a
## lesson like any other, drawn by the trial view.
const GOLD := Color("eace94")
const PAPER := Color("0b1227dc")
const WHITE := Color("ffefd3")
const MINT := Color("90dccc")
const DIM := Color("adb9cc")
const KEY := "Tab"      # the key that asks in a fight too (trial_guide.gd); H still works
const FOOT := 60.0      # clear of the key line at the bottom
const PAD := Vector2(22, 12)
var puzzle: Node
var lines: Array[Dictionary] = []   # what is on screen now ({text, size, tint}); the tests read it
var sign_shown := false
var _ui: Control
var _font: Font


func _ready() -> void:
	layer = 6
	_font = OrdanFonts.name_font()
	_ui = Control.new()
	_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_ui)
	_ui.draw.connect(_paint)


func _process(_dt: float) -> void:
	read()
	_ui.queue_redraw()


## Everything the card says at this moment. No spell is ever named here.
func read() -> void:
	lines.clear()
	sign_shown = puzzle.completed < 0.0 and not puzzle.d.finished and not puzzle.revealed()
	if not sign_shown:
		return
	var hint: String = puzzle.hint_line()
	if puzzle.teaches():
		lines.append({"text": puzzle.riddle(), "size": 25, "tint": WHITE})
		if hint == "" and puzzle.remark != "":
			lines.append({"text": puzzle.remark, "size": 21, "tint": DIM})
		if puzzle.offers():
			lines.append({"text": KEY + "  ·  " + Loc.t("Ask for a hint"), "size": 21, "tint": MINT})
	if hint != "":
		lines.append({"text": hint, "size": 23, "tint": GOLD})


func _paint() -> void:
	var size := _ui.size
	if sign_shown:
		var wide := _font.get_string_size(KEY + " ?", HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x + 14.0
		var at := Vector2(size.x - 28 - wide, size.y - 62)
		var glow: float = puzzle.nudge()
		_ui.draw_rect(Rect2(at, Vector2(wide, 34)), Color(PAPER, lerpf(0.55, 0.95, glow)))
		if glow > 0.0:
			_ui.draw_rect(Rect2(at, Vector2(wide, 34)).grow(2.0 + 3.0 * glow), Color(GOLD, glow), false, 2.0)
		_ui.draw_string(_font, at + Vector2(7, 24), KEY + " ?", HORIZONTAL_ALIGNMENT_LEFT, -1, 19,
			Color(WHITE.lerp(GOLD, glow), lerpf(0.72, 1.0, glow)))
	if lines.is_empty() or puzzle.d.status_until > puzzle.d.clock:
		return
	var widest := size.x * 0.62
	var width := 320.0
	var height := PAD.y * 2.0
	for item: Dictionary in lines:
		width = maxf(width, minf(widest, _font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, item.size).x + 2.0))
	for item: Dictionary in lines:
		item.height = _font.get_multiline_string_size(item.text, HORIZONTAL_ALIGNMENT_CENTER, width, item.size).y + 4.0
		height += item.height
	var box := Rect2(roundf((size.x - width) * 0.5) - PAD.x, size.y - FOOT - height, width + PAD.x * 2.0, height)
	_ui.draw_rect(box, PAPER)
	_ui.draw_rect(Rect2(box.position, Vector2(3, height)), GOLD)
	var y := box.position.y + PAD.y
	for item: Dictionary in lines:
		_ui.draw_multiline_string(_font, Vector2(box.position.x + PAD.x, y + _font.get_ascent(item.size)), item.text,
			HORIZONTAL_ALIGNMENT_CENTER, width, item.size, -1, item.tint)
		y += item.height
