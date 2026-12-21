class_name CastFlash
extends Node3D
## Until the spells are built (build step 5), what the release shows (docs/DESIGN.md "מהלך הטלה", 4: "שחרור: הקסם יוצא"):
## a flash at the wand's tip in the spell's school colour (an orb that swells and fades, its light on the stones, a spray of
## sparks along the aim), bigger for a bigger stroke. Nothing else: no body, no collision, no damage. It lives in the
## world, so the foe sees which school came out. Gone after cast_fx.flash_s.
## How the cast went ("כשל הטלה", step 7) is in it too, so it reads at a glance:
##   two schools (a mixture, or a chain's payload): two orbs, one in each school's colour, turning round each other, and
##     sparks of both colours ("תערובת: יוצא צירוף של שני הסמלים הקרובים");
##   crumble ("התפוררות: חצי אפקט"): smaller and dimmer (cast_fx.crumble_scale), its sparks falling as crumbs;
##   backfire ("תקלה בקצה השרביט: הקסם מתפוצץ עליך"): a sputtering burst on the tip, sparks thrown back at the caster and
##     a puff of dark smoke;
##   perfect ("הטלה מושלמת נותנת הבזק לבן"): a white ring that opens round the flash.

var color := Color.WHITE
var second := Color(0, 0, 0, 0)    # the second school's colour (alpha 0: none)
var quality := RecognitionResult.Quality.CLEAN
var perfect := false
var age := 0.0
var radius := 0.2
var axis := Vector3.FORWARD
var core: MeshInstance3D
var core2: MeshInstance3D
var halo: MeshInstance3D
var ring: MeshInstance3D
var light: OmniLight3D
var sparks: CPUParticles3D
var sparks2: CPUParticles3D
var smoke: CPUParticles3D
var _core_mat: StandardMaterial3D
var _core2_mat: StandardMaterial3D
var _halo_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _energy := 1.0

# Keep the shader variants resident between flashes. Instance-specific
# colour and brightness still belong to each orb's material override.
static var _sphere: SphereMesh
static var _spark_mesh: QuadMesh


## A flash at `at` in colour `c` for a spell of size class `size`, its sparks thrown along `dir`. `look`: {second: Color,
## quality: RecognitionResult.Quality, perfect: bool} (Caster.flash_look).
static func spawn(parent: Node, at: Vector3, c: Color, size: int, dir: Vector3, look: Dictionary = {}) -> CastFlash:
	var f := CastFlash.new()
	f.name = "CastFlash"
	f.color = c
	if look.has("second"):
		var s2: Color = look["second"]
		f.second = Color(s2.r, s2.g, s2.b, 1.0)
	f.quality = int(look.get("quality", RecognitionResult.Quality.CLEAN))
	f.perfect = bool(look.get("perfect", false))
	var radii := Tuning.arr("cast_fx.radius_m")
	f.radius = float(radii[clampi(size, 0, radii.size() - 1)])
	if f.quality == RecognitionResult.Quality.CRUMBLE:
		f.radius *= Tuning.f("cast_fx.crumble_scale")
		f._energy = Tuning.f("cast_fx.crumble_scale")
	elif f.quality == RecognitionResult.Quality.BACKFIRE:
		f.radius *= Tuning.f("cast_fx.backfire_scale")
	parent.add_child(f)
	f.top_level = true
	f.global_position = at
	f._build(dir)
	return f


func two() -> bool:
	return second.a > 0.0


