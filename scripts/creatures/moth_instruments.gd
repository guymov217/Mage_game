extends Node3D
## A sleeping brass eye and a Jacquard loom. The moth is made of three
## articulated voxel batches, with the gilt eyespots and trailing tails of
## the reading-hall moths. All moving parts use the encounter clock.
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK
const LOOM := Vector3(0.78, 1.94, 0)
const NIGHT := Color("19172f")
const PLUM := Color("49325e")
const VIOLET := Color("7354a7")
const BRASS := Color("985130")
const GOLD := Color("e6a951")
const HONEY := Color("ffcf72")
const IVORY := Color("fff2c9")
const SILK := Color("d6b7ac")
const PINK := Color("ff78bb")
const ROSE := Color("ce477a")
const LIME := Color("d6f779")
const PALE := Color("f0ffd9")
const AQUA := Color("51ead4")
const BLUE := Color("2f818a")
const EMBER := Color("ff6923")

var _eyes := false
var _points: Array[Vector3]
var _frame := -1
var _light := OmniLight3D.new()
var _fx := VoxelShape.new()
var _sclera: VoxelShape
var _iris: VoxelShape
var _halos: Array[VoxelShape] = []
var _core: Array[VoxelShape] = []
var _guide := Node3D.new()
var _wings: Array[VoxelShape] = []
var _shuttle: VoxelShape
var _cloth: VoxelShape


func build(eyes: bool, targets: Array[Vector3]) -> void:
	_eyes = eyes
	_points = targets
	var stone := []
	if eyes:
		_dial(stone)
		for i in range(1, 4):
			_lamp(stone, targets[i], i)
	else:
		_weaver(stone)
		for i in 2:
			_brazier(stone, targets[i], i * 2 - 1)
	_part(stone)
	add_child(_guide)
	_moth()
	add_child(_fx)
	add_child(_light)
	_light.omni_range = 3.65
	_light.light_color = PINK if eyes else HONEY
	_light.position = targets[0] - X * 0.76


func _part(cells: Array, at := Vector3.ZERO, holder: Node3D = null) -> VoxelShape:
	var part := VoxelShape.new()
	part.set_cubes(cells)
	part.position = at
	if holder != null:
		holder.add_child(part)
	else:
		add_child(part)
	return part


func _v(out: Array, at: Vector3, size: float, ink: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(at, size, ink, glow, 0.0 if glow >= 0.5 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, size: float, ink: Color, glow := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / size))
	for i in n + 1:
		_v(out, a.lerp(b,i / float(n)), size, ink, glow)


func _arc(out: Array, c: Vector3, r: float, size: float, ink: Color, glow := 0.0, axis := Y) -> void:
	var n := ceili(TAU * r / size)
	for i in n:
		_v(out, c + Z.rotated(axis, TAU * i / n) * r, size, ink, glow)


func _star(out: Array, at: Vector3, radius: float, ink: Color) -> void:
	for i in 4:
		var end := at + Y.rotated(X, PI * i / 2) * radius * (0.65 if i % 2 else 1.0)
		_line(out, at, end, 0.046, ink, 0.84)
	_v(out, at, 0.094, IVORY, 1.31)


func _stand(out: Array, p: Vector3, height: float) -> void:
	var toe := Vector3(p.x,0,p.z)
	for j in 3:
		_arc(out, toe + Y * (0.084 + j * 0.082), 0.414 - j * 0.045, 0.138, BRASS if j == 1 else NIGHT)
	for j in 8:
		var base := toe + Z.rotated(Y, j * PI / 4) * 0.249
		_line(out, base + Y * 0.26, base + Y * (height - 0.09), 0.171, PLUM if j % 2 else NIGHT)
	_arc(out, toe + Y * (height - 0.14), 0.36, 0.084, GOLD, 0.27)
	for j in range(-2,3):
		var band := toe + Y * (height - 0.044) + X * j * 0.155
		var w := 0.38 - absi(j) * 0.062
		_line(out, band - Z * w, band + Z * w, 0.16, NIGHT)
	_arc(out, toe + Y * height, 0.41, 0.072, GOLD, 0.38)


