extends RefCounted
## Painted cells laid on a page, a ribbon or a plate while the game runs: the same solid cells as tools/gen_book_art.py makes, with the
## same dark creases, for the one shader of the world's voxels (scripts/game/voxel_art.gd). One layer or a few, standing on z = 0.
##   var p := Print.new(0.006)                       a cell's size
##   p.line(points, 6.0, colour)                     a bold even stroke along points (in cells, y up)
##   p.spell(parts, width, tones, opts)              a spell's whole line: nail, signs, ending, arrow
##   p.node("plaster")                               the mesh in the world's own material
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")
const Art := preload("res://scripts/game/voxel_art.gd")
const AO := [0.42, 0.62, 0.82, 1.0]                  # (voxlib.py)
const INK := Color("2b2738")                         # every ending, as the big dark figures of the giant book
const BRASS := Color("f0b33c")
const PALE := Color("fbe9bd")
const BARK := Color("4a2a20")
var vs := 0.006
var crease := true                                   # a soft dark edge on what it lies on
var cells := {}                                      # Vector3i -> Color


func _init(size := 0.006) -> void:
	vs = size


# ------------------------------------------------------------------------------------------------ painting

func put(x: int, y: int, z: int, tone: Color) -> void:
	cells[Vector3i(x, y, z)] = tone


func box(a: Vector3i, b: Vector3i, tone: Color) -> void:
	for x in range(a.x, b.x):
		for y in range(a.y, b.y):
			for z in range(a.z, b.z):
				cells[Vector3i(x, y, z)] = tone


## A bold even stroke, cut square at its ends and sharp at its corners as with a sign painter's flat brush; its rim one shade darker.
func line(points: PackedVector2Array, width: float, tone: Color, z := 0, rim := 0.26) -> void:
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
		cells[Vector3i(key.x, key.y, z)] = dark if near[key] > half - 1.0 else tone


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


func disc(at: Vector2, radius: float, tone: Color, z := 0, tall := 1, hole := 0.0) -> void:
	for x in range(floori(at.x - radius), ceili(at.x + radius)):
		for y in range(floori(at.y - radius), ceili(at.y + radius)):
			var d := Vector2(x + 0.5, y + 0.5).distance_to(at)
			if d <= radius and d >= hole:
				for k in tall:
					cells[Vector3i(x, y, z + k)] = tone


## A brass nail with a round head, its middle a little lighter: here one begins.
func nail(at: Vector2, radius: float) -> void:
	at = (at * 2.0).round() * 0.5
	disc(at, radius + 1.2, BARK, 0, 1)
	disc(at, radius, BRASS.darkened(0.16), 0, 2)
	disc(at, radius - 1.0, BRASS, 0, 3)
	disc(at + Vector2(-0.5, 0.5), maxf(1.0, radius * 0.36), PALE, 2, 1)


## A painted arrowhead, as on a signpost. tip: its point; way: where it looks.
func arrow(tip: Vector2, way: Vector2, long: float, half: float, tone: Color, z := 0) -> void:
	var side := way.orthogonal()
	var found := {}
	for x in range(floori(tip.x - long - half), ceili(tip.x + long + half)):
		for y in range(floori(tip.y - long - half), ceili(tip.y + long + half)):
			var q := Vector2(x + 0.5, y + 0.5) - tip
			var back := -q.dot(way)
			if back >= 0.0 and back <= long and absf(q.dot(side)) <= maxf(0.7, half * back / long):
				found[Vector2i(x, y)] = true
	for key: Vector2i in found:
		var rim := false
		for d: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			rim = rim or not found.has(key + d)
		cells[Vector3i(key.x, key.y, z)] = tone.darkened(0.26) if rim else tone


## parts: laid out in cells, y down (Ink.laid). tones: first sign, second, ending. opts: start (on), end (on), nail (its size)
func spell(parts: Array, width: float, tones: Array, opts := {}) -> void:
	for i in range(parts.size() - 1, -1, -1):          # (the first sign lies on top: it is where one begins)
		var part: Dictionary = parts[i]
		var tone: Color = tones[["first", "second", "ending"].find(part.role)]
		var points := up(part.points)
		if part.role == "ending":
			line(points, width * 0.86, tone)
		else:
			line(points, width, tone)
	var last: Dictionary = parts[-1]
	if opts.get("end", true):
		var tip := up(last.points)[-1]
		var way := Ink._heading(last.points) * Vector2(1, -1)
		if last.role == "ending":
			arrow(tip + way * width * 1.75, way, width * 2.1, width * 1.28, tones[2])
		else:          # (a Burst: let go here)
			disc(tip, width * 1.75, tones[2], 0, 1, width * 1.16)
	if opts.get("start", true):
		nail(up(parts[0].points)[0], width * float(opts.get("nail", 0.74)))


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


