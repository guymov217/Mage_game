extends RefCounted
## The small whole things that come off what breaks, each a body of its own (docs/tech/destruction.md 22): single books off
## a shelf, what stood on a table, a few of a crate's boards, a few of a wall's stones. They are real: they meet the floor,
## the rubble and the wizards, they lie about and later blows move them, and they are the same on every peer (seeded by the
## prop's number, counted by the crowd the break was told with). What is smaller than they are is drawn only
## (smash_matter.gd). One of them, the lightest or the roundest, is the LAST: it goes up highest, or rolls on longest.
const Matter := preload("res://scripts/destruction/smash_matter.gd")
const LOOK := preload("res://shaders/smash_loose.gdshader")
## What stands on these is no part of their boards: whatever of them is not of wood comes off as it is.
const LAID := ["lib_table"]
## A shelf's row of books, by its piece's name.
const ROW := "bk"

static var _things := {}      # "shape:tint" -> its mesh
static var _look: ShaderMaterial
static var _forms := {}       # shape -> its corners [points, normals]
static var _bound := {}       # "model:row" -> its books' colours
static var _cut := {}         # model -> {"rest": {piece: Mesh}, "mats": {piece: [Material]}, "things": [[mesh, box]]}
static var last_s := 0.0      # when the last thing of the last break comes down (s after it)


static func many(base: int, crowd: int) -> int:
	return clampi(int(round(minf(base, Tuning.f("smash.loose_max")) / (1.0 + 0.5 * maxf(0.0, crowd - 1.0)))), 1, 40)


# ------------------------------------------------------------------------------------------------ one of them

static func material() -> ShaderMaterial:
	if _look == null:
		_look = ShaderMaterial.new()
		_look.shader = LOOK
	return _look


static func _form(what: String) -> Array:
	if not _forms.has(what):
		var arrays := Matter.mesh_of(what).surface_get_arrays(0)
		_forms[what] = [arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL]]
	return _forms[what]


## Read and cut when a map gets such a prop (Breakable.warm), not in the first blow to one.
static func ready(model: String) -> void:
	for what: String in ["plank", "rubble", "shard"]:
		_form(what)
	if model in LAID:
		laid(model)


