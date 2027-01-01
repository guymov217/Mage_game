class_name Debris
extends Node
## The rubble's budgets (docs/tech/destruction.md section 7.3-7.4):
##   - every rubble body (a chunk piece, a falling block, a shaft's band, a stump) is counted here (`count`);
##   - LIVE (moving) bodies are at most debris.live_max: past it the OLDEST moving one that lies on ground is fixed where it
##     is now, a slow one first, then what is within debris.air_fix_max_m of ground is set down on it. Only a social room's
##     furniture (meta `whole_fall`: the fall is the show) may be debris.live_burst more, and finishes its flight;
##   - nothing is ever fixed in mid-air. Ground is the world, a heap, or a piece that was itself fixed on ground: never a
##     piece that still moves or waits, and never a man (`stood_on`: the solver's own contacts, seen from below). And what
##     lay on something that has gone (a table broken under it, a piece picked up, ice thawed) falls after it (`_wake`);
##   - LYING bodies are at most Breakable.CAP (CAP_LOW at low quality): the oldest sinks into the floor over
##     debris.sink_s with a puff (never a pop);
##   - every debris.merge_every_s, bodies at rest longer than debris.merge_after_s that share a debris.merge_cell_m cell
##     (at least debris.merge_min of them) merge into a HEAP: one static body with their shapes and, drawn, one merged
##     mesh; debris.merge_per_tick pieces a step. A heap counts as its pieces in CAP. `take` gives a piece back.
## Without a map's Debris (Wrecksmith's arena, older tests) `count` is the old CAP and nothing else.

static var current: Debris = null

var live: Array = []        # moving bodies, oldest first
var heaps: Array = []       # StaticBody3D
var live_peak := 0          # the most moving at once after the budget (tests)
var merged_n := 0
var sunk_n := 0
var _merge_t := 0.0
var _merge_todo: Array = [] # [cell key, Array of pieces] waiting to merge
var _sinking: Array = []    # {n, t, y0}
var _clock := 0.0           # its own time (s): when each body was first seen lying
var _lying_since := {}      # instance id -> _clock
const UNDER_N := 3          # lying pieces looked under a time (`_look_under`)
static var smashes := false # only where an aimed throw of the social rooms has smashed something (PartySmash.show)
var _turn_p := 0
var _turn_m := 0
var _moved := {}            # a piece's instance id -> the heap that holds its solids now


static func attach(holder: Node) -> Debris:
	var d := Debris.new()
	d.name = "Debris"
	holder.add_child(d)
	return d


func _ready() -> void:
	current = self
	smashes = false
	process_physics_priority = 13
	# (What will be seen of a break is made with the court, not in the first blow.)
	(func() -> void: Breakable.Smash.SmashMatter.prepare(get_parent() as Node3D)).call_deferred()


func _exit_tree() -> void:
	if current == self:
		current = null


static func _cap() -> int:
	return Breakable.CAP_LOW if (Fx.current != null and Fx.current.quality == "low") else Breakable.CAP


## A new rubble body: counted with the pieces (CAP), and with the moving ones (the live budget).
static func count(p: Node) -> void:
	Breakable.pieces = Breakable.pieces.filter(func(x): return is_instance_valid(x))
	Breakable.pieces.append(p)
	var d := current if current != null and is_instance_valid(current) else null
	if p is RigidBody3D:
		(p as RigidBody3D).max_contacts_reported = maxi(12 if p is Breakable.Piece else 4, (p as RigidBody3D).max_contacts_reported)   # (`stood_on`: a slab in its own hole touches all its neighbours before the floor)
	if d != null and p is RigidBody3D and not (p as RigidBody3D).freeze:
		d.live.append(p)
		d._enforce_live()
	# (Never a piece marked "cover": a fallen column's stump and long pieces (FallingShaft) are the cover the fight is
	# played around, a few per column; the chips go before them.)
	var k := 0
	while _lying_n() > _cap() and k < Breakable.pieces.size():
		var old = Breakable.pieces[k]
		if is_instance_valid(old) and (old as Node).has_meta("cover"):
			k += 1
			continue
		Breakable.pieces.remove_at(k)
		if not is_instance_valid(old):
			continue
		if d != null:
			d._sink(old)
		else:
			(old as Node).queue_free()


