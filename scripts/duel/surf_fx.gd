extends MeshInstance3D
## Animated ground spells. X spans the wet channel, +Z follows the shot.
## A cached relief is fitted to the *clipped* host dimensions in the vertex
## shader, including the short landings against cover. No physics bodies.
const WATER := preload("res://scripts/duel/surf_water.gdshader")
const FROST := preload("res://scripts/duel/surf_frost.gdshader")
const KINDS := ["water", "ice", "frost_star"]
static var _models := {}
var _age := 0.0
var _life := 1.0


static func prepare() -> void:
	if DisplayServer.get_name() == "headless":
		return
	for kind: String in KINDS:
		model(kind)


static func model(kind: String) -> ArrayMesh:
	if not _models.has(kind):
		var builder := Relief.new()
		match kind:
			"water": builder.current()
			"ice": builder.floe()
			"frost_star": builder.bloom()
			_: return null
		var material := ShaderMaterial.new()
		material.shader = WATER if kind == "water" else FROST
		_models[kind] = builder.finish(material)
	return _models[kind]


static func patch(court: Node3D, kind: String, start: Vector3, end: Vector3, radius: float, duration: float) -> void:
	if DisplayServer.get_name() == "headless" or kind not in KINDS or duration <= 0.0 or radius <= 0.0:
		return
	var fx := new()
	fx._life = duration
	fx.mesh = model(kind)
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var delta := Vector3(end.x - start.x, 0, end.z - start.z)
	var span := delta.length()
	var axis := delta / span if span > 0.0001 else Vector3.FORWARD
	var basis_m := Basis(Vector3.UP.cross(axis) * radius, Vector3.UP, axis * (span * 0.5 + radius))
	court.add_child(fx)
	fx.global_transform = Transform3D(basis_m, start + delta * 0.5 + Vector3.UP * 0.018)
	fx.set_instance_shader_parameter(&"channel", Vector3(span, radius, float(KINDS.find(kind))))


func _process(dt: float) -> void:
	_age += dt
	if _age >= _life:
		queue_free()
	else:
		set_instance_shader_parameter(&"progress", _age / _life)


