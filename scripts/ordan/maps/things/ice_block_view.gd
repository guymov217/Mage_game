extends Node3D
## How the ice cutters' tripod and the lake under it look (ice_block.gd has the rules): timber, rope, iron and the clear block in
## voxels, the star in it, the lantern under it; the white cracks and the holes in the lake's own sheet (lake_sheet.gdshader,
## one picture laid once), the slabs, the water running off them. All of it is a function of the thing's age and row, so a guest
## who comes in the middle sees the same; only what goes on for ever (the lantern's breath, a slab that breaks) runs on this
## machine's own clock. Drawn only: nobody meets any of it.
const METAL := preload("res://scripts/ordan/maps/things/boiler_metal.gdshader")
const CLEAR := preload("res://scripts/ordan/maps/things/ice_clear.gdshader")
const SLAB := preload("res://scripts/ordan/maps/things/ice_slab.gdshader")
const WATER := preload("res://scripts/ordan/maps/things/ice_water.gdshader")
const CLOUD := preload("res://scripts/ordan/maps/things/boiler_cloud.gdshader")
const TIMBER := Color("6a4836")
const TIMBER_DEEP := Color("3d2a25")
const RAW := Color("b98a58")
const IRON := Color("2f323c")
const ROPE := Color("c9a268")
const SNOW := Color("dbe9f3")
const WHITE := Color("e6f4fc")
const FIRE := Color("ffb45e")
const LV := 0.055                 # the timber's voxels
const BV := 0.1                   # the block's
const SV := 0.0625                # the slabs', and the lake's holes
const SIDE := 704                 # the picture of the cracks: so many texels of 1/32 m
const TEXEL := 0.03125
const FAR := 12.0
const WARM := 2.1
## The block's pieces: where each one's middle is in it (the last one of it, the star's own, is the middle itself), and how it
## comes to lie: [place, turned].
const SEEDS := [Vector3(-0.38, 0.48, -0.30), Vector3(0.36, 0.40, 0.34), Vector3(0.40, 0.55, -0.36), Vector3(-0.32, 0.36, 0.42), Vector3(-0.34, -0.48, 0.04), Vector3(0.28, -0.46, -0.38), Vector3(0.34, -0.50, 0.38)]
const RESTS := [[Vector3(-0.62, 0.30, -0.52), Vector3(0.5, 0.4, 0.95)], [Vector3(0.66, 0.26, 0.56), Vector3(-0.7, 0.9, 0.35)], [Vector3(0.60, 0.34, -0.58), Vector3(0.35, -0.5, -0.9)],
	[Vector3(-0.58, 0.24, 0.66), Vector3(0.95, 0.2, -0.3)], [Vector3(-0.22, 0.36, 0.04), Vector3(0.16, 0.5, 0.22)], [Vector3(0.16, 0.46, -0.16), Vector3(-0.30, 0.1, 0.20)], [Vector3(0.24, 0.30, 0.30), Vector3(0.1, -0.4, -0.35)]]
static var _mats := {}

var thing: Node3D
var block: MeshInstance3D
var _block_mat: ShaderMaterial
var _cells := {}                  # the block's voxels now
var _inside: MultiMeshInstance3D  # bubbles and two leaves
var _star: MultiMeshInstance3D
var _star_rows: Array = []
var _legs: Array = []
var _rig: Node3D                  # rope, chain and tongs
var _arms: Array = []
var _rime: MultiMeshInstance3D
var _lantern: Node3D
var _fire: OmniLight3D
var _cold: OmniLight3D
var _chunks: Array = []           # {node, mat, mid}
var _slabs: Array = []            # {node, mat, cells, mask, water, wmat, rim}
var _pit := {}
var _sheet: ShaderMaterial
var _bits: Array = []
var _bit_mesh: MultiMesh
var _bit_view: MultiMeshInstance3D
var _drops: Array = []
var _drop_mesh: MultiMesh
var _steam: MultiMesh
var _n := 0
var _cues: Array = []
var _age := 0.0
var _idle := 0.0
var _mask := 0                    # the slabs this machine has seen break
var _crumbs: Array = []           # {t, rows, view}
var _fall_from := Transform3D.IDENTITY
var _bus := {}                    # bus -> its level before the silence


func setup(t: Node3D) -> void:
	thing = t
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_make_legs()
	_make_rig()
	_make_block()
	_make_lantern()
	_make_chunks()
	_make_slabs()
	_lay_picture()
	_cold = OmniLight3D.new()
	_cold.light_color = Color("7fd6ff")
	_cold.omni_range = 9.0
	_cold.omni_attenuation = 1.3
	_cold.position.y = 0.35
	_cold.visible = false
	add_child(_cold)
	var cloud := _cloud(260)
	_steam = cloud.multimesh
	draw(0.0)


func _exit_tree() -> void:
	_hush(0.0)


# ------------------------------------------------------------------------------------------------------------ helpers

static func _mat(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = METAL
		m.set_shader_parameter("metal", 0.0)
		m.set_shader_parameter("rough", {"wood": 0.9, "ice": 0.25}[kind])
		m.set_shader_parameter("rim", {"wood": 0.13, "ice": 0.05}[kind])
		_mats[kind] = m
	return _mats[kind]


## Boxes: [transform, colour, glow, metal].
static func _blocks(rows: Array, kind := "wood") -> MultiMeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.material = _mat(kind)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = rows.size()
	for i in rows.size():
		mm.set_instance_transform(i, rows[i][0])
		mm.set_instance_color(i, (rows[i][1] as Color).srgb_to_linear())
		mm.set_instance_custom_data(i, Color(rows[i][2] if rows[i].size() > 2 else 0.0, rows[i][3] if rows[i].size() > 3 else 0.0, 0, 0))
	var v := MultiMeshInstance3D.new()
	v.multimesh = mm
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	return v


static func _at(p: Vector3, size: Vector3, turn := Basis.IDENTITY) -> Transform3D:
	return Transform3D(turn * Basis.from_scale(size), p)


static func _bar(a: Vector3, b: Vector3, w: float) -> Transform3D:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	return _at((a + b) * 0.5, Vector3(w, a.distance_to(b), w), Basis(x, y, x.cross(y)))


## A bar of voxels from `a` to `b`, no two quite alike.
static func _forged(rows: Array, a: Vector3, b: Vector3, w: float, tint: Color, metal := 0.35) -> void:
	var n := maxi(1, roundi(a.distance_to(b) / w))
	var y := (b - a).normalized()
	var x := y.cross(Vector3.BACK if absf(y.z) < 0.9 else Vector3.RIGHT).normalized()
	for i in n:
		rows.append([_at(a.lerp(b, (i + 0.5) / n), Vector3(w, a.distance_to(b) / n * 1.02, w), Basis(x, y, x.cross(y))), tint.lightened(0.10 * _r(i, n)), 0.0, metal])


static func _r(i: int, k: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + float(k) * 78.233) * 43758.5453, 1.0)


## The bare faces of voxels {cell: colour} of the size `v`, the cell (0, 0, 0)'s corner at `corner`.
static func _hull(cells: Dictionary, v: float, corner: Vector3) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()
	const WAYS := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]
	for c: Vector3i in cells:
		var tint: Color = cells[c]
		for w: Vector3i in WAYS:
			if cells.has(c + w):
				continue
			var n := Vector3(w)
			var u := Vector3(n.y, n.z, n.x)
			var t := n.cross(u)
			var mid := corner + (Vector3(c) + Vector3.ONE * 0.5 + n * 0.5) * v
			var k := verts.size()
			for q: Vector2 in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
				verts.append(mid + (u * q.x + t * q.y) * v)
				normals.append(n)
				colours.append(tint)
			index.append_array([k, k + 2, k + 1, k, k + 3, k + 2])
	var mesh := ArrayMesh.new()
	if verts.is_empty():
		return mesh
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = verts
	a[Mesh.ARRAY_NORMAL] = normals
	a[Mesh.ARRAY_COLOR] = colours
	a[Mesh.ARRAY_INDEX] = index
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return mesh


func _shown(mesh: Mesh, mat: Material, shadow := false) -> MeshInstance3D:
	var v := MeshInstance3D.new()
	v.mesh = mesh
	v.material_override = mat
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return v


func _cloud(n: int) -> MultiMeshInstance3D:
	var quad := QuadMesh.new()
	var mat := ShaderMaterial.new()
	mat.shader = CLOUD
	quad.material = mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = quad
	mm.instance_count = n
	mm.visible_instance_count = 0
	var v := MultiMeshInstance3D.new()
	v.multimesh = mm
	v.custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 8, 16))
	v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	v.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(v)
	return v


# ----------------------------------------------------------------------------------------------- timber, rope and iron

