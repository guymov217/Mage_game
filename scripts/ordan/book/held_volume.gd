extends Node3D
## The two boards hinge about local Y. Positive Z is the reading side.
## No weapon, grip joint or ray target. The wrist owns the book's position.
const HALF := 0.395
const RISE := 0.255
const FOLD := 0.105
const TURN_S := 0.38
const LEATHER := Color("542635")
const EDGE := Color("271824")
const GOLD := Color("eeb75a")
const PAPER := Color("ffdfa0")
const PEN := Color("452535")
const RED := Color("b53637")

const FONT := preload("res://art/fonts/AlegreyaSans-Bold.ttf")
const GUIDE := {"bolt":"Flick, let go", "beam":"Flick & hold", "wall":"Sweep across",
	"burst":"Release", "nova":"Circle", "rune":"Flick down", "raise":"Flick up", "imbue":"Hook back"}

var _handles: Array[MultiMeshInstance3D] = []
var _reading := false
var _lift := 0.0
var _ink_time := 0.0
var _routes := [PackedVector2Array(), PackedVector2Array()]
var _nibs: Array[MultiMeshInstance3D] = []
var _headings: Array[Label3D] = []
var _captions: Array[Label3D] = []
var _wizard: Wizard
var _shown := false
var _left: MultiMeshInstance3D
var _right: MultiMeshInstance3D
var _turn: MultiMeshInstance3D
var _time := -1.0
var _box := BoxMesh.new()


func _init() -> void:
	name = "HeldVolume"
	visible = false
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	_box.size = Vector3.ONE
	_left = _board(-1.0)
	_right = _board(1.0)
	for ink in [_left, _right]:
		var leaf := (ink as Node).get_parent() as Node3D
		var cx := (-1.0 if ink == _left else 1.0) * HALF * 0.5
		# The fingers clasp a bound corner tab outside the writing.
		var tab := _mesh(leaf, "LeatherLoop")
		var links := []
		var end := signf(cx)
		for h in [-0.148, -0.218]:
			_block(links, end * 0.422, h, -0.029, 0.109, 0.022, 0.04, LEATHER)
			_block(links, end * 0.394, h, -0.006, 0.023, 0.028, 0.008, GOLD, 0.55)
		_block(links, end * 0.461, -0.183, -0.029, 0.032, 0.094, 0.052, EDGE)
		_block(links, end * 0.461, -0.183, 0.0, 0.035, 0.057, 0.011, LEATHER)
		_fill(tab, links)
		_handles.append(tab)
		_headings.append(_line(leaf, Vector3(cx, 0.155, 0.011)))
		_captions.append(_line(leaf, Vector3(cx, -0.146, 0.011)))
		var nib := _mesh(leaf, "Quill")
		var tip := []
		_block(tip, 0, 0, 0, 0.044, 0.044, 0.005, PEN, 0.2)
		_block(tip, 0, 0, 0.005, 0.031, 0.031, 0.005, Color("fffde4"), 1.7)
		_fill(nib, tip)
		nib.rotation.z = PI * 0.25
		nib.visible = false
		_nibs.append(nib)
	var spine := _mesh(self, "Spine")
	var cells := []
	_block(cells, 0, 0, -0.041, 0.065, 0.518, 0.067, EDGE)
	for y: float in [-0.23, -0.15, 0.15, 0.23]:
		_block(cells, 0, y, -0.041, 0.07, 0.022, 0.074, GOLD, 0.55)
	# A woven bookmark and split tail just below the gutter.
	_block(cells, -0.019, -0.203, 0.012, 0.032, 0.213, 0.006, RED, 0.58)
	for x: float in [-0.030, -0.008]:
		_block(cells, x, -0.316, 0.012, 0.010, 0.017, 0.006, RED, 0.58)
	_block(cells, -0.019, -0.281, 0.017, 0.033, 0.009, 0.005, GOLD, 0.85)
	_fill(spine, cells)
	_turn = _mesh(self, "TurningLeaf")
	cells = []
	_block(cells, 0.18, 0, 0, 0.36, 0.46, 0.004, PAPER, 0.96)
	for i in 9:
		_block(cells, 0.17, 0.156 - 0.038 * i, 0.003, 0.205 + 0.03 * (i % 3), 0.009, 0.004, Color("a9643c"), 0.72)
	_fill(_turn, cells)
	_turn.position.z = 0.028
	_turn.visible = false


func bind(w: Wizard) -> void:
	_wizard = w
	_follow()


func set_open(value: bool) -> void:
	if not _shown and value:
		_lift = 0.0
		_ink_time = 0
	_shown = value
	set_process(value)
	if not value:
		_time = -1.0
		_turn.visible = false
	_follow()


