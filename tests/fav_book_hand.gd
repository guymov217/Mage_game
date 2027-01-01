extends "res://scripts/ordan/book/held_volume.gd"
## A SKETCH for Guy (tests/favourites_sketch.gd), not installed in the game: the off-hand book with four ribbons. The same boards,
## spine and turning leaf; the hand carries it under the spine, the two signs fill the leaves, the ending is one red stroke.
const FADED := 0.42
var zoom := 1.35
var arm := {"x": -1.06, "y": 0.1, "tuck": 0.25}     # the raised empty hand's mark (Fighter.control)
var tilt := 0.26
var turn_in := 0.20
var along := 0.095
var lift_m := -0.025
var behind := 0.075                  # (the boards stand just beyond the fingers: the thumb lies over the lower edge)
var unfold := 1.0                    # (0 shut in the hand .. 1 open)
var ribbon_signs := true
var _ribbons: Array[MultiMeshInstance3D] = []
var _rows := []


func _init() -> void:
	super()
	name = "FavouritesBook"
	for h in _handles:
		h.visible = false
		h.transparency = 1.0
	for l: Label3D in _headings + _captions:
		l.font_size = 128
		l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		l.position.z = 0.014
	for i in 2:
		_headings[i].position.y = 0.181
	for i in 4:
		_ribbons.append(_mesh(_left.get_parent(), "Ribbon%d" % i))


## The empty hand's mark while the book is open (Wizard.drive_input reads it the way it reads the hat's gesture).
func mark() -> Dictionary:
	return arm


func set_open(value: bool) -> void:
	if value and not _shown:
		unfold = 0.0
	super(value)
	if is_instance_valid(_wizard) and is_instance_valid(_wizard.f):
		if value:
			_wizard.f.set_meta(&"ord_hat_hand", self)
		else:
			_wizard.f.remove_meta(&"ord_hat_hand")


func _process(dt: float) -> void:
	unfold = move_toward(unfold, 1.0, dt / 0.34)
	super(dt)
	for nib in _nibs:          # (a red dot marks where the line starts, as in the big book; nothing runs over the page)
		nib.visible = false


## The same boards with clean leaves: no rules, corner marks or seals where the spell stands, and paper down to the gutter.
func _board(side: float) -> MultiMeshInstance3D:
	var board := _mesh(self, "LeftBoard" if side < 0.0 else "RightBoard")
	board.rotation.y = -side * FOLD
	var cells := []
	var cx := side * HALF * 0.5
	_block(cells, cx, 0, -0.051, HALF, RISE * 2, 0.025, LEATHER)
	_block(cells, cx, 0, -0.066, 0.355, 0.468, 0.008, EDGE)
	_block(cells, cx, 0, -0.072, 0.342, 0.455, 0.006, LEATHER)
	for i in range(-4, 5):
		_block(cells, cx, i * 0.021, -0.078, (5 - absi(i)) * 0.035, 0.022, 0.008, GOLD, 0.63)
	_block(cells, cx, 0, -0.085, 0.049, 0.049, 0.009, Color("2d9595"), 0.78)
	for j in 4:
		_block(cells, cx, 0, -0.034 + j * 0.009, 0.362, 0.469, 0.009, Color("b4723c") if j % 2 == 0 else Color("e6b568"), 0.54)
	_block(cells, cx, 0, -0.001, 0.355, 0.463, 0.009, PAPER, 0.94)
	for j in 4:
		_block(cells, side * (0.029 - j * 0.009), 0, 0.0035 - j * 0.0035, 0.0092, 0.463, 0.004, PAPER.darkened(0.10 + j * 0.13), 0.88 - j * 0.14)
	for end: float in [-1.0, 1.0]:
		_block(cells, side * 0.385, end * 0.211, -0.030, 0.024, 0.092, 0.079, GOLD, 0.75)
		_block(cells, side * 0.341, end * 0.246, -0.03, 0.078, 0.022, 0.079, GOLD, 0.75)
	_fill(board, cells)
	return _mesh(board, "Ink")


func set_cards(rows: Array, page: int) -> void:
	_rows = rows
	for i in 4:
		_ribbons[i].visible = i < rows.size()
		if i < rows.size():
			_ribbon(i, rows[i], i == page)


