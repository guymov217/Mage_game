extends MeshInstance3D
## Depth-tested faceted water. A turning foam pinwheel drains down
## a violet throat. The inverse winds into a hanging globe, then breaks
## into a travelling wall of whitecaps at the physical wavefront.
const U := Vector3.UP
const DEEP := Color("251643")
const REEF := Color("173b79")
const POOL := Color("157eac")
const AQUA := Color("46cfdc")
const FOAM := Color("d6fbff")
const N := 36
const ROWS := 14
const SUN := Vector3(-0.65, 0.59, -0.48)
var pen := ImmediateMesh.new()
var frame := -1
var phase := ""
var bounds := PackedFloat32Array()
var alpha := 1.0
var surface := PackedVector3Array()
var tones := PackedFloat32Array()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = mat
	mesh = pen
	surface.resize(N * (ROWS + 1))
	tones.resize(surface.size())


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	pen.surface_set_color(Color(tint, alpha * tint.a))
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(c, b, d, tint)


func _dir(x: float) -> Vector3:
	return Vector3(cos(x), 0.0, sin(x))


# Sample once at first contact so a wave cannot visually flood the far
# side of cover. Gameplay checks the actual feet and current cover live.
func trim(slide, radius: float, step: float) -> void:
	var origin := global_position + U * step
	for i in N:
		var hit: Dictionary = slide._ray(origin, origin + _dir(i * TAU / N) * radius)
		bounds.append(radius if hit.is_empty() else origin.distance_to(hit.position))


func _extent(angle: float, r: float) -> float:
	if bounds.is_empty():
		return r
	var i := posmod(roundi(angle * N / TAU), N)
	return minf(r, bounds[i])


# Loose spray uses tiny cut cubes, consistent with the physical pieces.
func _bead(at: Vector3, r: float, tint: Color) -> void:
	var a := at + Vector3(-r, r, -r)
	var b := at + Vector3(r, r, -r)
	var c := at + Vector3(-r, r, r)
	var d := at + Vector3(r, r, r)
	var fall := U * r * 2.35
	_strip(a, b, c, d, tint)
	_strip(a, c, a - fall, c - fall, AQUA)
	_strip(b, d, b - fall, d - fall, POOL)
	_strip(a, b, a - fall, b - fall, POOL)
	_strip(c, d, c - fall, d - fall, tint.lerp(AQUA, 0.54))


func paint(drop: bool, stage: String, t: float, r: float, height: float, cfg: Dictionary) -> void:
	var tick := int(t * 36.0)
	if phase == stage and tick == frame:
		return
	frame = tick
	phase = stage
	alpha = clampf((float(cfg.life_s) - t) / 0.26, 0.0, 1.0) if stage == "field" else 1.0
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	if stage != "field":
		_marker(t, height, clampf(t / float(cfg.drop_s), 0.0, 1.0))
	elif drop:
		_sheet(t, maxf(0.04, r), true, clampf((1.22 - t / float(cfg.front_s)) * 3.6, 0.0, 1.0))
	else:
		_sheet(t, r, false, 1.0)
	pen.surface_end()


func _marker(t: float, height: float, fill: float) -> void:
	var belly := 0.21 + 0.21 * fill
	var centre := U * (height + (0.035 * sin(t * 21.0) if phase == "mark" else 0.0))
	for band in range(-3, 3):
		var lo := float(band) * PI / 6.0
		var hi := float(band + 1) * PI / 6.0
		for i in 12:
			var theta := float(i) * TAU / 12.0 + t * 1.7
			var left := _dir(theta)
			var right := _dir(theta + TAU / 12.0)
			var a := centre + U * sin(lo) * belly * 1.14
			var b := centre + U * sin(hi) * belly * 1.14
			var water := DEEP.lerp(AQUA, (float(band) + 3.0) / 5.0)
			if band > 0 and i % 4 == 0:
				water = FOAM
			_strip(a + left * cos(lo) * belly, a + right * cos(lo) * belly,
				b + left * cos(hi) * belly, b + right * cos(hi) * belly, Color(water, 0.90))
	# Water funnels upwards into the suspended mass as the floor
	# chevrons close in. Their tips point at the fixed landing site.
	for i in 8:
		var d := _dir(i * TAU / 8.0)
		var side := d.cross(U)
		var toe := d * (0.24 + (1.0 - fill) * 0.49) + U * 0.046
		_tri(U * 0.03, toe - side * 0.16, toe + side * 0.16, Color(DEEP, 0.85))
		_strip(toe, toe + d * 0.10, toe + d * 0.26 - side * 0.13, toe + d * 0.29 - side * 0.10, FOAM)
		_strip(toe, toe + d * 0.14, toe + d * 0.26 + side * 0.13, toe + d * 0.34 + side * 0.09, AQUA)
		var k := fposmod(t * 1.8 + i * 0.382, 1.0)
		_bead(U * height * k + d * (0.13 + 0.47 * (1.0 - k)), 0.025 + 0.026 * k, FOAM)


