extends Node3D
## The small matter of everything that breaks (docs/tech/destruction.md section 22): splinters, shards, sherds, stone chips
## and loose pages. One pool a shape, one draw each; a piece's flight is a sum the shader does (shaders/smash_matter.gdshader),
## so a thousand of them cost nothing a frame and nothing at all once they lie. None is big enough to read as an object
## (`smash.bit_max_m`: what is bigger is a body, smash_loose.gd); no spell and no rubble feels them, a wizard or a wall in
## their way stops them (smash_ground.gd), and each peer has its own. They stay where they fell for as long as the court
## stands (it is their parent), a later blow or blast nearby kicks them again, what loses the thing it lay on falls on
## (`unsettle`), and when a pool is full the oldest sink away.
const SHADER := preload("res://shaders/smash_matter.gdshader")
const DUST := preload("res://shaders/smash_dust.gdshader")
const Ground := preload("res://scripts/destruction/smash_ground.gd")
const SHAPES := ["splinter", "plank", "rubble", "chip", "shard", "sliver", "sherd", "page", "book"]
const G := 9.8
## Loose paper: it drifts down, and lies where it comes down.
const PAPER_G := 1.5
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
var _gone_boxes: Array = []      # where something they may lie on has just gone
var _unsettle_at := -1.0
var _warm := 0


## The court's own (made the first time something in it breaks); null where nothing is drawn.
static func of(b: Node3D) -> Node3D:
	if Breakable.quiet or DisplayServer.get_name() == "headless" and not b.has_meta(&"smash_look"):
		return null
	var top := _top_of(b)
	var found := top.get_node_or_null(^"SmashMatter") as Node3D
	if found != null and not found.is_queued_for_deletion():
		return found
	var m: Node3D = new()
	m.name = "SmashMatter"
	m.top_level = true
	top.add_child(m)
	return m


static func _top_of(b: Node3D) -> Node3D:
	var top := b
	while top.get_parent() is Node3D:
		top = top.get_parent()
	return top


## A court is built: its pools and their two shaders are made and drawn once, nothing of them to be seen, before anything in
## it breaks (the first smash of a session would else make them in the frame of the blow).
static func prepare(court: Node3D) -> void:
	if not is_instance_valid(court) or not court.is_inside_tree():
		return
	var m := of(court)
	if m == null or m._warm > 0 or not m.pools.is_empty():
		return
	for shape: String in SHAPES:
		var mm: MultiMesh = m._pool(shape).mm
		mm.set_instance_custom_data(0, Color(0, 0, 0, 1.0e9))
		mm.visible_instance_count = 1
	var puffs: MultiMesh = m._puffs().mm
	puffs.set_instance_transform(0, Transform3D(Basis(Vector3(0.1, 0.1, 0.1), Vector3.UP, Vector3.BACK), Vector3.ZERO))
	puffs.set_instance_custom_data(0, Color(0, 0, 0, 1.0e9))
	puffs.visible_instance_count = 1
	(m.dust.node as Node3D).visible = true
	m._warm = 4
	m.set_process(true)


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
	if shape == "page":
		mat.set_shader_parameter(&"fall", PAPER_G)
		mat.set_shader_parameter(&"paper", 1.0)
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
	size *= minf(1.0, most_m(shape) / maxf(0.001, size[size.max_axis_index()]))
	var pose := Basis(Vector3.UP, yaw).scaled_local(Vector3(size.x, size.z, size.y))
	var drop := maxf(0.0, from.y - floor_y - size.z * 0.5 - LIFT)
	var g := PAPER_G if shape == "page" else G
	var far := carry(v.y, drop, g)
	var row := [from, v, clock + after, drop, pose, tint, Vector3(from.x + v.x * far, from.y - drop, from.z + v.z * far), g]
	var i: int = q.head
	made += 1
	if i < (q.sent as Array).size():
		q.sent[i] = row
	else:
		(q.sent as Array).append(row)
		mm.visible_instance_count = (q.sent as Array).size()
	q.head = (i + 1) % mm.instance_count
	_write(mm, i, row)
	var down := clock + after + fall_s(v.y, drop, g)
	_busy_until = maxf(_busy_until, down + 1.6)
	set_process(true)
	return down


## The longest a drawn bit may be (m): thin wood, and anything thicker. More than that is an object, and a body.
static func most_m(shape: String) -> float:
	return float(Tuning.arr("smash.bit_max_m")[0 if shape in ["splinter", "plank"] else 1])