func _ribbon(i: int, row: Dictionary, open: bool) -> void:
	var cells := []
	var dye: Color = row.dye
	var tint := dye if open else dye.darkened(0.10)
	var glow := 0.85 if open else FADED
	var long := 0.285 if open else 0.205
	var y := 0.168 - 0.112 * i
	var h := 0.098 if open else 0.086
	var z := 0.006 if open else -0.03
	var from := -HALF + (0.03 if open else 0.0)
	_block(cells, from - long * 0.5, y, z, long, h, 0.006, tint, glow)
	for s in [-1.0, 1.0]:          # the swallow tail, and the darker selvedge
		for k in 3:
			_block(cells, from - long - 0.006 - k * 0.011, y + s * h * (0.27 + 0.07 * k), z, 0.011, h * (0.46 - 0.14 * k), 0.006, tint, glow)
		_block(cells, from - long * 0.5, y + s * h * 0.46, z + 0.004, long, 0.006, 0.003, dye.darkened(0.5), glow * 0.7)
	if ribbon_signs:
		var signs: Array = [row.a] if row.b == "" else [row.a, row.b]
		for k in signs.size():
			var c := Vector2(from - long + 0.052 + 0.082 * (k if signs.size() > 1 else 0.5), y)
			_sign(cells, GlyphBank.canonical_path(signs[k]), c, 0.066, z + 0.006, Color("fff3d2"), 1.3 if open else 0.85)
	_fill(_ribbons[i], cells)


func _sign(cells: Array, path: PackedVector2Array, at: Vector2, size: float, z: float, tint: Color, glow: float, pen := 0.0105) -> void:
	var box := Rect2(path[0], Vector2.ZERO)
	for p in path:
		box = box.expand(p)
	var k := size / maxf(0.001, maxf(box.size.x, box.size.y))
	var done := {}
	var step := minf(pen * 0.5, 0.0085)
	for i in range(1, path.size()):
		var a := (path[i - 1] - box.get_center()) * k
		var b := (path[i] - box.get_center()) * k
		var n := maxi(1, ceili(a.distance_to(b) / step * 1.5))
		for j in n + 1:
			var q := Vector2i((a.lerp(b, float(j) / n) / step).round())
			if not done.has(q):
				done[q] = true
				_block(cells, at.x + q.x * step, at.y - q.y * step, z, pen, pen, 0.004, tint, glow)


## The ending as one red stroke with its arrow head, in a unit box (y down).
static func ending_path(form: String) -> Array:
	var out := []
	var tip := Vector2.ZERO
	var way := Vector2.RIGHT
	match form:
		"wall": out = [Vector2(0, 0.5), Vector2(1, 0.5)]
		"rune": out = [Vector2(0.5, 0), Vector2(0.5, 1)]
		"raise": out = [Vector2(0.5, 1), Vector2(0.5, 0)]
		"bolt", "beam": out = [Vector2(0.9, 0.95), Vector2(0.1, 0.1)]
		"imbue": out = [Vector2(0.1, 0.9), Vector2(0.45, 0.1), Vector2(0.7, 0.1), Vector2(0.9, 0.9)]
	if out.is_empty():
		for i in 25:
			out.append(Vector2(0.5, 0.5) + Vector2.from_angle(TAU * i / 24.0 - 1.2) * (0.5 if form == "nova" else 0.22))
		return [PackedVector2Array(out)]
	tip = out[-1]
	way = (tip - (out[-2] as Vector2)).normalized()
	var head := PackedVector2Array([tip - way.rotated(0.62) * 0.36, tip, tip - way.rotated(-0.62) * 0.36])
	return [PackedVector2Array(out), head]


func set_recipe(a: PackedVector2Array, b: PackedVector2Array, ink_a: Color, ink_b: Color, form: String, title: String) -> void:
	_ink_time = -TURN_S if _shown else 0.0
	_routes[0] = _inscribe(_left, -1.0, a, ink_a)
	_routes[1] = _inscribe(_right, 1.0, b, ink_b)
	var words := title.split(" ", false)
	var cut := ceili(words.size() / 2.0)
	_write(_headings[0], "No spells" if a.is_empty() else " ".join(words.slice(0, cut)), 0.094)
	_write(_headings[1], " ".join(words.slice(cut)), 0.094)
	_captions[0].text = ""
	_captions[1].text = ""
	if form == "beam":          # (a Ray is the same flick, held)
		_write(_captions[1], "hold", 0.085)
		_captions[1].position = Vector3(HALF * 0.5 + 0.064, -0.168, 0.014)


