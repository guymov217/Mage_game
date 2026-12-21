extends Node3D
## A hinged kingfisher skeleton and a water gate. All solid voxel shapes
## are baked once. The trial clock drives joints, the water and the spores.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const GATE := Vector3(0.94, 0.0, -1.62)
const NIGHT := Color("18162f")
const INDIGO := Color("323156")
const SLATE := Color("49557b")
const COPPER := Color("a45e38")
const GOLD := Color("ffb842")
const WARM := Color("fff5b7")
const GHOST := Color("80ffaa")
const MINT := Color("59ffe4")
const BLUE := Color("267dd5")
const AQUA := Color("32d7ff")
const TURQ := Color("137579")
const LEAF := Color("4adc8c")
const RED := Color("e84b5b")
const PINK := Color("ff83bc")
const MILK := Color("fff0d3")
const BONE := Color("bf9c74")
const INK := Color("311866")
const LILAC := Color("b093ff")

var _points: Array[Vector3]
var _bones := false
var _bird: Node3D
var _head: VoxelShape
var _wings: Array[VoxelShape] = []
var _feathers: Array[VoxelShape] = []
var _chest: VoxelShape
var _gate: VoxelShape
var _wheel: VoxelShape
var _petals: Array[VoxelShape] = []
var _pool: VoxelShape
var _fx := VoxelShape.new()
var _light := OmniLight3D.new()
var _frame := -1


func build(bones: bool, targets: Array[Vector3]) -> void:
	_points = targets
	_bones = bones
	var chassis := []
	if bones:
		_roost(chassis)
		_kingfisher()
	else:
		_sluice(chassis)
		_lotus(chassis)
	_part(chassis)
	add_child(_fx)
	add_child(_light)
	_light.omni_range = 3.54
	pose(0.0, targets[0] if bones else targets[1], -1.0, -1.0)


func _part(cells: Array, at := Vector3.ZERO, parent: Node3D = null) -> VoxelShape:
	var part := VoxelShape.new()
	part.set_cubes(cells)
	part.position = at
	if parent == null:
		add_child(part)
	else:
		parent.add_child(part)
	return part


func _v(out: Array, p: Vector3, size: float, col: Color, power := 0.0) -> void:
	out.append(VoxelShape.cube(p, size, col, power, 0.0 if power >= 0.5 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, size: float, col: Color, power := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / size))
	for i in n + 1:
		_v(out, a.lerp(b, i / float(n)), size, col, power)


func _rim(out: Array, p: Vector3, radius: float, size: float, col: Color, power := 0.0, axis := Y) -> void:
	var count := ceili(radius * TAU / size)
	for i in count:
		_v(out, p + Z.rotated(axis, TAU * i / count) * radius, size, col, power)


func _gem(out: Array, at: Vector3, r: float, col: Color) -> void:
	for i in 4:
		_line(out, at, at + Y.rotated(X, i * PI / 2) * r * (0.65 if i % 2 else 1.0), 0.054, col, 0.92)
	_v(out, at, 0.107, WARM, 1.25)


# Carved feathers in the bronze nest point inwards at the bird.
func _roost(out: Array) -> void:
	var p := _points[0] * Vector3(1,0,1)
	for j in range(-3,4):
		var center := p + X * 0.18 * j + Y * 0.69
		var span := 1.08 - 0.06 * absi(j)
		_line(out, center - Z * span, center + Z * span, 0.193, INDIGO)
	for s: float in [-1,1]:
		var end := p + Z * s * 0.91
		for side: float in [-1,1]:
			var toe := end + X * side * 0.45
			_line(out, toe + Y * 0.14, toe + Y * 0.54, 0.31, NIGHT)
			_v(out, toe + Y * 0.16, 0.33, SLATE)
			_v(out, toe + Y * 0.51, 0.32, COPPER)
			var lip := p + X * side * 0.622
			_line(out, lip + Y * 0.685, lip + Y * 0.685 + Z * s, 0.105, GOLD, 0.35)
			for j in 6:
				var feather := lip + Z * s * (0.12 + j * 0.16) + Y * 0.55
				var tip := feather + Y * (0.20 + 0.06 * j) + Z * s * 0.27
				_line(out, feather, tip, 0.112, TURQ if j % 2 else SLATE)
				_v(out, tip, 0.084, GOLD, 0.37)
		var finial := end + Z * s * 0.24
		_line(out, finial + Y * 0.58, finial + Y * 0.99, 0.173, COPPER)
		_rim(out, finial + Y * 1.10, 0.16, 0.063, GOLD, 0.20, X)
		_v(out, finial + Y * 1.10, 0.096, GHOST, 0.84)


