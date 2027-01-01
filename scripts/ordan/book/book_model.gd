extends Node3D
## The spellbook as a thing in the world: a soft thick book bound in the cloth of its wizard's robe and trimmed as his sleeves are,
## made of the same fine cells as he is (felt.gd, felt_book.gd) and lit by nothing but the place where he stands. Nothing here
## knows of hands or keys: whoever carries it sets its transform. +Z is the reading side, the spine is the local Y axis.
##   dress_as(wizard)     the robe's, the trim's and the sash's colours
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: the line of spell_line.gd, sewn on: one sign on each leaf,
##                        the ending with the last one; a brass button where one starts
##   set_ribbons(cards, page)     up to four ribbons out of the left edge, the open page's one longer
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Recipe := preload("res://scripts/ordan/book/felt_book.gd")
const Felt := preload("res://scripts/ordan/book/felt.gd")
const Line := Look.Line
const Ink := Look.Ink
const FONT := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const LEFT := preload("res://art/book/felt_left.res")
const RIGHT := preload("res://art/book/felt_right.res")
const SPINE := preload("res://art/book/felt_spine.res")
const PAGE := preload("res://art/book/felt_leaf.res")
const CELL := Recipe.CELL
const FOLD := 0.105
const TURN_S := 0.38
const ROOM := Vector2(64, 62)                      # what a sign may take of a leaf together with its ending, in cells
const ROOM_Y := -9.0
const MIDDLE := 39.5                               # a leaf's middle, in cells from the spine
const PEN := 7.4
const TITLE := 0.088
const TITLE_Y := 33.5
const WORDS := Color("3a2530")
var left: Node3D
var right: Node3D
var _turn: Node3D
var _inks: Array[MeshInstance3D] = []
var _names: Array[Label3D] = []
var _hold: Label3D
var _needle: MeshInstance3D
var _ribbons: Array[MeshInstance3D] = []
var _clock := 0.0
var _parts := [[], []]                              # what lies on each leaf
var _times := []
var _turning := -1.0
var _still := false
var _cloth: ShaderMaterial
static var _sewn := {}


func _init() -> void:
	name = "BookModel"
	_cloth = Felt.matter()
	left = _half(-1.0)
	right = _half(1.0)
	_solid(SPINE, self, _cloth).position.z = -11.0 * CELL
	_turn = Node3D.new()
	_solid(PAGE, _turn, _cloth)
	_turn.position.z = 0.012
	_turn.visible = false
	add_child(_turn)
	_still = Look.still()


## His own cloth (WizardLook: the robe, the trim of his sleeves, the sash).
func dress_as(w: Node) -> void:
	var l := WizardLook.look_of(w)
	var who := WizardLook.identity(WizardLook._id_of(w))
	var robe: Color = w.get("robe")
	var trim := Color(String(who.get("trim_hex", "#8f8a76")))
	var sash := Color(String(who.get("sash_hex", "#2d3040")))
	if not l.is_empty():
		robe = LookData.color("robe", String(l.robe))
		trim = LookData.color("trim", String(l.trim))
		sash = LookData.color("sash", String(l.sash))
	dye(robe, trim, sash)


func dye(robe: Color, trim: Color, sash: Color) -> void:
	_cloth.set_shader_parameter("robe", robe)
	_cloth.set_shader_parameter("trim", trim)
	_cloth.set_shader_parameter("lining", sash)


