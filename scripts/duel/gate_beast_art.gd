extends MeshInstance3D
## A watercolour paper box on spring legs and a low, long-eared
## copper hunter. One depth-tested mesh for the folds, portals and wake.
const U := Vector3.UP
const PAPER := Color("f9d18a")
const RUST := Color("bc5525")
const EDGE := Color("6d2820")
const INK := Color("241832")
const GATE := Color("22e2b9")
const GLOW := Color("c5fff1")
const BLUE := Color("284999")
var pen := ImmediateMesh.new()
var root := Vector3.ZERO
var front := Vector3.FORWARD
var side := Vector3.RIGHT
var frame := -1
var state := ""
var alpha := 1.0


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	mesh = pen


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	pen.surface_set_color(Color(tint, tint.a * alpha))
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(c, b, d, tint)


func _at(x: float, y: float, z: float) -> Vector3:
	return root + side * x + U * y + front * z


# A folded strip or a paper hinge, drawn on all sides.
func _beam(a: Vector3, b: Vector3, w: float, tint: Color) -> void:
	var dir := a.direction_to(b)
	var x := dir.cross(U if absf(dir.y) < 0.91 else side).normalized() * w
	var y := dir.cross(x)
	_quad(a - x - y, a + x - y, b - x - y, b + x - y, tint.darkened(0.23))
	_quad(a - x + y, a + x + y, b - x + y, b + x + y, tint)
	_quad(a - x - y, a - x + y, b - x - y, b - x + y, tint)
	_quad(a + x - y, a + x + y, b + x - y, b + x + y, tint.darkened(0.15))


func _box(c: Vector3, half: Vector3, tint: Color) -> void:
	var x := side * half.x
	var y := U * half.y
	var z := front * half.z
	for s: float in [-1.0, 1.0]:
		var p := c + z * s
		_quad(p - x - y, p + x - y, p - x + y, p + x + y, tint)
		p = c + x * s
		_quad(p - z - y, p + z - y, p - z + y, p + z + y, tint.darkened(0.25))
		p = c + y * s
		_quad(p - x - z, p + x - z, p - x + z, p + x + z, tint.lerp(PAPER, 0.35) if s > 0 else tint.darkened(0.38))


func _rift(c: Vector3, r: float, t: float, open: bool) -> void:
	var hub := c - front * (0.19 * r)
	for i in 16:
		var a := t * 1.9 + i * TAU / 16.0
		var b := a + TAU / 16.0
		var x := (side * cos(a) + U * sin(a)) * r
		var y := (side * cos(b) + U * sin(b)) * r
		var width := 0.78 if i % 4 == 0 else 0.89
		var hot := GLOW if i % 4 == 0 else GATE
		_tri(hub, c + x, c + y, Color(INK.lerp(BLUE, 0.34 + 0.24 * sin(t * 6.0 + i * 2.1)), 0.88 if open else 0.51))
		_quad(c + x * width, c + y * width, c + x, c + y, hot)
		_quad(c + x, c + y, c + x - front * 0.11, c + y - front * 0.11, BLUE)
		if i % 4 == 0:
			var peak := c + (x + y) * 0.62
			_tri(c + x, c + y, peak, PAPER)
			var travel := fposmod(t * 1.4 + i * 0.17, 1.0)
			_box(peak + front * (travel * 0.39), Vector3.ONE * 0.038, GLOW)