func _kingfisher() -> void:
	_bird = Node3D.new()
	add_child(_bird)
	var torso := []
	var mask := []
	var chest := []
	_line(torso, -X * 0.18 + Y * 0.12, X * 0.57 - Y * 0.13, 0.139, BONE)
	for s: float in [-1,1]:
		for j in 4:
			var root := Vector3(0.14 * j - 0.14, 0.118 - j * 0.041, 0)
			var flank := root + Vector3(0,-0.095,s * (0.287 - j * 0.028))
			_line(torso, root, flank, 0.084, MILK)
			_line(torso, flank, root + Vector3(0.078, -0.32, 0.058 * s), 0.067, BONE, 0.23)
		# Tail, folded feet and the two halves of a bright breast.
		_line(torso, X * 0.45 - Y * 0.06, Vector3(1.04, -0.17, s * 0.24), 0.089, MILK)
		_line(torso, Z * s * 0.15, Vector3(0.21,-0.349,s * 0.194), 0.076, COPPER)
		_line(torso, Vector3(0.21,-0.349,s * 0.194), Vector3(0.016,-0.39,s * 0.194), 0.063, GOLD)
		for j in 4:
			var r := Vector3(-0.236, 0.096 - j * 0.116, 0)
			_line(chest, r, r + Z * s * (0.286 - j * 0.047), 0.135, GOLD if j < 2 else RED, 0.55)
		for j in 3:
			_line(chest, Vector3(0.12,0.08,s * 0.21), Vector3(1.14, -0.16 - 0.076 * j, s * (0.32 - j * 0.09)), 0.123, AQUA if j % 2 else BLUE, 0.58)
		# Eye sockets stand clear of the sloping beak.
		_v(mask, Vector3(-0.07,0.06,s * 0.153), 0.196, MILK)
		_v(mask, Vector3(-0.151,0.084,s * 0.177), 0.141, NIGHT)
		_v(mask, Vector3(-0.216,0.10,s * 0.193), 0.080, GHOST, 1.24)
		_line(mask, Vector3(-0.16,0.17,s * 0.17), Vector3(0.19,0.22,s * 0.19), 0.078, GOLD, 0.48)
		_wing(s)
	_line(mask, -Y * 0.22, Y * 0.09, 0.249, BONE)
	_v(mask, Y * 0.08, 0.32, MILK)
	for j in 5:
		_v(mask, Vector3(-0.172 - j * 0.093, -j * 0.026, 0), 0.16 - j * 0.022, GOLD if j < 4 else NIGHT, 0.28)
		_v(mask, Vector3(0.06 + 0.084 * j, 0.199 + j * 0.044, 0), 0.14 - j * 0.016, AQUA if j % 2 else BLUE, 0.46)
	_part(torso, Vector3.ZERO, _bird)
	_head = _part(mask, Vector3.ZERO, _bird)
	_chest = _part(chest, Vector3.ZERO, _bird)