func _make_legs() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 5
	noise.frequency = 0.9
	for k in 3:
		for half in 2:
			var long: float = thing.leg_long(half)
			var rows := []
			var n := roundi(long / LV)
			for y in n:
				var h := (y + 0.5) * LV - long * 0.5
				var end: int = (n - 1 - y) if half == 0 else y            # (to where it will break)
				for x in range(-2, 2):
					for z in range(-2, 2):
						var rim := absf(x + 0.5) > 1.0 or absf(z + 0.5) > 1.0
						if (absf(x + 0.5) > 1.0 and absf(z + 0.5) > 1.0) or (not rim and end > 7):
							continue
						var p := Vector3((x + 0.5) * LV, h, (z + 0.5) * LV)
						var side := x * 7 + z * 3
						# (Long streaks along the grain, darker hollows, here and there a knot.)
						var grain := noise.get_noise_3d(side * 3.1 + k * 11.0, h * 1.1 + half * 7.0, side * 1.7)
						var tint := TIMBER.lerp(TIMBER_DEEP, clampf(0.35 - grain * 1.3, 0.0, 0.85))
						if _r(y / 2 + k * 31 + half * 97, side) > 0.975:
							tint = TIMBER_DEEP.darkened(0.3)
						if not rim or end < 1 + int(_r(side, k) * 3.0):
							tint = RAW.darkened(0.25 * _r(y, side))
						if half == 0 and y < 3 or (absf(grain) < 0.05 and p.x > 0.05 and _r(y / 3, k) > 0.55):
							tint = SNOW.darkened(0.12 * _r(y, side))
						rows.append([_at(p, Vector3.ONE * LV * 1.01), tint])
			for band: float in ([0.25, long - 0.55] if half == 0 else [0.5, long - 0.9]):
				for i in 4:
					var turn := Basis(Vector3.UP, PI * 0.5 * i)
					for j in range(-2, 2):
						rows.append([_at(turn * Vector3(0.118, band - long * 0.5, (j + 0.5) * LV), Vector3(0.022, 0.07, LV), turn), IRON.lightened(0.12 * _r(j, i)), 0.0, 0.4])
			if half == 0:
				# Its iron shoe, sunk in a cap of snow.
				for i in 26:
					var a := TAU * i / 26.0
					var s := 0.07 + 0.06 * _r(i, k)
					rows.append([_at(Vector3(cos(a) * (0.15 + 0.07 * _r(i, 4)), -long * 0.5 + 0.02, sin(a) * (0.15 + 0.07 * _r(i, 5))), Vector3(s, 0.08 + 0.05 * _r(i, 6), s), Basis(Vector3.UP, a)), SNOW.darkened(0.15 * _r(i, 7))])
			var v := _blocks(rows)
			add_child(v)
			_legs.append(v)


