extends Node3D
## Living wood that spreads along real matter: a graph of root nodes laid on the floor, up furniture and round ankles.
## Fire travels node to node (never by distance alone), jumps to any wood it touches and comes back from burning wood.
## Water stops it, a blade parts it. The physics clock owns everything here; growth_art.gd only draws the graph.
const Art := preload("res://scripts/duel/pairs/growth_art.gd")
const UP := Vector3.UP
const MASK := VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE
enum {GREEN, BURN, CHAR, GONE}

signal reached(f: Fighter, node: int, way: Vector3)
signal lit(node: int)
signal charred(i: int)            # the flame has done with this node
signal grew(node: int)

var cfg: Dictionary
var rng: RandomNumberGenerator
var omit: Fighter                    # its caster: roots never take his feet
var age := 0.0
var pos := PackedVector3Array()
var up := PackedVector3Array()
var parent := PackedInt32Array()
var state := PackedByteArray()
var born := PackedFloat32Array()
var lit_at := PackedFloat32Array()
var girth := PackedFloat32Array()
var wet := PackedFloat32Array()
var links: Array[PackedInt32Array] = []
var hosts: Array = []                # the Breakable a node lies on or touches, or null
var changed := PackedFloat32Array()  # the last moment its look changed for good
var arms: Array[Dictionary] = []
var front: Array[int] = []           # burning nodes that can still pass the fire on
var props_lit := {}                  # pid -> {body, at, from (node), leap}
var burning := 0
var hot := false                     # its tips go on growing while they burn (fire came first)
var doused := 0
var _falling := 0.0
var _fall_v := PackedFloat32Array()
var cut_n := 0
var wet_at: Callable                 # (Vector3) -> bool: standing water there
var art: Art
var _slow := 0.0


func _init(tune: Dictionary, seed_: int, caster: Fighter) -> void:
	cfg = tune
	omit = caster
	rng = RandomNumberGenerator.new()
	rng.seed = seed_


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	if DisplayServer.get_name() != "headless":
		art = Art.new()
		art.growth = self
		add_child(art)


# ------------------------------------------------------------------------------------------------ building

func add(at: Vector3, from := -1, thick := -1.0, normal := UP, host: Breakable = null) -> int:
	if pos.size() >= int(cfg.nodes_max):
		return -1
	var i := pos.size()
	pos.append(at)
	up.append(normal)
	parent.append(from)
	state.append(GREEN)
	born.append(age)
	lit_at.append(-1.0)
	girth.append(thick if thick > 0.0 else float(cfg.girth_m))
	wet.append(1.0 if wet_at.is_valid() and wet_at.call(at) else 0.0)
	links.append(PackedInt32Array())
	hosts.append(host)
	changed.append(age)
	if from >= 0:
		join(i, from)
	grew.emit(i)
	return i


func join(a: int, b: int) -> void:
	if a != b and not links[a].has(b):
		links[a].append(b)
		links[b].append(a)


## A root tip that keeps crawling. `opts`: mps, wait, thick, seek (Vector3), road (points from route()), shoots (side rootlets), climb.
func arm(node: int, dir: Vector3, length: float, opts := {}) -> Dictionary:
	var a := {"node": node, "dir": dir.slide(UP).normalized(), "left": length, "mps": float(opts.get("mps", cfg.root_mps)),
		"wait": float(opts.get("wait", 0.0)), "carry": 0.0, "thick": float(opts.get("thick", cfg.girth_m)),
		"seek": opts.get("seek", Vector3.INF), "shoots": bool(opts.get("shoots", false)), "run": 0.0,
		"grab": bool(opts.get("grab", true)), "phase": rng.randf() * TAU, "main": bool(opts.get("main", false)), "climb": 0.0, "hot": bool(opts.get("hot", hot)), "road": opts.get("road", PackedVector3Array())}
	arms.append(a)
	return a


func growing() -> bool:
	return not arms.is_empty()


