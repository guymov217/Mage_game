extends "res://scripts/ordan/book/held_volume.gd"
## A SKETCH for Guy (tests/favourites_sketch.gd), not installed in the game: the off-hand book with four ribbons. The same boards,
## spine and turning leaf; the hand carries it under the spine, the two signs fill the leaves, and the ending is a red arrow that
## leaves from the last sign's end. Only the first sign has the red dot: the drawing is one line.
const Look := preload("res://scripts/ordan/wizard_look.gd")
## Which way the pen leaves the last sign, in signs' sizes (y down). The academy's pages (favourites_sketch.gd) use the same.
const TAIL := {"wall": Vector2(0.52, 0), "rune": Vector2(0, 0.52), "raise": Vector2(0, -0.52), "bolt": Vector2(0.4, -0.36), "beam": Vector2(0.4, -0.36)}
const FADED := 0.42
var zoom := 1.35
var arm := {"x": -1.06, "y": 0.1, "tuck": 0.25}     # the raised empty hand's mark (Fighter.control)
var tilt := 0.38
var turn_in := 0.20
var along := 0.05
var lift_m := -0.02
var behind := -0.055                 # (the boards stand in the hand: fingers behind the cover, the thumb over the page)
var unfold := 1.0                    # (0 shut in the hand .. 1 open)
var ribbon_signs := true
var back_m := 0.082                  # (how far behind the pages the fingers lie)
var _ribbons: Array[MultiMeshInstance3D] = []
var _grip := MeshInstance3D.new()
var _shade: MultiMeshInstance3D          # (the thumb's shadow on the page: skin on paper does not read from five metres)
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
	var spine := get_node("Spine") as MultiMeshInstance3D     # (without the red bookmark: it hung where the hand is)
	var cells := []
	_block(cells, 0, 0, -0.041, 0.065, 0.518, 0.067, EDGE)
	for y: float in [-0.23, -0.15, 0.15, 0.23]:
		_block(cells, 0, y, -0.041, 0.07, 0.022, 0.074, GOLD, 0.55)
	_fill(spine, cells)
	_shade = _mesh(self, "ThumbShade")
	_grip.name = "GripHand"
	_grip.top_level = true
	_grip.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_grip)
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
			for h: MeshInstance3D in _wizard.hands.values():
				h.layers = 1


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


func set_recipe(a: PackedVector2Array, b: PackedVector2Array, ink_a: Color, ink_b: Color, form: String, title: String) -> void:
	_ink_time = -TURN_S if _shown else 0.0
	var one := b.is_empty()          # (one sign: the name has the left leaf, the drawing the right one)
	_sheet(_left, -1.0, PackedVector2Array() if one else a, ink_a, "", true)
	_sheet(_right, 1.0, a if one else b, ink_a if one else ink_b, form, one)
	var words := title.split(" ", false)
	var cut := ceili(words.size() / 2.0)
	_write(_headings[0], " ".join(words.slice(0, cut)), 0.094)
	_write(_headings[1], "" if one else " ".join(words.slice(cut)), 0.094)
	_write(_captions[0], " ".join(words.slice(cut)) if one else "", 0.094)
	_headings[0].position.y = 0.05 if one else 0.181
	_captions[0].position.y = -0.055
	_write(_captions[1], "hold" if form == "beam" else "", 0.085)          # (a Ray is the same flick, held)
	_captions[1].position.y = -0.163