# Build ridges into the water itself. In the eddy the inner rows rotate
# farther than the rim. In a breaker the high row rides the physical front.
func _sheet(t: float, r: float, drop: bool, crest: float) -> void:
	var gain := minf(1.0, r * 2.1)
	for row in range(ROWS + 1):
		var u := float(row) / ROWS
		var bend := 0.10 * sin(5.0 * u + t * 4.2) if drop else 2.45 * t - 4.5 * u + 0.16 * sin(t * 5.0 - u * 6.0)
		var lift := (1.0 - smoothstep(0.67, 1.0, u)) * smoothstep(0.0, 0.29, u)
		var roll := maxf(0.0, 1.0 - absf(u - 0.87) * 5.8)
		var outer := u * u * u
		for i in N:
			var k := row * N + i
			var a := float(i) * TAU / N
			var phi := a + bend
			var surge := sin(a * 7.0 - u * 9.3 + t * 3.2)
			var chop := cos(a * 11.0 + u * 16.0 - t * 5.0)
			var ribs := 0.5 + 0.5 * cos(a * 3.0 + 0.32 * sin(a * 5.0 - t * 3.7 + u * 8.0))
			var ridge := ribs * ribs * ribs * ribs
			# Leave a ragged wet edge. Isolated tips and flecks mark the
			# outer contact radius. No crest extends beneath the far wall.
			var lip := 0.94 + 0.035 * surge + 0.025 * chop
			var reach := _extent(phi, r) * u * lerpf(1.0, lip, outer)
			var h := 0.028 + (0.024 + 0.013 * chop + 0.008 * surge) * u
			if drop:
				h += (0.011 + 0.009 * surge) * (1.0 - outer)
				h += crest * (roll * (0.28 + 0.09 * surge + 0.075 * chop) + 0.045 * ridge)
				tones[k] = 0.16 + 0.15 * surge + 0.12 * chop + crest * (0.55 * roll + 0.13 * ridge)
			else:
				h += lift * (0.082 + 0.032 * chop + 0.028 * surge + ridge * (0.23 + 0.08 * surge))
				h += 0.07 * ridge * u
				tones[k] = 0.12 + 0.14 * chop + 0.09 * surge + ridge * 0.54 + 0.1 * lift
			surface[k] = _dir(phi) * reach + U * (0.015 + (h - 0.015) * gain)
	_shade(drop, crest)
	if drop:
		_spray(t, r, crest)
	else:
		_streams(t, r)