func _crawl(a: Dictionary, dt: float) -> bool:
	a.wait = float(a.wait) - dt
	if float(a.wait) > 0.0:
		return true
	a.carry = float(a.carry) + float(a.mps) * dt
	var step := float(cfg.step_m)
	while float(a.carry) >= step:
		a.carry = float(a.carry) - step
		if not (state[a.node] == GREEN or (a.hot and state[a.node] == BURN)) or float(a.left) <= 0.0 or not _step(a, step):
			return false
		a.left = float(a.left) - step
	return true


func _step(a: Dictionary, step: float) -> bool:
	var here := pos[a.node]
	var dir: Vector3 = a.dir
	while not (a.road as PackedVector3Array).is_empty() and (a.road[0] - here).slide(UP).length() < float(cfg.route_cell_m) * 1.2:
		a.road = (a.road as PackedVector3Array).slice(1)
		a.seek = a.road[0] if not (a.road as PackedVector3Array).is_empty() else Vector3.INF
	if a.main:
		# The tip of a long root feels a step through the floor when it is close, and leans toward it.
		var step_at := _footfall(here)
		if step_at.is_finite():
			a.seek = step_at
			a.road = PackedVector3Array()
	if (a.seek as Vector3).is_finite():
		var to := ((a.seek as Vector3) - here).slide(UP)
		if to.length() > step * 2.0:
			dir = dir.slerp(to.normalized(), float(cfg.seek_k)).normalized()
	a.run = float(a.run) + step
	var bend := sin(float(a.run) * float(cfg.wander_hz) + float(a.phase)) * deg_to_rad(float(cfg.wander_deg))
	var way := dir.rotated(UP, bend)
	a.dir = dir
	var space := get_world_3d().direct_space_state
	var lift := UP * float(cfg.clear_m)
	var next := here + way * step
	var ray := PhysicsRayQueryParameters3D.create(here + lift, next + lift + way * float(a.thick), MASK)
	var hit := space.intersect_ray(ray)
	if not hit.is_empty():
		var wood := fuel_of(hit.collider)
		if wood != null and float(a.climb) < float(cfg.climb_m):
			# Up the face of a chair, a screen or a door. Living wood takes hold of dead wood.
			a.climb = float(a.climb) + step
			a.node = add(hit.position + hit.normal * float(a.thick) * 0.4 + UP * step * 0.8, a.node, a.thick, hit.normal, wood)
			return a.node >= 0
		var along: Vector3 = way.slide(hit.normal).slide(UP)
		if along.length() < 0.2:
			return false
		next = here + along.normalized() * step
		if not space.intersect_ray(PhysicsRayQueryParameters3D.create(here + lift, next + lift, MASK)).is_empty():
			return false
	var foot := space.intersect_ray(PhysicsRayQueryParameters3D.create(next + UP * float(cfg.step_up_m), next - UP * float(cfg.step_down_m), MASK))
	if foot.is_empty() or (foot.normal as Vector3).y < 0.5:
		return false   # a gap or a drop: roots do not fly
	var grown := add(foot.position, a.node, a.thick, foot.normal, fuel_of(foot.collider))
	if grown < 0:
		return false
	a.node = grown
	if a.shoots and fposmod(a.run, float(cfg.shoot_every_m)) < step:
		var side := -1.0 if rng.randf() < 0.5 else 1.0
		arm(grown, way.rotated(UP, side * rng.randf_range(0.7, 1.15)), rng.randf_range(0.35, 0.8) * float(cfg.shoot_m),
			{"thick": float(a.thick) * 0.62, "mps": float(a.mps) * 0.45, "grab": false})
	return not (a.grab and _bite(grown, here, way))


