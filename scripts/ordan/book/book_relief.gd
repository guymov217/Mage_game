extends RefCounted
## What is laid on the spellbook's pages while the game runs, cut from board and cloth: a field of cells, each with its own height and
## paint, meshed as tools/voxlib.py meshes the world's things (only faces that touch air, dark creases baked into the corners) and
## shown in the world's own voxel material. Signs, fields, ribbons, tabs and buttons are all such reliefs.
##   var r := Relief.new(130, 130)          cells, x to the right, y DOWN (as the recognizer's lines go); everything starts empty
##   r.rect(..) r.stroke(..) r.disc(..) r.triangle(..)      level: how many cells high; paint: a Color, `mix` how much patches of it differ
##   stroke(.., from)                       each cell also knows how far along the hand's way it lies (UV.x of the mesh; -1: nowhere),
##                                          so that emblem.gdshader can lay the line in the order it is drawn
##   r.mesh(origin)                         metres; origin: where the relief's upper left corner lies. Fronts look to +Z.
const CREASE := [0.42, 0.62, 0.82, 1.0]           # (voxlib.AO_CURVE)
const CELL := 0.0025
var w := 0
var h := 0
var high := PackedByteArray()
var tint := PackedInt32Array()
var cell := CELL
var way := PackedFloat32Array()
var now := -1.0                                    # the way of what is being cut
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _c := PackedColorArray()
var _u := PackedVector2Array()
var _i := PackedInt32Array()
var _at := -1.0


func _init(wide: int, tall: int, size := CELL) -> void:
	w = wide
	h = tall
	cell = size
	high.resize(w * h)
	tint.resize(w * h)
	way.resize(w * h)
	way.fill(-1.0)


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
	way[i] = now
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


## A line cut from board: even width, mitred at its corners, round where it turns back on itself. from: its place on the hand's way.
func stroke(points: PackedVector2Array, wide: float, level: int, paint: Color, mix := 0.04, from := -1.0) -> void:
	var p := _corners(points, wide)
	var half := wide * 0.5
	var mark := {}
	var walked := {}
	var gone := 0.0
	for i in range(1, p.size()):
		var a := p[i - 1]
		var b := p[i]
		var long := a.distance_to(b)
		if long < 0.001:
			continue
		var way := (b - a) / long
		var box := Rect2(a, Vector2.ZERO).expand(b).grow(half + 1.0)
		for y in range(floori(box.position.y), ceili(box.end.y) + 1):
			for x in range(floori(box.position.x), ceili(box.end.x) + 1):
				var q := Vector2(x + 0.5, y + 0.5) - a
				var t := q.dot(way)
				var d := absf(q.cross(way)) if t >= 0.0 and t <= long else minf(q.length(), q.distance_to(b - a))
				if d <= half:
					var at := Vector2i(x, y)
					if d < mark.get(at, INF):
						mark[at] = d
						walked[at] = gone + clampf(t, 0.0, long)
		gone += long
	gone = 0.0
	for i in range(1, p.size() - 1):          # (the mitres)
		gone += p[i].distance_to(p[i - 1])
		var to := (p[i + 1] - p[i]).normalized()
		var was := (p[i] - p[i - 1]).normalized()
		var turn := was.angle_to(to)
		if absf(turn) < 0.35 or absf(turn) > 2.45:
			continue
		var side := -signf(turn)
		var one := p[i] + was.orthogonal() * -side * half
		var two := p[i] + to.orthogonal() * -side * half
		var tip := p[i] + (was.orthogonal() + to.orthogonal()).normalized() * -side * half / cos(turn * 0.5)
		for y in range(floori(p[i].y - wide * 1.6), ceili(p[i].y + wide * 1.6)):
			for x in range(floori(p[i].x - wide * 1.6), ceili(p[i].x + wide * 1.6)):
				var q := Vector2(x + 0.5, y + 0.5)
				if Geometry2D.point_is_inside_triangle(q, p[i], one, tip) or Geometry2D.point_is_inside_triangle(q, p[i], tip, two):
					if not mark.has(Vector2i(x, y)):
						walked[Vector2i(x, y)] = gone
					mark[Vector2i(x, y)] = half
	for at: Vector2i in mark:
		now = -1.0 if from < 0.0 else from + floorf(walked[at] / 3.0) * 3.0
		put(at.x, at.y, level, paint, mix)
	now = -1.0


