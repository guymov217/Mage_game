extends "res://scripts/ordan/book/book_view.gd"
## The academy's book with four silk ribbons for battle (Guy's yes, 1 January 2027: "as in the pictures, but improve the look").
## The spells they mark stand first in the list, each beside its ribbon, which comes out of a stitched slit in the leaf's edge. On a
## known spell's own page a small ribbon is put in or taken out; for a fifth the book asks which of the four comes out.
## NOT INSTALLED YET: hub_ui.gd opens book_view.gd. What is missing is the saving of `favourites` and the sixteen languages of SAYS.
const Silk := preload("res://scripts/ordan/book/silk_ribbon.gd")
const LIMIT := 4
const SAYS := {"what": "Hold F in battle to open the ribbons", "in": "Put a ribbon in", "out": "Take ribbon out", "no": "Not now",
	"full": "All four ribbons are in use. Which one comes out?"}
const SLIT_X := 33.0                               # the slits sit on the left leaf's edge ..
const HELD := 57.0                                 # .. and the cover ends this far from them
const SILK := Vector2i(27, 11)                      # cells
const TAG := Vector2i(33, 7)
signal ribbons_changed(keys: Array)
var favourites: Array = []                         # (Grimoire keys, in the ribbons' order)
var asking := ""                                   # (the key that wants a fifth ribbon)
var says := SAYS
var _silks := {}                                   # key -> Silk
var _tag: Silk
var _just := false                                 # (this page was opened by its own ribbon's button)
var _flat_ribbons := true                         # (page_view.gd cuts them from cells instead)
var _quiet := true                                 # (the first page: the ribbons are simply there)


func _fit() -> void:
	var k := minf(size.x / 1664.0, size.y / 900.0)          # (room on the left for what hangs out of the book)
	sheet.scale = Vector2(k, k)
	sheet.position = (size - SIZE * k) * 0.5 + Vector2(38.0 * k, 6.0 * k)


func _reload() -> void:
	super()
	_order()
	_select(0)


func _order() -> void:
	var first := []
	for key: String in favourites:
		for r: Dictionary in rows:
			if r.get("key") == key:
				first.append(r)
	rows = first + rows.filter(func(r: Dictionary) -> bool: return r.get("key") not in favourites)


func _of(key: String) -> Dictionary:
	for r: Dictionary in rows:
		if r.get("key") == key:
			return r
	for r: Dictionary in Book.entries():           # (the list may be showing one school only)
		if r.key == key:
			return r
	return {}


static func signs(row: Dictionary) -> Array:
	return [row.subject, row.payload]


static func colour(row: Dictionary) -> Color:
	return Look.dye(Caster.school_color(row.subject))


func _plain_head() -> void:
	super._head()


func _head() -> void:
	super()
	if primer:
		return
	for l in sheet.get_children():
		if l is Label and l.visible and l.text == Loc.t("Field notes"):
			_fit_text(l, says.what)


func _fit_text(l: Label, line: String) -> void:
	l.text = line
	var px := 22
	while px > 15 and HubFonts.face().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > l.size.x:
		px -= 1
	l.add_theme_font_override("font", HubFonts.face())
	l.add_theme_font_size_override("font_size", px)


func _select(index: int) -> void:
	if asking != "" and rows[clampi(index, 0, rows.size() - 1)].get("key") != asking:
		asking = ""
	super(index)
	if not _flat_ribbons:
		return
	_dress_edge()
	var row: Dictionary = rows[active]
	if primer or row.state != "known":
		return
	if asking != "":
		_button(says.no, 1216, 165, 170, 44, _toggle).name = "RibbonButton"
		return
	var inside: bool = row.key in favourites
	_tag = Silk.new(TAG, colour(row), [], 1 if inside else 2, 0.4).lie()
	_tag.position = Vector2(1402, 187) if inside else Vector2(1394, 183)
	_tag.rotation = 0.0 if inside else 0.055
	_hold(_tag)
	var b := _button(says.out if inside else says["in"], 1216, 184, 172, 44, _toggle)
	b.name = "RibbonButton"
	b.rotation = _tag.rotation
	b.position = _tag.position + Vector2(-180.0, -22.0).rotated(b.rotation)
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Look.THREAD)
	b.add_theme_color_override("font_outline_color", colour(row).darkened(0.55))
	b.add_theme_constant_override("outline_size", 5)
	_glow(b, [_tag])
	if _just and not Look.still():
		b.modulate.a = 0.0
		create_tween().tween_property(b, "modulate:a", 1.0, 0.25).set_delay(0.25)
		if inside:
			_tag.draw_out()
	_just = false


