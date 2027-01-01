extends "res://scripts/ordan/book/book_view.gd"
## The academy's book with four ribbons for battle (Guy's yes, 1 January 2027: "as in the pictures, but improve the look").
## The spells they mark stand first in the list, each beside its ribbon, which comes from under the leaf's edge. On a
## known spell's own page a small ribbon is put in or taken out; for a fifth the book asks which of the four comes out.
## NOT INSTALLED YET: hub_ui.gd opens book_view.gd. What is missing is the saving of `favourites` and the sixteen languages of SAYS.
const LIMIT := 4
const SAYS := {"what": "Hold F in battle to open the ribbons", "in": "Put a ribbon in", "out": "Take ribbon out", "no": "Not now",
	"full": "All four ribbons are in use. Which one comes out?"}
const ROOT := 62.0                                 # the ribbons come out from under the left leaf's edge
const LONG := 236.0
const TALL := 78.0
signal ribbons_changed(keys: Array)
var favourites: Array = []                         # (Grimoire keys, in the ribbons' order)
var asking := ""                                   # (the key that wants a fifth ribbon)
var says := SAYS
var _ribbons := {}                                 # key -> the ribbon
var _just := false                                 # (this page was opened by its own ribbon's button)
var _quiet := true                                 # (the first page: the ribbons are simply there)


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
	return Recipe.dye(row.subject)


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
	_dress_edge()
	var row: Dictionary = rows[active]
	if primer or row.state != "known":
		return
	if asking != "":
		_button(says.no, 1216, 165, 158, 44, _toggle).name = "RibbonButton"
		return
	var inside: bool = row.key in favourites
	# A small ribbon out of the right leaf's edge: put in, or taken out.
	var b := _button(says.out if inside else says["in"], 1196, 158, 170, 46, _toggle)
	b.name = "RibbonButton"
	_dress(b, "bare")
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color("fff0cf"))
	if spread != null:
		_moves(b, spread.ribbon([], Vector2(1404 if inside else 1392, 181), 222.0, 48.0, colour(row), false))


## The four places on the leaf's edge: every ribbon beside its line, the open page's ribbon a little further out.
func _dress_edge() -> void:
	if spread == null:
		return
	var seen := not primer and _medal < 0 and not _show_seal
	for key: String in _ribbons.keys():
		if key not in favourites:
			var old: Node3D = _ribbons[key]
			_ribbons.erase(key)
			_slide(old, 0.14, old.queue_free)
	for i in favourites.size():
		var key: String = favourites[i]
		var at := Vector2(ROOT, _slot_y(i))
		if not _ribbons.has(key):
			var row := _of(key)
			if row.is_empty():
				continue
			_ribbons[key] = spread.ribbon(signs(row), at, LONG, TALL, colour(row), true, true)
			if not _quiet:
				_ribbons[key].position.x += 0.14
		var r: MeshInstance3D = _ribbons[key]
		r.visible = seen
		var to := Spread.spot(at - Vector2(26.0 if seen and rows[active].get("key") == key else 0.0, 0.0), 0)
		if Look.still() or _quiet:
			r.position = Vector3(to.x, to.y, r.position.z)
		else:
			r.create_tween().tween_property(r, "position", Vector3(to.x, to.y, r.position.z), 0.30).set_trans(Tween.TRANS_SINE)
	_quiet = false


func _slide(r: Node3D, by: float, then: Callable) -> void:
	if Look.still():
		then.call()
		return
	var tw := r.create_tween()
	tw.tween_property(r, "position:x", r.position.x + by, 0.25).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(then)


func _slot_y(i: int) -> float:
	return ROW_Y + i * ROW_H + (ROW_H - 9) * 0.5


func _clear() -> void:
	super()
	for r: Node3D in _ribbons.values():
		r.visible = false                       # (_select shows them again; the other parts of the book have none)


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
		_dress(b, "bare")
		b.name = "Out%d" % i
		_label(Book.title(r), x - 1, 599, 141, 56, 21, INK, false, true, true)
		if spread != null:
			_moves(b, spread.ribbon(signs(r), Vector2(x + 137, 560), 134.0, 66.0, colour(r), false))
