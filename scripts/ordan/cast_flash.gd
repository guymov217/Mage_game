class_name CastFlash
extends Node3D
## Until the spells are built (build step 5), what the release shows (docs/DESIGN.md "מהלך הטלה", 4: "שחרור: הקסם יוצא"):
## a flash at the wand's tip in the spell's school colour (an orb that swells and fades, its light on the stones, a spray of
## sparks along the aim), bigger for a bigger stroke. Nothing else: no body, no collision, no damage. It lives in the
## world, so the foe sees which school came out. Gone after cast_fx.flash_s.

var color := Color.WHITE
var age := 0.0
var radius := 0.2
var core: MeshInstance3D
var halo: MeshInstance3D
var light: OmniLight3D
var sparks: CPUParticles3D
var _core_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D


## A flash at `at` in colour `c` for a spell of size class `size`, its sparks thrown along `dir`.
static func spawn(parent: Node, at: Vector3, c: Color, size: int, dir: Vector3) -> CastFlash:
	var f := CastFlash.new()
	f.name = "CastFlash"
	f.color = c
	var radii := Tuning.arr("cast_fx.radius_m")
	f.radius = float(radii[clampi(size, 0, radii.size() - 1)])
	parent.add_child(f)
	f.top_level = true
	f.global_position = at
	f._build(dir)
	return f


func _mat(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(color.r, color.g, color.b, alpha)
	return m


func _build(dir: Vector3) -> void:
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 24
	sm.rings = 12
	_core_mat = _mat(1.0)
	core = MeshInstance3D.new()
	core.name = "Core"
	core.mesh = sm
	core.material_override = _core_mat
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(core)
	_halo_mat = _mat(0.35)
	halo = MeshInstance3D.new()
	halo.name = "Halo"
	halo.mesh = sm
	halo.material_override = _halo_mat
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(halo)
	light = OmniLight3D.new()
	light.name = "Light"
	light.light_color = color
	light.omni_range = Tuning.f("cast_fx.light_range_m")
	light.shadow_enabled = false
	add_child(light)
	sparks = CPUParticles3D.new()
	sparks.name = "Sparks"
	sparks.one_shot = true
	sparks.explosiveness = 0.9
	sparks.amount = 36
	sparks.lifetime = 0.5
	sparks.local_coords = false
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	sparks.direction = d
	sparks.spread = 35.0
	sparks.initial_velocity_min = 1.5
	sparks.initial_velocity_max = 4.0
	sparks.gravity = Vector3(0, -2.0, 0)
	var qm := QuadMesh.new()
	qm.size = Vector2(0.03, 0.03)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.vertex_color_use_as_albedo = true
	qm.material = pm
	sparks.mesh = qm
	var grad := Gradient.new()
	grad.set_color(0, Color(color.lerp(Color.WHITE, 0.5), 1.0))
	grad.set_color(1, Color(color, 0.0))
	sparks.color_ramp = grad
	sparks.emitting = true
	add_child(sparks)
	_pose(0.0)


## The flash at age `a` (s): swells fast to its radius, then fades as it keeps growing a little.
func _pose(a: float) -> void:
	var life := maxf(0.05, Tuning.f("cast_fx.flash_s"))
	var u := clampf(a / life, 0.0, 1.0)
	var grow := clampf(u / 0.18, 0.0, 1.0)
	var r := radius * (0.35 + 0.65 * (1.0 - pow(1.0 - grow, 3.0))) * (1.0 + 0.25 * u)
	var fade := 1.0 - smoothstep(0.15, 1.0, u)
	core.scale = Vector3.ONE * r * 0.55
	halo.scale = Vector3.ONE * r * 1.25
	_core_mat.albedo_color = Color(color.lerp(Color.WHITE, 0.45), fade)
	_halo_mat.albedo_color = Color(color, 0.35 * fade)
	light.light_energy = Tuning.f("cast_fx.light_energy") * fade


func _process(dt: float) -> void:
	age += dt
	if age >= Tuning.f("cast_fx.flash_s") + 0.5:
		queue_free()
		return
	_pose(age)