func _wing(s: float) -> void:
	var spar := []
	var fan := []
	var elbow := Vector3(0.185, 0.26, 0.56 * s)
	var wrist := Vector3(-0.18, 0.354, 1.13 * s)
	var tip := Vector3(0.05, 0.36, 1.62 * s)
	_line(spar, Vector3.ZERO, elbow, 0.118, MILK)
	_line(spar, elbow, wrist, 0.091, MILK)
	_line(spar, elbow - Y * 0.118, wrist, 0.073, BONE)
	_line(spar, wrist, tip, 0.085, MILK)
	for joint: Vector3 in [Vector3.ZERO, elbow, wrist]:
		_v(spar, joint, 0.146, GOLD, 0.42)
	for j in 12:
		var u := j / 11.0
		var root := Vector3(0.0, 0.07 + u * 0.28, s * (0.16 + u * 1.15))
		var end := root + Vector3(0.53, -0.53 + 0.72 * u, s * (0.22 + u * 0.48))
		if j % 3 == 0:
			_line(spar, root, root.lerp(end, 0.66), 0.065, BONE)
		_line(fan, root, end, 0.16, BLUE if j % 2 else TURQ, 0.48)
		_line(fan, root - X * 0.083, root.lerp(end, 0.61) - X * 0.11, 0.11, AQUA if j % 3 else MINT, 0.70)
		_v(fan, end, 0.12, GOLD if j % 3 == 0 else MINT, 0.94)
	var wing := _part(spar, Z * s * 0.186, _bird)
	_wings.append(wing)
	_feathers.append(_part(fan, Vector3.ZERO, wing))


func _sluice(out: Array) -> void:
	var pad := _points[0] + Y * 0.046
	# Brass pressure plate and a double chevron. No World collider on the
	# seal itself, so DuelRaise still probes the actual flagstone here.
	for j in range(-4,5):
		var edge := 0.655 - absi(j) * 0.037
		var mid := pad + X * j * 0.145 - Y * 0.038
		_line(out, mid - Z * edge, mid + Z * edge, 0.145, COPPER if absi(j) == 4 else INDIGO)
	for i in 4:
		var radial := X.rotated(Y, i * PI / 2)
		var edge := pad + radial * 0.604 + Y * 0.068
		var side := radial.cross(Y)
		_line(out, edge - side * 0.53, edge + side * 0.53, 0.085, GOLD, 0.83)
		_v(out, edge + side * 0.60, 0.126, WARM, 0.74)
	for s: float in [-1,1]:
		# Guide rails, stone piers, stepped scallops.
		var foot := GATE + Z * 0.94 * s
		_line(out, foot + Y * 0.19, foot + Y * 2.75, 0.41, SLATE)
		_line(out, foot - X * 0.23 + Y * 0.32, foot - X * 0.23 + Y * 2.9, 0.124, TURQ)
		for j in 7:
			var band := foot + Y * (0.25 + j * 0.402)
			_line(out, band - X * 0.215 - Z * 0.21, band - X * 0.215 + Z * 0.21, 0.078, COPPER)
			_v(out, band - X * 0.32, 0.088, GOLD, 0.61)
		for h: float in [0.26, 2.78]:
			_v(out, foot + Y * h, 0.48, NIGHT)
			_line(out, foot + Y * h - X * 0.26 - Z * 0.21, foot + Y * h - X * 0.26 + Z * 0.21, 0.068, GOLD, 0.46)
		_line(out, foot + Y * 3.04, GATE + Y * 3.57, 0.18, COPPER)
		_line(out, foot + Y * 3.16, GATE + Y * 3.69, 0.102, GOLD, 0.33)
		_line(out, edge_of(pad,s), edge_of(GATE,s), 0.109, COPPER)
	var curtain := []
	for i in range(-4,5):
		var base := Z * i * 0.158
		_line(curtain, base + Y * 0.08, base + Y * 1.75, 0.16, INDIGO if i % 2 else NIGHT)
		_line(curtain, base - X * 0.09 + Y * 0.22, base - X * 0.09 + Y * 1.63, 0.047, COPPER)
	for h: float in [0.17, 1.66]:
		var rim := Y * h - X * 0.12
		_line(curtain, rim - Z * 0.67, rim + Z * 0.67, 0.13, GOLD, 0.31)
	_gate = _part(curtain, GATE)
	var spokes := []
	_rim(spokes, Vector3.ZERO, 0.64, 0.132, COPPER, 0.12, X)
	_rim(spokes, -X * 0.074, 0.569, 0.079, GOLD, 0.58, X)
	for i in 8:
		var direction := Y.rotated(X, i * PI / 4)
		_line(spokes, Vector3.ZERO, direction * 0.75, 0.10, INDIGO)
		_v(spokes, direction * 0.70 - X * 0.09, 0.134, GOLD, 0.41)
	_v(spokes, -X * 0.13, 0.21, AQUA, 0.95)
	_wheel = _part(spokes, GATE + Vector3(-0.39, 2.44, 0))


