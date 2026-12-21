extends Node3D
## Brass and blue enamel, animated from the trial clock. Each instrument
## has a baked voxel chassis. Only water, sparks and weather are rebuilt.
const INK := Color("1c213d")
const ENAMEL := Color("274579")
const SLATE := Color("55618f")
const BRASS := Color("aa6438")
const GOLD := Color("ebae51")
const WHITE := Color("ffefb6")
const LEMON := Color("ffda57")
const DEEP := Color("2860cf")
const CYAN := Color("58dcff")
const FROST := Color("c8faff")
const IRIS := Color("ac6bf5")
const PINK := Color("ff86aa")
const MINT := Color("63ffe3")
const DIAL := Vector3(1.62, 1.98, 0)
const VX := Vector3.RIGHT
const VY := Vector3.UP
const VZ := Vector3.BACK

var points: Array[Vector3]
var icy := false
var _cut := -1
var _lamp := OmniLight3D.new()
var _shine := OmniLight3D.new()
var _fx := VoxelShape.new()
var _rotors: Array[VoxelShape] = []
var _lid: VoxelShape
var _last := 0.0
var _angles := Vector2.ZERO


func build(frost: bool, targets: Array[Vector3]) -> void:
	icy = frost
	points = targets
	var center := DIAL if icy else points[2]
	var chassis := []
	for i in 2:
		_stand(chassis, points[i], 0.82)
		var station := points[i] * Vector3(1,0,1)
		var hub := center * Vector3(1,0,1)
		var elbow := Vector3(hub.x,0,station.z)
		for off in [-0.083,0.083]:
			_line(chassis, station + VZ * off, elbow + VZ * off, 0.082, BRASS)
			_line(chassis, elbow + VX * off, hub + VX * off, 0.082, BRASS)
	_stand(chassis, center, 0.76)
	if icy:
		_fountain(chassis, points[0])
		_fork(chassis, points[1])
		_dial(chassis)
	else:
		for i in 2:
			_lens(chassis, points[i], i)
		_bottle(chassis, center)
	_part(chassis, Vector3.ZERO)
	add_child(_fx)
	add_child(_lamp)
	_lamp.omni_range = 3.35
	_lamp.light_color = Color("ffc276")
	add_child(_shine)
	_shine.omni_range = 3.75
	_shine.position = center - VX * 0.58
	_shine.light_color = CYAN if icy else IRIS


func _part(cells: Array, p: Vector3) -> VoxelShape:
	var shape := VoxelShape.new()
	# Initialise the static cells before the renderer starts interpolating them.
	shape.set_cubes(cells)
	shape.position = p
	add_child(shape)
	return shape


func _block(out: Array, p: Vector3, sz: float, color: Color, glow := 0.0) -> void:
	out.append(VoxelShape.cube(p, sz, color, glow, 0.0 if glow > 0.48 else 1.0))


func _line(out: Array, a: Vector3, b: Vector3, sz: float, color: Color, glow := 0.0) -> void:
	var pieces := maxi(1, ceili(a.distance_to(b) / sz))
	for i in pieces + 1:
		_block(out, a.lerp(b,i / float(pieces)), sz, color, glow)


func _ring(out: Array, p: Vector3, r: float, sz: float, col: Color, glow := 0.0, flat := false) -> void:
	var n := ceili(r * TAU / sz)
	var axis := VX if flat else VY
	for i in n:
		var a := i * TAU / n
		_block(out, p + axis * (r * cos(a)) + VZ * (r * sin(a)), sz, col, glow)


func _stand(out: Array, at: Vector3, height: float) -> void:
	var base := at * Vector3(1,0,1)
	_ring(out, base + VY * 0.095, 0.53, 0.19, INK, 0, true)
	_ring(out, base + VY * 0.20, 0.48, 0.105, GOLD, 0, true)
	_ring(out, base + VY * 0.31, 0.39, 0.16, ENAMEL, 0, true)
	_ring(out, base + VY * (height - 0.13), 0.46, 0.17, BRASS, 0, true)
	for i in 8:
		var radial := VX.rotated(VY, i * PI / 4)
		var foot := base + radial * 0.33
		_line(out, foot + VY * 0.36, foot + VY * (height - 0.16), 0.14, ENAMEL if i % 2 else SLATE)
		_block(out, foot + radial * 0.093 + VY * 0.48, 0.062, GOLD, 0.35)
	for j in range(-3,4):
		var lip := base + VY * (height - 0.05) + VZ * j * 0.171
		var wide := sqrt(maxf(0.0, 0.53 * 0.53 - j * j * 0.171 * 0.171))
		_line(out, lip - VX * wide, lip + VX * wide, 0.17, INK)
	_ring(out, base + VY * height, 0.56, 0.079, GOLD, 0.26, true)


