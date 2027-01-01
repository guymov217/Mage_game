extends Node3D
## The open spellbook of the academy: no panel, but the same solid book (book_model.gd) on a walnut stand in the place where the reader
## is, lit by that hall, with the hall round it. Everything on its pages is a thing: cloth patches with the spells' signs sewn on, the big
## sign laid in painted cells, tabs of cloth and plates of wood and brass to press, letters that lie on the paper and take its light.
##   var s := Stand.new(); hall.add_child(s); s.open(rows, favourites, active)        rows: as book_view.gd has them
##   s.eye            the reader's camera                     s.pressed(what: String)   "row:2", "ribbon", "close", "lab", "scrolls" ..
##   s.point(at)      the mouse: what lies under it rises     s.press(at)
const Model := preload("res://scripts/ordan/book/book_model.gd")
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const Print := Model.Print
const Ink := Model.Ink
const Line := Model.Line
const CAPITALS := preload("res://art/fonts/Cinzel.ttf")
const C := Model.CELL
const LEAN := deg_to_rad(36.5)                     # how far the page looks up
const ROWS := 5
const PITCH := 15.5
const FIRST := 27.0
signal pressed(what: String)
var says := {"title": "The Spellbook", "in": "Put a ribbon in", "out": "Take ribbon out", "close": "Close the book  [B]", "lab": "Enter the lab",
	"scrolls": "Ink scrolls", "awards": "Achievements", "filter": "Filter by school", "next": "Next", "back": "Previous", "hold": "hold"}
var book := Model.new()
var eye := Camera3D.new()
var rows := []
var favourites := []
var active := 0
var _things := []                                   # [node, half size in metres, what, resting z]
var _mine: Array[Node] = []
var _hot := -1


func _init() -> void:
	name = "BookStand"
	add_child(Model.Art.make("spellbook_stand"))
	var tilt := Basis(Vector3.RIGHT, -LEAN)
	book.transform = Transform3D(tilt, Vector3(0, 1.165, 0) + tilt.z * 0.135)
	add_child(book)
	eye.fov = 44.0
	var low := Basis(Vector3.RIGHT, -LEAN + deg_to_rad(13.0))
	add_child(eye)
	eye.position = book.position + low.z * 1.20 + Vector3(0, 0.005, 0)
	eye.basis = low


func open(some: Array, kept: Array, at: int) -> void:
	rows = some
	favourites = kept
	show_page(at)


func show_page(at: int) -> void:
	active = at
	for n in _mine:
		n.queue_free()
	_mine.clear()
	_things.clear()
	_hot = -1
	book.show_spell({})
	_list()
	_page(rows[active])
	_edge()


# ------------------------------------------------------------------------------------------------ the two leaves

func _list() -> void:
	_say(book.left, -44, 44, says.title, 0.052, 64, CAPITALS)
	_rule(book.left, -44, 37.5, 52)
	for i in mini(ROWS, rows.size()):
		var row: Dictionary = rows[i]
		var y := FIRST - i * PITCH
		if i == active:
			var strip := Print.new(C)
			for x in range(-76, -11):
				for dy in range(-7, 7):
					if not ((x == -76 or x == -12) and (dy == -7 or dy == 6)):
						strip.put(x, dy, 0, Color("e9b860") if dy > -7 else Color("c98f3e"))
			_lay(book.left, strip.node(), 0, y)
		var patch := Node3D.new()
		_sewn(patch, row.subject, row.payload, Vector2i(23, 12))
		_lay(book.left, patch, -63.5, y, C if i == active else 0.0)
		var z := C if i == active else 0.0
		_say(book.left, -49.5, y + 2.6, Book.title(row), 0.0300, 37, Model.FONT, Model.LETTERS, z, true)
		_say(book.left, -49.5, y - 3.2, _plain(row), 0.0225, 37, Model.FONT, Color("6b3a2a"), z, true)
		_things.append([patch, Vector2(33, 7) * C, "row:%d" % i, 0.0, Vector2(20, 0) * C])
	_say(book.left, -44, -47, "1 / 3", 0.024, 12)
	_plate("slip", book.left, -66, -46.5, 20, 8, says.back, "back")
	_plate("slip", book.left, -22, -46.5, 20, 8, says.next, "next")


