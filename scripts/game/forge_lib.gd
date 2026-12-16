class_name ForgeLib
extends RefCounted
## The workshop's logic (forge.js and weaponDesign.js computeStats): weapon stats from the
## voxels, drawing helpers (lines, boxes), auto-sharpen and auto-grip, the guided forge (a base
## card and up to two modifier cards built into voxels by simple_weapon), "surprise me", the
## blacksmith's opinion and the dummy's verdict. No UI: tests use it directly.

## Room to try things: a weapon up to about 3.5 m long, 1.3 m wide and half a metre thick.
const GRID := {"minX": -16, "maxX": 16, "minY": -16, "maxY": 90, "minZ": -6, "maxZ": 6}
const MAX_VOXELS := 1600
const CHAIN_LINK := 0.07
const METALS := ["steel", "iron", "bronze", "gold", "stone", "bone"]

static func in_grid(x: int, y: int, z: int) -> bool:
	return x >= GRID.minX and x <= GRID.maxX and y >= GRID.minY and y <= GRID.maxY and z >= GRID.minZ and z <= GRID.maxZ

static func empty_design(name := "New weapon") -> Dictionary:
	return {"name": name, "kind": "weapon", "twoHanded": false, "sharpness": 0.8, "voxels": []}

static func set_voxel(d: Dictionary, x: int, y: int, z: int, mat: String, type: String) -> bool:
	if not in_grid(x, y, z):
		return false
	# (While a weapon is being built from numbers, simple_weapon keeps an index of the cells: a body of a thousand voxels took half a second
	# to scan for its own cells. A design in hand has none, and is scanned as ever.)
	var ix = d.get("_ix")
	if ix is Dictionary:
		var cell := Vector3i(x, y, z)
		if ix.has(cell):
			d.voxels[ix[cell]] = [x, y, z, mat, type]
			return true
		if d.voxels.size() >= MAX_VOXELS:
			return false
		ix[cell] = d.voxels.size()
		d.voxels.append([x, y, z, mat, type])
		return true
	for i in d.voxels.size():
		var v: Array = d.voxels[i]
		if int(v[0]) == x and int(v[1]) == y and int(v[2]) == z:
			d.voxels[i] = [x, y, z, mat, type]
			return true
	if d.voxels.size() >= MAX_VOXELS:
		return false
	d.voxels.append([x, y, z, mat, type])
	return true

static func remove_voxel(d: Dictionary, x: int, y: int, z: int) -> bool:
	for i in d.voxels.size():
		var v: Array = d.voxels[i]
		if int(v[0]) == x and int(v[1]) == y and int(v[2]) == z:
			d.voxels.remove_at(i)
			return true
	return false

static func box(d: Dictionary, x0: int, x1: int, y0: int, y1: int, z0: int, z1: int, mat: String, type: String) -> void:
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			for z in range(z0, z1 + 1):
				set_voxel(d, x, y, z, mat, type)

static func _mass(mat: String) -> float:
	return float(Data.material(mat).get("mass", 0.02))

## The hand points (voxel units) for the main and the off hand, or null with no grip.
static func grip_points(d: Dictionary) -> Variant:
	# Where the builder put the hands (the forge's Move hand: on any block of it), while there
	# is still a block there; one-handed, only the main hand's place counts.
	var gs = d.get("grips")
	if gs is Dictionary and gs.has("main") and gs.has("off"):
		var two: bool = d.get("twoHanded", false)
		var both := true
		for k in (["main", "off"] if two else ["main"]):
			var q := Vector3(gs[k][0], gs[k][1], gs[k][2])
			if not d.voxels.any(func(g): return Vector3(g[0], g[1], g[2]).distance_to(q) < 1.5):
				both = false
		if both:
			var m := Vector3(gs.main[0], gs.main[1], gs.main[2])
			return {"main": m, "off": Vector3(gs.off[0], gs.off[1], gs.off[2]) if two else m + Vector3(0, -2, 0)}
	var grips: Array = d.voxels.filter(func(v): return v[4] == "grip")
	if grips.is_empty():
		return null
	grips.sort_custom(func(a, b): return a[1] < b[1])
	var avg := func(list: Array) -> Vector3:
		var p := Vector3.ZERO
		for g in list:
			p += Vector3(g[0], g[1], g[2])
		return p / list.size()
	if not d.get("twoHanded", false) or grips.size() < 2:
		var m: Vector3 = avg.call(grips)
		return {"main": m, "off": m + Vector3(0, -2, 0)}
	var top: Array = grips.slice(int(grips.size() / 2))
	var bottom: Array = grips.slice(0, maxi(1, int(grips.size() / 3)))
	return {"main": avg.call(top), "off": avg.call(bottom)}

## On a long haft (a pole hammer, a pike) the hands go apart as on a real one, about a fifth
## of its length (to 11 voxels, 45 cm): put together at the butt as the builder left them, the
## haft stuck out stiff from two fists side by side, a pointer turned about the shoulder (user
## video). The off hand slides down the haft away from the main one while there is haft there,
## else the main hand goes up it. Presets (none longer than 48 voxels) are as they were.
const LONG_HAFT := 48.0
static func spread_hands(voxels: Array, g: Dictionary) -> Dictionary:
	var m: Vector3 = g.main
	var o: Vector3 = g.off
	var u := (o - m).normalized() if o.distance_to(m) > 0.5 else Vector3(0, -1, 0)
	var lo := INF
	var hi := -INF
	var at := {}
	for v in voxels:
		var p := Vector3(v[0], v[1], v[2])
		lo = minf(lo, p.dot(u))
		hi = maxf(hi, p.dot(u))
		at[Vector3i(v[0], v[1], v[2])] = true
	var length := hi - lo + 1.0
	if length <= LONG_HAFT:
		return g
	var want := clampf(0.2 * length, HANDS_APART, 11.0)
	var gap := o.distance_to(m)
	if gap >= want:
		return g
	var has := func(p: Vector3) -> bool: return at.has(Vector3i(roundi(p.x), roundi(p.y), roundi(p.z)))
	var k := ceilf(want)
	# Down the haft from the main hand; with no haft left there (both at the butt), the main
	# hand goes up it instead, the off hand staying at the end (the hands kept in their order:
	# the off hand above the main one twisted him round).
	for pair in [[m, u], [o, -u]]:
		var from: Vector3 = pair[0]
		var dir: Vector3 = pair[1]
		var ok := true
		for i in range(1, int(k) + 1):
			if not has.call(from + dir * float(i)):
				ok = false
				break
		if ok:
			return {"main": m, "off": m + dir * k} if from == m else {"main": o + dir * k, "off": o}
	return g

## Two fists on a haft need room: the hands at least this far apart (voxels, 12 cm). Closer, they
## were crushed together on a short grip, and the arms locked against each other in a swing.
const HANDS_APART := 3.0
const FACES := [Vector3i.RIGHT, Vector3i.LEFT, Vector3i.UP, Vector3i.DOWN, Vector3i.BACK, Vector3i.FORWARD]   # +x -x +y -y +z -z
const FACE_NAMES := ["right", "left", "up", "down", "front", "back"]

## The way a sharp voxel was set to face at the forge (an index into FACES), or -1 for none: then
## it is read off the weapon's shape (VoxelPart.taper_code).
static func face_of(v) -> int:
	if v is Array and v.size() > 5 and (v[5] is int or v[5] is float) and (String(v[4]) == "edge" or String(v[4]) == "point"):
		var f := int(v[5])
		return f if f >= 0 and f < 6 else -1
	return -1

## The face index of a unit step `d` (one of FACES), -1 for anything else.
static func face_index(d: Vector3i) -> int:
	return FACES.find(d)

## Where both hands go on `d` held in two: its own two-handed grips, or, made for one hand, the
## main hand where it is and the other at the far end of the grip. Null when the grip is too
## short for two fists (a gladius, a dagger, a hammer: they stay one-handed).
static func two_hand_points(d: Dictionary) -> Variant:
	var g = grip_points(d)
	if g == null:
		return null
	if d.get("twoHanded", false):
		g = spread_hands(d.voxels, g)
		return g if (g.main as Vector3).distance_to(g.off) >= HANDS_APART - 0.01 else null
	var far = null
	var fd := 0.0
	for v in d.voxels:
		if v[4] == "grip":
			var p := Vector3(v[0], v[1], v[2])
			var dd := p.distance_to(g.main)
			if dd > fd:
				fd = dd
				far = p
	return {"main": g.main, "off": far} if fd >= HANDS_APART - 0.01 else null

## The counterweight the builder set with the balance tool (weaponDesign.js ballast).
static func ballast(d: Dictionary) -> Variant:
	var want = d.get("balance")
	if not (want is Array) or want.size() < 3 or d.voxels.is_empty():
		return null
	var mass := 0.0
	var c0 := Vector3.ZERO
	for v in d.voxels:
		var m := _mass(v[3])
		mass += m
		c0 += Vector3(v[0], v[1], v[2]) * m
	if mass <= 0.0:
		return null
	c0 /= mass
	var dv := Vector3(want[0], want[1], want[2]) - c0
	var l := dv.length()
	if l < 0.3:
		return null
	var u := dv / l
	var far := 0.0
	for v in d.voxels:
		far = maxf(far, (Vector3(v[0], v[1], v[2]) - c0).dot(u))
	if far < 0.5:
		return null
	var shift := minf(l, 0.6 * far)
	return {"k": shift / far, "p": c0 + u * far, "com": c0 + u * shift, "mass": mass}

## What a fighter feels in the hand (weaponDesign.js computeStats).
static func compute_stats(d: Dictionary) -> Dictionary:
	var s: float = Data.weapon_voxel
	var mass := 0.0
	var com := Vector3.ZERO
	var edge := 0
	var point := 0
	var hards := []
	for v in d.voxels:
		var m := _mass(v[3])
		mass += m
		com += Vector3(v[0], v[1], v[2]) * m
		if v[4] == "edge" or v[4] == "point":
			if v[4] == "edge":
				edge += 1
			else:
				point += 1
			hards.append(float(Data.material(v[3]).get("hardness", 0.5)))
	if mass > 0.0:
		com /= mass
	var grips = grip_points(d)
	var bl = ballast(d)
	if bl != null:
		com = bl.com
	var g: Vector3 = grips.main if grips != null else com
	var inertia := 0.0
	var reach := 0.0
	for v in d.voxels:
		var r := (Vector3(v[0], v[1], v[2]) - g) * s
		inertia += _mass(v[3]) * r.length_squared()
		reach = maxf(reach, r.length() + s * 0.5)
	if bl != null:
		var rb: Vector3 = (bl.p - g) * s
		inertia = inertia * (1.0 - bl.k) + bl.k * mass * rb.length_squared()
	if d.get("chain") is Dictionary:
		var hm := 0.0
		for v in d.chain.head.voxels:
			hm += _mass(v[3])
		mass += hm
		inertia += hm * pow(reach + int(d.chain.links) * CHAIN_LINK, 2) * 0.5
		reach += int(d.chain.links) * CHAIN_LINK * 0.6 + 0.1
	var strength := 95.0 if d.get("twoHanded", false) else 55.0
	# The edge cuts as its better half does: a stone or a gem set into a steel edge is an edge of
	# steel still, with something added (user: what is added never takes away from what is
	# there). Each blow is the stuff of the part of the blade that lands (Combat).
	hards.sort()
	hards.reverse()
	var best_n := ceili(hards.size() * 0.5)
	var avg_hard := 0.0
	for i in best_n:
		avg_hard += float(hards[i]) / best_n
	var sharpness := float(d.get("sharpness", 0.8))
	var out := {
		"mass": mass, "com": [com.x, com.y, com.z], "balance": (com.y - g.y) * s, "inertia": inertia, "reach": reach,
		"swingSpeed": minf(30.0, sqrt(strength / (inertia + 0.02))) if inertia > 0.0 else 30.0,
		"edge": edge, "point": point, "voxelCount": d.voxels.size(), "counterweight": bl.k if bl != null else 0.0,
		"cut": avg_hard * sharpness if edge > 0 else 0.0, "pierce": avg_hard * sharpness if point > 0 else 0.0,
		"crush": minf(1.0, mass / 4.0), "tooHeavy": not d.get("twoHanded", false) and inertia > 1.2, "hasGrip": grips != null,
	}
	# A bow is what it shoots (BowDesign), not what it would do swung: its bars and its verdict are that.
	if BowDesign.is_bow(d):
		out["bow"] = BowDesign.stats(d)
	return out

