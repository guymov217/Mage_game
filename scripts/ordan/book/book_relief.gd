extends RefCounted
## What is laid on the spellbook's pages while the game runs, cut from board and cloth: a field of cells, each with its own height and
## paint, meshed as tools/voxlib.py meshes the world's things (only faces that touch air, dark creases baked into the corners) and
## shown in the world's own voxel material. Signs, fields, ribbons, tabs and buttons are all such reliefs.
##   var r := Relief.new(130, 130)          cells, x to the right, y DOWN (as the recognizer's lines go); everything starts empty
##   r.rect(..) r.disc(..)                  level: how many cells high; paint: a Color, `mix` how much patches of it differ
##   r.board(..) r.shape(..)                what is sawn from board: a line of even width, a polygon; both with a dark edge all round
##   r.over                                 {piece: Relief}: what lies on this one as a thing of its own (book_paint.gd, cut)
##   r.mesh(origin, piece)                  metres; origin: where the relief's upper left corner lies. Fronts look to +Z.
const CREASE := [0.42, 0.62, 0.82, 1.0]           # (voxlib.AO_CURVE)
const CELL := 0.0025
var w := 0
var h := 0
var high := PackedByteArray()
var tint := PackedInt32Array()
var cell := CELL
var over := {}
var laid := []                                     # (for tests: every sign's own line, its ending and its stroke, in cells)
var seam := 0                                      # the column the second cloth begins at (0: there is one)
var origin := Vector2.ZERO                         # of a piece: the point it stands up from, in cells ..
var lean := Vector2.RIGHT                          # .. and the way it reaches from there
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func _init(wide: int, tall: int, size := CELL) -> void:
	w = wide
	h = tall
	cell = size
	high.resize(w * h)
	tint.resize(w * h)


static func chance(x: int, y: int, seed: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed * 1442695041) & 0x7fffffff
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7fffffff
	return float((n ^ (n >> 16)) & 0xffff) / 65535.0


## One cell. patch: the size of the patches in which the paint differs by `mix`.
func put(x: int, y: int, level: int, paint: Color, mix := 0.05, patch := Vector2i(3, 5)) -> void:
	if x < 0 or y < 0 or x >= w or y >= h:
		return
	var k := 1.0 + mix * (chance(x / patch.x, y / patch.y, 71) - 0.5) * 2.0
	var i := x + w * y
	high[i] = level
	tint[i] = Color(minf(paint.r * k, 1.0), minf(paint.g * k, 1.0), minf(paint.b * k, 1.0)).to_rgba32()


func rect(x: int, y: int, wide: int, tall: int, level: int, paint: Color, mix := 0.05, patch := Vector2i(3, 5)) -> void:
	for b in range(maxi(y, 0), mini(y + tall, h)):
		for a in range(maxi(x, 0), mini(x + wide, w)):
			put(a, b, level, paint, mix, patch)


func frame(x: int, y: int, wide: int, tall: int, thick: int, level: int, paint: Color, mix := 0.05) -> void:
	rect(x, y, wide, thick, level, paint, mix)
	rect(x, y + tall - thick, wide, thick, level, paint, mix)
	rect(x, y, thick, tall, level, paint, mix)
	rect(x + wide - thick, y, thick, tall, level, paint, mix)


func disc(at: Vector2, radius: float, level: int, paint: Color, mix := 0.04, hole := 0.0) -> void:
	for y in range(floori(at.y - radius), ceili(at.y + radius) + 1):
		for x in range(floori(at.x - radius), ceili(at.x + radius) + 1):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(at)
			if d <= radius and d >= hole:
				put(x, y, level, paint, mix)


func diamond(at: Vector2, radius: float, level: int, paint: Color, mix := 0.04) -> void:
	for y in range(floori(at.y - radius), ceili(at.y + radius) + 1):
		for x in range(floori(at.x - radius), ceili(at.x + radius) + 1):
			if absf(x + 0.5 - at.x) + absf(y + 0.5 - at.y) <= radius:
				put(x, y, level, paint, mix)


func triangle(a: Vector2, b: Vector2, c: Vector2, level: int, paint: Color, mix := 0.04) -> void:
	var box := Rect2(a, Vector2.ZERO).expand(b).expand(c)
	for y in range(floori(box.position.y), ceili(box.end.y) + 1):
		for x in range(floori(box.position.x), ceili(box.end.x) + 1):
			if Geometry2D.point_is_inside_triangle(Vector2(x + 0.5, y + 0.5), a, b, c):
				put(x, y, level, paint, mix)


