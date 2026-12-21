extends Node3D
## One batched ring of light plus one batch of moving fragments, with
## deterministic trajectories on all cameras. No physics on the guest.
const Models = preload("res://scripts/ordan/maps/relic_models.gd")
const COUNT := 48
const COLORS := {"acid":"bcf043", "oil":"ff9d27", "flask":"ff5038",
	"glass":"8bf4ff", "tomb":"67ffd2", "seed":"96ed70"}
var active := false
var kind := ""
var radius := 0.0
var _base: Node3D
var _other: Node3D
var _bits: MultiMesh
var _effect: MultiMeshInstance3D
var _light: OmniLight3D
var _pool: MeshInstance3D


func setup(id: String, reach: float) -> void:
	kind = id
	radius = reach
	_base = Models.dress(self, id)
	if id in ["seed", "tomb"]:
		_other = Models.dress(self, "hedge" if id == "seed" else "bones")
		_other.hide()
	var color := Color(COLORS[kind])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.emission_enabled = true
	mat.emission = color * 0.42
	var cube := BoxMesh.new()
	cube.material = mat
	_bits = MultiMesh.new()
	_bits.transform_format = MultiMesh.TRANSFORM_3D
	_bits.use_colors = true
	_bits.mesh = cube
	_bits.instance_count = COUNT * 2
	_effect = MultiMeshInstance3D.new()
	_effect.multimesh = _bits
	_effect.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_effect.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_effect)
	_effect.position.y = -get_parent().position.y
	_effect.hide()
	for i in _bits.instance_count:
		_bits.set_instance_color(i, color.lerp(Color.WHITE, 0.35 if i % 4 == 0 else 0.0))
	_light = OmniLight3D.new()
	_light.omni_range = maxf(2.0, reach)
	_light.light_color = color
	_light.position.y = 0.9
	_effect.add_child(_light)
	if kind in ["acid", "oil"]:
		_pool = MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.radial_segments = 24
		mesh.top_radius = reach
		mesh.bottom_radius = reach
		mesh.height = 0.02
		var slick := StandardMaterial3D.new()
		slick.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		slick.albedo_color = Color(color.darkened(0.44), 0.76)
		slick.emission_enabled = true
		slick.emission = color * 0.27
		mesh.material = slick
		_pool.mesh = mesh
		_pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_effect.add_child(_pool)
		_pool.position.y = 0.025


func change(state: int, old: int) -> void:
	active = state == 1 or (state == 2 and old == 1 and kind in ["flask", "tomb", "glass"])
	_effect.visible = active
	_base.visible = state == 0 or (state == 1 and kind in ["seed", "flask"])
	if _other != null:
		_other.visible = state in [1, 3]
		if state == 3:
			_other.scale = Vector3.ONE
			_other.position.y = 0.0


func update_effect(state: int, left: float, duration: float) -> void:
	var burst := state == 2
	var t := clampf(1.0 - left / duration, 0.0, 1.0)
	if burst:
		t = maxf(0, (Tuning.f("relics.rearm_s") - left) / 0.48)
		if t >= 1.0:
			active = false
			_effect.hide()
			return
	var rim := maxf(radius, 1.35)
	var pulse := 0.5 + 0.5 * sin(t * TAU * 3.0)
	_light.light_energy = 4.0 * (1.0 - t) if burst else 0.85 + pulse
	if _other != null and not burst:
		_other.scale.y = lerpf(0.08, 1.0, smoothstep(0, 1, t if kind == "seed" else t * 3))
		if kind == "tomb":
			_other.position.y = 0.16 + 0.12 * pulse
	for i in COUNT:
		var a := TAU * i / COUNT
		var dir := Vector3(cos(a), 0, sin(a))
		var r := rim * (0.18 + t * 0.96 if burst else 1.0)
		var h := (1.0 - t) * 0.34 if burst else 0.045 + pulse * 0.035
		var scale_step := Vector3(0.08, h, 0.084 * r)
		_bits.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -a).scaled_local(scale_step), dir * r + Vector3.UP * (0.04 + h * 0.5)))
		var k := fposmod(i * 0.61803, 1.0)
		var phase := fposmod(k + t * (6.0 if _pool != null else 1.0), 1.0)
		var pos := dir * rim * sqrt(k)
		var size := Vector3.ONE * 0.085
		if burst:
			pos *= t
			pos.y = 0.08 + (4.2 * k + 1.4) * t * (1.0 - t)
			size *= (1.0 - t) * 2.8
		elif kind == "glass":
			pos.y = Tuning.f("relics.roof_m") * (1.0 - t*t)
			size = Vector3(0.22, 0.09, 0.36)
		elif _pool != null:
			pos.y = 0.09 + phase * (0.66 if kind == "acid" else 1.1)
			size = Vector3(0.15, 0.18 if kind == "acid" else 0.46, 0.15) * (1.0 - phase)
		else:
			pos *= (1.0 - t) * 0.85 + 0.12
			pos.y = phase * 2.4
		_bits.set_instance_transform(i + COUNT, Transform3D(Basis(Vector3.RIGHT, a + 5.0 * t).scaled_local(size), pos))