## A metre-long, wide and thick thing in one colour (a book in its cover's, its leaves pale), shared by all of that colour.
static func mesh_of(what: String, tint: Color) -> Mesh:
	var c := Color(snappedf(tint.r, 0.02), snappedf(tint.g, 0.02), snappedf(tint.b, 0.02))
	var key := "%s:%.2f:%.2f:%.2f" % [what, c.r, c.g, c.b]
	if _things.has(key):
		return _things[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	if what == "book":
		st.set_color(c)
		Matter._brick(st, Vector3(0, 0.42, 0), Vector3(1.0, 0.16, 1.0))
		Matter._brick(st, Vector3(0, -0.42, 0), Vector3(1.0, 0.16, 1.0))
		Matter._brick(st, Vector3(0, 0, -0.45), Vector3(1.0, 1.0, 0.1))
		st.set_color(Color(0.50, 0.42, 0.28))
		Matter._brick(st, Vector3(0, 0, 0.02), Vector3(0.93, 0.7, 0.88))
		st.set_color(Color(0.42, 0.27, 0.06))
		for x: float in [-0.3, 0.3]:
			Matter._brick(st, Vector3(x, 0, -0.48), Vector3(0.05, 1.04, 0.09))
	else:
		var pts: PackedVector3Array = _form(what)[0]
		var nor: PackedVector3Array = _forms[what][1]
		st.set_color(c)
		for i in pts.size():
			st.set_normal(nor[i])
			st.add_vertex(pts[i])
	var m := st.commit()
	m.surface_set_material(0, material())
	_things[key] = m
	return m


## One of them, at `xf` (world), of `size` (long, thick, wide), leaving at `v` and turning at `w`. `round_` rolls.
static func thing(b: Breakable, mesh: Mesh, scaled: Vector3, size: Vector3, kg: float, xf: Transform3D, v: Vector3, w: Vector3, role := "loose", round_ := false) -> RigidBody3D:
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	p.mass = maxf(0.3, kg)
	p.continuous_cd = true
	p.linear_damp = 0.05
	p.angular_damp = 1.1 if round_ else 0.5
	var pm := PhysicsMaterial.new()
	pm.friction = 0.8
	pm.bounce = 0.12
	p.physics_material_override = pm
	p.set_meta(&"smash_size", size)
	p.set_meta(&"smash_role", role)
	if b.kind in ["wood", "straw"]:
		p.set_meta(&"smash_wood", true)
	var cs := CollisionShape3D.new()
	if round_:
		var ball := SphereShape3D.new()
		ball.radius = (size.x + size.y + size.z) / 6.0
		cs.shape = ball
	else:
		var bs := BoxShape3D.new()
		bs.size = size.max(Vector3.ONE * 0.02)
		cs.shape = bs
	p.add_child(cs)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.scale = scaled
	p.add_child(mi)
	var holder: Node = b._pieces_of if is_instance_valid(b._pieces_of) else b.get_parent()
	holder.add_child(p)
	p.global_transform = xf
	p.linear_velocity = v.limit_length(7.5)
	p.angular_velocity = w.limit_length(14.0)
	Debris.count(p)
	return p


static func _spin(rng: RandomNumberGenerator, k: float) -> Vector3:
	return Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * k


static func _down_s(p: RigidBody3D, foot: float) -> void:
	last_s = maxf(last_s, Matter.fall_s(p.linear_velocity.y, maxf(0.0, p.global_position.y - foot)))


# ------------------------------------------------------------------------------------------------ books

static func is_row(b: Breakable, i: int) -> bool:
	return not b.masonry and i < b._chunks.size() and is_instance_valid(b._chunks[i].node) and String(b._chunks[i].node.name).ends_with(ROW)


## The rows of books a blow at `p` (its frame) empties: a strong one every row within reach, a lesser one the shelf it met.
static func rows(b: Breakable, p: Vector3, strong: bool, crowd: int) -> Array:
	var out := []
	for i in b._chunks.size():
		if b._chunks[i].alive and is_row(b, i):
			var box: AABB = (b._chunks[i].node as MeshInstance3D).mesh.get_aabb()
			var far := (p.clamp(box.position, box.end) - p).length()
			if far < (1.6 if strong else 0.8):
				out.append([far, i])
	out.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
	return out.slice(0, maxi(2, int(ceilf((12.0 if strong else 4.0) / (1.0 + 0.5 * maxf(0.0, crowd - 1.0)))))).map(func(x): return x[1])


## Rows of books come off their shelves book by book: the nearest to the blow first and fastest, out of the side they stood
## on. `n` of them are bodies, the rest small ones and loose pages (`draw`: called with what each is, SmashMatter's).
static func spill(b: Breakable, ids: Array, at: Vector3, d: Vector3, n: int, rng: RandomNumberGenerator, power: float, draw: Callable, last := true) -> void:
	if ids.is_empty():
		return
	var flat := Vector3(d.x, 0, d.z)
	var foot := b.global_position.y
	var boxes := ids.map(func(i): return (b._chunks[i].node as MeshInstance3D).mesh.get_aabb())
	var top := 0
	for k in ids.size():
		if (boxes[k] as AABB).position.y > (boxes[top] as AABB).position.y:
			top = k
	var turned := b.global_basis.orthonormalized()
	for q in n:
		var end := last and q == n - 1
		var k := top if end else q % ids.size()
		var box: AABB = boxes[k]
		var tall := clampf(box.size.y * rng.randf_range(0.62, 0.85), 0.2, 0.36)
		var size := Vector3(tall, rng.randf_range(0.045, 0.085), tall * rng.randf_range(0.66, 0.78))
		var here := b.to_local(at)
		var x := lerpf(box.position.x + 0.1, box.end.x - 0.1, rng.randf())
		if q % 3 != 0:
			x = clampf(here.x + rng.randfn(0.0, 0.5), box.position.x + 0.1, box.end.x - 0.1)
		var from := b.to_global(Vector3(x, box.position.y + tall * 0.5 + 0.02, box.get_center().z))
		var out := turned.z * (1.0 if box.get_center().z >= -0.02 else -1.0)
		var near := exp(-from.distance_to(at) / 0.9)
		var v := (out * rng.randf_range(0.9, 2.4) + flat * rng.randf_range(0.0, 1.0) + turned.x * rng.randf_range(-0.7, 0.7)) * (0.55 + 0.75 * near) * power + Vector3.UP * (rng.randf_range(0.0, 1.1) + 1.0 * near) * power
		var w := _spin(rng, 15.0)
		if end:
			# (The one last book: up over everything, and down when all of it lies.)
			v = out * 1.35 + flat * 0.3 + Vector3.UP * (3.4 + 1.2 * power)
			w = turned.x * 4.0 + Vector3.UP * 1.5
		# (It stood on its shelf spine out.)
		var pose := turned * Basis(Vector3(0, 1, 0), Vector3(1, 0, 0), Vector3(0, 0, -1)).orthonormalized()
		var tints := bindings(b.model, ids[k])
		var tint := tints[rng.randi() % tints.size()]
		var p := thing(b, mesh_of("book", tint), Vector3(size.x, size.y, size.z), size, size.x * size.y * size.z * 620.0, Transform3D(pose, from), v, w, "last" if end else "loose")
		if end:
			p.linear_damp = 0.0
		_down_s(p, foot)
	for k in ids.size():
		draw.call(ids[k], boxes[k])


## The bindings' colours of a row (linear), as many of each as the row has of it, a little richer than on the shelf: its
## cloth without the gaps between the books and the gold on their spines. The leaves are of another stuff.
static func bindings(model: String, i: int) -> PackedColorArray:
	var key := "%s:%d" % [model, i]
	if _bound.has(key):
		return _bound[key]
	var out := PackedColorArray()
	var meshes: Array = Breakable.template(model).get("meshes", [])
	if i >= 0 and i < meshes.size() and meshes[i] is Mesh:
		var mesh: Mesh = meshes[i]
		for s in mesh.get_surface_count():
			var stuff := mesh.surface_get_material(s)
			if stuff == null or not stuff.resource_name.begins_with("cloth"):
				continue
			var c: Variant = mesh.surface_get_arrays(s)[Mesh.ARRAY_COLOR]
			if not c is PackedColorArray:
				continue
			for k in range(0, (c as PackedColorArray).size(), maxi(1, (c as PackedColorArray).size() / 120)):
				var one: Color = c[k]
				var top := maxf(one.r, maxf(one.g, one.b))
				if top > 0.035 and top < 0.13 and minf(one.r, minf(one.g, one.b)) < top * 0.62:
					out.append(Color(one.r, one.g, one.b) * clampf(0.17 / top, 1.0, 3.2))
	if out.is_empty():
		out.append(Color(0.12, 0.06, 0.035))
	_bound[key] = out
	return out


# ------------------------------------------------------------------------------------------------ boards and stones

## A few of a small wooden thing's boards, or of a wall's stones, out of the pieces that rained: `n`, the last of them last.
static func bits(b: Breakable, ids: Array, at: Vector3, d: Vector3, n: int, rng: RandomNumberGenerator, tint: Callable) -> void:
	if ids.is_empty():
		return
	var wood: bool = b.kind in ["wood", "straw"]
	var pane: bool = b.kind in ["glass", "ice"]
	var flat := Vector3(d.x, 0, d.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
	var density: float = Breakable.KINDS.get(b.kind, Breakable.KINDS.stone).density
	for q in n:
		var end := q == n - 1 and not pane
		var i: int = ids[q % ids.size()]
		var box: AABB = (b._chunks[i].node as MeshInstance3D).mesh.get_aabb()
		var from := b.to_global(box.position + box.size * Vector3(rng.randf_range(0.2, 0.8), rng.randf_range(0.3, 0.9), rng.randf_range(0.2, 0.8)))
		var out := (from - at) * Vector3(1, 0, 1)
		var near := exp(-out.length() / 0.6)
		var size: Vector3
		if wood:
			size = Vector3(rng.randf_range(0.38, 0.58), rng.randf_range(0.022, 0.032), rng.randf_range(0.10, 0.14))
		elif pane:
			size = Vector3(rng.randf_range(0.24, 0.36), 0.02 if b.kind == "glass" else 0.05, rng.randf_range(0.2, 0.3))
		else:
			size = Vector3(rng.randf_range(0.21, 0.30), rng.randf_range(0.15, 0.2), rng.randf_range(0.16, 0.22))
		var side := flat.cross(Vector3.UP) * (1.0 if q % 2 == 0 else -1.0)
		var v := out.limit_length(1.0) * rng.randf_range(1.0, 2.4) + side * rng.randf_range(0.3, 1.3) + flat * rng.randf_range(0.8, 2.2 + 1.6 * near) + Vector3.UP * rng.randf_range(1.0, 2.6 + 1.2 * near)
		if pane:
			v = Vector3(v.x * 0.7, v.y * 0.35, v.z * 0.7)
		var w := _spin(rng, 16.0)
		var rolls := false
		if end and wood:
			# (The one last board: straight up out of it, end over end.)
			v = flat * 0.7 + side * 0.6 + Vector3.UP * 5.0
			w = side * 9.0 + Vector3.UP * 1.5
		elif end:
			# (The one last stone: the round one, rolling on when all the rest lies.)
			size = Vector3(0.22, 0.2, 0.2)
			rolls = true
			v = flat * 2.6 + side * 1.1 + Vector3.UP * 1.6
			w = Vector3.UP.cross(v) / 0.1
		var p := thing(b, mesh_of("plank" if wood else ("shard" if pane else "rubble"), tint.call(i)), size, size, size.x * size.y * size.z * 1000.0 * density,
			Transform3D(Basis.from_euler(_spin(rng, 6.0)), from), v, w, "last" if end else "loose", rolls)
		if end:
			p.linear_damp = 0.55 if rolls else 0.0
		_down_s(p, b.global_position.y)
		if rolls:
			# (It rolls on when all the rest lies, but not for ever.)
			p.angular_damp = 1.4
			(p as Breakable.Piece).age = 3.0
			last_s = maxf(last_s, 1.6)


# ------------------------------------------------------------------------------------------------ what stood on it

## The things on it, each cut out of the pieces it was drawn with, once a model: {rest, mats, things}.
static func laid(model: String) -> Dictionary:
	if _cut.has(model):
		return _cut[model]
	var out := {"rest": {}, "mats": {}, "things": []}
	_cut[model] = out
	var t := Breakable.template(model)
	if not model in LAID or t.is_empty():
		return out
	const Q := 0.025
	var tris := []          # [piece, surface, first corner's index in its list]
	var lists := {}         # "piece:surface" -> [V, N, C, I]
	var parent := []
	var at := {}
	for i in (t.meshes as Array).size():
		var mesh: Mesh = t.meshes[i]
		for s in mesh.get_surface_count():
			var mat: Material = t.mats[i][s] if s < (t.mats[i] as Array).size() else null
			var label := mesh.surface_get_material(s)
			if label == null or label.resource_name.begins_with("wood") or mat == null:
				continue
			var a := mesh.surface_get_arrays(s)
			lists["%d:%d" % [i, s]] = a
			var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for k in range(0, idx.size(), 3):
				var me := tris.size()
				tris.append([i, s, k])
				parent.append(me)
				for c in 3:
					var key := Vector3i((pts[idx[k + c]] / Q).round())
					if at.has(key):
						parent[_root(parent, me)] = _root(parent, at[key])
					else:
						at[key] = me
	var groups := {}
	for k in tris.size():
		var r := _root(parent, k)
		if not groups.has(r):
			groups[r] = []
		groups[r].append(tris[k])
	var taken := {}
	for r: int in groups:
		var box := AABB()
		var first := true
		for tri: Array in groups[r]:
			var a: Array = lists["%d:%d" % [tri[0], tri[1]]]
			for c in 3:
				var p: Vector3 = a[Mesh.ARRAY_VERTEX][a[Mesh.ARRAY_INDEX][tri[2] + c]]
				box = AABB(p, Vector3.ZERO) if first else box.expand(p)
				first = false
		if (groups[r] as Array).size() < 14 or box.size[box.size.max_axis_index()] < 0.08:
			continue
		var by := {}
		for tri: Array in groups[r]:
			taken["%d:%d:%d" % tri] = true
			var key := "%d:%d" % [tri[0], tri[1]]
			if not by.has(key):
				by[key] = []
			by[key].append(tri[2])
		out.things.append([_thing_mesh(t, lists, by, box), box])
	# The pieces without them; where each lay, the wood it lay on.
	var touched := {}
	for key: String in taken:
		touched[int(key.get_slice(":", 0))] = true
	for i: int in touched:
		var mesh: Mesh = t.meshes[i]
		var rest := ArrayMesh.new()
		var mats := []
		for s in mesh.get_surface_count():
			var a := mesh.surface_get_arrays(s)
			if lists.has("%d:%d" % [i, s]):
				var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var keep := PackedInt32Array()
				for k in range(0, idx.size(), 3):
					if not taken.has("%d:%d:%d" % [i, s, k]):
						keep.append_array(idx.slice(k, k + 3))
				if keep.is_empty():
					continue
				a[Mesh.ARRAY_INDEX] = keep
			rest.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			mats.append(t.mats[i][s])
		out.rest[i] = rest
		out.mats[i] = mats
	return out


static func _root(parent: Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]
		i = parent[i]
	return i


## One of them about its own middle, closed underneath (it was never seen from there).
static func _thing_mesh(t: Dictionary, lists: Dictionary, by: Dictionary, box: AABB) -> Mesh:
	var mid := box.get_center()
	var m := ArrayMesh.new()
	var low := {}           # how low it reaches along its length: its underside follows what it lay on
	for key: String in by:
		var a: Array = lists[key]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k: int in by[key]:
			for c in 3:
				var i: int = a[Mesh.ARRAY_INDEX][k + c]
				var p: Vector3 = a[Mesh.ARRAY_VERTEX][i]
				st.set_normal(a[Mesh.ARRAY_NORMAL][i])
				st.set_color(a[Mesh.ARRAY_COLOR][i])
				st.add_vertex(p - mid)
				var x := roundi(p.x / 0.025)
				low[x] = minf(low.get(x, INF), p.y)
		st.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, t.mats[int(key.get_slice(":", 0))][int(key.get_slice(":", 1))])
	var under := SurfaceTool.new()
	under.begin(Mesh.PRIMITIVE_TRIANGLES)
	under.set_color(Color(0.10, 0.06, 0.035))
	var xs := low.keys()
	xs.sort()
	for k in xs.size() - 1:
		var y := maxf(low[xs[k]], low[xs[k + 1]]) - mid.y
		var wide: float = (xs[k + 1] - xs[k]) * 0.025
		Matter._brick(under, Vector3(xs[k] * 0.025 + wide * 0.5 - mid.x, y + 0.006, 0), Vector3(wide, 0.012, box.size.z))
	under.commit(m)
	m.surface_set_material(m.get_surface_count() - 1, material())
	return m


## What stood on it flies off it: each its own body, up and away from the blow. One of them, the smallest that is not
## flat, last. `strong` or it only slides off.
static func laid_off(b: Breakable, at: Vector3, d: Vector3, strong: bool, crowd: int, rng: RandomNumberGenerator) -> void:
	var cut := laid(b.model)
	if (cut.things as Array).is_empty():
		return
	for i: int in cut.rest:
		if i < b._chunks.size() and b._chunks[i].alive and is_instance_valid(b._chunks[i].node):
			var mi: MeshInstance3D = b._chunks[i].node
			for s in mi.get_surface_override_material_count():
				mi.set_surface_override_material(s, null)
			mi.mesh = cut.rest[i]
			for s in (cut.mats[i] as Array).size():
				mi.set_surface_override_material(s, cut.mats[i][s])
	var flat := Vector3(d.x, 0, d.z)
	flat = flat.normalized() if flat.length() > 0.05 else Vector3.ZERO
	var end := -1
	for k in (cut.things as Array).size():
		var s: Vector3 = (cut.things[k][1] as AABB).size
		if s.y > 0.1 and (end < 0 or s.length() < (cut.things[end][1] as AABB).size.length()):
			end = k
	for k in mini((cut.things as Array).size(), many(8, crowd) + 1):
		var box: AABB = cut.things[k][1]
		var from := b.to_global(box.get_center())
		var near := exp(-from.distance_to(at) / 1.0)
		var side := flat.cross(Vector3.UP) * (1.0 if (from - at).dot(flat.cross(Vector3.UP)) > 0.0 else -1.0)
		var v := flat * rng.randf_range(0.8, 1.6) * (0.6 + near) + side * rng.randf_range(0.3, 1.1) + Vector3.UP * (rng.randf_range(1.8, 2.6) + 1.4 * near)
		var w := _spin(rng, 13.0)
		if not strong:
			v = flat * 0.7 + side * 0.5 + Vector3.UP * 0.7
			w *= 0.3
		if k == end:
			v = flat * 0.5 + side * 1.0 + Vector3.UP * (4.9 if strong else 2.2)
			w = side * 7.0 + Vector3.UP * 2.0
		var p := thing(b, cut.things[k][0], Vector3.ONE, box.size * 0.92, clampf(box.get_volume() * 260.0, 0.4, 5.0), Transform3D(b.global_basis.orthonormalized(), from), v, w, "last" if k == end else "loose")
		if k == end:
			p.linear_damp = 0.0
		_down_s(p, b.global_position.y)