func edge_of(p: Vector3, s: float) -> Vector3:
	return Vector3(p.x, 0.08, p.z + s * 0.75)


func _lotus(out: Array) -> void:
	var base := _points[1] * Vector3(1,0,1)
	for i in 4:
		_rim(out, base + Y * (0.10 + i * 0.135), 0.62 + 0.068 * i, 0.18, SLATE if i % 2 else NIGHT)
	_rim(out, base + Y * 0.58, 0.863, 0.098, GOLD, 0.4)
	var pool := []
	for i in range(-5,6):
		var center := X * i * 0.134
		var w := sqrt(0.54 - center.length_squared())
		_line(pool, center - Z * w, center + Z * w, 0.142, INK if i % 2 else NIGHT, 0.26)
	_pool = _part(pool, base + Y * 0.585)
	_line(out, base + Y * 0.18, _points[1], 0.164, TURQ)
	for i in 7:
		var r := Z.rotated(Y, TAU * i / 7)
		var root := base + Y * (0.68 + i * 0.06)
		var bend := root + r * 0.34 + Y * 0.21
		_line(out, root, bend, 0.126, TURQ)
		_line(out, bend, root + r * 0.58 + Y * 0.24, 0.102, LEAF, 0.30)
	# Each row of the double blossom is hinged separately. One batch per
	# petal contains both its rim and the changing colours of the blade.
	for i in 12:
		var petal := []
		var inner := i % 2 == 1
		for k in 8:
			var u := k / 7.0
			var p := Vector3(0, u * (0.59 if inner else 0.83), u * (1.0 - u) * 0.52)
			var span := 0.042 + sin(PI * u) * (0.118 if inner else 0.186)
			_line(petal, p - X * span, p + X * span, 0.11, (GOLD if inner else RED) if k < 4 else (WARM if inner else PINK), 0.53)
			_v(petal, p + Z * 0.062, 0.044, WARM, 0.75)
		_petals.append(_part(petal, _points[1] - Y * 0.285))


func pose(clock: float, at: Vector3, opened: float, completed: float) -> void:
	if _bones:
		_bird.position = at
	var frame := floori(clock * 30.0)
	if frame == _frame:
		return
	_frame = frame
	var wake := clock - opened if opened >= 0 else 0.0
	var age := clock - completed if completed >= 0 else 0.0
	var out := []
	_light.light_energy = 1.42 + 0.18 * sin(clock * 4.4)
	if _bones:
		_flight(out, clock, at, wake, age)
	else:
		_bloom(out, clock, at, wake, age)
	_fx.set_cubes(out)


func _flight(out: Array, clock: float, at: Vector3, wake: float, age: float) -> void:
	var assemble := smoothstep(0.0, 0.91, wake)
	var alive := smoothstep(0.0, 0.49, age)
	var fly := smoothstep(0.46, 2.70, age)
	_light.light_color = GHOST.lerp(AQUA, alive)
	_light.position = at - X * 0.74 + Y * 0.40
	_bird.rotation.y = 0.36 + fly * 3.13
	_bird.rotation.z = 0.14 * sin(11.0 * age)
	_head.position = Vector3(-0.335, 0.0, 0.0).lerp(Vector3(-0.255, 0.37, 0.0), assemble)
	_head.rotation.y = 0.52 + 0.53 * sin(clock * 2.66) * assemble
	_head.rotation.z = 1.02 * (1 - assemble) + 0.092 * sin(clock * 7.4)
	_chest.visible = alive > 0.01
	_chest.scale = Vector3.ONE * maxf(alive, 0.03)
	for i in 2:
		var s := 2.0 * i - 1.0
		var fold := smoothstep(0.0, 0.70, wake - i * 0.12)
		var flap := 0.18 + sin(7.8 * clock) * 0.15 if age <= 0 else 0.025 + 0.59 * sin(age * 13)
		_wings[i].rotation = Vector3(-s * flap * fold, s * 1.31 * (1 - fold), 0)
		_wings[i].scale = Vector3.ONE * (0.44 + 0.56 * fold)
		_feathers[i].visible = alive > 0.01
		_feathers[i].scale = Vector3.ONE * maxf(0.02, alive)
	if age <= 0:
		_gem(out, at - X * 0.404 + Y * 0.04, 0.15, GHOST)
		for i in 24:
			var t := fposmod(clock * 0.56 + 0.283 * i, 1.0)
			var p := Z.rotated(Y, i * 2.4 + clock * 2.0) * (0.145 + 0.73 * (1 - t))
			_v(out, at + p + Y * (1.29 * t - 0.24), 0.043, GHOST if i % 2 else WARM, 0.89)
	else:
		for i in 54:
			var t := fposmod(age * 0.97 + i * 0.618, 1.0)
			var spread := Vector3(-1.7 * fly, -0.93, sin(i * 2.4) * (1.65 - t))
			_v(out, at + spread * t, (1 - t) * 0.094 + 0.018, MINT if i % 2 else GOLD, 1.32)