func _make_rig() -> void:
	_rig = Node3D.new()
	add_child(_rig)
	var rows := []
	# The lashing round the three heads: turns of rope, and two ends that hang.
	for turn in 7:
		var y: float = thing.APEX - 0.46 + turn * 0.062
		var r := 0.255 - absf(turn - 3.0) * 0.012
		for i in 30:
			var a := TAU * i / 30.0
			rows.append([_at(Vector3(cos(a) * r, y + 0.018 * sin(a * 3.0 + turn), sin(a) * r), Vector3(0.05, 0.058, 0.062), Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, 0.5)), ROPE.darkened(0.28 * _r(i, turn) + 0.10 * (i % 2))])
	for e in 2:
		for i in 9:
			rows.append([_at(Vector3(0.24 - 0.48 * e + 0.02 * sin(i * 1.3), thing.APEX - 0.48 - i * 0.055, 0.12 - 0.2 * e), Vector3.ONE * 0.042), ROPE.darkened(0.2 * _r(i, e + 20))])
	for i in 22:
		rows.append([_at(Vector3(_r(i, 1) - 0.5, 0.0, _r(i, 2) - 0.5) * 0.42 + Vector3.UP * (thing.APEX + 0.01 + 0.06 * _r(i, 3)), Vector3(0.11, 0.06, 0.11)), SNOW.darkened(0.1 * _r(i, 4))])
	# The chain.
	var top: float = thing.APEX - 0.2
	var pivot := _pivot()
	var links := 10
	for i in links:
		var y := lerpf(top, pivot + 0.28, (i + 0.5) / links)
		var turn := Basis(Vector3.UP, PI * 0.5 * (i % 2))
		for s: float in [-1.0, 1.0]:
			rows.append([_at(Vector3(0, y, 0) + turn * Vector3(0.045 * s, 0, 0), Vector3(0.028, 0.155, 0.034), turn), IRON.lightened(0.06 * (i % 3)), 0.0, 0.5])
			rows.append([_at(Vector3(0, y + 0.072 * s, 0), Vector3(0.11, 0.028, 0.034), turn), IRON.lightened(0.10), 0.0, 0.5])
	# The ring the tongs hang in.
	for i in 14:
		var a := TAU * i / 14.0
		rows.append([_at(Vector3(cos(a) * 0.11, pivot + 0.20 + sin(a) * 0.11, 0), Vector3(0.05, 0.05, 0.05), Basis(Vector3.BACK, a)), IRON.lightened(0.08 * (i % 3)), 0.0, 0.5])
	_rig.add_child(_blocks(rows))
	for s: float in [1.0, -1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(0, pivot, 0)
		var iron := []
		var down: float = thing.num("foot_m") + thing.HALF.y + thing.TOOTH - pivot
		var line := [Vector3(-0.10 * s, 0.17, 0), Vector3.ZERO, Vector3(0.30 * s, -0.10, 0), Vector3(0.60 * s, -0.34, 0), Vector3(0.76 * s, down + 0.34, 0), Vector3(0.76 * s, down + 0.05, 0), Vector3(0.60 * s, down - 0.02, 0)]
		for i in line.size() - 1:
			for z: float in ([-0.05, 0.05] if i > 1 else [0.03 * s]):
				_forged(iron, line[i] + Vector3(0, 0, z), line[i + 1] + Vector3(0, 0, z), 0.07, IRON)
		for z: float in [-0.14, 0.0, 0.14]:                     # (its teeth, bitten into the ice)
			_forged(iron, Vector3(0.74 * s, down, z), Vector3(0.50 * s, down - 0.03, z), 0.045, IRON.lightened(0.2), 0.5)
		iron.append([_at(Vector3(0.76 * s, down, 0), Vector3(0.09, 0.10, 0.38)), IRON, 0.0, 0.4])
		iron.append([_at(Vector3.ZERO, Vector3(0.12, 0.12, 0.2), Basis(Vector3.BACK, PI * 0.25)), IRON.lightened(0.15), 0.0, 0.5])
		for i in 7:                                            # (icicles)
			var q := 0.10 + 0.12 * _r(i, int(s) + 5)
			iron.append([_at(Vector3(lerpf(0.34, 0.74, _r(i, 8)) * s, lerpf(-0.2, down + 0.1, _r(i, 8)) - q * 0.5, 0.07 * (i % 2) - 0.03), Vector3(0.03, q, 0.03)), Color("a9d8ee"), 0.15])
		arm.add_child(_blocks(iron))
		_rig.add_child(arm)
		_arms.append(arm)
	var white := []
	for i in 150:
		var s := 1.0 if i % 2 == 0 else -1.0
		var down: float = thing.num("foot_m") + thing.HALF.y + thing.TOOTH
		white.append([_at(Vector3((0.60 + 0.20 * _r(i, 1)) * s, down + 0.34 * (_r(i, 2) - 0.45), 0.44 * (_r(i, 3) - 0.5)), Vector3.ONE * (0.06 + 0.09 * _r(i, 4)), Basis(Vector3(1, 1, 0).normalized(), 6.0 * _r(i, 5))), SNOW.lerp(Color("8ccbe8"), _r(i, 6)), 0.12])
	_rime = _blocks(white, "ice")
	_rime.visible = false
	add_child(_rime)


func _pivot() -> float:
	return thing.num("foot_m") + thing.HALF.y * 2.0 + 0.62


# ------------------------------------------------------------------------------------------------------------ the block

static func _block_cells() -> Dictionary:
	var out := {}
	for x in 12:
		for y in 15:
			for z in 12:
				var rims := int(x == 0 or x == 11) + int(y == 0 or y == 14) + int(z == 0 or z == 11)
				var own := _r(x * 17 + y, z * 29 + 3)
				if rims == 3 or (rims == 2 and own > 0.80):
					continue
				var frost := 0.0
				if rims == 2:
					frost = 0.10 + 0.55 * pow(_r(x + y * 5, z + 40), 2.5)
				elif y == 14:
					frost = 0.62 + 0.3 * own                       # (snow froze into its top)
				elif y == 13 and rims == 1:
					frost = 0.30 * own + 0.1
				elif y == 0:
					frost = 0.10 + 0.25 * own
				elif rims == 1:
					# The saw's strokes on two of its sides, a scuff here and there; else one sees in.
					frost = 0.03 + (0.10 if (x == 0 or x == 11) and (y + z / 4) % 3 == 0 else 0.0) + (0.25 if own > 0.965 else 0.0)
				out[Vector3i(x, y, z)] = Color(own, _r(x + z, y * 7), _r(z, x * 3 + y), frost)
	return out


func _make_block() -> void:
	_block_mat = ShaderMaterial.new()
	_block_mat.shader = CLEAR
	_block_mat.set_shader_parameter("half_size", thing.HALF)
	block = _shown(null, _block_mat)
	add_child(block)
	var rows := []
	# Breath of the lake, frozen as it rose: strings of bubbles; and two leaves of last autumn.
	for s in 7:
		var p := Vector3(_r(s, 1) - 0.5, 0, _r(s, 2) - 0.5) * 0.95
		var from := -0.66 + 0.5 * _r(s, 3)
		for i in 3 + int(6.0 * _r(s, 4)):
			var size := 0.010 + 0.016 * pow(_r(i, s + 7), 2.0)
			rows.append([_at(p + Vector3(0.03 * sin(i * 1.9 + s), from + i * (0.05 + 0.05 * _r(i, s)), 0.03 * cos(i * 1.4)), Vector3(size, size, size)), WHITE, 0.10])
	for leaf in 2:
		var at := Transform3D(Basis.from_euler(Vector3(0.9 - leaf * 1.5, 0.7 + leaf * 2.0, 0.5)), Vector3(-0.24 + 0.50 * leaf, 0.10 - 0.42 * leaf, 0.16 - 0.40 * leaf))
		for x in range(-3, 4):
			for z in range(-3, 4):
				if absi(x) + absi(z) > 4 or (absi(x) == absi(z) and absi(x) == 2 and z < 0) or (absi(x) == 3 and z != 0):
					continue
				rows.append([at * _at(Vector3(x, 0, z) * 0.024 + Vector3.UP * 0.006 * (x * x % 3), Vector3(0.024, 0.010, 0.024)), [Color("d9772b"), Color("b8402a")][leaf].darkened(0.3 * _r(x + 5, z + 9 + leaf)), 0.25])
		rows.append([at * _at(Vector3(0, 0, 0.11), Vector3(0.010, 0.010, 0.09)), Color("7a4a2c"), 0.1])
	_inside = _blocks(rows, "ice")
	_inside.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	block.add_child(_inside)
	_fresh()


func _fresh() -> void:
	_cells = _block_cells()
	block.mesh = _hull(_cells, BV, -thing.HALF)


## The star: rays from where he struck, over the face and into the ice, webs between them, a crushed white heart.
func _lay_star() -> void:
	if _star != null:
		_star.queue_free()
	_star_rows = _star_of(thing.star()[0], -(thing.star()[1] as Vector3), thing.HALF - Vector3.ONE * 0.03, 1.0)
	_star = _blocks(_star_rows, "ice")
	_star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	block.add_child(_star)


## Rows [transform, colour, glow, metal, when it is there].
static func _star_of(c: Vector3, into: Vector3, half: Vector3, big: float) -> Array:
	var rows := []
	var across := Vector3.UP.cross(into).normalized()
	var up := into.cross(across)
	var rays := 17
	var knots := []
	for i in rays:
		var a := TAU * (i + 0.55 * (_r(i, 3) - 0.5)) / rays
		var deep := 0.10 + 0.75 * _r(i, 5) * (1.0 if i % 3 > 0 else 0.25)
		var way := (across * cos(a) + up * sin(a) + into * deep).normalized()
		var long := big * (0.55 + 0.75 * _r(i, 7))
		var p := c + into * 0.015
		var gone := 0.0
		var line := [p]
		var k := 0
		while gone < long:
			var step := big * 0.085
			way = (way + (across * (_r(i * 13 + k, 1) - 0.5) + up * (_r(i * 13 + k, 2) - 0.5)) * 0.42).normalized()
			var q := p + way * step
			if absf(q.x) > half.x or absf(q.y) > half.y or absf(q.z) > half.z:
				break
			var w := big * lerpf(0.030, 0.007, gone / long)
			rows.append([_wide(p, q, w * 2.2, w, into), WHITE.darkened(0.10 * _r(k, i)), 0.75, 0.0, gone / 9.0 + (0.45 + 0.4 * _r(i, 9) if gone > 0.62 * long else 0.0)])
			gone += step
			p = q
			k += 1
			line.append(p)
			# A flake of split ice along it, edge on to the ray: it catches the light.
			if k % 2 == 0:
				var n := Vector3(_r(k, i) - 0.5, _r(k, i + 30) - 0.5, _r(k, i + 60) - 0.5).normalized()
				var s := big * (0.05 + 0.08 * _r(k + 3, i))
				rows.append([_at(p, Vector3(s, 0.004, s * 0.7), Basis(way, n.cross(way).normalized(), way.cross(n.cross(way).normalized())).orthonormalized()), Color("b9e2f5"), 0.5, 0.0, gone / 9.0 + 0.02])
		knots.append(line)
	for ring: int in [2, 4, 6]:
		for i in rays:
			var a: Array = knots[i]
			var b: Array = knots[(i + 1) % rays]
			if a.size() > ring and b.size() > ring and _r(i, ring + 50) > 0.22:
				rows.append([_wide(a[ring], b[ring], big * 0.016, big * 0.007, into), WHITE, 0.6, 0.0, ring * 0.085 / 9.0 + 0.03 + 0.05 * _r(i, ring)])
	for i in 46:
		var a := TAU * _r(i, 11)
		var q := c + (across * cos(a) + up * sin(a)) * big * 0.15 * sqrt(_r(i, 12)) + into * big * 0.13 * _r(i, 13)
		rows.append([_at(q, Vector3.ONE * big * (0.022 + 0.040 * _r(i, 14)), Basis(Vector3(_r(i, 1), 1, _r(i, 2)).normalized(), 5.0 * _r(i, 15))), WHITE, 0.8, 0.0, 0.0])
	return rows


static func _wide(a: Vector3, b: Vector3, w: float, h: float, out: Vector3) -> Transform3D:
	var y := (b - a).normalized()
	var z := (out - y * y.dot(out)).normalized()
	if z.length() < 0.5:
		z = y.cross(Vector3.RIGHT).normalized()
	return _at((a + b) * 0.5, Vector3(w, a.distance_to(b) * 1.06, h), Basis(y.cross(z), y, z))


func _make_chunks() -> void:
	var of := []
	for i in SEEDS.size() + 1:
		of.append({})
	var all := _block_cells()
	for c: Vector3i in all:
		var p: Vector3 = (Vector3(c) + Vector3.ONE * 0.5) * BV - thing.HALF
		var best := SEEDS.size()
		if maxf(absf(p.x), maxf(absf(p.y), absf(p.z))) > thing.PIECE * 0.5:
			var least := INF
			for i in SEEDS.size():
				var far := p.distance_to(SEEDS[i]) + 0.06 * (_r(c.x * 3 + i, c.y * 5 + c.z) - 0.5)
				if far < least:
					least = far
					best = i
		of[best][c] = all[c]
	for i in of.size():
		var cells: Dictionary = of[i]
		var lo := Vector3.INF
		var hi := -Vector3.INF
		for c: Vector3i in cells:
			lo = lo.min(Vector3(c))
			hi = hi.max(Vector3(c) + Vector3.ONE)
			# (Where it was torn from the rest it is rough, not white: a little frost, in patches.)
			for w: Vector3i in [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]:
				if all.has(c + w) and not cells.has(c + w):
					var t: Color = cells[c]
					t.a = maxf(t.a, 0.06 + 0.26 * pow(_r(c.x + c.y * 3, c.z * 7 + i), 2.0))
					cells[c] = t
		if i == SEEDS.size():
			for c: Vector3i in cells:                # (the last piece: its edges are seen)
				var rims := 0
				for axis in 3:
					rims += int(c[axis] == int(lo[axis]) or c[axis] == int(hi[axis]) - 1)
				if rims >= 2:
					cells[c].a = 0.45 + 0.4 * _r(c.x + c.z, c.y)
		var mid: Vector3 = (lo + hi) * 0.5 * BV - thing.HALF
		var mat := ShaderMaterial.new()
		mat.shader = CLEAR
		mat.set_shader_parameter("half_size", (hi - lo) * 0.5 * BV)
		var v := _shown(_hull(cells, BV, -thing.HALF - mid), mat)
		v.visible = false
		add_child(v)
		_chunks.append({"node": v, "mat": mat, "mid": mid, "half": (hi - lo) * 0.5 * BV})
	var heart := _blocks(_star_of(Vector3(0, 0, 0.02), Vector3.FORWARD, Vector3.ONE * 0.24, 0.40) + _star_of(Vector3(0, 0, -0.02), Vector3.BACK, Vector3.ONE * 0.24, 0.40), "ice")
	heart.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_chunks[-1].node.add_child(heart)


func _make_lantern() -> void:
	_lantern = Node3D.new()
	add_child(_lantern)
	var rows := []
	var iron := IRON.lightened(0.05)
	rows.append([_at(Vector3(0, 0.03, 0), Vector3(0.28, 0.06, 0.28)), iron, 0.0, 0.3])
	rows.append([_at(Vector3(0, 0.35, 0), Vector3(0.28, 0.05, 0.28)), iron, 0.0, 0.3])
	rows.append([_at(Vector3(0, 0.395, 0), Vector3(0.18, 0.05, 0.18)), iron, 0.0, 0.3])
	rows.append([_at(Vector3(0, 0.43, 0), Vector3(0.07, 0.04, 0.07)), iron, 0.0, 0.3])
	for i in 4:
		var t := Basis(Vector3.UP, PI * 0.5 * i)
		rows.append([_at(t * Vector3(0.115, 0.19, 0.115), Vector3(0.035, 0.28, 0.035)), iron, 0.0, 0.3])
		rows.append([_at(t * Vector3(0.10, 0.19, 0), Vector3(0.008, 0.26, 0.19), t), Color("ffcf86"), 1.5])
		rows.append([_at(t * Vector3(0.112, 0.19, 0), Vector3(0.012, 0.26, 0.018), t), iron, 0.0, 0.3])
	rows.append([_at(Vector3(0, 0.16, 0), Vector3(0.09, 0.14, 0.09)), Color("ffe3a8"), 4.5])
	_lantern.add_child(_blocks(rows))
	_fire = OmniLight3D.new()
	_fire.light_color = Color("ffae62")
	_fire.omni_range = 6.5
	_fire.omni_attenuation = 1.1
	_fire.position.y = 0.42
	_lantern.add_child(_fire)


# ------------------------------------------------------------------------------------------------------------- the lake

## Whether the voxel (i along x, k along z) of a slab of nx by nz is there: broken, not cut.
static func _there(i: int, k: int, nx: int, nz: int, own: int) -> bool:
	var far := nx - 1 - i
	if i < int(1.7 * _r(k / 2, own)) or far < int(3.2 * _r(k / 3, own + 3)) or k < int(2.6 * _r(i / 3, own + 5)) or nz - 1 - k < int(2.6 * _r(i / 3, own + 8)):
		return false
	return far + k > int(4.0 * _r(own, 1)) and far + nz - 1 - k > int(5.0 * _r(own, 2))


func _make_slabs() -> void:
	var noise := FastNoiseLite.new()
	noise.seed = 77
	noise.frequency = 1.1
	var flesh := StandardMaterial3D.new()
	flesh.vertex_color_use_as_albedo = true
	flesh.vertex_color_is_srgb = true
	flesh.roughness = 0.2
	flesh.cull_mode = BaseMaterial3D.CULL_DISABLED
	flesh.emission_enabled = true
	flesh.emission = Color("0c4a66")
	flesh.emission_energy_multiplier = 0.5
	for n in thing.slabs.size():
		var s: Dictionary = thing.slabs[n]
		var nx := roundi(float(s.wide) / SV)
		var nz := roundi(float(s.long) / SV)
		var cells := {}
		var mask := {}
		for i in nx:
			for k in nz:
				if not _there(i, k, nx, nz, n):
					continue
				mask[Vector2i(i, k)] = true
				var snow := noise.get_noise_3d(i * 0.05 + n * 7.0, 0.0, k * 0.05) + 0.34
				if i < 1 or i > nx - 3 or k < 2 or k > nz - 3:
					snow -= 0.45                     # (the wind has bared its rims)
				for j in 4:
					# (Its four layers are not broken off in one line.)
					if j < 3 and j > 0 and not mask.has(Vector2i(i, k)):
						continue
					var own := _r(i * 5 + j * 3 + n, k * 7 + j)
					var tint: Color
					if j == 3:
						tint = Color("e9f4fb").darkened(0.05 * own) if snow > 0.10 else Color("a9d6ea").lerp(Color("5fb0d2"), clampf(0.5 - snow * 2.0, 0.0, 1.0)).darkened(0.07 * own)
						tint.a = 0.04 if snow > 0.10 else 0.5
					elif j == 0:
						# (Its underside: blue black where it is thick, paler to its edge, with a few white seams that run up it.)
						tint = Color("0f3d5c").lerp(Color("3f9fc4"), clampf(0.10 + 0.75 * pow(float(i) / nx, 1.6) + (snow - 0.34) * 0.5 + 0.12 * (own - 0.5), 0.0, 1.0))
						if absf(noise.get_noise_2d(i * 0.16 + n * 31.0, k * 0.34)) < 0.022:
							tint = tint.lerp(Color("bfe6f5"), 0.7)
						tint.a = 0.8
					else:
						tint = Color("3c9cc4").lerp(Color("78c9e6"), 0.55 * own + 0.2 * (j - 1))
						tint.a = 1.0
					cells[Vector3i(i, j, k)] = Color(tint.srgb_to_linear(), tint.a)
		for c: Vector3i in cells.keys():           # (bites out of its broken edges, layer by layer)
			var out := int(not mask.has(Vector2i(c.x + 1, c.z))) + int(not mask.has(Vector2i(c.x, c.z + 1))) + int(not mask.has(Vector2i(c.x, c.z - 1)))
			if out > 0 and c.y != 2 and _r(c.x * 3 + c.y * 41, c.z * 5 + n) > 0.55:
				cells.erase(c)
		var mat := ShaderMaterial.new()
		mat.shader = SLAB
		mat.set_shader_parameter("wide", s.wide)
		var corner := Vector3(0, -4.0 * SV, -nz * SV * 0.5)
		var v := _shown(_hull(cells, SV, corner), mat, true)
		v.visible = false
		add_child(v)
		var hole := _hole(mask, Vector2(0, -nz * SV * 0.5), Vector3(s.wide * 0.5, 0, 0), Vector2(s.wide, s.long) + Vector2.ONE * 0.08, flesh)
		hole.node.transform = s.at
		add_child(hole.node)
		_slabs.append({"node": v, "mat": mat, "cells": cells, "whole": cells.duplicate(), "mask": mask, "corner": corner, "hole": hole, "nz": nz})
	# The block's own hole.
	var mask := {}
	var r := ceili(thing.PIT_R * 1.3 / SV)
	for i in range(-r, r):
		for k in range(-r, r):
			var p := Vector2(i + 0.5, k + 0.5) * SV
			if p.length() < thing.PIT_R * (1.0 + 0.16 * sin(p.angle() * 5.0 + 1.0) + 0.10 * sin(p.angle() * 11.0)):
				mask[Vector2i(i, k)] = true
	_pit = {"mask": mask, "hole": _hole(mask, Vector2.ZERO, Vector3.ZERO, Vector2.ONE * 2.5, flesh)}
	add_child(_pit.hole.node)


## The sides of a hole, as thick as the lake's ice, and the black water in it.
func _hole(mask: Dictionary, corner: Vector2, mid: Vector3, size: Vector2, flesh: Material) -> Dictionary:
	var holder := Node3D.new()
	holder.visible = false
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colours := PackedColorArray()
	for c: Vector2i in mask:
		for w: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			if mask.has(c + w):
				continue
			var m := corner + (Vector2(c) + Vector2.ONE * 0.5 + Vector2(w) * 0.5) * SV
			var t := Vector2(-w.y, w.x) * SV * 0.5
			var a := m - t
			var b := m + t
			for row: Array in [[0.0, -0.022, SNOW], [-0.022, -0.24, Color("57b4d6").darkened(0.25 * _r(c.x, c.y))]]:
				for p: Vector3 in [Vector3(a.x, row[0], a.y), Vector3(b.x, row[0], b.y), Vector3(b.x, row[1], b.y), Vector3(a.x, row[0], a.y), Vector3(b.x, row[1], b.y), Vector3(a.x, row[1], a.y)]:
					verts.append(p)
					normals.append(Vector3(-w.x, 0, -w.y))
					colours.append(row[2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	holder.add_child(_shown(mesh, flesh))
	var plane := PlaneMesh.new()
	plane.size = size
	var mat := ShaderMaterial.new()
	mat.shader = WATER
	var water := _shown(plane, mat)
	water.position = mid + Vector3.DOWN * 0.045
	holder.add_child(water)
	return {"node": holder, "mat": mat}


## The one picture the lake's sheet reads: where the cracks run and when, and which texel belongs to which hole.
func _lay_picture() -> void:
	var court: Node3D = thing.board.court
	if not court.has_method("sheet"):
		return
	_sheet = court.sheet()
	if _sheet == null:
		return
	var img := Image.create(SIDE, SIDE, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var bounds: Rect2 = court.bounds
	for k in thing.cracks.size():
		_crack(img, k, bounds)
	for n in _slabs.size():
		var s: Dictionary = thing.slabs[n]
		_stamp(img, _slabs[n].mask, s.at, Vector2(0, -int(_slabs[n].nz) * SV * 0.5), n + 1, s.crack, s.at.origin.length() + 1.5)
	_stamp(img, _pit.mask, Transform3D.IDENTITY, Vector2.ZERO, 20, 0, 0.0)
	_sheet.set_shader_parameter("tear", ImageTexture.create_from_image(img))
	var at: Vector3 = thing.global_position
	_sheet.set_shader_parameter("tear_at", Vector3(at.x - SIDE * TEXEL * 0.5, at.z - SIDE * TEXEL * 0.5, 1.0 / (SIDE * TEXEL)))
	_sheet.set_shader_parameter("tear_far", FAR)
	_sheet.set_shader_parameter("tear_mps", thing.num("crack_mps"))
	_sheet.set_shader_parameter("tear_s", -1.0)


func _crack(img: Image, k: int, bounds: Rect2) -> void:
	var a: float = thing.cracks[k]
	var jobs := [[thing.dir(a) * 0.5, a, 0.5, 10.6, 1.0, 0]]
	var seed_ := k * 101
	while not jobs.is_empty():
		var j: Array = jobs.pop_back()
		var p: Vector3 = j[0]
		var head: float = j[1]
		var gone: float = j[2]
		var twig: int = j[5]
		var step := 0.16
		var i := 0
		while gone < float(j[3]):
			i += 1
			seed_ += 1
			var q := p
			if twig == 0 and p.length() < 4.9:
				# (Beside the slabs it keeps to its line: that is what it says.)
				var far := p.length() + step
				q = thing.dir(a) * far + Vector3.UP.cross(thing.dir(a)) * (0.10 * (_r(seed_, 2) - 0.5))
			else:
				head = lerp_angle(head, j[1], 0.12) + 0.9 * (_r(seed_, 3) - 0.5)
				q = p + thing.dir(head) * step
			if not bounds.grow(-0.1).has_point(Vector2(q.x + thing.global_position.x, q.z + thing.global_position.z)):
				break
			var left := clampf((float(j[3]) - gone) / 5.0, 0.0, 1.0) * float(j[4])
			_line(img, p, q, k, gone, 0.016 + 0.040 * left)
			if twig < 2 and _r(seed_, 5) > (0.72 if p.length() > 4.9 else 0.80):
				var side := 1.0 if _r(seed_, 6) > 0.5 else -1.0
				var long := (0.35 + 0.5 * _r(seed_, 7)) if p.length() < 4.9 else (0.6 + 2.4 * _r(seed_, 7))
				jobs.append([q, head + side * (0.55 + 0.5 * _r(seed_, 8)), gone + step, gone + step + long, 0.5 * float(j[4]), twig + 1])
			p = q
			gone += step


func _line(img: Image, a: Vector3, b: Vector3, k: int, gone: float, half: float) -> void:
	var n := ceili(a.distance_to(b) / (TEXEL * 0.7))
	var wide := ceili((half + 0.03) / TEXEL)
	for i in n:
		var p := a.lerp(b, float(i) / n)
		var mid := Vector2i(floori(p.x / TEXEL) + SIDE / 2, floori(p.z / TEXEL) + SIDE / 2)
		for x in range(-wide, wide + 1):
			for z in range(-wide, wide + 1):
				var c := mid + Vector2i(x, z)
				if c.x < 0 or c.y < 0 or c.x >= SIDE or c.y >= SIDE:
					continue
				var far := Vector2((c.x - SIDE / 2 + 0.5) * TEXEL - p.x, (c.y - SIDE / 2 + 0.5) * TEXEL - p.z).length()
				var g := 1.0 if far < half else (0.30 if far < half + 0.028 else 0.0)
				var was := img.get_pixelv(c)
				if g > was.g:
					img.set_pixelv(c, Color(minf(1.0, (gone + a.distance_to(p)) / FAR), g, was.b, k / 255.0))


func _stamp(img: Image, mask: Dictionary, at: Transform3D, corner: Vector2, id: int, crack: int, gone: float) -> void:
	var back := at.affine_inverse()
	var lo := Vector2.INF
	var hi := -Vector2.INF
	for c: Vector2i in mask:
		for e: Vector2 in [Vector2.ZERO, Vector2.ONE]:
			var q := corner + (Vector2(c) + e) * SV
			var p := at * Vector3(q.x, 0, q.y)
			lo = lo.min(Vector2(p.x, p.z))
			hi = hi.max(Vector2(p.x, p.z))
	for x in range(floori(lo.x / TEXEL) - 2, ceili(hi.x / TEXEL) + 2):
		for z in range(floori(lo.y / TEXEL) - 2, ceili(hi.y / TEXEL) + 2):
			var px := Vector2i(x + SIDE / 2, z + SIDE / 2)
			if px.x < 0 or px.y < 0 or px.x >= SIDE or px.y >= SIDE:
				continue
			var p := back * Vector3((x + 0.5) * TEXEL, 0, (z + 0.5) * TEXEL)
			var c := Vector2i(((Vector2(p.x, p.z) - corner) / SV).floor())
			if not mask.has(c):
				continue
			var was := img.get_pixelv(px)
			var edge := false
			for w: Vector2 in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				edge = edge or not mask.has(Vector2i(((Vector2(p.x, p.z) + w * TEXEL * 1.9 - corner) / SV).floor()))
			if edge and id < 20 and was.g < 0.7:
				was = Color(minf(1.0, gone / FAR), 0.7, 0, crack / 255.0)
			img.set_pixelv(px, Color(was.r, was.g, id / 255.0, was.a))


# -------------------------------------------------------------------------------------------------------------- its play

func look(state: int, old: int) -> void:
	if state == thing.READY:
		mend()
		return
	if state == thing.LOOSE:
		_sound("world.iceblock_creak", thing.global_position + Vector3.UP * 2.2, -3.0)
		return
	if old in [thing.READY, thing.LOOSE]:
		_lay_star()
		_fall_from = thing.block(thing.num("land_s"))
		_lay_bits()
		_lay_cues()
		_mask = int(thing.extra) / thing.MASK                      # (what broke before he came is gone without a sound)
		for i in _slabs.size():
			if thing.broken(i):
				_stump(i)
		_age = thing.board.age_of(thing) - 0.02 if state == thing.ACTIVE else 1.0e6
		if _age < 0.3:
			_age = -0.01                                               # (he was here: he hears all of it)


func mend() -> void:
	_fresh()
	if _star != null:
		_star.queue_free()
		_star = null
	for c: Dictionary in _crumbs:
		(c.view as Node).queue_free()
	_crumbs.clear()
	_mask = 0
	_bits.clear()
	_drops.clear()
	if _bit_view != null:
		_bit_view.visible = false
	for s: Dictionary in _slabs:
		if s.cells.size() != s.whole.size():
			s.cells = s.whole.duplicate()
			(s.node as MeshInstance3D).mesh = _hull(s.cells, SV, s.corner)
	_hush(0.0)
	_age = 0.0
	draw(0.0)


func carve(at: Vector3, r: float, i: int) -> void:
	if i >= 0:
		var s: Dictionary = _slabs[i]
		var p: Vector3 = (((s.node as Node3D).global_transform.affine_inverse() * at) - s.corner) / SV
		if _bite(s.cells, p, r * 1.3 / SV):
			(s.node as MeshInstance3D).mesh = _hull(s.cells, SV, s.corner)
	elif block.visible:
		var p: Vector3 = (block.global_transform.affine_inverse() * at + thing.HALF) / BV
		if _bite(_cells, p, r / BV):
			block.mesh = _hull(_cells, BV, -thing.HALF)


static func _bite(cells: Dictionary, p: Vector3, r: float) -> bool:
	var n := cells.size()
	var near := Vector3i.MAX
	var least := INF
	for c: Vector3i in cells.keys():
		var far := (Vector3(c) + Vector3.ONE * 0.5).distance_to(p)
		if far < least:
			least = far
			near = c
		if far < r:
			cells.erase(c)
	if cells.size() == n and least < 3.0:
		cells.erase(near)
	return cells.size() != n


func _lay_cues() -> void:
	var num: Callable = thing.num
	var at: Vector3 = thing.global_position + Vector3.UP * 1.4
	_cues = [[0.0, "world.iceblock_hit", at, 0.0, 0.4]]
	if thing.held_up():
		_cues.append([0.4, "ward.crack", at, 0.0, 0.0])
		return
	_cues.append([num.call("slip_s"), "world.iceblock_slip", at + Vector3.UP * 0.8, 0.0, 0.18])
	_cues.append([num.call("slip_s") + 0.16, "world.iceblock_creak", at + Vector3.UP * 1.6, 0.0, 0.0])
	_cues.append([num.call("land_s"), "world.iceblock_boom", thing.global_position, 0.0, 1.0])
	_cues.append([num.call("land_s") + 0.10, "world.iceblock_run", thing.global_position, 0.0, 0.0])
	_cues.append([num.call("rear_s") + 0.05, "world.iceblock_water", thing.global_position + Vector3.UP * 0.5, 0.0, 0.0])
	for i in _slabs.size():
		_cues.append([thing.rears(i), "world.iceblock_slab", thing.global_transform * (thing.slabs[i].at.origin as Vector3) + Vector3.UP * 0.4, [-1.0, 0.0, -3.0][thing.slabs[i].ring], 0.16])
	_cues.append([num.call("fold_s") + 0.25, "world.iceblock_timber", at, 0.0, 0.25])
	_cues.append([num.call("slide_s") + 0.3, "world.iceblock_glide", thing.global_position + Vector3.UP * 0.3, 0.0, 0.0])
	_cues.append([num.call("slide_s") + 0.34 + num.call("glide_s") - 0.05, "world.iceblock_rest", at, 0.0, 0.0])


func _sound(ev: String, at: Vector3, db: float) -> void:
	var s: Variant = thing.board.court.sound
	if is_instance_valid(s):
		s.play(ev, at, "IceBlock", db)


func _shake(k: float, at: Vector3) -> void:
	var m: DuelMatch = thing.board._match
	var cam := get_viewport().get_camera_3d()
	if k <= 0.0 or not is_instance_valid(m) or cam == null or thing.board.court.prefers_reduced_motion():
		return
	var feel: Variant = m._feel()
	if feel != null:
		feel.add_trauma(k * clampf(1.4 - cam.global_position.distance_to(at) / 14.0, 0.0, 1.0))


## The silence after the boom: the music and the night go down by `k` (0: as they were).
func _hush(k: float) -> void:
	if k <= 0.0 and _bus.is_empty():
		return
	for b: String in ["Music", "Ambience"]:
		var i := AudioServer.get_bus_index(b)
		if i < 0:
			continue
		if not _bus.has(b):
			_bus[b] = AudioServer.get_bus_volume_db(i)
		AudioServer.set_bus_volume_db(i, float(_bus[b]) - 34.0 * k)
	if k <= 0.0:
		_bus.clear()


func _process(dt: float) -> void:
	if thing == null:
		return
	_idle += dt
	if thing.state in [thing.READY, thing.LOOSE]:
		draw(0.0)
	var now: int = int(thing.extra) / thing.MASK if thing.state in [thing.ACTIVE, thing.SPENT] else 0
	if now != _mask:
		for i in _slabs.size():
			if now & (1 << i) and not _mask & (1 << i):
				_shatter(i)
		_mask = now
	for c: Dictionary in _crumbs:
		if c.has("rows") and _idle - float(c.t) < 4.0:
			for i in c.rows.size():
				(c.view as MultiMeshInstance3D).multimesh.set_instance_transform(i, _bit(c.rows[i], _idle - float(c.t)))


func draw(age: float) -> void:
	var was := _age
	_age = age
	var on: bool = thing.state in [thing.ACTIVE, thing.SPENT]
	var held: bool = on and thing.held_up()
	var land: float = thing.num("land_s")
	var down := on and not held and age >= land
	if on and was < 1.0e5:
		if held and _cues.size() > 3:
			_lay_cues()
		for c: Array in _cues:
			if (was < float(c[0]) and age >= float(c[0]) and age - float(c[0]) < 0.35) or (c[0] == 0.0 and was < 0.0 and age >= 0.0):
				_sound(c[1], c[2], c[3])
				_shake(c[4], c[2])
		if not held:
			_hush(smoothstep(land + 0.12, land + 0.30, age) * (1.0 - smoothstep(thing.num("rear_s") - 0.05, thing.num("rear_s") + 1.5, age)))
	# The block, and the light in it.
	var breath := 1.0 + 0.10 * sin(_idle * 7.3) * sin(_idle * 4.1) + 0.05 * sin(_idle * 17.0)
	block.visible = not down
	_lantern.visible = not down
	_fire.light_energy = WARM * breath
	if not down:
		var sway := Transform3D.IDENTITY
		if not on:
			var top := Vector3.UP * (thing.APEX as float)
			sway = Transform3D(Basis(Vector3(0.6, 0, 0.8), 0.010 * sin(_idle * 0.9)), Vector3.ZERO)
			sway.origin = top - sway.basis * top
		block.transform = sway * thing.block(age)
		_rig.transform = sway * Transform3D(Basis(Vector3.UP, thing.yaw), Vector3.ZERO)
		_block_mat.set_shader_parameter("lamp", block.transform.affine_inverse() * Vector3(0, 0.25, 0))
		_block_mat.set_shader_parameter("lamp_power", 4.2 * breath * (1.0 + 1.2 * exp(-5.0 * age) if on else 1.0))
		_block_mat.set_shader_parameter("sheath", 0.85 * smoothstep(0.0, 0.4, age) if held else 0.0)
	_rime.visible = held
	if held:
		_rime.transform = Transform3D(Basis(Vector3.UP, thing.yaw), Vector3.ZERO)
	if _star != null and not down:
		_grow(was, age)
	_draw_arms(age, on, held)
	if not on or (age < 9.0 and (age < 0.1 or age > land)) or was > 1.0e5:
		for k in 3:
			for h in 2:
				_legs[k * 2 + h].transform = thing.leg(k, h, age)
	_draw_chunks(age, down)
	_draw_lake(age, on and not held, down)
	_draw_bits(age, on and not held, was > 1.0e5)
	_draw_puffs(age, on and not held)


func _grow(was: float, age: float) -> void:
	var mm := _star.multimesh
	if was > 0.0 and was < 1.0e5 and was > 1.3:
		return
	for i in _star_rows.size():
		var row: Array = _star_rows[i]
		var there := age >= float(row[4])
		if not there or was < float(row[4]) or was <= 0.05:
			mm.set_instance_transform(i, row[0] if there else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))


func _draw_arms(age: float, on: bool, held: bool) -> void:
	var s: float = thing.arm() if on and age < thing.num("pick_s") else 1.0
	var u: float = age - thing.num("slip_s")
	var fall: float = age - thing.num("fall_s")
	for k in 2:
		var mine := 1.0 if k == 0 else -1.0
		var a := 0.0
		if on and u > 0.0 and mine != s:
			a = mine * (0.34 + 0.45 * exp(-2.2 * u) * cos(9.0 * u) - 0.45 * exp(-12.0 * u))      # (the tooth that slipped: out, and swinging)
		if on and not held and fall > 0.0:
			a += mine * 0.16 * minf(fall * 6.0, 1.0) + 0.5 * exp(-1.3 * fall) * sin(7.0 * fall)
		_arms[k].transform = Transform3D(Basis(Vector3.BACK, a), Vector3(0, _pivot(), 0))
	if on and not held:
		# All that iron comes down with the legs, and lies across the heap.
		var t: float = age - thing.num("fold_s") - 0.10
		if t > 0.0:
			var lie := 1.0
			var low := minf(4.9 * t * t, 2.05)
			var k := clampf(t / sqrt(2.05 / 4.9), 0.0, 1.0)
			_rig.transform = Transform3D(Basis(Vector3.UP, thing.yaw) * Basis(Vector3(0.9, 0, 0.44).normalized(), lie * 1.36 * k * k), Vector3(0, 0, 0)) * Transform3D(Basis.IDENTITY, Vector3(0, -low - 0.95 * k * k, 0.35 * k))
		elif age > thing.num("fall_s"):
			_rig.transform = Transform3D(Basis(Vector3.UP, thing.yaw) * Basis(Vector3.RIGHT, 0.02 * sin(age * 5.0)), Vector3.ZERO)


func _draw_chunks(age: float, down: bool) -> void:
	var land: float = thing.num("land_s")
	var t := age - land
	var cold := _cold_at(age)
	for i in _chunks.size():
		var c: Dictionary = _chunks[i]
		var v: MeshInstance3D = c.node
		v.visible = down
		if not down:
			continue
		var from := _fall_from * Transform3D(Basis.IDENTITY, c.mid)
		if i == _chunks.size() - 1:
			var goal: Transform3D = thing.piece(age)
			if t < 0.5:
				var k := clampf(t / 0.5, 0.0, 1.0)
				goal = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(goal.basis.get_rotation_quaternion(), k)), from.origin.lerp(goal.origin, k) + Vector3.UP * 1.1 * k * (1.0 - k))
			v.transform = goal
			(c.mat as ShaderMaterial).set_shader_parameter("lamp", v.transform.basis.inverse() * (Vector3.DOWN * 0.5))
			(c.mat as ShaderMaterial).set_shader_parameter("lamp_power", 0.0)
			(c.mat as ShaderMaterial).set_shader_parameter("cold_power", 0.25 + 0.5 * cold)
			continue
		var rest: Array = RESTS[i]
		var turn := Basis(Vector3.UP, thing.yaw)
		var to := Transform3D(turn * Basis.from_euler(rest[1]), turn * rest[0])
		var k := clampf(t / (0.34 + 0.05 * i), 0.0, 1.0)
		var after := maxf(0.0, t - 0.34 - 0.05 * i)
		var rock := 0.10 * exp(-6.0 * after) * sin(19.0 * after) if after > 0.0 else 0.0
		var sink := -0.05 * smoothstep(0.0, 2.5, after)
		v.transform = Transform3D(Basis(from.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)) * Basis(Vector3.RIGHT, rock),
			from.origin.lerp(to.origin, 1.0 - (1.0 - k) * (1.0 - k)) + Vector3.UP * ((0.9 - 0.06 * i) * k * (1.0 - k) + sink))
		(c.mat as ShaderMaterial).set_shader_parameter("cold_power", 0.30 + 1.1 * cold)


