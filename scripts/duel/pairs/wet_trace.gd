extends "res://scripts/duel/pairs/floor_zone.gd"
## The dark streak is a graph of actual floor cells. Fire deletes cells, not the
## whole graph. A trace never conducts across empty floor, a step or a thin wall.
const N8 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]
var width := 0.4
var rise := 0.28


func draw_segment(a: Vector3, b: Vector3) -> void:
	if not a.is_finite() or not b.is_finite():
		return
	var flat := (b - a).slide(UP)
	var n := maxi(1, ceili(flat.length() / (CELL * 0.75)))
	var side := flat.normalized().cross(UP) if flat.length() > 0.01 else Vector3.RIGHT
	var half := maxf(0.0, (width - CELL) * 0.5)
	# Just the edges and centre can leave a dry line inside a wet trace
	# when a step runs close to a grid boundary.
	var across := maxi(1, ceili(half / (0.5 * CELL)))
	var prev := Vector3.INF
	for i in range(n + 1):
		var foot: Vector3 = cast.ground(a.lerp(b, float(i) / n))
		if not foot.is_finite():
			prev = foot
			continue
		if prev.is_finite() and absf(prev.y - foot.y) <= rise and not cast.sees(prev + UP * 0.09, foot + UP * 0.09):
			break
		for j in range(-across, across + 1):
			_add(foot + side * (half * j / across), foot)
		if i == n and flat.length() > 0.01:
			_add(foot + flat.normalized() * minf(half, 0.5 * CELL), foot)
		prev = foot


func _add(spot: Vector3, origin: Vector3) -> void:
	if preload("res://scripts/duel/pairs/salt_ground.gd").here(cast, spot):
		return
	var k := key_of(spot)
	if cells.has(k):
		cells[k].t = 0.0
		return
	if cells.size() >= cap:
		return
	var at := Vector3((k.x + 0.5) * CELL, spot.y, (k.y + 0.5) * CELL)
	var floor_at: Vector3 = cast.ground(at + UP * 0.08, 0.5)
	if not floor_at.is_finite() or absf(floor_at.y - origin.y) > rise:
		return
	if not cast.sees(origin + UP * 0.09, floor_at + UP * 0.09):
		return
	if cast.ice != null and cast.ice.cells.has(k):
		return
	cells[k] = {"y": floor_at.y, "t": 0.0, "s": 1.0, "n": hash(k) & 0xffff}


## Find the one connected channel actually touched. The front travels in both
## directions. It cannot jump to a parallel trace just because it is nearby.
func network(at: Vector3, radius: float, reach: float) -> Dictionary:
	var seed := Vector2i.ZERO
	var best := INF
	for k: Vector2i in around(at, radius):
		var p := place(k)
		var gap := at.distance_to(p)
		if gap < best and cast.sees(at + UP * 0.09, p + UP * 0.09):
			seed = k
			best = gap
	if is_inf(best):
		return {}
	var result := {}
	result[seed] = 0.0
	var todo := [seed]
	var i := 0
	while i < todo.size():
		var k: Vector2i = todo[i]
		i += 1
		var from := place(k)
		for d: Vector2i in N8:
			var next := k + d
			if not cells.has(next):
				continue
			var to := place(next)
			var dist := float(result[k]) + from.distance_to(to)
			if dist > reach or dist + 0.001 >= float(result.get(next, INF)) or absf(to.y - from.y) > rise:
				continue
			if not cast.sees(from + UP * 0.09, to + UP * 0.09):
				continue
			result[next] = dist
			todo.append(next)
	return result


func feet_in(f: Fighter, path: Dictionary) -> bool:
	if preload("res://scripts/duel/pairs/salt_ground.gd").boots(cast, f):
		return false
	if f.in_air() or not is_instance_valid(f.torso):
		return false
	for key: Vector2i in under(f):
		if path.has(key):
			return true
	# A narrow strip can pass between the two sampled boot centres.
	if not f is Creature:
		var p := f.torso.global_position
		var k := key_of(p)
		return cells.has(k) and path.has(k) and absf(f.ground_level - float(cells[k].y)) < 0.35
	return false
