extends RefCounted
## Where the small matter of one break comes down (docs/tech/destruction.md 22): each bit on the floor under the place it
## truly lands, not under the place it was struck off. A bit that flies past an edge (a gallery, a ledge, a step down) falls
## to the floor below; one that would slide off an edge or into a step stops before it; walls and wizards stop it too. The
## floor is read once for each corner of a coarse grid for the way there; the spot where it lies is asked for itself.
const Matter := preload("res://scripts/destruction/smash_matter.gd")
const CELL := 0.5
const DEEP := 14.0
const SAME := 0.04
## How near a wizard's middle a bit may come.
const MAN := 0.34

var floor_y := 0.0        # of the last `lay`
var rays := 0             # (tests, probes)
var _space: PhysicsDirectSpaceState3D
var _down: PhysicsRayQueryParameters3D
var _skip: Array[RID] = []
var _top := 0.0           # rays start here: over all of what broke, under what is over it
var _low := 0.0
var _none := 0.0          # the floor where there is none
var _at := {}             # corner -> height
var _open: Array = []     # [the blow's way, then for each eighth round from it the wall that way or null]
var _men: Array = []      # [its foot (x, y, z), its head's height]


## `top`: the highest any of it starts; `base`: where it stood, the floor if the world has none; `skip`: what broke.
static func of(world: World3D, top: float, base: float, skip: Array[RID] = []) -> RefCounted:
	var g := new()
	g._space = world.direct_space_state
	g._top = top
	g._low = minf(base, 0.0) - DEEP   # (out of a high window, all the way down and out of sight)
	g._none = g._low
	g._skip = skip
	g._down = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.DOWN, VoxelPart.LAYER_WORLD, skip)
	g.floor_y = base
	return g


## What stands round `at`: the walls each way (from the way `flat` round), and the wizards.
func look(at: Vector3, flat: Vector3, men := true) -> void:
	_open = [flat]
	if flat.length() > 0.05:
		for k in 8:
			var q := PhysicsRayQueryParameters3D.create(at, at + flat.normalized().rotated(Vector3.UP, k * TAU / 8.0) * 6.0, VoxelPart.LAYER_WORLD, _skip)
			var hit := _space.intersect_ray(q)
			rays += 1
			_open.append(Plane(hit.normal, hit.position + hit.normal * 0.12) if not hit.is_empty() else null)
	_men.clear()
	if not men:
		return
	for f: Variant in SolidLink.fighters():
		var trunk := f.get("torso") as RigidBody3D
		if not is_instance_valid(trunk) or not trunk.is_inside_tree():
			continue
		var mid := trunk.global_position
		# (Not one who comes flying through it himself: what he breaks goes with him.)
		if mid.distance_to(at) < 7.0 and trunk.linear_velocity.length() < 3.0:
			_men.append([mid - Vector3.UP * 1.3, mid.y + 0.75])


func _ray(x: float, z: float, top: float) -> float:
	rays += 1
	_down.from = Vector3(x, top, z)
	_down.to = Vector3(x, _low, z)
	for k in 6:
		var hit := _space.intersect_ray(_down)
		if hit.is_empty():
			break
		if not (hit.collider is RigidBody3D and not (hit.collider as RigidBody3D).freeze):
			return hit.position.y
		# (Something loose, on its own way down: no floor.)
		_skip.append(hit.rid)
		_down.exclude = _skip
	return _none


func _corner(x: int, z: int) -> float:
	var key := Vector2i(x, z)
	if not _at.has(key):
		_at[key] = _ray(x * CELL, z * CELL, _top)
	return _at[key]


## The floor under a spot (what is over `top` left out).
func height(x: float, z: float) -> float:
	var i := floori(x / CELL)
	var k := floori(z / CELL)
	var a := _corner(i, k)
	if absf(_corner(i + 1, k) - a) < 0.02 and absf(_corner(i, k + 1) - a) < 0.02 and absf(_corner(i + 1, k + 1) - a) < 0.02 and a > _none:
		return a
	return _ray(x, z, _top)


## The floor under a point of what broke.
func under(p: Vector3) -> float:
	var y := height(p.x, p.z)
	return y if y <= p.y + 0.01 else _ray(p.x, p.z, p.y + 0.01)


## The way a bit goes that leaves `from` at `v`, so that it lies on a floor (`floor_y`) in front of what stands in its way.
func lay(from: Vector3, v: Vector3, g := Matter.G) -> Vector3:
	var here := under(from)
	var rise := v.y * v.y / (2.0 * g) if v.y > 0.0 else 0.0
	for n in 7:
		var go := Vector3(v.x, 0, v.z)
		if go.length_squared() < 0.0004:
			break
		var f := here
		for k in 3:
			var touch := from + go * Matter.fall_s(v.y, maxf(0.0, from.y - f), g)
			var y := height(touch.x, touch.z)
			if absf(y - f) < SAME:
				break
			f = y
		if f > from.y + rise * 0.8:
			v = Vector3(v.x * 0.5, v.y, v.z * 0.5)      # (into the side of something: short of it)
			continue
		var held := _held(v, from, f, g)
		if held.x * held.x + held.z * held.z < go.length_squared() * 0.98:
			v = held
			continue
		var drop := maxf(0.0, from.y - f)
		var touches := from + go * Matter.fall_s(v.y, drop, g)
		var rests := from + go * Matter.carry(v.y, drop, g)
		# (Where it lies is asked for itself: the grid sees no gap narrower than its cells.)
		if absf(height(touches.x, touches.z) - f) < SAME and absf(_ray(rests.x, rests.z, _top) - f) < SAME:
			floor_y = f
			return v
		v = Vector3(v.x * 0.6, v.y, v.z * 0.6)
	floor_y = _ray(from.x, from.z, from.y + 0.01)
	return Vector3(0, v.y, 0)


## Its speed along the floor, no more than takes it to the wall or the wizard that way.
func _held(v: Vector3, from: Vector3, y: float, g: float) -> Vector3:
	var go := Vector3(v.x, 0, v.z)
	var speed := go.length()
	go /= maxf(speed, 0.001)
	var room := INF
	if _open.size() == 9:
		var near := (_open[0] as Vector3).signed_angle_to(go, Vector3.UP) / TAU * 8.0
		for side: int in [posmod(floori(near), 8), posmod(ceili(near), 8)]:
			if _open[1 + side] is Plane and go.dot((_open[1 + side] as Plane).normal) < -0.01:
				room = minf(room, maxf(0.0, (_open[1 + side] as Plane).distance_to(from) / -go.dot((_open[1 + side] as Plane).normal)))
	for man: Array in _men:
		var off: Vector3 = man[0] - from
		if from.y > float(man[1]) or absf(off.y) > 2.2:
			continue
		off.y = 0.0
		var along := off.dot(go)
		var past := (off - go * along).length()
		if along > 0.0 and past < MAN and off.length() > MAN:
			room = minf(room, along - sqrt(MAN * MAN - past * past))
	if room == INF:
		return v
	return go * minf(speed, room / maxf(0.01, Matter.carry(v.y, maxf(0.0, from.y - y), g))) + Vector3.UP * v.y