func turn_page() -> void:
	if _shown:
		_time = 0.0
		_turn.rotation.y = -FOLD
		_turn.visible = true


func set_reading(value: bool) -> void:
	_reading = value


func _line(leaf: Node3D, at: Vector3) -> Label3D:
	var label := Label3D.new()
	label.position = at
	label.font = FONT
	label.font_size = 64
	label.outline_size = 0
	label.modulate = Color("301726")
	label.shaded = false
	label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	label.double_sided = false
	leaf.add_child(label)
	return label


func _write(label: Label3D, phrase: String, height: float) -> void:
	var clean := phrase.replace("\n", " ").strip_edges()
	if clean.length() > 17:
		clean = clean.left(16).strip_edges() + "…"
	var span := FONT.get_string_size(clean, HORIZONTAL_ALIGNMENT_LEFT, -1, label.font_size).x
	label.pixel_size = minf(height / label.font_size, 0.305 / maxf(1.0, span))
	label.text = clean


func set_recipe(a: PackedVector2Array, b: PackedVector2Array, ink_a: Color, ink_b: Color, form: String, title: String) -> void:
	_ink_time = -TURN_S if _shown else 0.0
	_routes[0] = _inscribe(_left, -1.0, a, ink_a)
	_routes[1] = _inscribe(_right, 1.0, b, ink_b)
	var finish := "Ray" if form == "beam" else form.capitalize()
	var name_on_left := title.trim_suffix(" " + finish) if finish != "" else title
	_write(_headings[0], "No spells" if a.is_empty() else name_on_left, 0.068)
	_write(_headings[1], finish, 0.076)
	_write(_captions[0], "Pause" if not b.is_empty() else "", 0.059)
	_write(_captions[1], GUIDE.get(form, ""), 0.06)


func _guide(dt: float) -> void:
	_ink_time += dt
	var gap := 1.0 if (_routes[1] as PackedVector2Array).is_empty() else 2.0
	for side in 2:
		var route: PackedVector2Array = _routes[side]
		var progress := (fmod(_ink_time, gap + 0.33) - 0.98 * side) / 0.78
		var nib := _nibs[side]
		nib.visible = route.size() >= 2 and progress >= 0.0 and progress < 1.0
		if nib.visible:
			var k := progress * (route.size() - 1)
			var i := mini(floori(k), route.size() - 2)
			var p := route[i].lerp(route[i+1], k-i)
			nib.position = Vector3(p.x, p.y, 0.023)


func _process(dt: float) -> void:
	_lift = move_toward(_lift, 1.0 if _reading else 0.0, dt * 5.6)
	_follow()
	_guide(dt)
	if _time >= 0.0:
		_time += dt
		var u := smoothstep(0.0, TURN_S, _time)
		_turn.rotation.y = lerpf(-FOLD, -PI + FOLD, u)
		if _time >= TURN_S:
			_turn.visible = false
			_time = -1.0


func _follow() -> void:
	if not _shown or not is_inside_tree() or not is_instance_valid(_wizard) or not is_instance_valid(_wizard.f):
		visible = false
		return
	var f := _wizard.f
	var side := "L" if _wizard.wand_side() == "R" else "R"
	if not f.alive or not f.arm.has(side):
		visible = false
		return
	var fore: VoxelPart = f.arm[side].fore
	if not is_instance_valid(fore) or fore.severed or fore.missing or not fore.is_inside_tree():
		visible = false
		return
	var wrist := f.draw_frame * (fore.get_global_transform_interpolated() * f.hand_point)
	var forward := Vector3(sin(_wizard.face_yaw), 0, cos(_wizard.face_yaw))
	var out := forward.cross(Vector3.UP) * (-1.0 if side == "L" else 1.0)
	# Rest the inner bottom corner on the actual off-hand. The spread
	# leans up to face the reader without a separate screen projection.
	var cam := get_viewport().get_camera_3d()
	var n := (Vector3.UP * 0.32 - forward * 0.95 - out * 0.15).normalized()
	var rise := smoothstep(0.0, 1.0, _lift)
	var zoom := lerpf(1.44, 1.91, rise) * f.draw_grow
	if is_instance_valid(cam):
		n = (cam.global_basis.z + Vector3.UP * lerpf(0.24, 0.10, rise) - out * 0.09).normalized()
	var x := Vector3.UP.cross(n).normalized()
	var frame := Basis(x, n.cross(x), n)
	var edge := -1.0 if side == "L" else 1.0
	_handles[0].visible = side == "R"
	_handles[1].visible = side == "L"
	var middle := wrist + (frame.x * edge * 0.448 + frame.y * 0.202 + n * 0.019) * zoom
	global_transform = Transform3D(frame.scaled(Vector3.ONE * zoom), middle)
	visible = true