func _mat(c: Color, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.no_depth_test = false
	m.albedo_color = Color(c.r, c.g, c.b, alpha)
	return m


func _orb(nm: String, mat: StandardMaterial3D) -> MeshInstance3D:
	if _sphere == null:
		_sphere = SphereMesh.new()
		_sphere.radius = 1.0
		_sphere.height = 2.0
		_sphere.radial_segments = 24
		_sphere.rings = 12
		_sphere.material = mat
	var mi := MeshInstance3D.new()
	mi.name = nm
	mi.mesh = _sphere
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


func _spray(nm: String, c: Color, dir: Vector3, n: int) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = nm
	p.one_shot = true
	p.explosiveness = 0.9
	p.amount = maxi(4, n)
	p.lifetime = 0.5
	p.local_coords = false
	p.direction = dir
	p.spread = 35.0
	p.initial_velocity_min = 1.5
	p.initial_velocity_max = 4.0
	p.gravity = Vector3(0, -2.0, 0)
	if _spark_mesh == null:
		_spark_mesh = QuadMesh.new()
		_spark_mesh.size = Vector2(0.03, 0.03)
		var pm := StandardMaterial3D.new()
		pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		pm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		pm.vertex_color_use_as_albedo = true
		_spark_mesh.material = pm
	p.mesh = _spark_mesh
	var grad := Gradient.new()
	grad.set_color(0, Color(c.lerp(Color.WHITE, 0.5), 1.0))
	grad.set_color(1, Color(c, 0.0))
	p.color_ramp = grad
	p.emitting = true
	add_child(p)
	return p


func _build(dir: Vector3) -> void:
	var d := dir.normalized() if dir.length() > 0.01 else Vector3.FORWARD
	axis = d
	var n := Tuning.i("cast_fx.sparks")
	_core_mat = _mat(color, 1.0)
	core = _orb("Core", _core_mat)
	if two():
		_core2_mat = _mat(second, 1.0)
		core2 = _orb("Core2", _core2_mat)
	_halo_mat = _mat(color.lerp(second, 0.5) if two() else color, 0.35)
	halo = _orb("Halo", _halo_mat)
	light = OmniLight3D.new()
	light.name = "Light"
	light.light_color = color.lerp(second, 0.5) if two() else color
	light.omni_range = Tuning.f("cast_fx.light_range_m")
	light.shadow_enabled = false
	add_child(light)
	var spray_dir := d
	if quality == RecognitionResult.Quality.BACKFIRE:
		spray_dir = -d   # (it blows back on him)
	if two():
		sparks = _spray("Sparks", color, spray_dir, n / 2)
		sparks2 = _spray("Sparks2", second, spray_dir, n / 2)
	else:
		sparks = _spray("Sparks", color, spray_dir, n)
	for p: CPUParticles3D in [sparks, sparks2]:
		if p == null:
			continue
		if quality == RecognitionResult.Quality.CRUMBLE:
			# crumbs: they barely leave the wand and fall
			p.initial_velocity_min = 0.3
			p.initial_velocity_max = 1.1
			p.spread = 70.0
			p.gravity = Vector3(0, -7.0, 0)
			p.lifetime = 0.7
		elif quality == RecognitionResult.Quality.BACKFIRE:
			p.spread = 80.0
			p.initial_velocity_min = 2.0
			p.initial_velocity_max = 5.0
	if quality == RecognitionResult.Quality.BACKFIRE:
		_smoke()
	if perfect:
		var tm := TorusMesh.new()
		tm.inner_radius = 0.9
		tm.outer_radius = 1.0
		tm.rings = 32
		tm.ring_segments = 6
		_ring_mat = _mat(Color(1.0, 1.0, 1.0), 1.0)
		ring = MeshInstance3D.new()
		ring.name = "PerfectRing"
		ring.mesh = tm
		ring.material_override = _ring_mat
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		# the torus lies in its local xz plane: its y along the aim
		var up := d
		var side := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
		ring.basis = Basis(side, up, side.cross(up))
	_pose(0.0)


## A puff of dark smoke where a backfire went off (not additive: it darkens).
func _smoke() -> void:
	smoke = CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.one_shot = true
	smoke.explosiveness = 0.7
	smoke.amount = 14
	smoke.lifetime = 0.9
	smoke.local_coords = false
	smoke.direction = Vector3.UP
	smoke.spread = 60.0
	smoke.initial_velocity_min = 0.3
	smoke.initial_velocity_max = 0.8
	smoke.gravity = Vector3(0, 0.6, 0)
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 2.0
	var qm := QuadMesh.new()
	qm.size = Vector2(0.12, 0.12)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.vertex_color_use_as_albedo = true
	qm.material = pm
	smoke.mesh = qm
	var grad := Gradient.new()
	grad.set_color(0, Color(0.08, 0.07, 0.07, 0.75))
	grad.set_color(1, Color(0.12, 0.12, 0.13, 0.0))
	smoke.color_ramp = grad
	smoke.emitting = true
	add_child(smoke)


## The flash at age `a` (s): swells fast to its radius, then fades as it keeps growing a little.
func _pose(a: float) -> void:
	var life := maxf(0.05, Tuning.f("cast_fx.flash_s"))
	var u := clampf(a / life, 0.0, 1.0)
	var grow := clampf(u / 0.18, 0.0, 1.0)
	var r := radius * (0.35 + 0.65 * (1.0 - pow(1.0 - grow, 3.0))) * (1.0 + 0.25 * u)
	var fade := (1.0 - smoothstep(0.15, 1.0, u)) * _energy
	if quality == RecognitionResult.Quality.BACKFIRE:
		fade *= 0.6 + 0.4 * absf(sin(a * 47.0))   # (it sputters)
	halo.scale = Vector3.ONE * r * 1.25
	if two():
		# two orbs, one per school, turning round each other about the aim
		var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		# (apart, barely whitened, under a faint halo: two orbs adding into one white blob would hide the mixture)
		var off := side.rotated(axis, a * 9.0) * r * 0.62
		core.position = off
		core2.position = -off
		core.scale = Vector3.ONE * r * 0.36
		core2.scale = Vector3.ONE * r * 0.36
		_core2_mat.albedo_color = Color(second.lerp(Color.WHITE, 0.1), fade)
		_core_mat.albedo_color = Color(color.lerp(Color.WHITE, 0.1), fade)
	else:
		core.scale = Vector3.ONE * r * 0.55
		_core_mat.albedo_color = Color(color.lerp(Color.WHITE, 0.45), fade)
	var hc := color.lerp(second, 0.5) if two() else color
	_halo_mat.albedo_color = Color(hc, (0.12 if two() else 0.35) * fade)
	light.light_energy = Tuning.f("cast_fx.light_energy") * fade
	if ring != null:
		var ru := clampf(u / 0.6, 0.0, 1.0)
		ring.scale = Vector3.ONE * Tuning.f("cast_fx.perfect_ring_m") * (0.2 + 0.8 * (1.0 - pow(1.0 - ru, 2.0)))
		_ring_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0 - ru)


func _process(dt: float) -> void:
	age += dt
	if age >= Tuning.f("cast_fx.flash_s") + 0.5:
		queue_free()
		return
	_pose(age)