func _bloom(out: Array, clock: float, at: Vector3, wake: float, age: float) -> void:
	var lift := smoothstep(0.0, 0.96, wake)
	var bloom := smoothstep(0.0, 1.33, age)
	var clean := smoothstep(0.14, 1.71, age)
	var pad := _points[0]
	_light.light_color = GOLD.lerp(PINK, lift).lerp(MINT, bloom)
	_light.position = (pad + Y * 0.92).lerp(at - X * 0.53 + Y * 0.38, lift)
	_gate.position = GATE + Y * 1.95 * lift
	_wheel.rotation.x = -lift * 3.9 - wake * 0.69
	_pool.position.y = 0.585 - clean * 0.47
	for i in _petals.size():
		var angle := TAU * i / _petals.size()
		var pitch := 0.16 + 0.081 * sin(clock * 2.4 + angle) + lift * 0.14
		pitch += smoothstep(0.045 * i, 0.62 + 0.045 * i, age) * (0.68 if i % 2 else 1.17)
		_petals[i].basis = Basis(Y, angle) * Basis(X, pitch)
	if wake <= 0:
		for j in 2:
			var apex := pad + Y * (0.21 + j * 0.296 + 0.054 * sin(4.5 * clock))
			for s in [-1,1]:
				_line(out, apex, apex + Vector3(-0.36, -0.062, s * 0.27), 0.069, GOLD, 1.04)
				_line(out, apex + Y * 0.54, apex + Vector3(0,-0.21,s * 0.20) + Y * 0.54, 0.065, WARM, 0.91)
	else:
		_gem(out, at - X * 0.34 + Y * 0.12, 0.21, MINT if bloom > 0.0 else GOLD)
		# The flood pours beneath the gate into a channel leading to the
		# basin. After the lotus opens the ink drains to a clear blue stream.
		for i in 8:
			var start := GATE + Vector3(0.22, 0.09 + 1.47 * lift, -0.60 + i * 0.171)
			var end := GATE + Vector3(-0.31, 0.08, -0.60 + i * 0.171)
			_line(out, start, end, 0.17, INK if i % 2 else LILAC, 0.26)
		for i in 38:
			var t := fposmod(wake * 1.3 + i * 0.621, 1.0)
			var p := (GATE - X * 0.36).lerp(at - Y * 0.97, t)
			p += X * sin(i * 3.7) * 0.21 + Y * (0.07 + 0.25 * sin(t * PI))
			_v(out, p, 0.11 + 0.036 * sin(2.4 * i), LILAC.lerp(AQUA, clean), 0.76)
		if age > 0:
			for j in 6:
				var ray := Z.rotated(Y, j * PI / 3)
				for i in 9:
					var t := fposmod(clock * 1.16 + i * 0.11, 1.0)
					var tip := at + Y * (0.20 + 1.85 * t - 2.97 * t * t) + ray * 0.83 * t
					_v(out, tip, 0.074 * bloom + 0.021, AQUA if i % 3 else MINT, 0.93)