## A whole stretch of cloth, patch by patch.
func weave(x: int, y: int, wide: int, tall: int, level: int, dye: Color, mix: float) -> void:
	for b in range(maxi(y, 0), mini(y + tall, h)):
		var a := maxi(x, 0)
		while a < mini(x + wide, w):
			var k := 1.0 + mix * (chance(a / 3, b / 5, 71) - 0.5) * 2.0
			var c := Color(minf(dye.r * k, 1.0), minf(dye.g * k, 1.0), minf(dye.b * k, 1.0)).to_rgba32()
			for n in 3 - a % 3:
				if a >= mini(x + wide, w):
					break
				high[a + w * b] = level
				tint[a + w * b] = c
				a += 1


## Where a line truly turns: [index, angle], ..
static func corners(p: PackedVector2Array) -> Array:
	var out := []
	for i in range(1, p.size() - 1):
		var turn := (p[i] - p[i - 1]).angle_to(p[i + 1] - p[i])
		if absf(turn) > 0.5:
			out.append([i, turn])
	return out


## A line of even width sawn from board: pointed at its corners, round at its ends, with a dark edge all round. Where it crosses itself
## the later stretch lies on top, and its edge cuts the earlier one.
func board(points: PackedVector2Array, pen: float, edge: float, level: int, paint: Color, rim: Color, under: int, mix := 0.03) -> void:
	var half := pen * 0.5
	var wide := half + edge
	var bends := corners(points)
	var cuts := [0] + bends.map(func(c: Array) -> int: return c[0]) + [points.size() - 1]
	var walked := PackedFloat32Array()          # how far along the line a cell's board lies; -1: no board
	walked.resize(w * h)
	walked.fill(-1.0)
	var leg := PackedInt32Array()
	leg.resize(w * h)
	var near := PackedFloat32Array()
	near.resize(w * h)
	var along := PackedFloat32Array()
	along.resize(w * h)
	var ring := PackedInt32Array()
	var gone := 0.0
	for j in cuts.size() - 1:
		near.fill(INF)
		var p := PackedVector2Array([points[cuts[j]]])
		for i in range(cuts[j] + 1, cuts[j + 1] + 1):          # (only where it bends)
			if i < cuts[j + 1] and (p[-1].distance_to(points[i]) < 0.3 or absf((points[i] - p[-1]).angle_to(points[i + 1] - points[i])) < 0.01):
				continue
			p.append(points[i])
		var box := Rect2(p[0], Vector2.ZERO)
		var way := 0.0
		for i in range(1, p.size()):
			box = box.expand(p[i])
			var a := p[i - 1]
			var long := a.distance_to(p[i])
			if long < 0.001:
				continue
			var u := (p[i] - a) / long
			var y0 := maxi(0, floori(minf(a.y, p[i].y) - wide))
			var y1 := mini(h - 1, ceili(maxf(a.y, p[i].y) + wide))
			var x0 := maxi(0, floori(minf(a.x, p[i].x) - wide))
			var x1 := mini(w - 1, ceili(maxf(a.x, p[i].x) + wide))
			for y in range(y0, y1 + 1):
				var from := x0
				var to := x1
				if absf(u.y) > 0.1:
					var mid := a.x + (y + 0.5 - a.y) * u.x / u.y
					var reach := wide / absf(u.y) + 1.0
					from = maxi(from, floori(mid - reach))
					to = mini(to, ceili(mid + reach))
				for x in range(from, to + 1):
					var q := Vector2(x + 0.5 - a.x, y + 0.5 - a.y)
					var t := clampf(q.dot(u), 0.0, long)
					var d := q.distance_to(u * t)
					var n := x + w * y
					if d < near[n]:
						near[n] = d
						along[n] = way + t
			way += long
		var tips := []
		var c := points[cuts[j]]
		var free := 0.0
		if j > 0:          # (the point of the corner it begins with)
			var turn: float = bends[j - 1][1]
			free = minf(pen * 1.25 / maxf(sin((PI - absf(turn)) * 0.5), 0.16), pen * 5.0)
			if absf(turn) < 2.75:
				var was := (c - points[cuts[j] - 1]).normalized()
				var to := (points[cuts[j] + 1] - c).normalized()
				for r: float in [half, wide]:
					var one := was.orthogonal() * signf(turn) * r
					var two := to.orthogonal() * signf(turn) * r
					var tip := (one + two).normalized() * minf(r / cos(turn * 0.5), half * 2.3 + (r - half) * 2.0)
					tips.append([c, c + one, c + tip, c + two])
					box = box.expand(c + tip)
		for y in range(maxi(0, floori(box.position.y - wide)), mini(h - 1, ceili(box.end.y + wide)) + 1):
			for x in range(maxi(0, floori(box.position.x - wide)), mini(w - 1, ceili(box.end.x + wide)) + 1):
				var n := x + w * y
				var q := Vector2(x + 0.5, y + 0.5)
				var on := near[n] <= half
				var by := near[n] <= wide
				if not on and not tips.is_empty() and q.distance_squared_to(c) < wide * wide * 9.0:
					if _in_tip(q, tips[0]):
						on = true
						along[n] = 0.0
					elif not by and _in_tip(q, tips[1]):
						by = true
				if on:
					put(x, y, level, paint, mix)
					walked[n] = gone + along[n]
					leg[n] = j
				elif by:
					if walked[n] < 0.0:
						ring.append(n)
					elif gone + along[n] - walked[n] > 2.6 * pen and not (j > 0 and leg[n] == j - 1 and q.distance_to(c) < free):
						put(x, y, level - 1, rim, 0.02)
		gone += way
	for n in ring:
		if walked[n] < 0.0 and high[n] < level:
			put(n % w, n / w, under, rim, 0.02)