func _fountain(out: Array, at: Vector3) -> void:
	var bowl := at - VY * 0.43
	_ring(out, bowl, 0.57, 0.20, ENAMEL, 0, true)
	_ring(out, bowl + VY * 0.12, 0.64, 0.12, GOLD, 0.17, true)
	for j in 5:
		_ring(out, bowl + VY * 0.03, j * 0.112 + 0.06, 0.108, DEEP if j % 2 else CYAN, 0.35, true)
	for i in 8:
		var petal := VX.rotated(VY, i * TAU / 8)
		_block(out, bowl + petal * 0.69, 0.126, WHITE, 0.34)
		_block(out, bowl + petal * 0.69 - VY * 0.12, 0.083, CYAN, 0.66)


func _fork(out: Array, at: Vector3) -> void:
	_line(out, at - VY * 0.77, at - VY * 0.30, 0.255, BRASS)
	for j in 4:
		_ring(out, at - VY * (0.72 - j * 0.111), 0.185, 0.068, ENAMEL, 0, true)
	_line(out, at - VY * 0.27 - VZ * 0.40, at - VY * 0.27 + VZ * 0.40, 0.195, GOLD)
	for sign_z in [-1.0,1.0]:
		var base: Vector3 = at + VZ * sign_z * 0.42
		_line(out, base - VY * 0.23, base + VY * 0.54, 0.166, GOLD)
		for j in 4:
			_block(out, base + VY * (0.08 + j * 0.113), 0.224, BRASS if j % 2 else INK)
		_block(out, base + VY * 0.62, 0.24, GOLD, 0.34)
		_block(out, base + VY * 0.808, 0.148, LEMON, 0.70)
	_ring(out, at - VX * 0.10, 0.163, 0.079, BRASS)
	_block(out, at - VX * 0.10, 0.18, WHITE, 1.2)


func _dial(out: Array) -> void:
	var front := DIAL - VX * 0.11
	for i in range(-10,11):
		var h := sqrt(maxf(0.0, 1.12 * 1.12 - i * i * 0.107 * 0.107))
		_line(out, DIAL + VZ * i * 0.107 - VY * h, DIAL + VZ * i * 0.107 + VY * h, 0.108, INK)
	_ring(out, DIAL, 1.15, 0.145, BRASS)
	_ring(out, front, 1.11, 0.079, GOLD, 0.29)
	_ring(out, front, 0.73, 0.056, SLATE)
	_ring(out, front, 0.39, 0.074, ENAMEL)
	for j in 24:
		var r := VY.rotated(VX, j * TAU / 24)
		var p := front + r * 0.94
		if j % 2 == 0:
			_line(out, p - r * 0.086, p + r * 0.086, 0.077, WHITE, 0.68)
		else:
			_block(out, p, 0.066, GOLD)
		if j % 3 == 0:
			_line(out, DIAL + r * 1.20, DIAL + r * 1.38, 0.144, BRASS)
			_block(out, front + r * 1.37, 0.108, CYAN, 0.65)
	var hand := []
	_line(hand, -VY * 0.21, VY * 0.79, 0.064, LEMON, 0.72)
	_line(hand, VZ * 0.15, -VZ * 0.59, 0.084, GOLD, 0.36)
	_block(hand, Vector3.ZERO, 0.17, WHITE, 1.05)
	_rotors.append(_part(hand, front - VX * 0.12))


func _lens(out: Array, at: Vector3, i: int) -> void:
	var rim := []
	var tint := CYAN if i == 0 else IRIS
	# A central pivot between two fixed uprights, rotating lens and
	# engraved brass vernier. The three sockets light one per Beam pulse.
	for sign_z in [-1.0,1.0]:
		var post: Vector3 = at + VZ * sign_z * 0.80
		_line(out, post - VY * 0.75, post, 0.129, BRASS)
		_line(out, post - VY * 0.78, at - VY * 0.78, 0.14, GOLD)
		_block(out, post, 0.22, GOLD)
		_block(out, post - VX * 0.13, 0.114, tint, 0.76)
	_ring(rim, Vector3.ZERO, 0.70, 0.121, GOLD, 0.16)
	_ring(rim, Vector3.ZERO, 0.594, 0.082, INK)
	_ring(rim, Vector3.ZERO, 0.53, 0.052, tint, 0.89)
	for j in 16:
		var dir := VY.rotated(VX, j * TAU / 16)
		_block(rim, dir * 0.708 - VX * 0.078, 0.079, WHITE if j % 4 == 0 else BRASS, 0.28)
		if j % 2 == 0:
			_line(rim, dir * 0.25, dir * 0.49, 0.046, tint, 0.63)
	for j in range(-2,3):
		var axis := VY * j * 0.086
		var span := (2 - absi(j)) * 0.087
		_line(rim, axis - VZ * span, axis + VZ * span, 0.09, tint, 0.62)
	_block(rim, -VX * 0.065, 0.115, WHITE, 1.16)
	_rotors.append(_part(rim, at))
	for j in range(-1,2):
		_block(out, at + VZ * j * 0.29 - VY * 0.88 - VX * 0.52, 0.211, BRASS)


