extends Node3D
## The spellbook as a thing in the world: the academy's book in miniature, made of the same cells (book_cells.gd, baked into the
## meshes of art/book/ by tools/bake_book.gd). Nothing here knows of hands, wizards or keys: whoever carries it sets its transform.
## +Z is the reading side, the spine is the local Y axis, the sizes are those of HeldVolume before zoom (0.79 x 0.45 m, open).
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: the line of the academy's page (spell_line.gd), crisp and
##                        in the same light and proportions: one sign in each leaf's niche, the ending with the last one
##   set_ribbons(cards, page)     up to four silk ribbons out of the left edge, the open page's one lit and longer
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
const Line := Look.Line
const Ink := Look.Ink
const Light := Look.Light
const FONT := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const LEFT := preload("res://art/book/hand_left.res")
const RIGHT := preload("res://art/book/hand_right.res")
const SPINE := preload("res://art/book/hand_spine.res")
const PAGE := preload("res://art/book/hand_leaf.res")
const CELL := 0.395 / 41.0                         # metres; 18 page units
const UNIT := CELL / 18.0
const FOLD := 0.105
const TURN_S := 0.38
const LEAF := Vector2i(36, 41)                     # cells of an open leaf, and how many of them lie in the gutter's shade
const GUTTER := 3
const NICHE := Rect2(-14, -15, 28, 30)            # the hollow of a leaf round its middle, in cells, and where that middle is
const NICHE_AT := Vector2(19, 2.5)
const PEN := 2.1
const TITLE := 0.080
const TITLE_Y := 16.4
var left: Node3D
var right: Node3D
var _turn: Node3D
var _inks: Array[MeshInstance3D] = []
var _names: Array[Label3D] = []
var _hold: Label3D
var _ribbons: Array[MeshInstance3D] = []
var _clock := 0.0
var _parts := [[], []]                              # what lies on each leaf
var _times := []
var _turning := -1.0
var _still := false
static var _matter: ShaderMaterial
var _walls: Array[ShaderMaterial] = []             # each leaf is lit by its own sign


func _init() -> void:
	name = "BookModel"
	if _matter == null:
		_matter = ShaderMaterial.new()
		_matter.shader = load("res://art/shaders/book/cells.gdshader")
		_matter.set_shader_parameter("own", 0.50)
	left = _half(-1.0)
	right = _half(1.0)
	var spine := _solid(SPINE, self)
	spine.position.z = -3.0 * CELL
	_turn = Node3D.new()
	_solid(PAGE, _turn)
	_turn.position.z = 0.014
	_turn.visible = false
	add_child(_turn)
	_still = Look.still()