func _boxling(t: float, run: bool, open: bool) -> void:
	var stride := sin(t * (19.0 if run else 6.5))
	root += U * (0.042 * absf(stride))
	_box(_at(0, 0, -0.40), Vector3(0.51, 0.43, 0.33), RUST)
	# The back displays the envelope fold, seal and exit colour to its owner.
	var seal := _at(0, 0, -0.749)
	for s: float in [-1.0, 1.0]:
		_tri(_at(0.51 * s, 0.43, -0.74), _at(0.51 * s, -0.43, -0.74), seal, EDGE)
		_tri(_at(0.51 * s, 0.43, -0.74), _at(0, 0.43, -0.74), seal, PAPER)
		_box(_at(0.45 * s, 0.02, -0.38), Vector3(0.075, 0.52, 0.38), EDGE)
		_box(_at(0.47 * s, 0.02, -0.38), Vector3(0.072, 0.51, 0.056), PAPER)
		var ear := _at(0.62 * s, 0.74 + stride * s * 0.055, -0.48)
		_tri(_at(0.16 * s, 0.42, -0.69), _at(0.41 * s, 0.41, -0.20), ear, RUST)
		_tri(_at(0.16 * s, 0.42, -0.69), _at(0.50 * s, 0.42, -0.69), ear, PAPER)
		# Two pairs of jointed legs counter-swing as the jaws run.
		for leg: float in [-1.0, 1.0]:
			var z := -0.39 + 0.23 * leg
			var swing := stride * s * leg * (1.0 if run else 0.13)
			var ankle := _at(0.39 * s, -0.93 + maxf(0.0, swing) * 0.21, z + swing * 0.21)
			var knee := _at(0.48 * s, -0.66 + swing * 0.08, z - 0.10)
			_beam(_at(0.38 * s, -0.34, z), knee, 0.074, RUST)
			_beam(knee, ankle, 0.052, PAPER)
			_box(ankle, Vector3(0.105, 0.092, 0.16), EDGE)
		_box(_at(0.28 * s, 0.54, -0.18), Vector3(0.142, 0.121, 0.13), PAPER)
		_box(_at(0.28 * s, 0.54, -0.042), Vector3(0.068, 0.08, 0.018), INK)
		_box(_at(0.27 * s, 0.56, -0.018), Vector3(0.031, 0.044, 0.013), GLOW)
	_box(seal, Vector3(0.135, 0.13, 0.035), INK)
	_box(seal - front * 0.04, Vector3(0.08, 0.077, 0.022), GATE if open else RUST)
	var gape := 0.48 + 0.036 * stride if open else 0.12
	for s: float in [-1.0, 1.0]:
		_box(_at(0, s * gape, 0.04), Vector3(0.56, 0.06, 0.12), PAPER)
		for i in 6:
			var x := -0.45 + 0.18 * i
			_tri(_at(x - 0.075, s * gape, 0.155), _at(x + 0.075, s * gape, 0.155),
				_at(x, s * (gape - 0.147), 0.22), GLOW)
	if open:
		_rift(root + front * 0.045, 0.52, -t, true)


func _fox(t: float, waiting: bool) -> void:
	var gait := sin(t * 24.0)
	var skull := _at(0, 0.065 + 0.025 * gait, -0.08)
	_box(skull, Vector3(0.32, 0.25, 0.22), RUST)
	_box(_at(0, -0.03, 0.22), Vector3(0.19, 0.125, 0.15), PAPER)
	_box(_at(0, 0.05, 0.371), Vector3(0.10, 0.061, 0.052), INK)
	for s: float in [-1.0, 1.0]:
		var ear := _at(s * 0.40, 0.61 + gait * s * 0.06, -0.17)
		_tri(skull + side * s * 0.045, _at(s * 0.31, 0.15, 0.09), ear, PAPER)
		_tri(_at(s * 0.15, 0.24, 0.08), _at(s * 0.31, 0.19, 0.09), ear - U * 0.081, EDGE)
		_box(_at(s * 0.18, 0.14, 0.151), Vector3(0.10, 0.055, 0.017), INK)
		_box(_at(s * 0.16, 0.14, 0.17), Vector3(0.057, 0.034, 0.016), GATE)
		var claw := _at(s * 0.24, -0.26 + gait * s * 0.10, 0.062 if waiting else 0.45)
		_beam(_at(s * 0.17, -0.065, -0.47), claw, 0.074, RUST)
		_box(claw, Vector3(0.088, 0.070, 0.107), PAPER)
	if waiting:
		return
	_box(_at(0, -0.03, -0.53), Vector3(0.24, 0.19, 0.35), EDGE)
	var tip := _at(0.19 * gait, 0.19, -1.35)
	_beam(_at(0, 0.01, -0.70), tip, 0.11, RUST)
	_beam(tip, tip + U * 0.15 - front * 0.23, 0.084, PAPER)


func draw_beast(box: bool, phase: String, t: float, left: float, at: Vector3, dir: Vector3,
		gate: Vector3, open: bool, target: Vector3, cfg: Dictionary) -> void:
	var tick := floori(t * (90.0 if phase == "bite" else 36.0))
	if frame == tick and state == phase:
		return
	frame = tick
	state = phase
	front = dir
	side = dir.cross(U)
	root = at
	alpha = clampf(left / float(cfg.fade_s), 0.0, 1.0) if phase == "flash" else 1.0
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if open:
		_rift(gate, 0.63 + 0.027 * sin(t * 12.0), t, false)
	if phase == "flash":
		for i in 16:
			var ray := side * cos(2.4 * i) + U * sin(2.4 * i)
			var p := root + ray * (0.92 - alpha * 0.76)
			_tri(p, p + front * 0.27, p + ray * 0.12, GATE if i % 2 == 0 else PAPER)
	elif box:
		_boxling(t, t >= float(cfg.wait_s), open)
	else:
		if phase == "warn":
			root += front * 0.21
			var ground := gate.slide(U) + U * 0.06
			for i in 3:
				var point := ground.lerp(target.slide(U) + U * 0.06, 0.21 + i * 0.22)
				var pulse := 0.19 + sin(t * 16.0 - i) * 0.057
				_beam(point + side * pulse, point + front * 0.20, 0.029, GATE)
				_beam(point - side * pulse, point + front * 0.20, 0.029, GLOW)
		_fox(t, phase == "warn")
	pen.surface_end()