func _puffs() -> Dictionary:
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
		dust = {"mm": mm, "mat": mat, "node": mi, "head": 0, "until": 0.0, "made": 0}
	return dust


## A breath of dust leaves `from` at `v`, `after` seconds from now, over a floor at `floor_y`: it slows, spreads to twice
## `wide` metres, thins and is gone after `life`. One draw for all of them, and no work a frame either.
func puff(from: Vector3, v: Vector3, floor_y: float, wide: float, life: float, tint: Color, thick: float, after := 0.0) -> void:
	_puffs()
	dust.made = int(dust.made) + 1
	life = Tuning.f("fx.dust_gone_s") * clampf(life / 1.8, 0.55, 1.0)     # (what is asked for is how long by the others; none stands there)
	var mm: MultiMesh = dust.mm
	var i: int = dust.head
	dust.head = (i + 1) % mm.instance_count
	mm.visible_instance_count = maxi(mm.visible_instance_count, i + 1)
	# (Not a pose: its size, how high it is over the floor, how long it lasts.)
	mm.set_instance_transform(i, Transform3D(Basis(Vector3(wide, from.y - floor_y, life), Vector3(0, 1, 0), Vector3(0, 0, 1)), from))
	mm.set_instance_custom_data(i, Color(v.x, v.y, v.z, clock + after))
	mm.set_instance_color(i, Color(tint.r, tint.g, tint.b, thick * Tuning.f("fx.dust_thin")))
	dust.until = maxf(dust.until, clock + after + life)
	_busy_until = maxf(_busy_until, dust.until)
	(dust.node as Node3D).visible = true
	set_process(true)


func _write(mm: MultiMesh, i: int, row: Array) -> void:
	mm.set_instance_transform(i, Transform3D(row[4], row[0]))
	mm.set_instance_custom_data(i, Color(row[1].x, row[1].y, row[1].z, row[2]))
	mm.set_instance_color(i, Color(row[5].r, row[5].g, row[5].b, row[3]))


static func fall_s(up: float, drop: float, g := G) -> float:
	return (up + sqrt(up * up + 2.0 * g * drop)) / g


## How far along the floor it goes in all for each m/s it leaves with.
static func carry(up: float, drop: float, g := G) -> float:
	return fall_s(up, drop, g) + KEEP * (2.0 * (BOUNCE if g == G else 0.0) * sqrt(up * up + 2.0 * g * drop) / g + 1.0 / SKID)


## Where a piece is at `at` seconds of the clock (the shader's own sum).
static func where(row: Array, at: float) -> Vector3:
	var v: Vector3 = row[1]
	var t: float = at - float(row[2])
	var g: float = row[7]
	var back := BOUNCE if g == G else 0.0
	var hit := sqrt(v.y * v.y + 2.0 * g * float(row[3]))
	var down := (v.y + hit) / g
	var a := clampf(t, 0.0, down)
	var p: Vector3 = row[0] + v * a + Vector3.DOWN * 0.5 * g * a * a
	var hop := 2.0 * back * hit / g
	var b := clampf(t - down, 0.0, hop)
	p += Vector3(v.x, 0, v.z) * KEEP * b + Vector3.UP * (back * hit * b - 0.5 * g * b * b)
	var c := maxf(0.0, t - down - hop)
	return p + Vector3(v.x, 0, v.z) * KEEP * (1.0 - exp(-SKID * c)) / SKID


## A blow or a blast here: what lies within `r` hops away from it, again by its own flight.
func kick(at: Vector3, r: float, speed: float) -> int:
	var n := 0
	var ground: Ground = null
	for shape: String in pools:
		var q: Dictionary = pools[shape]
		for i in (q.sent as Array).size():
			var row: Array = q.sent[i]
			if clock - float(row[2]) < 1.0 or float(row[2]) < float(q.oldest) or absf((row[6] as Vector3).x - at.x) > r or absf((row[6] as Vector3).z - at.z) > r:
				continue
			var p := where(row, clock)
			var off := Vector3(p.x - at.x, 0, p.z - at.z)
			var far := off.length()
			if far > r or absf(p.y - at.y) > r:
				continue
			var k := speed * (1.0 - far / r)
			if k < 0.3:
				continue
			if ground == null:
				ground = Ground.of(get_world_3d(), at.y + r, at.y - r)
				ground.look(at + Vector3.UP * 0.25, Vector3.RIGHT)
			var g: float = row[7]
			var v := (off / maxf(far, 0.05) * k * 0.7 + Vector3.UP * k * (0.5 + 0.3 * fposmod(i * 0.618, 1.0))) * (1.0 if g == G else 0.45)
			_again(q, i, p, ground.lay(p + Vector3.UP * 0.03, v, g), ground.floor_y, clock)
			n += 1
	if n > 0:
		_busy_until = maxf(_busy_until, clock + 2.5)
		set_process(true)
	return n


