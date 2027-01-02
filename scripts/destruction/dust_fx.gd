class_name DustFx
extends RefCounted
## The picture of breaking structure (docs/tech/destruction.md section 13, docs/style/effects_bar.md): the four beats of
## every break. Built on Fx (its soft dust quad and its voxel chips), with the few shapes Fx has no kind for:
##   - trickle: the creak's anticipation, a thin falling stream of dust from a block's joints (8-12 a second);
##   - curtain: the release, a flat sheet of dust from the gap a block leaves (not a ball);
##   - ring: the impact, a ground-hugging radial ring of dust lifting 0.3-0.8 m;
##   - cloud / plume: the burst's dust in the material's colour (never a white additive blob), held to
##     debris.dust_head_alpha so a collapse never hides a wizard's head for long;
##   - chips and specks: the material's chips flung from a blow; chunks too small to matter to play drawn as specks.
## Nothing is made headless or when Breakable.quiet (no Fx.current).

static var _mats := {}


static func _fx() -> Fx:
	if Breakable.quiet or Fx.current == null or not is_instance_valid(Fx.current) or Fx.current.headless:
		return null
	return Fx.current


static func _mat(kind: String) -> ParticleProcessMaterial:
	if _mats.has(kind):
		return _mats[kind]
	var pm := ParticleProcessMaterial.new()
	var grow := 2.0
	match kind:
		"trickle":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.direction = Vector3.DOWN
			pm.spread = 8.0
			pm.initial_velocity_min = 0.05
			pm.initial_velocity_max = 0.3
			pm.gravity = Vector3(0, -2.5, 0)
			pm.damping_min = 0.4
			pm.damping_max = 0.8
			grow = 1.6
		"curtain":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
			pm.direction = Vector3.DOWN
			pm.spread = 12.0
			pm.initial_velocity_min = 0.2
			pm.initial_velocity_max = 0.9
			pm.gravity = Vector3(0, -1.2, 0)
			pm.damping_min = 1.2
			pm.damping_max = 2.0
			grow = 2.6
		"ring":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
			pm.emission_ring_axis = Vector3.UP
			pm.emission_ring_height = 0.05
			pm.emission_ring_radius = 0.3
			pm.emission_ring_inner_radius = 0.1
			pm.direction = Vector3(1, 0.25, 0)
			pm.spread = 180.0
			pm.flatness = 0.85
			pm.initial_velocity_min = 1.2
			pm.initial_velocity_max = 3.0
			pm.gravity = Vector3(0, 0.25, 0)
			pm.damping_min = 1.6
			pm.damping_max = 2.4
			grow = 3.0
		"cloud":
			pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
			pm.emission_sphere_radius = 0.4
			pm.direction = Vector3.UP
			pm.spread = 70.0
			pm.initial_velocity_min = 0.3
			pm.initial_velocity_max = 1.4
			pm.gravity = Vector3(0, -0.15, 0)   # (it settles: dissipation sinks, never floats off)
			pm.damping_min = 1.0
			pm.damping_max = 1.6
			grow = 2.8
	pm.scale_min = 1.0
	pm.scale_max = 2.2
	var c := Curve.new()
	c.add_point(Vector2(0, 0.5))
	c.add_point(Vector2(1, grow))
	c.max_value = grow
	pm.scale_curve = Fx.particle_scale_curve(c)
	_mats[kind] = pm
	return pm


