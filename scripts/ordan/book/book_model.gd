extends Node3D
## The spellbook as a thing in the world: the academy's book in miniature, made of the same cells (book_cells.gd, baked into the
## meshes of art/book/ by tools/bake_book.gd). Nothing here knows of hands, wizards or keys: whoever carries it sets its transform.
## +Z is the reading side, the spine is the local Y axis, the sizes are those of HeldVolume before zoom (0.79 x 0.45 m, open).
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: the line of the academy's page (spell_line.gd), crisp and
##                        in the same colours and proportions: one sign on each leaf, the ending with the last one
##   set_ribbons(cards, page)     up to four silk ribbons out of the left edge, the open page's one lit and longer
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Look := preload("res://scripts/ordan/book/book_look.gd")
const Cells := preload("res://scripts/ordan/book/book_cells.gd")
const Line := Look.Line
const Ink := Look.Ink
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
const ROOM := Vector2(31, 25)                      # what a sign may take of a leaf together with its ending, in cells
const PEN := 2.7
var left: Node3D
var right: Node3D
var _turn: Node3D
var _inks: Array[MeshInstance3D] = []
var _names: Array[Label3D] = []
var _hold: Label3D
var _spark: MeshInstance3D
var _thumb: MeshInstance3D
var _ribbons: Array[MeshInstance3D] = []
var _clock := 0.0
var _parts := [[], []]                              # what lies on each leaf
var _times := []
var _turning := -1.0
var _still := false
static var _matter: ShaderMaterial


func _init() -> void:
	name = "BookModel"
	if _matter == null:
		_matter = ShaderMaterial.new()
		_matter.shader = load("res://art/shaders/book/cells.gdshader")
		_matter.set_shader_parameter("own", 0.42)
	left = _half(-1.0)
	right = _half(1.0)
	var spine := _solid(SPINE, self)
	spine.position.z = -3.0 * CELL
	_turn = Node3D.new()
	_solid(PAGE, _turn)
	_turn.position.z = 0.014
	_turn.visible = false
	add_child(_turn)
	var light := Ink.new(1.0, false)
	light.dot(Vector2.ZERO, 2.1, Color("ffb01f"))
	light.dot(Vector2.ZERO, 1.4, Color("fffbe6"))
	_spark = MeshInstance3D.new()
	_spark.mesh = light.mesh()
	_spark.material_override = _line_matter()
	_spark.scale = Vector3.ONE * CELL
	_spark.visible = false
	_plain(_spark)
	right.add_child(_spark)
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
	ink.scale = Vector3.ONE * CELL
	ink.position.z = CELL * 0.22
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

## With two signs each has a leaf; a single one has the right leaf and its name the left. One red start says where the line begins;
## a few quiet dots lead over the gutter to the second sign; the ending goes on from the last sign's own end.
func show_spell(card: Dictionary) -> void:
	_clock = 0.0
	var all := Line.parts(card.get("school_a", ""), card.get("school_b", "") if card.get("b", "") != "" else "", card.get("form", ""), card.get("inverse") == true)
	if card.get("a", "") == "":
		all = []
	var one: bool = card.get("b", "") == ""
	var words := String(card.get("name", "")).split(" ", false)
	var cut := ceili(words.size() / 2.0)
	_write(_names[0], " ".join(words.slice(0, cut)), 0.094)
	_write(_names[1], " ".join(words.slice(cut)), 0.094)
	var x := (LEAF.x + GUTTER) * 0.5 * CELL
	_names[0].position.y = 0.05 if one else 15.6 * CELL
	_names[1].get_parent().remove_child(_names[1])
	(left if one else right).add_child(_names[1])
	_names[1].position = Vector3(-x, -0.055, 0.004) if one else Vector3(x, 15.6 * CELL, 0.004)
	var beam: bool = card.get("form", "") == "beam" and not all.is_empty()
	_write(_hold, "hold" if beam else "", 0.080)          # (a Ray is the same flick, held)
	var hues := Look.hues(card.get("school_a", ""), card.get("school_b", ""))
	_parts = [all.slice(0, 0 if one else 1), all.slice(0 if one else 1)]
	var k := INF          # (both leaves at one scale: the signs are as large to each other as they are drawn)
	var rooms := []
	for i in 2:
		rooms.append(Rect2(Vector2((GUTTER + (LEAF.x - GUTTER) * 0.5) * (i * 2 - 1) - ROOM.x * 0.5, (1.0 if beam else 3.0) - ROOM.y * 0.5),
			ROOM - Vector2(0, 2.0 if beam else 0.0)))
		if not _parts[i].is_empty():
			var at := Ink.laid(_parts[i], rooms[i], PEN)
			k = minf(k, Line.bounds(at[0].points).size.length() / Line.bounds(_parts[i][0].points).size.length())
	for i in 2:
		_inks[i].visible = not _parts[i].is_empty()
		if _parts[i].is_empty():
			continue
		_parts[i] = Ink.laid(_parts[i], rooms[i], PEN, k)
		var ink := Ink.new(PEN, false)
		ink.lip = PEN * 0.22
		_lead_over(ink, i)
		ink.spell(_parts[i], hues, {"dot": i == 0 or one, "end": i == 1, "signs": _still})
		_inks[i].mesh = ink.mesh()
		_inks[i].material_override = _line_matter()
		_inks[i].set_meta("long", ink.length)
	_times = Ink.timeline(_parts[0] + _parts[1]) if not all.is_empty() else []
	_spark.visible = false