## The road a long root feels out before it breaks the floor: round a bench or a fountain, over level ground only.
## Empty when the shortest way round is longer than `detour` times the straight line: a real wall is an answer to it.
func route(from: Vector3, to: Vector3, detour: float) -> PackedVector3Array:
	var cell := float(cfg.route_cell_m)
	var lo := Vector2(minf(from.x, to.x), minf(from.z, to.z)) - Vector2.ONE * float(cfg.route_side_m)
	var hi := Vector2(maxf(from.x, to.x), maxf(from.z, to.z)) + Vector2.ONE * float(cfg.route_side_m)
	var grid := AStarGrid2D.new()
	grid.region = Rect2i(Vector2i.ZERO, Vector2i(((hi - lo) / cell).ceil()))
	grid.cell_size = Vector2.ONE * cell
	grid.offset = lo + Vector2.ONE * cell * 0.5
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	grid.update()
	var space := get_world_3d().direct_space_state
	var box := BoxShape3D.new()
	box.size = Vector3(cell, float(cfg.step_up_m), cell)
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = box
	ask.collision_mask = MASK
	var a := Vector2i(((Vector2(from.x, from.z) - lo) / cell).floor())
	var b := Vector2i(((Vector2(to.x, to.z) - lo) / cell).floor())
	for y in grid.region.size.y:
		for x in grid.region.size.x:
			var id := Vector2i(x, y)
			var c := grid.get_point_position(id)
			var at := Vector3(c.x, from.y, c.y)
			ask.transform = Transform3D(Basis.IDENTITY, at + UP * (float(cfg.clear_m) + box.size.y * 0.5))
			if id != a and id != b and (not space.intersect_shape(ask, 1).is_empty() or space.intersect_ray(
					PhysicsRayQueryParameters3D.create(at + UP * 0.1, at - UP * float(cfg.step_down_m), MASK)).is_empty()):
				grid.set_point_solid(id)
	var out := PackedVector3Array()
	var span := 0.0
	var path := grid.get_point_path(a, b)
	for i in path.size():
		if i > 0:
			span += path[i].distance_to(path[i - 1])
		if i % 2 == 0 and i > 0:
			out.append(Vector3(path[i].x, from.y, path[i].y))
	if path.is_empty() or span > from.distance_to(to) * detour:
		return PackedVector3Array()
	out.append(to)
	return out


func _footfall(here: Vector3) -> Vector3:
	var best := float(cfg.feel_m)
	var out := Vector3.INF
	for f: Fighter in bodies():
		if not is_instance_valid(f) or f == omit or not f.alive or not is_instance_valid(f.torso) or f.in_air() or DuelDodge.passing(f):
			continue
		for foot: Vector3 in feet(f):
			var d := foot.distance_to(here)
			if d < best:
				best = d
				out = foot
	return out


## The tip meets the first boot in its way. Nobody else's: roots stop where they take hold.
func _bite(node: int, from: Vector3, way: Vector3) -> bool:
	for f: Fighter in bodies():
		if not is_instance_valid(f) or f == omit or not f.alive or not is_instance_valid(f.torso) or f.in_air() or DuelDodge.passing(f):
			continue
		for foot: Vector3 in feet(f):
			var near := Geometry3D.get_closest_point_to_segment(foot, from, pos[node])
			var d := foot - near
			if absf(d.y) < float(cfg.step_up_m) and Vector2(d.x, d.z).length() < float(cfg.grab_m):
				reached.emit(f, node, way)
				return true
	return false


## Everybody a pair can meet: the wizards, and any beast let loose in the arena (they stand beside Combat's own list).
static func bodies() -> Array:
	var out := SolidPieces.fighters()
	if is_instance_valid(HitQueue.current):
		var yard := HitQueue.current.get_parent()
		var loose: Node = yard.get_node_or_null("OpenCreatures")
		if loose == null:
			loose = yard.get_node_or_null("CreatureDirector")     # (a creature room of the campaign)
		if loose != null:
			for a: Variant in loose.active:
				if is_instance_valid(a) and a.alive and not out.has(a):
					out.append(a)
	return out


static func feet(f: Fighter) -> Array:
	var out := RuneTrap.feet_of(f)
	if out.is_empty() and is_instance_valid(f.torso):
		# A creature without a wizard's legs is taken by whatever it stands on.
		var low := lowest(f)
		if low != null:
			out.append(low.global_position - UP * low.half_ext.y)
	return out


static func lowest(f: Fighter) -> VoxelPart:
	var best: VoxelPart = null
	for p: VoxelPart in f.parts:
		if is_instance_valid(p) and not p.severed and not p.missing and (best == null or p.global_position.y < best.global_position.y):
			best = p
	return best