## The light under the lake: it goes out with the lantern, comes back cold with the cracks, flares with every ring of slabs.
func _cold_at(age: float) -> float:
	var t: float = age - thing.num("land_s")
	if t < 0.0:
		return 0.0
	var k := 1.5 * exp(-9.0 * t) + 0.75 * smoothstep(0.08, 0.5, t) * exp(-0.55 * maxf(0.0, t - 0.5)) + 0.10
	for r in 3:
		var s: float = age - thing.num("rear_s") - r * thing.num("ring_s")
		if s > 0.0:
			k += 0.55 * exp(-2.6 * s)
	return k


func _draw_lake(age: float, on: bool, down: bool) -> void:
	var land: float = thing.num("land_s")
	var cold := _cold_at(age) if on else 0.0
	_cold.visible = down and cold > 0.02
	_cold.light_energy = 1.7 * cold
	if _sheet != null:
		_sheet.set_shader_parameter("tear_s", age - land if down else -1.0)
		if down and not has_meta(&"laid"):
			set_meta(&"laid", true)
			var crack_s := PackedFloat32Array()
			crack_s.resize(8)
			for k in thing.cracks.size():
				crack_s[k] = 0.07 * thing.turn_of(k)
			var hole_s := PackedFloat32Array()
			hole_s.resize(20)
			for i in _slabs.size():
				hole_s[i] = thing.rears(i) - land
			hole_s[19] = 0.0
			_sheet.set_shader_parameter("crack_s", crack_s)
			_sheet.set_shader_parameter("hole_s", hole_s)
		elif not down and has_meta(&"laid"):
			remove_meta(&"laid")
	_pit.hole.node.visible = down
	if down:
		_pit.hole.mat.set_shader_parameter("open_s", age - land)
		_pit.hole.mat.set_shader_parameter("glow_power", 0.9 * cold)
	for i in _slabs.size():
		var s: Dictionary = _slabs[i]
		var since: float = age - thing.rears(i) if on else -9.0
		var node: MeshInstance3D = s.node
		node.visible = since > -0.34 and not thing.broken(i) and down
		(s.hole.node as Node3D).visible = since >= 0.0
		if since > -0.34:
			if since < 2.5 or not s.get("still", false):
				node.transform = thing.slab(i, age)
				if since < 0.0:
					node.position.y += 0.004
				s.still = since > 2.5
			(s.mat as ShaderMaterial).set_shader_parameter("up_s", since)
			(s.mat as ShaderMaterial).set_shader_parameter("glow_power", 1.1 * exp(-1.1 * maxf(since, 0.0)) + 0.16)
		else:
			s.still = false
		if since >= 0.0:
			(s.hole.mat as ShaderMaterial).set_shader_parameter("open_s", since)
			(s.hole.mat as ShaderMaterial).set_shader_parameter("glow_power", 0.9 * exp(-1.0 * since) + 0.10)