func _dial(out: Array) -> void:
	var eye := _points[0]
	# Slender gilded ribs sweep up over a dial suspended in silk.
	for s: float in [-1.0,1.0]:
		var start := eye + Vector3(0.24, -2.60, s * 2.88)
		var last := start
		for j in range(1,21):
			var a := PI * 0.5 * j / 20
			var next := Vector3(start.x, start.y + sin(a) * 4.16, s * 2.88 * cos(a))
			_line(out, last, next, 0.133, PLUM)
			_line(out, last - X * 0.076, next - X * 0.076, 0.066, GOLD, 0.27)
			if j % 4 == 0:
				_v(out, next, 0.197, BRASS)
				_v(out, next - X * 0.115, 0.089, PINK, 0.52)
			last = next
		_arc(out, start + Y * 0.062, 0.22, 0.115, BRASS)
		for j in 4:
			var tether := eye + Vector3(0.16, 1.35 - j * 0.074, s * (0.9 + j * 0.293))
			var end := tether - Y * (0.62 + j * 0.291)
			_line(out, tether, end, 0.038, GOLD, 0.23)
			_v(out, end, 0.104, IVORY, 0.53)
	for j in 2:
		var wheel := []
		var r := 1.15 + 0.177 * j
		_arc(wheel, Vector3.ZERO, r, 0.093, BRASS if j else PLUM, 0.16, X)
		for i in 24:
			var ray := Z.rotated(X, TAU * i / 24)
			var tick := ray * r
			_line(wheel, tick, tick - ray * (0.15 if i % 3 == 0 else 0.09), 0.065, GOLD, 0.42)
			if i % 3 == 0:
				_v(wheel, tick - X * 0.05, 0.094, PINK if j else HONEY, 0.81)
		_halos.append(_part(wheel, eye + X * (0.203 + 0.084 * j)))
	var white := []
	var pupil := []
	for k in range(-10,11):
		var t := k * 0.10
		var span := 1.0 - t * t
		var col := Z * t - X * (0.044 * span)
		_line(white, col - Y * 0.53 * span, col + Y * 0.53 * span, 0.109, SILK, 0.56)
		var back := eye + X * 0.125 + Z * t
		_line(out, back - Y * (0.69 * span + 0.045), back + Y * (0.69 * span + 0.045), 0.13, NIGHT)
		for s: float in [-1.0, 1.0]:
			var edge := eye + Z * t + Y * s * (0.661 * span + 0.073)
			_v(out, edge, 0.123, GOLD, 0.46)
			if k % 2 == 0:
				_line(out, edge, edge + Vector3(0, s * 0.185, t * 0.146), 0.068, BRASS)
	for j in 4:
		_arc(pupil, X * 0.015 * j, 0.073 + j * 0.092, 0.097, NIGHT if j <= 1 else (PINK if j == 2 else VIOLET), 0.95 if j == 2 else 0.12, X)
	_v(pupil, Vector3.ZERO, 0.189, NIGHT)
	_v(pupil, Vector3(-0.109, 0.134, -0.103), 0.119, IVORY, 1.12)
	_v(pupil, Vector3(-0.095,-0.111,0.117), 0.078, PALE, 0.86)
	_sclera = _part(white, eye - X * 0.065)
	_iris = _part(pupil, eye - X * 0.26)


func _lamp(out: Array, p: Vector3, idx: int) -> void:
	_stand(out, p, p.y - 0.43)
	for h: float in [-0.39,0.39]:
		_arc(out, p + Y * h, 0.374, 0.134, PLUM)
		_arc(out, p + Y * (h + 0.054), 0.402, 0.073, GOLD, 0.42)
	for j in 6:
		var foot := p + Z.rotated(Y, TAU * j / 6) * 0.354
		_line(out, foot - Y * 0.36, foot + Y * 0.33, 0.074, BRASS)
		_line(out, foot + Y * 0.405, p + Y * 0.679, 0.098, GOLD, 0.21)
	_v(out, p + Y * 0.684, 0.151, PLUM)
	var core := []
	for j in range(-2,3):
		var r := 0.20 - 0.027 * absi(j)
		_arc(core, Y * j * 0.133, r, 0.144, HONEY if absi(j) == 2 else IVORY, 0.98)
	# One, two and three suspended beads distinguish the lamps even
	# in stills, without relying on hue.
	for j in idx:
		_v(out, p + Vector3(-0.441,-0.418,(j - (idx-1) * 0.5) * 0.124), 0.069, IVORY, 0.72)
	_core.append(_part(core, p))