static func _lying_n() -> int:
	var n := 0
	for p in Breakable.pieces:
		if is_instance_valid(p) and p.has_meta("heap_n"):
			n += int(p.get_meta("heap_n"))
		else:
			n += 1
	return n


static func forget(p: Node) -> void:
	if current != null and is_instance_valid(current):
		current.live.erase(p)


## Room for more moving bodies (a landing block bursts only then; else it lies whole).
static func room() -> bool:
	if current == null or not is_instance_valid(current):
		return true
	current._prune()
	return current.live.size() < Tuning.i("debris.live_max")


func _prune() -> void:
	live = live.filter(func(p): return is_instance_valid(p) and p.is_inside_tree() and not (p as RigidBody3D).freeze and not (p as RigidBody3D).sleeping)


func _enforce_live() -> void:
	_prune()
	var cap := Tuning.i("debris.live_max")
	var i := 0
	# (A book or a stray board before a table's half: what is small is not missed.)
	for small: bool in [true, false]:
		i = 0
		while live.size() > cap and i < live.size():
			if (not small or _loose(live[i])) and _may_fix(live[i], false):
				_fix(live[i])
				live.remove_at(i)
			else:
				i += 1
	for small: bool in [true, false]:
		i = 0
		while live.size() > cap and i < live.size():
			if (not small or _loose(live[i])) and not live[i].has_meta(&"whole_fall") and _set_down(live[i]):
				live.remove_at(i)
			else:
				i += 1
	i = 0
	while live.size() > cap + Tuning.i("debris.live_burst") and i < live.size():
		if _may_fix(live[i], true):
			_fix(live[i])
			live.remove_at(i)
		else:
			i += 1
	live_peak = maxi(live_peak, live.size())


static func _loose(p: RigidBody3D) -> bool:
	return p.get_meta(&"smash_role", "") == "loose"


## Lies on ground now, and slow enough for its kind: a column still going over on its stump touches ground too.
func _may_fix(p: RigidBody3D, fast: bool) -> bool:
	if not p.is_inside_tree() or (stood_on(p) as Array).is_empty() or Engine.get_physics_frames() - int((p.get_meta(&"stood_on") as Array)[1]) > 1:
		return false   # (touching now, not a moment ago: never at the top of a hop)
	if fast and p is Breakable.Piece:
		return true
	return p.linear_velocity.length() < Tuning.f("debris.fix_mps") and p.angular_velocity.length() < Tuning.f("debris.fix_mps") * 3.0


## Rubble a hand's breadth over the ground, and no room for one more: it lies there, touching it, and not over it.
func _set_down(p: RigidBody3D) -> bool:
	if not p.is_inside_tree():
		return false
	var low := INF
	for c in p.get_children():
		if c is CollisionShape3D and (c as CollisionShape3D).shape != null:
			low = minf(low, ((c as CollisionShape3D).global_transform * (c as CollisionShape3D).shape.get_debug_mesh().get_aabb()).position.y)
	if low == INF:
		return false
	var from := p.global_position
	var q := PhysicsRayQueryParameters3D.create(from, Vector3(from.x, minf(low, from.y) - Tuning.f("debris.air_fix_max_m"), from.z))
	q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
	var past: Array[RID] = [p.get_rid()]
	for n in 6:   # (through what still flies; on rubble that sinks together it may wait, and `_wake` frees it if that goes on)
		q.exclude = past
		var hit := p.get_world_3d().direct_space_state.intersect_ray(q)
		if hit.is_empty():
			return false
		var pile := hit.collider as RigidBody3D
		if _ground(hit.collider) or (pile != null and not (pile is VoxelPart) and pile.linear_velocity.length() < Tuning.f("debris.fix_mps")):
			p.global_position.y -= maxf(0.0, low - (hit.position as Vector3).y)
			p.set_meta(&"stood_on", [[_who(hit.collider, hit.shape)], Engine.get_physics_frames()])
			_fix(p)
			return true
		past.append(hit.rid)
	return false


