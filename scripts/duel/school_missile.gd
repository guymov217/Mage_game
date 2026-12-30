extends Node3D
## Lab and trial bolts. The swept position is at the centre of the large
## sculpture. A smaller, trailing copy of the second school never collides.
## All solids and wakes use the existing voxel shader, with no extra lights.

const Ossuary := preload("res://scripts/duel/necro_relief.gd")
const SAMPLES := 24
const SPACING := 0.09
const TAIL_S := 0.13
const Wake := preload("res://scripts/duel/mixed_wake.gd")
static var _forms := {}

var _piece: SolidPieces.Piece
var _primary: Form
var _secondary: Form
var _head: VoxelShape
var _satellite: VoxelShape
var _wake := MultiMesh.new()
var _path: Array[Vector3] = []
var _age := 0.0
var _out := 0.0
var _unit := 0.05
var _step := 0
var _speed := 0.0
var _lead: Wake
var _reply: Wake
var _still := false
var _bone_pair := false
var _still_bones := false


static func missile(court: Node3D, body: SolidPieces.Piece, second: String) -> void:
	if DisplayServer.get_name() == "headless" or body == null or not body.in_flight():
		return
	var shot := new()
	# The trail is sampled in render time and already follows swept physics positions.
	shot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	court.add_child(shot)
	shot._piece = body
	shot._begin(body.pos, body.vel, body.radius, body.school, second)


## The classroom already owns a swept projectile. SpellFx feeds the same
## sculpture from those positions. It must never create a second collider.
static func trial(owner_fx: Node3D, start: Vector3, velocity: Vector3, radius: float, first: String, second: String):
	var shot := new()
	shot.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	owner_fx.add_child(shot)
	shot.set_process(false)
	shot._begin(start, velocity, radius, first, second)
	return shot


static func _form(id: String) -> Form:
	if not _forms.has(id):
		_forms[id] = Form.new(id)
	return _forms[id]


static func _shroud() -> Form:
	if not _forms.has(&"necro_ribs"):
		_forms[&"necro_ribs"] = Form.new("necromancy", true)
	return _forms[&"necro_ribs"]


func _begin(start: Vector3, velocity: Vector3, radius: float, first: String, second: String) -> void:
	_unit = clampf(0.042 + radius * 0.16, 0.048, 0.065)
	_bone_pair = first == "necromancy" and second == "necromancy"
	_still_bones = (first == "necromancy" or second == "necromancy") and Ossuary.reduced(self)
	_primary = _form(first)
	_head = _primary.make()
	add_child(_head)
	if not second.is_empty():
		_secondary = _shroud() if _bone_pair else _form(second)
		_satellite = _secondary.make()
		add_child(_satellite)
		if not _bone_pair and first in Wake.EDGES and second in Wake.EDGES:
			_lead = Wake.new(first, false)
			_reply = Wake.new(second, true)
			_still = _still_bones or Wake.reduced(self)
	var stream := MultiMeshInstance3D.new()
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.material_override = VoxelShape.shared_material()
	_wake.transform_format = MultiMesh.TRANSFORM_3D
	_wake.use_colors = true
	_wake.use_custom_data = true
	_wake.mesh = _head.light.multimesh.mesh
	_wake.instance_count = SAMPLES * 3
	_wake.visible_instance_count = 0
	stream.multimesh = _wake
	add_child(stream)
	_path.append(start)
	global_basis = SolidPieces.basis_fwd(velocity)
	global_position = start
	_pose(_clearance())


func _clearance() -> float:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return 1.0
	# At the wand tip a full-size pair could cover the crosshair and target.
	return smoothstep(0.28, 2.85, global_position.distance_to(camera.global_position))


func _process(dt: float) -> void:
	follow(dt, _piece.pos, _piece.vel, _piece.in_flight() and _age + dt <= 4.0)


