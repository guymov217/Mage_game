extends Node3D
## What one torn opening looks like (scripts/duel/passage.gd owns when): two mouths of one hole, each a flat quad that is
## looked into (shaders/passage_hole) inside nine broken slabs (shaders/passage_rim), and the grains that fall from the upper
## into the lower for as long as both are open. Nothing here is a body and nothing here decides anything.
const HOLE := preload("res://shaders/passage_hole.gdshader")
const RIM := preload("res://shaders/passage_rim.gdshader")
const Draw := preload("res://scripts/destruction/masonry_draw.gd")
const UP := Vector3.UP
const TEAL := Color("33ffd6")
const N := 9
const MOST := 40                     # round limbs one mouth can show
const LOWER := 0
const UPPER := 1
const NEAR_EDGE_M := 2.6      ## (a player's own eye: the far mouth's thin edge is left out as near as this)
const KIND := [0.0, 0.33, 0.66]      # slab, wedge, grain
static var _plans := {}              # key -> ImageTexture
static var _meshes := {}             # key -> MultiMesh
static var _stones := {}             # floor block model -> [dark, mid, light]
static var _cube: BoxMesh

var r := 1.4
var kind := 0                        # which of four tears
var low := false
var rich := true                     # medium and up: the far floor and the body still falling there
var disc: Array = [null, null]
var ring: Array = [null, null]
var hole_mat: Array = [null, null]
var rim_mat: Array = [null, null]
var where: Array = [Vector3.ZERO, Vector3.ZERO]
var clock := 0.0
var side_m := 3.6


static func quality() -> String:
	return String((Save.get_value("settings", {}) as Dictionary).get("quality", "high"))