## Only the points where the line bends.
static func _corners(points: PackedVector2Array, wide: float) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in points.size():
		if i > 0 and i < points.size() - 1:
			var a := points[i] - p[-1]
			if a.length() < wide * 0.10 or absf(a.angle_to(points[i + 1] - points[i])) < 0.01:
				continue
		p.append(points[i])
	return p


# ------------------------------------------------------------------------------------------------ the mesh

func level_at(x: int, y: int) -> int:
	return high[x + w * y] if x >= 0 and y >= 0 and x < w and y < h else 0


## Adds the relief to the mesh being built. from, to: only these columns (a ribbon is laid link by link). back: also what is seen from behind.
func add(origin: Vector3, from := 0, to := -1, back := false) -> void:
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
			_at = way[i]
			for s in 4:
				var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][s]
				var low: int = at.call(x + d.x, y + d.y)
				if low < z:
					_side(origin, x - from, y, low, z, s, c, low > 0)
			var ring := [at.call(x - 1, y - 1) > z, at.call(x, y - 1) > z, at.call(x + 1, y - 1) > z, at.call(x + 1, y) > z,
				at.call(x + 1, y + 1) > z, at.call(x, y + 1) > z, at.call(x - 1, y + 1) > z, at.call(x - 1, y) > z]
			if not ring.has(true):
				flat[i] = 1
				continue
			_top(origin, x - from, y, 1, 1, z, c, [_dark(ring[7], ring[1], ring[0]), _dark(ring[1], ring[3], ring[2]), _dark(ring[3], ring[5], ring[4]), _dark(ring[5], ring[7], ring[6])])
	for y in h:
		for x in range(from, to):
			var i := x + w * y
			if flat[i] != 1:
				continue
			var n := 1
			while x + n < to and flat[i + n] == 1 and tint[i + n] == tint[i] and high[i + n] == high[i] and way[i + n] == way[i]:
				n += 1
			var m := 1
			while y + m < h:
				var same := true
				for k in n:
					var j := i + k + w * m
					if flat[j] != 1 or tint[j] != tint[i] or high[j] != high[i] or way[j] != way[i]:
						same = false
						break
				if not same:
					break
				m += 1
			for b in m:
				for a in n:
					flat[i + a + w * b] = 2
			_at = way[i]
			_top(origin, x - from, y, n, m, high[i], Color.hex(tint[i]).srgb_to_linear(), [1.0, 1.0, 1.0, 1.0])
	_at = -1.0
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
				var a := origin + Vector3(x - from, -y, 0) * cell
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
		_u.append(Vector2(_at, 0))
		_c.append(Color(c.r * k[j], c.g * k[j], c.b * k[j]))
	# (Godot's front faces run clockwise)
	var turned: bool = ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot(out) > 0.0
	var even: bool = k[0] + k[2] >= k[1] + k[3]
	var t := [0, 1, 2, 0, 2, 3] if even else [1, 2, 3, 1, 3, 0]
	for j in 6:
		_i.append(n + (t[[0, 2, 1, 3, 5, 4][j]] if turned else t[j]))


func pieces() -> Array:
	return [0]


func mesh(origin := Vector3.ZERO, _piece := -1) -> ArrayMesh:
	if _v.is_empty():
		add(origin)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_TEX_UV] = _u
	a[Mesh.ARRAY_INDEX] = _i
	var out := ArrayMesh.new()
	if not _v.is_empty():
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return out


## The relief as a thing: in the world's own material. stuff: a surface name of VoxelArt ("cloth", "wood", "plaster").
func thing(origin := Vector3.ZERO, stuff := "cloth") -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh(origin)
	node.material_override = VoxelArt.material("%s@%s" % [stuff, cell * 100.0])
	return node
