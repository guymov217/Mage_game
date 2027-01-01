extends RefCounted
## Painted cells laid on a page, a ribbon or a plate while the game runs: the same solid cells as tools/gen_book_art.py makes, with the
## same dark creases, for the one shader of the world's voxels (scripts/game/voxel_art.gd). One layer or a few, standing on z = 0.
##   var p := Print.new(0.006, 1)                    a cell's size, and how many of them high
##   p.line(points, 6.0, colour)                     a bold even stroke along points (in cells, y up)
##   p.spell(parts, width, tones, opts)              a spell's whole line: nail, signs, ending, arrow
##   p.node("plaster")                               the mesh in the world's own material
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")
const Art := preload("res://scripts/game/voxel_art.gd")
const AO := [0.42, 0.62, 0.82, 1.0]                  # (voxlib.py)
const INK := Color("322b3a")                         # every ending, as the big dark figures of the giant book
const BRASS := Color("dba044")
const PALE := Color("f1daa8")
const BARK := Color("4a2a20")
const STONE := Color("8a8194")
const RIM := 0.13
const SIDES: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const EDGES: Array[Vector2] = [Vector2(1, 0), Vector2(0, 1), Vector2(1, 1), Vector2(0, 0)]
var vs := 0.006
var tall := 1                                        # how many cells high a stroke stands
var crease := 3                                      # how many cells far it darkens what it lies on
var cells := {}                                      # Vector2i -> [height, colour, from]


func _init(size := 0.006, high := 1) -> void:
	vs = size
	tall = high


# ------------------------------------------------------------------------------------------------ painting

func put(x: int, y: int, tone: Color, high := 0, from := 0) -> void:
	cells[Vector2i(x, y)] = [high if high > 0 else tall, tone, from]


## A bold even stroke, cut square at its ends and sharp at its corners as with a sign painter's flat brush; its rim one shade darker.
func line(points: PackedVector2Array, width: float, tone: Color, rim := RIM) -> void:
	var half := width * 0.5
	var p := _corners(points)
	var near := {}
	for i in range(1, p.size()):
		var a := p[i - 1]
		var b := p[i]
		var long := a.distance_to(b)
		if long < 0.001:
			continue
		var way := (b - a) / long
		var more := [half * 0.5, half * 0.5]          # how far the brush goes on at each end
		if i > 1:
			more[0] = _past(p[i - 2], a, b, half)
		if i < p.size() - 1:
			more[1] = _past(a, b, p[i + 1], half)
		var lo := (a.min(b) - Vector2.ONE * (half * 2.3)).floor()
		var hi := (a.max(b) + Vector2.ONE * (half * 2.3)).ceil()
		for x in range(int(lo.x), int(hi.x)):
			for y in range(int(lo.y), int(hi.y)):
				var q := Vector2(x + 0.5, y + 0.5) - a
				var u := q.dot(way)
				if u < -more[0] or u > long + more[1]:
					continue
				var d := maxf(absf(q.cross(way)), maxf(-u - more[0] + half, u - long - more[1] + half))
				if d <= half:
					var key := Vector2i(x, y)
					near[key] = minf(near.get(key, INF), d)
	var dark := tone.darkened(rim)
	for key: Vector2i in near:
		put(key.x, key.y, dark if near[key] > half - 1.0 else tone)


