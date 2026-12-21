extends Node3D
## A local lab Bolt waiting at the wand. Each school has a faceted seal and
## its actual gesture. The subject is larger and the payload sits to its right.
## At most two draw calls, with one immutable mesh per school shared across casts.

static var _seals := {}
static var _paint: StandardMaterial3D
var diameter := 0.0
var reach := 0.0
var subject: MeshInstance3D
var payload: MeshInstance3D


func configure(spec: SpellSpec) -> void:
	diameter = VfxData.at("vfx.size.orb_m", clampi(spec.size_class, 0, 2)) * pow(spec.charge, Tuning.f("spell.charge_radius_exp"))
	reach = VfxData.f("vfx.orb.reach_m") + diameter * 0.5
	subject = _seal(spec.subject)
	if not spec.payload.is_empty():
		payload = _seal(spec.payload)
		payload.scale = Vector3.ONE * 0.75
		subject.position.x = -0.58
		payload.position = Vector3(1.17, 0.24, -0.21)


func follow(tip: Vector3, target: Vector3, camera: Basis, elapsed: float, left: float) -> void:
	# Keep both marks upright and readable even when aiming at the ground.
	var at := tip + tip.direction_to(target) * reach
	var hz: Array = VfxData.arr("vfx.orb.pulse_hz")
	var rate := float(hz[1] if left <= VfxData.f("vfx.orb.fuse_last_s") else hz[0])
	var pulse := 1.0 + 0.07 * sin(TAU * rate * elapsed)
	var radius := 0.5 * diameter * pulse * lerpf(0.3, 1.0, smoothstep(0.0, 0.12, elapsed))
	global_transform = Transform3D(camera.orthonormalized().scaled(Vector3.ONE * radius), at)


func _seal(id: String) -> MeshInstance3D:
	if not _seals.has(id):
		_seals[id] = _make_seal(id)
	var seal := MeshInstance3D.new()
	seal.name = id
	seal.mesh = _seals[id]
	seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(seal)
	return seal


static func _triangle(pen: ImmediateMesh, a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	pen.surface_set_color(tint)
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


static func _make_seal(id: String) -> ImmediateMesh:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_paint.vertex_color_use_as_albedo = true
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
	var school := Grammar.school(id)
	var ink := Color.html(school.color).lightened(0.15)
	var pen := ImmediateMesh.new()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _paint)
	var points := 8
	match id:
		"lightning", "blades", "metal", "beasts", "chaos":
			points = 6
		"gravity", "time", "space", "size", "alchemy":
			points = 4
		"life", "nature", "necromancy", "animation", "blood":
			points = 5
	for i in points * 2:
		var a := Vector3.UP.rotated(Vector3.BACK, i * PI / points)
		var b := Vector3.UP.rotated(Vector3.BACK, (i + 1) * PI / points)
		var outer_a := a * (1.26 if i % 2 == 0 else 0.90)
		var outer_b := b * (0.90 if i % 2 == 0 else 1.26)
		_triangle(pen, a * 0.83, b * 0.83, Vector3.FORWARD * 0.27, ink.darkened(0.80))
		_triangle(pen, a * 0.83, b * 0.83, outer_a, ink)
		_triangle(pen, outer_a, outer_b, b * 0.83, ink.lightened(0.36) if i % 2 else ink)
		_triangle(pen, outer_a, outer_b, Vector3.FORWARD * 1.1, ink.darkened(0.54))
	# Screen y points down, whereas the camera's local y points up.
	var path := GlyphShapes.build(school.symbol)
	var bounds := Rect2(path[0], Vector2.ZERO)
	for p in path:
		bounds = bounds.expand(p)
	var scale_xy := Vector2(1, -1) * (1.25 / maxf(bounds.size.x, bounds.size.y))
	var last := Vector3.ZERO
	for i in path.size():
		var p := (path[i] - bounds.get_center()) * scale_xy
		var here := Vector3(p.x, p.y, 0.06)
		if i > 0 and not here.is_equal_approx(last):
			var side := Vector3.BACK.cross(here - last).normalized() * 0.061
			var color := ink.lightened(0.36)
			_triangle(pen, last + side, last - side, here + side, color)
			_triangle(pen, last - side, here - side, here + side, color)
		last = here
	pen.surface_end()
	return pen