static func _solid(mesh: Mesh, parent: Node3D, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	parent.add_child(node)
	return node


func _half(side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "Left" if side < 0.0 else "Right"
	hinge.rotation.y = -side * FOLD
	add_child(hinge)
	_solid(LEFT if side < 0.0 else RIGHT, hinge, _cloth)
	_inks.append(_solid(null, hinge, _cloth))
	_inks[-1].name = "Ink"
	var x := side * MIDDLE * CELL
	_names.append(_line(hinge, Vector3(x, TITLE_Y * CELL, 0.004)))
	if side > 0.0:
		_hold = _line(hinge, Vector3(x, -35.0 * CELL, 0.004))
	return hinge


static func _line(leaf: Node3D, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.position = at
	l.font = FONT
	l.font_size = 128
	l.outline_size = 0
	l.modulate = WORDS
	l.shaded = true
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	l.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	leaf.add_child(l)
	return l


static func _write(l: Label3D, words: String, height: float) -> void:
	var clean := words.replace("\n", " ").strip_edges()
	if clean.length() > 17:
		clean = clean.left(16).strip_edges() + "…"
	l.text = clean
	l.pixel_size = minf(height / l.font_size, 0.305 / maxf(1.0, FONT.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))


# ------------------------------------------------------------------------------------------------ the spell on the leaves

## With two signs each has a leaf; a single one has the right leaf and its name the left.
func show_spell(card: Dictionary) -> void:
	_clock = 0.0
	var all := Line.parts(card.get("school_a", ""), card.get("school_b", "") if card.get("b", "") != "" else "", card.get("form", ""), card.get("inverse") == true)
	if card.get("a", "") == "":
		all = []
	var one: bool = card.get("b", "") == ""
	var words := String(card.get("name", "")).split(" ", false)
	var cut := ceili(words.size() / 2.0)
	_write(_names[0], " ".join(words.slice(0, cut)), TITLE)
	_write(_names[1], " ".join(words.slice(cut)), TITLE)
	var x := MIDDLE * CELL
	_names[0].position.y = 0.05 if one else TITLE_Y * CELL
	_names[1].get_parent().remove_child(_names[1])
	(left if one else right).add_child(_names[1])
	_names[1].position = Vector3(-x, -0.055, 0.004) if one else Vector3(x, TITLE_Y * CELL, 0.004)
	var beam: bool = card.get("form", "") == "beam" and not all.is_empty()
	_write(_hold, "hold" if beam else "", 0.074)          # (a Ray is the same flick, held)
	var hues := Recipe.hues(card.get("school_a", ""), card.get("school_b", ""))
	_parts = [all.slice(0, 0 if one else 1), all.slice(0 if one else 1)]
	var k := INF          # (the signs are about as large as each other, as they are drawn)
	var rooms := []
	for i in 2:
		rooms.append(Rect2(Vector2(MIDDLE * (i * 2 - 1), -ROOM_Y) - ROOM * 0.5, ROOM - Vector2(0, 13.0 if beam and i == 1 else 0.0)))
		if not _parts[i].is_empty():
			var at := Ink.laid(_parts[i], rooms[i], PEN)
			k = minf(k, Line.bounds(at[0].points).size.length() / Line.bounds(_parts[i][0].points).size.length())
	for i in 2:
		_inks[i].visible = not _parts[i].is_empty()
		if _parts[i].is_empty():
			continue
		_parts[i] = Ink.laid(_parts[i], rooms[i], PEN, k * 1.5)
		var key := "%s %s %s %s %d" % [card.get("school_a", ""), card.get("school_b", ""), card.get("form", ""), card.get("inverse") == true, i]
		if not _sewn.has(key):
			_sewn[key] = Recipe.applique(_parts[i], hues, PEN, {"button": i == 0 or one, "end": i == 1}).mesh(Vector3(0, 0, 0.3), CELL, 1, false)
		_inks[i].mesh = _sewn[key]
	_times = Ink.timeline(_parts[0] + _parts[1]) if not all.is_empty() else []


# ------------------------------------------------------------------------------------------------ ribbons

func set_ribbons(cards: Array, page: int) -> void:
	for i in 4:
		if i >= _ribbons.size():
			var node := _solid(null, left, _cloth.duplicate())
			node.name = "Ribbon%d" % i
			node.extra_cull_margin = 0.3
			_ribbons.append(node)
		var r := _ribbons[i]
		r.visible = i < cards.size()
		if not r.visible:
			continue
		var card: Dictionary = cards[i]
		var open := i == page
		var long := 52 if open else 44
		var key := "%s %s %d" % [card.school_a, card.get("school_b", "") if card.get("b", "") != "" else "", long]
		if not _sewn.has(key):
			_sewn[key] = Recipe.ribbon([card.school_a, card.get("school_b", "") if card.get("b", "") != "" else ""], long, 19, Recipe.dye(card.school_a)).mesh(Vector3(0, 0, 1), CELL)
		r.mesh = _sewn[key]
		var mat := r.material_override as ShaderMaterial
		mat.set_shader_parameter("reach", long * CELL)
		mat.set_shader_parameter("hang", 0.012)
		mat.set_shader_parameter("sway", 0.0 if _still else 0.010)
		mat.set_shader_parameter("phase", i * 1.7)
		r.position = Vector3(-72.0, 35.0 - 23.5 * i, -3.0) * CELL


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
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
