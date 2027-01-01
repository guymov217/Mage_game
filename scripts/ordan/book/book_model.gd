extends Node3D
## The spellbook as a thing in the world: the academy's book in miniature, with its leather, brass corners, paper, ink and ribbons
## (book_look.gd). Nothing here knows of hands, wizards or keys: whoever carries it sets its transform. +Z is the reading side, the
## spine is the local Y axis, the sizes are those of HeldVolume before zoom (0.79 x 0.51 m when it lies open).
##   show_spell(card)     {a, b: symbol ids, school_a, school_b, form, name}: one big sign on each leaf, the ending's red arrow
##   set_ribbons(cards, page)     up to four silk ribbons out of the left edge, the open page's one lit and longer
##   unfold(k)            0 shut .. 1 open            turn_page()          tick(dt) every frame while it is open
const Look := preload("res://scripts/ordan/book/book_look.gd")
const FONT := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const HALF := 0.395
const RISE := 0.255
const FOLD := 0.105
const TURN_S := 0.38
const LEAF := Vector2(0.3675, 0.457)               # (the leaf's share of the board, as in the picture)
const UNIT := 0.00109                              # metres per page unit
const BOARD_Z := -0.034
## Which way the pen leaves the last sign, in signs' sizes (y down): the same as on the academy's pages.
const TAIL := {"wall": Vector2(0.52, 0), "rune": Vector2(0, 0.52), "raise": Vector2(0, -0.52), "bolt": Vector2(0.4, -0.36), "beam": Vector2(0.4, -0.36)}
var left: Node3D
var right: Node3D
var _turn: Node3D
var _inks: Array[MeshInstance3D] = []
var _names: Array[Label3D] = []
var _hold: Label3D
var _link: MultiMeshInstance3D
var _thumb: MeshInstance3D
var _ribbons: Array[MeshInstance3D] = []
var _long := [0.0, 0.0]
var _clock := 0.0
var _turning := -1.0
var _still := false
static var _solid := {}


func _init() -> void:
	name = "BookModel"
	left = _half(-1.0)
	right = _half(1.0)
	var spine := MeshInstance3D.new()
	var st := _start()
	_block(st, Vector3(0, 0, BOARD_Z - 0.013), Vector3(0.062, RISE * 2.0, 0.030), Vector2(-9, 400), 0.34)
	for y: float in [-0.235, -0.12, 0.0, 0.12, 0.235]:          # (the raised bands a book is sewn on)
		_block(st, Vector3(0, y, BOARD_Z - 0.019), Vector3(0.066, 0.020, 0.032), Vector2(-22, -18) if absf(y) > 0.2 else Vector2(-9, 420), 0.42)
	spine.mesh = st.commit()
	spine.material_override = _matter("hand_book")
	_plain(spine)
	add_child(spine)
	_turn = Node3D.new()
	var leaf := MeshInstance3D.new()
	leaf.mesh = _leaf(1.0, false)
	leaf.material_override = _matter("hand_book", true)
	_plain(leaf)
	_turn.add_child(leaf)
	_turn.position.z = 0.010
	_turn.visible = false
	add_child(_turn)
	_link = MultiMeshInstance3D.new()
	_plain(_link)
	add_child(_link)
	_still = Look.still()


static func _plain(node: GeometryInstance3D) -> void:
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _matter(key: String, both_sides := false) -> ShaderMaterial:
	var id := key + str(both_sides)
	if not _solid.has(id):
		var mat := ShaderMaterial.new()
		mat.shader = load("res://art/shaders/book/solid.gdshader")
		if both_sides:
			mat.shader = mat.shader.duplicate()
			mat.shader.code = mat.shader.code.replace("cull_back", "cull_disabled")
		mat.set_shader_parameter("skin", Look.picture(key))
		_solid[id] = mat
	return _solid[id]


static func _start() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


# ------------------------------------------------------------------------------------------------ paper and boards

## A place of the open book's picture (the page's own units) as UV of hand_book.webp.
static func _uv(p: Vector2) -> Vector2:
	return Vector2((p.x + 26.0) / 1492.0, (p.y + 24.0) / 848.0)


static func _page(x: float, y: float) -> Vector2:
	return Vector2(720.0 + x / HALF * 746.0, 400.0 - y / (RISE * 2.0) * 848.0)