static func h(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


static func slab_of(a: float) -> int:
	return int(fposmod(a, TAU) / TAU * N) % N


## The torn outline (1: the full radius): nine uneven slabs, each with its own broken edge.
static func outline(tear: int, a: float) -> float:
	var u := fposmod(a, TAU) / TAU * N
	var s := int(u) % N
	var f := u - floorf(u)
	var p := lerpf(0.87 + 0.13 * h(s, tear), 0.87 + 0.13 * h((s + 1) % N, tear), f)
	return minf(1.0, p + 0.05 * sin(PI * f) + (h(int(u * 5.0), tear + 9) - 0.5) * 0.07)


func setup(radius: float, seed_: int, court: Node, at: Vector3, shift: Vector3) -> void:
	r = radius
	kind = absi(seed_) % 4
	var q := quality()
	low = q == "low"
	rich = q != "low"
	where = [at, at + shift]
	var cell := (0.12 if low else 0.06) if r < 1.7 else (0.16 if low else 0.09)
	side_m = ceilf(r * 2.0 * 1.32 / cell) * cell
	var stone := stones(court, at)
	if _cube == null:
		_cube = BoxMesh.new()
	for i in 2:
		var m := ShaderMaterial.new()
		m.shader = HOLE
		m.set_shader_parameter("plan", _plan(kind, r, side_m, cell))
		m.set_shader_parameter("side_m", side_m)
		m.set_shader_parameter("cell", cell)
		m.set_shader_parameter("upper", float(i))
		m.set_shader_parameter("ledges", 2 if low else 6)
		m.set_shader_parameter("steps", 34 if low else 84)
		m.set_shader_parameter("through_m", absf(shift.y) if rich else 0.9)
		_paint_stone(m, stone)
		hole_mat[i] = m
		var d := MeshInstance3D.new()
		var plane := PlaneMesh.new()
		plane.size = Vector2.ONE * side_m
		plane.material = m
		d.mesh = plane
		d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		d.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(d)
		d.global_transform = Transform3D(Basis.IDENTITY if i == LOWER else Basis(Vector3.RIGHT, PI), where[i])
		d.visible = false
		disc[i] = d
		var rm := ShaderMaterial.new()
		rm.shader = RIM
		rm.set_shader_parameter("radius", r)
		rm.set_shader_parameter("side_y", 1.0 if i == LOWER else -1.0)
		rm.set_shader_parameter("span", absf(shift.y))
		_paint_stone(rm, stone)
		rim_mat[i] = rm
		var g := MultiMeshInstance3D.new()
		g.multimesh = _ring_mesh(kind, r, i == UPPER, low)
		g.material_override = rm
		g.custom_aabb = AABB(Vector3(-r - 1.2, -0.6 - (absf(shift.y) if i == UPPER else 0.0), -r - 1.2), Vector3(2.0 * r + 2.4, 1.9 + absf(shift.y), 2.0 * r + 2.4))
		g.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(g)
		g.global_transform = Transform3D(Basis.IDENTITY, where[i])
		g.visible = false
		ring[i] = g
	set_jaws(LOWER, _nine(0.0))
	set_jaws(UPPER, _nine(0.0))


static func _nine(v: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(N)
	out.fill(v)
	return out


static func _paint_stone(m: ShaderMaterial, stone: Array) -> void:
	for i in 3:
		var c: Color = (stone[i] as Color).srgb_to_linear()
		m.set_shader_parameter(["stone_a", "stone_b", "stone_c"][i], Vector3(c.r, c.g, c.b))


func place(i: int, at: Vector3) -> void:
	where[i] = at
	disc[i].global_position = at
	ring[i].global_position = at


func show_mouth(i: int, hole: bool, slabs: bool) -> void:
	disc[i].visible = hole
	ring[i].visible = slabs


func set_jaws(i: int, jaw: PackedFloat32Array) -> void:
	hole_mat[i].set_shader_parameter("jaw", jaw)
	rim_mat[i].set_shader_parameter("jaw", jaw)


func hole(i: int, key: String, v: Variant) -> void:
	hole_mat[i].set_shader_parameter(key, v)


func rim(i: int, key: String, v: Variant) -> void:
	rim_mat[i].set_shader_parameter(key, v)


func both(key: String, v: Variant) -> void:
	for i in 2:
		hole_mat[i].set_shader_parameter(key, v)
		rim_mat[i].set_shader_parameter(key, v)


func tick(dt: float, rush: float) -> void:
	clock += dt * rush
	for i in 2:
		hole_mat[i].set_shader_parameter("clock", clock)
		rim_mat[i].set_shader_parameter("clock", clock)
		rim_mat[i].set_shader_parameter("at", where[i])
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		var e := cam.global_position
		for i in 2:
			rim_mat[i].set_shader_parameter("clear_at", Vector4(e.x, e.y, e.z, 0.7))
		# A player's own eye near the far mouth, under it or a little over it: what would hang between him and the crosshair is left out.
		var own: bool = cam is MagisterCam and (e - (where[UPPER] as Vector3)).slide(UP).length() < 6.5
		var way := -cam.global_basis.z
		var open := cos(deg_to_rad(cam.fov * 0.24))
		rim_mat[UPPER].set_shader_parameter("window", Vector4(way.x, way.y, way.z, open if own else 0.0))
		if own:
			rim_mat[UPPER].set_shader_parameter("clear_at", Vector4(e.x, e.y, e.z, 1.1))
		# (The hole's own frame lies turned over, as its disc does.)
		hole_mat[UPPER].set_shader_parameter("window", Vector4(way.x, -way.y, -way.z, open))
		hole_mat[UPPER].set_shader_parameter("near_m", NEAR_EDGE_M if own else 0.0)


## Who is part way through, in the holes' own frame: for each man rows of [a, b, radius, colour, radius at b], measured from the near mouth.
## On the cheap setting only who stands in the plane is drawn on (never a chopped man), not his image one fall further down.
func bodies(men: Array, span: float) -> void:
	for i in 2:
		var a := PackedVector4Array()
		var b := PackedVector4Array()
		var c := PackedVector4Array()
		var ball := PackedVector4Array()
		var part := PackedVector4Array()
		var turn := Vector3(1, 1, 1) if i == LOWER else Vector3(1, -1, -1)
		for down: float in [0.0, span] if rich else [0.0]:
			for rows: Array in men:
				if a.size() + rows.size() > MOST or ball.size() >= 4:
					break
				var from := a.size()
				var box := AABB()
				for row: Array in rows:
					var p: Vector3 = (row[0] as Vector3) * turn - UP * down
					var q: Vector3 = (row[1] as Vector3) * turn - UP * down
					var w := maxf(row[2], row[4])
					if minf(p.y, q.y) - w > 0.0:
						continue
					var col: Color = (row[3] as Color).srgb_to_linear()
					a.append(Vector4(p.x, p.y, p.z, row[2]))
					b.append(Vector4(q.x, q.y, q.z, row[4]))
					c.append(Vector4(col.r, col.g, col.b, 1.0))
					var own := AABB(p, Vector3.ZERO).expand(q).grow(w)
					box = own if a.size() == from + 1 else box.merge(own)
				if a.size() > from:
					var m := box.get_center()
					ball.append(Vector4(m.x, m.y, m.z, box.size.length() * 0.5))
					part.append(Vector4(from, a.size(), 0.0, 0.0))
		hole_mat[i].set_shader_parameter("copies", ball.size())
		if a.size() > 0:
			a.resize(MOST)
			b.resize(MOST)
			c.resize(MOST)
			ball.resize(4)
			part.resize(4)
			hole_mat[i].set_shader_parameter("body_a", a)
			hole_mat[i].set_shader_parameter("body_b", b)
			hole_mat[i].set_shader_parameter("body_c", c)
			hole_mat[i].set_shader_parameter("copy_ball", ball)
			hole_mat[i].set_shader_parameter("copy_rows", part)


## The floor's own stone where it tears: the vertex colours of the block that lies there, else its material's.
static func stones(court: Node, at: Vector3) -> Array:
	var out := [Color("6d675c"), Color("8d8676"), Color("aaa28e")]
	if court == null:
		return out
	if court.get_node_or_null(^"LakeIce") != null:
		return [Color("7fa6bd"), Color("a9cbdc"), Color("d5eaf2")]
	if not court.has_method(&"block_at"):
		return out
	var b: Breakable = court.block_at(at, ["floor"])
	if b == null:
		return out
	if _stones.has(b.model):
		return _stones[b.model]
	var cols: Array[Color] = []
	var mi: MeshInstance3D = Draw.whole_mesh(b.model)
	if mi != null and mi.mesh != null:
		for s in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(s)
			var cs: Variant = arrays[Mesh.ARRAY_COLOR]
			var ns: Variant = arrays[Mesh.ARRAY_NORMAL]
			if cs is PackedColorArray and ns is PackedVector3Array and (cs as PackedColorArray).size() == (ns as PackedVector3Array).size():
				for k in range(0, (cs as PackedColorArray).size(), 3):
					if (ns as PackedVector3Array)[k].y > 0.9:
						cols.append((cs as PackedColorArray)[k])
	if mi != null:
		mi.free()
	if cols.size() >= 3:
		cols.sort_custom(func(x: Color, y: Color) -> bool: return x.get_luminance() < y.get_luminance())
		for i in 3:
			out[i] = cols[int(cols.size() * [0.2, 0.5, 0.8][i])].linear_to_srgb()
	else:
		var chip: Color = (Breakable.KINDS.get(b.kind, Breakable.KINDS.stone) as Dictionary).chip
		out = [chip.darkened(0.22), chip, chip.lightened(0.16)]
	_stones[b.model] = out
	return out


static func _plan(tear: int, radius: float, side: float, cell: float) -> ImageTexture:
	var key := "%d/%.2f/%.3f/%.2f" % [tear, radius, side, cell]
	if _plans.has(key):
		return _plans[key]
	var n := roundi(side / cell)
	var data := PackedByteArray()
	data.resize(n * n * 4)
	for j in n:
		for i in n:
			var x := (i + 0.5) * cell - side * 0.5
			var z := (j + 0.5) * cell - side * 0.5
			var a := atan2(z, x)
			var d := sqrt(x * x + z * z)
			var e := d / (radius * outline(tear, a))
			var u := fposmod(a, TAU) / TAU * N
			var gap := absf(u - roundf(u)) / N * TAU * d
			var k := (j * n + i) * 4
			data[k] = clampi(roundi(e * 127.5), 0, 255)
			data[k + 1] = clampi(roundi((int(u) % N) / 16.0 * 255.0), 0, 255)
			data[k + 2] = clampi(int((0.6 * h(floori(x / 0.31) + 40 * tear, floori(z / 0.23)) + 0.4 * h(i, j + 7)) * 255.0), 0, 255)
			data[k + 3] = 255 if gap < cell * 0.75 or (e < 1.0 and e > 1.0 - 1.3 * cell / radius) else 0
	var t := ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, data))
	_plans[key] = t
	return t