## One particle system of `kind` at `p` (its box `extent` for trickle and curtain, its ring radius for ring), `n`
## particles over `life` s in `col` fading out; one-shot (explosive) or a steady stream for `seconds`.
static func _emit(kind: String, p: Vector3, n: int, life: float, col: Color, extent := Vector3.ONE * 0.2, seconds := 0.0) -> GPUParticles3D:
	var fx := _fx()
	if fx == null or n <= 0:
		return null
	# (Ordan's courts are lit by lamps: this dust was drawn by its own colour alone, and stood pale over a broken floor for two seconds.)
	if Fx.lit_dust:
		col = Color(grit(col), col.a * Tuning.f("fx.dust_thin"))
		life = minf(life, Tuning.f("fx.dust_gone_s"))
	if fx.quality == "low":
		n = maxi(1, n / 3)
	var pm: ParticleProcessMaterial = _mat(kind).duplicate()
	if kind == "ring":
		pm.emission_ring_radius = extent.x
		pm.emission_ring_inner_radius = extent.x * 0.4
	elif kind == "cloud":
		pm.emission_sphere_radius = extent.x
	else:
		pm.emission_box_extents = extent
	var g := Gradient.new()
	g.set_color(0, Color(col.r, col.g, col.b, 0.0))
	g.add_point(0.12, col)
	g.set_color(g.get_point_count() - 1, Color(col.r, col.g, col.b, 0.0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	pm.color_ramp = gt
	var ps := GPUParticles3D.new()
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.amount = mini(n, 300)
	ps.lifetime = life
	ps.one_shot = true
	ps.explosiveness = 0.0 if seconds > 0.0 else 0.85
	if seconds > 0.0:
		ps.lifetime = maxf(life, seconds)
		ps.explosiveness = 0.0
	ps.process_material = pm
	ps.draw_pass_1 = Fx._draw_mesh("dust_lit" if Fx.lit_dust else "dust")
	ps.visibility_aabb = AABB(Vector3(-5, -5, -5), Vector3(10, 10, 10))
	fx.add_child(ps)
	ps.global_position = p
	ps.emitting = true
	fx.get_tree().create_timer(ps.lifetime + life + 0.5, false).timeout.connect(ps.queue_free)
	return ps


static func _dust_col(c: Color, a_max := 1.0) -> Color:
	return Color(c.r, c.g, c.b, minf(maxf(c.a, 0.15), a_max))


## The creak: dust trickling from under a block (its world box `box`) for `seconds`.
static func trickle(box: AABB, col: Color, seconds: float) -> void:
	var n := int(ceil(seconds * 12.0)) + 2
	var bottom := box.get_center() - Vector3(0, box.size.y * 0.5, 0)
	_emit("trickle", bottom, n, 0.9, _dust_col(col, 0.55), Vector3(box.size.x * 0.45, 0.02, box.size.z * 0.45), seconds)


## The release: a flat sheet of dust from the gap a block leaves.
static func curtain(box: AABB, col: Color) -> void:
	var n := clampi(int(box.size.x * box.size.z * 30.0) + 6, 6, 40)
	_emit("curtain", box.get_center(), n, 1.4, _dust_col(col, 0.5), box.size * 0.5)


## The impact: a ground-hugging ring of dust where something of `litres` landed.
static func ring(at: Vector3, col: Color, litres: float) -> void:
	var r := clampf(pow(litres / 1000.0, 0.33) * 0.6, 0.15, 0.9)
	var n := clampi(int(litres * 0.12) + 8, 8, 60)
	_emit("ring", Vector3(at.x, at.y + 0.05, at.z), n, 2.0, _dust_col(col, Tuning.f("debris.dust_head_alpha")), Vector3(r, r, r))


## A block's burst: its dust rising and settling, as much as its litres (plaster the most).
static func burst_cloud(at: Vector3, col: Color, litres: float, kind: String) -> void:
	var k := 2.5 if kind == "plaster" else (0.4 if kind in ["glass", "iron", "bronze"] else 1.0)
	var n := clampi(int(litres * 0.08 * k) + 6, 6, 80)
	_emit("cloud", at, n, 2.2, _dust_col(col, Tuning.f("debris.dust_head_alpha")), Vector3.ONE * clampf(pow(litres / 1000.0, 0.33) * 0.5, 0.15, 0.8))


## The colour of flying bits in Ordan's night courts: the light that picks out the wizards falls on them too, and the grey of a
## dark wall flew off it as white cubes.
static func grit(col: Color) -> Color:
	var k := Tuning.f("fx.dust_lit_dark") if Fx.lit_dust else 1.0
	return Color(col.r * k, col.g * k, col.b * k, col.a)


## A blow on a standing block: chips of the material flung from the contact (glints for marble and glass).
static func chips(at: Vector3, dir: Vector3, J: float, col: Color, kind: String) -> void:
	var fx := _fx()
	if fx == null:
		return
	var away := (-dir.normalized() + Vector3(0, 0.5, 0)).normalized() if dir.length() > 0.01 else Vector3.UP
	fx.burst("debris", at, int(clampf(J * 0.15, 3.0, 18.0)), away, 0.8 + J / 120.0, col if kind in ["glass", "ice"] else grit(col))
	if kind in ["marble", "glass", "ice"]:
		fx.burst("hidegleam", at, int(clampf(J * 0.05, 2.0, 8.0)), away, 1.0)


## A chunk too small to matter to play: specks of the material where it was, flung `dir`.
static func specks(at: Vector3, dir: Vector3, litres: float, col: Color, J: float) -> void:
	var fx := _fx()
	if fx == null:
		return
	fx.burst("debris", at, clampi(int(litres * 1.2) + 3, 3, 30), dir, clampf(0.7 + J / 100.0, 0.5, 2.0), grit(col))