## The room a prop takes, from its own colliders: some furniture is a group of boxes with no box of its own.
static func box_of(b: Breakable) -> AABB:
	if b.local_box.size.length() > 0.01:
		return b.global_transform * b.local_box
	var out := AABB(b.global_position, Vector3.ZERO)
	for node: Node in b.find_children("*", "CollisionShape3D", true, false):
		var cs := node as CollisionShape3D
		var half := Vector3.ZERO
		if cs.shape is BoxShape3D:
			half = (cs.shape as BoxShape3D).size * 0.5
		elif cs.shape is CylinderShape3D:
			half = Vector3((cs.shape as CylinderShape3D).radius, (cs.shape as CylinderShape3D).height * 0.5, (cs.shape as CylinderShape3D).radius)
		elif cs.shape is ConvexPolygonShape3D:
			for p: Vector3 in (cs.shape as ConvexPolygonShape3D).points:
				out = out.expand(cs.global_transform * p)
		if half != Vector3.ZERO:
			out = out.merge(cs.global_transform * AABB(-half, half * 2.0))
	return out


static func fuel_of(col: Object) -> Breakable:
	var b := SolidPieces.breakable_of(col)
	return b if b != null and not b.broken and b.kind in ["wood", "paper", "straw", "cloth"] else null


# ------------------------------------------------------------------------------------------------ fire and water

func ignite(i: int) -> bool:
	if i < 0 or i >= pos.size() or state[i] != GREEN or wet[i] >= Tuning.f("matter.douse_wet"):
		return false
	state[i] = BURN
	lit_at[i] = age
	changed[i] = age
	front.append(i)
	burning += 1
	if hosts[i] != null:
		_catch(hosts[i], pos[i], i)
	lit.emit(i)
	return true


func ignite_near(at: Vector3, r: float) -> int:
	var n := 0
	for i in pos.size():
		if state[i] == GREEN and pos[i].distance_to(at) <= r and ignite(i):
			n += 1
	return n


func _catch(b: Variant, at: Vector3, node: int) -> void:
	if not is_instance_valid(b) or b.broken or props_lit.has(b.pid) or props_lit.size() >= int(cfg.props_max) \
			or not is_instance_valid(Matter.current):
		return
	Matter.current.surface.contact(Matter.current, b, at, float(cfg.prop_heat), 0.0)
	if bool(Matter.current.prop_state(b).burning):
		props_lit[b.pid] = {"body": b, "at": at, "from": node, "leap": age + float(cfg.leap_s)}


func _run_fire() -> void:
	for k in range(front.size() - 1, -1, -1):
		var i := front[k]
		var open := false
		for j in links[i]:
			if state[j] != GREEN:
				continue
			open = true
			var pace := float(cfg.fire_mps) * (0.86 + 0.28 * _grain(j))
			if age - lit_at[i] >= pos[i].distance_to(pos[j]) / pace:
				ignite(j)
		if not open and age - lit_at[i] > float(cfg.leap_s):
			front.remove_at(k)
	for i in pos.size():
		if state[i] == BURN and age - lit_at[i] >= float(cfg.burn_s) * (0.8 + 0.4 * _grain(i)):
			state[i] = CHAR
			changed[i] = age
			burning -= 1
			charred.emit(i)


## Slow: fire leaves the roots for the furniture, runs to the next piece it touches and back into green roots.
func _run_props() -> void:
	for id: int in props_lit.keys():
		var v: Dictionary = props_lit[id]
		var b: Variant = v.body
		if not is_instance_valid(b) or b.broken or not is_instance_valid(Matter.current) or not bool(Matter.current.prop_state(b).burning):
			v.leap = INF
			continue
		if age < float(v.leap):
			continue
		v.leap = age + float(cfg.leap_s)
		var box: AABB = box_of(b).grow(float(cfg.leap_m))
		for i in pos.size():
			if state[i] == GREEN and box.has_point(pos[i]):
				ignite(i)
		for other: Breakable in Breakable.all:
			if other == b or other.broken or props_lit.has(other.pid) or fuel_of(other) == null or other.get_parent() != b.get_parent():
				continue
			var near := box_of(other)
			if box.intersects(near) and near.get_center().distance_to(pos[0]) <= float(cfg.spread_m):
				_catch(other, box.intersection(near).get_center(), v.from)