func _inscribe(dst: MultiMeshInstance3D, side: float, path: PackedVector2Array, ink: Color) -> PackedVector2Array:
	var route := PackedVector2Array()
	var cells := []
	var cx := side * HALF * 0.5
	if not path.is_empty():
		var box := Rect2(path[0], Vector2.ZERO)
		for p in path:
			box = box.expand(p)
		var k := minf(0.292 / maxf(0.001, box.size.x), 0.226 / maxf(0.001, box.size.y))
		var at := Vector2(cx, -0.022 if side < 0.0 else -0.002)
		for p in path:
			var q := (p - box.get_center()) * k
			route.append(at + Vector2(q.x, -q.y))
		var size := k * maxf(box.size.x, box.size.y)
		_sign(cells, path, at, size, 0.0060, PEN, 0.24, 0.034)
		_sign(cells, path, at, size, 0.0072, ink.darkened(0.22), 0.86, 0.017)
		for turn in 3:          # (where the line starts)
			_block(cells, route[0].x, route[0].y, 0.0095, 0.030, 0.030, 0.004, RED, 0.95)
			cells[-1][0] = Transform3D(Basis(Vector3.BACK, PI * turn / 6.0) * Basis.from_scale(Vector3(0.036, 0.036, 0.004)), cells[-1][0].origin)
	if side > 0.0 and form_now != "":
		var wide := form_now == "wall"
		var at := Vector2(cx - (0.06 if form_now == "beam" else 0.0), -0.172)
		var box := Vector2(0.20 if wide else 0.085, 0.075)
		if path.is_empty():          # (one sign only: the ending has the whole leaf)
			at = Vector2(cx, -0.01)
			box = Vector2(0.24 if wide else 0.17, 0.17)
		for p: PackedVector2Array in ending_path(form_now):
			_stroke(cells, p, at, box, 0.03 if path.is_empty() else 0.016)
	_fill(dst, cells)
	return route


var form_now := ""


func _stroke(cells: Array, line: PackedVector2Array, at: Vector2, size: Vector2, pen := 0.016) -> void:
	for i in range(1, line.size()):
		var a := at + Vector2(line[i - 1].x - 0.5, 0.5 - line[i - 1].y) * size
		var b := at + Vector2(line[i].x - 0.5, 0.5 - line[i].y) * size
		var n := maxi(1, ceili(a.distance_to(b) / 0.005))
		for j in n + 1:
			var p := a.lerp(b, float(j) / n).snapped(Vector2.ONE * 0.005)
			_block(cells, p.x, p.y, 0.012, pen, pen, 0.006, RED, 0.95)


## Held from below: the palm under the spine, the leaves turned to the eye over his shoulder. Worked from his own facing, so that
## every screen sees the same book.
func _follow() -> void:
	super()
	if not visible:
		return
	var f := _wizard.f
	var side := "L" if _wizard.wand_side() == "R" else "R"
	var hand := (f.arm[side].fore as VoxelPart).get_global_transform_interpolated() * f.hand_point
	var fwd := Vector3(sin(_wizard.face_yaw), 0, cos(_wizard.face_yaw))
	var out := fwd.cross(Vector3.UP) * (-1.0 if side == "L" else 1.0)
	var n := (-fwd + Vector3.UP * tilt - out * turn_in).normalized()
	var x := Vector3.UP.cross(n).normalized()
	var frame := Basis(x, n.cross(x), n)
	for h in _handles:
		h.visible = false
	var left := -1.0 if side == "L" else 1.0
	var k := smoothstep(0.0, 1.0, unfold)
	var size := zoom * lerpf(0.5, 1.0, k)
	(_left.get_parent() as Node3D).rotation.y = lerpf(1.5, FOLD, k)
	(_right.get_parent() as Node3D).rotation.y = -lerpf(1.5, FOLD, k)
	var at := hand + frame.y * (RISE * size + lift_m) + frame.x * left * along * k - n * behind
	global_transform = Transform3D(frame.scaled(Vector3.ONE * size), at)
