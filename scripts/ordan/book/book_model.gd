extends Node3D
## The spellbook as a thing in the world: the small brother of the library's giant book. Cloth cover, brass corners, fat leaves of
## stacked cells (art/voxel/spellbook.glb, tools/gen_book_art.py), drawn by the world's own voxel shader and lit by what lights the
## place it is in, by nothing else. What a page shows is laid on it in painted cells while the game runs (cell_print.gd).
## Nothing here knows of hands, wizards or keys: whoever carries it sets its transform.
## +Z is the reading side, the spine is the local Y axis; metres: 1.03 x 0.70 open. cells: 6 mm.
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: one sign on each leaf, the ending with the last one
##   set_ribbons(cards, page)     up to four cloth ribbons out of the left edge, the open page's one longer
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Print := preload("res://scripts/ordan/book/cell_print.gd")
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Line := Print.Line
const Ink := Print.Ink
const Art := Print.Art
const FONT := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const CELL := 0.006
const FINE := 0.003                                # the signs: finer, as the wizards are, so that a slope is as clean as a side
const LEAF := Vector2i(82, 108)                    # cells of a leaf ..
const GUTTER := 9                                  # .. of which these go down into the spine
const FOLD := 0.105
const TURN_S := 0.38
const WAIT_S := 1.6                                 # (first one looks, then the bead shows the way)
const TALL := 3                                    # a sign stands this many fine cells proud of the page
const PEN := 13.0                                  # its stroke, in fine cells
const ROOM := Rect2(12, -31, 67, 77)               # what it may take of a right leaf, in cells, y down
const TITLE_Y := 42.0
const TITLE := 0.104
const LETTERS := Color("33243a")
var left: Node3D
var right: Node3D
var _turn: Node3D
var _signs: Array[MeshInstance3D] = []
var _names: Array[Label3D] = []
var _tag: Node3D
var _ribbons: Array[Node3D] = []
var _bead: MeshInstance3D
var _parts := [[], []]
var _times := []
var _clock := 0.0
var _turning := -1.0
var _still := false


func _init() -> void:
	name = "BookModel"
	_bead = bead()
	add_child(_bead)
	var whole := Art.make("spellbook")
	left = _half(whole, "left", -1.0)
	right = _half(whole, "right", 1.0)
	_take(whole, "spine", self)
	_turn = Node3D.new()
	_take(whole, "leaf", _turn)
	_turn.position.z = CELL
	_turn.visible = false
	add_child(_turn)
	whole.free()
	_still = Look.still()


static func _take(whole: Node3D, part: String, parent: Node3D) -> void:
	var node := whole.find_child(part, true, false) as Node3D
	node.get_parent().remove_child(node)
	node.owner = null
	parent.add_child(node)