## What `p` rests on, by the contacts of the last step that hold it up from below: ids of ground (see above). Kept for as
## long as it sleeps, or for debris.stood_s of a small hop.
static func stood_on(p: RigidBody3D) -> Array:
	var last: Array = p.get_meta(&"stood_on", [])
	var now := Engine.get_physics_frames()
	if not last.is_empty() and int(last[1]) == now:
		return last[0]
	var st := PhysicsServer3D.body_get_direct_state(p.get_rid())
	var on := []
	if st != null and p.gravity_scale > 0.0:
		for i in st.get_contact_count():
			var other := st.get_contact_collider_object(i)
			if other != null and st.get_contact_local_normal(i).y > 0.35 and _ground(other):
				var id := _who(other, st.get_contact_collider_shape(i))
				if not on.has(id):
					on.append(id)
	if on.is_empty() and not last.is_empty() and (p.sleeping or now - int(last[1]) <= int(Tuning.f("debris.stood_s") * Engine.physics_ticks_per_second)):
		return (last[0] as Array).filter(func(id: int) -> bool: return _ground(_body(id)))
	if not on.is_empty():
		p.set_meta(&"stood_on", [on, now])
	return on


## The id of what it touched; of a heap, that of the very piece in it.
static func _who(o: Object, shape: int) -> int:
	if (o as Node).has_meta("heap_n"):
		var h := o as StaticBody3D
		var i := member_of(h, h.shape_owner_get_owner(h.shape_find_owner(shape)))
		if i >= 0:
			return (h.get_meta("members") as Array)[i].get("id", h.get_instance_id())
	return o.get_instance_id()


static func _body(id: int) -> Object:
	return instance_from_id(current._moved.get(id, id) if current != null and is_instance_valid(current) else id)


static func _ground(o: Object) -> bool:
	if not is_instance_valid(o) or not (o is CollisionObject3D) or (o as Node).is_queued_for_deletion() or (o as CollisionObject3D).collision_layer == 0:
		return false
	if o is RigidBody3D:
		return (o as RigidBody3D).freeze and not (o is VoxelPart)
	return not (o is Breakable and (o as Breakable).broken)


## At rest (a Piece, a FallingBlock): whether it may be fixed for good. Without a map's Debris as it always was.
static func settled(p: RigidBody3D) -> bool:
	return current == null or not is_instance_valid(current) or not stood_on(p).is_empty()


## What lay on something that is ground no longer moves again. (Only what lies by this rule: a spell may hold a piece up.)
func _wake() -> void:
	for p in Breakable.pieces.duplicate():
		if not is_instance_valid(p):
			continue
		if p.has_meta("heap_n"):
			var members: Array = p.get_meta("members")
			for i in range(members.size() - 1, -1, -1):
				if i < members.size() and _undone(members[i].get("on", [])):
					_loosen(take(p, i))
					if not is_instance_valid(p) or p.is_queued_for_deletion():
						break
		elif p is RigidBody3D and (p as RigidBody3D).freeze and p.has_meta(&"stood_on") and _undone(p.get_meta(&"stood_on")[0]):
			_loosen(p)


## A few of the lying pieces a time, in turn: is there anything within a finger's breadth under it at all? What it was fixed
## on is known by the solver's shape number (`_who`), and a heap that lost a piece in that very step has given the number to
## another: such a piece would hang for good over nothing.
func _look_under() -> void:
	var n := 0
	var all := Breakable.pieces
	for tries in all.size():
		if n >= UNDER_N or all.is_empty():
			return
		_turn_p = _turn_p % all.size()
		var p: Variant = all[_turn_p]
		if is_instance_valid(p) and p.is_inside_tree() and p.has_meta("heap_n"):
			var members: Array = p.get_meta("members")
			if _turn_m < members.size():
				var rec: Dictionary = members[_turn_m]
				_turn_m += 1
				n += 1
				if not (rec.get("on", []) as Array).is_empty() and not _borne(p, rec.shapes):
					_turn_m -= 1
					_loosen(take(p, _turn_m))
				continue
		elif is_instance_valid(p) and p is RigidBody3D and p.is_inside_tree() and (p as RigidBody3D).freeze and p.has_meta(&"stood_on"):
			n += 1
			if not _borne(p, p.get_children().filter(func(c: Node) -> bool: return c is CollisionShape3D)):
				_loosen(p)
		_turn_p += 1
		_turn_m = 0