class Relief:
	var xyz := PackedVector3Array()
	var shades := PackedColorArray()
	var tags := PackedVector2Array()
	var tag := Vector2.ZERO
	var rng := RandomNumberGenerator.new()

	func finish(mat: ShaderMaterial) -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = xyz
		data[Mesh.ARRAY_COLOR] = shades
		data[Mesh.ARRAY_TEX_UV] = tags
		var shape := ArrayMesh.new()
		shape.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		shape.surface_set_material(0, mat)
		# Include the full displacement of spray and rising tips at the frustum edge.
		shape.custom_aabb = AABB(Vector3(-1.04, -0.04, -1.04), Vector3(2.08, 0.96, 2.08))
		return shape

	func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
		xyz.append(a)
		xyz.append(b)
		xyz.append(c)
		for i in 3:
			shades.append(color)
			tags.append(tag)

	func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
		_tri(a, b, c, color)
		_tri(c, d, a, color)

	func current() -> void:
		# Continuous low-poly surface. Its crests move in the vertex shader.
		const ACROSS := 18
		const ALONG := 88
		for row in ALONG:
			var z := -1.0 + 2.0 * row / ALONG
			for col in ACROSS:
				var p := Vector3(-1.0 + 2.0 * col / ACROSS, 0, z)
				var x := Vector3.RIGHT * (2.0 / ACROSS)
				var y := Vector3.BACK * (2.0 / ALONG)
				_quad(p, p + x, p + x + y, p + y, Color.WHITE)
		# Spray is carried forward in short ballistic arcs, in the same draw.
		rng.seed = 7731
		for i in 86:
			tag = Vector2(1.0, rng.randf())
			var x := rng.randf_range(-0.92, 0.92)
			var p := Vector3(x, 0, rng.randf_range(-0.94, 0.67))
			var size := rng.randf_range(0.012, 0.037)
			var a := Vector3.RIGHT * size
			var b := Vector3.BACK * size * 0.4
			var up := Vector3.UP * size
			var white := Color("cefcff") if i % 3 else Color("57ceff")
			_tri(p - a, p + a, p + up, white)
			_tri(p + a, p + b - up, p - a, white)
			_tri(p - b, p + b - up, p + up, white)

	# A pointed, cut crystal with shaded sides and a luminous upper edge.
	func _crystal(foot: Vector3, tilt: Vector3, width: float, height: float, lane: bool) -> void:
		var tip := foot + tilt + Vector3.UP * height
		var shoulder := foot + tilt * 0.71 + Vector3.UP * height * 0.67
		var light := Color("c8fbff")
		var face := Color("48d8fb")
		var dim := Color("1577c5")
		tag = Vector2(2.0, rng.randf())
		var side := rng.randf() * TAU
		for i in 5:
			var a := Vector3.RIGHT.rotated(Vector3.UP, side + i * TAU / 5.0) * width
			var b := a.rotated(Vector3.UP, TAU / 5.0)
			if lane:
				a.z *= 0.29
				b.z *= 0.29
			var k := 0.32 + 0.52 * (0.5 + 0.5 * sin(side + i * 1.4))
			_quad(foot + a, foot + b, shoulder + b * 0.71, shoulder + a * 0.71, dim.lerp(face, k))
			_tri(shoulder + a * 0.71, shoulder + b * 0.71, tip, face.lerp(light, k))
		_tri(shoulder + Vector3.RIGHT * width * 0.24, shoulder - Vector3.RIGHT * width * 0.24, tip, light)

	# Separate tilted plates with bevels and fine dark seams between them.
	func _plate(a: Vector3, b: Vector3, c: Vector3, pale: bool) -> void:
		var mid := (a + b + c) / 3.0
		var color := Color("2070ae").lerp(Color("75dfef"), rng.randf_range(0.06, 0.88))
		var inset := 0.085 if not pale else 0.14
		var bevel := Vector3.UP * rng.randf_range(0.011, 0.038)
		var aa := a.lerp(mid, inset) + bevel
		var bb := b.lerp(mid, inset) + bevel
		var cc := c.lerp(mid, inset) + bevel
		tag = Vector2(1.0 if pale else 0.0, rng.randf())
		_tri(aa, bb, cc, color)
		_quad(a, b, bb, aa, color.lightened(0.31))
		_quad(b, c, cc, bb, color.darkened(0.23))
		_quad(c, a, aa, cc, color.lightened(0.12))

	func floe() -> void:
		rng.seed = 33911
		var prev := PackedVector3Array()
		for row in 16:
			var next := PackedVector3Array()
			for col in 6:
				var x := (col - 2.5) / 2.5
				if col in [0, 5]:
					x *= rng.randf_range(0.77, 1.0)
				else:
					x += rng.randf_range(-0.134, 0.134)
				var z := -1.0 + 2.0 * row / 15
				if row > 0 and row < 15:
					z += rng.randf_range(-0.042, 0.042)
				next.append(Vector3(x, rng.randf_range(0.0, 0.043), z))
			if row > 0:
				for i in 5:
					if rng.randf() > 0.5:
						_plate(prev[i], prev[i + 1], next[i], false)
						_plate(prev[i + 1], next[i + 1], next[i], false)
					else:
						_plate(prev[i], prev[i + 1], next[i + 1], false)
						_plate(prev[i], next[i + 1], next[i], false)
			prev = next
		for edge: float in [-1.0, 1.0]:
			for i in 9:
				var z := -0.86 + i * 0.212 + rng.randf_range(-0.05, 0.05)
				var root := Vector3(edge * rng.randf_range(0.61, 0.80), 0.011, z)
				var h := rng.randf_range(0.09, 0.36)
				_crystal(root, Vector3(edge * 0.16, 0, 0.115), 0.102, h, true)
				_crystal(root - Vector3.RIGHT * edge * 0.10, Vector3(-edge * 0.035, 0, 0.075), 0.071, h * 0.6, true)

	func _branch(from: Vector3, to: Vector3, r: float) -> void:
		var side := from.direction_to(to).cross(Vector3.UP).normalized() * r
		var ridge := from.lerp(to, 0.35) + Vector3.UP * r * 1.4
		tag = Vector2(3.0, rng.randf())
		_tri(from - side, ridge, to, Color("34aaf4"))
		_tri(from + side, ridge, to, Color("88efff"))
		_tri(from + side, from - side, ridge, Color("256bbb"))
		_tri(from - side * 0.32, ridge, to + Vector3.UP * 0.01, Color("eaffff"))

	func bloom() -> void:
		# Six long, deeply forked arms. Small interrupted plates bridge the
		# negative space without painting a disk underneath the snowflake.
		rng.seed = 9045
		var up := Vector3.UP
		for i in 6:
			var d := Vector3.RIGHT.rotated(up, i * PI / 3)
			var r := rng.randf_range(0.90, 0.999)
			for j in 5:
				var a := d.rotated(up, j * PI / 15)
				var b := d.rotated(up, (j + 1) * PI / 15)
				var p := a * rng.randf_range(0.64, 0.96)
				var q := b * rng.randf_range(0.62, 0.96)
				_plate(a * 0.13, p, q, true)
				if j != 2:
					_plate(p, a.rotated(up, 0.09) * 0.99, q, true)
			var root := d * 0.06 + up * 0.066
			var tip := d * r + up * 0.071
			_branch(root, tip, 0.082)
			for sign_: float in [-1.0, 1.0]:
				for j in 2:
					var foot := root.lerp(tip, 0.30 + 0.28 * j)
					var out := d.rotated(up, sign_ * 0.80)
					var end := foot + out * (0.41 - 0.14 * j)
					_branch(foot, end, 0.047 - j * 0.012)
					_crystal(end - out * 0.075, out * 0.11, 0.032, rng.randf_range(0.09, 0.20), false)
				_crystal(tip - d * 0.155, d.rotated(up, sign_ * 0.36) * 0.16, 0.041, rng.randf_range(0.14, 0.28), false)
			_crystal(root, d * 0.22, 0.073, rng.randf_range(0.24, 0.50), false)
		_crystal(Vector3.ZERO, Vector3(0.0, 0.0, 0.035), 0.098, 0.55, false)
