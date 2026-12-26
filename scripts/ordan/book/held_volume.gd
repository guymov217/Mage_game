extends Node3D
## The two boards hinge about local Y. Positive Z is the reading side.
## No weapon, grip joint or ray target. The wrist owns the book's position.
const HALF := 0.395
const RISE := 0.255
const FOLD := 0.22
const TURN_S := 0.38
const LEATHER := Color("542635")
const EDGE := Color("271824")
const GOLD := Color("eeb75a")
const PAPER := Color("ffdfa0")
const PEN := Color("452535")
const RED := Color("b53637")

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
	var spine := _mesh(self, "Spine")
	var cells := []
	_block(cells, 0, 0, -0.041, 0.065, 0.518, 0.067, EDGE)
	for y: float in [-0.23, -0.15, 0.15, 0.23]:
		_block(cells, 0, y, -0.041, 0.07, 0.022, 0.074, GOLD, 0.55)
	# A woven bookmark and split tail just below the gutter.
	_block(cells, -0.019, -0.203, 0.012, 0.032, 0.292, 0.006, RED, 0.58)
	for x: float in [-0.030, -0.008]:
		_block(cells, x, -0.356, 0.012, 0.010, 0.017, 0.006, RED, 0.58)
	_block(cells, -0.019, -0.32, 0.017, 0.033, 0.009, 0.005, GOLD, 0.85)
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


func set_recipe(a: PackedVector2Array, b: PackedVector2Array, ink_a: Color, ink_b: Color) -> void:
	_inscribe(_left, -1.0, a, ink_a)
	_inscribe(_right, 1.0, b, ink_b)


func _process(dt: float) -> void:
	_follow()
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
	var wrist := fore.get_global_transform_interpolated() * f.hand_point
	var forward := Vector3(sin(_wizard.face_yaw), 0, cos(_wizard.face_yaw))
	var out := forward.cross(Vector3.UP) * (-1.0 if side == "L" else 1.0)
	var n := (Vector3.UP * 0.62 - forward * 0.79 - out * 0.23).normalized()
	var x := Vector3.UP.cross(n).normalized()
	var frame := Basis(x, n.cross(x), n)
	var middle := wrist + out * 0.347 + frame.y * 0.244 + n * 0.066
	global_transform = Transform3D(frame, middle)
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
		for i in 3:
			var w := 0.051 + 0.009 * (i % 2)
			_block(cells, cx + (i - 1) * 0.078, end * 0.174, 0.005, w, 0.007, 0.004, PEN, 0.62)
	_fill(board, cells)
	return _mesh(board, "Ink")


func _inscribe(dst: MultiMeshInstance3D, side: float, path: PackedVector2Array, ink: Color) -> void:
	var cells := []
	var pixels := {}
	var prev := Vector2.ZERO
	for i in path.size():
		var p := path[i].clamp(Vector2.ZERO, Vector2.ONE) * 24.0
		if i == 0:
			prev = p
		var steps := maxi(1, ceili(prev.distance_to(p) * 2.0))
		for k in steps:
			pixels[Vector2i(prev.lerp(p, (k + 1.0) / steps).round())] = true
		prev = p
	var cx := side * HALF * 0.5
	for pixel: Vector2i in pixels:
		var x := cx + (pixel.x - 12) * 0.0104
		var y := (12 - pixel.y) * 0.0104
		_block(cells, x, y, 0.008, 0.039, 0.039, 0.007, PEN, 0.48)
		_block(cells, x, y, 0.014, 0.022, 0.022, 0.006, ink, 1.18)
	_fill(dst, cells)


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