func _borne(p: CollisionObject3D, shapes: Array) -> bool:
	var space := p.get_world_3d().direct_space_state
	for cs: Variant in shapes:
		if not is_instance_valid(cs) or (cs as CollisionShape3D).shape == null:
			continue
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = (cs as CollisionShape3D).shape
		q.transform = (cs as CollisionShape3D).global_transform.translated(Vector3.DOWN * 0.04)
		q.margin = 0.01
		q.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
		for r: Dictionary in space.intersect_shape(q, 24):
			var o := r.collider as CollisionObject3D
			if o != p or not shapes.has(o.shape_owner_get_owner(o.shape_find_owner(r.shape))):
				return true
	return false


func _undone(on: Array) -> bool:
	return not on.is_empty() and not on.any(func(id: int) -> bool: return _ground(_body(id)))


func _loosen(p: RigidBody3D) -> void:
	if p == null or _sinking.any(func(s: Dictionary) -> bool: return is_same(s.n, p)):
		return
	p.remove_meta(&"stood_on")
	_lying_since.erase(p.get_instance_id())
	p.freeze = false
	p.sleeping = false
	if p is Breakable.Piece:
		(p as Breakable.Piece).still = 0.0
		(p as Breakable.Piece).age = 0.0
	p.set_physics_process(true)
	if not live.has(p):
		live.append(p)


func _fix(p: RigidBody3D) -> void:
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	p.linear_velocity = Vector3.ZERO
	p.angular_velocity = Vector3.ZERO
	p.set_physics_process(false)


## The oldest lying body sinks away (drawn), or goes (headless).
func _sink(n: Node) -> void:
	sunk_n += 1
	# Retire a cell before the fade or deferred free. A merge can still
	# arrive in that same cell while its old body remains in the scene.
	if n.has_meta("heap_n"):
		heaps.erase(n)
	_lying_since.erase(n.get_instance_id())
	if Breakable.quiet or not (n is Node3D) or not (n as Node3D).is_inside_tree():
		n.queue_free()
		return
	var nd := n as Node3D
	if nd is RigidBody3D:
		_fix(nd as RigidBody3D)
	for c in nd.get_children():
		if c is CollisionShape3D:
			(c as CollisionShape3D).set_deferred("disabled", true)
	if Fx.current != null and is_instance_valid(Fx.current):
		Fx.current.burst("dust", nd.global_position, 6, Vector3.UP, 0.4, Color(0.55, 0.5, 0.44, 0.35))
	if nd is CollisionObject3D:
		(nd as CollisionObject3D).collision_layer = 0   # (no ground from now on)
	_sinking.append({"n": nd, "t": 0.0, "y0": nd.global_position.y})


func _physics_process(dt: float) -> void:
	_clock += dt
	if Engine.get_physics_frames() % 12 == 0:
		_wake()
		if smashes:
			_look_under()
	_prune()
	if live.size() > Tuning.i("debris.live_max"):
		_enforce_live()
	# Sinking.
	if not _sinking.is_empty():
		var keep := []
		for s: Dictionary in _sinking:
			var nd: Node3D = s.n
			if not is_instance_valid(nd):
				continue
			s.t = float(s.t) + dt
			var k := float(s.t) / Tuning.f("debris.sink_s")
			if k >= 1.0:
				nd.queue_free()
				continue
			nd.global_position.y = float(s.y0) - k * 0.5
			keep.append(s)
		_sinking = keep
	# Merging into heaps.
	_merge_t += dt
	if _merge_t >= Tuning.f("debris.merge_every_s") and _merge_todo.is_empty():
		_merge_t = 0.0
		_plan_merge()
	if not _merge_todo.is_empty():
		_merge_step()