func _glow(b: Button, silks: Array) -> void:
	for pair: Array in [[b.mouse_entered, 0.8], [b.focus_entered, 0.8], [b.mouse_exited, 0.0], [b.focus_exited, 0.0]]:
		(pair[0] as Signal).connect(func() -> void:
			for r: Variant in silks:          # (one may have left the book meanwhile)
				if is_instance_valid(r):
					(r as Silk).light(pair[1]))


## The four places on the leaf's edge: every ribbon beside its line, the open page's ribbon lit and a little further out.
func _dress_edge() -> void:
	var seen := not primer and _medal < 0 and not _show_seal
	for key: String in _silks.keys():
		if key not in favourites:
			var old: Silk = _silks[key]
			_silks.erase(key)
			old.draw_out(false, old.queue_free)
	for i in favourites.size():
		var key: String = favourites[i]
		var spot := Vector2(SLIT_X, _slot_y(i))
		if not _silks.has(key):
			var row := _of(key)
			if row.is_empty():
				continue
			var r: Silk = Silk.new(SILK, colour(row), signs(row), 1, i * 1.7).hang(HELD)
			r.key = key
			r.position = spot
			r.set_meta("stays", true)
			sheet.add_child(r)
			_silks[key] = r
			if not _quiet:
				r.draw_out()
		var silk: Silk = _silks[key]
		silk.visible = seen
		silk.light(0.75 if seen and rows[active].get("key") == key else 0.0)
		if silk.position != spot:
			if Look.still():
				silk.position = spot
			else:
				create_tween().tween_property(silk, "position", spot, 0.28).set_trans(Tween.TRANS_SINE)
	_quiet = false


func _slot_y(i: int) -> float:
	return Look.snap(Vector2(0, ROW_Y + i * ROW_H + (ROW_H - 9) * 0.5)).y + 3.0


func _clear() -> void:
	super()
	for silk: Silk in _silks.values():
		silk.visible = false                       # (_select shows them again; the other parts of the book have none)


func _toggle() -> void:
	var key: String = rows[active].key
	if asking != "":
		asking = ""
	elif key in favourites:
		favourites.erase(key)
		ribbons_changed.emit(favourites)
	elif favourites.size() < LIMIT:
		favourites.append(key)
		ribbons_changed.emit(favourites)
	else:
		asking = key
	_just = true
	_order()
	_select(rows.find_custom(func(r: Dictionary) -> bool: return r.key == key))
	(sheet.get_node("RibbonButton") as Button).grab_focus.call_deferred()


func _swap(slot: int) -> void:
	favourites[slot] = asking
	asking = ""
	ribbons_changed.emit(favourites)
	_order()
	_select(rows.find_custom(func(r: Dictionary) -> bool: return r.key == favourites[slot]))


func _details(row: Dictionary) -> void:
	if asking == "" or row.key != asking:
		super(row)
		return
	_label(says.full, 792, 480, 576, 38, 25, RUST)
	for i in LIMIT:
		var r := _of(favourites[i])
		var x := 795 + 144 * i
		var b := _button("", x, 524, 138, 128, _swap.bind(i))
		_rules.pop_back()
		b.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
		b.add_theme_stylebox_override("pressed", StyleBoxEmpty.new())
		b.name = "Out%d" % i
		var silk: Silk = Silk.new(Vector2i(22, 11), colour(r), signs(r), 2, i * 1.7).lie()
		silk.position = Vector2(x + 135, 559)
		_hold(silk)
		_label(Book.title(r), x - 1, 599, 141, 56, 21, INK, false, true, true)
		_glow(b, [silk, _silks.get(favourites[i])])


func _paint() -> void:
	super()
	if primer or _medal >= 0 or _show_seal or not _headed:
		return
	for i in LIMIT:
		sheet.draw_texture_rect(Look.picture("slit"), Rect2(SLIT_X - 33, _slot_y(i) - 57, 66, 114), false)