# ------------------------------------------------------------------------------------------------------- what flies and falls

func _lay_bits() -> void:
	_bits.clear()
	_drops.clear()
	if _bit_view != null:
		_bit_view.queue_free()
		_bit_view = null
	if _drop_mesh == null:
		var wet := StandardMaterial3D.new()
		wet.vertex_color_use_as_albedo = true
		wet.vertex_color_is_srgb = true
		wet.roughness = 0.05
		wet.metallic_specular = 0.9
		wet.emission_enabled = true
		wet.emission = Color("0a3040")
		var one := BoxMesh.new()
		one.material = wet
		_drop_mesh = MultiMesh.new()
		_drop_mesh.transform_format = MultiMesh.TRANSFORM_3D
		_drop_mesh.use_colors = true
		_drop_mesh.mesh = one
		var dv := MultiMeshInstance3D.new()
		dv.multimesh = _drop_mesh
		dv.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dv.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		dv.custom_aabb = AABB(Vector3(-8, -1, -8), Vector3(16, 6, 16))
		add_child(dv)
	var star: Array = thing.star()
	var at: Transform3D = thing.block(0.0)
	var land: float = thing.num("land_s")
	for i in 34:                                 # (out of the star, back at him who made it)
		var out := (at.basis * (star[1] as Vector3)).rotated(Vector3.UP, 1.5 * (_r(i, 1) - 0.5))
		_bits.append({"t": 0.0, "p": at * ((star[0] as Vector3) + Vector3(_r(i, 2) - 0.5, _r(i, 3) - 0.5, _r(i, 4) - 0.5) * 0.3), "v": out * (1.0 + 2.6 * _r(i, 5)) + Vector3.UP * 1.9 * _r(i, 6), "s": Vector3.ONE * (0.02 + 0.05 * pow(_r(i, 7), 2.0))})
	if thing.held_up():
		_make_bits()
		return
	for i in 110:                                # (out of the block as it bursts)
		var a := TAU * _r(i, 1)
		var s := 0.03 + 0.13 * pow(_r(i, 7), 2.5)
		_bits.append({"t": land + 0.02 * _r(i, 9), "p": Vector3(cos(a) * 0.5 * _r(i, 2), 0.1 + 0.8 * _r(i, 3), sin(a) * 0.5 * _r(i, 2)), "v": Vector3(cos(a), 0, sin(a)) * (0.8 + 3.4 * _r(i, 5)) + Vector3.UP * (0.8 + 2.8 * _r(i, 6)), "s": Vector3(s, s * (0.5 + 0.5 * _r(i, 8)), s * 0.8)})
	for n in _slabs.size():
		var q: Dictionary = thing.slabs[n]
		var ts: float = thing.rears(n)
		for i in 9:                              # (splinters of its broken edge)
			var k := n * 50 + i
			var s := 0.03 + 0.07 * pow(_r(k, 7), 2.0)
			_bits.append({"t": ts + 0.05 * _r(k, 9), "p": (q.at as Transform3D) * Vector3(q.wide * (0.75 + 0.3 * _r(k, 1)), 0.02, q.long * (_r(k, 2) - 0.5)), "v": (q.at as Transform3D).basis * Vector3(1.3 * (_r(k, 3) - 0.75), 1.6 + 2.0 * _r(k, 4), 1.4 * (_r(k, 5) - 0.5)), "s": Vector3(s, s * 0.6, s)})
		for i in 44:                             # (and the water: off its high edge, off its face, in strings)
			var k := n * 70 + i
			var e := ts + 0.06 + 1.5 * pow(_r(k, 1), 1.7)
			var lifted: Transform3D = thing.slab(n, e)
			var local := Vector3(q.wide * (0.35 + 0.65 * sqrt(_r(k / 3, 2))), -0.26 if i % 3 > 0 else 0.02, q.long * (_r(k / 3, 3) - 0.5))
			var early := clampf(1.0 - (e - ts) / 0.4, 0.0, 1.0)
			_drops.append({"t": e, "p": lifted * local, "v": (q.at as Transform3D).basis * Vector3(-0.7 * early, 2.3 * early * _r(k, 4), 0.5 * (_r(k, 5) - 0.5)), "s": 0.022 + 0.030 * _r(k, 6), "c": Color("0d2b3c").lerp(Color("9fd4ea"), 0.85 * pow(_r(k, 8), 2.0))})
	_drop_mesh.instance_count = _drops.size()
	_drops.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.t < b.t)
	for i in _drops.size():
		_drop_mesh.set_instance_color(i, _drops[i].c)
		_drop_mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_make_bits()