# ---------- Drawing ----------

const SIDES := [Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, 1), Vector3i(0, 0, -1)]

## Of the cells `add`, those that hold on to the weapon (`cells`: Vector3i -> anything): face to
## face with it, or with another new one that does. Nothing is set in the air.
static func attached(cells: Dictionary, add: Array) -> Array:
	var on := {}
	var left := add.duplicate()
	var grew := true
	while grew and not left.is_empty():
		grew = false
		for c in left.duplicate():
			for d in SIDES:
				if cells.has(c + d) or on.has(c + d):
					on[c] = true
					left.erase(c)
					grew = true
					break
	return add.filter(func(c): return on.has(c))

## The weapon's pieces: sets of cells joined face to face, the largest first.
static func pieces(cells: Dictionary) -> Array:
	var seen := {}
	var out := []
	for c0 in cells:
		if seen.has(c0):
			continue
		var piece := []
		var stack := [c0]
		seen[c0] = true
		while not stack.is_empty():
			var c: Vector3i = stack.pop_back()
			piece.append(c)
			for d in SIDES:
				var n: Vector3i = c + d
				if cells.has(n) and not seen.has(n):
					seen[n] = true
					stack.append(n)
		out.append(piece)
	out.sort_custom(func(a, b): return a.size() > b.size())
	return out

## What stays on the anvil when the weapon is cut in two: the piece with the grip in it (the
## biggest such), or else the biggest. The rest falls off.
static func kept_piece(cells: Dictionary) -> Array:
	var ps := pieces(cells)
	if ps.is_empty():
		return []
	for p in ps:
		if p.any(func(c): return cells[c] is Array and cells[c].size() > 1 and cells[c][1] == "grip"):
			return p
	return ps[0]

## A line from `a` to `b` in any direction, every cell joined face to face to the one before
## (a slanting line climbs as a staircase, so none of it hangs by a corner).
static func line_path(a: Vector3i, b: Vector3i) -> Array:
	var out := [a]
	var p := a
	var d := b - a
	var n := Vector3(absi(d.x), absi(d.y), absi(d.z))
	var done := Vector3.ZERO
	while p != b:
		# The axis furthest behind on its share of the way takes the next step.
		var best := -1
		var lag := INF
		for i in 3:
			if done[i] < n[i]:
				var t := (done[i] + 0.5) / n[i]
				if t < lag:
					lag = t
					best = i
		var step := Vector3i.ZERO
		step[best] = signi(d[best])
		p += step
		done[best] += 1.0
		out.append(p)
	return out

static func line_cells(a: Vector3i, b: Vector3i) -> Array:
	var n := maxi(absi(b.x - a.x), maxi(absi(b.y - a.y), absi(b.z - a.z)))
	var out := []
	var seen := {}
	for i in n + 1:
		var t := float(i) / n if n > 0 else 0.0
		var c := Vector3i(roundi(a.x + (b.x - a.x) * t), roundi(a.y + (b.y - a.y) * t), roundi(a.z + (b.z - a.z) * t))
		if not seen.has(c):
			seen[c] = true
			out.append(c)
	return out

static func box_cells(a: Vector3i, b: Vector3i) -> Array:
	var out := []
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			for z in range(mini(a.z, b.z), maxi(a.z, b.z) + 1):
				out.append(Vector3i(x, y, z))
	return out

# ---------- Picked blocks: what the forge's Select tool does with them ----------
# A weapon here is `cells` (Vector3i -> [mat, job, face]); a pick is a set of its cells (Vector3i -> true).

## The blocks of `cells` inside the box between the corners `a` and `b` (in any order).
static func blocks_in_box(cells: Dictionary, a: Vector3i, b: Vector3i) -> Dictionary:
	var out := {}
	var lo := Vector3i(mini(a.x, b.x), mini(a.y, b.y), mini(a.z, b.z))
	var hi := Vector3i(maxi(a.x, b.x), maxi(a.y, b.y), maxi(a.z, b.z))
	for k in cells:
		if k.x >= lo.x and k.x <= hi.x and k.y >= lo.y and k.y <= hi.y and k.z >= lo.z and k.z <= hi.z:
			out[k] = true
	return out

## The part of the weapon that the block `at` belongs to: the blocks of the same stuff doing the same job that are joined to it face to face (a guard, a head, a grip).
static func part_of(cells: Dictionary, at: Vector3i) -> Dictionary:
	var out := {}
	if not cells.has(at):
		return out
	var mat = cells[at][0]
	var job = cells[at][1]
	out[at] = true
	var stack := [at]
	while not stack.is_empty():
		var c: Vector3i = stack.pop_back()
		for d in SIDES:
			var n: Vector3i = c + d
			if not out.has(n) and cells.has(n) and cells[n][0] == mat and cells[n][1] == job:
				out[n] = true
				stack.append(n)
	return out

## Corners of the box round a pick: [lowest, highest].
static func pick_box(sel: Dictionary) -> Array:
	var lo := Vector3i(1 << 20, 1 << 20, 1 << 20)
	var hi := Vector3i(-(1 << 20), -(1 << 20), -(1 << 20))
	for k in sel:
		lo = Vector3i(mini(lo.x, k.x), mini(lo.y, k.y), mini(lo.z, k.z))
		hi = Vector3i(maxi(hi.x, k.x), maxi(hi.y, k.y), maxi(hi.z, k.z))
	return [lo, hi]

## A change of place for picked blocks, as a small dictionary: {"kind": "shift", "by"}, {"kind": "turn", "axis", "dir", "c2"} (a quarter turn about the axis 0 x, 1 y, 2 z through the middle of the pick's box,
## `c2` twice that middle; dir 1 or -1) or {"kind": "flip", "axis", "c2"} (the pick turned over across the middle of its box). Every change keeps the blocks on the grid's cells.
static func shift_op(by: Vector3i) -> Dictionary:
	return {"kind": "shift", "by": by}

static func turn_op(sel: Dictionary, axis: int, dir := 1) -> Dictionary:
	var bx := pick_box(sel)
	return {"kind": "turn", "axis": axis, "dir": 1 if dir >= 0 else -1, "c2": (bx[0] as Vector3i) + (bx[1] as Vector3i)}

static func flip_op(sel: Dictionary, axis: int) -> Dictionary:
	var bx := pick_box(sel)
	return {"kind": "flip", "axis": axis, "c2": (bx[0] as Vector3i) + (bx[1] as Vector3i)}

## A quarter turn of the vector `v` about `axis` (right-handed), by `dir` (1 or -1).
static func _quarter(v: Vector3i, axis: int, dir: int) -> Vector3i:
	match axis:
		0:
			return Vector3i(v.x, -v.z, v.y) if dir > 0 else Vector3i(v.x, v.z, -v.y)
		1:
			return Vector3i(v.z, v.y, -v.x) if dir > 0 else Vector3i(-v.z, v.y, v.x)
	return Vector3i(-v.y, v.x, v.z) if dir > 0 else Vector3i(v.y, -v.x, v.z)

## Where the block `p` goes under the change `op`. (A turn about a middle between two cells puts a block half a cell off: it goes to the cell on the high side.)
static func moved(op: Dictionary, p: Vector3i) -> Vector3i:
	match String(op.get("kind", "")):
		"shift":
			return p + (op.by as Vector3i)
		"turn":
			var c2: Vector3i = op.c2
			var r := _quarter(p * 2 - c2, int(op.axis), int(op.dir)) + c2
			return Vector3i(floori((r.x + 1) / 2.0), floori((r.y + 1) / 2.0), floori((r.z + 1) / 2.0))
		"flip":
			var c2: Vector3i = op.c2
			var q := p
			q[int(op.axis)] = c2[int(op.axis)] - p[int(op.axis)]
			return q
	return p

## Which way a direction `d` (a sharp block's way to face) points after the change `op`.
static func moved_dir(op: Dictionary, d: Vector3i) -> Vector3i:
	match String(op.get("kind", "")):
		"turn":
			return _quarter(d, int(op.axis), int(op.dir))
		"flip":
			var q := d
			q[int(op.axis)] = -d[int(op.axis)]
			return q
	return d

## The weapon `cells` with the picked blocks put through `op`: they leave where they were (`keep`: the originals stay, a copy is made) and take the place of whatever stands where they land;
## a sharp block faces as its block was turned. {"cells": the new weapon, "sel": where the picked blocks are now}.
static func carry(cells: Dictionary, sel: Dictionary, op: Dictionary, keep := false) -> Dictionary:
	var out := cells.duplicate()
	if not keep:
		for k in sel:
			out.erase(k)
	var now := {}
	for k in sel:
		if not cells.has(k):
			continue
		var cc: Array = (cells[k] as Array).duplicate()
		if cc.size() > 2 and int(cc[2]) >= 0 and int(cc[2]) < FACES.size():
			cc[2] = face_index(moved_dir(op, FACES[int(cc[2])]))
		var q := moved(op, k)
		out[q] = cc
		now[q] = true
	return {"cells": out, "sel": now}

## The weapon with the picked blocks made of `mat` and/or doing `job` ("" leaves it as it is). A block that no longer cuts or stabs forgets which way it faced; one that starts to, faces as its shape has it.
static func remade(cells: Dictionary, sel: Dictionary, mat := "", job := "") -> Dictionary:
	var out := cells.duplicate()
	for k in sel:
		if not cells.has(k):
			continue
		var c: Array = (cells[k] as Array).duplicate()
		while c.size() < 3:
			c.append(-1)
		if mat != "":
			c[0] = mat
		if job != "":
			var was_sharp := String(c[1]) == "edge" or String(c[1]) == "point"
			c[1] = job
			if not (job == "edge" or job == "point") or not was_sharp:
				c[2] = -1
		out[k] = c
	return out

## What is wrong with `cells` as a weapon, as a word: "grid" (a block off the grid), "many" (more blocks than the anvil holds), "pieces" (not one piece), or "" for a weapon that holds.
static func fault(cells: Dictionary) -> String:
	if cells.size() > MAX_VOXELS:
		return "many"
	for k in cells:
		if not in_grid(k.x, k.y, k.z):
			return "grid"
	if pieces(cells).size() > 1:
		return "pieces"
	return ""

## Metal outline becomes edge, the very tip a point, the rest stays blunt; grips and non-metal
## voxels are left alone. Returns how many changed.
static func auto_sharpen(d: Dictionary) -> int:
	var at := {}
	for v in d.voxels:
		at[Vector3i(v[0], v[1], v[2])] = v
	var metal: Array = d.voxels.filter(func(v): return METALS.has(v[3]) and v[4] != "grip")
	if metal.is_empty():
		return 0
	var max_y := -999
	for v in metal:
		max_y = maxi(max_y, int(v[1]))
	var tip_row := metal.filter(func(o): return int(o[1]) == max_y).size()
	var changed := 0
	for v in metal:
		var x: int = v[0]
		var y: int = v[1]
		var z: int = v[2]
		var side_open := not at.has(Vector3i(x - 1, y, z)) or not at.has(Vector3i(x + 1, y, z))
		var flat := not at.has(Vector3i(x, y, z - 1)) and not at.has(Vector3i(x, y, z + 1))
		var type := "blunt"
		if y == max_y and not at.has(Vector3i(x, y + 1, z)) and tip_row <= 2:
			type = "point"
		elif side_open and flat:
			type = "edge"
		if v[4] != type:
			v[4] = type
			changed += 1
	return changed

