extends "res://scripts/duel/school_impact.gd"
## A paper wizard planted at the exact false reading. The front winks
## at the observer. A gold brooch catches the light on either side.
## One depth-tested surface, no body, fake projectile, light or UI.
const PLUM := Color("492671d1")
const IRIS := Color("9066ffcf")
const EDGE := Color("ffd5ff")
const GOLD := Color("ffca57")
const INK := Color("261d50")
var reduced := false


func place(point: Vector3, toward: Vector3, seconds: float, calm: bool) -> void:
	set_process(false)
	top_level = true
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	var forward := toward.slide(U).normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	global_transform = Transform3D(Basis(forward.cross(U), U, -forward), point)
	life = seconds
	reduced = calm
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	mesh = pen
	track(seconds)


# The lab's clock owns both the observation and the image. No independent
# timer running through pause, no tail after cleansing or a round change.
func track(remaining: float) -> void:
	var elapsed := clampf(life - remaining, 0.0, life)
	var tick := floori(24.0 * elapsed)
	if frame == tick or (reduced and frame >= 0):
		return
	frame = tick
	render(elapsed / maxf(0.001, life))


# The coat is translucent. A symmetric four-point star stays legible
# from either side without flipping an inscription as the view turns.
func _brooch(outward: Vector3, depth: float) -> void:
	var p := outward * depth
	var field := p + outward * 0.008
	var jewel := p + outward * 0.017
	for s: float in [-1.0,1.0]:
		var tip := X * s
		_tri(p + U*0.163, p + tip*0.133, p - U*0.163, GOLD)
		_tri(field + U*0.129, field + tip*0.103, field - U*0.129, INK)
		for v: float in [-1.0,1.0]:
			var notch := jewel + tip*0.022 + U*(0.026*v)
			_tri(jewel, notch, jewel + U*(0.096*v), EDGE)
			_tri(jewel, notch, jewel + tip*0.076, Color("86f7ff"))
	_facet(jewel + outward*0.008,Vector3(0.024,0.032,0.019),Color.WHITE)


func render(t: float) -> void:
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES, material)
	stroke_count = 0
	glow = EDGE
	var u := 0.32 if reduced else t
	var wave := sin(2.0 * TAU * u)
	var head := U * 0.365 + X * (0.028 * wave)
	var neck := head - U * 0.165
	var hem := -U * 0.805
	# Tailcoat with a split hem. The left hand poses on the hip and
	# the right hand waves an empty glove, well away from the face.
	for s: float in [-1.0, 1.0]:
		var shoulder := neck + X * (0.225 * s) - U * 0.054
		var waist := X * (0.17 * s) - U * 0.195
		var foot := hem + X * (0.345 * s) + Z * 0.056 - U * (wave * 0.033 * s)
		var lining := O - U * 0.19 - Z * 0.123
		var toe := foot * 0.79 - U * 0.301
		_tri(neck, shoulder, lining, IRIS)
		_tri(shoulder, waist, lining, PLUM)
		_tri(waist, foot, lining, IRIS)
		_tri(foot, hem + U * 0.128, lining, PLUM)
		_line(neck, shoulder, 0.026, EDGE)
		_line(shoulder, waist, 0.024, EDGE)
		_line(waist, foot, 0.025, EDGE)
		_line(foot, hem + U * 0.128, 0.031, GOLD)
		_line(waist, lining, 0.041, GOLD)
		_facet(toe, Vector3(0.087, 0.061, 0.144), INK)
		_blade(toe - Z * 0.108, U * 0.09 - Z * 0.057, X * 0.04, GOLD)
		var elbow := shoulder + Vector3(0.16 * s, -0.22, 0)
		var hand := waist - Z * 0.111 if s < 0 else elbow + Vector3(0.129 + wave * 0.062, 0.245, -0.086)
		_line(shoulder, elbow, 0.122, IRIS)
		_line(elbow, hand, 0.111, PLUM)
		_facet(hand.lerp(elbow, 0.28), Vector3(0.098, 0.071, 0.074), GOLD)
		_facet(hand, Vector3(0.063, 0.09, 0.057), EDGE)
		if s > 0:
			_facet(hand - X * 0.045, Vector3(0.039, 0.041, 0.049), EDGE)
	_brooch(-Z,0.134)
	_brooch(Z,0.038)
	_facet(head, Vector3(0.175, 0.202, 0.16), INK)
	_facet(head + Vector3(-0.062, 0.0, -0.132), Vector3(0.029, 0.045, 0.025), GOLD)
	_line(head + Vector3(0.025, 0.0, -0.158), head + Vector3(0.108, 0.025, -0.122), 0.027, EDGE)
	_arc(head - Z * 0.14 - U * 0.046, X * 0.062, U * 0.035, PI, PI, 0.018, EDGE, 6)
	# Tilted hat and a loose bell on the folded tip.
	var brim := head + U * 0.117
	var bend := brim + Vector3(0.077, 0.344, 0)
	var tip := bend + Vector3(0.22, -0.072 + wave * 0.07, 0)
	for i in 8:
		var a := _rad(i * PI / 4.0) + U * (0.125 * cos(i * PI / 4.0))
		var b := _rad((i + 1) * PI / 4.0) + U * (0.125 * cos((i + 1) * PI / 4.0))
		_tri(brim, brim + a * 0.345, brim + b * 0.345, PLUM)
		_tri(bend, brim + a * 0.21, brim + b * 0.21, IRIS if i % 2 else PLUM)
		_line(brim + a * 0.345, brim + b * 0.345, 0.026, GOLD)
	_tri(bend - U * 0.132 - X * 0.055, bend, tip, IRIS)
	_line(bend, tip, 0.019, EDGE)
	_facet(tip - U * 0.05, Vector3(0.057, 0.074, 0.057), GOLD)
	pen.surface_end()
