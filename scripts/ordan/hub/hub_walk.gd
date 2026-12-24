extends RefCounted
## Where feet can go in the academy, and the way from one place to another. The map (data/hub_walk.json) is measured from
## the built hub by tests/hub_walk_bake.gd: half-metre cells of the ward, "#" where a wizard does not fit, else the floor's
## height in decimetres from "a". Routes prefer the middle of a way to its walls, then the corners are pulled straight.

const FILE := "res://data/hub_walk.json"
const CELL := 0.5
const WALL := "#"
const EDGE_COST := 4.0            # a cell beside a wall costs this many times an open one
const CROWD_COST := 8.0
const SIDE := 0.35                # a straight leg keeps this much floor on both sides (m)
const NEAR := 8                   # cells searched for floor around a point that is not on it (a door)

var origin := Vector2.ZERO        # the plan point of cell (0, 0)
var size := Vector2i.ZERO
var rows: PackedStringArray = []
var _crowd: Array[Vector3] = []   # people to walk round: plan x, plan y, radius
var _grid := AStarGrid2D.new()


static func open(path := FILE) -> RefCounted:
	var text := FileAccess.get_file_as_string(path)
	var data: Variant = JSON.parse_string(text) if text != "" else null
	if not data is Dictionary:
		return null
	var map: RefCounted = load("res://scripts/ordan/hub/hub_walk.gd").new()
	map.setup(Vector2(data.origin[0], data.origin[1]), PackedStringArray(data.rows))
	return map


func setup(from: Vector2, lines: PackedStringArray) -> void:
	origin = from
	rows = lines
	size = Vector2i(rows[0].length() if not rows.is_empty() else 0, rows.size())
	_grid.region = Rect2i(Vector2i.ZERO, size)
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	for y in size.y:
		for x in size.x:
			var c := Vector2i(x, y)
			if not floor_at(c):
				_grid.set_point_solid(c)
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if floor_at(c + d):
						_grid.set_point_weight_scale(c + d, EDGE_COST)


## People stand here: a way goes round them unless it starts or ends among them.
func keep_clear(at: Vector2, radius: float) -> void:
	_crowd.append(Vector3(at.x, at.y, radius))
	var c := cell(at)
	var n := ceili(radius / CELL)
	for y in range(c.y - n, c.y + n + 1):
		for x in range(c.x - n, c.x + n + 1):
			var q := Vector2i(x, y)
			if floor_at(q) and plan(q).distance_to(at) <= radius:
				_grid.set_point_weight_scale(q, CROWD_COST)