## Water on it: what burned is put out where it is, what was green will not take. The gap stops the fire.
## Returns how many nodes it wetted; `doused` counts the flames it put out.
func douse(at: Vector3, r: float) -> int:
	var n := 0
	for i in pos.size():
		if state[i] == GONE or pos[i].distance_to(at) > r:
			continue
		if state[i] != CHAR and wet[i] < 1.0:
			n += 1
		wet[i] = 1.0
		if state[i] == BURN:
			state[i] = CHAR
			lit_at[i] = -INF
			changed[i] = age
			burning -= 1
			front.erase(i)
			doused += 1
	return n


## A blade or a heavy stone parts it. Both ends stay; nothing crosses the gap any more.
func cut(a: Vector3, b: Vector3, r: float) -> int:
	var n := 0
	for i in pos.size():
		if state[i] == GONE or Geometry3D.get_closest_point_to_segment(pos[i], a, b).distance_to(pos[i]) > r:
			continue
		if state[i] == BURN:
			burning -= 1
		state[i] = GONE
		changed[i] = age
		front.erase(i)
		for j in links[i]:
			var peer := links[j]
			peer.remove_at(peer.find(i))
			links[j] = peer
		links[i] = PackedInt32Array()
		n += 1
	cut_n += n
	for k in range(arms.size() - 1, -1, -1):
		if state[arms[k].node] == GONE:
			arms.remove_at(k)
	return n


## The nearest burning node to a point on the floor, within `r`; -1: nothing burns there.
func fire_at(at: Vector3, r: float) -> int:
	var best := r
	var hit := -1
	for i in pos.size():
		if state[i] == BURN:
			var d := pos[i].distance_to(at)
			if d < best:
				best = d
				hit = i
	return hit


func path_to(i: int) -> PackedInt32Array:
	var out := PackedInt32Array()
	while i >= 0:
		out.append(i)
		i = parent[i]
	return out


## Everything grown is ash or gone and nothing of it still burns.
func spent() -> bool:
	if growing() or burning > 0:
		return false
	for i in pos.size():
		if state[i] == GREEN or (state[i] == CHAR and age - changed[i] < float(cfg.char_s)):
			return false
	return true


func _grain(i: int) -> float:
	return fposmod(sin(float(i) * 12.9898 + 4.1) * 43758.5453, 1.0)


func tick(dt: float) -> void:
	age += dt
	for k in range(arms.size() - 1, -1, -1):
		if not _crawl(arms[k], dt):
			arms.remove_at(k)
	_run_fire()
	_slow -= dt
	if _slow <= 0.0:
		_slow = float(cfg.leap_s) * 0.25
		_run_props()


## A carried root (a whip, a cord) is let go: its pieces drop to the floor under them, then it withers.
func fall(wither_s: float) -> void:
	_falling = wither_s
	_fall_v.resize(pos.size())
	_fall_v.fill(0.0)


func _drop(dt: float) -> void:
	var all_down := true
	var space := get_world_3d().direct_space_state
	for i in mini(pos.size(), _fall_v.size()):
		if _fall_v[i] < 0.0 or state[i] == GONE:
			continue
		_fall_v[i] += 9.81 * dt
		var d := _fall_v[i] * dt
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(pos[i] + UP * 0.05, pos[i] - UP * (d + 0.02), MASK))
		if not hit.is_empty():
			pos[i] = hit.position
			up[i] = hit.normal
			_fall_v[i] = -1.0
		else:
			pos[i] -= UP * d
			all_down = false
		changed[i] = age if state[i] != CHAR else changed[i]
	_falling -= dt
	if _falling <= 0.0:
		wither()
		if all_down:
			_fall_v.resize(0)
			if art != null:
				art.moving = false


func wither() -> void:
	for i in pos.size():
		if state[i] == GREEN:
			state[i] = CHAR
			lit_at[i] = -INF
			changed[i] = age