func _make_bits() -> void:
	for i in _bits.size():
		var b: Dictionary = _bits[i]
		b.axis = Vector3(_r(i, 21) - 0.5, _r(i, 22) - 0.3, _r(i, 23) - 0.5).normalized()
		b.w = 4.0 + 12.0 * _r(i, 24)
	_bit_view = _blocks(_bits.map(func(b: Dictionary) -> Array: return [Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO), Color("bfe3f3").lerp(Color("6fbfe0"), _r(int(b.w * 100.0), 3)), 0.10]), "ice")
	_bit_view.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 8, 18))
	_bit_mesh = _bit_view.multimesh
	add_child(_bit_view)


## Thrown, one bounce, and then far along the ice, slower and slower.
static func _bit(b: Dictionary, t: float) -> Transform3D:
	if t < 0.0:
		return Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)
	var p: Vector3 = b.p
	var v: Vector3 = b.v
	var low: float = (b.s as Vector3).y * 0.5
	var h := maxf(0.0, p.y - low)
	var first := (v.y + sqrt(v.y * v.y + 19.6 * h)) / 9.8
	var flat := Vector3(v.x, 0, v.z)
	if t < first:
		return _at(p + v * t + Vector3.DOWN * 4.9 * t * t, b.s, Basis(b.axis, t * float(b.w)))
	var hop := 0.25 * (9.8 * first - v.y)
	var second := 2.0 * hop / 9.8
	var u := t - first
	var slide := flat * (1.0 - exp(-1.6 * u)) / 1.6 * 0.75
	var y := low + (maxf(0.0, hop * u - 4.9 * u * u) if u < second else 0.0)
	var flatten := clampf(u / maxf(second, 0.05), 0.0, 1.0)
	var spun := Basis(b.axis, first * float(b.w)).get_rotation_quaternion().slerp(Basis(Vector3.UP, float(b.w) + flat.length() * (1.0 - exp(-1.6 * u))).get_rotation_quaternion(), flatten)
	return _at(Vector3(p.x, 0, p.z) + flat * first + slide + Vector3.UP * y, b.s, Basis(spun))


