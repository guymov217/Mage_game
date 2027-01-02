extends Node3D
## The spellbook as a thing in the world, built the way the market's sign painter builds his signs: boards of walnut with dark beams,
## cream lines, corner blocks and nails (art/voxel/spellbook.glb, tools/gen_book_art.py), and on each leaf a field of cloth with one
## bold emblem cut from board (book_paint.gd, book_relief.gd). The world's own voxel material and nothing but the scene's light.
## Nothing here knows of hands, wizards or keys: whoever carries it sets its transform. The same book lies on the academy's lectern.
## +Z is the reading side, the spine is the local Y axis, 0.80 x 0.48 m when it lies open.
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: one cloth on each leaf, the ending with the last one; a
##                        single sign has the right leaf and its name the left. The signs stand up in the order of the hand, unless he
##                        leafs on fast or has seen this page before
##   set_ribbons(cards, page)     up to four ribbons out of the left edge, the open page's one further out
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Cloth := preload("res://scripts/ordan/book/spell_cloth.gd")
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
const LEAFING_S := 0.35                            # (who turns on sooner than this is looking for another page)
const RIBBON_ONE := Vector2i(84, 36)               # a ribbon in the hand, in cells: for one sign and its ending, for two and theirs
const RIBBON_TWO := Vector2i(110, 36)
const TITLE := 0.078
const TITLE_Y := 0.163
var left: Node3D
var right: Node3D
var _turn: Node3D
var _cloths: Array = [Cloth.new(), Cloth.new()]
var _names: Array[Label3D] = []
var _hold: Label3D
var _ribbons: Array[Node3D] = []
var _clock := 0.0
var _since := INF                                  # seconds since a page was last turned to
var _seen := {}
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
	left.add_child(_cloths[0])
	right.add_child(_cloths[1])
	art.free()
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
	var clean := line.replace("\n", " ").strip_edges()          # (never cut: a long name is written smaller)
	l.text = clean
	l.pixel_size = minf(height / l.font_size, wide / maxf(1.0, FONT.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))


# ------------------------------------------------------------------------------------------------ the spell on the leaves

func show_spell(card: Dictionary, moving := true) -> void:
	var one: bool = card.get("b", "") == ""
	var all := [] if card.get("a", "") == "" else Paint.cloths(card.get("school_a", ""), "" if one else card.get("school_b", ""), card.get("form", ""), card.get("inverse") == true)
	var said := String(card.get("name", "")).split(" ", false)
	var cut := ceili(said.size() / 2.0)
	write(_names[0], " ".join(said.slice(0, cut)), TITLE)
	write(_names[1], " ".join(said.slice(cut)), TITLE)
	_names[0].position.y = 0.05 if one else TITLE_Y
	_names[1].reparent(left if one else right, false)
	_names[1].position = Vector3(-middle(), -0.045, 0.002) if one else Vector3(middle(), TITLE_Y, 0.002)
	_hold.text = ""
	var key := "%s" % [all.map(func(c: Dictionary) -> String: return c.key)]
	moving = moving and not _still and not _seen.has(key) and _since > LEAFING_S
	_since = 0.0
	if moving:
		_seen[key] = true
	for i in 2:
		var cloth: Cloth = _cloths[i]
		cloth.dress([] if one and i == 0 else all, "hand", 0 if one else i)
		cloth.position = corner(i)
		if moving:
			cloth.begin(Cloth.FIGHT_S)


## The upper left corner of a leaf's cloth, in the hinge's space.
static func corner(i: int) -> Vector3:
	return Vector3(FIELD_X if i == 1 else -FIELD_X - FIELD.x * C, FIELD_TOP, -0.5 * C)


# ------------------------------------------------------------------------------------------------ ribbons

## A ribbon that hangs to the left from x = 0 (book_paint.gd cuts it): it bends in steps, link by link, and hangs a little lower at its
## tail. lift: this many cells lie on the board, before it bends; link: it bends after so many; drop: how many cells its tail hangs lower.
static func ribbon(all: Array, lift := 14, cell := C, dims := Vector2i.ZERO, opts := {}, link := 5, drop := 9.0) -> ArrayMesh:
	var r := Paint.cut(all, "ribbon", -1, dims, opts)
	r.cell = cell
	for piece: int in r.pieces():
		r.take(r.over[piece])
	var x := 0
	while x < r.w:
		var s := maxf(0.0, r.w - x - link * 0.5 - lift) / maxf(1.0, r.w - lift)
		r.add(Vector3(x - r.w, r.h * 0.5 - roundi(drop * s * s), -roundi(drop * s * s)) * cell, x, mini(x + link, r.w), true)
		x += link
	return r.mesh()


## Not before his eyes: a ribbon that hangs in a book is cut once for all books. card.school_a "": nobody else's business, a bare one.
static func ribbon_of(card: Dictionary) -> ArrayMesh:
	var two: String = card.get("school_b", "") if card.get("b", "") != "" else ""
	var form := String(card.get("form", "")) if card.school_a != "" else ""
	var key := "ribbon %s %s %s" % [card.school_a, two, form]
	if not _made.has(key):          # (from so far one sees the signs; nails and stitches would only make them smaller, and the ending stands beside them)
		_made[key] = ribbon(Paint.cloths(card.school_a, two, form), 14, C, RIBBON_TWO if two != "" else RIBBON_ONE, {"ending": false, "badge": true, "plain": true, "hidden": 12})
	return _made[key]


func set_ribbons(cards: Array, page: int) -> void:
	for card: Dictionary in cards:          # (the next press of F must not wait for the scissors)
		var pair: bool = card.get("b", "") != ""
		for i in (2 if pair else 1):
			Cloth.warm(Paint.cloths(card.school_a, card.get("school_b", "") if pair else "", card.get("form", ""), card.get("inverse") == true), "hand", i)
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
		r.mesh = ribbon_of(cards[i])
		r.material_override = VoxelArt.material("cloth@%s" % (C * 100.0))
		r.position = Vector3(-PAGE.x + (0.0 if i == page else 0.035), 0.148 - 0.099 * i, -0.018 if i != page else -0.010)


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
	_since += dt
	for cloth: Cloth in _cloths:
		cloth.tick(dt)
	for i in _ribbons.size():
		_ribbons[i].rotation.z = 0.0 if _still else 0.030 * sin(_clock * 1.25 + i * 1.7)
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