## The cells whose old lying pieces merge, in a fixed order (cell keys, then the pieces' order in CAP).
func _plan_merge() -> void:
	var cell := Tuning.f("debris.merge_cell_m")
	var after := Tuning.f("debris.merge_after_s")
	var by := {}
	var keys := []
	for p in Breakable.pieces:
		if not is_instance_valid(p) or not (p is RigidBody3D) or not (p as RigidBody3D).freeze or p.has_meta("heap_n"):
			continue
		var id: int = p.get_instance_id()
		if not _lying_since.has(id):
			_lying_since[id] = _clock
			continue
		if _clock - float(_lying_since[id]) < after:
			continue
		var at: Vector3 = (p as Node3D).global_position
		var k := Vector2i(floori(at.x / cell), floori(at.z / cell))
		if not by.has(k):
			by[k] = []
			keys.append(k)
		(by[k] as Array).append(p)
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	for k in keys:
		if (by[k] as Array).size() >= Tuning.i("debris.merge_min"):
			_merge_todo.append([k, by[k]])


## Up to debris.merge_per_tick pieces of the first waiting cell move into its heap.
func _merge_step() -> void:
	var job: Array = _merge_todo[0]
	var list: Array = job[1]
	var heap: StaticBody3D
	var n := 0
	while not list.is_empty() and n < Tuning.i("debris.merge_per_tick"):
		var p = list.pop_front()
		if is_instance_valid(p) and p.is_inside_tree() and not p.is_queued_for_deletion() \
				and (p as RigidBody3D).freeze and p in Breakable.pieces:
			if heap == null:
				heap = _heap_at(job[0])
			_into_heap(heap, p as RigidBody3D)
			n += 1
	if list.is_empty():
		_merge_todo.pop_front()
		# A pending member may have been evicted since the last batch.
		if heap == null:
			heap = _existing_heap(job[0])
		if heap != null:
			_finish_heap(heap)


func _existing_heap(k: Vector2i) -> StaticBody3D:
	# Do not type-cast a potentially expired reference before checking it.
	for h in heaps:
		if is_instance_valid(h) and h.is_inside_tree() and not h.is_queued_for_deletion() and h.get_meta("cell") == k:
			return h
	return null


func _heap_at(k: Vector2i) -> StaticBody3D:
	var existing := _existing_heap(k)
	if existing != null:
		return existing
	var h := StaticBody3D.new()
	h.name = "Heap_%d_%d" % [k.x, k.y]
	h.collision_layer = Breakable.LAYER_RUBBLE
	h.collision_mask = 0
	h.set_meta("cell", k)
	h.set_meta("heap_n", 0)
	h.set_meta("members", [])
	h.add_to_group("heaps")
	get_parent().add_child(h)
	heaps.append(h)
	Breakable.pieces.append(h)
	h.tree_exiting.connect(_forget_heap.bind(h, heaps), CONNECT_ONE_SHOT)
	return h


## A whole courtyard can leave before the last member is taken out of its heap.
## The piece register is shared between courtyards and must outlive neither body.
static func _forget_heap(h: StaticBody3D, local: Array) -> void:
	local.erase(h)
	Breakable.pieces.erase(h)


## A piece's shapes and meshes move onto the heap (where they lay); the piece's body goes.
func _into_heap(h: StaticBody3D, p: RigidBody3D) -> void:
	var xf := p.global_transform
	var rec := {"kind": p.get_meta("kind", ""), "litres": p.get_meta("litres", 0.0), "shapes": [], "draw": [], "xf": xf, "on": (p.get_meta(&"stood_on", [[]]) as Array)[0], "id": p.get_instance_id()}
	_moved[rec.id] = h.get_instance_id()
	for c in p.get_children():
		if c is CollisionShape3D:
			var cs := CollisionShape3D.new()
			cs.shape = (c as CollisionShape3D).shape
			h.add_child(cs)
			cs.global_transform = xf * (c as CollisionShape3D).transform
			(rec.shapes as Array).append(cs)
		elif c is MeshInstance3D:
			var mi := c as MeshInstance3D
			var mats := []
			if mi.mesh != null:
				for s in mi.mesh.get_surface_count():
					var m: Material = mi.get_surface_override_material(s)
					mats.append(m if m != null else mi.mesh.surface_get_material(s))
			var mxf := mi.global_transform
			(rec.draw as Array).append([mi.mesh, mats, mxf])
			h.set_meta("light_layers", mi.layers)
			p.remove_child(mi)
			h.add_child(mi)
			mi.global_transform = mxf
	(h.get_meta("members") as Array).append(rec)
	h.set_meta("heap_n", int(h.get_meta("heap_n")) + 1)
	if p.has_meta("cover"):
		h.set_meta("cover", true)   # (a heap holding a fallen column's long pieces is cover too: never sunk by CAP)
	Breakable.pieces.erase(p)
	_lying_since.erase(p.get_instance_id())
	p.queue_free()
	merged_n += 1


