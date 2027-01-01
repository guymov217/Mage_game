extends RefCounted
## The graveyard's stone and bones as tools/gen_grave_art.py sculpted them: read once, their meshes made once, shared by every
## tomb. A part is drawn whole (`shown`), or lump by lump once it has burst, or cell by cell once something bit it (`bitten`:
## thing_cells.gd). What flies is a rubble body like any other (`fling`): it is counted, blown about and thrown.
const FILE := "res://art/voxel/grave_things.json"
const SHADER := preload("res://scripts/ordan/maps/things/grave_stone.gdshader")
const Cells := preload("res://scripts/ordan/maps/thing_cells.gd")
const SIDES := [Vector3.LEFT, Vector3.RIGHT, Vector3.DOWN, Vector3.UP, Vector3.FORWARD, Vector3.BACK]
const FRESH := 0.56             # a broken face against the weathered skin: raw stone is dark and dull, in every light
const BONES := ["skull", "ribs", "hips", "thighl", "thighr", "shinl", "shinr", "upperl", "upperr", "forel", "forer"]
static var _all := {}
static var _meshes := {}
static var _hulls := {}
static var _lists := {}
static var _mats := {}
static var _full := {}
static var _deep := {}            # cell -> depth, of the stone head, the only part anybody asks this of


static func part(id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(FILE))
	var p: Dictionary = _all[id]
	if p.has("i") and p.i is String:
		for key: String in ["i", "c", "l", "k", "w", "f"]:
			p[key] = Marshalls.base64_to_raw(p[key])
		p.at = Vector3(p.lo[0], p.lo[1], p.lo[2])
		for l: Dictionary in p.lumps:
			l.c = Vector3(l.c[0], l.c[1], l.c[2])
	return p


static func material(tiles := Vector2.ONE) -> ShaderMaterial:
	if not _mats.has(tiles):
		var m := ShaderMaterial.new()
		m.shader = SHADER
		m.set_shader_parameter("tiles", tiles)
		_mats[tiles] = m
	return _mats[tiles]


## The whole part, or (`n` >= 0) its lump `n` alone, about the lump's own middle.
static func mesh(id: String, n := -1) -> ArrayMesh:
	var key := "%s:%d" % [id, n]
	if _meshes.has(key):
		return _meshes[key]
	var p := part(id)
	var s: float = p.s
	var from: Vector3 = p.at - (p.lumps[n].c if n >= 0 else Vector3.ZERO)
	var ints: PackedByteArray = p.i
	var tint: PackedByteArray = p.c
	var of: PackedByteArray = p.l
	var wide: PackedByteArray = p.k
	var seen: PackedByteArray = p.w if n < 0 else p.f
	var skin: PackedByteArray = p.w
	var raw := not id in BONES
	var at := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var index := PackedInt32Array()
	for i in int(p.n):
		if seen[i] == 0 or (n >= 0 and of[i] != n):
			continue
		var h := 0.5 * s * wide[i]
		var mid := from + Vector3(ints.decode_s16(i * 6), ints.decode_s16(i * 6 + 2), ints.decode_s16(i * 6 + 4)) * s + Vector3.ONE * h
		var color := Color8(tint[i * 3], tint[i * 3 + 1], tint[i * 3 + 2]).srgb_to_linear()
		for q in 6:
			if seen[i] & (1 << q) == 0:
				continue
			var normal: Vector3 = SIDES[q]
			var u := Vector3(normal.y, normal.z, normal.x) * h
			var v := normal.cross(u)
			var o := mid + normal * h
			var first := at.size()
			var shade := color
			if raw and skin[i] & (1 << q) == 0:
				shade = color * (FRESH * (0.84 + 0.32 * fposmod(sin(i * 12.9898) * 437.58, 1.0)))
			at.append_array([o - u - v, o + u - v, o + u + v, o - u + v])
			normals.append_array([normal, normal, normal, normal])
			colors.append_array([shade, shade, shade, shade])
			uvs.append_array([Vector2.ZERO, Vector2(1, 0), Vector2.ONE, Vector2(0, 1)])
			index.append_array([first, first + 2, first + 1, first, first + 3, first + 2])
	var out := ArrayMesh.new()
	if not at.is_empty():
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = at
		a[Mesh.ARRAY_NORMAL] = normals
		a[Mesh.ARRAY_COLOR] = colors
		a[Mesh.ARRAY_TEX_UV] = uvs
		a[Mesh.ARRAY_INDEX] = index
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(0, material())
	_meshes[key] = out
	return out


static func shown(id: String, n := -1) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh(id, n)
	return m


## The hull of lump `n`, about the lump's own middle.
static func hull(id: String, n: int) -> ConvexPolygonShape3D:
	var key := "%s:%d" % [id, n]
	if not _hulls.has(key):
		var row: Dictionary = part(id).lumps[n]
		var points := PackedVector3Array()
		for i in range(0, row.h.size(), 3):
			points.append(Vector3(row.h[i], row.h[i + 1], row.h[i + 2]) - row.c)
		var shape := ConvexPolygonShape3D.new()
		shape.points = points
		_hulls[key] = shape
	return _hulls[key]