func _page(row: Dictionary) -> void:
	var tones := Print.tones(row.subject, row.payload)
	_say(book.right, 45, 44, Book.title(row), 0.052, 64, CAPITALS)
	_words(row, tones, Vector2(45, 35), 0.031, 64)
	var parts := Line.parts(row.subject, row.payload, row.form, row.get("inverse", false))
	var there := Ink.laid(Ink.apart(parts), Rect2(13, -29, 64, 42), 5.0)
	_lay(book.right, Model.drawing(there, 5.0, tones).node())
	if row.form == "beam":
		_say(book.right, 68, -12, says.hold, 0.030, 20, Model.FONT, Print.INK)
	var lines := _wrap(String(row.get("effect_line", "")), 0.0235, 64 * C)
	for i in lines.size():
		_say(book.right, 45, -19.5 - i * 4.6, lines[i], 0.0235, 66)
	_say(book.right, 45, -35.5, String(row.get("counts", "")), 0.0205, 64, Model.FONT, Color("6b3a2a"))
	_plate("wood", book.right, 27, -45.5, 31, 9, says.close, "close")
	_plate("brass", book.right, 61, -45.5, 31, 9, says.lab, "lab")


## What hangs out of the book: the ribbons of the spells that are kept, the tabs of its other parts, and the free end of a ribbon.
func _edge() -> void:
	for i in favourites.size():
		var r: Dictionary = favourites[i]
		var at := rows.find_custom(func(x: Dictionary) -> bool: return x.key == r.key)
		var band := Node3D.new()
		Model.ribbon(band, r.subject, r.payload, Vector2i(32, 16))
		_lay(book.left, band, -Model.LEAF.x + (6 if at == active else 12), FIRST - i * 21.0 - 4.0, -5 * C)
	_plate("tab", book.left, -60, 59.5, 32, 13, says.scrolls, "scrolls", -7)
	_plate("tab", book.left, -26, 59.5, 32, 13, says.awards, "awards", -7)
	_plate("tab", book.right, 30, 59.5, 36, 13, says.filter, "filter", -7)
	var inside: bool = favourites.any(func(x: Dictionary) -> bool: return x.key == rows[active].key)
	_plate("cloth", book.right, 94, 22, 40, 11, says.out if inside else says["in"], "ribbon", -5, Print.paint(rows[active].subject))


# ------------------------------------------------------------------------------------------------ things

func _lay(leaf: Node3D, node: Node3D, x := 0.0, y := 0.0, z := 0.0) -> Node3D:
	leaf.add_child(node)
	node.position = Vector3(x * C, y * C, z)
	_mine.append(node)
	return node


func _say(leaf: Node3D, x: float, y: float, words: String, height: float, room: float, font: Font = Model.FONT, tone := Model.LETTERS, z := 0.0, from_left := false) -> Label3D:
	var l := Model.word(leaf, Vector3(x * C, y * C, z), height, tone, font)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT if from_left else HORIZONTAL_ALIGNMENT_CENTER
	Model.write(l, words, height, room * C)
	_mine.append(l)
	return l


func _rule(leaf: Node3D, x: float, y: float, long: int) -> void:
	var p := Print.new(C)
	for i in long:
		if absi(i - long / 2) > 2:
			p.put(i - long / 2, 0, 0, Color("c9a067"))
	for d: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		p.put(d.x, d.y, 0, Color("b5432f"))
	_lay(leaf, p.node(), x, y)


