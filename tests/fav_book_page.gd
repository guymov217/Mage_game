extends "res://scripts/ordan/book/book_view.gd"
## A SKETCH for Guy (tests/favourites_sketch.gd), not installed in the game: the academy's book with four ribbons for battle.
## The four marked spells stand first in the list, each with its ribbon out over the book's edge.
const LIMIT := 4
const RULE := Color("8a5f2e")
const PAPER := Color("f0e2bf")
const SAYS := "Ribbons open with F in battle. Other spells still work."
var favourites: Array = []          # (Grimoire keys, in the ribbons' order)
var asking := ""                     # (the key that wants a fifth ribbon)


static func dye(row: Dictionary) -> Color:
	return Caster.school_color(row.subject).lerp(Color("3a1a20"), 0.42)


func _fit() -> void:
	super()
	sheet.position.x += 50.0 * sheet.scale.x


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


func _details(row: Dictionary) -> void:
	if asking != "" and row.key == asking:
		_ask()
	else:
		super(row)


func _select(index: int) -> void:
	super(index)
	var row: Dictionary = rows[active]
	for l in sheet.get_children():
		if l is Label and l.visible and l.text == Loc.t("Field notes") and l.position.x < 100.0:
			l.text = SAYS
	if row.state != "known":
		return
	var in_it: bool = row.key in favourites
	var b := _button("Not now" if asking != "" else ("Take ribbon out" if in_it else "Put a ribbon in"), 1222, 190, 172, 42, _toggle, false)
	for k in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, StyleBoxEmpty.new())
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, PAPER if in_it else INK)
	b.add_theme_font_size_override("font_size", 20)
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.name = "RibbonButton"
	sheet.queue_redraw()


func _toggle() -> void:
	var key: String = rows[active].key
	if asking != "":
		asking = ""
	elif key in favourites:
		favourites.erase(key)
	elif favourites.size() < LIMIT:
		favourites.append(key)
	else:
		asking = key
	_order()
	_select(rows.find_custom(func(r: Dictionary) -> bool: return r.key == key))


func _swap(slot: int) -> void:
	favourites[slot] = asking
	asking = ""
	_order()
	_select(slot)


func _ask() -> void:
	_label("All four ribbons are in use. Which one comes out?", 792, 478, 576, 40, 25, RUST)
	for i in LIMIT:
		var r := _of(favourites[i])
		var b := _button("", 793 + 145 * i, 524, 139, 124, _swap.bind(i))
		b.name = "Out%d" % i
		_label(Book.title(r), 797 + 145 * i, 594, 131, 50, 20, INK, false, true, true)


func _of(key: String) -> Dictionary:
	for r: Dictionary in rows:
		if r.key == key:
			return r
	return {}


func _paint() -> void:
	# (the ribbons come out from between the leaves: under the cover's edge)
	if not primer and _medal < 0 and not _show_seal:
		for i in favourites.size():
			var r := _of(favourites[i])
			var open: bool = rows[active].key == favourites[i]
			_ribbon(Rect2(-126 if open else -108, 228 + 91 * i, 154, 54), dye(r), true)
			_signs(r, Vector2(-62 if open else -50, 255 + 91 * i), 33)
	super()
	if primer or _medal >= 0 or _show_seal or rows[active].state != "known":
		return
	# The ribbon goes on over the leaf to its own line in the list.
	var first := floori(float(active) / PAGE) * PAGE
	for i in favourites.size():
		if i >= first and i < first + PAGE:
			var c := dye(_of(favourites[i]))
			sheet.draw_rect(Rect2(23, 228 + 91 * i, 46, 54), c)
			for y in [231, 279]:
				sheet.draw_line(Vector2(23, y + 91 * i), Vector2(69, y + 91 * i), c.darkened(0.4), 1.6)
			_star(Vector2(54, 255 + 91 * i), 9)
	var row: Dictionary = rows[active]
	if row.key in favourites:
		_ribbon(Rect2(1214, 190, 187, 42), dye(row), true)
	else:
		_ribbon(Rect2(1214, 190, 187, 42), Color(dye(row), 0.16), true)
	if asking != "":
		for i in LIMIT:
			var r := _of(favourites[i])
			_ribbon(Rect2(803 + 145 * i, 534, 119, 54), dye(r), true)
			_signs(r, Vector2(870 + 145 * i, 561), 37)


func _ribbon(r: Rect2, c: Color, tail_left := false) -> void:
	var notch := r.size.y * 0.34
	var pts := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y),
		Vector2(r.position.x + notch, r.get_center().y)])
	sheet.draw_colored_polygon(pts, c)
	for y in [r.position.y + 3, r.end.y - 3]:
		sheet.draw_line(Vector2(r.position.x + 3, y), Vector2(r.end.x, y), Color(c.darkened(0.4), maxf(c.a, 0.5)), 1.6, true)
	if c.a < 1.0:
		pts.append(pts[0])
		sheet.draw_polyline(pts, RULE, 1.6, true)


func _signs(row: Dictionary, centre: Vector2, px: float) -> void:
	var ids: Array = [row.subject] if row.payload == "" else [row.subject, row.payload]
	for k in ids.size():
		var path := GlyphBank.canonical_path(String(Grammar.school(ids[k]).symbol))
		var box := Rect2(path[0], Vector2.ZERO)
		for p in path:
			box = box.expand(p)
		var s := px / maxf(box.size.x, box.size.y)
		var at := centre + Vector2((k - (ids.size() - 1) * 0.5) * px * 1.22, 0)
		var out := PackedVector2Array()
		for p in path:
			out.append(at + (p - box.get_center()) * s)
		sheet.draw_polyline(out, PAPER, 3.2, true)


func _star(p: Vector2, r: float) -> void:
	var points := PackedVector2Array()
	for i in 8:
		points.append(p + Vector2.from_angle(i * TAU / 8.0) * (r if i % 2 == 0 else r * 0.35))
	sheet.draw_colored_polygon(points, RULE)