## How far `p` (the part's own frame) has to go straight away from the part's middle to be out of its stone; 0: it is out of it.
static func depth(id: String, p: Vector3) -> float:
	if not _full.has(id):
		var q := part(id)
		var full := {}
		var first := Vector3i((q.at / float(q.s)).round())
		for i in int(q.n):
			var at := first + Vector3i(q.i.decode_s16(i * 6), q.i.decode_s16(i * 6 + 2), q.i.decode_s16(i * 6 + 4))
			for x in q.k[i]:
				for y in q.k[i]:
					for z in q.k[i]:
						full[at + Vector3i(x, y, z)] = true
		_full[id] = full
	var in_: Dictionary = _full[id]
	var s: float = _all[id].s
	var way := p.normalized() if p.length() > 0.01 else Vector3.UP
	var out := 0.0
	for n in 60:
		var d := n * s * 0.5
		if d > out + 2.0 * s:
			break
		if in_.has(Vector3i(((p + way * d) / s).floor())):
			out = d + s * 0.5
	return out


## The same from the middle of the cell `p` lies in; each cell is walked from once only. For many points in a step.
static func head_depth(p: Vector3) -> float:
	var s: float = part("head").s
	var cell := Vector3i((p / s).floor())
	if not _deep.has(cell):
		_deep[cell] = depth("head", (Vector3(cell) + Vector3.ONE * 0.5) * s)
	return _deep[cell]


## One hull round the whole part, in the part's own frame.
static func husk(id: String) -> ConvexPolygonShape3D:
	if not _hulls.has(id):
		var points := PackedVector3Array()
		for row: Dictionary in part(id).lumps:
			for i in range(0, row.h.size(), 3):
				points.append(Vector3(row.h[i], row.h[i + 1], row.h[i + 2]))
		_hulls[id] = ConvexPolygonShape3D.new()
		_hulls[id].points = points
	return _hulls[id]


## The same part in cells that can be bitten out, without the lumps `less`.
static func bitten(id: String, less := []) -> Cells:
	if not _lists.has(id):
		var p := part(id)
		var list := []
		for i in int(p.n):
			var w: float = p.s * p.k[i]
			list.append([p.at + Vector3(p.i.decode_s16(i * 6), p.i.decode_s16(i * 6 + 2), p.i.decode_s16(i * 6 + 4)) * float(p.s) + Vector3.ONE * w * 0.5,
				Vector3.ONE * w, Color8(p.c[i * 3], p.c[i * 3 + 1], p.c[i * 3 + 2]).srgb_to_linear() * (1.0 if p.w[i] != 0 or id in BONES else FRESH)])
		_lists[id] = list
	var of: PackedByteArray = part(id).l
	var some: Array = _lists[id]
	if not less.is_empty():
		some = range(some.size()).filter(func(i: int) -> bool: return not of[i] in less).map(func(i: int) -> Array: return _lists[id][i])
	var out := Cells.new()
	out.material_override = material(Vector2(3, 2))
	out.set_cells(some)
	return out


## A rubble body of the lumps `list` of `id`, where they stood (`at`: the part's frame). Local to each machine, as all rubble is.
static func fling(court: Node3D, id: String, list: Array, at: Transform3D, v: Vector3, spin: Vector3, kg: float, body: Breakable.Piece = null) -> Breakable.Piece:
	var p := part(id)
	var litres := 0.0
	var mid := Vector3.ZERO
	for n: int in list:
		litres += float(p.lumps[n].v)
		mid += p.lumps[n].c * float(p.lumps[n].v)
	mid /= maxf(litres, 0.001)
	if body == null:
		body = Breakable.Piece.new()
	_outfit(body, kg)
	body.set_meta("litres", litres)
	court.add_child(body)
	body.global_transform = at.orthonormalized() * Transform3D(Basis.IDENTITY, mid)
	for n: int in list:
		dress(body, id, n, Transform3D(Basis.IDENTITY, p.lumps[n].c - mid))
	body.linear_velocity = v
	body.angular_velocity = spin
	ChunkSound.knocker(body, "stone", litres)
	Debris.count(body)
	return body


static func _outfit(body: RigidBody3D, kg: float) -> void:
	body.collision_layer = Breakable.LAYER_RUBBLE
	body.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	body.mass = kg
	body.continuous_cd = true
	body.linear_damp = 0.3
	body.angular_damp = 1.2
	var pm := PhysicsMaterial.new()
	pm.friction = 0.9
	pm.bounce = 0.08
	body.physics_material_override = pm
	body.set_meta("kind", "stone")
	body.add_to_group("ammo")


## Lump `n` of `id` onto `body`: its hull, and its look where anything is drawn.
static func dress(body: Node3D, id: String, n: int, at: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = hull(id, n)
	cs.transform = at
	body.add_child(cs)
	if DisplayServer.get_name() != "headless":
		var m := shown(id, n)
		m.transform = at
		body.add_child(m)