func _bottle(out: Array, at: Vector3) -> void:
	for s in [-1.0,1.0]:
		_ring(out, at + VY * 0.64 * s, 0.61, 0.127, BRASS, 0.0, true)
		_ring(out, at + VY * 0.75 * s, 0.52, 0.094, GOLD, 0.26, true)
	for i in 8:
		var r := VX.rotated(VY, i * TAU / 8 + PI / 8)
		for j in range(-5,6):
			var rad := 0.68 if absi(j) < 5 else 0.62
			_block(out, at + r * rad + VY * j * 0.108, 0.073, CYAN if j % 3 == 0 else SLATE, 0.25)
	var glass := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.644
	mesh.bottom_radius = 0.644
	mesh.radial_segments = 12
	mesh.height = 1.28
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color("669bdf38")
	mat.roughness = 0.13
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	glass.mesh = mesh
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(glass)
	glass.position = at
	var cap := []
	for j in 4:
		_ring(cap, Vector3.ZERO, 0.10 + 0.14 * j, 0.146, GOLD if j == 3 else ENAMEL, 0.14, true)
	_block(cap, VY * 0.14, 0.29, BRASS)
	_block(cap, VY * 0.33, 0.18, IRIS, 0.68)
	_lid = _part(cap, at + VY * 0.85)


func pose(time: float, phase: int, progress: Array[int], opened: float, completed: float) -> void:
	var frame := floori(time * 30.0)
	if _cut == frame:
		return
	_cut = frame
	var dt := minf(0.10, time - _last)
	_last = time
	var final := completed >= 0
	var age := maxf(0.0, time - completed) if final else 0.0
	var focus := points[mini(phase, points.size() - 1)]
	var out := []
	_lamp.position = focus - VX * 0.73 + VY * 0.46
	_lamp.light_energy = 0.0 if final else 1.24 + 0.18 * sin(time * 4.5)
	_shine.light_energy = 0.51 if not final else 1.63 + 0.45 * sin(time * 7.0)
	if not final:
		# A gold four-point guiding star over the next socket.
		var star := focus + VY * (1.22 + sin(time * 3.5) * 0.081)
		_line(out, star - VY * 0.147, star + VY * 0.147, 0.081, LEMON, 1.17)
		_line(out, star - VZ * 0.116, star + VZ * 0.116, 0.066, GOLD, 1.15)
		_block(out, star - VX * 0.032, 0.132, WHITE, 1.74)
	for i in 2:
		if phase <= i:
			continue
		var start := points[i] * Vector3(1,0,1)
		var hub := (DIAL if icy else points[2]) * Vector3(1,0,1)
		var corner := Vector3(hub.x, 0, start.z)
		for k in 9:
			var u := fposmod(time * 1.6 + k / 9.0, 2.0)
			var at := start.lerp(corner, u) if u < 1.0 else corner.lerp(hub, u - 1.0)
			_block(out, at + VY * 0.09, 0.088, MINT, 0.95)
	if icy:
		_frost_show(out, time, phase, opened, age)
	else:
		_prism_show(out, time, phase, progress, age, dt)
	_fx.set_cubes(out)


func _frost_show(out: Array, time: float, phase: int, opened: float, age: float) -> void:
	var lip := points[0] - VY * 0.34
	if phase == 0:
		# A moving crown of arcing fountain jets.
		for i in 7:
			var ray := VX.rotated(VY, i * TAU / 7)
			for j in 12:
				var t := fposmod(time * 1.12 + j / 12.0, 1.0)
				var p := lip + ray * t * 0.55 + VY * (0.97 + 0.09 * sin(i)) * 4.0 * t * (1.0 - t)
				_block(out, p, 0.086, CYAN if j % 4 else FROST, 0.43)
	else:
		var ice := 1.0 if phase > 1 else smoothstep(0.0, 0.54, time - opened)
		for i in 7:
			var ray := VX.rotated(VY, i * TAU / 7)
			for j in 11:
				var t := j / 10.0
				var p := lip + ray * t * 0.52 + VY * ice * (0.86 + 0.25 * sin(i)) * t
				_block(out, p, 0.153 - t * 0.077, CYAN if j < 8 else FROST, 0.28 + 0.34 * t)
		_snowflake(out, points[0] + VY * 0.63, 0.44, 0.1)
	var arc := points[1] + VY * 0.63
	if phase > 0:
		_zip(out, arc - VZ * 0.43, arc + VZ * 0.43, time, LEMON)
	_rotors[0].rotation.x = -time * 0.42 if phase == 0 else -opened * 0.42
	if phase == 2:
		var front := DIAL - VX * 0.36
		_rotors[0].rotation.x += 2.0 * TAU * smoothstep(0.0, 1.34, age)
		if age < 1.28:
			_zip(out, arc, front, time, LEMON)
			_zip(out, lip + VY * 0.74, front, time, CYAN)
		_snowflake(out, front, 0.90 * smoothstep(0.0, 0.84, age), age * 0.88)
		for i in 18:
			var ray := VY.rotated(VX, i * TAU / 18 + 0.55 * time)
			_block(out, front + ray * (1.48 + 0.14 * cos(5.6 * time + i)), 0.094, WHITE, 1.12)