static func _ring_mesh(tear: int, radius: float, upper: bool, cheap: bool) -> MultiMesh:
	var key := "%d/%.2f/%s/%s" % [tear, radius, upper, cheap]
	if _meshes.has(key):
		return _meshes[key]
	var rows := _ring_rows(tear, radius, upper, cheap)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _cube
	mm.instance_count = rows.size()
	var buf := PackedFloat32Array()
	buf.resize(rows.size() * 20)
	for i in rows.size():
		var row: Array = rows[i]
		var b := Basis(UP, -float(row[4])).scaled_local(row[1])
		var p: Vector3 = row[0]
		var col: Color = row[3]
		var cu: Color = row[2]
		var v := [b.x.x, b.y.x, b.z.x, p.x, b.x.y, b.y.y, b.z.y, p.y, b.x.z, b.y.z, b.z.z, p.z, col.r, col.g, col.b, 1.0, cu.r, cu.g, cu.b, cu.a]
		for k in 20:
			buf[i * 20 + k] = v[k]
	mm.buffer = buf
	_meshes[key] = mm
	return mm


## The blocks of one mouth of a passage as [place in the world, size]: for whoever must know its outline and draws nothing.
static func blocks(tear: int, radius: float, upper: bool, at: Vector3) -> Array:
	return _ring_rows(absi(tear) % 4, radius, upper, true).filter(func(row): return is_equal_approx((row[2] as Color).b, KIND[0])).map(func(row): return [at + row[0], (row[1] as Vector3).x])


