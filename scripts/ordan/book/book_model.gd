extends Node3D
## The spellbook as a thing in the world: the academy's book in miniature, made of the same cells (book_cells.gd, baked into the
## meshes of art/book/ by tools/bake_book.gd). Nothing here knows of hands, wizards or keys: whoever carries it sets its transform.
## +Z is the reading side, the spine is the local Y axis, the sizes are those of HeldVolume before zoom (0.79 x 0.45 m, open).
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: one big sign on each leaf, the ending's red arrow
##   set_ribbons(cards, page)     up to four silk ribbons out of the left edge, the open page's one lit and longer
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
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
## Which way the pen leaves the last sign, in signs' sizes (y down): the same as on the academy's pages.
const TAIL := {"wall": Vector2(0.52, 0), "rune": Vector2(0, 0.52), "raise": Vector2(0, -0.52), "bolt": Vector2(0.4, -0.36), "beam": Vector2(0.4, -0.36)}
const SIGN := 22                                   # a sign's longer side ..
const ROOM := Vector2i(30, 25)                     # .. and what it may take of a leaf together with its arrow, in cells
const PEN := 3
var left: Node3D
var right: Node3D
var _turn: Node3D
var _inks: Array[MeshInstance3D] = []
var _names: Array[Label3D] = []
var _hold: Label3D
var _link: MultiMeshInstance3D
var _thumb: MeshInstance3D
var _ribbons: Array[MeshInstance3D] = []
var _clock := 0.0
var _turning := -1.0
var _still := false
static var _matter: ShaderMaterial


func _init() -> void:
	name = "BookModel"
	if _matter == null:
		_matter = ShaderMaterial.new()
		_matter.shader = load("res://art/shaders/book/cells.gdshader")
		_matter.set_shader_parameter("own", 0.56)
	left = _half(-1.0)
	right = _half(1.0)
	var spine := _solid(SPINE, self)
	spine.position.z = -3.0 * CELL
	_turn = Node3D.new()
	_solid(PAGE, _turn)
	_turn.position.z = 0.014
	_turn.visible = false
	add_child(_turn)
	_link = MultiMeshInstance3D.new()
	_plain(_link)
	add_child(_link)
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
	_solid(LEFT if side < 0.0 else RIGHT, hinge)
	var ink := MeshInstance3D.new()
	ink.name = "Ink"
	ink.scale = Vector3(CELL, CELL, CELL * 0.8)
	_plain(ink)
	hinge.add_child(ink)
	_inks.append(ink)
	var x := side * (LEAF.x + GUTTER) * 0.5 * CELL
	_names.append(_line(hinge, Vector3(x, 15.6 * CELL, 0.004)))
	if side > 0.0:
		_hold = _line(hinge, Vector3(x, -16.4 * CELL, 0.004))
	return hinge


