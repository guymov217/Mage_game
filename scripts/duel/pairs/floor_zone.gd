extends RefCounted
## MATTER ON THE FLOOR, cell by cell. It is poured at a spot and runs outward from there: round a pillar and never through it,
## up a step and not up a wall. A cell knows how high the floor is under it, when the matter came, and one number `s` the pair
## reads as it likes (how whole a crust is, how wet, how deep). Feet are looked up in it, a man's and a beast's.
const UP := Vector3.UP
const CELL := 0.2
const AROUND := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
var cast: Node3D
var cells := {}                      # Vector2i -> {y, t, s, n}
var pours: Array = []                # {todo: [[metres, key]], front, mps}
var mps := 3.4
var cap := 420
var first := Vector3.INF


func _init(owner: Node3D, speed := 3.4) -> void:
	cast = owner
	mps = speed


static func key_of(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func place(k: Vector2i) -> Vector3:
	return Vector3((k.x + 0.5) * CELL, float(cells[k].y), (k.y + 0.5) * CELL)


## Pours matter that will run `r` metres out from `at` (a point on the floor). The rim is ragged.
func pour(at: Vector3, r: float) -> void:
	if not first.is_finite():
		first = at
	var mid := key_of(at)
	if not cells.has(mid):
		cells[mid] = {"y": at.y, "t": 0.0, "s": 1.0, "n": hash(mid) & 0xffff}
	var todo := []
	var n := ceili(r / CELL)
	for x in range(-n, n + 1):
		for z in range(-n, n + 1):
			var k := mid + Vector2i(x, z)
			var a := atan2(z, x)
			var d := Vector2(x, z).length() * CELL
			if d > 0.0 and not cells.has(k) and d <= r * (0.88 + 0.09 * sin(a * 3.0 + mid.x) + 0.07 * sin(a * 7.0 + mid.y)):
				todo.append([d, k])
	todo.sort_custom(func(p, q): return p[0] < q[0] or (p[0] == q[0] and p[1] < q[1]))
	pours.append({"todo": todo, "front": 0.0})


func grow(dt: float) -> void:
	for k: Vector2i in cells:
		cells[k].t += dt
	for p: Dictionary in pours:
		p.front += mps * dt
		var todo: Array = p.todo
		while not todo.is_empty() and float(todo[0][0]) <= float(p.front):
			_reach(todo.pop_front()[1])
	pours = pours.filter(func(p): return not (p.todo as Array).is_empty())


func _reach(k: Vector2i) -> void:
	if cells.has(k) or cells.size() >= cap:
		return
	for d: Vector2i in AROUND:
		if cells.has(k + d):
			var from := place(k + d)
			var to := Vector3((k.x + 0.5) * CELL, from.y, (k.y + 0.5) * CELL)
			var foot: Vector3 = cast.ground(to + UP * 0.1, 0.5)
			if foot.is_finite() and absf(foot.y - from.y) <= 0.3 and cast.sees(from + UP * 0.12, foot + UP * 0.12):
				cells[k] = {"y": foot.y, "t": 0.0, "s": 1.0, "n": hash(k) & 0xffff}
				return


func running() -> bool:
	return not pours.is_empty()


func has(p: Vector3) -> bool:
	var k := key_of(p)
	return cells.has(k) and absf(p.y - float(cells[k].y)) < 0.45


## The cells under his feet: a wizard's two, a beast's every part that stands on the floor or is about to.
func under(f: Fighter) -> Array:
	var out := []
	if preload("res://scripts/duel/pairs/salt_ground.gd").boots(cast, f):
		var recipe: Variant = cast.get("spec")
		if recipe != null and "earth" not in [recipe.subject, recipe.payload] and "water" in [recipe.subject, recipe.payload]:
			return out
	var soles := []
	if f is Creature:
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.severed and not p.missing:
				soles.append(p.global_position - UP * p.half_ext.y)
	else:
		soles = RuneTrap.feet_of(f)
	for p: Vector3 in soles:
		if has(p):
			out.append(key_of(p))
	return out


## Every cell within `r` of `at`, for a counter that landed there.
func around(at: Vector3, r: float) -> Array:
	return cells.keys().filter(func(k): return place(k).distance_to(at) <= r)


## Where a bot at `at` would step into it: the nearest cell in reach, or INF.
func near(at: Vector3, r: float) -> Vector3:
	var best := Vector3.INF
	for k: Vector2i in cells:
		var p := place(k)
		var d := (p - at).slide(UP).length()
		if d < r:
			r = d
			best = p
	return best


func middle() -> Vector3:
	if cells.is_empty():
		return first
	var sum := Vector3.ZERO
	for k: Vector2i in cells:
		sum += place(k)
	return sum / cells.size()