func _snowflake(out: Array, center: Vector3, radius: float, angle: float) -> void:
	for i in 6:
		var dir := VY.rotated(VX, angle + i * TAU / 6.0)
		_line(out, center, center + dir * radius, 0.063, FROST, 0.94)
		for side in [-1.0,1.0]:
			var base := center + dir * radius * 0.57
			_line(out, base, base + dir.rotated(VX, side * 0.89) * radius * 0.34, 0.059, CYAN, 0.82)


func _zip(out: Array, a: Vector3, b: Vector3, time: float, tint: Color) -> void:
	var old := a
	for i in range(1,8):
		var p := a.lerp(b, i / 7.0)
		if i != 7:
			p.y += sin(floorf(time * 13) + i * 2.49) * 0.105
		_line(out, old, p, 0.051, tint if i % 2 else WHITE, 1.24)
		old = p


func _prism_show(out: Array, time: float, phase: int, progress: Array[int], age: float, dt: float) -> void:
	var jar := points[2]
	for i in 2:
		var t := progress[i] / 3.0
		var side := 1.0 if i == 0 else -1.0
		var target := side * lerpf(0.33, -0.775, t)
		_angles[i] = move_toward(_angles[i], target, dt * 2.8)
		var lens := _rotors[i]
		lens.rotation.y = _angles[i]
		lens.rotation.x = (1.0 - t) * 0.23 * sin(time * 2.42 + i)
		for j in 3:
			var jewel := points[i] + VZ * (j - 1) * 0.29 - VY * 0.88 - VX * 0.64
			_block(out, jewel, 0.148, LEMON if j < progress[i] else INK, 1.1 if j < progress[i] else 0.0)
		if phase > i:
			var tint := CYAN if i == 0 else PINK
			var end := jar + VY * 0.09
			_line(out, points[i], end, 0.057, tint, 1.09)
			for j in 6:
				_block(out, points[i].lerp(end, fposmod(time * 0.89 + j / 6.0, 1.0)), 0.114, WHITE, 0.95)
	# A captive thunderhead, its broken seal and a lid kicked aside by steam.
	var lift := smoothstep(0.14, 1.82, age)
	var release := smoothstep(0.0, 0.83, age)
	_lid.position = jar + VY * (0.85 + 1.10 * sin(PI * release)) + VZ * 1.43 * release
	_lid.rotation.x = -release * 1.82
	var cloud := jar + VY * (lift * 1.86 + sin(time * 3.0) * 0.067)
	for i in 47:
		var u := i * 2.4 + time * 0.83
		var r := 0.09 + (i % 5) * 0.069
		var p := Vector3(cos(u) * r, 0.19 * sin(i * 1.8 + time), sin(u) * r)
		_block(out, cloud + p * (1.0 + 0.76 * lift), 0.228 + lift * 0.125, SLATE if i % 3 else INK)
	if sin(time * 5.8) > 0.37:
		_zip(out, cloud - VX * 0.45 + VY * 0.21, cloud - VX * 0.41 - VY * 0.44 + VZ * 0.17, time, IRIS)
	var crack := jar - VX * 0.676
	if phase >= 2:
		var offsets: Array[float] = [-0.11, 0.08, -0.09, 0.08, 0.18, -0.06, 0.10]
		for i in 6:
			var u := crack + VY * (i - 3) * 0.186
			_line(out, u + VZ * offsets[i], u + VY * 0.186 + VZ * offsets[i + 1], 0.063, LEMON, 1.07)
		_line(out, crack + VZ * 0.08, crack + VZ * 0.42 + VY * 0.10, 0.062, WHITE, 1.02)
	if age > 0:
		for i in 56:
			var t := fposmod(i * 0.38 + age * 0.87, 1.0)
			if t > age * 1.87:
				continue
			var swirl := VX.rotated(VY, i * 2.45 + age * 3.3) * (0.22 + t * 0.76)
			var p := jar + VY * (0.72 + t * 1.95) + swirl
			_block(out, p, 0.144 * (1.0 - t) + 0.046, FROST if i % 2 else WHITE, 0.63)