static func _line(leaf: Node3D, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.position = at
	l.font = FONT
	l.font_size = 128
	l.outline_size = 0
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

## With two signs each has a leaf; a single one has the right leaf and its name the left. One red start says where the line begins, a
## row of dots carries it over the gutter to the second sign, and the red arrow goes on from the last sign's own end.
func show_spell(card: Dictionary, bright: Callable = Caster.school_color) -> void:
	_clock = 0.0
	var a: String = card.get("a", "")
	var b: String = card.get("b", "")
	var one := b == ""
	var words := String(card.get("name", "")).split(" ", false)
	var cut := ceili(words.size() / 2.0)
	_write(_names[0], " ".join(words.slice(0, cut)), 0.094)
	_write(_names[1], " ".join(words.slice(cut)), 0.094)
	var x := (LEAF.x + GUTTER) * 0.5 * CELL
	_names[0].position.y = 0.05 if one else 15.6 * CELL
	_names[1].get_parent().remove_child(_names[1])
	(left if one else right).add_child(_names[1])
	_names[1].position = Vector3(-x, -0.055, 0.004) if one else Vector3(x, 15.6 * CELL, 0.004)
	var form: String = card.get("form", "")
	_write(_hold, "hold" if form == "beam" and a != "" else "", 0.080)          # (a Ray is the same flick, held)
	var from := _lay(0, "" if one else a, bright.call(card.get("school_a", "")), "", true)
	var to := _lay(1, a if one else b, bright.call(card.get("school_a" if one else "school_b", "")), form, one)
	_link.multimesh = null
	if not one and a != "":
		_trail(from, to)


## The sign on one leaf, as blocks. Returns where its line starts and ends and its box, in cells: x from the spine, y up from the middle.
func _lay(i: int, sign: String, school: Color, form: String, first: bool) -> Dictionary:
	var node := _inks[i]
	node.visible = sign != ""
	if sign == "":
		return {}
	var path := GlyphBank.canonical_path(sign)
	var box := Look.bounds(path)
	var unit := maxf(box.size.x, box.size.y)
	var tail: Vector2 = TAIL.get(form, Vector2.ZERO)
	var most := SIGN
	var opts := {"bead": first}
	if tail != Vector2.ZERO:
		var all := box.expand(path[-1] + tail * unit).size / unit
		most = mini(SIGN, floori(minf(ROOM.x / all.x, (ROOM.y - (3 if form == "beam" else 0)) / all.y)))
		opts.way = tail
		opts.shaft = roundi(tail.length() * most) - PEN - 1
		opts.barb = 6.0
	var c := school.lerp(Look.INK, 0.16)
	c *= clampf(0.34 / maxf(Look.luma(c), 0.05), 1.0, 2.0) * clampf(0.52 / maxf(Look.luma(c), 0.05), 0.7, 1.0)          # (clear of the dark and of the page)
	c = Color(minf(c.r, 1.0), minf(c.g, 1.0), minf(c.b, 1.0))
	var v: RefCounted = Cells.ink(path, most, PEN, c, opts)
	while v.get_meta("gap") < 4.0 and opts.barb > 4.0:          # (a C begins where its arrow would fly: a smaller arrow)
		opts.barb -= 0.5
		opts.shaft = maxi(1, opts.shaft - 1)
		v = Cells.ink(path, most, PEN, c, opts)
	# its middle on the leaf: a little under the name
	var leaf := Vector2(GUTTER + (LEAF.x - GUTTER) * 0.5 + 0.5, -1.0 if form == "beam" else -3.0)
	var corner := Vector2((leaf.x if i == 1 else -leaf.x) - v.size.x * 0.5, leaf.y + v.size.y * 0.5).round()          # (upper left)
	node.mesh = v.mesh(Vector3(-corner.x, corner.y, 0), false)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/cells_ink.gdshader")
	mat.set_shader_parameter("shine", school.lerp(Color("ffe08a"), 0.72))
	node.material_override = mat
	var out := func(p: Vector2i) -> Vector2: return corner + Vector2(p.x + 0.5, -p.y - 0.5)
	return {"start": out.call(v.get_meta("start")), "end": out.call(v.get_meta("end")), "box": Rect2(corner.x, corner.y - v.size.y, v.size.x, v.size.y)}


## Single red cells from where the first sign ends to where the second starts, round the ink and never through it: the pen stays down.
func _trail(from: Dictionary, to: Dictionary) -> void:
	var a: Vector2 = from.end
	var b: Vector2 = to.start + Vector2(-PEN, 0)
	var box: Rect2 = from.box
	var way: PackedVector2Array
	if a.x < box.end.x - 5.0:          # (it ends on the far side: over the sign, or under it, and down into the gutter)
		var y := box.end.y + 1.5 if box.end.y - a.y < a.y - box.position.y else box.position.y - 1.5
		way = [Vector2(a.x + 3.0, y), Vector2(box.end.x - 1.0, y), Vector2(box.end.x + 1.5, y + signf(b.y - y) * 2.5), b]
	else:
		way = [a + Vector2(PEN, 0), b]
	var spots: Array[Vector2] = []
	var ahead := 0.0
	for i in way.size() - 1:
		var long := way[i].distance_to(way[i + 1])
		while ahead <= long:
			spots.append(way[i].lerp(way[i + 1], ahead / maxf(long, 0.01)))
			ahead += 2.0
		ahead -= long
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var cube := BoxMesh.new()
	cube.size = Vector3.ONE * CELL
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("c9543f")
	mat.emission_enabled = true
	mat.emission = Color("c9543f")
	mat.emission_energy_multiplier = 0.55
	cube.material = mat
	mm.mesh = cube
	mm.instance_count = spots.size()
	for i in spots.size():
		var p := Vector2(roundf(spots[i].x - 0.5) + 0.5, roundf(spots[i].y - 0.5) + 0.5) * CELL
		var deep := 0.0 if absf(p.x) > GUTTER * CELL else 0.3
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -signf(p.x) * FOLD).scaled_local(Vector3(1, 1, 0.5)),
			Vector3(p.x * cos(FOLD), p.y, absf(p.x) * sin(FOLD) + (0.25 - deep) * CELL)))
	_link.multimesh = mm