func _brazier(out: Array, p: Vector3, s: int) -> void:
	_stand(out,p,0.80)
	for j in 4:
		_arc(out, p - Y * (0.31 - j * 0.077), 0.30 + j * 0.071, 0.113, PLUM if j % 2 == 0 else BRASS)
	_arc(out, p, 0.54, 0.077, HONEY, 0.48)
	for j in 6:
		var ray := Z.rotated(Y, TAU * j / 6)
		_v(out, p + ray * 0.54, 0.111, GOLD)
		_line(out, p + ray * 0.37 - Y * 0.262, p + ray * 0.584 + Y * 0.167, 0.079, GOLD, 0.33)
	for j in 5:
		_arc(out, p - Y * 0.081, j * 0.076 + 0.023, 0.085, NIGHT)
	# A copper track carries the flame from basket to pulley.
	var foot := p * Vector3(1,0,1) + Y * 0.041
	var pin := LOOM * Vector3(1,0,1) + Z * s * 1.84 + Y * 0.041
	_line(out, foot, pin, 0.077, BRASS)
	for j in 8:
		var radial := X.rotated(Y, TAU * j / 8)
		_line(out, foot + radial * 0.715, foot + radial * 1.146, 0.061, GOLD, 0.42)


func _weaver(out: Array) -> void:
	for s: float in [-1.0,1.0]:
		var column := LOOM + Z * s * 1.84
		_line(out, column - Y * 1.82, column + Y * 1.61, 0.31, PLUM)
		_line(out, column - X * 0.18 - Y * 1.59, column - X * 0.18 + Y * 1.29, 0.083, BLUE, 0.25)
		for dy: float in [-1.65, -1.29, 1.22, 1.58]:
			var collar := column + Y * dy
			_v(out, collar, 0.42, NIGHT)
			_arc(out, collar + Y * 0.13, 0.234, 0.078, GOLD, 0.37)
		for j in 4:
			var start := column + Y * (1.66 + j * 0.09) - Z * s * 0.252 * j
			_line(out, start - Z * s * 0.31, start + Z * s * 0.09, 0.116, BRASS)
			_v(out, start - X * 0.081, 0.069, GOLD, 0.61)
		var crank := []
		_arc(crank, Vector3.ZERO, 0.37, 0.11, BRASS, 0.18, X)
		for i in 6:
			var tip := Y.rotated(X, TAU * i / 6) * 0.356
			_line(crank, Vector3.ZERO, tip, 0.082, GOLD, 0.36)
			_v(crank, tip - X * 0.08, 0.066, HONEY, 0.62)
		_v(crank, -X * 0.08, 0.17, BLUE)
		_halos.append(_part(crank, column - X * 0.31))
	for k: float in [-1.0,1.0]:
		var bar := LOOM + Y * k * 1.31
		_line(out, bar - Z * 1.79, bar + Z * 1.79, 0.194, NIGHT)
		_line(out, bar - Z * 1.72 - X * 0.13, bar + Z * 1.72 - X * 0.13, 0.076, GOLD, 0.38)
	# Real warp filaments behind the emerging embroidered panel.
	for j in range(-7,8):
		var end := LOOM + Z * 0.201 * j + X * 0.143
		_line(out, end - Y * 1.24, end + Y * 1.24, 0.038, GOLD if j % 3 else SILK, 0.27)
	var cloth := []
	for j in range(-9,10):
		for k in range(16):
			var p := Vector3(0, -k * 0.142, j * 0.142)
			var q := absi(j)
			var row := absi(k - 7)
			var border := q == 9 or k in [0,15]
			var jewel := q + row in [4, 7] or (q == 0 and row < 4)
			var color := GOLD if border else (AQUA if jewel else (PLUM if (j+k) % 2 else NIGHT))
			_v(cloth, p, 0.145, color, 0.53 if jewel else 0.20)
		var tassel := Vector3(0,-2.242,j * 0.142)
		_line(cloth, tassel, tassel - Y * (0.26 - 0.018 * absi(j)), 0.06, GOLD, 0.27)
	_cloth = _part(cloth, LOOM + Y * 1.12)
	var shuttle := []
	_line(shuttle, -Z * 0.28, Z * 0.28, 0.132, BRASS)
	for j in range(-2,3):
		_v(shuttle, Z * 0.083 * j - X * 0.030, 0.109, AQUA, 0.59)
	_shuttle = _part(shuttle,LOOM - X * 0.17)