static func _quad(st: SurfaceTool, p: Array, uv: Array, glow: float, shade: Array) -> void:
	var n: Vector3 = (p[2] - p[0]).cross(p[1] - p[0]).normalized()
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(glow, shade[i], 0))
		st.set_uv(uv[i])
		st.set_normal(n)
		st.add_vertex(p[i])


## A block whose face shows the picture where it stands; `side`: the place its flanks take their colour from. flat: the whole block has it.
static func _block(st: SurfaceTool, at: Vector3, size: Vector3, side: Vector2, glow: float, pictured := false) -> void:
	var h := size * 0.5
	var c := _uv(side)
	var one := [1.0, 1.0, 1.0, 1.0]
	for f: Array in [[Vector3.BACK, Vector3.RIGHT, Vector3.UP, 1.0], [Vector3.FORWARD, Vector3.LEFT, Vector3.UP, 0.8], [Vector3.LEFT, Vector3.BACK, Vector3.UP, 0.85],
			[Vector3.RIGHT, Vector3.FORWARD, Vector3.UP, 0.62], [Vector3.UP, Vector3.RIGHT, Vector3.FORWARD, 1.12], [Vector3.DOWN, Vector3.RIGHT, Vector3.BACK, 0.5]]:
		var p := []
		var uv := []
		for k: Vector2 in [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var v: Vector3 = at + (f[0] + f[1] * k.x + f[2] * k.y) * h
			p.append(v)
			uv.append(_uv(_page(v.x, v.y)) if pictured and f[0] == Vector3.BACK else c + Vector2(k.x * 0.004, -k.y * 0.006))
		_quad(st, p, uv, glow, one.map(func(o: float) -> float: return o * f[3]))


## How high the leaf stands over the board, `d` metres from the spine: steep out of the gutter, then nearly flat.
static func _bow(d: float) -> float:
	return -0.020 * exp(-d / 0.016) + 0.0045 * sin(clampf(d / LEAF.x, 0.0, 1.0) * PI)


static func _leaf(side: float, ink: bool, lift := 0.0) -> ArrayMesh:
	var st := _start()
	var cols := 14
	for i in cols:
		var a := pow(i / float(cols), 1.7) * LEAF.x
		var b := pow((i + 1) / float(cols), 1.7) * LEAF.x
		if side < 0.0:
			var t := a
			a = -b
			b = -t
		var h := LEAF.y * 0.5
		var p := [Vector3(a, h, _bow(absf(a)) + lift), Vector3(b, h, _bow(absf(b)) + lift), Vector3(b, -h, _bow(absf(b)) + lift), Vector3(a, -h, _bow(absf(a)) + lift)]
		var uv := []
		for v: Vector3 in p:
			uv.append(Vector2((v.x + (LEAF.x if side < 0.0 else 0.0)) / LEAF.x, 0.5 - v.y / LEAF.y) if ink else _uv(_page(v.x, v.y)))
		var dim := [a, b, b, a].map(func(d: float) -> float: return 1.0 - 0.52 * exp(-absf(d) / 0.013) - 0.16 * exp(-absf(d) / 0.05))
		_quad(st, p, uv, 0.84, dim)
	return st.commit()


func _half(side: float) -> Node3D:
	var hinge := Node3D.new()
	hinge.name = "Left" if side < 0.0 else "Right"
	hinge.rotation.y = -side * FOLD
	add_child(hinge)
	var st := _start()
	var cx := side * HALF * 0.5
	# the board: its face is the picture's leather rim with the gold on it
	_block(st, Vector3(cx, 0, BOARD_Z - 0.010), Vector3(HALF, RISE * 2.0, 0.020), Vector2(-9, 400), 0.40, true)
	# the sheets, a little smaller every one
	var n := 7
	for k in n:
		var z := lerpf(BOARD_Z, -0.0035, (k + 0.5) / n)
		var w := LEAF.x + 0.0085 * (1.0 - k / float(n))
		var e := Vector2(720.0 + side * (697.0 + 2.0 * (k % 4)), 300.0 + 40.0 * k)
		# (they stay under the open leaf where it dips into the gutter)
		var from := 0.016 * log(0.020 / clampf(-z - 0.0025, 0.0012, 0.020)) + 0.003
		_block(st, Vector3(side * (w + from) * 0.5, -0.0015, z), Vector3(w - from, LEAF.y + 0.003 * (1.0 - k / float(n)), (-0.0035 - BOARD_Z) / n * (0.80 if k % 2 == 0 else 1.0)), e, 0.52 - 0.02 * (n - k))
	# brass round the two outer corners, proud of the leather
	for end: float in [-1.0, 1.0]:
		_block(st, Vector3(side * (HALF - 0.0085), end * (RISE - 0.030), BOARD_Z - 0.007), Vector3(0.021, 0.066, 0.036), Vector2(-20, -18), 0.58, true)
		_block(st, Vector3(side * (HALF - 0.030), end * (RISE - 0.0085), BOARD_Z - 0.007), Vector3(0.066, 0.021, 0.036), Vector2(-20, -18), 0.58, true)
		_block(st, Vector3(side * (HALF - 0.011), end * (RISE - 0.011), BOARD_Z - 0.006), Vector3(0.030, 0.030, 0.040), Vector2(-20, -18), 0.62, true)
	if side > 0.0:          # the clasp
		_block(st, Vector3(HALF + 0.004, 0, BOARD_Z - 0.006), Vector3(0.018, 0.050, 0.030), Vector2(1452, 400), 0.58)
		_block(st, Vector3(HALF + 0.018, 0, BOARD_Z - 0.006), Vector3(0.016, 0.022, 0.014), Vector2(1452, 385), 0.58)
	var solid := MeshInstance3D.new()
	solid.mesh = st.commit()
	solid.material_override = _matter("hand_book")
	_plain(solid)
	hinge.add_child(solid)
	var leaf := MeshInstance3D.new()
	leaf.mesh = _leaf(side, false)
	leaf.material_override = _matter("hand_book")
	_plain(leaf)
	hinge.add_child(leaf)
	# the outside: a board of its own picture
	var st2 := _start()
	var z := BOARD_Z - 0.0206
	_quad(st2, [Vector3(cx + HALF * 0.5, RISE, z), Vector3(cx - HALF * 0.5, RISE, z), Vector3(cx - HALF * 0.5, -RISE, z), Vector3(cx + HALF * 0.5, -RISE, z)],
		[Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)], 0.42, [1.0, 1.0, 1.0, 1.0])
	var back := MeshInstance3D.new()
	back.mesh = st2.commit()
	back.material_override = _matter("hand_back")
	_plain(back)
	hinge.add_child(back)
	var ink := MeshInstance3D.new()
	ink.name = "Ink"
	ink.mesh = _leaf(side, true, 0.0022)
	_plain(ink)
	ink.visible = false
	hinge.add_child(ink)
	_inks.append(ink)
	_names.append(_line(hinge, Vector3(side * LEAF.x * 0.52, 0.178, 0.009)))
	if side > 0.0:
		_hold = _line(hinge, Vector3(side * LEAF.x * 0.52, -0.168, 0.009))
	return hinge