# ------------------------------------------------------------------------------------------------ ribbons

## The reader's thumb lies at `at` (the book's own metres, x and y): a shade under it. Vector2.INF: no thumb.
func thumb(at: Vector2) -> void:
	if _thumb == null:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(0.16, 0.07, 0.10, 0.34)
		var quad := QuadMesh.new()
		quad.size = Vector2(4, 9) * CELL
		quad.material = mat
		_thumb = MeshInstance3D.new()
		_thumb.mesh = quad
		_plain(_thumb)
		add_child(_thumb)
	_thumb.visible = at != Vector2.INF
	if _thumb.visible:
		_thumb.position = Vector3(at.x, at.y, absf(at.x) * sin(FOLD) + 0.002)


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
			r.mesh = Cells.ribbon(cells.x, cells.y, Look.dye(Caster.school_color(card.school_a)).lightened(0.06), Look.paths(key.slice(0, 2)), 7).mesh(Vector3(0, cells.y * 0.5, 0.5))
			var mat := ShaderMaterial.new()
			mat.shader = load("res://art/shaders/book/silk_world.gdshader")
			mat.set_shader_parameter("cloth", Vector2(cells) * 18.0)
			mat.set_shader_parameter("metre", UNIT)
			mat.set_shader_parameter("free_at", 100.0)
			mat.set_shader_parameter("droop", 0.10)
			mat.set_shader_parameter("sway", 0.0 if Look.still() else 0.07)
			mat.set_shader_parameter("phase", i * 1.7)
			mat.set_shader_parameter("lit", 1.0 if open else 0.0)
			mat.set_shader_parameter("own", 0.80 if open else 0.72)
			r.material_override = mat
		r.position = Vector3(-(LEAF.x - 0.5) * CELL, (16.5 - 11.0 * i) * CELL, (0.8 if open else -0.2) * CELL)


# ------------------------------------------------------------------------------------------------ moving

func unfold(k: float) -> void:
	left.rotation.y = lerpf(1.5, FOLD, k)
	right.rotation.y = -lerpf(1.5, FOLD, k)
	_link.visible = k > 0.95


func turn_page() -> void:
	if not _still:
		_turning = 0.0
		_turn.visible = true


## The light runs along the first sign and goes on along the second.
func tick(dt: float) -> void:
	_clock += dt
	var two := _inks[0].visible
	var at := Look.light_at(_clock) if not _still else -1.0
	for i in 2:
		if _inks[i].visible and _inks[i].material_override != null:
			var head := at if not two or at < 0.0 else at * 2.0 - i
			(_inks[i].material_override as ShaderMaterial).set_shader_parameter("head", head if head >= 0.0 and head < 1.3 else -1.0)
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