static func _in_tip(q: Vector2, t: Array) -> bool:
	return Geometry2D.point_is_inside_triangle(q, t[0], t[1], t[2]) or Geometry2D.point_is_inside_triangle(q, t[0], t[2], t[3])


## A polygon sawn from board, with its dark edge.
func shape(corner: PackedVector2Array, edge: float, level: int, paint: Color, rim: Color, mix := 0.03) -> void:
	var box := Rect2(corner[0], Vector2.ZERO)
	for p in corner:
		box = box.expand(p)
	box = box.grow(edge + 1.0)
	for y in range(floori(box.position.y), ceili(box.end.y)):
		for x in range(floori(box.position.x), ceili(box.end.x)):
			var q := Vector2(x + 0.5, y + 0.5)
			if Geometry2D.is_point_in_polygon(q, corner):
				put(x, y, level, paint, mix)
			elif x >= 0 and y >= 0 and x < w and y < h and high[x + w * y] <= level:
				for i in corner.size():
					if Geometry2D.get_closest_point_to_segment(q, corner[i], corner[(i + 1) % corner.size()]).distance_to(q) <= edge + 0.2:
						put(x, y, level - 1, rim, 0.02)
						break


## Another relief of the same size on this one: what it has lies over what is here.
func take(other: RefCounted) -> void:
	for i in w * h:
		if other.high[i] > 0:
			high[i] = other.high[i]
			tint[i] = other.tint[i]


# ------------------------------------------------------------------------------------------------ the mesh

func level_at(x: int, y: int) -> int:
	return high[x + w * y] if x >= 0 and y >= 0 and x < w and y < h else 0


## Adds the relief to the mesh being built. from, to: only these columns (a ribbon is laid link by link). back: also what is seen from behind.
func add(corner_: Vector3, from := 0, to := -1, back := false) -> void:
	if to < 0:
		to = w
	var wide := to - from
	var at := func(x: int, y: int) -> int: return high[x + w * y] if x >= from and y >= 0 and x < to and y < h else 0
	var flat := PackedByteArray()          # 1: no crease touches this cell
	flat.resize(w * h)
	for y in h:
		for x in range(from, to):
			var i := x + w * y
			var z := high[i]
			if z == 0:
				continue
			if x > from and x < to - 1 and y > 0 and y < h - 1:
				if high[i - 1] == z and high[i + 1] == z and high[i - w] == z and high[i + w] == z and high[i - w - 1] <= z and high[i - w + 1] <= z and high[i + w - 1] <= z and high[i + w + 1] <= z:
					flat[i] = 1
					continue
			# its sides
			var c := Color.hex(tint[i]).srgb_to_linear()
			for s in 4:
				var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][s]
				var low: int = at.call(x + d.x, y + d.y)
				if low < z:
					_side(corner_, x - from, y, low, z, s, c, low > 0)
			var ring := [at.call(x - 1, y - 1) > z, at.call(x, y - 1) > z, at.call(x + 1, y - 1) > z, at.call(x + 1, y) > z,
				at.call(x + 1, y + 1) > z, at.call(x, y + 1) > z, at.call(x - 1, y + 1) > z, at.call(x - 1, y) > z]
			if not ring.has(true):
				flat[i] = 1
				continue
			_top(corner_, x - from, y, 1, 1, z, c, [_dark(ring[7], ring[1], ring[0]), _dark(ring[1], ring[3], ring[2]), _dark(ring[3], ring[5], ring[4]), _dark(ring[5], ring[7], ring[6])])
	for y in h:
		for x in range(from, to):
			var i := x + w * y
			if flat[i] != 1:
				continue
			var n := 1
			while x + n < to and flat[i + n] == 1 and tint[i + n] == tint[i] and high[i + n] == high[i]:
				n += 1
			var m := 1
			while y + m < h:
				var same := true
				for k in n:
					var j := i + k + w * m
					if flat[j] != 1 or tint[j] != tint[i] or high[j] != high[i]:
						same = false
						break
				if not same:
					break
				m += 1
			for b in m:
				for a in n:
					flat[i + a + w * b] = 2
			_top(corner_, x - from, y, n, m, high[i], Color.hex(tint[i]).srgb_to_linear(), [1.0, 1.0, 1.0, 1.0])
	if back:
		for y in h:
			var x := from
			while x < to:
				if high[x + w * y] == 0:
					x += 1
					continue
				var n := 1
				while x + n < to and high[x + n + w * y] > 0:
					n += 1
				var a := corner_ + Vector3(x - from, -y, 0) * cell
				_quad([a, a + Vector3(0, -cell, 0), a + Vector3(n * cell, -cell, 0), a + Vector3(n * cell, 0, 0)], Vector3.FORWARD, Color.hex(tint[x + w * y]).srgb_to_linear(), [1, 1, 1, 1])
				x += n