## Only where the line bends.
static func _corners(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	for i in range(1, points.size() - 1):
		var a := points[i] - out[-1]
		if a.length() > 0.6 and absf(a.angle_to(points[i + 1] - points[i])) > 0.01:
			out.append(points[i])
	out.append(points[-1])
	return out


static func _past(a: Vector2, b: Vector2, c: Vector2, half: float) -> float:
	var turn := absf((b - a).angle_to(c - b))
	return minf(half * tan(minf(turn * 0.5, 1.2)), half * 1.15)


func disc(at: Vector2, radius: float, tone: Color, high := 0, hole := 0.0) -> void:
	for x in range(floori(at.x - radius), ceili(at.x + radius)):
		for y in range(floori(at.y - radius), ceili(at.y + radius)):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(at)
			if d <= radius and d >= hole:
				put(x, y, tone, high)


## A brass nail with a round head, its middle a little higher and lighter: here one begins.
func nail(at: Vector2, radius: float) -> void:
	at = (at * 2.0).round() * 0.5
	disc(at, radius + 1.0, BARK)
	disc(at, radius, BRASS.darkened(0.18), tall + 1)
	disc(at, radius * 0.74, BRASS, tall + 2)
	disc(at + Vector2(-0.5, 0.5), maxf(1.0, radius * 0.34), PALE, tall + 3)


## A painted arrowhead, as on a signpost. tip: its point; way: where it looks.
func arrow(tip: Vector2, way: Vector2, long: float, half: float, tone: Color) -> void:
	var side := way.orthogonal()
	_fill(tip - way * long * 0.5, maxf(long, half) * 1.1, func(p: Vector2) -> bool:
		var back := -(p - tip).dot(way)
		return back >= 0.0 and back <= long and absf((p - tip).dot(side)) <= maxf(0.7, half * back / long), tone)


## All cells round `at` for which `inside` holds, their rim a shade darker.
func _fill(at: Vector2, far: float, inside: Callable, tone: Color, high := 0) -> void:
	var found := {}
	for x in range(floori(at.x - far), ceili(at.x + far)):
		for y in range(floori(at.y - far), ceili(at.y + far)):
			if inside.call(Vector2(x + 0.5, y + 0.5)):
				found[Vector2i(x, y)] = true
	for key: Vector2i in found:
		var rim := false
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			rim = rim or not found.has(key + d)
		put(key.x, key.y, tone.darkened(RIM * 1.6) if rim else tone, high)


## parts: laid out in cells, y down (laid). tones: first sign, second, ending. opts: start (on), end (on), nail (its size)
## What an ending does stands at its tip as a small thing of its own stuff, so that nobody takes it for a part of the line: a Wall runs
## into a wall of stone, a Rune points at a ring on the floor, a Burst flies apart.
func spell(parts: Array, width: float, tones: Array, opts := {}) -> void:
	for i in range(parts.size() - 1, -1, -1):          # (the first sign lies on top: it is where one begins)
		var part: Dictionary = parts[i]
		var tone: Color = tones[["first", "second", "ending"].find(part.role)]
		line(up(part.points), width * (0.86 if part.role == "ending" else 1.0), tone)
	var last: Dictionary = parts[-1]
	if opts.get("end", true):
		var tip := up(last.points)[-1]
		var way := Ink._heading(last.points) * Vector2(1, -1)
		if last.role == "ending":
			var point := tip + way * width * 1.6
			arrow(point, way, width * 1.95, width * 1.18, tones[2])
			match last.form:
				"wall": _wall(point + way * width * 0.30, signf(way.x), width)
				"rune": _floor_ring(point - Vector2(0, width * 0.85), width)
		else:          # (a Burst: let go here)
			disc(tip, width * 1.62, tones[2], 0, width * 1.05)
			for i in 8:
				var out := Vector2.from_angle(TAU * i / 8.0 + PI / 8.0)
				line(PackedVector2Array([tip + out * width * 2.15, tip + out * width * 2.65]), width * 0.55, tones[2])
	if opts.get("start", true):
		nail(up(parts[0].points)[0], width * float(opts.get("nail", 0.60)))


func _wall(at: Vector2, side: float, width: float) -> void:
	var wide := roundi(width * 0.95)
	var half := roundi(width * 1.9)
	var x0 := roundi(at.x) - (wide if side < 0.0 else 0)
	var y0 := roundi(at.y)
	var course := maxi(3, roundi(width * 0.5))
	for x in wide:
		for y in range(-half, half):
			var row := floori(float(y + half) / course)
			var joint := (y + half) % course == 0 or x == (wide / 3 if row % 2 == 0 else wide * 2 / 3)
			put(x0 + x, y0 + y, STONE.darkened(0.30) if joint else STONE.darkened(0.05 * (hash(Vector2i(row, x * 3 / wide)) % 3)), tall if joint else tall + 2)


func _floor_ring(at: Vector2, width: float) -> void:
	_fill(at, width * 2.4, func(p: Vector2) -> bool:
		var q := (p - at) / Vector2(width * 2.1, width * 0.85)
		var inner := (p - at) / Vector2(width * 1.5, width * 0.42)
		return q.length() <= 1.0 and inner.length() >= 1.0 and not cells.has(Vector2i(p.floor())), BRASS.darkened(0.10))


## The parts moved and scaled (y down) so that they lie with all that belongs to them in the middle of `room`. most: no larger than this.
static func laid(parts: Array, room: Rect2, width: float, most := INF) -> Array:
	var k := minf(room.size.x, room.size.y) * 0.5
	for i in 5:          # (nail, arrow and stroke do not grow with the sign)
		var box := reach(parts, k, width)
		k *= minf(room.size.x / box.size.x, room.size.y / box.size.y)
	k = minf(k, most)
	return Ink.moved(parts, k, room.get_center() - reach(parts, k, width).get_center())


static func reach(parts: Array, k: float, width: float) -> Rect2:
	var all := Line.bounds(Line.whole(parts))
	var out := Rect2(all.position * k, all.size * k).grow(width * 0.55)
	out = out.merge(Rect2(parts[0].points[0] * k, Vector2.ZERO).grow(width * 0.7))
	var last: Dictionary = parts[-1]
	var tip: Vector2 = last.points[-1] * k
	if last.role == "ending":
		var way := Ink._heading(last.points)
		out = out.merge(Rect2(tip + way * width * 1.4, Vector2.ZERO).grow(width * 0.3))
		if last.form == "wall":
			out = out.merge(Rect2(tip + way * width * 2.4 - Vector2(width * 0.5, width * 1.9), Vector2(width, width * 3.8)))
		elif last.form == "rune":
			out = out.merge(Rect2(tip + Vector2(-2.1, 1.6) * width, Vector2(4.2, 1.7) * width))
	elif last.form == "":
		out = out.merge(Rect2(tip, Vector2.ZERO).grow(width * 2.9))
	return out


static func up(points: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(Vector2(p.x, -p.y))
	return out


# ------------------------------------------------------------------------------------------------ cells to faces

func node(surface := "plaster") -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.mesh = mesh(surface)
	return out


## Runs of one shade become one face; walls are one face from what is beside them up to the cell's top.
func mesh(surface := "plaster") -> ArrayMesh:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	var rows := {}
	for key: Vector2i in cells:
		if not rows.has(key.y):
			rows[key.y] = []
		rows[key.y].append(key.x)
	for y: int in rows:
		var xs: Array = rows[y]
		xs.sort()
		var i := 0
		while i < xs.size():
			var x: int = xs[i]
			var cell: Array = cells[Vector2i(x, y)]
			var dark := _dim(x, y, cell[0])
			var j := i + 1
			while j < xs.size() and xs[j] == xs[j - 1] + 1:
				var other: Array = cells[Vector2i(xs[j], y)]
				if other[0] != cell[0] or other[1] != cell[1] or dark != 1.0 or _dim(xs[j], y, other[0]) != 1.0:
					break
				j += 1
			var z: float = cell[0] + cell[2]
			_face([Vector3(x, y, z), Vector3(xs[j - 1] + 1, y, z), Vector3(xs[j - 1] + 1, y + 1, z), Vector3(x, y + 1, z)], Vector3.BACK, cell[1], dark, dark)
			i = j
		for x: int in xs:
			var cell: Array = cells[Vector2i(x, y)]
			for k in 4:
				var way: Vector2i = SIDES[k]
				var beside: Array = cells.get(Vector2i(x, y) + way, [])
				var hi: float = cell[0] + cell[2]
				var lo: float = cell[2]
				if not beside.is_empty():
					lo = maxf(lo, minf(float(beside[0] + beside[2]), hi))
				if lo >= hi:
					continue
				var a: Vector2 = Vector2(x, y) + EDGES[k]
				var b: Vector2 = a + Vector2(-way.y, way.x)
				_face([Vector3(a.x, a.y, lo), Vector3(b.x, b.y, lo), Vector3(b.x, b.y, hi), Vector3(a.x, a.y, hi)], Vector3(way.x, way.y, 0), cell[1],
					0.62 if crease > 0 or not beside.is_empty() else 1.0, 1.0)
	var out := ArrayMesh.new()
	if _v.is_empty():
		return out
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays())
	out.surface_set_material(0, Art.material("%s@%s" % [surface, String.num(vs * 100.0, 2)]))
	if crease > 0:
		_shade(out)
	return out


## A top beside something higher lies in its corner's dark.
func _dim(x: int, y: int, high: int) -> float:
	var n := 0
	for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var beside: Array = cells.get(Vector2i(x, y) + d, [])
		if not beside.is_empty() and beside[0] > high:
			n += 1
	return AO[maxi(0, 3 - n)]


var _v: PackedVector3Array
var _n: PackedVector3Array
var _c: PackedColorArray
var _i: PackedInt32Array


func _face(corners: Array, way: Vector3, tone: Color, low: float, high: float) -> void:
	var base := _v.size()
	var c := tone.srgb_to_linear()
	for k in 4:
		var s := low if k < 2 else high
		_v.append((corners[k] as Vector3) * vs)
		_n.append(way)
		_c.append(Color(c.r * s, c.g * s, c.b * s, c.a))
	var out_of: Vector3 = (corners[1] - corners[0]).cross(corners[2] - corners[0])
	for t: int in ([0, 2, 1, 0, 3, 2] if out_of.dot(way) > 0.0 else [0, 1, 2, 0, 2, 3]):          # (Godot's front faces run clockwise)
		_i.append(base + t)


func _arrays() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_NORMAL] = _n
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_INDEX] = _i
	return a