## Drawn: the heap's members become one mesh per material (SurfaceTool), one draw call for the heap.
func _finish_heap(h: StaticBody3D) -> void:
	if Breakable.quiet or not is_instance_valid(h):
		return
	var by_mat := {}
	var mats := {}
	var inv := h.global_transform.affine_inverse()
	for rec: Dictionary in (h.get_meta("members") as Array):
		for dr: Array in (rec.draw as Array):
			var mesh: Mesh = dr[0]
			if mesh == null:
				continue
			for s in mesh.get_surface_count():
				var m: Material = (dr[1] as Array)[s] if s < (dr[1] as Array).size() else null
				var key := m.get_instance_id() if m != null else 0
				if not by_mat.has(key):
					var st := SurfaceTool.new()
					st.begin(Mesh.PRIMITIVE_TRIANGLES)
					by_mat[key] = st
					mats[key] = m
				(by_mat[key] as SurfaceTool).append_from(mesh, s, inv * (dr[2] as Transform3D))
	for c in h.get_children():
		if c is MeshInstance3D:
			c.queue_free()
	if by_mat.is_empty():
		return
	var am := ArrayMesh.new()
	var keys := by_mat.keys()
	keys.sort()
	for key in keys:
		(by_mat[key] as SurfaceTool).commit(am)
		am.surface_set_material(am.get_surface_count() - 1, mats[key])
	var out := MeshInstance3D.new()
	out.name = "HeapMesh"
	out.mesh = am
	out.layers = int(h.get_meta("light_layers", 1))   # (the light its pieces lay in)
	out.visibility_range_end = Tuning.f("debris.lod_far_m") * 2.4
	h.add_child(out)


## A heap piece is taken back out (struck by a blast, picked up): a body again where it lay, the heap without it.
## Returns the body (frozen; the caller wakes it), or null.
func take(h: StaticBody3D, index: int) -> RigidBody3D:
	var members: Array = h.get_meta("members")
	if index < 0 or index >= members.size():
		return null
	var rec: Dictionary = members[index]
	members.remove_at(index)
	_moved.erase(rec.get("id", 0))   # (what lay on it is on its own: _wake)
	h.set_meta("heap_n", int(h.get_meta("heap_n")) - 1)
	var p := Breakable.Piece.new()
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE | VoxelPart.LAYER_BODY | VoxelPart.LAYER_WEAPON | VoxelPart.LAYER_CORPSE
	p.continuous_cd = true
	p.mass = maxf(0.3, float(rec.litres) * float(Breakable.KINDS.get(String(rec.kind), Breakable.KINDS.stone).density))
	get_parent().add_child(p)
	p.global_transform = rec.xf
	for cs: CollisionShape3D in rec.shapes:
		if is_instance_valid(cs):
			var n := CollisionShape3D.new()
			n.shape = cs.shape
			p.add_child(n)
			n.global_transform = cs.global_transform
			cs.queue_free()
	for dr: Array in (rec.draw as Array):
		var mi := MeshInstance3D.new()
		mi.mesh = dr[0]
		for s in (dr[1] as Array).size():
			if (dr[1] as Array)[s] != null:
				mi.set_surface_override_material(s, (dr[1] as Array)[s])
		p.add_child(mi)
		mi.global_transform = dr[2]
		mi.layers = int(h.get_meta("light_layers", 1))
	p.set_meta("kind", rec.kind)
	p.set_meta("litres", rec.litres)
	p.add_to_group("ammo")
	_finish_heap(h)
	if int(h.get_meta("heap_n")) <= 0:
		Breakable.pieces.erase(h)
		heaps.erase(h)
		h.queue_free()
	Debris.count(p)
	return p


## Which member of heap `h` a shape index of it belongs to (-1: none).
static func member_of(h: StaticBody3D, shape_owner: Node) -> int:
	var members: Array = h.get_meta("members", [])
	for i in members.size():
		if ((members[i] as Dictionary).shapes as Array).has(shape_owner):
			return i
	return -1