static func _plain(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _solid(mesh: Mesh, parent: Node3D) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = _matter
	node.scale = Vector3.ONE * CELL
	_plain(node)
	parent.add_child(node)
	return node


func _half(side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "Left" if side < 0.0 else "Right"
	hinge.rotation.y = -side * FOLD
	add_child(hinge)
	var leaf := _solid(LEFT if side < 0.0 else RIGHT, hinge)
	leaf.material_override = _matter.duplicate()
	_walls.append(leaf.material_override)
	var ink := MeshInstance3D.new()
	ink.name = "Ink"
	ink.scale = Vector3.ONE * CELL
	ink.position.z = CELL * -1.6          # (it hangs in the niche, before its dark wall)
	_plain(ink)
	hinge.add_child(ink)
	_inks.append(ink)
	var x := side * (LEAF.x + GUTTER) * 0.5 * CELL
	_names.append(_line(hinge, Vector3(x, TITLE_Y * CELL, 0.004)))
	if side > 0.0:
		_hold = _line(hinge, Vector3(x, -14.6 * CELL, 0.004))
	return hinge


static func _line(leaf: Node3D, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.position = at
	l.font = FONT
	l.font_size = 128
	l.outline_size = 26
	l.outline_modulate = Color(Cells.DEEP, 0.9)
	l.modulate = Look.INK
	l.shaded = false
	l.double_sided = false
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_plain(l)
	leaf.add_child(l)
	return l


static func _write(l: Label3D, words: String, height: float) -> void:
	var clean := words.replace("\n", " ").strip_edges()
	if clean.length() > 17:
		clean = clean.left(16).strip_edges() + "…"
	l.text = clean
	l.pixel_size = minf(height / l.font_size, 0.305 / maxf(1.0, FONT.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))


# ------------------------------------------------------------------------------------------------ the spell on the leaves

## With two signs each has a leaf; a single one has the right leaf and its name the left. One red start says where the line begins;
## the ending goes on from the last sign's own end.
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
	var x := (LEAF.x + GUTTER) * 0.5 * CELL
	_names[0].position.y = 0.05 if one else TITLE_Y * CELL
	_names[1].get_parent().remove_child(_names[1])
	(left if one else right).add_child(_names[1])
	_names[1].position = Vector3(-x, -0.055, 0.004) if one else Vector3(x, TITLE_Y * CELL, 0.004)
	var beam: bool = card.get("form", "") == "beam" and not all.is_empty()
	_write(_hold, "hold" if beam else "", 0.074)          # (a Ray is the same flick, held)
	_parts = [all.slice(0, 0 if one else 1), all.slice(0 if one else 1)]
	var k := INF          # (the signs are about as large as each other, as they are drawn)
	var rooms := []
	var holes := []
	for i in 2:
		var hole := Rect2(NICHE.position + Vector2(NICHE_AT.x * (i * 2 - 1), NICHE_AT.y), NICHE.size)
		holes.append(hole)
		rooms.append(hole.grow_individual(-1.6, -1.6, -1.6, -(6.5 if beam and i == 1 else 2.0)))
		if not _parts[i].is_empty():
			var at := Ink.laid(_parts[i], rooms[i], PEN, INF, 0.9 if i == 0 or one else 0.0, i == 1)
			k = minf(k, Line.bounds(at[0].points).size.length() / Line.bounds(_parts[i][0].points).size.length())
	for i in 2:
		_inks[i].visible = not _parts[i].is_empty()
		_walls[i].set_shader_parameter("lamp", Vector4.ZERO)
		if _parts[i].is_empty():
			continue
		var star := 0.9 if i == 0 or one else 0.0
		_parts[i] = Ink.laid(_parts[i], rooms[i], PEN, k * 1.3, star, i == 1)
		var made := Light.sheet(_parts[i], holes[i], PEN, {"world": true, "cell": 1.0, "grid_at": Vector2(0, 0.5), "star": star, "end": i == 1, "still": _still,
			"ground": 0.5, "halo": 0.9})
		_inks[i].mesh = made[0]
		_inks[i].material_override = made[1]
		_inks[i].set_meta("long", _parts[i].reduce(func(sum: float, part: Dictionary) -> float: return sum + Ink.long(part.points), 0.0))
		var mid := Line.bounds(Line.whole(_parts[i])).get_center()
		_walls[i].set_shader_parameter("lamp", Vector4(mid.x, -mid.y, 1.5, 1.6 if _parts[i][0].school != "air" else 0.7))
		var c := Light.tone(_parts[i][0].school).srgb_to_linear()
		_walls[i].set_shader_parameter("lamp_colour", Vector3(c.r, c.g, c.b))
	_times = Ink.timeline(_parts[0] + _parts[1]) if not all.is_empty() else []


static func _thread_matter() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/line_world.gdshader")
	return mat


# ------------------------------------------------------------------------------------------------ ribbons

func set_ribbons(cards: Array, page: int) -> void:
	for i in 4:
		if i >= _ribbons.size():
			var node := MeshInstance3D.new()
			node.name = "Ribbon%d" % i
			_plain(node)
			node.extra_cull_margin = 0.5
			left.add_child(node)
			_ribbons.append(node)
		var r := _ribbons[i]
		r.visible = i < cards.size()
		if not r.visible:
			continue
		var card: Dictionary = cards[i]
		var open := i == page
		var cells := Vector2i(27 if open else 23, 9)
		var key := [card.a, card.get("b", ""), card.school_a, cells.x]
		if not r.has_meta("key") or r.get_meta("key") != key:
			r.set_meta("key", key)
			for old in r.get_children():
				old.free()
			var cloth := Vector2(cells) * 18.0
			r.mesh = Cells.ribbon(cells.x, cells.y, Look.dye(Caster.school_color(card.school_a)).lightened(0.06)).mesh(Vector3(0, cells.y * 0.5, 0.5))
			r.material_override = ShaderMaterial.new()
			r.material_override.shader = load("res://art/shaders/book/silk_world.gdshader")
			var thread := MeshInstance3D.new()
			thread.mesh = Look.threads([card.school_a, card.get("school_b", "") if card.get("b", "") != "" else ""], cloth, cloth.y * 0.68, 15.0, false, false).mesh()
			thread.material_override = _thread_matter()
			thread.extra_cull_margin = 0.5
			_plain(thread)
			thread.custom_aabb = AABB(Vector3(-0.4, -0.2, -0.05), Vector3(0.5, 0.4, 0.1))
			r.add_child(thread)
			for mat: ShaderMaterial in [r.material_override, thread.material_override]:
				mat.set_shader_parameter("cloth", cloth)
				mat.set_shader_parameter("metre", UNIT)
				mat.set_shader_parameter("free_at", 100.0)
				mat.set_shader_parameter("droop", 0.10)
				mat.set_shader_parameter("sway", 0.0 if Look.still() else 0.07)
				mat.set_shader_parameter("phase", i * 1.7)
				mat.set_shader_parameter("lit", 1.0 if open else 0.0)
				mat.set_shader_parameter("own", 0.80 if open else 0.72)
			thread.material_override.set_shader_parameter("bent", true)
			thread.material_override.set_shader_parameter("lift", CELL * 0.9)
		r.position = Vector3(-(LEAF.x - 0.5) * CELL, (16.5 - 11.0 * i) * CELL, (0.8 if open else -0.2) * CELL)


# ------------------------------------------------------------------------------------------------ moving

func unfold(k: float) -> void:
	left.rotation.y = lerpf(1.5, FOLD, k)
	right.rotation.y = -lerpf(1.5, FOLD, k)


func turn_page() -> void:
	if not _still:
		_turning = 0.0
		_turn.visible = true


## The light goes as the wand does: along the first sign, a stop, along the second, and out with the ending.
func tick(dt: float) -> void:
	_clock += dt
	if not _still and not _times.is_empty() and _turning < 0.0:
		var now := Ink.light(_times, _clock)
		var first := 0.0
		for i in 2:
			if _parts[i].is_empty():
				continue
			var long: float = _inks[i].get_meta("long")
			var mat := _inks[i].material_override as ShaderMaterial
			mat.set_shader_parameter("head", now.x - first)
			mat.set_shader_parameter("glow", now.y)
			first += long
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