static func _line(leaf: Node3D, at: Vector3) -> Label3D:
	var l := Label3D.new()
	l.position = at
	l.font = FONT
	l.font_size = 128
	l.outline_size = 0
	l.modulate = Color("2c1626")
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
	l.pixel_size = minf(height / l.font_size, 0.315 / maxf(1.0, FONT.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x))


# ------------------------------------------------------------------------------------------------ the spell on the leaves

## With two signs each has a leaf; a single one has the right leaf and its name the left. One bead says where the line begins, a
## faint trail of dots carries it over the gutter to the second sign, and the red arrow goes on from the last sign's own end.
func show_spell(card: Dictionary, bright: Callable = Caster.school_color) -> void:
	_clock = 0.0
	var a: String = card.get("a", "")
	var b: String = card.get("b", "")
	var one := b == ""
	var words := String(card.get("name", "")).split(" ", false)
	var cut := ceili(words.size() / 2.0)
	_write(_names[0], " ".join(words.slice(0, cut)), 0.094)
	_write(_names[1], " ".join(words.slice(cut)), 0.094)
	_names[0].position.y = 0.05 if one else 0.184
	_names[1].get_parent().remove_child(_names[1])
	(left if one else right).add_child(_names[1])
	_names[1].position = Vector3(-LEAF.x * 0.52, -0.055, 0.009) if one else Vector3(LEAF.x * 0.52, 0.184, 0.009)
	var form: String = card.get("form", "")
	_write(_hold, "hold" if form == "beam" and a != "" else "", 0.085)          # (a Ray is the same flick, held)
	var from := _lay(0, "" if one else a, bright.call(card.get("school_a", "")), "", true)
	var to := _lay(1, a if one else b, bright.call(card.get("school_a" if one else "school_b", "")), form, one)
	_link.visible = not one
	if not one:
		_trail(from, to)


