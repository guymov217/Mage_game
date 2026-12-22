extends MeshInstance3D
## One depth-tested surface. The fork rings against the chosen wall.
## A faceted amber dome holds a moving waist-high band of pressure.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const N := 32
const DARK := Color("4a2043")
const BRASS := Color("aa5123")
const HONEY := Color("f99730")
const SUN := Color("ffdf72")
const FOAM := Color("defff4")
const MINT := Color("4cfbe1")
const BLUE := Color("2775af")
var pen := ImmediateMesh.new()
var phase := ""
var frame := -1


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


func _begin(key: String, tick: int) -> bool:
	if key == phase and tick == frame:
		return false
	phase = key
	frame = tick
	pen.clear_surfaces()
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	return true


func _tri(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	pen.surface_set_color(tint)
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _strip(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tint: Color) -> void:
	_tri(a, b, c, tint)
	_tri(c, b, d, tint)


func _spar(a: Vector3, b: Vector3, w: float, tint: Color) -> void:
	var d := a.direction_to(b)
	var x := d.cross(U if absf(d.y) < 0.94 else X).normalized() * w
	var y := d.cross(x)
	_strip(a - x - y, a + x - y, b - x - y, b + x - y, tint.darkened(0.31))
	_strip(a - x + y, a + x + y, b - x + y, b + x + y, tint)
	_strip(a - x - y, a - x + y, b - x - y, b - x + y, tint)
	_strip(a + x - y, a + x + y, b + x - y, b + x + y, tint.darkened(0.15))
	_strip(b - x - y, b - x + y, b + x - y, b + x + y, tint.lightened(0.15))


func _grain(p: Vector3, r: float, tint: Color) -> void:
	_spar(p - U * r, p + U * r, r, tint)


func _hourglass(c: Vector3, r: float, t: float) -> void:
	for i in 8:
		var left := X.rotated(U, t + i * TAU / 8.0) * r
		var right := X.rotated(U, t + (i + 1) * TAU / 8.0) * r
		for sign_y: float in [-1.0, 1.0]:
			var cap := c + U * sign_y * r * 1.3
			_spar(cap + left, cap + right, 0.11 * r, HONEY if i % 2 == 0 else BRASS)
			_strip(cap + left * 0.86, cap + right * 0.86, c + left * 0.12, c + right * 0.12,
				Color(SUN if i % 3 == 0 else HONEY, 0.36))
			var sand := 0.56 + 0.27 * sign_y * sin(t * 3.2)
			_tri(c, cap + left * sand, cap + right * sand, SUN)
		if i % 2 == 0:
			_spar(c + left - U * r * 1.31, c + left + U * r * 1.31, 0.055 * r, FOAM)
	var pos := c + U * (0.5 - fposmod(t * 2.7, 1.0)) * r
	_grain(pos, r * 0.15, FOAM)


# Three compressed fronts with a faceted, split tail. The return is
# amber, and the smaller clock capsule has a suspended sand core.
func packet(at: Vector3, dir: Vector3, t: float, shell: bool, back: bool) -> void:
	if not _begin("back" if back else "out", floori(t * 100.0)):
		return
	var side := dir.cross(U if absf(dir.y) < 0.94 else X).normalized()
	var up := side.cross(dir)
	var hot := SUN if shell or back else MINT
	var edge := HONEY if shell or back else BLUE
	if shell:
		_hourglass(at, 0.122, t * 5.0)
	else:
		_spar(at - dir * 0.40, at + dir * 0.09, 0.048, FOAM)
	for j in 3:
		var c := at - dir * (0.06 + j * 0.175)
		var r := 0.16 + j * 0.095 + 0.024 * sin(t * 13.0 + j)
		for i in 14:
			var a := float(i) * TAU / 14.0 + t * 4.0
			var b := a + TAU / 14.0
			var x := (side * cos(a) + up * sin(a)) * r
			var y := (side * cos(b) + up * sin(b)) * r
			var tail := -dir * (0.09 + 0.028 * cos(3.0 * a))
			_strip(c + x * 0.78, c + y * 0.78, c + x, c + y, FOAM if i % 4 == 0 else hot)
			_strip(c + x, c + y, c + x * 1.12 + tail, c + y * 1.12 + tail, Color(edge, 0.70))
			if j == 2 and i % 3 == 0:
				_tri(c + x, c + y, c + x * 0.70 - dir * 0.47, Color(hot, 0.60))
	pen.surface_end()


# The fork's prongs face into the room, and its two trains of ticks
# race towards each other over the one-second delay.
func fork(at: Vector3, dir: Vector3, progress: float) -> void:
	if not _begin("wall", floori(progress * 36.0)):
		return
	var side := dir.cross(U)
	var home := at + dir * 0.20
	var c := home + U * 0.10
	_hourglass(c, 0.18, progress * PI)
	_spar(home - U * 0.77, home - U * 0.38, 0.067, BRASS)
	for s: float in [-1.0, 1.0]:
		var heel := home + side * s * 0.36 - U * 0.28
		var tip := heel + U * 0.95 + side * s * (0.075 * sin(progress * 24.0)) + dir * 0.08
		_spar(home - U * 0.39, heel, 0.06, HONEY)
		_spar(heel, tip, 0.055, SUN)
		_spar(tip, tip + U * 0.12, 0.08, MINT)
		for i in 10:
			var u := i / 10.0
			var a := c + side * s * (0.48 + 0.048 * sin(u * PI)) + U * (u - 0.5) * 1.12
			_spar(a, a + side * s * (0.067 + 0.067 * (i % 3)), 0.016, FOAM if u < progress else BRASS)
		var p := c + side * s * 0.32 + dir * (0.1 + progress * 0.33)
		_tri(c, p, p + U * (0.12 + 0.18 * progress), Color(SUN, 0.53))
	pen.surface_end()


func bubble(at: Vector3, r: float, t: float, fast: bool, limits: PackedFloat32Array, cfg: Dictionary) -> void:
	if not _begin("rim" if fast else "inside", floori(t * (85.0 if fast else 36.0))):
		return
	var dome := float(cfg.dome_m)
	var life := clampf(1.0 - r / float(cfg.outer_m), 0.0, 1.0)
	if not fast:
		_hourglass(at, 0.31, t * 2.0)
	else:
		# The clock cracks in place while the wave escapes. This
		# afterimage is visible even in a completely enclosed alcove.
		var k := clampf((r - dome) / (float(cfg.outer_m) - dome), 0.0, 1.0)
		for j in 8:
			var way := X.rotated(U, t + j * TAU / 8.0)
			var tip := at + way * (0.13 + k * 0.24) + U * (0.32 - k * 0.37) * (-1.0 if j % 2 == 0 else 1.0)
			_tri(at + way * 0.11, tip, tip + way.cross(U) * 0.11, Color(SUN if j % 2 == 0 else HONEY, 1.0 - k))
	for i in N:
		var j := (i + 1) % N
		var a := i * TAU / N
		var x := X.rotated(U, a)
		var y := X.rotated(U, a + TAU / N)
		if not fast:
			_facet(at, x, y, limits[i], limits[j], dome, a, t, i)
		if r > 0.001 and r <= limits[i] and r <= limits[j]:
			_front(at, x, y, r, a, t, fast, i)
		if i % 2 == 0 and not fast:
			var k := fposmod(t + i * 0.313, 1.0)
			var p := at + x * minf(limits[i], dome * 0.71) + U * (0.86 - k) * dome
			_grain(p, 0.044 * life, SUN)
	pen.surface_end()


func _facet(at: Vector3, x: Vector3, y: Vector3, end_a: float, end_b: float,
		dome: float, a: float, t: float, i: int) -> void:
	var cap := U * dome
	var u := x * minf(end_a, dome)
	var v := y * minf(end_b, dome)
	var p := at + u * 0.91 - cap * 0.42
	var q := at + v * 0.91 - cap * 0.42
	var glass := HONEY if i % 2 == 0 else BRASS
	for band in 5:
		var angle := float(band) * PI / 8.0
		var next := at + u * cos(angle) + cap * sin(angle)
		var edge := at + v * cos(angle) + cap * sin(angle)
		var glimmer := 0.09 + 0.075 * sin(a * 3.0 - t * 4.0 + band)
		_tri(p, q, next, Color(glass, glimmer))
		_tri(next, q, edge, Color(SUN, glimmer * 0.52))
		if i % 8 == 0:
			_spar(p, next, 0.021, Color(HONEY, 0.69))
		p = next
		q = edge
	var tick := at + u * 0.91 - cap * 0.41
	_spar(tick, tick - x * (0.24 if i % 4 == 0 else 0.10), 0.022, HONEY if i % 4 != 0 else SUN)


func _front(at: Vector3, x: Vector3, y: Vector3, r: float, angle: float, t: float, fast: bool, i: int) -> void:
	var pulse := sin(5.0 * angle + t * 10.0)
	var mid := at + (x + y) * (0.50 * r)
	var tall := 0.09 + absf(pulse) * 0.19
	var a := at + x * r
	var b := at + y * r
	var back := maxf(0.0, r - 0.21 - 0.066 * pulse)
	_strip(a, b, at + x * back - U * tall * 0.39, at + y * back - U * tall * 0.39, Color(BLUE, 0.72))
	_strip(a, b, at + x * back + U * tall * 0.35, at + y * back + U * tall * 0.35, Color(MINT, 0.62))
	_tri(a, b, mid + U * tall, Color(FOAM if i % 4 == 0 else MINT, 0.77))
	_spar(a, b, 0.029, SUN if fast else FOAM)
	if i % 3 == 0:
		_grain(mid + U * (tall + 0.048), 0.039, SUN if fast else MINT)