func _moth() -> void:
	var body := []
	for j in range(-4,4):
		_v(body, Y * j * 0.082, 0.102 if j < 0 else 0.129, LIME if j % 2 else GOLD, 0.74)
	_v(body, Y * 0.173 - X * 0.032, 0.22, IVORY, 0.75)
	for s: float in [-1.0,1.0]:
		_v(body, Vector3(-0.128,0.23,s * 0.062), 0.084, NIGHT)
		_line(body, Y * 0.25, Vector3(-0.05,0.51,s * 0.224), 0.042, GOLD, 0.68)
		_v(body, Vector3(-0.05,0.51,s * 0.224), 0.062, LIME, 0.94)
		var wing := []
		for i in 10:
			var across := i / 9.0
			var z := s * (0.029 + i * 0.088)
			var bottom := -0.20 - 0.184 * sin(across * PI * 1.8) + across * across * 0.375
			var top := 0.16 + sin(across * PI * 0.61) * 0.44
			for k in 8:
				var h := lerpf(bottom, top, k / 7.0)
				var ink := VIOLET if (i+k) % 2 else PLUM
				if k in [0,7] or i == 9:
					ink = GOLD
				elif k in [3,6] or i == 2:
					ink = SILK
				_v(wing, Vector3(0.01 * k, h, z), 0.101, ink, 0.53)
		for j in 6:
			var p := Vector3(0.016 * j,-0.27 - 0.081 * j,(0.245 + 0.066 * j) * s)
			_v(wing, p, 0.113 - j * 0.009, PINK if j % 2 else SILK, 0.71)
		var spot := Vector3(-0.052,0.253,s * 0.578)
		_arc(wing, spot, 0.156, 0.066, LIME, 1.33, X)
		_v(wing, spot, 0.20, NIGHT)
		_v(wing, spot - X * 0.129, 0.074, PALE, 1.51)
		_wings.append(_part(wing, Z * s * 0.078, _guide))
	_part(body, Vector3.ZERO, _guide)


func pose(clock: float, selected: int, departed: int, stamps: Array[float], charge: Array[float], mantle: Vector3, changed: float, completed: float) -> void:
	var frame := floori(clock * 30.0)
	if frame == _frame:
		return
	_frame = frame
	var out := []
	var age := clock - completed if completed >= 0.0 else 0.0
	_light.light_energy = 1.12 + 0.17 * sin(clock * 5.74)
	if _eyes:
		_dream(out, clock, selected, departed, stamps, changed, age)
	else:
		_weave(out, clock, stamps, charge, mantle, age)
	if _guide.visible:
		_guide.rotation.z = 0.13 * sin(2.4 * clock)
		for j in 2:
			_wings[j].rotation.y = (2*j - 1) * (0.31 + 0.64 * sin(clock * 14.3))
	_fx.set_cubes(out)


func _dream(out: Array, clock: float, select: int, departed: int, stamps: Array[float], changed: float, age: float) -> void:
	var eye := _points[0]
	var awake := smoothstep(0.0, 0.47, clock - stamps[0]) if stamps[0] >= 0.0 else 0.0
	var release := smoothstep(0.02, 1.38, age)
	var flight := smoothstep(0.0, 0.52, clock - changed)
	var gaze := _points[departed].lerp(_points[select], flight)
	_sclera.scale.y = 0.053 + 0.947 * awake
	_iris.scale.y = maxf(0.06, awake)
	_iris.position = eye - X * 0.242 + (Z * gaze.z * 0.163 - Y * 0.112) * (1.0 - release)
	_light.position = eye.lerp(gaze, awake * 0.82) - X * 0.715
	_light.light_color = PINK.lerp(LIME, awake)
	for j in 2:
		_halos[j].rotation.x = (2*j-1) * (0.053 * clock + 1.64 * awake + 2.55 * release)
	for i in range(1,4):
		var lit := 1.0 - smoothstep(0.0,0.39,clock - stamps[i]) if stamps[i] >= 0 else 1.0
		_core[i-1].scale = Vector3.ONE * maxf(lit * (0.966 + 0.038 * sin(5.4 * clock + i)),0.01)
		_core[i-1].visible = lit > 0
		if lit < 1.0:
			var p := _points[i] - X * 0.18
			for j in range(-6,7):
				var theta := j * 0.36
				_v(out, p + Vector3(0, sin(theta), -cos(theta)) * 0.19, 0.067, VIOLET, 0.92)
	if awake < 0.91:
		_star(out, eye - X * 0.42, 0.24, PINK)
	_guide.visible = awake > 0.13
	if _guide.visible:
		var home := eye if departed == 0 else _points[departed] + Y * 1.16
		var resting := _points[select] + Y * (1.16 + 0.068 * sin(clock * 4.85))
		var arc := home.lerp(resting, flight) + Vector3(-0.43, 0.72, 0) * sin(PI * flight)
		_guide.position = arc.lerp(eye + Vector3(-0.91,0.084,0), release) - X * 0.374
		_guide.scale = Vector3.ONE * (0.603 + 0.22 * release)
		if age <= 0:
			var guide := _points[select] - X * 0.475
			_star(out, guide, 0.16, LIME)
			for j in 2:
				_line(out, guide + Y * 0.46, guide + Y * 0.605 + Z * (j*2-1) * 0.127, 0.055, LIME, 0.83)
	for j in 34:
		var h := fposmod(clock * 0.45 + j * 0.382,1.0)
		var ray := Z.rotated(X,j * 2.4 + clock * 0.7)
		var point := eye + ray * (1.21 + 0.455 * h) - X * 0.21
		if _guide.visible:
			point = _guide.position + ray * (0.28 + h * (0.43 + release * 1.68)) - Y * h * 0.55
		_v(out, point, 0.064 - h * 0.034, PINK if j % 2 else LIME, 0.99)