## One sign on its leaf; with a form, the red arrow goes on from the sign's own end.
func _sheet(dst: MultiMeshInstance3D, side: float, path: PackedVector2Array, ink: Color, form: String, first: bool) -> void:
	var cells := []
	if not path.is_empty():
		var box := Rect2(path[0], Vector2.ZERO)
		for p in path:
			box = box.expand(p)
		var unit := maxf(box.size.x, box.size.y)
		var mid := box.get_center()
		var tail: Vector2 = TAIL.get(form, Vector2.ZERO) * unit
		var all := box.expand(path[-1] + tail)
		var k := minf(0.318 / all.size.x, (0.236 if form == "beam" else 0.262) / all.size.y)
		k = minf(k, 0.250 / unit)
		var at := Vector2(side * HALF * 0.5, 0.002 if form == "beam" else -0.030)
		var put := func(p: Vector2) -> Vector2: return at + (p - all.get_center()) * k * Vector2(1, -1)
		_sign(cells, path, put.call(mid), unit * k, 0.0060, PEN, 0.24, 0.034)
		_sign(cells, path, put.call(mid), unit * k, 0.0072, ink.darkened(0.22), 0.86, 0.017)
		if first:          # (where the line starts)
			var q: Vector2 = put.call(path[0])
			for turn in 3:
				cells.append([Transform3D(Basis(Vector3.BACK, PI * turn / 6.0) * Basis.from_scale(Vector3(0.036, 0.036, 0.004)), Vector3(q.x, q.y, 0.0095)), RED, 0.95])
		if tail != Vector2.ZERO:
			var from: Vector2 = put.call(path[-1])
			var tip: Vector2 = put.call(path[-1] + tail)
			var way := (tip - from).normalized()
			_stroke(cells, from, tip)
			for s: float in [-0.62, 0.62]:
				_stroke(cells, tip, tip - way.rotated(s) * 0.050)
	_fill(dst, cells)


var form_now := ""


func _stroke(cells: Array, a: Vector2, b: Vector2, pen := 0.017) -> void:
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
	_hold(f.arm[side].fore, frame, hand, left, size)


## A SKETCH of the grip the real build needs: the hand the wizard has is an open one, so here it gives way to one whose palm lies
## under the spine, four fingers behind the cover and the thumb over the page's lower edge. Same skin, same thickness.
func _hold(fore: VoxelPart, frame: Basis, hand: Vector3, left: float, size: float) -> void:
	var s := fore.part_scale
	var was: MeshInstance3D = _wizard.hands["L" if left < 0.0 else "R"]
	was.layers = 0
	var to := frame.inverse()
	var wrist := to * (fore.get_global_transform_interpolated() * (Vector3(0, Tuning.f("wizard.wrist_y_m"), 0) * s) - hand)
	var foot := lift_m
	var page := -behind + 0.008 * size
	var back := -behind - back_m * size
	var mid := Vector3(0.0, foot - 0.036 * s, lerpf(back, page, 0.42))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 4:
		var x := -left * (i - 1.5) * 0.0175 * s
		var knuckle := Vector3(x * 1.15, foot - 0.014 * s, back - 0.010 * s)
		var bend := Vector3(x * 1.5, foot + 0.042 * s, back - 0.013 * s)
		var end := Vector3(x * 1.75, foot + (0.076 + [0.0, 0.010, 0.008, -0.006][i]) * s, back - 0.009 * s)
		Look._capsule(st, wrist + Vector3(x * 0.5, 0, 0), mid + Vector3(x, 0, 0), 0.0145 * s, 0.0155 * s, 10)
		Look._capsule(st, mid + Vector3(x, 0, 0), knuckle, 0.0155 * s, 0.0115 * s, 10)
		Look._capsule(st, knuckle, bend, 0.0098 * s, 0.0085 * s, 10)
		Look._capsule(st, bend, end, 0.0085 * s, 0.0070 * s, 10)
	var ball := Vector3(left * 0.020 * s, foot - 0.030 * s, page + 0.002 * s)
	var joint := Vector3(left * 0.024 * s, foot + 0.006 * s, page + 0.014 * s)
	var nail := Vector3(left * 0.015 * s, foot + 0.066 * s, page + 0.0120 * s)
	Look._capsule(st, wrist, ball, 0.0145 * s, 0.0175 * s, 10)
	Look._capsule(st, mid, ball, 0.0155 * s, 0.0175 * s, 10)
	Look._capsule(st, ball, joint, 0.0175 * s, 0.0130 * s, 10)
	Look._capsule(st, joint, nail, 0.0130 * s, 0.0104 * s, 10)
	var dark := []
	for i in 9:
		var q := (ball.lerp(nail, i / 7.0) - Vector3(left * along, RISE * size + lift_m, 0.0)) / size
		_block(dark, q.x, maxf(q.y, -0.226), 0.0062, 0.036, 0.016, 0.003, PAPER.darkened(0.62), 0.25)
	_fill(_shade, dark)
	_shade.visible = unfold >= 1.0
	st.generate_normals()
	_grip.mesh = st.commit()
	_grip.material_override = was.material_override
	_grip.global_transform = Transform3D(frame, hand)
