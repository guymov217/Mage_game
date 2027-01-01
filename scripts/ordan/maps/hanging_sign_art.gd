extends Node3D
## Three cached opaque batches and a single small transient batch per sign.
## All animation is a sample from the referee clock, even after fast rejoin.
const Model := preload("res://scripts/ordan/maps/relic_models.gd")
var _anchor: Node3D
var _face: Node3D
var _rope: Node3D
var _fx: MultiMeshInstance3D
var _glow: OmniLight3D
var _origin := Vector3.ZERO
var _n := 0


func setup(theme: String, height: float) -> void:
	_anchor = Model.dress(self, "sign_anchor")
	hang_at(height)
	_face = Model.dress(self, "sign_" + theme)
	_rope = Model.dress(self, "sign_rope")
	_fx = MultiMeshInstance3D.new()
	_fx.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fx.multimesh = MultiMesh.new()
	_fx.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_fx.multimesh.use_colors = true
	var cube := BoxMesh.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	cube.material = mat
	_fx.multimesh.mesh = cube
	_fx.multimesh.instance_count = 66
	_fx.multimesh.visible_instance_count = 0
	add_child(_fx)
	_glow = OmniLight3D.new()
	_glow.light_color = Color("ff7638")
	_glow.omni_range = 3.0
	add_child(_glow)


func hang_at(height: float) -> void:
	_anchor.position.y = height


func _bit(at: Vector3, dims: Vector3, color: String, tilt := 0.0) -> void:
	_fx.multimesh.set_instance_transform(_n, Transform3D(Basis(Vector3.BACK, tilt).scaled_local(dims), at))
	_fx.multimesh.set_instance_color(_n, Color(color).srgb_to_linear())
	_n += 1


func _fire(pose: Transform3D, t: float) -> void:
	var spread := clampf(t / 1.6, 0.15, 1.0)
	for i in 18:
		var s := -1.0 if i % 2 == 0 else 1.0
		var k := fposmod(i * 0.618, 1.0)
		var a := fposmod(t * (1.05 + k) + k, 1.0)
		var base := pose * Vector3((k - 0.50) * 2.24 * spread, 0.66 - 1.35 * spread * fposmod(i * 0.71, 1.0), s * 0.18)
		var h := (0.17 + 0.44 * sin(a * PI)) * spread
		var tilt := sin(t * 11.0 + i) * 0.32
		_bit(base + Vector3.UP * h * 0.47, Vector3(0.18, h, 0.137), "ff6320", tilt)
		_bit(base + Vector3.UP * h * 0.23 + Vector3.BACK * (0.074 * s), Vector3(0.092, h * 0.67, 0.083), "ffda54", -tilt)
		_bit(base + Vector3(tilt * a, 0.38 + a * 1.18, 0), Vector3.ONE * (1.0 - a) * 0.089, "ffa939")
	if pose.origin.y > 2.0:
		for s: float in [-1.0, 1.0]:
			var tip := pose * Vector3(s * 0.86, 0.88 + spread * 0.76, 0)
			_bit(tip, Vector3(0.15, 0.18, 0.15), "ff7a23", 0.7)
			_bit(tip + Vector3.UP * 0.14, Vector3(0.084, 0.24, 0.086), "ffda54", 0.34)


func show_pose(pose: Transform3D, arched: bool, falling: bool, spent: bool, landing: Vector3, age: float, fire: float) -> void:
	if spent and _face.visible and age < 1.0:
		Breakable.Smash.spent(_face, 0.8, 0.0, "sign")   # (its planks, where it hung or lay)
	_rope.visible = arched
	_face.visible = not spent
	_face.transform = pose
	_rope.transform = pose
	_glow.visible = not spent and fire >= 0
	_n = 0
	if spent and age < 0.56:
		for i in 24:
			var s := -1.0 if i % 2 == 0 else 1.0
			var k := fposmod(i * 0.618, 1.0)
			var p := _origin + Vector3(3.0 * (k - 0.5) * (0.73 + age), age * (k * 2.5 - 5.4 * age), s * age * (0.34 + k))
			p.y = maxf(0.075, p.y)
			_bit(p, Vector3(0.104, 0.23, 0.09) * (1.0 - age / 0.56), "d59950" if i % 4 == 0 else "833f2a", i + age * 8)
	elif not spent:
		_origin = pose.origin
		if fire >= 0:
			_glow.position = pose.origin + Vector3.UP * 0.56
			_glow.light_energy = 1.47 + 0.48 * sin(fire * 18.0)
			_fire(pose, fire)
		if falling:
			# Six notches span the plank, marking its final projected position.
			for i in 6:
				_bit(Vector3(landing.x + (i - 2.5) * 0.398, 0.052, landing.z), Vector3(0.28, 0.043, 0.21), "ffd269", age * 0.19)
	_fx.multimesh.visible_instance_count = _n
	_fx.visible = _n > 0