## The crease on the page round what lies on it: what the voxel models have baked in, here as a few thin dark cells.
func _shade(out: ArrayMesh) -> void:
	_v = PackedVector3Array()
	_n = PackedVector3Array()
	_c = PackedColorArray()
	_i = PackedInt32Array()
	var ring := cells.keys()
	var done := {}
	for step in crease:
		var next := []
		for key: Vector2i in ring:
			for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var at := key + d
				if cells.has(at) or done.has(at):
					continue
				done[at] = true
				next.append(at)
				var z := 0.10
				_face([Vector3(at.x, at.y, z), Vector3(at.x + 1, at.y, z), Vector3(at.x + 1, at.y + 1, z), Vector3(at.x, at.y + 1, z)], Vector3.BACK,
					Color(0.16, 0.07, 0.05, 0.46 * (1.0 - float(step) / crease)), 1.0, 1.0)
		ring = next
	if _v.is_empty():
		return
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays())
	out.surface_set_material(out.get_surface_count() - 1, _film())


static var _dark: StandardMaterial3D


static func _film() -> StandardMaterial3D:
	if _dark == null:
		_dark = StandardMaterial3D.new()
		_dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_dark.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_dark.vertex_color_use_as_albedo = true
		_dark.render_priority = -1
	return _dark


# ------------------------------------------------------------------------------------------------ paint

## One paint for each school, mixed from what the market and the furniture are painted with (terracotta, slate blue, teal, plum, brass).
const PAINT := {
	"fire": "b94e28", "water": "3a5c92", "earth": "6e4a30", "air": "64857f", "ice": "2f7c8c", "lightning": "a67f26",
	"telekinesis": "7b4887", "levitation": "7c72a2", "metal": "5b6877", "psychic": "a63f70", "shadow": "55497c", "necromancy": "2f7560",
	"life": "55823a", "blood": "8a2638", "arcane": "444c6e", "time": "8f6840", "blades": "6f6b42", "gravity": "4c3f7e",
	"space": "206c60", "alchemy": "a3682a", "size": "a2553a", "illusion": "7565a6", "sound": "37827e", "nature": "5b7834",
	"light": "8a763a", "animation": "93603f", "beasts": "7a4228", "chaos": "a23a68"}


static func paint(school: String) -> Color:
	return Color(PAINT[school]) if PAINT.has(school) else Ink.ink_of(Caster.school_color(school) if school != "" else Color.GRAY)


static func tones(a: String, b: String) -> Array:
	return [paint(a), paint(b), INK]