## A handle where there is none: the lowest column of wood or leather (or the lowest voxels).
static func auto_grip(d: Dictionary, length := 5) -> int:
	if d.voxels.is_empty() or d.voxels.any(func(v): return v[4] == "grip"):
		return 0
	var soft: Array = d.voxels.filter(func(v): return v[3] == "wood" or v[3] == "leather")
	var pool: Array = soft if not soft.is_empty() else d.voxels
	var min_y := 999
	for v in pool:
		min_y = mini(min_y, int(v[1]))
	var low: Array = pool.filter(func(v): return int(v[1]) == min_y)
	low.sort_custom(func(a, b): return absi(a[0]) < absi(b[0]))
	var base: Array = low[0]
	var n := 0
	for y in range(int(base[1]), int(base[1]) + length):
		var found := false
		for v in d.voxels:
			if int(v[0]) == int(base[0]) and int(v[1]) == y and int(v[2]) == int(base[2]):
				v[4] = "grip"
				found = true
				n += 1
				break
		if not found:
			break
	return n

# ---------- Names and "surprise me" ----------

const ADJ := ["Squeaky", "Unholy", "Slightly Used", "Grandma's", "The Emperor's", "Soggy", "Very Sharp", "Bent", "Legendary", "Questionable", "Haunted", "Discount", "Overcompensating", "Polite", "Angry"]
const NOUN := {"blade": ["Toothpick", "Cleaver", "Letter Opener", "Butter Knife", "Widowmaker"], "axe": ["Chopper", "Divorce Papers", "Lumberjack", "Problem Solver"], "mace": ["Bonker", "Lollipop", "Meat Tenderizer", "Headache"], "polearm": ["Shish Kebab", "Back Scratcher", "Long Argument", "Pokey Stick"], "silly": ["Spork", "Fork of Destiny", "Pool Noodle", "Ladle"],
	"fork": ["Spork", "Fork of Destiny", "Pitchfork"], "paddle": ["Ladle", "Frying Pan"], "noodle": ["Pool Noodle", "Baguette", "Rolling Pin"], "crook": ["Candy Cane", "Shepherd's Crook"],
	"slab": ["Slab"], "key": ["Giant Key"], "glow": ["Glow Stick"], "wand": ["Wand"], "crowbar": ["Crowbar"], "pickaxe": ["Pickaxe"], "wrench": ["Wrench"], "chainsaw": ["Chainsaw"],
	"plunger": ["Plunger"], "duck": ["Rubber Duck"], "banana": ["Banana"], "bat": ["Baseball Bat"], "racket": ["Racket"], "anvil": ["Anvil"]}
const SUFFIX := ["", "", " of Doom", " of Mild Inconvenience", " +1", " (Do Not Touch)", " of the Drunk Senator", " II: The Return", " of Regret"]

static func _pick(a: Array, rng: RandomNumberGenerator):
	return a[rng.randi_range(0, a.size() - 1)]

## (Made in the player's language, like a name he typed: "{adj} {noun}{suffix}" puts the words
## in that language's order.)
static func weapon_name(kind: String, rng: RandomNumberGenerator, gag := "") -> String:
	# (A weapon with a joke fastened to it is named for the joke: a Googly-Eyed Spork.)
	var adj := Loc.t(String(GAGS[gag])) if GAGS.has(gag) else Loc.t(String(_pick(ADJ, rng)))
	var noun := Loc.t(String(_pick(NOUN[kind], rng)))
	var suffix := str(_pick(SUFFIX, rng))
	var fmt := Loc.t("{adj} {noun}{suffix}")
	var full := fmt.format({"adj": adj, "noun": noun, "suffix": Loc.t(suffix) if suffix != "" else ""})
	var base := fmt.format({"adj": adj, "noun": noun, "suffix": ""})
	return full if full.length() <= 32 else (base if base.length() <= 32 else noun.substr(0, 32))

static func surprise_weapon(rng: RandomNumberGenerator) -> Dictionary:
	var kind: String = _pick(["blade", "blade", "axe", "mace", "polearm", "silly"], rng)
	var gag := _gag_roll(rng, SURPRISE_GAG_CHANCE)
	var d := empty_design(weapon_name(kind, rng, gag))
	var metal: String = _pick(["steel", "steel", "iron", "iron", "gold", "stone"], rng)
	var haft: String = _pick(["wood", "wood", "wood", "iron"], rng)
	var grip := rng.randi_range(3, 12 if kind == "polearm" else 6)
	for y in grip:
		set_voxel(d, 0, y, 0, haft, "grip")
	if rng.randf() < 0.6:
		var pm: String = _pick(["lead", "iron", "iron"], rng)
		set_voxel(d, 0, -1, 0, pm, "blunt")
		for o in [Vector3i(1, -1, 0), Vector3i(-1, -1, 0), Vector3i(0, -1, 1), Vector3i(0, -1, -1)]:
			set_voxel(d, o.x, o.y, o.z, pm, "blunt")
	var top := grip
	if kind == "polearm":
		var l := rng.randi_range(12, 26)
		for y in range(top, top + l):
			set_voxel(d, 0, y, 0, "wood", "blunt")
		top += l
	elif kind != "blade":
		var l2 := rng.randi_range(4, 12)
		for y in range(top, top + l2):
			set_voxel(d, 0, y, 0, "wood" if haft == "leather" else haft, "blunt")
		top += l2
	if kind == "blade" or kind == "polearm":
		if rng.randf() < 0.7:
			var guard: String = _pick(["iron", "iron", "gold"], rng)
			for x in range(-2, 3):
				set_voxel(d, x, top, 0, guard, "blunt")
			set_voxel(d, 0, top, -1, guard, "blunt")
			set_voxel(d, 0, top, 1, guard, "blunt")
		top += 1
		var bl := rng.randi_range(3, 7) if kind == "polearm" else rng.randi_range(8, 26)
		var w := rng.randi_range(0, 2)
		for y in range(top, top + bl):
			for x in range(-w, w + 1):
				set_voxel(d, x, y, 0, metal, "blunt")
			# A spine down the middle: the blade has a thickness (thin at the edges, thick at the
			# core), not a sheet of one voxel. Not near the tip, nor on a needle of a blade.
			if w >= 1 and y < top + bl - 2:
				set_voxel(d, 0, y, -1, metal, "blunt")
				set_voxel(d, 0, y, 1, metal, "blunt")
		for i in mini(2, w + 1):
			set_voxel(d, 0, top + bl + i, 0, metal, "blunt")
	elif kind == "axe":
		var h := rng.randi_range(3, 7)
		var reach := rng.randi_range(3, 6)
		var dbl := rng.randf() < 0.4
		for y in range(top - h, top):
			for x in range(1, reach + 1):
				set_voxel(d, x, y, 0, metal, "blunt")
				if dbl:
					set_voxel(d, -x, y, 0, metal, "blunt")
				# The cheeks of the head are thick where it sits on the haft, thin to the edge.
				if x <= mini(2, reach - 1):
					for z in [-1, 1]:
						set_voxel(d, x, y, z, metal, "blunt")
						if dbl:
							set_voxel(d, -x, y, z, metal, "blunt")
	elif kind == "mace":
		var r := rng.randi_range(1, 3)
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				for z in range(-r, r + 1):
					if x * x + y * y + z * z <= r * r + 1:
						set_voxel(d, x, top + r + y, z, metal, "blunt")
		if rng.randf() < 0.6:
			for xz in [[r + 1, 0], [-r - 1, 0], [0, r + 1], [0, -r - 1]]:
				set_voxel(d, xz[0], top + r, xz[1], "steel", "point")
	else:
		for x in range(-2, 3):
			for y in 4:
				for z in [-1, 0, 1]:
					set_voxel(d, x, top + y, z, metal, "blunt")
		for x in [-2, 0, 2]:
			for y in range(4, 7):
				set_voxel(d, x, top + y, 0, metal, "point")
	auto_sharpen(d)
	one_piece(d)
	add_gag(d, gag, {"gagGem": _pick(["ruby", "emerald", "sapphire"], rng)})
	d.sharpness = roundf((0.5 + rng.randf() * 0.5) * 20.0) / 20.0
	d.twoHanded = compute_stats(d).tooHeavy or (kind == "polearm" and rng.randf() < 0.5)
	return d