func follow(dt: float, at: Vector3, velocity: Vector3, flying: bool, dim := 1.0) -> void:
	_age += dt
	if not flying:
		_out += dt
		if _out >= TAIL_S:
			queue_free()
			return
		_head.hide()
		if _satellite != null:
			_satellite.hide()
	else:
		global_position = at
		_speed = velocity.length()
		if _speed > 0.03:
			global_basis = SolidPieces.basis_fwd(velocity)
		# A fixed distance between samples keeps the wake continuous on slower
		# machines. Never bridge an abrupt discontinuity with a screen-long ray.
		var gap := global_position.distance_to(_path[0])
		if gap > SAMPLES * SPACING:
			_path.assign([global_position])
		else:
			for i in floori(gap / SPACING):
				_path.push_front(_path[0].move_toward(global_position, SPACING))
				if _path.size() > SAMPLES:
					_path.pop_back()
	var clear := _clearance()
	_pose(clear)
	_step = 0
	_head.set_fade(1.0, dim)
	if _satellite != null:
		_satellite.set_fade(1.0, dim)
	var fade := clear * (1.0 - _out / TAIL_S) * dim
	if fade > 0.02:
		if _lead != null:
			_wing(_primary, _lead, false, fade, clear)
			_wing(_secondary, _reply, true, fade, clear)
		else:
			_trail(_primary, false, fade)
			if _secondary != null:
				_trail(_secondary, true, fade)
	_wake.visible_instance_count = _step


func _pose(clear: float) -> void:
	var gain := lerpf(0.24, 1.0, clear)
	var t := 0.0 if _still else _age
	_head.scale = Vector3.ONE * _unit * gain
	_head.rotation = Vector3(0.13 * cos(t * 7.0), 0.16 * sin(t * 8.0), _primary.roll(t))
	if _satellite != null:
		_satellite.scale = _head.scale * 0.61
		_satellite.position = _edge(_reply, true, 0.0) * gain if _reply != null else _orbit(t) * gain
		_satellite.rotation = Vector3(0.0, -0.18, _secondary.roll(t))
	if _still_bones:
		_head.rotation = Vector3.ZERO
		if _satellite != null:
			_satellite.rotation = Vector3.ZERO
	if _bone_pair:
		var beat := 0.5 if _still_bones else 0.5 + 0.5 * sin(_age * 12.0)
		_satellite.position = _orbit(t) * gain
		_satellite.scale = _head.scale * (0.81 + beat * 0.13)
		_satellite.rotation = Vector3(0, 0, (beat - 0.5) * 0.32)


func _edge(mark: Wake, second: bool, u: float) -> Vector3:
	var p := mark.sample(1.0 - u if second else u)
	if not _still:
		var phase := (_age - _out - (mark.delay if second else 0.0)) * 7.0
		p = p.rotated(Vector3.BACK, 0.14 * sin(phase - u * 2.0))
	if second:
		p.z += 7.0 * (1.0 - u)
	return p * _unit


