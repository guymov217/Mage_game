extends MeshInstance3D
## A fine purple filament, with travelling sparks only while it can
## trip. The inverse order illuminates the vapour from within instead.
const SMOKE := Color("482655")
const VIOLET := Color("ab72ff")
const GOLD := Color("ffcc42")
const WHITE := Color("fffad6")
var pen := ImmediateMesh.new()
var points := PackedVector3Array()
var spent := false
var cloud := false
var arc := false
var life := 0.0
var age := 0.0
var frame := -1


static func thread(parent: Node3D, path: PackedVector3Array, seconds: float, used: bool):
	if DisplayServer.get_name() == "headless":
		return null
	var fx := new()
	fx.points = path
	fx.spent = used
	fx.life = seconds
	parent.add_child(fx)
	return fx


static func flash(parent: Node3D, a: Vector3, b: Vector3, mist: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var fx := new()
	fx.arc = true
	fx.cloud = mist
	fx.points = PackedVector3Array([a, b])
	fx.life = 0.32 if mist else 0.21
	parent.add_child(fx)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	mesh = pen
	_process(0.0)


func _process(dt: float) -> void:
	age += dt
	if age >= life:
		queue_free()
		return
	var tick := int(age * 30.0)
	if frame == tick:
		return
	frame = tick
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if arc:
		_fork()
	else:
		_filament()
	pen.surface_end()


# Two crossed ribbons keep the strokes legible from the wand end and
# from across the arena. Transparent, depth-tested, no light or occluder.
func _stroke(a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var d := (b - a).normalized()
	if d.is_zero_approx():
		return
	var x := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized() * width
	pen.surface_set_color(Color(color, color.a * minf(1.0, (life - age) / 0.19)))
	for w: Vector3 in [x, d.cross(x)]:
		for v: Vector3 in [a - w, b - w, b + w, b + w, a + w, a - w]:
			pen.surface_add_vertex(v)


func _filament() -> void:
	var start := points[0]
	var length := 0.0
	for i in range(1, points.size()):
		var w := age * 5.0 + float(i) * 2.41
		var off := Vector3(sin(w), 0.65 * cos(w * 1.8), sin(w * 2.4)) * 0.045
		var finish := points[i] + (off if i < points.size() - 1 else Vector3.ZERO)
		_stroke(start, finish, 0.040, Color(SMOKE, 0.58))
		_stroke(start, finish, 0.010, Color(VIOLET, 0.62 if spent else 0.89))
		var run := start.distance_to(finish)
		var delta := fposmod(age * 4.8 - length, 1.14)
		if not spent and delta < run:
			var spark := start + start.direction_to(finish) * delta
			_stroke(spark - off, spark + off * 1.9, 0.017, GOLD)
			_stroke(spark + off * 1.9, spark + off + Vector3.UP * 0.092, 0.009, WHITE)
		length += run
		start = finish


func _fork() -> void:
	var a := points[0]
	var b := points[1]
	var tint := VIOLET if cloud else GOLD
	var prev := a
	for i in range(1, 8):
		var phase := floorf(float(frame) * 0.5) * 1.3 + i * 2.85
		var kink := Vector3(cos(phase), sin(phase * 1.4), cos(phase * 1.85))
		var tip := a.lerp(b, float(i) / 7.0)
		if i < 7:
			tip += kink * (0.095 if cloud else 0.047)
		_stroke(prev, tip, 0.031, Color(tint, 0.63))
		_stroke(prev, tip, 0.011, WHITE)
		if i % 2 == 1:
			var elbow := tip + kink * (0.22 if cloud else 0.11)
			var end := elbow + Vector3(kink.z, -absf(kink.y), kink.x) * (0.21 if cloud else 0.09)
			_stroke(tip, elbow, 0.014, tint)
			_stroke(elbow, end, 0.008, WHITE)
		prev = tip
