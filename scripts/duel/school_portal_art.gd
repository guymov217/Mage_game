extends Node3D
## An open threshold with twin turquoise teeth. The brass frame stays
## still. Narrow bands of light climb the piers toward the keystone.
const NIGHT := Color("112449")
const SEA := Color("14657b")
const COPPER := Color("aa653b")
const GOLD := Color("ffc566")
const WHITE := Color("e5fff3")
const CYAN := Color("32ffd9")
const BLUE := Color("43a2ff")
const RED := Color("ff594f")
const X := Vector3.RIGHT
const Y := Vector3.UP
const Z := Vector3.BACK

var _phase := 0
var _w := 1.0
var _h := 2.7
var _time := 0.0
var _flash := -1.0
var _blocked := false
var _frame := -1
var _sparks := VoxelShape.new()


func build(at: Vector3, normal: Vector3, half_width: float, height: float, which: int) -> void:
	_phase = which
	_w = half_width
	_h = height
	global_transform = Transform3D(Basis(Y, atan2(normal.x, normal.z)), at)
	var trim := []
	for s: float in [-1.0,1.0]:
		var toe := X * s * (_w + 0.088)
		_beam(trim, toe + Y * 0.11, toe + Y * (_h - 0.12), 0.143, NIGHT)
		_beam(trim, toe + X * s * 0.074 + Y * 0.15, toe + X * s * 0.074 + Y * (_h - 0.09), 0.056, SEA, 0.31)
		for j in 5:
			var brace := toe + Y * (0.125 + j * (_h - 0.29) * 0.25)
			_chip(trim, brace, 0.188, COPPER)
			for side: float in [-1.0,1.0]:
				_chip(trim, brace + Z * side * 0.10, 0.078, GOLD, 0.63)
		# Matching hooked caps carry a two-bar tooth on the exit side.
		var corner := toe + Y * (_h - 0.12)
		_beam(trim, corner, corner + Y * 0.25, 0.125, SEA, 0.24)
		_beam(trim, corner + Y * 0.25, Y * (_h + 0.39), 0.108, NIGHT)
		_beam(trim, corner + Y * 0.16, Y * (_h + 0.30), 0.065, BLUE, 0.74)
		var tooth := Y * (_h + 0.32) + X * 0.125 * s
		_beam(trim, tooth - Y * 0.22, tooth + Y * 0.16, 0.075, WHITE, 1.1)
		_beam(trim, tooth, tooth + Z * 0.24, 0.068, GOLD, 0.79)
		_beam(trim, toe + Y * 0.04, toe * 0.47 + Y * 0.04, 0.082, COPPER)
		_beam(trim, toe + Y * 0.18, toe + Z * 0.32, 0.074, GOLD, 0.67)
	var stone := VoxelShape.new()
	stone.set_cubes(trim)
	add_child(stone)
	add_child(_sparks)


func _chip(out: Array, at: Vector3, size: float, col: Color, power := 0.0) -> void:
	out.append(VoxelShape.cube(at, size, col, power, 0.0 if power > 0.46 else 1.0))


func _beam(out: Array, a: Vector3, b: Vector3, size: float, col: Color, power := 0.0) -> void:
	var n := maxi(1, ceili(a.distance_to(b) / size))
	for i in n + 1:
		_chip(out, a.lerp(b, i / float(n)), size, col, power)


func pulse(blocked: bool) -> void:
	_flash = _time
	_blocked = blocked
	_frame = -1


func pose(time: float, linked: bool, remaining: float) -> void:
	_time = time
	var frame := floori(time * 30.0)
	if _frame == frame:
		return
	_frame = frame
	var u := clampf((time - _flash) / 0.42, 0.0, 1.0)
	var hot := CYAN if linked else GOLD
	if remaining < 1.33:
		hot = hot.lerp(GOLD, 0.52 + 0.48 * sin(time * 15.0))
	var ink := (RED if _blocked else WHITE).lerp(hot, u)
	var rays := []
	for s: float in [-1.0, 1.0]:
		var foot := X * _w * s
		for i in 26:
			var h := (i + 0.5) * _h / 26
			var wave := 0.5 + 0.5 * sin(h * 6.0 - time * 7.0)
			var glint := ink.lerp(BLUE, 0.45 * wave if linked else 0.0)
			_chip(rays, foot + Y * h, 0.078 + 0.028 * wave, glint, 1.0 + wave)
		for j in 14:
			var rise := fposmod(time * 0.48 + j * 0.618, 1.0)
			var star := foot + Y * (_h * rise)
			star.x += (0.124 * cos(TAU * rise + j) - 0.25 * (1.0 - u)) * s
			star.z += 0.179 * sin(rise * TAU + j)
			_chip(rays, star, 0.043 + 0.022 * sin(PI * rise), ink, 1.22)
		var peak := Y * (_h + 0.185 + 0.028 * sin(time * 6.0))
		_beam(rays, foot + Y * _h, peak, 0.058, ink, 1.05)
		if linked:
			var sign_z := 1 if _phase == 1 else -1
			for j in 3:
				var tooth := Y * 0.052 + Z * sign_z * (j * 0.25 + fposmod(time * 0.65, 0.25))
				_beam(rays, tooth, tooth + X * s * 0.19 - Z * sign_z * 0.15, 0.052, ink, 1.06)
		else:
			var apex := Y * (_h * 0.54 + 0.088 * sin(time * 3.0)) + X * s * 0.15
			_beam(rays, apex - Y * 0.25, apex + Y * 0.25, 0.081, ink, 1.07)
	if u < 1.0:
		for j in 32:
			var angle := TAU * j / 32.0
			var ray := X * cos(angle) * _w + Y * sin(angle) * _h * 0.5
			_chip(rays, Y * _h * 0.5 + ray * (0.95 - 0.22 * sin(u * PI)) + Z * u * (1 if j % 2 else -1), 0.095 - 0.065 * u, ink, 1.75)
	_sparks.set_cubes(rays)
