extends Node3D
## The small matter of everything that breaks (docs/tech/destruction.md section 22): splinters, shards, sherds and stone
## chips. One pool a shape, one draw each; a piece's flight is a sum the shader does (shaders/smash_matter.gdshader), so
## a thousand of them cost nothing a frame and nothing at all once they lie. They touch nothing: no wizard, no spell and
## no rubble feels them, and each peer has its own. They stay where they fell for as long as the court stands (it is their
## parent), a later blow or blast nearby kicks them again, and when a pool is full the oldest sink away.
const SHADER := preload("res://shaders/smash_matter.gdshader")
const DUST := preload("res://shaders/smash_dust.gdshader")
const G := 9.8
const BOUNCE := 0.3
const KEEP := 0.42
const SKID := 5.0
## What lies on the floor is a little proud of it.
const LIFT := 0.006

static var _meshes := {}

var clock := 0.0
var pools := {}                  # shape -> {mm, mat, head, sent: [[from, velocity, t0, drop, basis, colour]], fade}
var dust := {}                   # {mm, mat, node, head, until}: the puffs
var cues: Array = []             # [when, Callable]: what is heard as something lands
var _busy_until := 0.0


## The court's own (made the first time something in it breaks); null where nothing is drawn.
static func of(b: Node3D) -> Node3D:
	if Breakable.quiet or DisplayServer.get_name() == "headless" and not b.has_meta(&"smash_look"):
		return null
	var top: Node3D = b
	while top.get_parent() is Node3D:
		top = top.get_parent()
	var found := top.get_node_or_null(^"SmashMatter") as Node3D
	if found != null and not found.is_queued_for_deletion():
		return found
	var m: Node3D = new()
	m.name = "SmashMatter"
	m.top_level = true
	top.add_child(m)
	return m


var made := 0   # all it ever sent (tests, probes)


func room() -> int:
	return maxi(60, Tuning.i("smash.pool") / (3 if is_instance_valid(Fx.current) and Fx.current.quality == "low" else 1))


func _pool(shape: String) -> Dictionary:
	if pools.has(shape):
		return pools[shape]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = mesh_of(shape)
	mm.instance_count = room()
	mm.visible_instance_count = 0
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	mat.set_shader_parameter(&"glint", 1.0 if shape == "shard" else 0.0)
	mat.set_shader_parameter(&"rough", {"shard": 0.12, "sliver": 0.12, "sherd": 0.6}.get(shape, 0.88))
	var mi := MultiMeshInstance3D.new()
	mi.name = shape.capitalize()
	mi.multimesh = mm
	mi.material_override = mat
	mi.custom_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 30, 80))
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	pools[shape] = {"mm": mm, "mat": mat, "head": 0, "sent": [], "oldest": -100.0}
	return pools[shape]


## One piece leaves `from` (world) at `v`, `after` seconds from now, over a floor at `floor_y`. `size` is its length, width
## and thickness; `yaw` how it will lie. Returns when it is down.
func send(shape: String, from: Vector3, v: Vector3, floor_y: float, size: Vector3, yaw: float, tint: Color, after := 0.0) -> float:
	var q := _pool(shape)
	var mm: MultiMesh = q.mm
	var pose := Basis(Vector3.UP, yaw).scaled_local(Vector3(size.x, size.z, size.y))
	var drop := maxf(0.0, from.y - floor_y - size.z * 0.5 - LIFT)
	var row := [from, v, clock + after, drop, pose, tint]
	var i: int = q.head
	made += 1
	if i < (q.sent as Array).size():
		q.sent[i] = row
	else:
		(q.sent as Array).append(row)
		mm.visible_instance_count = (q.sent as Array).size()
	q.head = (i + 1) % mm.instance_count
	_write(mm, i, row)
	var down := clock + after + fall_s(v.y, drop)
	_busy_until = maxf(_busy_until, down + 1.6)
	set_process(true)
	return down


## A breath of dust leaves `from` at `v`, `after` seconds from now, over a floor at `floor_y`: it slows, spreads to twice
## `wide` metres, thins and is gone after `life`. One draw for all of them, and no work a frame either.
func puff(from: Vector3, v: Vector3, floor_y: float, wide: float, life: float, tint: Color, thick: float, after := 0.0) -> void:
	if dust.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.use_custom_data = true
		var quad := QuadMesh.new()
		mm.mesh = quad
		mm.instance_count = 160
		mm.visible_instance_count = 0
		var mat := ShaderMaterial.new()
		mat.shader = DUST
		var mi := MultiMeshInstance3D.new()
		mi.name = "Dust"
		mi.multimesh = mm
		mi.material_override = mat
		mi.custom_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 30, 80))
		mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		dust = {"mm": mm, "mat": mat, "node": mi, "head": 0, "until": 0.0}
	var mm: MultiMesh = dust.mm
	var i: int = dust.head
	dust.head = (i + 1) % mm.instance_count
	mm.visible_instance_count = maxi(mm.visible_instance_count, i + 1)
	# (Not a pose: its size, how high it is over the floor, how long it lasts.)
	mm.set_instance_transform(i, Transform3D(Basis(Vector3(wide, from.y - floor_y, life), Vector3(0, 1, 0), Vector3(0, 0, 1)), from))
	mm.set_instance_custom_data(i, Color(v.x, v.y, v.z, clock + after))
	mm.set_instance_color(i, Color(tint.r, tint.g, tint.b, thick))
	dust.until = maxf(dust.until, clock + after + life)
	_busy_until = maxf(_busy_until, dust.until)
	(dust.node as Node3D).visible = true
	set_process(true)