func floor_at(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < size.x and c.y < size.y and rows[c.y][c.x] != WALL


func cell(plan: Vector2) -> Vector2i:
	return Vector2i(((plan - origin) / CELL).round())


func plan(c: Vector2i) -> Vector2:
	return origin + Vector2(c) * CELL


## The floor's height (m) at a plan point (0 off the map).
func height(p: Vector2) -> float:
	var c := nearest(p)
	return 0.0 if c.x < 0 else float(rows[c.y].unicode_at(c.x) - 97) * 0.1


## The closest cell with floor, or (-1, -1).
func nearest(p: Vector2) -> Vector2i:
	var at := cell(p)
	if floor_at(at):
		return at
	var best := Vector2i(-1, -1)
	var gap := INF
	for y in range(at.y - NEAR, at.y + NEAR + 1):
		for x in range(at.x - NEAR, at.x + NEAR + 1):
			var c := Vector2i(x, y)
			if floor_at(c) and plan(c).distance_squared_to(p) < gap:
				gap = plan(c).distance_squared_to(p)
				best = c
	return best


## A straight walk from a to b with floor under it and on both sides.
func clear(a: Vector2, b: Vector2) -> bool:
	var along := b - a
	var n := maxi(1, ceili(along.length() / (CELL * 0.5)))
	var side := along.normalized().orthogonal() * SIDE
	for i in n + 1:
		var p := a + along * (float(i) / float(n))
		for q: Vector2 in [p, p + side, p - side]:
			if not floor_at(cell(q)):
				return false
	for who in _crowd:
		var o := Vector2(who.x, who.y)
		if a.distance_to(o) > who.z and b.distance_to(o) > who.z and Geometry2D.get_closest_point_to_segment(o, a, b).distance_to(o) < who.z:
			return false
	return true


## The corners of the way from one plan point to another, both ends included. Empty when there is none.
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := nearest(from)
	var b := nearest(to)
	var out := PackedVector2Array()
	if a.x < 0 or b.x < 0:
		return out
	var cells := _grid.get_id_path(a, b)
	if cells.is_empty():
		return out
	var pts := PackedVector2Array()
	for c: Vector2i in cells:
		pts.append(plan(c))
	pts[0] = from
	if floor_at(cell(to)):
		pts[-1] = to
	out.append(pts[0])
	var i := 0
	while i < pts.size() - 1:
		var j := pts.size() - 1
		while j > i + 1 and not clear(pts[i], pts[j]):
			j -= 1
		out.append(pts[j])
		i = j
	return out


static func length(path: PackedVector2Array) -> float:
	var sum := 0.0
	for i in path.size() - 1:
		sum += path[i].distance_to(path[i + 1])
	return sum


## Measure the built academy: a cell is floor where a ray finds ground and a standing wizard fits, reached on foot from the
## spawn over steps of at most `step` m. Used by the bake and by the test that keeps the file honest.
static func measure(hub: AcademyHub, step := 0.22) -> Dictionary:
	var space := hub.get_world_3d().direct_space_state
	var from := AcademyHub.WARD.position + Vector2(0.5, 0.5)
	var n := Vector2i(((AcademyHub.WARD.size - Vector2.ONE) / CELL).floor())
	var h := PackedFloat32Array()
	h.resize(n.x * n.y)
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.5
	var fit := PhysicsShapeQueryParameters3D.new()
	fit.shape = cap
	fit.collision_mask = VoxelPart.LAYER_WORLD
	for y in n.y:
		for x in n.x:
			var p := from + Vector2(x, y) * CELL
			var top := HubKit.at(p.x, p.y, 2.6)
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(top, top + Vector3.DOWN * 4.0, VoxelPart.LAYER_WORLD))
			var at := NAN
			if not hit.is_empty():
				at = (hit.position as Vector3).y
				fit.transform = Transform3D(Basis(), Vector3(top.x, at + 1.05, top.z))
				if not space.intersect_shape(fit, 1).is_empty():
					at = NAN
			h[y * n.x + x] = at
	var seen := PackedByteArray()
	seen.resize(h.size())
	var start := Vector2i(((Vector2.ZERO - from) / CELL).round())
	var queue: Array[Vector2i] = [start]
	seen[start.y * n.x + start.x] = 1
	while not queue.is_empty():
		var c: Vector2i = queue.pop_back()
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var q := c + d
			if q.x < 0 or q.y < 0 or q.x >= n.x or q.y >= n.y:
				continue
			var k := q.y * n.x + q.x
			if seen[k] == 1 or is_nan(h[k]) or absf(h[k] - h[c.y * n.x + c.x]) > step:
				continue
			seen[k] = 1
			queue.append(q)
	var lines := PackedStringArray()
	for y in n.y:
		var line := ""
		for x in n.x:
			var k := y * n.x + x
			# The upper side of a drop is a wall to the map: nobody is sent over it.
			var drop := false
			for d: Vector2i in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
				var q := Vector2i(x, y) + d
				if q.x >= 0 and q.y >= 0 and q.x < n.x and q.y < n.y:
					var o := q.y * n.x + q.x
					drop = drop or (seen[o] == 1 and seen[k] == 1 and h[k] - h[o] > step)
			line += WALL if seen[k] == 0 or drop else char(97 + clampi(roundi(h[k] * 10.0), 0, 25))
		lines.append(line)
	return {"origin": [from.x, from.y], "rows": lines}