## The sign on one leaf. Returns where its line starts and ends and its box, in the book's own metres (z is the leaf's).
func _lay(i: int, sign: String, school: Color, form: String, first: bool) -> Dictionary:
	var node := _inks[i]
	node.visible = sign != ""
	_long[i] = 0.0
	if sign == "":
		return {}
	var path := GlyphBank.canonical_path(sign)
	var box := Look.bounds(path)
	var unit := maxf(box.size.x, box.size.y)
	var tail: Vector2 = TAIL.get(form, Vector2.ZERO) * unit
	var all := box.expand(path[-1] + tail)
	var k := minf(minf(282.0 / all.size.x, (222.0 if form == "beam" else 246.0) / all.size.y), 236.0 / unit)
	var area := LEAF / UNIT
	var mid := Vector2(area.x * (0.475 if i == 0 else 0.53), area.y * 0.5 + (6.0 if form == "beam" else 30.0))
	var put := PackedVector2Array()
	for p in path:
		put.append(mid + (p - all.get_center()) * k)
	# (brighter than in the big book, with the same dark rim: it is read from across the shoulder)
	var base := Look.pigment(school).lerp(school, 0.7)
	base = base * clampf(0.40 / maxf(Look.luma(base), 0.05), 1.0, 2.2)
	var opts := {"bead": 17.0 if first else 0.0, "seed": i, "pigment": base, "mottle": 0.35}
	if tail != Vector2.ZERO:
		var tip := put[-1] + tail * k
		opts.barbs = Look.barbs(tip, tail, 44.0, put[-1] + tail.normalized() * 15.0)
		opts.barb_w = 7.5
	var line := Look.route(put, 27.0, i)
	node.material_override = Look.world_ink(line, area, school, opts)
	_long[i] = line[-1].z
	var out := func(p: Vector2) -> Vector2: return Vector2(p.x * UNIT - (LEAF.x if i == 0 else 0.0), LEAF.y * 0.5 - p.y * UNIT)
	var frame := Look.bounds(put).grow(15.0)
	return {"start": out.call(put[0]), "end": out.call(put[-1]), "box": Rect2(out.call(Vector2(frame.position.x, frame.end.y)), frame.size * UNIT)}


## Faint dots from where the first sign ends to where the second starts, round the ink and never through it: the pen stays down.
func _trail(from: Dictionary, to: Dictionary) -> void:
	var a: Vector2 = from.end
	var b: Vector2 = to.start
	var box: Rect2 = from.box
	var out := box.end.x + 0.006
	var track := PackedVector2Array()
	if a.x < box.end.x - 0.05:          # (it ends on the far side: over the sign, or under it, and down into the gutter)
		var y := box.end.y - 0.003 if box.end.y - a.y < a.y - box.position.y else box.position.y + 0.003
		var turn := Vector2(out - 0.020, y)
		for i in 21:
			track.append(a.bezier_interpolate(Vector2(a.x + 0.012, y), Vector2(a.x + 0.03, y), turn, i / 20.0))
		for i in range(1, 21):
			track.append(turn.bezier_interpolate(Vector2(out + 0.012, y), Vector2(out + 0.012, lerpf(y, b.y, 0.5)), b - Vector2(0.016, 0), i / 20.0))
	else:
		for i in 41:
			track.append(a.lerp(b - Vector2(0.016, 0), i / 40.0))
	var long := 0.0
	for i in 40:
		long += track[i].distance_to(track[i + 1])
	var spots := []
	var gap := 0.0225
	var ahead := 0.034          # (clear of the ink at both ends)
	var s := 0.0
	for i in 40:
		var d := track[i].distance_to(track[i + 1])
		while s + d >= ahead and ahead < long - 0.030:
			spots.append(track[i].lerp(track[i + 1], (ahead - s) / maxf(d, 1e-5)))
			ahead += gap
		s += d
	if spots.is_empty():
		_link.multimesh = null
		return
	var head: Vector2 = spots[-1]
	var way := (b - head).normalized()
	var dots := spots.size()
	for turn: float in [-0.7, 0.7]:          # (its head: two short bars)
		spots.append(head - way.rotated(turn) * 0.011 + way * 0.004)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	var dot := QuadMesh.new()
	dot.size = Vector2(0.0105, 0.0105)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.60, 0.22, 0.12, 0.66)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dot.material = mat
	mm.mesh = dot
	mm.instance_count = spots.size()
	for i in spots.size():
		var p: Vector2 = spots[i]
		var d := absf(p.x)
		var turned := Basis(Vector3.BACK, PI / 4.0)
		if i >= dots:
			turned = Basis(Vector3.BACK, way.rotated(-0.7 if i == dots else 0.7).angle()) * Basis.from_scale(Vector3(2.5, 0.8, 1.0))
		mm.set_instance_transform(i, Transform3D(turned, Vector3(p.x * cos(FOLD), p.y, maxf(_bow(d), -0.004) + d * sin(FOLD) + 0.0042)))
	_link.multimesh = mm