func _board(side: float) -> MultiMeshInstance3D:
	var board := _mesh(self, "LeftBoard" if side < 0.0 else "RightBoard")
	board.rotation.y = -side * FOLD
	var cells := []
	var cx := side * HALF * 0.5
	_block(cells, cx, 0, -0.051, HALF, RISE * 2, 0.025, LEATHER)
	_block(cells, cx, 0, -0.066, 0.355, 0.468, 0.008, EDGE)
	_block(cells, cx, 0, -0.072, 0.342, 0.455, 0.006, LEATHER)
	# A brass lozenge on the outside, visible from across the court.
	for i in range(-4, 5):
		_block(cells, cx, i * 0.021, -0.078, (5 - absi(i)) * 0.035, 0.022, 0.008, GOLD, 0.63)
	_block(cells, cx, 0, -0.085, 0.049, 0.049, 0.009, Color("2d9595"), 0.78)
	for j in 4:
		var tone := Color("b4723c") if j % 2 == 0 else Color("e6b568")
		_block(cells, cx, 0, -0.034 + j * 0.009, 0.362, 0.469, 0.009, tone, 0.54)
	_block(cells, cx, 0, -0.001, 0.355, 0.463, 0.009, PAPER, 0.94)
	_block(cells, side * 0.029, 0, 0.004, 0.018, 0.46, 0.004, Color("bd7d43"), 0.70)
	for end: float in [-1.0, 1.0]:
		_block(cells, side * 0.385, end * 0.211, -0.030, 0.024, 0.092, 0.079, GOLD, 0.75)
		_block(cells, side * 0.341, end * 0.246, -0.03, 0.078, 0.022, 0.079, GOLD, 0.75)
		_block(cells, side * 0.366, end * 0.226, 0.009, 0.032, 0.032, 0.012, Color("fff2b0"), 1.15)
		_block(cells, cx, end * 0.205, 0.005, 0.286, 0.005, 0.004, Color("a66442"), 0.59)
		_block(cells, cx, end * 0.205, 0.009, 0.023, 0.023, 0.004, RED, 0.66)
		for dx in [-1.0, 1.0]:
			for j in 3:
				var px: float = cx + dx * (0.146 - j * 0.011)
				_block(cells, px, end * (0.202 - j * 0.008), 0.010, 0.013, 0.010, 0.006, LEATHER, 0.4)
			_block(cells, cx + dx * 0.149, end * 0.183, 0.010, 0.007, 0.041, 0.004, Color("b07539"), 0.53)

	_fill(board, cells)
	return _mesh(board, "Ink")


func _inscribe(dst: MultiMeshInstance3D, side: float, path: PackedVector2Array, ink: Color) -> PackedVector2Array:
	var route := PackedVector2Array()
	var cells := []
	var pixels := {}
	var prev := Vector2.ZERO
	var cx := side * HALF * 0.5
	var bounds := Rect2()
	if not path.is_empty():
		bounds.position = path[0]
	for point in path:
		bounds = bounds.expand(point)
	var scale_by := minf(0.257 / maxf(0.001, bounds.size.x), 0.18 / maxf(0.001, bounds.size.y))
	for i in path.size():
		var p := (path[i] - bounds.get_center()) * scale_by * 100.0
		route.append(Vector2(cx + p.x * 0.01, -p.y * 0.01))
		if i == 0:
			prev = p
		var steps := maxi(1, ceili(prev.distance_to(p) * 2.0))
		for k in steps:
			pixels[Vector2i(prev.lerp(p, (k + 1.0) / steps).round())] = true
		prev = p
	for pixel: Vector2i in pixels:
		var x := cx + pixel.x * 0.01
		var y := -pixel.y * 0.01
		_block(cells, x, y, 0.008, 0.032, 0.032, 0.007, PEN, 0.24)
		_block(cells, x, y, 0.014, 0.018, 0.018, 0.006, ink.darkened(0.20), 0.86)
	_fill(dst, cells)
	return route


func _mesh(parent: Node, label: String) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = label
	node.material_override = VoxelShape.shared_material()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node


func _block(cells: Array, x: float, y: float, z: float, w: float, h: float, depth: float, tint: Color, glow := 0.0) -> void:
	cells.append([Transform3D(Basis.from_scale(Vector3(w, h, depth)), Vector3(x, y, z)), tint, glow])


func _fill(node: MultiMeshInstance3D, cells: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _box
	mm.instance_count = cells.size()
	for i in cells.size():
		mm.set_instance_transform(i, cells[i][0])
		mm.set_instance_color(i, cells[i][1])
		mm.set_instance_custom_data(i, Color(cells[i][2], 1.0, 0.2, 0.0))
	node.multimesh = mm