func _draw_bits(age: float, on: bool, late: bool) -> void:
	if _bit_view == null:
		return
	_bit_view.visible = thing.state in [thing.ACTIVE, thing.SPENT]
	for i in _bits.size():
		var b: Dictionary = _bits[i]
		var t: float = age - float(b.t)
		if b.get("still", false) or (t < 0.0 and not late):
			continue
		_bit_mesh.set_instance_transform(i, _bit(b, t))
		b.still = t > 4.5
	if not on or _drop_mesh == null:
		return
	for i in _drops.size():
		var d: Dictionary = _drops[i]
		var t: float = age - float(d.t)
		if t < 0.0:
			break
		if d.get("gone", false):
			continue
		var p: Vector3 = (d.p as Vector3) + (d.v as Vector3) * t + Vector3.DOWN * 4.9 * t * t
		if p.y < -0.02:
			d.gone = true
			_drop_mesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
			continue
		var long := 1.0 + minf(absf((d.v as Vector3).y - 9.8 * t) * 0.9, 4.0)
		_drop_mesh.set_instance_transform(i, _at(p, Vector3(d.s, float(d.s) * long, d.s)))


func _puff(p: Vector3, size: float, alpha: float, seed_: float) -> void:
	if _n >= _steam.instance_count or alpha <= 0.004:
		return
	_steam.set_instance_transform(_n, Transform3D(Basis.from_scale(Vector3.ONE * size), p))
	_steam.set_instance_custom_data(_n, Color(seed_, minf(alpha, 1.0), 0.0, 0.0))
	_n += 1