func _half(whole: Node3D, part: String, side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = part.capitalize()
	hinge.rotation.y = -side * FOLD
	add_child(hinge)
	_take(whole, part, hinge)
	var sign := MeshInstance3D.new()
	sign.name = "Sign"
	hinge.add_child(sign)
	_signs.append(sign)
	_names.append(word(hinge, Vector3(side * middle(), TITLE_Y * CELL, 0), TITLE))
	if side > 0.0:
		_tag = tag("hold")
		_tag.visible = false
		hinge.add_child(_tag)
	return hinge


static func middle() -> float:
	return (LEAF.x + GUTTER) * 0.5 * CELL


## Letters, painted on the page: they take the light that the page takes.
static func word(leaf: Node3D, at: Vector3, height: float, tone := LETTERS, font: Font = FONT) -> Label3D:
	var l := Label3D.new()
	l.position = at + Vector3(0, 0, 0.0012)
	l.font = font
	l.font_size = 128
	l.outline_size = 0
	l.pixel_size = height / 128.0
	l.modulate = tone
	l.shaded = true
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(l)
	return l


## Never wider than `room`.
static func write(l: Label3D, words: String, height: float, room: float) -> void:
	l.text = words.replace("\n", " ").strip_edges()
	l.pixel_size = minf(height / l.font_size, room / maxf(1.0, l.font.get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))


# ------------------------------------------------------------------------------------------------ the spell on the leaves

## With two signs each has a leaf; a single one has the right leaf and its name the left. The brass nail says where the line begins; the
## ending goes on from the last sign's own end.
func show_spell(card: Dictionary) -> void:
	_clock = 0.0
	var one: bool = card.get("b", "") == ""
	var all := [] if card.get("a", "") == "" else Line.parts(card.get("school_a", ""), "" if one else card.get("school_b", ""), card.get("form", ""), card.get("inverse") == true)
	var words := String(card.get("name", "")).split(" ", false)
	var cut := ceili(words.size() / 2.0)
	var wide := (LEAF.x - 22) * CELL
	write(_names[0], " ".join(words.slice(0, cut)), TITLE, wide)
	write(_names[1], " ".join(words.slice(cut)), TITLE, wide)
	_names[1].get_parent().remove_child(_names[1])
	(left if one else right).add_child(_names[1])
	_names[0].position.y = 0.06 if one else TITLE_Y * CELL
	_names[1].position = Vector3(-middle(), -0.06, 0.0012) if one else Vector3(middle(), TITLE_Y * CELL, 0.0012)
	var beam: bool = card.get("form", "") == "beam" and not all.is_empty()
	_parts = [all.slice(0, 0 if one else 1), all.slice(0 if one else 1)]
	var k := INF          # (the signs are about as large as each other, as they are drawn)
	var rooms := []
	for i in 2:
		var room := ROOM if i == 1 else Rect2(-ROOM.end.x, ROOM.position.y, ROOM.size.x, ROOM.size.y)
		if beam and i == 1:
			room = room.grow_side(SIDE_TOP, -13.0)
		rooms.append(Rect2(room.position * 2.0, room.size * 2.0))
		if not _parts[i].is_empty():
			var at := Print.laid(_parts[i], rooms[i], PEN)
			k = minf(k, Line.bounds(at[0].points).size.length() / Line.bounds(_parts[i][0].points).size.length())
	for i in 2:
		_signs[i].visible = not _parts[i].is_empty()
		if not _signs[i].visible:
			continue
		_parts[i] = Print.laid(_parts[i], rooms[i], PEN, k * 1.35)
		_signs[i].mesh = drawing(_parts[i], PEN, Print.tones(card.get("school_a", ""), card.get("school_b", "")), {"start": i == 0 or one, "end": i == 1}).mesh()
	_tag.visible = beam          # (a Ray is the same flick, held)
	if beam:
		_tag.position = tag_spot(_parts[1])
	_times = Ink.timeline(_parts[0] + _parts[1]) if not all.is_empty() else []


## One leaf alone with a whole spell on it, its parts named below, each in its own paint. names: [[word, colour], ..]
func show_one(i: int, card: Dictionary, names: Array) -> void:
	var leaf := left if i == 0 else right
	var side := i * 2 - 1
	var parts := Ink.apart(Line.parts(card.school_a, card.school_b, card.form))
	var room := Rect2(13, -46, 66, 78)
	if i == 0:
		room.position.x = -room.end.x
	_signs[i].visible = true
	if card.form == "beam":
		room = room.grow_side(SIDE_TOP, -12.0)
	var there := Print.laid(parts, Rect2(room.position * 2.0, room.size * 2.0), PEN)
	if card.form == "beam":
		var t := tag(Loc.t("hold"))
		leaf.add_child(t)
		t.position = tag_spot(there)
	_signs[i].mesh = drawing(there, PEN, Print.tones(card.school_a, card.school_b)).mesh()
	_names[i].text = ""
	spoken(leaf, names, Vector2(side * middle(), -44.0 * CELL), 0.060, (LEAF.x - 18) * CELL)


## Words in a row, each in its own paint. Returns the labels.
static func spoken(leaf: Node3D, names: Array, at: Vector2, height: float, room: float) -> Array[Label3D]:
	var gap := 0.26
	var wide := -gap
	var sizes := []
	for n: Array in names:
		sizes.append(FONT.get_string_size(n[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 128).x / 128.0)
		wide += sizes[-1] + gap
	var k := minf(height, room / wide)
	var x := at.x - wide * k * 0.5
	var out: Array[Label3D] = []
	for i in names.size():
		var l := word(leaf, Vector3(x, at.y, 0), k, names[i][1])
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.text = names[i][0]
		out.append(l)
		x += (sizes[i] + gap) * k
	return out


static func drawing(parts: Array, pen: float, tones: Array, opts := {}) -> Print:
	var p := Print.new(FINE, TALL)
	p.spell(parts, pen, tones, opts)
	return p


## A Ray's own sign: a small dark cloth tag with the word on it, sewn on over the arrow's tip.
static func tag(words: String, big := 1.0) -> Node3D:
	var p := Print.new(CELL, 1)
	p.crease = 1
	var wide := ceili(27 * big)
	var high := ceili(11 * big)
	for x in wide:
		for y in high:
			var rim := x == 0 or y == 0 or x == wide - 1 or y == high - 1
			if not rim or (x + y) % 3 != 0:
				p.put(x - wide / 2, y - high / 2, Print.PALE.darkened(0.12) if rim else Print.INK.lightened(0.05))
	var out := p.node("cloth")
	var l := word(out, Vector3(0.5, 0.9, 1) * CELL, 0.062, Print.PALE)
	write(l, words, 0.068 * big, (wide - 5) * CELL)
	return out


## Over the tip of the last part, and inside the leaf.
static func tag_spot(parts: Array, big := 1.0) -> Vector3:
	var tip: Vector2 = parts[-1].points[-1] * 0.5
	var way := Ink._heading(parts[-1].points)
	var left_leaf := tip.x < 0.0
	var x := clampf(absf(tip.x + way.x * 7.0), 11 + 14 * big, 79 - 14 * big)
	return Vector3((-x if left_leaf else x), -(tip.y + (way.y * 9.5 - 7.5 * big if way.y < 0.0 else 9.5 + 7.5 * big)), 0) * CELL


# ------------------------------------------------------------------------------------------------ ribbons

const SILK := Vector2i(40, 20)                     # cells of a ribbon outside the book


func set_ribbons(cards: Array, page: int) -> void:
	for i in 4:
		if i >= _ribbons.size():
			_ribbons.append(Node3D.new())
			_ribbons[i].name = "Ribbon%d" % i
			left.add_child(_ribbons[i])
		var r := _ribbons[i]
		r.visible = i < cards.size()
		if not r.visible:
			continue
		var card: Dictionary = cards[i]
		var key := [card.school_a, card.get("school_b", "")]
		if r.get_meta("key", []) != key:
			r.set_meta("key", key)
			for old in r.get_children():
				old.free()
			ribbon(r, card.school_a, card.get("school_b", ""))
		var out := 8 if i == page else 0
		r.position = Vector3(-(LEAF.x - 12 + out) * CELL, (40 - 27 * i) * CELL, (-6.0 if i != page else -4.0) * CELL)


## A band of cloth from x = 0 to the left, with a cream hem and its signs as one bold light emblem, as the bell on its sign.
static func ribbon(to: Node3D, a: String, b: String, size := SILK) -> void:
	var p := Print.new(CELL, 2)
	p.crease = 0
	var dye := Print.paint(a)
	var long := size.x + 14
	var h := size.y / 2
	for x in long:
		for y in range(-h, h):
			var ay := y if y >= 0 else -1 - y
			if x >= long - 7 and absi(ay) < (x - (long - 8)) * 1.3:
				continue
			p.put(-1 - x, y, Print.PALE.darkened(0.08) if ay == h - 2 else dye.darkened(0.04 * (hash(Vector2i(x / 5, y)) % 3)), 2, -1 if x > long - 7 else 0)
	to.add_child(p.node("cloth"))
	var e := emblem([a, b], size.y * CELL * 0.58 / FINE, 5.0)
	var mid := Print.Line.bounds(e[1])
	var sign: MeshInstance3D = (e[0] as Print).node("cloth")
	sign.position = Vector3(-(14 + size.x * 0.44) * CELL - mid.get_center().x * FINE, -mid.get_center().y * FINE, 2 * CELL)
	to.add_child(sign)


## One or two signs side by side in cream cells, `high` cells high. Returns [Print, all its points].
static func emblem(schools: Array, high: float, pen: float, tone := Print.PALE) -> Array:
	var p := Print.new(FINE, 2)
	p.crease = 2
	var at := 0.0
	var all := PackedVector2Array()
	for id: String in schools:
		if id == "":
			continue
		var sign := Line.sign_of(id)
		var box := Line.bounds(sign)
		var k := (high - pen) / maxf(box.size.y, box.size.x * 0.86)
		var points := PackedVector2Array()
		for q in sign:
			points.append(Vector2((q.x - box.position.x) * k + at, -(q.y - box.get_center().y) * k))
		p.line(points, pen, tone, 0.07)
		all.append_array(points)
		at += box.size.x * k + pen + high * 0.26
	return [p, all]


# ------------------------------------------------------------------------------------------------ moving

func unfold(k: float) -> void:
	left.rotation.y = lerpf(1.5, FOLD, k)
	right.rotation.y = -lerpf(1.5, FOLD, k)


func turn_page() -> void:
	if not _still:
		_turning = 0.0
		_turn.visible = true


func tick(dt: float) -> void:
	_clock += dt
	if _bead != null:
		_roll()
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0


## A small brass bead rolls along the line as the wand goes, rests where the wand rests, and is gone while one looks.
static func bead() -> MeshInstance3D:
	var p := Print.new(FINE, 2)
	p.crease = 0
	p.disc(Vector2.ZERO, 4.0, Print.BRASS, 2)
	p.disc(Vector2.ZERO, 3.0, Print.PALE, 3)
	var out := p.node("cloth")
	out.visible = false
	return out


func _roll() -> void:
	_bead.visible = false
	if _still or _times.is_empty() or _turning >= 0.0 or _clock < WAIT_S:
		return
	var all: Array = _parts[0] + _parts[1]
	var now := Ink.light(_times, _clock - WAIT_S)
	if now.y < 1.0 or now.x < PEN * 0.8:
		return
	var p := Ink.spot(all, now.x)
	_bead.transform = (left if p.x < 0.0 else right).transform * Transform3D(Basis.IDENTITY, Vector3(p.x, -p.y, TALL) * FINE)
	_bead.visible = true