static func _line_matter() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/line_world.gdshader")
	mat.set_shader_parameter("trail", 9.0)
	return mat


## From where the first sign ends straight to where the second begins: a few dots, only between the two and not in the gutter.
func _lead_over(ink: Ink, leaf: int) -> void:
	if _parts[0].is_empty() or _parts[1].is_empty():
		return
	var a: Vector2 = _parts[0][-1].points[-1]
	var b: Vector2 = _parts[1][0].points[0]
	var ends: float = Line.bounds(_parts[0][0].points).end.x + PEN
	for n in range(1, int(a.distance_to(b) / 2.4)):
		var p := a.move_toward(b, n * 2.4)
		if p.x > ends and p.distance_to(b) > PEN and absf(p.x) > GUTTER + 0.5 and (p.x > 0.0) == (leaf == 1):
			ink.dot(p, 0.52, Look.SEPIA.lightened(0.15), Ink.FAR)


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
			for old in r.get_children():
				old.free()
			var cloth := Vector2(cells) * 18.0
			r.mesh = Cells.ribbon(cells.x, cells.y, Look.dye(Caster.school_color(card.school_a)).lightened(0.06)).mesh(Vector3(0, cells.y * 0.5, 0.5))
			r.material_override = ShaderMaterial.new()
			r.material_override.shader = load("res://art/shaders/book/silk_world.gdshader")
			var thread := MeshInstance3D.new()
			thread.mesh = Look.threads([card.school_a, card.get("school_b", "") if card.get("b", "") != "" else ""], cloth, cloth.y * 0.68, 15.0, false, false).mesh()
			thread.material_override = _line_matter()
			thread.extra_cull_margin = 0.5
			_plain(thread)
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
			thread.material_override.set_shader_parameter("lift", CELL * 0.68)
		r.position = Vector3(-(LEAF.x - 0.5) * CELL, (16.5 - 11.0 * i) * CELL, (0.8 if open else -0.2) * CELL)


# ------------------------------------------------------------------------------------------------ moving

func unfold(k: float) -> void:
	left.rotation.y = lerpf(1.5, FOLD, k)
	right.rotation.y = -lerpf(1.5, FOLD, k)
	if k < 0.95:
		_spark.visible = false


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
			if now.x >= first and (now.x <= first + long or i == 1):
				var hinge := left if i == 0 else right
				if _spark.get_parent() != hinge:
					_spark.reparent(hinge, false)
				var p := Ink.spot(_parts[i], now.x - first)
				_spark.position = Vector3(p.x, -p.y, 0.45) * CELL
				_spark.visible = now.y > 0.3
			first += long
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