## "Lightning + Water / Rune", each word in the paint of its part of the sign.
func _words(row: Dictionary, tones: Array, at: Vector2, height: float, room: float) -> void:
	var bits := [[Book.school_name(row.subject), tones[0]]]
	if row.payload != "":
		bits += [["+", Color("8a6a4c")], [Book.school_name(row.payload), tones[1]]]
	bits += [["/", Color("8a6a4c")], [Book.form_name(row.form), tones[2]]]
	var gap := 0.28
	var wide := -gap
	for b: Array in bits:
		b.append(Model.FONT.get_string_size(b[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x / 128.0)
		wide += b[2] + gap
	var k := minf(height, room * C / wide)
	var x := at.x * C - wide * k * 0.5
	for b: Array in bits:
		_say(book.right, x / C, at.y, b[0], k, 99, Model.FONT, b[1], 0.0, true)
		x += (b[2] + gap) * k


func _plain(row: Dictionary) -> String:
	return Book.school_name(row.subject) + ("" if row.payload == "" else " + " + Book.school_name(row.payload)) + "  /  " + Book.form_name(row.form)


static func _wrap(words: String, height: float, room: float) -> PackedStringArray:
	var out := PackedStringArray([""])
	for w in words.split(" ", false):
		var longer := (out[-1] + " " + w).strip_edges()
		if Model.FONT.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x / 128.0 * height > room and out[-1] != "":
			out.append(w)
		else:
			out[-1] = longer
	return out


## A patch of the school's cloth, sewn on with cream stitches, its signs as one light emblem.
static func _sewn(to: Node3D, a: String, b: String, size: Vector2i) -> void:
	var p := Print.new(C)
	var dye := Print.paint(a).lerp(Color("7a4a40"), 0.10)
	for x in size.x:
		for y in size.y:
			var rim := x == 0 or y == 0 or x == size.x - 1 or y == size.y - 1
			var tone := dye.darkened(0.03 * float(hash(Vector2i(x / 4, y)) % 3))
			if rim:
				tone = Print.PALE.darkened(0.10) if (x + y) % 3 != 0 else dye.darkened(0.25)
			p.put(x - size.x / 2, y - size.y / 2, 0, tone)
	to.add_child(p.node("cloth"))
	var e := Model.emblem([a, b], 17.0 if b != "" else 18.0, 4.0)
	var mid := Line.bounds(e[1]).get_center()
	var sign: MeshInstance3D = (e[0] as Print).node("cloth")
	sign.position = Vector3(-mid.x * Model.FINE, -mid.y * Model.FINE, C)
	to.add_child(sign)


func _plate(kind: String, leaf: Node3D, x: float, y: float, w: int, h: int, words: String, what: String, z := 0, dye := Color.WHITE) -> void:
	var p := Print.new(C)
	var tone: Color = {"wood": Color("7a4527"), "brass": Color("e8ad3a"), "tab": Color("2c7f83"), "slip": Color("e6cb98"), "cloth": dye}[kind]
	var ink: Color = {"wood": Print.PALE, "brass": Color("3a2018"), "tab": Print.PALE, "slip": Model.LETTERS, "cloth": Print.PALE}[kind]
	var tall := 1 if kind == "slip" else 2
	for i in w:
		for j in h:
			var ex := mini(i, w - 1 - i)
			var ey := mini(j, h - 1 - j)
			if ex + ey < 1:
				continue
			var t := tone.darkened(0.035 * float(hash(Vector3i(i / 6, j if kind != "wood" else j / 2, w)) % 3))
			match kind:
				"wood", "brass", "slip":
					if ex == 0 or ey == 0:
						t = tone.darkened(0.28)
				"tab", "cloth":
					if ey == 1 and j > 2 or kind == "cloth" and ey == 1:
						t = Print.PALE.darkened(0.08)
			for k in tall:
				p.put(i - w / 2, j - h / 2, k, t)
			if kind in ["wood", "brass"] and ex == 2 and ey == h / 2:
				p.put(i - w / 2, j - h / 2, tall, Print.BRASS if kind == "wood" else Color("8a5a1c"))
	var node := p.node("wood" if kind == "wood" else "cloth")
	_lay(leaf, node, x, y, z * C)
	var l := Model.word(node, Vector3((0.5 if w % 2 else 0.0) * C, 0.15 * C, tall * C), 0.027, ink)
	Model.write(l, words, 0.0275 if kind != "slip" else 0.024, (w - (7 if kind in ["wood", "brass"] else 4)) * C)
	_things.append([node, Vector2(w, h) * 0.5 * C, what, z * C, Vector2.ZERO])


# ------------------------------------------------------------------------------------------------ the mouse

func _under(at: Vector2) -> int:
	var from := eye.project_ray_origin(at)
	var way := eye.project_ray_normal(at)
	for i in _things.size():
		var node: Node3D = _things[i][0]
		var to := node.global_transform.affine_inverse()
		var p := to * from
		var w := to.basis * way
		if absf(w.z) > 0.001:
			var q := p + w * (-p.z / w.z) - Vector3(_things[i][4].x, _things[i][4].y, 0)
			if absf(q.x) <= _things[i][1].x and absf(q.y) <= _things[i][1].y:
				return i
	return -1


func point(at: Vector2) -> void:
	var now := _under(at)
	if now == _hot:
		return
	for i: int in [_hot, now]:
		if i >= 0:
			(_things[i][0] as Node3D).position.z = _things[i][3] + (C if i == now else 0.0)
	_hot = now


func press(at: Vector2) -> void:
	var i := _under(at)
	if i >= 0:
		pressed.emit(_things[i][2])