## Bit `i` of a pool leaves again from where it lies, for a floor at `floor_y`.
func _again(q: Dictionary, i: int, lies: Vector3, v: Vector3, floor_y: float, when: float) -> void:
	var row: Array = q.sent[i]
	var g: float = row[7]
	var thick: float = (row[4] as Basis).y.length() * 0.5 + LIFT
	var drop := maxf(0.0, lies.y - thick - floor_y)
	var far := carry(v.y, drop, g)
	q.sent[i] = [lies, v, when, drop, row[4], row[5], Vector3(lies.x + v.x * far, lies.y - drop, lies.z + v.z * far), g]
	_write(q.mm, i, q.sent[i])
	_busy_until = maxf(_busy_until, when + fall_s(v.y, drop, g) + 1.6)
	set_process(true)


## This prop, or this block, is gone: what lay on it falls, a moment from now, to what is under it.
static func unsettle(b: Breakable) -> void:
	if not b.is_inside_tree():
		return
	var m := _top_of(b).get_node_or_null(^"SmashMatter")
	if m == null or m.is_queued_for_deletion() or m.made == 0:
		return
	var box := b.local_box if b.local_box.size != Vector3.ZERO else Breakable.Smash._box_of(b)
	m._gone_boxes.append((b.global_transform * box).grow(0.3))
	if m._unsettle_at < 0.0:
		m._unsettle_at = m.clock + 0.05
		m.set_process(true)


func _settle_again() -> void:
	var boxes := _gone_boxes
	_gone_boxes = []
	_unsettle_at = -1.0
	var ground: Ground = null
	for shape: String in pools:
		var q: Dictionary = pools[shape]
		for i in (q.sent as Array).size():
			var row: Array = q.sent[i]
			if float(row[2]) < float(q.oldest):
				continue
			var lies: Vector3 = row[6]
			for box: AABB in boxes:
				if not box.has_point(lies):
					continue
				if ground == null:
					ground = Ground.of(get_world_3d(), 0.0, lies.y)
				var y := ground._ray(lies.x, lies.z, lies.y + 0.02)
				var stood := lies.y - (row[4] as Basis).y.length() * 0.5 - LIFT
				if y < stood - 0.03:   # (with no floor left under it at all, out of sight)
					if clock < float(row[2]) + fall_s((row[1] as Vector3).y, float(row[3]), row[7]):
						# (Still on its way: it only has further to go.)
						var drop := float(row[3]) + stood - y
						var far := carry((row[1] as Vector3).y, drop, row[7])
						row[3] = drop
						row[6] = Vector3((row[0] as Vector3).x + (row[1] as Vector3).x * far, (row[0] as Vector3).y - drop, (row[0] as Vector3).z + (row[1] as Vector3).z * far)
						_write(q.mm, i, row)
						_busy_until = maxf(_busy_until, float(row[2]) + fall_s((row[1] as Vector3).y, drop, row[7]) + 1.6)
					else:
						_again(q, i, where(row, clock), Vector3.ZERO, y, clock + 0.12 * fposmod(i * 0.618, 1.0))
				break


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
	if _unsettle_at >= 0.0 and clock >= _unsettle_at:
		_settle_again()
	if _warm > 0:
		_warm -= 1
		if _warm == 0:
			for shape: String in pools:
				(pools[shape].mm as MultiMesh).visible_instance_count = (pools[shape].sent as Array).size()
			if int(dust.made) == 0:
				(dust.mm as MultiMesh).visible_instance_count = 0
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
		(dust.node as Node3D).visible = clock < float(dust.until) or _warm > 0
	if clock > _busy_until and cues.is_empty() and not fading and _warm == 0 and _unsettle_at < 0.0:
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
		"book":
			_brick(st, Vector3.ZERO, Vector3.ONE)
		"page":
			# A leaf, a little curled along its length.
			for k in 4:
				_brick(st, Vector3((k - 1.5) * 0.25, 0.5 * absf(k - 1.5) - 0.2, 0), Vector3(0.26, 0.5, 1.0), Basis(Vector3.BACK, (k - 1.5) * 0.02))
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