func _write(mm: MultiMesh, i: int, row: Array) -> void:
	mm.set_instance_transform(i, Transform3D(row[4], row[0]))
	mm.set_instance_custom_data(i, Color(row[1].x, row[1].y, row[1].z, row[2]))
	mm.set_instance_color(i, Color(row[5].r, row[5].g, row[5].b, row[3]))


static func fall_s(up: float, drop: float) -> float:
	return (up + sqrt(up * up + 2.0 * G * drop)) / G


## How far along the floor it goes in all for each m/s it leaves with.
static func carry(up: float, drop: float) -> float:
	return fall_s(up, drop) + KEEP * (2.0 * BOUNCE * sqrt(up * up + 2.0 * G * drop) / G + 1.0 / SKID)


## Where a piece is at `at` seconds of the clock (the shader's own sum).
static func where(row: Array, at: float) -> Vector3:
	var v: Vector3 = row[1]
	var t: float = at - float(row[2])
	var hit := sqrt(v.y * v.y + 2.0 * G * float(row[3]))
	var down := (v.y + hit) / G
	var a := clampf(t, 0.0, down)
	var p: Vector3 = row[0] + v * a + Vector3.DOWN * 0.5 * G * a * a
	var hop := 2.0 * BOUNCE * hit / G
	var b := clampf(t - down, 0.0, hop)
	p += Vector3(v.x, 0, v.z) * KEEP * b + Vector3.UP * (BOUNCE * hit * b - 0.5 * G * b * b)
	var c := maxf(0.0, t - down - hop)
	return p + Vector3(v.x, 0, v.z) * KEEP * (1.0 - exp(-SKID * c)) / SKID


## A blow or a blast here: what lies within `r` hops away from it, again by its own flight.
func kick(at: Vector3, r: float, speed: float) -> int:
	var n := 0
	for shape: String in pools:
		var q: Dictionary = pools[shape]
		for i in (q.sent as Array).size():
			var row: Array = q.sent[i]
			if clock - float(row[2]) < 1.0 or float(row[2]) < float(q.oldest):
				continue
			var p := where(row, clock)
			var off := Vector3(p.x - at.x, 0, p.z - at.z)
			var far := off.length()
			if far > r or absf(p.y - at.y) > r:
				continue
			var k := speed * (1.0 - far / r)
			if k < 0.3:
				continue
			var floor_y: float = (row[0] as Vector3).y - float(row[3])
			var lay: Vector3 = Vector3(p.x, floor_y, p.z)
			q.sent[i] = [lay, off / maxf(far, 0.05) * k * 0.7 + Vector3.UP * k * (0.5 + 0.3 * fposmod(i * 0.618, 1.0)), clock, 0.0, row[4], row[5]]
			_write(q.mm, i, q.sent[i])
			n += 1
	if n > 0:
		_busy_until = maxf(_busy_until, clock + 2.5)
		set_process(true)
	return n


func count() -> int:
	var n := 0
	for shape: String in pools:
		n += (pools[shape].sent as Array).size()
	return n


## `what` happens `after` seconds from now by the court's own time (a slowed or paused fight waits with it).
func later(after: float, what: Callable) -> void:
	cues.append([clock + after, what])
	set_process(true)


func _process(dt: float) -> void:
	clock += dt
	for i in range(cues.size() - 1, -1, -1):
		if clock >= float(cues[i][0]):
			var what: Callable = cues[i][1]
			cues.remove_at(i)
			if what.is_valid():
				what.call()
	var fading := false
	for shape: String in pools:
		var q: Dictionary = pools[shape]
		var sent: Array = q.sent
		if sent.size() == (q.mm as MultiMesh).instance_count:
			# A tenth of the pool is kept empty ahead of the next to leave: those sink away first.
			var next: Array = sent[(int(q.head) + sent.size() / 10) % sent.size()]
			var goal := float(next[2])
			if goal > float(q.oldest) and clock - goal > 0.5:
				var from := maxf(float(q.oldest), float(sent[q.head][2]) - 0.6)
				q.oldest = minf(goal, from + dt * maxf(1.0, (goal - from) / 1.2))
				fading = true
		(q.mat as ShaderMaterial).set_shader_parameter(&"now", clock)
		(q.mat as ShaderMaterial).set_shader_parameter(&"oldest", q.oldest)
	if not dust.is_empty():
		(dust.mat as ShaderMaterial).set_shader_parameter(&"now", clock)
		(dust.node as Node3D).visible = clock < float(dust.until)
	if clock > _busy_until and cues.is_empty() and not fading:
		set_process(false)


# ------------------------------------------------------------------------------------------------ the shapes (one metre long, wide and thick)

