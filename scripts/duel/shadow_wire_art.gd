extends MeshInstance3D
## Charged barbs travel over a single cord. When the trip is spent the
## thinner violet conductor remains for a fresh cast. One surface per cue.
const SMOKE := Color("31193e")
const INK := Color("491584")
const CROWN := Color("6113bf")
const THREAD := Color("ba8fe8")
const VIOLET := Color("ab72ff")
const GOLD := Color("ffcc42")
const WHITE := Color("fffad6")
var pen := ImmediateMesh.new()
var points := PackedVector3Array()
var spent := false:
	set(value):
		if value != spent:
			spent = value
			frame = -1
var reduced := false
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
	var court := get_parent() as Courtyard
	if court != null and is_instance_valid(court.hud):
		reduced = court.hud.reduce_motion
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Only the local impact bloom sorts above the transparent steam.
	# It never draws the target or bypasses depth testing against walls.
	if cloud:
		mat.render_priority = 1
	material_override = mat
	mesh = pen
	_process(0.0)


func _process(dt: float) -> void:
	age += dt
	if age >= life:
		queue_free()
		return
	var tick := int(age * 30.0)
	if frame == tick or (frame >= 0 and (reduced or spent) and life - age > 0.19):
		return
	frame = tick
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if cloud:
		_bloom()
	elif arc:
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
	var length := 0.0
	var marked := false
	var phase := 0.48 if reduced else age * 2.6 + 0.48
	for i in range(1, points.size()):
		var start := points[i-1]
		var finish := points[i]
		var run := start.distance_to(finish)
		if run < 0.00001:
			continue
		if spent:
			_stroke(start, finish, 0.031, Color(SMOKE, 0.65))
			_stroke(start, finish, 0.013, Color(THREAD, 0.77))
			continue
		_stroke(start, finish, 0.046, Color(SMOKE, 0.80))
		_stroke(start, finish, 0.022, VIOLET)
		# Two strokes per spark as before. A swept-back gold arrow has
		# a silhouette across the path and when seen along its axis.
		var delta := fposmod(phase - length, 1.14)
		if not marked and i == points.size() - 1 and delta >= run:
			delta = run * 0.65
		if delta < run:
			var axis := (finish - start) / run
			var side := axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
			var lift := side.cross(axis)
			var tip := start + axis * delta
			var scale_k := lerpf(0.60, 1.0, minf(1.0, length + delta))
			var tail := tip - axis * minf(0.162 * scale_k, length + delta)
			_stroke(tail + (lift * 0.143 + side * 0.085) * scale_k, tip, 0.028, GOLD)
			_stroke(tip, tail + (side * 0.085 - lift * 0.143) * scale_k, 0.021, WHITE)
			marked = true
		length += run


func _petal(a: Vector3, b: Vector3, rim: Color) -> void:
	var high := rim == CROWN
	_stroke(a, b, 0.068 if high else 0.055, Color(rim, 0.96 if high else 0.86))
	_stroke(a, b, 0.016 if high else 0.019, WHITE)


# The reverse cast also calls flash on a direct stumble. Root both at
# the actual impact, leaning into the discharge without painting the
# hidden torso. Four short branches open once over the original lifetime.
func _bloom() -> void:
	var a := points[0]
	var jump := points[1] - a
	var lean := jump.slide(Vector3.UP).limit_length(0.22)
	var across := Vector3.RIGHT if lean.is_zero_approx() else lean.cross(Vector3.UP).normalized()
	var depth := across.cross(Vector3.UP)
	var k := clampf(0.49 + jump.length(), 0.56, 1.0)
	if not reduced:
		k *= lerpf(0.70, 1.0, smoothstep(0.0, 0.12, age))
	var upper := a + (Vector3.UP * 0.62 + lean) * k
	var first := a.lerp(upper, 0.29) + across * (0.060 * k)
	var last := a.lerp(upper, 0.61) - across * (0.094 * k)
	_petal(a, first, INK)
	_petal(first, last, INK)
	_petal(last, upper, INK)
	for i in 4:
		var branch := first if i < 2 else last
		var out := (across if i < 2 else depth) * (1.0 if i % 2 == 0 else -1.0)
		var elbow := branch + (out * 0.21 + Vector3.UP * 0.038) * k
		var tip := elbow + (out * 0.087 + Vector3.UP * (0.19 if i % 2 == 0 else 0.12)) * k
		# Lift the two hooks free of the gold debris at the base. A
		# direct stumble (4.5 cm from contact) keeps its compact flash.
		if i >= 2 and jump.length_squared() > 0.01:
			elbow = a + (out * 0.432 + Vector3.UP * 0.556 - across * 0.084) * k
			tip = a + (out * 0.204 + Vector3.UP * 0.686 - across * 0.084) * k
			_petal(branch, elbow, CROWN)
			_petal(elbow, tip, CROWN)
		else:
			_petal(branch, elbow, INK)
			_petal(elbow, tip, VIOLET)


func _fork() -> void:
	var a := points[0]
	var b := points[1]
	var prev := a
	for i in range(1, 8):
		var phase := (0.0 if reduced else age * 5.0) + i * 2.85
		var kink := Vector3(cos(phase), sin(phase * 1.4), cos(phase * 1.85))
		var tip := a.lerp(b, float(i) / 7.0)
		if i < 7:
			tip += kink * 0.047
		_stroke(prev, tip, 0.031, Color(GOLD, 0.63))
		_stroke(prev, tip, 0.011, WHITE)
		if i % 2 == 1:
			var elbow := tip + kink * 0.11
			var end := elbow + Vector3(kink.z, -absf(kink.y), kink.x) * 0.09
			_stroke(tip, elbow, 0.014, GOLD)
			_stroke(elbow, end, 0.008, WHITE)
		prev = tip