static func _dark(a: bool, b: bool, c: bool) -> float:
	return CREASE[0 if a and b else 3 - int(a) - int(b) - int(c)]


func _top(o: Vector3, x: int, y: int, n: int, m: int, z: int, c: Color, k: Array) -> void:
	var a := o + Vector3(x, -y, z) * cell
	_quad([a, a + Vector3(n, 0, 0) * cell, a + Vector3(n, -m, 0) * cell, a + Vector3(0, -m, 0) * cell], Vector3.BACK, c, k)


func _side(o: Vector3, x: int, y: int, low: int, z: int, s: int, c: Color, crease: bool) -> void:
	var a := o + Vector3(x, -y, 0) * cell
	var p: Array = [[Vector2(1, 0), Vector2(1, -1)], [Vector2(0, -1), Vector2(0, 0)], [Vector2(1, -1), Vector2(0, -1)], [Vector2(0, 0), Vector2(1, 0)]][s]
	# (a hair towards the reader: a face seen exactly from its edge would be shaded black)
	var out: Vector3 = ([Vector3.RIGHT, Vector3.LEFT, Vector3.DOWN, Vector3.UP][s] + Vector3(0, 0, 0.12)).normalized()
	var one := Vector3(p[0].x, p[0].y, 0) * cell
	var two := Vector3(p[1].x, p[1].y, 0) * cell
	var bottom := Vector3(0, 0, low * cell)
	var top := Vector3(0, 0, z * cell)
	var d: float = CREASE[1] if crease else 1.0
	_quad([a + one + top, a + one + bottom, a + two + bottom, a + two + top], out, c, [1.0, d, d, 1.0])


func _quad(p: Array, out: Vector3, c: Color, k: Array) -> void:
	var n := _v.size()
	for j in 4:
		_v.append(p[j])
		_n.append(out)
		_c.append(Color(c.r * k[j], c.g * k[j], c.b * k[j]))
	# (Godot's front faces run clockwise)
	var turned: bool = ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(out) > 0.0
	var even: bool = k[0] + k[2] >= k[1] + k[3]
	var t := [0, 1, 2, 0, 2, 3] if even else [1, 2, 3, 1, 3, 0]
	for j in 6:
		_i.append(n + (t[[0, 2, 1, 3, 5, 4][j]] if turned else t[j]))


func pieces() -> Array:
	return over.keys()


## piece: one of over's; 0: only this relief; -1: with all that lies on it, in one.
func mesh(origin_ := Vector3.ZERO, piece := 0) -> ArrayMesh:
	if piece > 0:
		return over[piece].mesh(origin_)
	if piece < 0 and not over.is_empty():
		for k: int in over:
			take(over[k])
	if _v.is_empty():
		add(origin_)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	var out := ArrayMesh.new()
	if not _v.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## The relief as a thing: in the world's own material. stuff: a surface name of VoxelArt ("cloth", "wood", "plaster").
func thing(at := Vector3.ZERO, stuff := "cloth") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(at)
	node.material_override = VoxelArt.material("%s@%s" % [stuff, cell * 100.0])
	return node