## Powder: out of the star, a low ring as the block comes down, a breath out of each hole.
func _draw_puffs(age: float, on: bool) -> void:
	_n = 0
	if thing.state in [thing.ACTIVE, thing.SPENT] and age < 0.7:
		var at: Transform3D = thing.block(0.0)
		for i in 7:
			var out := at.basis * (thing.star()[1] as Vector3)
			_puff(at * (thing.star()[0] as Vector3) + out * age * (0.5 + _r(i, 1)) + Vector3(_r(i, 2) - 0.5, _r(i, 3) - 0.5, _r(i, 4) - 0.5) * (0.3 + age), 0.16 + 0.6 * age, 0.30 * (1.0 - age / 0.7), _r(i, 5))
	if on:
		var t: float = age - thing.num("land_s")
		if t > 0.0 and t < 1.5:
			for i in 90:
				var life := 0.6 + 0.9 * _r(i, 1)
				if t > life:
					continue
				var a := TAU * _r(i, 2)
				var go := 1.0 - exp(-5.0 * t)
				var high := i % 5 == 0
				var r := 0.5 + (0.5 + 2.1 * _r(i, 3)) * go * (0.35 if high else 1.0)
				_puff(Vector3(cos(a) * r, (0.3 + 1.5 * _r(i, 4)) * go if high else 0.10 + 0.22 * _r(i, 4) * go, sin(a) * r), (0.25 + 0.45 * _r(i, 5)) * (0.5 + go), 0.34 * pow(1.0 - t / life, 1.5), _r(i, 6))
		for n in _slabs.size():
			var s: float = age - thing.rears(n)
			if s < 0.0 or s > 1.1:
				continue
			var q: Dictionary = thing.slabs[n]
			for i in 6:
				var k := n * 9 + i
				_puff((q.at as Transform3D) * Vector3(q.wide * (0.2 + 0.7 * _r(k, 1)), 0.1 + 0.5 * s * _r(k, 2), q.long * (_r(k, 3) - 0.5)), 0.22 + 0.5 * s, 0.24 * pow(1.0 - s / 1.1, 1.5), _r(k, 4))
		var f: float = age - thing.num("fold_s") - 0.3
		if f > 0.0 and f < 1.2:
			for i in 24:
				var a := TAU * _r(i, 31)
				_puff(Vector3(cos(a), 0, sin(a)) * (0.5 + 1.1 * _r(i, 32) * (1.0 - exp(-4.0 * f))) + Vector3.UP * (0.3 + 0.8 * _r(i, 33)), 0.3 + 0.5 * f, 0.28 * (1.0 - f / 1.2), _r(i, 34))
	_steam.visible_instance_count = _n


# ---------------------------------------------------------------------------------------------------------- a slab breaks

## What is left of it at its foot.
func _stump(i: int) -> void:
	var s: Dictionary = _slabs[i]
	var low := {}
	for c: Vector3i in s.cells:
		if c.x < 1 + int(3.5 * _r(c.z / 2, i + 70)):
			low[c] = s.cells[c]
	var v := _shown(_hull(low, SV, s.corner), s.mat, true)
	v.transform = thing.slab(i, 1.0e4)
	add_child(v)
	_crumbs.append({"view": v, "t": -1.0e9})


func _shatter(i: int) -> void:
	var s: Dictionary = _slabs[i]
	var at: Transform3D = thing.slab(i, thing.board.age_of(thing))
	_stump(i)
	var rows := []
	var tints := []
	# In lumps of three voxels, each of its own colour: they slide off over the ice.
	for c: Vector3i in s.cells:
		if c.x % 3 != 1 or c.z % 3 != 1 or c.y % 2 != 0 or c.x < 3:
			continue
		var k := c.x * 31 + c.z * 7 + c.y
		rows.append({"p": at * ((Vector3(c) + Vector3.ONE * 0.5) * SV + (s.corner as Vector3)), "v": at.basis * Vector3(0.8 * (_r(k, 1) - 0.3), 2.4 * (_r(k, 2) - 0.5), 1.8 * (_r(k, 3) - 0.5)) + Vector3.UP * 1.2 * _r(k, 4),
			"s": Vector3(3.0, 2.0, 3.0) * SV * (0.55 + 0.5 * _r(k, 5)), "axis": Vector3(_r(k, 6) - 0.5, 0.3, _r(k, 7) - 0.5).normalized(), "w": 2.0 + 7.0 * _r(k, 8)})
		tints.append([Transform3D.IDENTITY, Color(s.cells[c], 1.0).linear_to_srgb(), 0.08])
	var v := _blocks(tints, "ice")
	v.custom_aabb = AABB(Vector3(-9, -1, -9), Vector3(18, 8, 18))
	add_child(v)
	_crumbs.append({"view": v, "rows": rows, "t": _idle})
	_sound("world.iceblock_slab", thing.global_transform * at.origin, 0.0)