# Hand-lit facets follow the instantaneous slope. A dark well under
# aquamarine ridges remains legible in torchlight and in bright courts.
func _shade(drop: bool, crest: float) -> void:
	for j in range(ROWS):
		var u := float(j) / ROWS
		for i in N:
			var k := j * N + i
			var n := j * N + (i + 1) % N
			var a := surface[k]
			var b := surface[n]
			var c := surface[k + N]
			var d := surface[n + N]
			var normal := (d - a).cross(b - c).normalized()
			var light := absf(normal.dot(SUN))
			var value := (tones[k] + tones[n + N]) * 0.5 + (light - 0.53) * 0.58
			var tint := REEF.lerp(POOL, clampf(value * 1.95, 0.0, 1.0))
			tint = tint.lerp(AQUA, clampf((value - 0.46) * 1.68, 0.0, 1.0))
			if not drop and u < 0.30:
				tint = DEEP.lerp(tint, smoothstep(0.03, 0.32, u) * 0.86)
			var opacity := (0.50 + 0.35 * crest if drop else 0.93) * (1.0 - 0.59 * u * u * u)
			_tri(a, b, c, Color(tint, opacity))
			_tri(c, b, d, Color(tint.lerp(REEF, 0.12), opacity))
			if j == ROWS - 1:
				_strip(c, d, c.slide(U) + U * 0.014, d.slide(U) + U * 0.014, Color(POOL, 0.39))
				if (i * 7) % 11 < 6:
					_froth(c, d, 0.017, AQUA)
			elif drop and j == ROWS - 3 and crest > 0.0 and (i * 5) % 13 > 3:
				_froth(c, d, 0.035 * crest, FOAM if i % 3 != 0 else AQUA)


# Broken, tapered scales of foam. A small lit face catches the eye
# from low player cameras even when the crest is edge-on.
func _froth(a: Vector3, b: Vector3, w: float, tint: Color) -> void:
	var side := (b - a).cross(U).normalized() * w
	var p := a.lerp(b, 0.09) + U * 0.012
	var q := a.lerp(b, 0.87) + U * 0.012
	var top := p.lerp(q, 0.37) + U * w
	_tri(p, top, q + side * 0.36, tint)
	_tri(top, p - side, q, AQUA)
	_tri(top, p + side, q, tint)


func _streams(t: float, r: float) -> void:
	var gain := minf(1.0, r)
	for arm in 3:
		var side := arm * 12
		for j in range(2, ROWS):
			var a := surface[j * N + side]
			var b := surface[(j + 1) * N + side]
			var fizz := 0.5 + 0.5 * sin(j * 2.25 + t * 7.5 + arm * 2.1)
			if fizz > 0.16:
				_froth(a, b, (0.019 + 0.032 * fizz) * gain, FOAM if fizz > 0.48 else AQUA)
			if j % 2 == 0:
				var next := (side + 2) % N
				_froth(surface[j * N + next], surface[(j + 1) * N + next], 0.018 * gain, AQUA)
		# Individual clumps ride inwards, rising and falling with the
		# lip. Pieces fall into the violet eye instead of orbiting forever.
		for i in 12:
			var life := fposmod(t * (0.83 + 0.12 * (i % 3)) + i * 0.618 + arm * 0.27, 1.0)
			var u := (1.0 - life) * (ROWS - 2) + 1.0
			var j := floori(u)
			var a := surface[j * N + side]
			var b := surface[(j + 1) * N + side]
			var at := a.lerp(b, u - j)
			var hop := 4.0 * life * (1.0 - life)
			var drift := at.slide(U).normalized().cross(U) * sin(i * 8.1) * 0.22
			at += (drift + U * (0.29 + 0.20 * cos(i * 2.31))) * hop * gain
			_bead(at, (0.012 + 0.019 * hop) * gain, FOAM if i % 3 != 0 else AQUA)


func _spray(t: float, r: float, crest: float) -> void:
	for i in N:
		var a := surface[(ROWS - 2) * N + i]
		var b := surface[ROWS * N + i]
		var cycle := fposmod(i * 0.61 + t * 1.5, 1.0)
		if crest > 0.0:
			var hop := 4.0 * cycle * (1.0 - cycle)
			var top := a.lerp(b, cycle) + U * (0.10 + 0.28 * absf(sin(i * 4.1))) * hop * crest
			_bead(top, (0.018 + 0.019 * hop) * crest, FOAM)
			if i % 3 == 0:
				var side := a.slide(U).normalized().cross(U) * 0.075
				_tri(a - side, a + side, a.lerp(top, 0.78), Color(AQUA, 0.71))
		var tip := surface[(4 + i % 7) * N + i]
		var tail := surface[(3 + i % 7) * N + i]
		if i % 3 == 0:
			_froth(tail, tip, 0.022 * minf(1.0, r), Color(AQUA, 0.64))