# Each half follows the swept samples, including bends and teleport resets.
# 23 links and 12 bright joints per half fit the existing 72 voxel batch.
func _wing(form: Form, mark: Wake, second: bool, fade: float, clear: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var eye := to_local(camera.global_position) if camera != null else Vector3.INF
	var gain := lerpf(0.24, 1.0, clear)
	var previous := Vector3.ZERO
	var last_width := 0.0
	for i in _path.size():
		var u := float(i) / (SAMPLES - 1)
		var p := to_local(_path[i]) + _edge(mark, second, u) * gain
		var width := _unit * (1.12 if second else 1.42) * (1.0 - 0.63 * u) * fade
		if camera != null:
			width *= smoothstep(0.48, 1.72, eye.distance_to(p))
		if width >= 0.002:
			var v := p - previous
			if last_width >= 0.002 and v.length_squared() > 0.000001:
				var axis := v.normalized()
				var side := axis.cross(Vector3.UP if absf(axis.y) < 0.97 else Vector3.RIGHT).normalized()
				var w := minf(last_width, width)
				var axes := Basis(side * w, axis.cross(side) * w, v + axis * (w * 0.24))
				_put(Transform3D(axes, (p + previous) * 0.5), form.glow, (1.20 - u) * fade)
			if i % 2 == 0:
				_bead(p, width * 1.17, form.pale, (1.8 - u) * fade)
		previous = p
		last_width = width


func _orbit(t: float) -> Vector3:
	if _bone_pair:
		return Vector3.BACK * _unit * (5.37 if _still_bones else 5.37 + 0.82 * sin(t * 12.0))
	var angle := 0.43 if _still_bones else t * 6.4 + 0.43
	return Vector3(9.4 * cos(angle), 7.8 * sin(angle), 8.0) * _unit


func _trail(form: Form, second: bool, fade: float) -> void:
	var speed := maxf(6.0, _speed)
	var camera := get_viewport().get_camera_3d()
	var eye := to_local(camera.global_position) if camera!=null else Vector3.INF
	for i in _path.size():
		var u := float(i) / SAMPLES
		var t := _age - _out - i * SPACING / speed
		var wave := t * form.flow - u * 3.6
		var p := to_local(_path[i])
		var ray := Vector3(cos(wave), sin(wave), 0.0)
		var width := _unit * (1.12 if second else 1.55) * sqrt(1.0 - u) * fade
		if second:
			p += _orbit(t)
		var side := 1.0 if second else -1.0
		match form.wake:
			"vertebrae":
				# A tapering spine with paired transverse processes. One
				# accent per three samples keeps the wake below its old cap.
				p += Vector3(0, -0.97 * u if _still_bones else sin(wave) * 1.58 * u, 0) * _unit
				width *= 1.33 if i % 3 == 1 else 0.69
				ray = Vector3.RIGHT if i % 2 == 0 else Vector3.LEFT
			"ribs":
				if i % 2:
					continue
				p += Vector3.RIGHT * _unit * (2.0 if i % 4 == 0 else -2.0) * (1.0 - u)
			"fork":
				p += ray * _unit * side * (2.1 if i % 4 < 2 else -1.4)
			"pulse":
				if i % 5 == 4:
					continue
				width *= 0.65 + 0.53 * (1.0 + sin(i * 1.2 - _age * 18.0))
			"chips":
				if i % 3 == 2:
					continue
				p += ray * _unit * side * (1.3 + (i % 4))
			_:
				p += ray * _unit * side * (1.1 + 3.7 * u)
		# Fade each point near the lens. The travelling head can already be
		# far away when the trailing arc passes the viewer's shoulder.
		if camera!=null:
			width *= smoothstep(0.48,1.72,eye.distance_to(p))
			if width<0.002:
				continue
		var flash := 0.45 if _still_bones else 0.5 + 0.5 * sin(0.81 * i - _age * 16.0)
		_bead(p, width, form.glow.lerp(form.pale, 0.38 * flash), (1.8 - u) * fade)
		if not second and i % 3 == 0:
			_bead(p + ray * _unit * (4.0 + 3.5 * u), width * 0.68, form.pale, (1.5 - u) * fade)


func _bead(p: Vector3, width: float, color: Color, power: float) -> void:
	var span := Vector3(width, width, width * 1.42)
	_put(Transform3D(Basis.from_scale(span), p), color, power)


func _put(pose: Transform3D, color: Color, power: float) -> void:
	_wake.set_instance_transform(_step, pose)
	_wake.set_instance_color(_step, color)
	_wake.set_instance_custom_data(_step, Color(power, 0, 0, 0))
	_step += 1


## Local units are voxels. +Z faces the caster, -Z is the nose. The nose
## and tail both carry highlights, so an incoming form reads in reverse.
class Form:
	const Skull := preload("res://scripts/duel/pairs/risen_skull.gd")
	var vox := []
	var glow: Color
	var pale: Color
	var dark: Color
	var spin := 0.0
	var flow := 10.0
	var wake := "curl"
	var matter: MultiMesh
	var energy: MultiMesh

	func _init(id: String, cage := false) -> void:
		glow = Color.html(Grammar.school(id).get("color", "#ffffff"))
		if glow.v < 0.8:
			glow = glow.lightened(0.22)
		pale = glow.lightened(0.65)
		dark = glow.darkened(0.58)
		if cage:
			_clasp()
		else:
			_sculpt(id)

	func make() -> VoxelShape:
		var shape := VoxelShape.new()
		if matter == null:
			shape.set_cubes(vox)
			matter = shape.multimesh
			energy = shape.light.multimesh
			vox.clear()
		else:
			shape.multimesh = matter
			shape.light.multimesh = energy
			shape.light_count = energy.instance_count
			shape.matter_count = matter.instance_count
			shape.count = matter.instance_count + energy.instance_count
		return shape

	func roll(t: float) -> float:
		return t * spin + 0.11 * sin(t * 7.5)

	func _dot(p: Vector3, w: float, c: Color, light := 1.4) -> void:
		vox.append(VoxelShape.cube(p, w, c, light, 0.0))

	func _line(a: Vector3, b: Vector3, w: float, c: Color, light := 1.4) -> void:
		var n := maxi(1, ceili(a.distance_to(b) / w))
		for i in n + 1:
			_dot(a.lerp(b, float(i) / n), w, c, light)

	func _arc(at: Vector3, r: float, w: float, c: Color, start := 0.0, span := TAU, tilt := 0.0) -> void:
		var n := maxi(3, ceili(r * absf(span) / w))
		for i in n:
			var v := Vector3.RIGHT.rotated(Vector3.BACK, start + i * span / n)
			_dot(at + v.rotated(Vector3.RIGHT, tilt) * r, w, c)

	func _gem(at: Vector3, r: float, c: Color) -> void:
		_dot(at, r * 1.52, c, 0.88)
		for v in [Vector3.LEFT, Vector3.RIGHT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK]:
			_dot(at + v * r * 0.76, r, c.lightened(0.21))
		_dot(at + Vector3(-0.44, 0.44, 1.1) * r, r * 0.55, c.lightened(0.8), 2.0)

	func _clasp() -> void:
		# The second star draws the ribs into formation around the same
		# projectile. They fold on contact, never become a second missile.
		wake = "ribs"
		glow = Color("42dbb1")
		pale = Color("eaffc2")
		for j in 3:
			var spine := Vector3(0, -2.4 + j * 2.34, 1.7)
			_dot(spine, 1.42, glow, 0.89)
			for sign_: float in [-1.0, 1.0]:
				for i in 10:
					var a := (i + 1) / 10.0
					var arc := sin(a * PI * 0.73)
					var p := spine + Vector3(sign_ * arc * (5.3 + 0.57*j), sin(a * PI) * 1.04 + a * 0.72, -6.5 * a)
					_dot(p, 1.12 - 0.36 * a, pale if i < 8 else glow, 0.36 + 0.97 * a)


	func _sculpt(id: String) -> void:
		var o := Vector3.ZERO
		var z := Vector3.BACK
		var y := Vector3.UP
		var x := Vector3.RIGHT
		var gold := Color("ffc05b")
		var aqua := Color("43efff")
		var ink := Color("15132c")
		var sides: Array[float] = [-1.0, 1.0]
		match id:
			"fire":
				# Two tongues peel off a molten coal.
				flow = 15.0
				_gem(-y * 1.55, 2.28, Color("ff4613"))
				for s in sides:
					var base := Vector3(2.8 * s, 0.52, 0.2)
					var curl := Vector3(1.6 * s, 2.84 + s, 0.45)
					_line(x * s * 1.7 - y * 2.0, base, 1.92, Color("ff6121"))
					_line(base, curl, 1.61, glow)
					_line(curl, Vector3(2.4 * s, 4.65 + s, -0.5), 0.95, gold)
					_line(z * 2.85 * s - y * 1.65, z * 2.3 * s + y * 0.74, 1.66, gold)
					_dot(z * 3.3 * s - y * 1.74, 1.24, pale, 1.9)
			"water":
				# A dark curl, with the foam breaking forwards.
				_arc(o, 3.15, 1.75, glow, 0.3, 4.95, 0.28)
				_arc(z, 2.0, 1.32, Color("45baff"), 0.0, 4.8, -0.2)
				_line(Vector3(3.6, 1.3, -1), Vector3(1, 0, -3), 1.16, pale)
				for i in 4:
					_dot(Vector3(4.5 - i * 0.84, 3.1 + sin(i), i), 0.82, aqua)
			"earth":
				wake = "chips"
				_dot(o, 5.6, dark)
				for s in sides:
					for u in sides:
						for v in sides:
							var p := Vector3(s, u, v) * 1.73
							_dot(p, 3.03, glow.darkened(0.10 + 0.09 * s * u), 0.95)
							_dot(p + Vector3(s, -u, v) * 1.71, 0.7, gold)
					_line(Vector3(-2.3, 0, 3 * s), Vector3(2.3, 0, 3 * s), 0.58, gold)
			"air":
				spin = 5.1
				flow = -8.0
				for i in 3:
					var a := i * TAU / 3.0
					for j in 14:
						var v := x.rotated(z, a + j * 0.19)
						_dot(v * (1.85 + j * 0.24) + z * (j * 0.38 - 2.55), 0.99 - j * 0.022, glow.lerp(aqua, j / 15.0))
			"ice":
				spin = -1.8
				_gem(o, 1.8, Color("398fed"))
				for i in 3:
					var v := y.rotated(z, i * TAU / 3.0)
					_line(-z * 5.5, v * 3.9 + z * 2, 1.26, glow)
					_line(v * 4.6 + z * 2, z * 4, 0.84, pale)
					_dot(v * 5.1 + z * 1.85, 0.8, Color.WHITE, 2.0)
			"lightning":
				wake = "fork"
				flow = 23.0
				var points := [Vector3(1.8, 5, -4), Vector3(-2.5, -0.6, -1), Vector3(2.6, 0.7, 1), Vector3(-1.8, -5, 4)]
				for i in 3:
					_line(points[i], points[i + 1], 1.42, glow, 1.8)
				for s in sides:
					_line(x * s * 2, Vector3(s * 4.2, -s * 1.8, -2), 0.68, pale)
					_line(Vector3(s * 4.2, -s * 1.8, -2), Vector3(s * 3.4, -s * 3.5, -3), 0.55, gold)
			"telekinesis":
				spin = 2.6
				_gem(o, 1.4, pale)
				_arc(o, 4.3, 0.84, glow)
				_arc(o, 3, 0.9, pale, 0.0, TAU, 0.91)
				for s in sides:
					_dot(x * 4.3 * s, 1.48, Color("874cff"))
			"levitation":
				_gem(-y, 1.55, Color("bf88ff"))
				for s in sides:
					for i in 4:
						var stem := Vector3(s * (i + 1.3), 0.9 * i - 1.4, -2.0 + i)
						_line(stem, stem + Vector3(s * 0.8, 1.8 + 0.38 * i, 1.6), 0.87, glow)
						_dot(stem, 1.03, Color("a79bff"))
			"metal":
				spin = 3.1
				wake = "chips"
				_dot(o, 4.7, Color("344661"))
				_arc(o, 3.25, 1.43, glow)
				for i in 8:
					var v := x.rotated(z, i * PI / 4.0)
					_dot(v * 4.4, 1.42, glow.darkened(0.26))
				_line(-z * 3, z * 3, 1.65, gold)
			"psychic":
				wake = "pulse"
				_gem(o, 1.74, Color("ac4cff"))
				for s in sides:
					for i in range(-5, 6):
						var arch := 1.0 - absf(i / 5.0)
						_dot(Vector3(i, s * 3.3 * sin(arch * PI * 0.5), 1.6 * arch), 1.07, glow)
					_dot(z * 2.4 * s, 1.98, ink)
					_dot(z * 3.35 * s + Vector3(-0.4, 0.4, 0), 0.78, pale)
			"shadow":
				# A dark, swept mantle picked out by a cold violet rim.
				glow = Color("9764fc")
				_gem(o, 1.8, ink)
				for s in sides:
					for i in 5:
						var tip := Vector3((1.4 + i) * s, 0.8 + 0.72 * i, i * 0.82)
						_line(tip, tip - y * (3.9 - 0.56 * i), 1.24, Color("301948"))
						_dot(tip + y * 0.67, 0.88, glow)
					_dot(x * s + z * 1.7, 0.8, pale)
			"necromancy":
				wake = "vertebrae"
				glow = Color("53e7a1")
				pale = Color("fff0c9")
				# Two sides of one death mask. The eye on the nose points
				# downrange. The second face reads at the wand and in the book.
				Skull.draw(vox, y * 0.42 - z * 2.56, -z, 13.7, 1.88, 0.71, glow)
				Skull.draw(vox, y * 0.54 + z * 2.52, z, 13.3, 1.65, 0.43, glow)
				for s in sides:
					# Cheek spurs sweep back into a fork of cold fire.
					for i in 7:
						var u := i / 6.0
						var p := Vector3(s * (2.43 + 1.65 * sin(u * 2.3)), -0.59 + u * 4.63, 0.44 + u * 3.89)
						_dot(p, 1.18 - u * 0.68, pale if i <= 3 else glow, 0.21 + 1.11 * u)
					_dot(Vector3(s * 1.3, 4.12, 0.0), 0.7, glow, 1.18)
				_dot(Vector3(0, 4.65, 0.0), 0.99, glow, 1.48)
			"life":
				spin = 1.6
				_gem(o, 1.96, gold)
				for i in 6:
					var v := x.rotated(z, i * PI / 3.0)
					_gem(v * 3.35 + z * (i % 2 - 0.5) * 1.8, 1.18, glow)
			"blood":
				wake = "pulse"
				_gem(-y, 2.75, glow)
				for i in 5:
					_dot(Vector3(i * 0.26, i + 0.9, i * 0.72), 2.85 - i * 0.49, glow)
				_dot(Vector3(-3.4, 2.0, 3.5), 1.06, Color("ff5a74"))
				_dot(Vector3(3.6, -2.7, 1.7), 1.4, glow)
			"arcane":
				spin = 1.45
				glow = Color("9777ff")
				# A four-sided prism with a suspended axial needle.
				_line(z * 3.5, -z * 3.5, 1.21, pale, 1.68)
				for s in sides:
					for v in sides:
						_line(x * s * 3.15, y * v * 4.85, 0.98, glow if s * v > 0.0 else aqua)
						_line(y * s * 4.85, z * v * 1.95, 0.66, Color("5961ed"))
					_dot(y * s * 4.85, 1.13, pale)
			"time":
				wake = "chips"
				for s in sides:
					_line(Vector3(-3.5, s * 4.0, 0), Vector3(3.5, s * 4.0, 0), 1.2, gold)
					for v in sides:
						_line(o, Vector3(3.3 * v, 3.65 * s, v * s * 1.5), 0.86, glow)
				_line(-y * 3.0, y * 1.6, 0.76, pale)
				_dot(y * 2.6, 1.83, pale)
			"blades":
				spin = 9.0
				# Two opposed sickles share a brass pivot. Silver on the
				# cutting edge, dark steel where the blades meet the hub.
				for s in sides:
					for j in 10:
						var t := j / 9.0
						var edge := Vector3(4.6 * sin(2.85 * t), 4.7 * t - 0.32, 1.8 * t) * s
						_line(edge, edge - y * s * (1.0 - t) * 1.65, 0.86, Color("8599b3"))
						_dot(edge + y * s * 0.46, 0.86, pale, 1.85)
					_dot(z * s * 1.25, 1.26, gold)
				_dot(o, 2.1, Color("b66b32"))
			"gravity":
				spin = -2.75
				glow = Color("9570ff")
				_gem(o, 2.25, Color("100927"))
				_arc(o, 3.0, 0.72, glow)
				_arc(o, 5.0, 0.85, Color("ffac70"), 0.0, TAU, 1.16)
				_arc(o, 4.3, 0.65, glow, PI, PI, 1.04)
			"space":
				spin = 0.7
				for s in sides:
					var at := Vector3(s * 1.8, s * 0.9, s * 2.4)
					var c := glow if s > 0.0 else Color("449aff")
					for v in sides:
						_line(at + x * v * 2 - y * 3, at + x * v * 2 + y * 3, 0.95, c)
						_line(at - x * 2 + y * v * 3, at + x * 2 + y * v * 3, 0.95, c)
					_dot(at + y * 3.1, 1.36, pale)
			"alchemy":
				wake = "chips"
				_gem(-y * 1.3, 2.65, glow)
				_dot(y * 2.2, 2.15, aqua)
				_dot(y * 3.75, 1.63, Color("b26538"))
				_arc(-y * 0.55, 3.46, 0.81, pale, 0.0, TAU, PI / 2)
				_dot(Vector3(-3.3, 2, 2), 0.85, aqua)
			"size":
				wake = "pulse"
				for j in 3:
					var r := 1.2 + j * 1.55
					var at := z * (2.5 - j * 2.5)
					for i in 4:
						var v := y.rotated(z, i * PI / 2.0) * r
						_line(at + v, at + v.rotated(z, PI / 2.0), 0.82, glow.lerp(pale, j * 0.4))
			"illusion":
				flow = -13.0
				for i in range(-1, 2):
					var centre := Vector3(i * 3.4, -absf(i) * 1.8, i * 2.1)
					_gem(centre, 1.24, glow if i == 0 else Color("9f68ff"))
					_line(centre, centre + Vector3(1.5, 3.4, 2), 0.79, pale)
			"sound":
				wake = "pulse"
				spin = -0.9
				_gem(o, 1.2, aqua)
				for s in sides:
					for j in 2:
						_arc(z * (j * 4 - 2), 2.8 + j * 2.0, 0.96, glow, PI * (0.5 - s * 0.5) - 0.87, 1.91, 0.22)
			"nature":
				glow = Color("62da59")
				_line(-y * 4.4 + z * 2.2, y * 3.3 - z * 2.4, 1.15, Color("c4ad51"))
				for s in sides:
					var at := Vector3(0, s * 1.2 - 1.4, s)
					var tip := at + Vector3(s * 4, 3, -s * 2)
					_line(at, tip, 1.28, glow)
					_dot(at.lerp(tip, 0.55) + y, 1.9, Color("38a856"))
					_dot(tip, 1.2, pale)
				_dot(y * 4 - z * 2, 1.7, gold)
			"light":
				spin = 1.7
				glow = Color("ffe355")
				_gem(o, 1.7, pale)
				for i in 8:
					var v := y.rotated(z, i * PI / 4.0)
					var ray := v * (5.2 if i % 2 == 0 else 3.35)
					_line(v, ray + z * sin(i * 2.0), 0.84, glow)
					_dot(ray + z * sin(i * 2.0), 0.74, pale, 2.3)
			"animation":
				wake = "chips"
				_dot(o, 4.54, dark)
				_dot(y * 2.8, 2.8, glow)
				for s in sides:
					_line(Vector3(2.5 * s, 1, 0), Vector3(4 * s, 1.7 * s, 1.2 * s), 1.27, gold)
					_line(Vector3(1.2 * s, -2.1, 0), Vector3(1.65 * s, -3.8, -2 * s), 1.36, glow)
					_dot(Vector3(s * 0.84, 2.86, 1.48), 0.8, aqua, 1.85)
					_dot(z * 2.43 * s, 1.65, aqua)
			"beasts":
				# A moth, with eyespots on both faces of each wing.
				_line(-y * 2.6, y * 2.6, 1.43, gold)
				for s in sides:
					_line(y, Vector3(s * 4.7, 3.5, 2.3), 1.94, glow)
					_line(y * 0.35, Vector3(s * 4.4, 1.4, 2.2), 1.52, Color("ff8c22"))
					_line(-y * 0.5, Vector3(s * 2.9, -2.7, -1.7), 1.8, glow)
					for v in sides:
						_dot(Vector3(s * 3.6, 2.8, 2 + 0.95 * v), 1.18, pale)
			"chaos":
				spin = 4.8
				wake = "fork"
				flow = -15.0
				var colors := [glow, aqua, gold]
				for i in 3:
					var v := x.rotated(z, i * TAU / 3.0)
					_arc(v * 2.45 + z * (i - 1) * 1.4, 2.28, 0.92, colors[i], 0.0, TAU, (i - 1) * 0.55)
				_gem(o, 1.24, pale)
			_:
				_gem(o, 2.5, glow)