func _weave(out: Array, clock: float, stamps: Array[float], charge: Array[float], mantle: Vector3, age: float) -> void:
	var cloth := 0.0
	var shuttle_phase := 0.0
	var heat := 0.0
	for i in 2:
		var p := _points[i]
		var lit := stamps[i] >= 0.0
		var warmth := clock - stamps[i] if lit else 0.0
		var amount := smoothstep(0.0, 0.93, warmth) if lit else charge[i]
		var s := i * 2 - 1
		_halos[i].rotation.x = s * (clock * 0.08 + warmth * 2.64)
		if lit:
			cloth += amount * 0.5
			shuttle_phase += warmth
		heat += amount
		# A curved spark jumps between the real wearer and each brazier.
		if mantle.is_finite() and mantle.distance_to(p) < 1.43 and charge[i] > 0 and (not lit or warmth < 0.22):
			for j in 13:
				var t := fposmod(j * 0.077 + 2.3 * clock,1.0)
				_v(out, mantle.lerp(p,t) + Y * sin(t * PI) * 0.393, 0.06, HONEY if j % 2 else EMBER, 1.17)
		if not lit:
			_star(out, p + Y * (0.36 + 0.082 * sin(clock * 4.73)), 0.16, HONEY)
		else:
			for j in 29:
				var t := fposmod(clock * 1.48 + j * 0.628,1.0)
				var strand := X.rotated(Y,j * 2.41 + clock) * (0.030 + 0.31 * (1.0 - t))
				var tip := p + strand + Y * t * (0.632 + 0.23 * sin(clock * 6.4))
				_v(out, tip, 0.161 - t * 0.105, HONEY if j % 3 == 0 else EMBER, 1.29)
			for j in 26:
				var t := fposmod(j * 0.038 + clock * 0.77,1.0)
				var point := p.lerp(_halos[i].position,t) + Y * 0.614 * sin(t * PI)
				_v(out, point, 0.056, AQUA if j % 3 else IVORY, 0.81)
		for j in 10:
			var ray := Z.rotated(Y, TAU * j / 10)
			var bright := j < floori(charge[i] * 10)
			_v(out, p + ray * 0.538, 0.092, IVORY if bright else GOLD, 1.04 if bright else 0.12)
	_cloth.scale.y = 0.08 + 0.92 * cloth
	_shuttle.position = LOOM + Vector3(-0.20, 0.95 - cloth * 2.02, sin(3.1 * shuttle_phase) * 1.12)
	var reveal := smoothstep(0.31, 1.36, age)
	_light.position = LOOM - X * 1.26 - Y * 0.24
	_light.light_color = HONEY.lerp(AQUA, reveal)
	_light.light_energy += heat * 0.42
	_guide.visible = reveal > 0.02
	if _guide.visible:
		_guide.scale = Vector3.ONE * (0.34 + 1.02 * reveal)
		_guide.position = LOOM + Vector3(-0.48 - reveal * 1.06, 0.12 * sin(clock * 4.2) + 0.56 * reveal, 0)
		for i in 35:
			var t := fposmod(clock * 0.96 + i * 0.478, 1.0)
			var corner := Vector3(0, sin(i * 2.4), cos(i * 2.4))
			_v(out, _guide.position + corner * t * 1.68, 0.070 - 0.042 * t, LIME if i % 2 else AQUA, 1.26)
