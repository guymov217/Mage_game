extends Node3D
## Him, waist high, in his own wet blood: his hat, his beard, the folds of his robe, in the pose he was caught in. It hangs on two
## threads from a small cross and swings from there. A picture; the pair asks its own boxes what was hit.
const Print := preload("res://scripts/duel/pairs/body_print.gd")
const UP := Vector3.UP
const DARK := Color("2c0510")
const RED := Color("7d0c20")
const WET := Color("c42a3c")
const PALE := Color("f2b9b4")         # his beard and his face come out light, or nobody would know him
const HAT := Color("43060f")
var still := false                    # (cast_echo's word for it: caught once, never followed)
var k := 0.6
var foot := Vector3.ZERO
var knot := Vector3.ZERO
var tilt := Basis.IDENTITY
var _look: RefCounted
var _body: VoxelShape
var _born := 0.0
var _brow := 1.7                     # above this it is hat
var _swing := 0.0
var _axis := Vector3.RIGHT
var _t := 0.0


## (cast_echo.offer) `at`: where the middle of its chest is to be.
func place(f: Fighter, at: Vector3, _span: float) -> void:
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_look = Print.of(f, 0.05)
	var high := f.torso.global_position.y - Print.foot_of(f).y
	foot = at - UP * high * k
	if is_instance_valid(f.head):
		_brow = f.head.global_position.y - Print.foot_of(f).y + f.head.half_ext.y * 0.55
	knot = foot + UP * 2.05 * k + UP * 0.55
	_turn = Basis.looking_at(Print.facing(f))
	_put(at)
	if DisplayServer.get_name() != "headless":
		_body = VoxelShape.new()
		_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		_body.top_level = true
		add_child(_body)


var _turn := Basis.IDENTITY


func _put(at: Vector3) -> void:
	global_position = at


## It goes off the way he does, at the same instant.
func knock(dir: Vector3, far: float) -> void:
	var d := dir.slide(UP).normalized()
	_axis = UP.cross(d)
	_swing = clampf(0.5 + far * 0.12, 0.6, 1.25)
	_t = 0.0


func angle() -> float:
	return 0.0 if _swing <= 0.0 else _swing * sin(minf(_t * 7.0, 1.5708) if _t < 0.2244 else 1.5708 + (_t - 0.2244) * 5.2) * exp(-maxf(0.0, _t - 0.2244) * 1.5)


## The threads' lower ends, as it hangs now.
func shoulders() -> Array:
	var side := _turn.x
	var out := []
	for s: float in [-1.0, 1.0]:
		out.append(swung(foot + UP * 1.36 * k + side * s * 0.2 * k))
	return out


func swung(p: Vector3) -> Vector3:
	return knot + Basis(_axis, -angle()) * (p - knot)


func chest() -> Vector3:
	return swung(foot + UP * 1.15 * k)


func step(dt: float) -> void:
	_t += dt
	_born += dt
	if _body == null:
		return
	if _body.count == 0:
		if not _look.advance():
			return
		var cubes := []
		var s: float = _look.cell * k
		for key: Vector3i in _look.shell():
			var own: Color = _look.cells[key]
			var lum := own.get_luminance()
			var high: float = key.y * _look.cell
			var c := RED.lerp(WET, clampf(lum * 2.2, 0.0, 1.0))
			if lum > 0.42 or own.g > own.r * 0.72 and lum > 0.2:
				c = PALE
			elif high > _brow:
				c = HAT
			elif (key.x + key.z) % 5 == 0:
				c = c.lerp(DARK, 0.35)          # (folds)
			cubes.append(VoxelShape.cube(Vector3(key) * s, s * 1.08, c, 0.0, 0.25, 1.0))
		_body.set_cubes(cubes)
	var rise := clampf(_born * 3.5, 0.02, 1.0)
	var b := Basis(_axis, -angle())
	_body.global_transform = Transform3D(b * _turn * Basis.from_scale(Vector3(1.0, rise, 1.0)), swung(foot))