func mesh(surface := "plaster") -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var ways: Array[Vector3i] = [Vector3i(0, 0, 1), Vector3i(1, 0, 0), Vector3i(-1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, -1, 0), Vector3i(0, 0, -1)]
	for key: Vector3i in cells:
		var tone: Color = (cells[key] as Color).srgb_to_linear()
		for way in ways:
			var out := key + way
			if cells.has(out) or (out.z < 0 and crease):
				continue
			var u := Vector3i(way.y, way.z, way.x).abs()
			var w := Vector3i(way.z, way.x, way.y).abs()
			var middle := Vector3(key) + Vector3.ONE * 0.5 + Vector3(way) * 0.5
			var shade := []
			var base := v.size()
			for k: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
				var a := _full(out + u * k.x)
				var b := _full(out + w * k.y)
				var ab := _full(out + u * k.x + w * k.y)
				var s: float = AO[0 if a and b else 3 - int(a) - int(b) - int(ab)]
				shade.append(s)
				v.append((middle + (Vector3(u) * k.x + Vector3(w) * k.y) * 0.5) * vs)
				n.append(Vector3(way))
				c.append(Color(tone.r * s, tone.g * s, tone.b * s))
			var turn := [0, 1, 2, 0, 2, 3] if shade[0] + shade[2] >= shade[1] + shade[3] else [1, 2, 3, 1, 3, 0]
			var out_of: Vector3 = Vector3(u).cross(Vector3(w))
			if out_of.dot(Vector3(way)) > 0.0:          # (Godot's front faces run clockwise)
				turn.reverse()
			for t: int in turn:
				idx.append(base + t)
	var out_mesh := ArrayMesh.new()
	if v.is_empty():
		return out_mesh
	out_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(v, n, c, idx))
	out_mesh.surface_set_material(0, Art.material("%s@%s" % [surface, String.num(vs * 100.0, 2)]))
	if crease:
		_shade(out_mesh)
	return out_mesh


func _full(at: Vector3i) -> bool:
	return cells.has(at) or (crease and at.z < 0)


static func _arrays(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, idx: PackedInt32Array) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_INDEX] = idx
	return a


## The crease on the page round what lies on it: what the voxel models have baked in, here as a thin dark film.
func _shade(out: ArrayMesh) -> void:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var idx := PackedInt32Array()
	var done := {}
	for key: Vector3i in cells:
		if key.z != 0:
			continue
		for dx in range(-1, 2):
			for dy in range(-1, 2):
				var at := Vector3i(key.x + dx, key.y + dy, 0)
				if cells.has(at) or done.has(at):
					continue
				done[at] = true
				var base := v.size()
				var shade := []
				for k: Vector2i in [Vector2i(-1, -1), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1)]:
					var a := cells.has(at + Vector3i(k.x, 0, 0))
					var b := cells.has(at + Vector3i(0, k.y, 0))
					var ab := cells.has(at + Vector3i(k.x, k.y, 0))
					var s: float = 1.0 - AO[0 if a and b else 3 - int(a) - int(b) - int(ab)]
					shade.append(s)
					v.append(Vector3(at.x + 0.5 + k.x * 0.5, at.y + 0.5 + k.y * 0.5, 0.06) * vs)
					n.append(Vector3.BACK)
					c.append(Color(0.10, 0.04, 0.03, s))
				var turn := [0, 2, 1, 0, 3, 2] if shade[0] + shade[2] >= shade[1] + shade[3] else [1, 3, 2, 1, 0, 3]
				for t: int in turn:
					idx.append(base + t)
	if v.is_empty():
		return
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays(v, n, c, idx))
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
	"fire": "c4481a", "water": "2c5aa6", "earth": "70482a", "air": "5f8a86", "ice": "1f86a0", "lightning": "a9800f",
	"telekinesis": "87429f", "levitation": "7d6da8", "metal": "586879", "psychic": "b43a7e", "shadow": "574684", "necromancy": "217d5e",
	"life": "4b8a2e", "blood": "8d1a34", "arcane": "414a72", "time": "94683a", "blades": "6f6b3c", "gravity": "4a3686",
	"space": "107060", "alchemy": "a86412", "size": "a8502c", "illusion": "765fb4", "sound": "2b8a84", "nature": "5a7c2a",
	"light": "8a7430", "animation": "96583a", "beasts": "7c3c1c", "chaos": "b0286e"}


static func paint(school: String) -> Color:
	return Color(PAINT[school]) if PAINT.has(school) else Ink.ink_of(Caster.school_color(school) if school != "" else Color.GRAY)


static func tones(a: String, b: String) -> Array:
	return [paint(a), paint(b), INK]
