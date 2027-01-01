extends Node3D
## The spellbook as a thing in the world, built the way the market's sign painter builds his signs: boards of walnut with dark beams,
## cream lines, corner blocks and nails (art/voxel/spellbook.glb, tools/gen_book_art.py), and on each leaf a field of cloth with one
## bold emblem cut from board (book_paint.gd, book_relief.gd). The world's own voxel material and nothing but the scene's light.
## Nothing here knows of hands, wizards or keys: whoever carries it sets its transform. The same book lies on the academy's lectern.
## +Z is the reading side, the spine is the local Y axis, 0.80 x 0.48 m when it lies open.
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: the line of spell_line.gd: one sign on each leaf, the
##                        ending with the last one; a single sign has the right leaf and its name the left
##   set_ribbons(cards, page)     up to four ribbons out of the left edge, the open page's one further out
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Relief := preload("res://scripts/ordan/book/book_relief.gd")
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
const Line := Paint.Line
const Ink := Paint.Ink
const FONT := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const ART := "spellbook"
const C := Relief.CELL
const FOLD := 0.105
const TURN_S := 0.38
const PAGE := Vector2(0.365, 0.405)                # a leaf that can be written on
const FIELD := Vector2i(130, 126)                  # its cloth, in cells
const FIELD_X := 0.0275                            # from the spine
const FIELD_TOP := 0.126
const PEN := 12.0
const TITLE := 0.078
const TITLE_Y := 0.163
var left: Node3D
var right: Node3D
var _turn: Node3D
var _fields: Array = [null, null]
var _names: Array[Label3D] = []
var _hold: Label3D
var _bead: MeshInstance3D
var _ribbons: Array[Node3D] = []
var _clock := 0.0
var _parts := [[], []]                              # what lies on each leaf
var _times := []
var _turning := -1.0
var _still := false
static var _made := {}


func _init() -> void:
	name = "BookModel"
	var art := VoxelArt.make(ART)
	left = _half(art, -1.0)
	right = _half(art, 1.0)
	_take(art, "spine", self)
	_turn = Node3D.new()
	_take(art, "leaf", _turn)
	_turn.position.z = 0.016
	_turn.visible = false
	add_child(_turn)
	art.free()
	var ball := Relief.new(13, 13)
	for k in 4:
		ball.disc(Vector2(6.5, 6.5), [6.5, 5.6, 4.2, 2.2][k], k + 1, [Paint.NAIL.darkened(0.3), Paint.NAIL, Paint.NAIL, Paint.NAIL.lightened(0.4)][k], 0.02)
	_bead = ball.thing(Vector3(-6.5, 6.5, 0) * C, "wood")
	_bead.visible = false
	right.add_child(_bead)
	_still = preload("res://scripts/ordan/book/book_look.gd").still()


static func _take(art: Node3D, part: String, to: Node3D) -> void:
	var node := art.find_child(part, true, false) as Node3D
	node.owner = null
	node.get_parent().remove_child(node)
	to.add_child(node)


