extends MeshInstance3D
## One depth-tested mesh per layer. Every plate corresponds to a live
## sample on the floor. No plate or shard owns a collision body.
const U := Vector3.UP
const X := Vector3.RIGHT
const Z := Vector3.BACK
const WHITE := Color("eaffff")
const TEAL := Color("47ddd5")
const BLUE := Color("245280")
const GOLD := Color("ffc35b")
const FIRE := Color("ef4935")
const SLATE := Color("6d6270")
const SHALE := Color("332f45")
const SAND := Color("dab991")
const CORNERS := [Vector3(-1,0,-1), Vector3(1,0,-1), Vector3(1,0,1), Vector3(-1,0,1)]
var pen := ImmediateMesh.new()
var plates := PackedVector3Array()
var width: float
var radius: float
var glass: bool
var elapsed := 0.0
var frame := -1
var heat := 0.0
var ending := false
var burst := false
var lost := 0.0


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


func setup(at: Vector3, radius_m: float, cell_m: float, glazed: bool) -> void:
	global_position = at
	width = cell_m
	radius = radius_m
	glass = glazed
	# Opaque risers must write depth so the rear edge cannot cover the crown.
	var mat := material_override as StandardMaterial3D
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if glass else BaseMaterial3D.TRANSPARENCY_DISABLED


func show_tiles(points: PackedVector3Array) -> void:
	if plates != points:
		plates = points
		_paint()


func finish(shatter: bool) -> void:
	ending = true
	burst = shatter
	set_process(true)


func melt(seconds: float) -> void:
	heat = seconds
	_paint()


func _process(dt: float) -> void:
	elapsed += dt
	if ending:
		lost += dt
		if lost > 0.36:
			queue_free()
			return
	heat = maxf(0.0, heat - dt)
	var active := elapsed < 0.58 or heat > 0.0 or ending
	if not active and not glass:
		set_process(false)
		_paint()
		return
	var tick := floori(elapsed * (30.0 if active else 8.0))
	if tick != frame:
		frame = tick
		_paint()


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	pen.surface_set_color(color)
	pen.surface_add_vertex(a)
	pen.surface_add_vertex(b)
	pen.surface_add_vertex(c)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color) -> void:
	_tri(a, b, c, color)
	_tri(b, d, c, color)


func _paint() -> void:
	pen.clear_surfaces()
	if plates.is_empty():
		return
	pen.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for world: Vector3 in plates:
		var point := world - global_position
		var seed := world.x * 11.0 + world.z * 4.7
		var q := fposmod(sin(seed * 3.43) * 93.25, 1.0)
		var age := elapsed - point.length() / radius * 0.24
		var rise := clampf(age * 7.0, 0.0, 1.0)
		var shine := sin(rise * PI)
		var scale := (1.0 - clampf(lost * 3.3, 0.0, 1.0)) if ending else 1.0
		if burst:
			_shard(point, seed, q)
		else:
			var half := width * (0.20 + 0.28 * rise) * scale
			if glass:
				_crystal(point, half, q, seed, shine)
			else:
				_cobble(point, half, q, rise, shine)
	pen.surface_end()


# Angled, asymmetric facets. A narrow travelling glint catches each
# cut face in turn. Heating turns the cut edges to viscous orange seams.
func _crystal(at: Vector3, half: float, q: float, seed: float, shine: float) -> void:
	var hot := clampf(heat * 3.3, 0.0, 1.0)
	var edge := TEAL.lerp(GOLD, hot)
	var base := BLUE.lerp(FIRE, hot)
	var glint := pow(maxf(0.0, sin(3.6 * at.x + 1.3 * at.z - elapsed * 3.4)), 7.0)
	var centre := at + U * (0.028 + q * 0.022 + shine * 0.14)
	var jewel := centre + (X * sin(seed) + Z * cos(seed)) * half * 0.47
	var tilt := 0.041 * (0.14 + q) * (1.0 - hot)
	for j in 4:
		var x: Vector3 = CORNERS[j]
		var y: Vector3 = CORNERS[(j + 1) % 4]
		var a := centre + x * half + U * (x.z + x.x * 0.34) * tilt * 0.47
		var b := centre + y * half + U * (y.z + y.x * 0.34) * tilt * 0.47
		var tint := base.lerp(edge, fposmod(q + j * 0.31, 1.0))
		_tri(a, b, jewel, Color(tint, 0.48 + 0.39 * hot))
		_quad(a, b, at + x * half, at + y * half, Color(base, 0.71))
		_quad(a, b, a.lerp(jewel, 0.06), b.lerp(jewel, 0.06), Color(edge, 0.62 + shine * 0.32))
		if j == 1 or j == 3:
			var spark := WHITE.lerp(GOLD, hot)
			_tri(a, jewel, a.lerp(b, 0.033 + glint * 0.18), Color(spark, 0.26 + glint * 0.65))
	if glint > 0.48 and q > 0.43:
		var p := jewel + U * 0.04
		var length := half * glint
		_tri(p - X * length, p + X * length, p + U * 0.022, WHITE)
		_tri(p - X * 0.016, p + X * 0.016, p + U * length, WHITE)


# Raised slabs, each crowned by two unequal rock planes. White-gold
# ochre veins and exposed dark sides keep the steps visible at distance.
func _cobble(at: Vector3, half: float, q: float, rise: float, shine: float) -> void:
	var centre := at + U * (0.012 + rise * (0.045 + 0.06 * q) + shine * 0.091)
	var crag := centre + U * (0.012 + 0.021 * q) + X * (q - 0.5) * half
	var stone := SLATE.lerp(SAND, q * 0.76)
	for j in 4:
		var x: Vector3 = CORNERS[j]
		var y: Vector3 = CORNERS[(j + 1) % 4]
		var a := centre + x * half * 0.83
		var b := centre + y * half * 0.83
		var bevel_a := centre + x * half - U * 0.021
		var bevel_b := centre + y * half - U * 0.021
		_tri(a, b, crag, stone.lightened(0.078 * j))
		_quad(a, b, bevel_a, bevel_b, stone.darkened(0.10 + j * 0.105))
		_quad(bevel_a, bevel_b, at + x * half, at + y * half, SHALE)
		if j == 2 and q > 0.51:
			_tri(a, a.lerp(b, 0.094), crag, SAND)
	if shine > 0.1:
		var fleck := centre + U * shine * (0.09 + q * 0.19) + Z * half * 0.6
		_tri(fleck - X * 0.035, fleck + X * 0.035, fleck + U * 0.072, GOLD)


func _shard(at: Vector3, seed: float, q: float) -> void:
	var dir := X.rotated(U, seed)
	var t := lost / 0.36
	var p := at + dir * lost * q + U * (0.05 + 4.0 * t * (1.0 - t) * (0.20 + q * 0.54))
	var h := (U * cos(seed + lost * 14.0) + dir * sin(seed + lost * 14.0)) * width * (1.0 - t)
	var side := dir.cross(U) * width * 0.23 * (1.0 - t)
	_tri(p - side, p + side, p + h, Color(TEAL, 0.8))
	_tri(p - side, p, p + h, Color(WHITE, 0.83))