static func _ring_rows(tear: int, radius: float, upper: bool, cheap: bool) -> Array:
	var c := (0.16 if cheap else 0.105) if radius < 1.7 else (0.24 if cheap else 0.16)
	var rows := []                   # [place, size, custom, colour, turn]
	# The slabs round the hole. The lower ones lie in their floor; the upper ones are what is left of it in the air.
	var layers := 3 if upper else 1
	for l in layers:
		var wide := 0.34 - 0.03 * l
		var steps := maxi(12, roundi(TAU * radius / c))
		for i in steps:
			var a := TAU * (i + 0.5 * (l % 2)) / steps
			var s := slab_of(a)
			var edge := radius * outline(tear, a) + 0.02
			var out := wide + 0.16 * (h(int(a * 5.0), tear + 31 + l) - 0.5)
			var u := fposmod(a, TAU) / TAU * N
			var seam := absf(u - roundf(u)) / N * TAU * radius < c * 0.55
			var most := maxi(1, ceili(out / c))
			for j in most:
				if j == most - 1 and j > 0 and h(i / 2, tear + 41 + l) > 0.55:
					continue             # (a corner of it has broken off)
				var rr := edge + (j + 0.5) * c
				var y := (0.052 + l * 0.105) if upper else -0.035
				y += (h(i * 7 + j, tear + l) - 0.5) * 0.03
				var size := Vector3(c * 1.02, 0.115, c * 1.02)
				if upper and j == ceili(out / c) - 1 and h(i, l + 5) > 0.5:
					size *= 0.7
				var id := h(i * 13 + j * 3 + l, tear + 2)
				var dirt := 1.0 if upper and (l == 2 or h(i + j, l * 3 + tear) > 0.72) else 0.0
				rows.append([Vector3(cos(a) * rr, y, sin(a) * rr), size, Color(s / 16.0, id, KIND[0], 1.0 if (seam and j < 2) or (j == 0 and l == 0 and h(i, 3) > 0.62) else 0.0), Color(h(i / 3 + j * 5, tear + 12), dirt, 0.0), a])
	# The wedges: the slabs themselves, that slid back when it opened and ram together when it shuts.
	var m := ceili(radius / c)
	for i in range(-m, m + 1):
		for j in range(-m, m + 1):
			var p := Vector3(i * c, 0.055 if upper else -0.034, j * c)
			var d := Vector2(p.x, p.z).length()
			var a := atan2(p.z, p.x)
			if d > radius * outline(tear, a):
				continue
			var u := fposmod(a, TAU) / TAU * N
			var seam := absf(u - roundf(u)) / N * TAU * d < c * 0.5
			var id := h(i * 31 + j, tear + 5)
			rows.append([p + UP * (h(i, j) - 0.5) * 0.02, Vector3(c * 1.01, 0.11, c * 1.01), Color((int(u) % N) / 16.0, id, KIND[1], 1.0 if seam else 0.0), Color(h(floori(p.x / 0.31), floori(p.z / 0.23)), 0.0, 0.0), 0.0])
	if not upper:
		for i in (22 if cheap else 72):
			var a := TAU * h(i, tear + 77)
			var rr := radius * (0.70 + 0.27 * h(i, 78))
			var s := 0.024 + 0.05 * h(i, 79) * h(i, 80)
			rows.append([Vector3(cos(a) * rr, 0.0, sin(a) * rr), Vector3.ONE * s, Color(slab_of(a) / 16.0, (i + 0.5) / (22.0 if cheap else 72.0), KIND[2], 0.0), Color(h(i, 81), 1.0 if h(i, 82) > 0.6 else 0.0, 0.0), 0.0])
	return rows