static func mesh_of(shape: String) -> Mesh:
	if _meshes.has(shape):
		return _meshes[shape]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match shape:
		"splinter":
			# Torn along the grain: thick in the middle, two uneven points, stepped as everything here is.
			_brick(st, Vector3(-0.08, 0, 0), Vector3(0.46, 1.0, 1.0))
			_brick(st, Vector3(0.24, 0.14, 0.1), Vector3(0.24, 0.66, 0.62))
			_brick(st, Vector3(0.43, 0.24, 0.2), Vector3(0.14, 0.34, 0.3))
			_brick(st, Vector3(-0.38, -0.2, -0.14), Vector3(0.24, 0.5, 0.56))
		"plank":
			# A board torn off its nails: three laths of one width, each broken where it liked.
			_brick(st, Vector3(-0.02, 0, -0.33), Vector3(0.80, 1.0, 0.34))
			_brick(st, Vector3(0.0, 0, 0.0), Vector3(1.0, 1.0, 0.34))
			_brick(st, Vector3(-0.11, 0, 0.33), Vector3(0.68, 1.0, 0.34))
		"rubble":
			# A broken building stone: two faces still dressed, the rest torn off.
			_hull(st, [Vector3(-0.5, -0.5, -0.5), Vector3(0.5, -0.5, -0.42), Vector3(0.42, -0.5, 0.5), Vector3(-0.44, -0.5, 0.36),
				Vector3(-0.5, 0.42, -0.5), Vector3(0.36, 0.5, -0.4), Vector3(0.2, 0.36, 0.3), Vector3(-0.4, 0.5, 0.1)])
		"shard":
			_prism(st, [Vector2(-0.5, -0.28), Vector2(0.1, -0.5), Vector2(0.5, 0.18), Vector2(-0.16, 0.5)])
		"sliver":
			_prism(st, [Vector2(-0.5, -0.3), Vector2(0.5, 0.0), Vector2(-0.3, 0.5)])
		"sherd":
			# A bent piece of a pot's wall: three facets round.
			for k in 3:
				var a := (k - 1) * 0.62
				var at := Vector3(sin(a) * 0.52, cos(a) * 0.9 - 0.62, 0)
				_brick(st, at, Vector3(0.36, 0.34, 1.0 - 0.24 * absf(k - 1.0) - 0.12 * k), Basis(Vector3.BACK, -a))
		_:
			# Stone: a lump with its corners off.
			_hull(st, [Vector3(-0.5, -0.4, -0.2), Vector3(-0.1, -0.5, -0.5), Vector3(0.46, -0.44, -0.26), Vector3(0.4, -0.5, 0.36), Vector3(-0.3, -0.42, 0.5),
				Vector3(-0.32, 0.3, -0.3), Vector3(0.2, 0.5, -0.2), Vector3(0.36, 0.2, 0.2), Vector3(-0.1, 0.42, 0.34)])
	var m := st.commit()
	_meshes[shape] = m
	return m


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	for p: Vector3 in [a, b, c]:
		st.add_vertex(p)


static func _brick(st: SurfaceTool, at: Vector3, s: Vector3, frame := Basis.IDENTITY) -> void:
	for face in 6:
		var ax := face >> 1
		var n := Vector3.ZERO
		n[ax] = 1.0 if face % 2 == 0 else -1.0
		var u := Vector3.ZERO
		u[(ax + 1) % 3] = 1.0
		var w := n.cross(u)
		var q := [n - u - w, n - u + w, n + u + w, n + u - w].map(func(p: Vector3) -> Vector3: return at + frame * (p * s * 0.5))
		_tri(st, q[0], q[1], q[2])
		_tri(st, q[0], q[2], q[3])


static func _prism(st: SurfaceTool, ring: Array) -> void:
	var n := ring.size()
	for i in range(1, n - 1):
		for y: float in [0.5, -0.5]:
			_tri(st, Vector3(ring[0].x, y, ring[0].y), Vector3(ring[i].x, y, ring[i].y), Vector3(ring[i + 1].x, y, ring[i + 1].y))
	for i in n:
		var a: Vector2 = ring[i]
		var b: Vector2 = ring[(i + 1) % n]
		_tri(st, Vector3(a.x, -0.5, a.y), Vector3(b.x, -0.5, b.y), Vector3(b.x, 0.5, b.y))
		_tri(st, Vector3(a.x, -0.5, a.y), Vector3(b.x, 0.5, b.y), Vector3(a.x, 0.5, a.y))


static func _hull(st: SurfaceTool, pts: Array) -> void:
	# (Few points: a face is every triangle none of them stands proud of.)
	for i in pts.size():
		for j in range(i + 1, pts.size()):
			for k in range(j + 1, pts.size()):
				var n: Vector3 = (pts[j] - pts[i]).cross(pts[k] - pts[i])
				if n.length() < 0.0001:
					continue
				n = n.normalized()
				var hi := 0
				var lo := 0
				for p: Vector3 in pts:
					var d := n.dot(p - pts[i])
					hi += int(d > 0.0005)
					lo += int(d < -0.0005)
				if hi == 0 or lo == 0:
					_tri(st, pts[i], pts[j], pts[k])