# ------------------------------------------------------------------------------------------------ ribbons

## The reader's thumb lies at `at` (the book's own metres, x and y): a soft shade under it. Vector2.INF: no thumb.
func thumb(at: Vector2) -> void:
	if _thumb == null:
		var soft := GradientTexture2D.new()
		soft.gradient = Gradient.new()
		soft.gradient.set_color(0, Color(0.16, 0.07, 0.03, 0.62))
		soft.gradient.set_color(1, Color(0.16, 0.07, 0.03, 0.0))
		soft.fill = GradientTexture2D.FILL_RADIAL
		soft.fill_from = Vector2(0.5, 0.5)
		soft.fill_to = Vector2(1.0, 0.5)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = soft
		var quad := QuadMesh.new()
		quad.size = Vector2(0.062, 0.125)
		quad.material = mat
		_thumb = MeshInstance3D.new()
		_thumb.mesh = quad
		_plain(_thumb)
		add_child(_thumb)
	_thumb.visible = at != Vector2.INF
	if _thumb.visible:
		_thumb.position = Vector3(at.x, at.y, 0.0035 + absf(at.x) * sin(FOLD) + 0.003)


func set_ribbons(cards: Array, page: int) -> void:
	for i in 4:
		if i >= _ribbons.size():
			var node := MeshInstance3D.new()
			node.name = "Ribbon%d" % i
			node.mesh = Look.grid(18, 2)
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
		var long := 246.0 if open else 196.0
		var signs := [card.a, card.get("b", "")]
		var mat := Look.silk("silk_world", Vector2(long, 88.0 if open else 78.0), Look.dye(Caster.school_color(card.school_a)) * 1.5, signs, long * (0.57 if open else 0.53), 57.0, i * 1.7)
		mat.set_shader_parameter("unit", UNIT)
		mat.set_shader_parameter("free_at", 30.0)
		mat.set_shader_parameter("droop", 0.10)
		mat.set_shader_parameter("lit", 0.45 if open else 0.0)
		mat.set_shader_parameter("glow", 0.85 if open else 0.62)
		mat.set_shader_parameter("pad", 4.0)
		r.material_override = mat
		r.position = Vector3(-LEAF.x - 0.001, 0.168 - 0.112 * i, 0.004 if open else -0.006)


# ------------------------------------------------------------------------------------------------ moving

func unfold(k: float) -> void:
	left.rotation.y = lerpf(1.5, FOLD, k)
	right.rotation.y = -lerpf(1.5, FOLD, k)
	_link.visible = _link.multimesh != null and k > 0.95 and _inks[0].visible


func turn_page() -> void:
	if not _still:
		_turning = 0.0
		_turn.visible = true


## The light runs along the first sign and goes on along the second.
func tick(dt: float) -> void:
	_clock += dt
	var whole: float = _long[0] + _long[1]
	var at := Look.light_at(_clock) * whole if not _still else -1.0
	for i in 2:
		if _inks[i].visible:
			var head: float = at - (_long[0] if i == 1 else 0.0)
			(_inks[i].material_override as ShaderMaterial).set_shader_parameter("head", head if at >= 0.0 and head < _long[i] * 1.2 else -1.0)
	if _turning >= 0.0:
		_turning += dt
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, smoothstep(0.0, TURN_S, _turning))
		if _turning >= TURN_S:
			_turn.visible = false
			_turning = -1.0
