extends MultiMeshInstance3D
## A single pool of carved blocks shared by the warning, impact and exit
## accents. The ordered relief on the floor always owns the hit contour.
const CAP := 64
const U := Vector3.UP
const COLD := Color("f7eaff")
const LILAC := Color("ce89ff")
const AMETHYST := Color("835be7")
const INK := Color("281854")

var turn := false
var small_motion := false
var radius := 0.0
var axis := Vector3.FORWARD
var used := 0
var last_frame := -1


func setup(orbit: bool, r: float, forward: Vector3, reduced: bool) -> void:
	turn = orbit
	radius = r
	axis = forward
	small_motion = reduced
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pool := MultiMesh.new()
	pool.transform_format = MultiMesh.TRANSFORM_3D
	pool.use_colors = true
	pool.mesh = BoxMesh.new()
	pool.instance_count = CAP
	pool.visible_instance_count = 0
	multimesh = pool
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	material_override = m


func _box(p: Vector3, size: Vector3, col: Color, orient := Basis.IDENTITY) -> void:
	if used >= CAP:
		return
	multimesh.set_instance_transform(used, Transform3D(orient * Basis.from_scale(size), p))
	multimesh.set_instance_color(used, col)
	used += 1


func _stone(p: Vector3, s: float, col: Color, tilt: float) -> void:
	_box(p, Vector3.ONE * s, col, Basis(U, tilt) * Basis(Vector3.RIGHT, PI * 0.25))


func _begin() -> bool:
	var frame := Engine.get_process_frames()
	if last_frame == frame:
		return false
	last_frame = frame
	used = 0
	visible = true
	return true


# Low runes have a hint of the two signatures, well below ankle height.
func show_wait(age: float) -> void:
	if not _begin():
		return
	var phase := 0.0 if small_motion else age
	for i in 3:
		var off := i * TAU / 3.0
		if turn:
			for j in 5:
				var arm := axis.rotated(U, off - phase + j * 0.105)
				_stone(arm * radius * 0.83 + U * 0.075, 0.066 - 0.009 * j, COLD if j == 0 else LILAC, off)
		else:
			var arm := axis.rotated(U, off) * radius * 0.83
			for j in 3:
				var pulse := 0.0 if small_motion else 0.015 * sin(phase * 4.0)
				_stone(arm + U * (0.062 + j * 0.047 + pulse), 0.033 + j * 0.015, COLD if j == 0 else AMETHYST, off)
	multimesh.visible_instance_count = used


func draw_beat(warning: float, age: float, duration: float) -> void:
	if age >= duration:
		visible = false
		return
	if not _begin():
		return
	var t := clampf(warning, 0.0, 1.0)
	var out := clampf(age / duration, 0.0, 1.0)
	if turn:
		_orbit(t, out)
	else:
		_hammer(t, out)
	multimesh.visible_instance_count = used


# Three uneven spiral arms form a tilted comet with a hollow centre.
# After contact, their tails peel off tangentially in the exit direction.
func _orbit(t: float, out: float) -> void:
	var spin := 0.0 if small_motion else (t + out) * PI * 0.68
	var lift := (t * t * (3.0 - 2.0 * t) + out * 0.6) * (0.52 if small_motion else 1.0)
	var fade := 1.0 - out
	var focus := U * (0.19 + lift)
	_stone(focus, 0.2 * fade, INK, spin)
	_stone(focus, 0.16 * fade, COLD, spin + PI * 0.25)
	for i in 3:
		for j in 13:
			var a := i * TAU / 3.0 - spin + 0.104 * j
			var arm := axis.rotated(U, a)
			var p := focus + arm * radius * (0.92 - 0.016 * j)
			p += U * lift * (0.24 * sin(a) - 0.035 * j)
			if not small_motion:
				p += arm.cross(U) * out * out * radius
			var col := (COLD if j == 0 else LILAC) if j < 5 else AMETHYST
			_stone(p, (0.113 - j * 0.0064) * fade, col, a)


# An inverted stepped press descends from overhead, meeting two pale
# boot-shaped jets. No light node, collision proxy or full-screen flash.
func _hammer(t: float, out: float) -> void:
	var fade := 1.0 - out
	var h := 1.33 + (1.0 - t * t * t) * (0.28 if small_motion else 0.97) - 0.62 * out
	var centre := U * h
	var side := axis.cross(U)
	var frame := Basis(side, U, -axis)
	for i in 4:
		var size := 0.145 + i * 0.098
		var p := centre + U * (0.075 * i)
		_box(p, Vector3(size, 0.082, size) * fade, COLD if i == 0 else INK, frame)
		_box(p - U * 0.017, Vector3(size + 0.025, 0.023, size + 0.025) * fade, AMETHYST, frame)
	for i in 4:
		var ray := axis.rotated(U, i * PI * 0.5)
		var offset := ray * radius * (0.77 + 0.26 * out)
		for j in 3:
			var tip := centre + offset + U * (j * 0.1 - 0.05)
			_stone(tip, (0.07 + j * 0.024) * fade, COLD if j == 0 else AMETHYST, i * PI * 0.5)
		for j in 6:
			var p := offset + U * (0.08 + j * (0.027 + 0.049 * t + 0.067 * out))
			_stone(p, (0.11 - j * 0.012) * fade, LILAC if j < 4 else COLD, j * 0.45)