## A loose piece joined on instead of thrown away (a ready-made weapon's feathers, an eye, a
## string): from its nearest cell to the nearest of the weapon's, a straight run of cells in
## the loose piece's own stuff, one axis at a time. Returns how many voxels were added.
static func bridge(d: Dictionary) -> int:
	var added := 0
	for guard in 64:
		var cells := {}
		for v in d.voxels:
			cells[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
		var ps := pieces(cells)
		if ps.size() <= 1:
			return added
		var main := kept_piece(cells)
		var loose: Array = ps[0] if ps[0] != main else ps[1]
		var best := INF
		var a := Vector3i.ZERO
		var b := Vector3i.ZERO
		for c in loose:
			for m in main:
				var dd: float = absi(c.x - m.x) + absi(c.y - m.y) + absi(c.z - m.z)
				if dd < best:
					best = dd
					a = c
					b = m
		var look: Array = cells[a]
		var job: String = "blunt" if look[1] == "grip" else String(look[1])
		var p := a
		for axis in 3:
			while p[axis] != b[axis]:
				p[axis] += signi(b[axis] - p[axis])
				if not cells.has(p):
					d.voxels.append([p.x, p.y, p.z, look[0], job])
					cells[p] = [look[0], job]
					added += 1
	return added

## Whatever is not joined, face to face, to the piece with the grip is taken off: nothing of a
## weapon hangs in the air. Returns how many voxels went.
static func one_piece(d: Dictionary) -> int:
	var cells := {}
	for v in d.voxels:
		cells[Vector3i(int(v[0]), int(v[1]), int(v[2]))] = [v[3], v[4]]
	var keep := {}
	for c in kept_piece(cells):
		keep[c] = true
	var before: int = d.voxels.size()
	d.voxels = d.voxels.filter(func(v): return keep.has(Vector3i(int(v[0]), int(v[1]), int(v[2]))))
	return before - d.voxels.size()

# ---------- The blacksmith and the dummy ----------

static func blacksmith_says(d: Dictionary, st := {}) -> String:
	if st.is_empty():
		st = compute_stats(d)
	var n: int = maxi(1, d.voxels.size())
	var share := func(m: String) -> float: return d.voxels.filter(func(v): return v[3] == m).size() / float(n)
	if d.voxels.is_empty():
		return "An empty anvil. Draw something. Anything. Please."
	if not st.hasGrip:
		return "Lovely. And where exactly do you plan to hold it? Put a few Hold blocks at the bottom."
	if share.call("rubber") > 0.5:
		return "It squeaks. The crowd will love you. Your enemies will be confused."
	if share.call("fish") > 0.5:
		return "That is a fish. I am a blacksmith. Why am I holding a fish?"
	if share.call("gold") > 0.4:
		return "All gold? Shiny, heavy and soft as butter. The Emperor approves, physics does not."
	if share.call("lead") > 0.2:
		return "Is that... lead? You will need to bench press a horse to swing this."
	if d.get("kind", "weapon") == "shield":
		return "A door. You made a door. A very safe door." if st.mass > 4.0 else "A fine shield. Hide behind it and judge people."
	if st.voxelCount < 8:
		return "Is this a weapon or a toothpick? Even the rats are laughing."
	if st.reach > 1.4:
		return "You could poke someone in the next city with this."
	if st.balance > 0.5:
		return "All the weight is at the far end. It will hit like a cart, and turn like one too."
	if st.edge == 0 and st.point == 0 and st.crush < 0.15:
		return "No edge, no point, no weight. You will tickle them to death."
	if st.edge == 0 and st.point == 0:
		return "A proper bonker. No cutting, but heads will ring like bells."
	if st.cut > 0.7 and st.swingSpeed > 10.0:
		return "Sharp and quick. Now that is a gladiator's weapon."
	if st.point > 0 and st.edge == 0:
		return "Pointy! Thrust with C for best results."
	if st.mass < 0.6:
		return "Light as a feather. Fast, but do not expect to cut through armour."
	return "Not bad. Not bad at all. Go hit something with it."

## The numbers a fighter cares about, 0..1: how fast, how hard, how far, and how hard still
## through an iron plate (vs_armour).
static func three_bars(st: Dictionary) -> Dictionary:
	if st.has("bow"):
		return BowDesign.bars(st.bow)
	return {
		"speed": clampf(float(st.swingSpeed) / 14.0, 0.0, 1.0),
		"damage": clampf(maxf(float(st.cut), maxf(float(st.pierce) * 0.9, float(st.crush) * 1.2)), 0.0, 1.0),
		"reach": clampf(float(st.reach) / 1.5, 0.0, 1.0),
		"armour": vs_armour(st),
	}

## The names of the five bars, in the words of what is made: a bow's are what it shoots (user: the forge's bow was only for looks), any other's what it swings.
static func bar_rows(d: Dictionary) -> Array:
	if BowDesign.is_bow(d):
		return [["speed", "Draw speed"], ["damage", "Arrow power"], ["reach", "Arrow speed"], ["armour", "Steadiness"], ["durability", "Durability"]]
	return [["speed", "Speed"], ["damage", "Damage"], ["reach", "Reach"], ["armour", "Vs armour"], ["durability", "Durability"]]

## The four figures a change is counted on (per cent up or down, the forge's little arrows beside the bars), from the stats `st` and the bars `b` of the design `d`.
static func bar_figures(d: Dictionary, st: Dictionary, b: Dictionary) -> Dictionary:
	if st.has("bow"):
		return BowDesign.figures(st.bow)
	return {"speed": float(st.swingSpeed), "damage": float(b.damage), "reach": float(st.reach), "armour": float(b.armour)}

## The five bars of a weapon, each 0 to 1: speed, damage, reach, against armour, durability (the
## forge's, and the smith's showcase of a weapon).
static func five_bars(d: Dictionary) -> Dictionary:
	var b := three_bars(compute_stats(d))
	b["durability"] = durability_bar(d)
	return b

## How well a weapon stands its blows, 0 to 1, by the rules a fight wears it down by (Weapon):
## each block wears away the slower the harder its stuff (Weapon.wear_limit) and chips the less
## (Weapon.chip_score), a brittle one (ice) shatters; the more blocks, the more it can lose before
## it is spent; and a weapon made to last (Weapon.DURABILITY: the warhammer) lasts. Counted over
## what strikes and parries, not the grip the hands keep.
static func durability_bar(d: Dictionary) -> float:
	var vox: Array = (d.get("voxels", []) as Array).duplicate()
	if d.get("chain") is Dictionary and (d.chain as Dictionary).get("head") is Dictionary:
		vox += (d.chain.head as Dictionary).get("voxels", [])
	var strike := vox.filter(func(v): return String(v[4]) != "grip")
	if strike.is_empty():
		strike = vox
	if strike.is_empty():
		return 0.0
	var tough := 0.0
	for v in strike:
		var md: Dictionary = Data.material(String(v[3]))
		var h := float(md.get("hardness", 0.5))
		tough += (0.5 + h) / 1.5 * (h + 0.15) / 1.15 / (1.0 + float(md.get("brittle", 0.0)))
	tough /= strike.size()
	var size := clampf(0.7 + 0.3 * vox.size() / 60.0, 0.7, 1.15)
	var made := maxf(0.2, float(d.get("durability", Weapon.DURABILITY.get(Combat._preset_key(d), 1.0))))
	return clampf(tough * size * made / 1.15, 0.0, 1.0)

## What the weapon still does through an iron plate, on the damage bar's scale, by the rule a
## fight uses (Fighter.armour_pass): a plate stops an edge and a point, so what gets through is
## the blow's weight, all of a crushing head's, a blade's in part (the heavier, the more).
static func vs_armour(st: Dictionary) -> float:
	var h := float(Data.material("iron").get("hardness", 0.85))
	var kind := "edge" if int(st.edge) > 0 else "blunt"
	return clampf(minf(1.0, float(st.crush) * 1.2) * Fighter.armour_pass(kind, h, float(st.mass)), 0.0, 1.0)

## How the weight sits in the hand, in a word: where the balance point lies between the hand and
## the tip ("" where it means nothing: a shield, a bow, a head on a chain).
static func feel(d: Dictionary, st: Dictionary) -> String:
	if d.get("chain") is Dictionary or d.get("kind", "weapon") == "shield" or str(d.get("shoots", "")) != "" or not st.hasGrip:
		return ""
	var r := float(st.balance) / maxf(0.1, float(st.reach))
	if r < 0.35:
		return "Light at the tip"
	if r < 0.6:
		return "Balanced"
	return "Head-heavy"

static func dummy_verdict(d: Dictionary, st := {}) -> String:
	if st.is_empty():
		st = compute_stats(d)
	if d.get("kind", "weapon") == "shield":
		return "Blocks anything. Also blocks you from moving fast." if st.mass > 4.0 else "Blocks a sword. Bash with it when they get close."
	if d.get("shoots", "") == "arrow":
		var bw: Dictionary = st.get("bow", BowDesign.stats(d))
		return Loc.t("A %.1f s draw; a full draw looses an arrow at %d m/s that strikes %d%% as hard as the smith's Hunting Bow's. Hold the left button to draw, let go to loose.") % [float(bw.draw_s), roundi((Throwables.ARROW_SPEED.x + Throwables.ARROW_SPEED.y) * float(bw.speed_k)), roundi(100.0 * float(bw.power_k))]
	if d.get("throwable", false):
		var how := Loc.t("point first") if Weapon.flies_point_first(d) else Loc.t("end over end")
		if st.mass > 3.5:
			return Loc.t("Made to fly, but at %.1f kg it flies short and slow. F throws it, %s.") % [st.mass, how]
		return Loc.t("Made to fly: faster and truer from the hand than any other weapon, %s. F throws it.") % how
	var b := three_bars(st)
	if b.damage < 0.15:
		return "Barely a scratch. The dummy is laughing."
	if st.cut > 0.75:
		return "Opens a limb to the bone, and comes back fast." if b.speed > 0.6 else "Takes an arm clean off, if you can land it."
	if st.pierce > 0.6:
		return "Goes straight through. Thrust with C."
	if st.crush > 0.5:
		return "Cracks ribs and knocks the dummy flat." if b.speed > 0.5 else "Flattens the dummy. One swing, if it connects."
	if st.cut > 0.4:
		return "Cuts deep enough to bleed them out."
	return "Hurts, bruises, nothing dramatic. Hit them twice."

static func checklist(d: Dictionary, st := {}) -> Array:
	if st.is_empty():
		st = compute_stats(d)
	if st.has("bow"):
		return [
			{"done": st.hasGrip, "text": "Give it a handle (Hold blocks)"},
			{"done": bool(st.bow.above) and bool(st.bow.below), "text": "Limbs above and below the handle (the stave's blocks)"},
		]
	return [
		{"done": st.hasGrip, "text": "Give it a handle (Hold blocks)"},
		{"done": st.edge + st.point > 0 or st.crush > 0.2, "text": "Add something that hurts (Cut, Stab or a heavy head)"},
	]

# ---------- Simple weapons from a handful of numbers ----------

const SIMPLE_SHAPES := {
	"sword": {"label": "Sword", "blade": [10, 34], "width": [1, 3]},
	"axe": {"label": "Axe", "blade": [10, 30], "width": [3, 7]},
	"mace": {"label": "Mace", "blade": [8, 26], "width": [2, 5]},
	"hammer": {"label": "Warhammer", "blade": [12, 30], "width": [3, 7]},
	"spear": {"label": "Spear", "blade": [16, 36], "width": [1, 3]},
	"dagger": {"label": "Dagger", "blade": [6, 14], "width": [1, 2]},
	"club": {"label": "Club", "blade": [10, 26], "width": [1, 4]},
	"shield": {"label": "Shield", "blade": [8, 14], "width": [4, 8]},
	"bow": {"label": "Bow", "blade": [7, 14], "width": [1, 2]},
	# The shapes only Something silly deals: a spork, a frying pan, a pool noodle, a shepherd's crook.
	"fork": {"label": "Fork", "blade": [10, 34], "width": [2, 6]},
	"paddle": {"label": "Paddle", "blade": [12, 36], "width": [2, 6]},
	"noodle": {"label": "Noodle", "blade": [14, 30], "width": [1, 2]},
	"crook": {"label": "Crook", "blade": [12, 34], "width": [2, 7]},
	# And what the games and the cartoons made famous, each only a plain thing of its own kind, with no names: a slab of a sword, a key too big for any door,
	# a blade of light, a wizard's stick, a crowbar, a pickaxe, a spanner, a chainsaw, a plunger, a rubber duck, a banana, a bat, a racket, an anvil.
	"slab": {"label": "Slab", "blade": [22, 40], "width": [5, 9]},
	"key": {"label": "Giant Key", "blade": [18, 40], "width": [3, 6]},
	"glow": {"label": "Glow Stick", "blade": [20, 36], "width": [1, 3]},
	"wand": {"label": "Wand", "blade": [10, 18], "width": [1, 1]},
	"crowbar": {"label": "Crowbar", "blade": [16, 34], "width": [2, 4]},
	"pickaxe": {"label": "Pickaxe", "blade": [18, 34], "width": [3, 7]},
	"wrench": {"label": "Wrench", "blade": [14, 30], "width": [3, 6]},
	"chainsaw": {"label": "Chainsaw", "blade": [18, 36], "width": [1, 2]},
	"plunger": {"label": "Plunger", "blade": [14, 30], "width": [2, 4]},
	"duck": {"label": "Rubber Duck", "blade": [14, 28], "width": [2, 4]},
	"banana": {"label": "Banana", "blade": [12, 26], "width": [2, 3]},
	"bat": {"label": "Baseball Bat", "blade": [18, 34], "width": [1, 3]},
	"racket": {"label": "Racket", "blade": [16, 32], "width": [2, 5]},
	"anvil": {"label": "Anvil", "blade": [10, 18], "width": [2, 4]},
}
## The four tricks set aside for now (user: take them out of the forge): the explosive, spring, glue
## and magnet blocks are not on the anvil, not dealt as twists, not in the random stock. Weapons
## already made with them (the smith's bases, a save) keep them and fight as before; taking this
## list empty puts them all back.
const SET_ASIDE := ["explosive", "spring", "glue", "magnet"]
const SIMPLE_MATERIALS := ["steel", "iron", "wood", "stone", "lead", "gold"]
const DEFAULT_SIMPLE := {"shape": "sword", "blade": 20, "width": 2, "handle": 5, "mat": "steel", "handleMat": "wood", "pommel": 1, "spikes": false, "twoHanded": false, "throwable": false, "sharp": 0.8}

static func simple_weapon(o: Dictionary) -> Dictionary:
	var p := DEFAULT_SIMPLE.duplicate()
	p.merge(o, true)
	var sh: Dictionary = SIMPLE_SHAPES.get(p.shape, SIMPLE_SHAPES.sword)
	# (A wild one, Something silly's now and then, may be a little shorter and far longer, far fatter than the shape's own range.)
	var wild: bool = bool(p.get("wild", false))
	var blade := clampi(roundi(float(p.blade)), roundi(sh.blade[0] * (0.7 if wild else 1.0)), roundi(sh.blade[1] * (1.6 if wild else 1.0)))
	var width := clampi(roundi(float(p.width)), sh.width[0], sh.width[1] + (3 if wild else 0))
	var handle := clampi(roundi(float(p.handle)), 3, 14)
	var mat: String = p.mat
	var hm: String = p.get("handleMat", "wood")
	var d := empty_design(str(p.get("name", "")) if str(p.get("name", "")) != "" else Loc.t("My %s") % Loc.t(str(sh.label)))
	d["_ix"] = {}
	d.sharpness = clampf(float(p.sharp), 0.0, 1.0)
	d.twoHanded = bool(p.twoHanded) and p.shape != "shield" and p.shape != "dagger"
	d.throwable = bool(p.throwable) and p.shape != "shield"
	d.spins = d.throwable and p.shape != "spear"
	var top := mini(GRID.maxY, handle + blade)
	box(d, 0, 0, 0, handle, 0, 0, "leather", "grip")
	for i in range(1, int(p.pommel) + 1):
		set_voxel(d, 0, -i, 0, "lead", "blunt")
	var half := int(width / 2)
	match String(p.shape):
		"shield":
			var w := mini(6, width + 1)
			var h := mini(18, blade + 4)
			d.kind = "shield"
			d.voxels = []
			d["_ix"] = {}
			box(d, -1, 1, int(h / 2) - 2, int(h / 2) + 2, 0, 0, "leather", "grip")
			box(d, -w, w, 0, h, 1, 1, mat, "blunt")
			for x in range(-w, w + 1):
				set_voxel(d, x, 0, 1, hm, "blunt")
				set_voxel(d, x, h, 1, hm, "blunt")
			d.erase("_ix")
			one_piece(d)
			return d
		"bow":
			d.voxels = []
			d["_ix"] = {}
			d.twoHanded = true
			d.throwable = false
			d.shoots = "arrow"
			var l := blade
			var wood := "wood" if hm == "leather" else hm
			box(d, 0, 0, l, l + 4, 0, 0, "leather", "grip")
			box(d, 0, 0, 0, l - 1, 0, 0, wood, "blunt")
			box(d, 0, 0, l + 5, 2 * l + 4, 0, 0, wood, "blunt")
			if width > 1:
				box(d, 1, 1, 0, l - 1, 0, 0, mat, "blunt")
				box(d, 1, 1, l + 5, 2 * l + 4, 0, 0, mat, "blunt")
			# The tips curl back to the string, face to face (corner to corner it hung in the air).
			for xy in [[-1, 0], [-1, 1], [-1, 2 * l + 4], [-1, 2 * l + 3], [-2, 1], [-2, 2 * l + 3]]:
				set_voxel(d, xy[0], xy[1], 0, "wood", "blunt")
			box(d, -2, -2, 2, 2 * l + 2, 0, 0, "leather", "blunt")
			d.erase("_ix")
			one_piece(d)
			return d
		"sword":
			box(d, -2, 2, handle + 1, handle + 1, 0, 0, "bronze", "blunt")
			box(d, 0, 0, handle + 2, top, 0, 0, mat, "blunt")
			if width > 1:
				box(d, -half, -1, handle + 2, top - 2, 0, 0, mat, "edge")
				box(d, 1, half, handle + 2, top - 2, 0, 0, mat, "edge")
			else:
				box(d, -1, -1, handle + 2, top - 2, 0, 0, mat, "edge")
				box(d, 1, 1, handle + 2, top - 2, 0, 0, mat, "edge")
			box(d, 0, 0, top - 1, top, 0, 0, mat, "point")
		"dagger":
			box(d, 0, 0, handle + 1, top, 0, 0, mat, "blunt")
			box(d, -1, -1, handle + 1, top - 2, 0, 0, mat, "edge")
			box(d, 1, 1, handle + 1, top - 2, 0, 0, mat, "edge")
			set_voxel(d, 0, top, 0, mat, "point")
		"spear":
			box(d, 0, 0, handle + 1, top - 4, 0, 0, hm, "blunt")
			box(d, -half, half, top - 5, top - 2, 0, 0, mat, "edge")
			box(d, 0, 0, top - 3, top, 0, 0, mat, "point")
		"axe":
			box(d, 0, 0, handle + 1, top, 0, 0, hm, "blunt")
			var ah := maxi(4, int(blade * 0.35))
			box(d, 1, width, top - ah, top - 1, 0, 0, mat, "blunt")
			box(d, width + 1, width + 1, top - ah - 1, top, 0, 0, mat, "edge")
			if p.twoHanded:
				box(d, -width, -1, top - ah, top - 1, 0, 0, mat, "blunt")
				box(d, -width - 1, -width - 1, top - ah - 1, top, 0, 0, mat, "edge")
		"mace":
			box(d, 0, 0, handle + 1, top - 4, 0, 0, hm, "blunt")
			var r := maxi(1, half)
			var zr := mini(r, GRID.maxZ)
			for x in range(-r, r + 1):
				for y in range(top - 2 * r - 1, top + 1):
					for z in range(-zr, zr + 1):
						if x * x + (y - (top - r)) * (y - (top - r)) + z * z <= r * r + 1:
							set_voxel(d, x, y, z, mat, "blunt")
			if p.spikes:
				for c in [[r + 1, top - r, 0], [-r - 1, top - r, 0], [0, top + 1, 0], [0, top - r, mini(r + 1, GRID.maxZ)], [0, top - r, -mini(r + 1, GRID.maxZ)]]:
					set_voxel(d, c[0], c[1], c[2], "steel", "point")
		"hammer":
			box(d, 0, 0, handle + 1, top, 0, 0, hm, "blunt")
			var hh := maxi(3, int(width * 0.8))
			box(d, -width, width, top - hh, top, -1, 1, mat, "blunt")
			if p.spikes:
				box(d, -width - 2, -width - 1, top - int(hh / 2), top - int(hh / 2), 0, 0, "steel", "point")
		"fork":
			# A shaft ending in a bar with prongs, a spork or a pitchfork (`width` is how far they spread).
			var pr := clampi(int(blade / 5), 3, 6)
			box(d, 0, 0, handle + 1, top - pr - 1, 0, 0, hm, "blunt")
			box(d, -half, half, top - pr, top - pr, 0, 0, mat, "blunt")
			for x in range(-half, half + 1, 2):
				box(d, x, x, top - pr + 1, top - 1, 0, 0, mat, "blunt")
				set_voxel(d, x, top, 0, mat, "point")
		"paddle":
			# A shaft ending in a flat head, round or square: a frying pan, a ladle, a spade (`width` is its radius).
			var r := width
			top = mini(GRID.maxY, handle + maxi(blade, 2 * r + 3))
			var cy := top - r
			box(d, 0, 0, handle + 1, cy - r, 0, 0, hm, "blunt")
			for x in range(-r, r + 1):
				for y in range(-r, r + 1):
					if int(p.get("variant", 0)) == 0 and x * x + y * y > r * r + 1:
						continue
					set_voxel(d, x, cy + y, 0, mat, "blunt")
					if absi(x) < r and absi(y) < r and (int(p.get("variant", 0)) == 1 or x * x + y * y <= (r - 1) * (r - 1)):
						set_voxel(d, x, cy + y, -1, mat, "blunt")
						set_voxel(d, x, cy + y, 1, mat, "blunt")
		"noodle":
			# A long thick tube, hollow but for its two ends: a pool noodle, a baguette, a rolling pin (`width` is its thickness).
			var rr := mini(width, 2)
			for x in range(-rr, rr + 1):
				for z in range(-rr, rr + 1):
					var q := x * x + z * z
					if q > rr * rr + 1:
						continue
					box(d, x, x, handle + 1, handle + 1, z, z, mat, "blunt")
					box(d, x, x, top, top, z, z, mat, "blunt")
					if rr < 2 or q >= rr * rr - 1:
						box(d, x, x, handle + 2, top - 1, z, z, mat, "blunt")
			if p.spikes:
				for y in range(handle + 3, top - 1, 4):
					set_voxel(d, rr + 1, y, 0, "steel", "point")
					set_voxel(d, -rr - 1, y, 0, "steel", "point")
		"slab":
			# A sword of absurd size: a plain slab of metal, edged along one side and the top, three gems let into its foot.
			box(d, -2, 2, handle + 1, handle + 1, 0, 0, "bronze", "blunt")
			box(d, -half, half, handle + 2, top, 0, 0, mat, "blunt")
			box(d, half, half, handle + 2, top, 0, 0, mat, "edge")
			box(d, -half, half, top, top, 0, 0, mat, "edge")
			for i in 3:
				set_voxel(d, i - 1, handle + 3, 1, ["ruby", "emerald", "sapphire"][i], "blunt")
		"key":
			# A key too big for any door, held by its tip: the teeth of its bit above the grip, a long shaft, and its ring for a head.
			var kr := clampi(half + 1, 2, 4)
			top = mini(GRID.maxY, handle + maxi(blade, 2 * kr + 10))
			var ky := top - kr
			box(d, 0, 0, handle + 1, ky - kr, 0, 0, hm, "blunt")
			for i in 3:
				var ty := handle + 2 + 2 * i
				box(d, 1, 2 if i == 1 else 1, ty, ty, 0, 0, hm, "edge")
			for x in range(-kr, kr + 1):
				for y in range(-kr, kr + 1):
					if absf(sqrt(float(x * x + y * y)) - float(kr)) <= 0.7:
						set_voxel(d, x, ky + y, 0, mat, "blunt")
		"glow":
			# A blade of light (a gem stands for it): a small guard, a slim emitter, a long thin blade edged on both sides and pointed.
			box(d, -1, 1, handle + 1, handle + 1, 0, 0, "iron", "blunt")
			box(d, 0, 0, handle + 2, handle + 3, 0, 0, "steel", "blunt")
			box(d, -half, half, handle + 4, top, 0, 0, mat, "blunt")
			box(d, -half - 1, -half - 1, handle + 4, top - 1, 0, 0, mat, "edge")
			box(d, half + 1, half + 1, handle + 4, top - 1, 0, 0, mat, "edge")
			box(d, -half, half, top, top, 0, 0, mat, "point")
		"wand":
			# A slim stick with a gem at its tip, and nothing else to it.
			box(d, 0, 0, handle + 1, top - 1, 0, 0, mat, "blunt")
			set_voxel(d, 0, top, 0, ["ruby", "sapphire", "emerald"][(handle + blade) % 3], "point")
		"crowbar":
			# A prying bar: a plain rod that bends over at its top into a claw.
			var cw := clampi(width, 2, 4)
			box(d, 0, 0, handle + 1, top, 0, 0, mat, "blunt")
			box(d, 1, cw + 1, top, top, 0, 0, mat, "blunt")
			box(d, cw + 1, cw + 1, top - 3, top - 1, 0, 0, mat, "blunt")
			set_voxel(d, cw + 1, top - 4, 0, mat, "point")
		"pickaxe":
			# A haft with a bar across its top whose two ends curve down to points.
			var pw := clampi(width, 3, 8)
			box(d, 0, 0, handle + 1, top, 0, 0, hm, "blunt")
			box(d, -pw, pw, top - 1, top, 0, 0, mat, "blunt")
			for s in [-1, 1]:
				box(d, s * (pw + 1), s * (pw + 1), top - 2, top - 1, 0, 0, mat, "blunt")
				set_voxel(d, s * (pw + 2), top - 2, 0, mat, "blunt")
				set_voxel(d, s * (pw + 2), top - 3, 0, mat, "point")
		"wrench":
			# A rod ending in an open jaw, the mouth of a spanner.
			var wr := clampi(width, 3, 6)
			top = mini(GRID.maxY, handle + maxi(blade, wr + 8))
			var wy := top - wr - 2
			box(d, 0, 0, handle + 1, wy - 1, 0, 0, mat, "blunt")
			box(d, -half - 1, -half, wy, top, 0, 0, mat, "blunt")
			box(d, -half - 1, half + 1, top - 1, top, 0, 0, mat, "blunt")
			box(d, -half - 1, half + 1, wy, wy + 1, 0, 0, mat, "blunt")
		"chainsaw":
			# A motor above the grip and a long bar whose teeth stand out of both its edges.
			box(d, -2, 2, handle + 1, handle + 4, 0, 0, "iron", "blunt")
			box(d, -1, 1, handle + 1, handle + 4, -1, 1, "iron", "blunt")
			box(d, -1, 1, handle + 5, top, 0, 0, mat, "blunt")
			for y in range(handle + 5, top + 1, 2):
				set_voxel(d, -2, y, 0, mat, "point")
				set_voxel(d, 2, y, 0, mat, "point")
			box(d, -1, 1, top, top, 0, 0, mat, "edge")
		"plunger":
			# A haft with a cup of rubber at its top, the mouth of the cup upward (`width` is the cup's radius).
			var pc := clampi(width, 2, 4)
			box(d, 0, 0, handle + 1, top - 3, 0, 0, hm, "blunt")
			for x in range(-pc, pc + 1):
				for z in range(-pc, pc + 1):
					var q := x * x + z * z
					if q <= (pc - 1) * (pc - 1) + 1:
						set_voxel(d, x, top - 2, z, mat, "blunt")
					if q <= pc * pc + 1:
						set_voxel(d, x, top - 1, z, mat, "blunt")
						if q > (pc - 1) * (pc - 1) + 1:
							set_voxel(d, x, top, z, mat, "blunt")
		"duck":
			# A rubber duck on a stick: a round body, a smaller head to the one side with a beak and an eye, and a tail.
			var dk := clampi(width, 2, 4)
			top = mini(GRID.maxY, handle + maxi(blade, 2 * dk + 3))
			var by := top - dk
			var hr := maxi(1, dk - 1)
			var hx := dk - 1
			var hy := by + dk
			box(d, 0, 0, handle + 1, by - dk, 0, 0, hm, "blunt")
			for x in range(-dk, dk + 1):
				for y in range(-dk, dk + 1):
					for z in range(-dk, dk + 1):
						if x * x + y * y + z * z <= dk * dk + 1:
							set_voxel(d, x, by + y, z, mat, "blunt")
			for x in range(-hr, hr + 1):
				for y in range(-hr, hr + 1):
					for z in range(-hr, hr + 1):
						if x * x + y * y + z * z <= hr * hr + 1:
							set_voxel(d, hx + x, hy + y, z, mat, "blunt")
			box(d, hx + hr + 1, hx + hr + 2, hy, hy, 0, 0, "gold", "blunt")
			set_voxel(d, hx + hr + 3, hy, 0, "gold", "point")
			set_voxel(d, hx + 1, hy + 1, 0, "lead", "blunt")
			if hr >= 2:
				set_voxel(d, hx + 1, hy + 1, 1, "lead", "blunt")
				set_voxel(d, hx + 1, hy + 1, -1, "lead", "blunt")
			set_voxel(d, -dk - 1, by + 1, 0, mat, "blunt")
			set_voxel(d, -dk - 2, by + 2, 0, mat, "blunt")
		"banana":
			# A big banana, bent: its stem is the grip, its body a thick curve ending in a point.
			var bl := maxi(8, blade)
			top = mini(GRID.maxY, handle + bl)
			var bw := maxi(1, width - 1)
			var bx := 0
			for i in range(1, bl + 1):
				bx = mini(bx + 1, mini(GRID.maxX - 1 - bw, int(float(i * i) / (float(bl) * 1.5))))
				box(d, bx, bx + bw, handle + i, handle + i, 0, 0, mat, "point" if i == bl else "blunt")
		"bat":
			# A bat: thin at the grip, the barrel thickening toward its top (`width` is the barrel's radius).
			var br := clampi(width, 1, 3)
			for y in range(handle + 1, top + 1):
				var f := float(y - handle) / float(maxi(1, top - handle))
				var r := 0 if f < 0.3 else (1 if f < 0.6 else br)
				for x in range(-r, r + 1):
					for z in range(-r, r + 1):
						if r == 0 or x * x + z * z <= r * r + 1:
							set_voxel(d, x, y, z, mat, "blunt")
			if p.spikes:
				for y in range(top - 8, top - 1, 3):
					set_voxel(d, br + 1, y, 0, "steel", "point")
					set_voxel(d, -br - 1, y, 0, "steel", "point")
		"racket":
			# A haft ending in a hoop with a cross of strings, as light as air (`width` sets the hoop's size).
			var rk := clampi(width + 1, 3, 6)
			top = mini(GRID.maxY, handle + maxi(blade, 2 * rk + 3))
			var rcy := top - rk
			box(d, 0, 0, handle + 1, rcy - rk, 0, 0, hm, "blunt")
			for x in range(-rk, rk + 1):
				for y in range(-rk, rk + 1):
					var dd := sqrt(float(x * x + y * y))
					if absf(dd - float(rk)) <= 0.7:
						set_voxel(d, x, rcy + y, 0, mat, "blunt")
					elif (x == 0 or y == 0) and dd < float(rk):
						set_voxel(d, x, rcy + y, 0, "leather", "blunt")
		"anvil":
			# A smith's anvil on a stick: a broad foot, a narrow waist, a flat face with a horn drawn out to the one side.
			var aw := clampi(width, 2, 4)
			top = mini(GRID.maxY, handle + maxi(blade, 9))
			var ay := top - 7
			box(d, 0, 0, handle + 1, ay - 1, 0, 0, hm, "blunt")
			box(d, -aw, aw, ay, ay + 1, -1, 1, mat, "blunt")
			box(d, -1, 1, ay + 2, ay + 3, -1, 1, mat, "blunt")
			box(d, -aw - 1, aw + 1, ay + 4, ay + 6, -1, 1, mat, "blunt")
			box(d, aw + 2, aw + 3, ay + 5, ay + 6, 0, 0, mat, "blunt")
			box(d, aw + 4, aw + 5, ay + 6, ay + 6, 0, 0, mat, "blunt")
			set_voxel(d, aw + 6, ay + 6, 0, mat, "point")
		"crook":
			# A staff that bends over at the top into a hook with a point: a shepherd's crook, a candy cane (`width` is how far it reaches over).
			var dr := clampi(int(blade / 5), 2, 5)
			box(d, 0, 0, handle + 1, top, 0, 0, hm, "blunt")
			box(d, 1, width, top, top, 0, 0, hm, "blunt")
			box(d, width, width, top - dr, top - 1, 0, 0, hm, "blunt")
			set_voxel(d, width, top - dr - 1, 0, mat, "point")
		_:
			box(d, 0, 0, handle + 1, top, 0, 0, hm, "blunt")
			box(d, -half, half, top - int(blade / 2), top, 0, 0, hm, "blunt")
			if p.spikes:
				for y in range(top - int(blade / 2), top + 1, 3):
					set_voxel(d, half + 1, y, 0, "steel", "point")
					set_voxel(d, -half - 1, y, 0, "steel", "point")
	if p.spikes and (p.shape == "sword" or p.shape == "spear"):
		for y in range(handle + 4, top - 3, 4):
			set_voxel(d, -half - 1, y, 0, "steel", "point")
			set_voxel(d, half + 1, y, 0, "steel", "point")
	# Spikes off a blade narrower than they stand out from, and the like: nothing is left
	# hanging in the air, apart from the weapon (Something silly, any card).
	d.erase("_ix")
	one_piece(d)
	return d

## What Something silly makes a head of: the whole anvil (user: far more random; the stock was six stuffs). The big heads (an axe, a
## hammer, a mace, a pan, a noodle) are never lead or gold: they could not be lifted.
const SILLY_HEADS := ["steel", "iron", "bronze", "wood", "bone", "stone", "ruby", "sapphire", "emerald"]
const SILLY_HEAVY := ["gold", "lead"]
const SILLY_BULKY := ["axe", "mace", "hammer", "club", "paddle", "noodle", "anvil", "slab", "bat", "chainsaw", "wrench", "pickaxe"]
const SILLY_SHAFTS := ["wood", "wood", "iron", "gold", "bone", "bronze", "stone"]
## The shapes whose stuff is their own: a rubber duck is of rubber, a glow stick of a gem. (A twist that sets the stuff still changes it.)
const SILLY_OWN_STUFF := {"duck": ["rubber"], "banana": ["rubber"], "plunger": ["rubber"], "glow": ["ruby", "sapphire", "emerald"], "anvil": ["iron", "iron", "steel", "stone", "bronze"]}
## Which names a shape is given (NOUN); a shape of its own kind has its own, the rest are clubs and maces.
const SILLY_KIND := {"sword": "blade", "dagger": "blade", "spear": "polearm", "axe": "axe", "fork": "fork", "paddle": "paddle", "noodle": "noodle", "crook": "crook"}
## The most a silly weapon weighs, kg: the warhammer's, the heaviest of the smith's wares.
const SILLY_MAX_MASS := 9.0
## How often a silly weapon has a joke fastened to it (GAGS), and a Surprise me weapon.
const SILLY_GAG_CHANCE := 0.5
const SURPRISE_GAG_CHANCE := 0.35

## A weapon of any shape the dice give (a sword, a spork, a pan, a pool noodle, a crowbar, a rubber duck...), made of any stuff, with a joke
## fastened to it now and then, and one time in three wild: a shaft far longer and a head far bigger than a sensible one's (simple_weapon
## stretches the shape's range for it).
static func silly_simple(rng: RandomNumberGenerator) -> Dictionary:
	var shapes: Array = SIMPLE_SHAPES.keys().filter(func(s): return s != "shield")
	var shape: String = _pick(shapes, rng)
	var sh: Dictionary = SIMPLE_SHAPES[shape]
	var wild := rng.randf() < 0.35
	var b_lo: int = roundi(sh.blade[0] * (0.7 if wild else 1.0))
	var b_hi: int = roundi(sh.blade[1] * (1.6 if wild else 1.0))
	var w_hi: int = int(sh.width[1]) + (3 if wild else 0)
	var heads: Array = SILLY_OWN_STUFF.get(shape, SILLY_HEADS if SILLY_BULKY.has(shape) else SILLY_HEADS + SILLY_HEAVY)
	if shape == "noodle":
		heads = heads.filter(func(m): return m != "stone")   # (a noodle of stone could not be lifted at any length)
	var mat: String = _pick(heads, rng)
	var gag := _gag_roll(rng, SILLY_GAG_CHANCE)
	var kind := String(SILLY_KIND.get(shape, shape if NOUN.has(shape) else "mace"))
	return {"shape": shape, "wild": wild, "variant": rng.randi_range(0, 1), "blade": rng.randi_range(b_lo, b_hi), "width": rng.randi_range(sh.width[0], w_hi),
		"handle": rng.randi_range(3, 12), "mat": mat, "handleMat": mat if rng.randf() < 0.25 else _pick(SILLY_SHAFTS, rng),
		"pommel": rng.randi_range(0, 3), "spikes": rng.randf() < 0.5, "twoHanded": rng.randf() < 0.3, "throwable": rng.randf() < 0.3,
		"sharp": roundf(rng.randf() * 20.0) / 20.0, "gag": gag, "gagGem": _pick(["ruby", "emerald", "sapphire"], rng), "name": weapon_name(kind, rng, gag)}

## The weapon these numbers make, with its joke fastened on.
static func _silly_made(p: Dictionary) -> Dictionary:
	var d := simple_weapon(p)
	add_gag(d, String(p.get("gag", "")), p)
	return d

## What the dice made, made fit to lift: one that lost its handle under its own head is made again as a sensible one, one heavier than the
## heaviest of the smith's wares is made smaller a step at a time, and one too heavy for one hand takes two.
static func _fit_silly(p: Dictionary, d: Dictionary) -> Dictionary:
	if not compute_stats(d).hasGrip:
		p.wild = false
		d = _silly_made(p)
	for i in 5:
		var m: float = compute_stats(d).mass
		if m <= SILLY_MAX_MASS:
			break
		var k := sqrt(clampf(SILLY_MAX_MASS / m, 0.25, 0.95))
		var blade := maxi(4, int(float(p.blade) * k))
		var width := maxi(1, int(float(p.width) * k))
		if blade == int(p.blade) and width == int(p.width):
			break
		p.blade = blade
		p.width = width
		d = _silly_made(p)
	if not d.twoHanded and compute_stats(d).tooHeavy:
		d.twoHanded = true
	return d

# ---------- Jokes fastened to a random weapon ----------

## What the dice may fasten to a weapon they made (Something silly, Surprise me), and the word each puts in its name: a Googly-Eyed Spork.
const GAGS := {"eyes": "Googly-Eyed", "wings": "Winged", "pompom": "Fluffy", "cherry": "Cherry-Topped", "banner": "Flag-Waving",
	"bow": "Gift-Wrapped", "bell": "Jingling", "fish": "Smelly", "hat": "Dapper"}

static func _gag_roll(rng: RandomNumberGenerator, chance: float) -> String:
	if rng.randf() >= chance:
		return ""
	return String(_pick(GAGS.keys(), rng))

## The cell of the weapon's top row nearest its axis.
static func _gag_top(cells: Dictionary, top: int) -> Vector3i:
	var best := Vector3i(0, top, 0)
	var bd := 9999
	for c in cells:
		var cv: Vector3i = c
		if cv.y == top and absi(cv.x) + absi(cv.z) < bd:
			bd = absi(cv.x) + absi(cv.z)
			best = cv
	return best

## The row of the weapon nearest `want` between two heights, or -9999 (a small weapon has gaps: a shaft, then a head a row higher).
static func _gag_row(rows: Dictionary, want: int, from_y: int, to_y: int) -> int:
	var best := -9999
	var bd := 9999
	for y in rows:
		var yi: int = y
		if yi >= from_y and yi <= to_y and absi(yi - want) < bd:
			bd = absi(yi - want)
			best = yi
	return best

## The depth of the face of the weapon at (x, y): its greatest z (the front) or its least (the back).
static func _gag_face(cells: Dictionary, x: int, y: int, front: bool) -> int:
	var found := false
	var best := 0
	for z in range(GRID.minZ, GRID.maxZ + 1):
		if cells.has(Vector3i(x, y, z)) and (not found or (front and z > best) or (not front and z < best)):
			best = z
			found = true
	return best

## Fastens a joke (a key of GAGS) to the weapon in `d`: googly eyes on its head, wings at its guard, a pom-pom, a cherry, a flag or a hat on
## its top, a bow on its grip, a bell or a fish hung from its side. Each is a few light voxels of its own stuff (the feather's tickle
## and the rubber's squeak and the fish's slap are the stuff's own, and work as any weapon's do), put where the weapon is, whatever its
## shape; one that finds nothing to hold on is dropped. Returns the voxels added.
static func add_gag(d: Dictionary, key: String, p := {}) -> int:
	if not GAGS.has(key) or d.voxels.is_empty():
		return 0
	var before: int = d.voxels.size()
	var cells := {}   # (cell -> its place in d.voxels: the index set_voxel keeps while the joke is put on)
	var row_lo := {}
	var row_hi := {}
	var top := -9999
	var grip_top := -9999
	for i in d.voxels.size():
		var v: Array = d.voxels[i]
		var c := Vector3i(int(v[0]), int(v[1]), int(v[2]))
		cells[c] = i
		top = maxi(top, c.y)
		if String(v[4]) == "grip":
			grip_top = maxi(grip_top, c.y)
		row_lo[c.y] = mini(int(row_lo.get(c.y, c.x)), c.x)
		row_hi[c.y] = maxi(int(row_hi.get(c.y, c.x)), c.x)
	var gem := String(p.get("gagGem", "ruby"))
	var tc := _gag_top(cells, top)
	var side_y := _gag_row(row_hi, top - 3, grip_top + 1, top)   # (where a bell or a fish hangs: a little below the top)
	d["_ix"] = cells
	match key:
		"eyes":
			# Two round eyes, white with a dark dot standing out of each, on each flat of the head where it is widest; one on a thin blade.
			var ye := top
			var widest := -1
			for y in range(top - 1, grip_top, -1):
				if row_hi.has(y) and int(row_hi[y]) - int(row_lo[y]) > widest:
					widest = int(row_hi[y]) - int(row_lo[y])
					ye = y
			var xs := []
			for c in cells:
				var cv: Vector3i = c
				if cv.y == ye and not xs.has(cv.x):
					xs.append(cv.x)
			xs.sort()
			if xs.is_empty():
				d.erase("_ix")
				return 0
			var at := []
			if xs.size() >= 5 and int(xs[xs.size() - 1 - xs.size() / 4]) >= int(xs[xs.size() / 4]) + 3:
				at = [xs[xs.size() / 4], xs[xs.size() - 1 - xs.size() / 4]]
			else:
				at = [xs[xs.size() / 2]]
			for xe in at:
				for front in [true, false]:
					var zf := _gag_face(cells, int(xe), ye, front)
					var z := zf + (1 if front else -1)
					for dx in 2:
						for dy in 2:
							set_voxel(d, int(xe) + dx, ye + dy, z, "bone", "blunt")
					set_voxel(d, int(xe) + 1, ye, z + (1 if front else -1), "lead", "blunt")
		"wings":
			# A pair of white wings out of the weapon's sides just above the grip, raised, the feathers longer the higher they go.
			var yw := _gag_row(row_hi, grip_top + 1, grip_top + 1, top)
			if yw == -9999:
				d.erase("_ix")
				return 0
			for s in [-1, 1]:
				var x0: int = int(row_hi[yw]) if s > 0 else int(row_lo[yw])
				var z0 := _gag_face(cells, x0, yw, true)
				for r in 4:
					for k in range(1, [2, 3, 4, 5][r] + 1):
						set_voxel(d, x0 + s * k, yw + r, z0, "feather", "blunt")
		"pompom":
			# A fluffy white tuft on the tip.
			for x in range(-1, 2):
				for y in range(1, 4):
					for z in range(-1, 2):
						if x * x + (y - 2) * (y - 2) + z * z <= 2:
							set_voxel(d, tc.x + x, top + y, tc.z + z, "feather", "blunt")
		"cherry":
			# A cherry on top.
			for x in 2:
				for y in range(1, 3):
					for z in 2:
						set_voxel(d, tc.x + x, top + y, tc.z + z, "ruby", "blunt")
			set_voxel(d, tc.x, top + 3, tc.z, "emerald", "blunt")
			set_voxel(d, tc.x, top + 4, tc.z, "emerald", "blunt")
			set_voxel(d, tc.x + 1, top + 4, tc.z, "emerald", "blunt")
		"banner":
			# A little flag on a pole on the tip, flying to the side with room for it.
			var fsx := 1 if tc.x + 4 <= GRID.maxX else -1
			box(d, tc.x, tc.x, top + 1, top + 4, tc.z, tc.z, "wood", "blunt")
			box(d, mini(tc.x + fsx, tc.x + 4 * fsx), maxi(tc.x + fsx, tc.x + 4 * fsx), top + 2, top + 4, tc.z, tc.z, gem, "blunt")
		"bow":
			# A ribbon tied in a bow on the front of the weapon above the grip.
			var yb := _gag_row(row_hi, grip_top + 2, grip_top + 1, top)
			if yb == -9999:
				d.erase("_ix")
				return 0
			var ax := 0
			var near := 9999
			for c in cells:
				var cv: Vector3i = c
				if cv.y == yb and absi(cv.x) < near:
					near = absi(cv.x)
					ax = cv.x
			var zb := _gag_face(cells, ax, yb, true) + 1
			set_voxel(d, ax, yb, zb, "gold", "blunt")
			for s in [-1, 1]:
				for k in range(1, 4):
					for dy in range(-(k - 1), k):
						set_voxel(d, ax + s * k, yb + dy, zb, gem, "blunt")
		"bell":
			# A bronze bell on a thong from the weapon's side (the side with room for it).
			if side_y == -9999:
				d.erase("_ix")
				return 0
			var bsx := 1 if int(row_hi[side_y]) + 3 <= GRID.maxX else -1
			var hx: int = int(row_hi[side_y]) if bsx > 0 else int(row_lo[side_y])
			var zh := _gag_face(cells, hx, side_y, true)
			box(d, hx + bsx, hx + bsx, side_y - 1, side_y, zh, zh, "leather", "blunt")
			box(d, mini(hx + bsx, hx + 2 * bsx), maxi(hx + bsx, hx + 2 * bsx), side_y - 3, side_y - 2, zh, zh + 1, "bronze", "blunt")
		"fish":
			# A small fish hung by a thong from the weapon's side (the side with room for it).
			if side_y == -9999:
				d.erase("_ix")
				return 0
			var fsx2 := 1 if int(row_hi[side_y]) + 5 <= GRID.maxX else -1
			var fx: int = int(row_hi[side_y]) if fsx2 > 0 else int(row_lo[side_y])
			var zf2 := _gag_face(cells, fx, side_y, true)
			# (out from the weapon, up and down: the thong, the fish's head, its body two deep, its tail and the fork of it, its eye)
			for q in [[1, 0, "leather"], [2, 0, "leather"], [2, -1, "leather"], [2, -2, "fish"], [3, -2, "fish"], [1, -3, "fish"], [2, -3, "fish"], [3, -3, "fish"], [4, -3, "fish"],
					[1, -4, "fish"], [2, -4, "fish"], [3, -4, "fish"], [4, -4, "fish"], [2, -5, "fish"], [3, -5, "fish"], [1, -6, "fish"], [4, -6, "fish"]]:
				set_voxel(d, fx + fsx2 * int(q[0]), side_y + int(q[1]), zf2, String(q[2]), "blunt")
			set_voxel(d, fx + fsx2 * 2, side_y - 3, zf2 + 1, "lead", "blunt")
		"hat":
			# A little leather top hat with a band of gems.
			box(d, tc.x - 2, tc.x + 2, top + 1, top + 1, tc.z - 2, tc.z + 2, "leather", "blunt")
			box(d, tc.x - 1, tc.x + 1, top + 2, top + 4, tc.z - 1, tc.z + 1, "leather", "blunt")
			for x in range(-1, 2):
				for z in range(-1, 2):
					if x != 0 or z != 0:
						set_voxel(d, tc.x + x, top + 2, tc.z + z, gem, "blunt")
	d.erase("_ix")
	one_piece(d)
	return d.voxels.size() - before

# ---------- The guided forge: a base card, up to two modifier cards ----------

const BASES := {
	"gladius": {"label": "Gladius", "blurb": "The short sword. Quick cuts and stabs.", "params": {"shape": "sword", "blade": 16, "width": 2, "handle": 5, "mat": "steel", "pommel": 1, "sharp": 0.85}},
	"spatha": {"label": "Spatha", "blurb": "A long cavalry sword. Reach and slashes.", "params": {"shape": "sword", "blade": 28, "width": 2, "handle": 6, "mat": "steel", "pommel": 2, "sharp": 0.8}},
	"axe": {"label": "Axe", "blurb": "One heavy edge. Deep cuts, slow swings.", "params": {"shape": "axe", "blade": 18, "width": 4, "handle": 6, "mat": "iron", "pommel": 0, "sharp": 0.7}},
	"hammer": {"label": "Warhammer", "blurb": "A flat head that knocks people over.", "params": {"shape": "hammer", "blade": 20, "width": 4, "handle": 7, "mat": "iron", "pommel": 0, "sharp": 0.0}},
	"spear": {"label": "Spear", "blurb": "Keep them at the end of it.", "params": {"shape": "spear", "blade": 30, "width": 2, "handle": 8, "mat": "steel", "pommel": 0, "sharp": 0.8}},
	"dagger": {"label": "Dagger", "blurb": "Tiny and fast. Get close.", "params": {"shape": "dagger", "blade": 10, "width": 1, "handle": 4, "mat": "steel", "pommel": 1, "sharp": 0.9}},
	"mace": {"label": "Mace", "blurb": "A ball of metal. Never goes dull.", "params": {"shape": "mace", "blade": 16, "width": 3, "handle": 6, "mat": "iron", "pommel": 1, "sharp": 0.0}},
	"shield": {"label": "Shield", "blurb": "Goes in the off hand and blocks.", "params": {"shape": "shield", "blade": 10, "width": 5, "handle": 5, "mat": "wood", "pommel": 0, "sharp": 0.0}},
	"bow": {"label": "Bow", "blurb": "Hold the left button to draw, release to shoot.", "params": {"shape": "bow", "blade": 10, "width": 1, "handle": 5, "mat": "wood", "handleMat": "wood", "pommel": 0, "sharp": 0.0}},
	"javelin": {"label": "Javelin", "blurb": "A light spear made to be thrown. F throws it.", "params": {"shape": "spear", "blade": 20, "width": 1, "handle": 5, "mat": "steel", "pommel": 0, "sharp": 0.8, "throwable": true}},
	"throwingAxe": {"label": "Throwing axe", "blurb": "A small axe that spins when thrown. F throws it.", "params": {"shape": "axe", "blade": 11, "width": 3, "handle": 4, "mat": "steel", "pommel": 0, "sharp": 0.7, "throwable": true}},
	"silly": {"label": "Something silly", "blurb": "Vulcanus rolls the dice.", "params": null},
}

## Each card changes the simple numbers a little and adds a word to the name; `fits` keeps
## nonsense off the table (a serrated hammer, a two-handed dagger).
const MODIFIERS := {
	"longer": {"label": "Longer", "blurb": "More reach, a bit heavier (a bow: a harder draw).", "word": "Long", "fits": "weapon_or_bow", "blade": 8},
	"shorter": {"label": "Shorter", "blurb": "Quicker, less reach.", "word": "Short", "fits": "weapon_not_dagger", "blade": -6},
	"heavyHead": {"label": "Heavy head", "blurb": "Hits harder, swings slower.", "word": "Heavy", "fits": ["axe", "hammer", "mace", "club", "silly"], "width": 2},
	"razor": {"label": "Razor edge", "blurb": "Cuts deeper, bleeds more.", "word": "Razor", "fits": ["gladius", "spatha", "axe", "spear", "dagger", "silly"], "set": {"sharp": 1.0}},
	"serrated": {"label": "Serrated", "blurb": "Teeth along the edge: ugly wounds.", "word": "Serrated", "fits": ["gladius", "spatha", "dagger", "spear", "silly"], "set": {"serrated": true}},
	"spikes": {"label": "Spikes", "blurb": "Steel points: stabbing on every hit.", "word": "Spiked", "fits": "weapon", "set": {"spikes": true}},
	"leadPommel": {"label": "Lead pommel", "blurb": "Balanced: faster swings.", "word": "Balanced", "fits": "weapon", "set": {"pommel": 3}},
	"longHandle": {"label": "Long handle", "blurb": "Steadier grip, a little more reach.", "word": "Long-hafted", "fits": "weapon", "handle": 5},
	"twoHanded": {"label": "Two-handed", "blurb": "Much stronger swings. No shield.", "word": "Great", "fits": "weapon_not_dagger", "set": {"twoHanded": true}},
	"throwable": {"label": "Throwable", "blurb": "F throws it where you aim.", "word": "Throwing", "fits": "weapon", "set": {"throwable": true}},
	"gold": {"label": "Gold", "blurb": "Heavy, soft, the crowd loves it.", "word": "Golden", "fits": "not_bow", "set": {"mat": "gold"}},
	"stone": {"label": "Stone", "blurb": "Very heavy. Crushes.", "word": "Stone", "fits": ["axe", "hammer", "mace", "club", "silly"], "set": {"mat": "stone"}},
	"explosive": {"label": "Explosive", "blurb": "BOOM on a hard hit. Once.", "word": "Exploding", "fits": "weapon", "set": {"mat": "explosive"}},
	"spring": {"label": "Spring", "blurb": "Bounces people across the arena.", "word": "Springy", "fits": "not_bow", "set": {"mat": "spring"}},
	"glue": {"label": "Glue", "blurb": "Sticks to bodies and weapons.", "word": "Sticky", "fits": "not_bow", "set": {"mat": "glue"}},
	"magnet": {"label": "Magnet", "blurb": "Pulls iron weapons out of hands.", "word": "Magnetic", "fits": "weapon", "set": {"mat": "magnet"}},
	"heavyDraw": {"label": "Heavy draw", "blurb": "A stiffer bow: arrows hit harder, slower to draw.", "word": "War", "fits": ["bow"], "set": {"width": 2}, "blade": 2},
	"quickDraw": {"label": "Short bow", "blurb": "Draws fast, hits softer.", "word": "Short", "fits": ["bow"], "blade": -3},
	"fireArrows": {"label": "Fire arrows", "blurb": "Arrows set the sand ablaze where they land.", "word": "Fire", "fits": ["bow"], "set": {"gem": "fire"}},
	"poisonArrows": {"label": "Poison arrows", "blurb": "Wounds that keep bleeding.", "word": "Venom", "fits": ["bow"], "set": {"gem": "poison"}},
	"iceArrows": {"label": "Ice arrows", "blurb": "A hit slows them to a crawl.", "word": "Frost", "fits": ["bow"], "set": {"gem": "ice"}},
	"ironRim": {"label": "Iron rim", "blurb": "A harder shield, heavier.", "word": "Iron-rimmed", "fits": ["shield"], "set": {"mat": "iron"}, "width": 1},
	"tower": {"label": "Tower", "blurb": "A door. A very safe door.", "word": "Tower", "fits": ["shield"], "blade": 4, "width": 2},
}
const MAX_PICKS := 2
const WILD := ["gold", "lead"]

static func mod_fits(key: String, base: String) -> bool:
	var f = MODIFIERS[key].fits
	if f is Array:
		return f.has(base)
	var weapon := base != "shield" and base != "bow"
	match String(f):
		"weapon": return weapon
		"weapon_or_bow": return weapon or base == "bow"
		"weapon_not_dagger": return weapon and base != "dagger"
		"not_bow": return base != "bow"
	return false

static func apply_mod(key: String, p: Dictionary) -> Dictionary:
	var m: Dictionary = MODIFIERS[key]
	var o := p.duplicate()
	if m.has("blade"):
		o.blade = int(o.blade) + int(m.blade)
	if m.has("width"):
		o.width = int(o.width) + int(m.width)
	if m.has("handle"):
		o.handle = int(o.handle) + int(m.handle)
	for k in m.get("set", {}):
		o[k] = m.set[k]
	return o

## `n` cards that fit the base: mostly sensible ones, then a wild one.
static func deal_modifiers(base: String, rng: RandomNumberGenerator, n := 5, only := []) -> Array:
	var fit: Array = MODIFIERS.keys().filter(func(k): return mod_fits(k, base) and not SET_ASIDE.has(k) and (only.is_empty() or only.has(k)))
	var sane: Array = fit.filter(func(k): return not WILD.has(k))
	var odd: Array = fit.filter(func(k): return WILD.has(k))
	var draw := func(pool: Array, k: int) -> Array:
		var out := []
		var p := pool.duplicate()
		while out.size() < k and not p.is_empty():
			out.append(p.pop_at(rng.randi_range(0, p.size() - 1)))
		return out
	var out: Array = draw.call(sane, maxi(1, n - 1))
	out.append_array(draw.call(odd, maxi(1, n - out.size())))
	if out.size() < n:
		out.append_array(draw.call(sane.filter(func(k): return not out.has(k)), n - out.size()))
	return out.slice(0, n)

## The name the cards give: "Long Razor Gladius" in English; in other languages, where an
## adjective has to agree with its noun, the twists go after the name as tags ("Gladius (razor
## edge)"), as many as fit in 32 letters.
static func cards_name(label: String, mods: Array) -> String:
	if Loc.code() == "en":
		return (" ".join(mods.map(func(k): return MODIFIERS[k].word)) + " " + label).strip_edges().substr(0, 32)
	var tags: Array = mods.map(func(k): return Loc.lower(String(MODIFIERS[k].label)))
	if tags.size() >= 2:
		var two := Loc.t("{name} ({a}, {b})").format({"name": label, "a": tags[0], "b": tags[1]})
		if two.length() <= 32:
			return two
	if tags.size() >= 1:
		var one := Loc.t("{name} ({a})").format({"name": label, "a": tags[0]})
		if one.length() <= 32:
			return one
	return label.substr(0, 32)

## The smith's wares as Quick start's bases (user: the same weapons in Quick start as at the smith's): the weapon as he makes it (a base's key in the forge is "w:" and the ware's), with the twists that can be put
## on a weapon as it stands (an edge honed to a razor, teeth, two hands, a throw, a head of gold or of stone, a bow's arrows) and not those that reshape it (longer, heavier, spiked...). `WARE_FAMILY` says which
## of the simple bases' kinds each is, for what fits it.
const WARE_PREFIX := "w:"
const WARE_FAMILY := {"gladius": "gladius", "longsword": "spatha", "zweihander": "spatha", "falx": "gladius", "axe": "axe", "executionerAxe": "axe", "mace": "mace", "warhammer": "hammer", "hammer": "hammer",
	"spear": "spear", "trident": "spear", "dagger": "dagger", "javelin": "javelin", "bow": "bow", "roundShield": "shield", "scutum": "shield", "woodenSword": "mace"}
const WARE_TWISTS := ["razor", "serrated", "twoHanded", "throwable", "gold", "stone", "fireArrows", "poisonArrows", "iceArrows"]
## The twists a ware takes when not all of WARE_TWISTS go on it as it stands: a wooden sword has no steel, iron or stone in it for a head of gold or of stone to be made of, and no edge to hone.
const WARE_ONLY := {"woodenSword": ["twoHanded", "throwable"]}

static func is_ware(base_key: String) -> bool:
	return base_key.begins_with(WARE_PREFIX)

## The twists dealt for a ware (`ware` is its key in the shop, no prefix).
static func deal_ware_twists(ware: String, rng: RandomNumberGenerator, n := 5) -> Array:
	return deal_modifiers(String(WARE_FAMILY.get(ware, "gladius")), rng, n, WARE_ONLY.get(ware, WARE_TWISTS))

## The ware as the smith makes it, with the twists put on it: a razor edge is the sharpest, teeth, two hands and a throw are what the weapon is marked with, a head of another stuff is the steel, iron and stone blocks
## of the head and blade of that stuff (the grip, the shaft and the guard stay), arrows are a bow's. Its price is the smith's own for what it has become (Arms.design_price).
static func build_from_ware(ware: String, mod_keys: Array, name := "") -> Dictionary:
	var d: Dictionary = Data.preset(ware).duplicate(true)
	d.erase("stats")
	var mods: Array = mod_keys.filter(func(k): return WARE_TWISTS.has(k) and MODIFIERS.has(k)).slice(0, MAX_PICKS)
	for k in mods:
		var set: Dictionary = MODIFIERS[k].get("set", {})
		for s in set:
			match String(s):
				"sharp": d.sharpness = float(set[s])
				"serrated": d.serrated = true
				"twoHanded": d.twoHanded = true
				"throwable": d.throwable = true
				"gem": d.gem = set[s]
				"mat":
					for v in d.voxels:
						if (v[4] == "edge" or v[4] == "point" or v[4] == "blunt") and (v[3] == "steel" or v[3] == "iron" or v[3] == "stone"):
							v[3] = set[s]
	d.name = name if name != "" else cards_name(Loc.t(str(Data.preset(ware).get("name", ware))), mods)
	return d

static func build_from_cards(base_key: String, mod_keys: Array, rng: RandomNumberGenerator, name := "") -> Dictionary:
	var base: Dictionary = BASES.get(base_key, BASES.gladius)
	var p: Dictionary = DEFAULT_SIMPLE.duplicate()
	if base.params != null:
		p.merge(base.params, true)
	else:
		p = silly_simple(rng)
	var mods: Array = mod_keys.filter(func(k): return MODIFIERS.has(k)).slice(0, MAX_PICKS)
	for k in mods:
		p = apply_mod(k, p)
	var label: String = Loc.t(String(base.label)) if base.params != null else str(p.get("name", Loc.t("Thing")))
	p.name = name if name != "" else cards_name(label, mods)
	var d := _silly_made(p) if base.params == null else simple_weapon(p)
	if base.params == null:
		d = _fit_silly(p, d)
	if p.get("serrated", false):
		d.serrated = true
	if p.get("gem") != null:
		d.gem = p.gem
	return d