func _half(art: Node3D, side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "Left" if side < 0.0 else "Right"
	hinge.rotation.y = -side * FOLD
	add_child(hinge)
	_take(art, "left" if side < 0.0 else "right", hinge)
	_names.append(words(hinge, Vector3(side * middle(), TITLE_Y, 0.002)))
	if side > 0.0:
		_hold = words(hinge, Vector3(side * middle(), -TITLE_Y, 0.002))
	return hinge


static func middle() -> float:
	return FIELD_X + FIELD.x * C * 0.5


## Letters that lie on the page, in the scene's light.
static func words(leaf: Node3D, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.position = at
	l.font = FONT
	l.font_size = 128
	l.outline_size = 0
	l.modulate = Paint.INK
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(l)
	return l


static func write(l: Label3D, line: String, height: float, wide := 0.325) -> void:
	var clean := line.replace("\n", " ").strip_edges()
	if clean.length() > 17:
		clean = clean.left(16).strip_edges() + "…"
	l.text = clean
	l.pixel_size = minf(height / l.font_size, wide / maxf(1.0, FONT.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))


# ------------------------------------------------------------------------------------------------ the spell on the leaves

## With two signs each has a leaf; a single one has the right leaf and its name the left. One nail says where the line begins; the
## ending goes on from the last sign's own end.
func show_spell(card: Dictionary) -> void:
	_clock = 0.0
	var all := Line.parts(card.get("school_a", ""), card.get("school_b", "") if card.get("b", "") != "" else "", card.get("form", ""), card.get("inverse") == true)
	if card.get("a", "") == "":
		all = []
	var one: bool = card.get("b", "") == ""
	var said := String(card.get("name", "")).split(" ", false)
	var cut := ceili(said.size() / 2.0)
	write(_names[0], " ".join(said.slice(0, cut)), TITLE)
	write(_names[1], " ".join(said.slice(cut)), TITLE)
	_names[0].position.y = 0.05 if one else TITLE_Y
	_names[1].reparent(left if one else right, false)
	_names[1].position = Vector3(-middle(), -0.045, 0.002) if one else Vector3(middle(), TITLE_Y, 0.002)
	_hold.text = ""
	_parts = [all.slice(0, 0 if one else 1), all.slice(0 if one else 1)]
	var k := INF          # (the signs are about as large as each other, as they are drawn)
	var room := Rect2(Vector2(12, 13), Vector2(FIELD) - Vector2(24, 26))
	for i in 2:
		if not _parts[i].is_empty():
			var at := Paint.laid(_parts[i], room, PEN)
			k = minf(k, Line.bounds(at[0].points).size.length() / Line.bounds(_parts[i][0].points).size.length())
	for i in 2:
		if _fields[i] != null:
			_fields[i].queue_free()
			_fields[i] = null
		if _parts[i].is_empty():
			continue
		_parts[i] = Paint.laid(_parts[i], room, PEN, k * 1.25)
		var key := "%s %s %s %d %d" % [card.get("school_a", ""), card.get("school_b", "") if not one else "", card.get("form", ""), i, int(one)]
		if not _made.has(key):
			var r := Paint.panel(FIELD.x, FIELD.y, Paint.cloth(card.school_b if i == 1 and not one else card.school_a))
			Paint.emblem(r, _parts[i], Paint.tones(card.get("school_b", "")), PEN, {"start": i == 0 or one, "end": i == 1})
			_made[key] = r.mesh()
		var node := MeshInstance3D.new()
		node.mesh = _made[key]
		node.material_override = VoxelArt.material("cloth@%s" % (C * 100.0))
		node.position = corner(i)
		(left if i == 0 else right).add_child(node)
		_fields[i] = node
	_times = Ink.timeline(_parts[0] + _parts[1]) if not all.is_empty() else []
	_bead.visible = false


## The upper left corner of a leaf's cloth, in the hinge's space.
static func corner(i: int) -> Vector3:
	return Vector3(FIELD_X if i == 1 else -FIELD_X - FIELD.x * C, FIELD_TOP, -0.5 * C)


# ------------------------------------------------------------------------------------------------ ribbons

const RIBBON := Vector2i(74, 30)                   # cells
const LINK := 5                                    # it bends after so many


## A ribbon that hangs to the left from x = 0: cloth of cells with a stitched border, a swallow tail and one or two cream signs. It
## bends in steps, link by link. out: this many cells lie on the board, before it bends.
static func ribbon(schools: Array, lift := 14) -> ArrayMesh:
	var r := Relief.new(RIBBON.x, RIBBON.y)
	var dye := Paint.cloth(schools[0]).lightened(0.05)
	r.rect(0, 0, r.w, r.h, 2, dye, 0.07, Vector2i(3, 5))
	for y in [2, r.h - 4]:
		for x in range(0, r.w):
			if x % 7 < 4:
				r.rect(x, y, 1, 2, 3, Paint.TRIM, 0.04)
	for y in r.h:          # (the tail)
		var deep := 11 - absi(y * 2 - (r.h - 1)) * 11 / r.h
		for x in maxi(deep, 0):
			r.high[x + r.w * y] = 0
	var signs := schools.filter(func(id: String) -> bool: return id != "").map(func(id: String) -> PackedVector2Array: return Line.sign_of(id))
	var room := 50.0 / 2.0
	for i in signs.size():
		var box := Line.bounds(signs[i])
		var k := minf(15.0 / box.size.y, 18.0 / box.size.x)
		var mid := Vector2(13.0 + room * (i + (1.0 if signs.size() == 1 else 0.5)), r.h * 0.5)
		var line := PackedVector2Array()
		for p: Vector2 in signs[i]:
			line.append((p - box.get_center()) * k + mid)
		r.stroke(line, 3.6, 3, Paint.CREAM, 0.03)
	var x := 0
	while x < r.w:
		var s := maxf(0.0, r.w - x - LINK * 0.5 - lift) / (r.w - lift)
		r.add(Vector3(x - r.w, r.h * 0.5 - roundi(9.0 * s * s), -roundi(9.0 * s * s)) * C, x, mini(x + LINK, r.w), true)
		x += LINK
	return r.mesh()


func set_ribbons(cards: Array, page: int) -> void:
	for i in 4:
		if i >= _ribbons.size():
			var node := MeshInstance3D.new()
			node.name = "Ribbon%d" % i
			left.add_child(node)
			_ribbons.append(node)
		var r := _ribbons[i] as MeshInstance3D
		r.visible = i < cards.size()
		if not r.visible:
			continue
		var card: Dictionary = cards[i]
		var key := "ribbon %s %s" % [card.school_a, card.get("school_b", "") if card.get("b", "") != "" else ""]
		if not _made.has(key):
			_made[key] = ribbon([card.school_a, card.get("school_b", "") if card.get("b", "") != "" else ""])
		r.mesh = _made[key]
		r.material_override = VoxelArt.material("cloth@%s" % (C * 100.0))
		r.position = Vector3(-PAGE.x + (0.0 if i == page else 0.035), 0.148 - 0.099 * i, -0.030 if i != page else -0.018)


# ------------------------------------------------------------------------------------------------ moving

func unfold(k: float) -> void:
	left.rotation.y = lerpf(1.5, FOLD, k)
	right.rotation.y = -lerpf(1.5, FOLD, k)
	if k < 0.95:
		_bead.visible = false


func turn_page() -> void:
	if not _still:
		_turning = 0.0
		_turn.visible = true


## A brass bead runs along the emblem as the wand does: along the first sign, a stop, along the second, and out with the ending.
func tick(dt: float) -> void:
	_clock += dt
	for i in _ribbons.size():
		_ribbons[i].rotation.z = 0.0 if _still else 0.030 * sin(_clock * 1.25 + i * 1.7)
	if not _still and not _times.is_empty() and _turning < 0.0:
		var now := Ink.light(_times, _clock)
		var at := now.x
		for i in 2:
			if _parts[i].is_empty():
				continue
			var long := 0.0
			for part: Dictionary in _parts[i]:
				long += Ink.long(part.points)
			if at <= long or i == 1:
				var hinge := left if i == 0 else right
				if _bead.get_parent() != hinge:
					_bead.reparent(hinge, false)
				var p := Ink.spot(_parts[i], at)
				_bead.position = corner(i) + Vector3(roundf(p.x), -roundf(p.y), 6.0) * C
				_bead.visible = now.y > 0.3
				break
			at -= long
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
