extends RefCounted
## A spell's line (spell_line.gd) as the wand draws it in the air: light. One flat piece whose shader (light_line.gdshaderinc) measures
## every pixel from the line itself, so that it is crisp on the big page and in the hand; only the light it throws falls in cells.
##   Light.sheet(parts, area, width, opts) -> [Mesh, ShaderMaterial]      parts: as Ink.laid gives them, in this page's units
## opts: world (for the hand: y up), cell, grid_at, star (how large, 0: none), end (default on), still, chevrons (default on), halo, ground
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const MOST := 200

## The two tones of each school's magic, as on the floor and in the air (school_style.gd, vfx.json), a school too dark to be light
## lifted. ONE pair for a school, wherever it stands: body, spine.
const TONES := {
	"fire": ["ff7a1f", "ffe9a8"], "water": ["2b7dff", "cfeeff"], "earth": ["c07c3e", "ffd9a0"], "air": ["a9c9c0", "f6fffb"],
	"ice": ["2dc9eb", "e6fcff"], "lightning": ["ffc81e", "ffffb8"], "telekinesis": ["a245f5", "f3d3ff"], "levitation": ["bc83f9", "fff0ff"],
	"metal": ["7f9fc8", "eef6ff"], "psychic": ["f2489f", "ffc9ea"], "shadow": ["7a55c9", "cdb0ff"], "necromancy": ["36c789", "e4ffd0"],
	"life": ["74d538", "f4ffc0"], "blood": ["e02040", "ffa6a6"], "arcane": ["5f86ff", "d3ffff"], "time": ["ed9c23", "fff2b4"],
	"blades": ["a1b5dd", "ffffff"], "gravity": ["7d4cf0", "dcc8ff"], "space": ["12c2b6", "b4fff4"], "alchemy": ["65c137", "f6ff9a"],
	"size": ["ed8023", "ffeab0"], "illusion": ["8467f5", "ffd8ff"], "sound": ["10bab8", "d6ffef"], "nature": ["2fae57", "cdfb8f"],
	"light": ["ffcf33", "fffbd3"], "animation": ["c78048", "ffd6a4"], "beasts": ["d8601f", "ffce70"], "chaos": ["e12f9b", "ffef8c"]}
const ENDING := ["f4dca6", "ffffff"]          # the wand's own light: whatever is drawn, its last flick is this


static func tone(school: String) -> Color:
	return Color(TONES[school][0]) if TONES.has(school) else (Caster.school_color(school) if school != "" else Color(ENDING[0]))


static func spine(school: String) -> Color:
	return Color(TONES[school][1]) if TONES.has(school) else (tone(school).lerp(Color.WHITE, 0.7) if school != "" else Color(ENDING[1]))


## A word in its school's colour: light enough to be read on dark stone.
static func word(school: String) -> Color:
	var c := tone(school)
	for i in 12:
		if c.srgb_to_linear().get_luminance() > 0.34:
			break
		c = c.lerp(spine(school), 0.14)
	return c


static func sheet(parts: Array, area: Rect2, width: float, opts := {}) -> Array:
	var world: bool = opts.get("world", false)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/light_world.gdshader" if world else "res://art/shaders/book/light_page.gdshader")
	var pts := PackedVector4Array()
	var body := PackedColorArray()
	var core := PackedColorArray()
	var gives := Vector3.ONE
	body.resize(3)
	core.resize(3)
	var way := 0.0
	var loose := width * 0.018
	while true:          # (a line of many bends is drawn with a few less, before it is cut short)
		pts.clear()
		way = 0.0
		for i in parts.size():
			var points: PackedVector2Array = parts[i].points
			var kept := thin(points, loose)
			for j in kept.size():
				if j > 0:
					way += kept[j].distance_to(kept[j - 1])
				pts.append(Vector4(kept[j].x, kept[j].y, way, i + (0.5 if j == 0 else 0.0)))
		if pts.size() <= MOST:
			break
		loose *= 1.4
	for i in parts.size():
		body[i] = tone(parts[i].school)
		core[i] = spine(parts[i].school)
		if parts[i].school == "air":          # (air carries no glow)
			gives[i] = 0.30
	var n := pts.size()
	pts.resize(MOST)
	var last: Dictionary = parts[-1]
	var tip: Vector2 = last.points[-1]
	var dir := heading(last.points)
	var end := 0
	if opts.get("end", true):
		end = (2 if last.form == "beam" else 1) if last.form != "" and last.role == "ending" else 3
	var chev := chevrons(parts, width, end) if opts.get("chevrons", true) else PackedVector4Array()
	var chevs := chev.size()
	chev.resize(24)
	var set_ := {"pts": pts, "count": n, "body": _three(body), "core": _three(core), "throws": gives, "wide": width, "last": parts.size() - 1,
		"tip": Vector4(tip.x, tip.y, dir.x, dir.y), "ending": end, "chev": chev, "chevs": chevs, "trail": maxf(width * 3.0, way * 0.20),
		"cell": opts.get("cell", 6.0), "grid_at": opts.get("grid_at", Vector2(0, 1)), "alive": not opts.get("still", false),
		"halo": opts.get("halo", 1.0), "ground": opts.get("ground", 0.62)}
	var big: float = opts.get("star", 1.0)
	var start: Vector2 = parts[0].points[0]
	set_.star = Vector3(start.x, start.y, big)
	if parts.size() > 1 and parts[1].role == "second":
		var a: Vector2 = parts[0].points[-1]
		var b: Vector2 = parts[1].points[0]
		if a.distance_to(b) > width:
			set_.bridge = Vector4(a.x, a.y, b.x, b.y)
		elif a.distance_to(start) > width * 1.6:
			set_.knot = Vector3(a.x, a.y, 1.0)
	for key: String in set_:
		mat.set_shader_parameter(key, set_[key])
	if not world:
		mat.set_shader_parameter("area", Vector4(area.position.x, area.position.y, area.size.x, area.size.y))
	return [flat(area, world), mat]


static func _three(c: PackedColorArray) -> PackedVector3Array:
	var out := PackedVector3Array()
	for k in c:
		out.append(Vector3(k.r, k.g, k.b))
	return out


static func flat(area: Rect2, world: bool) -> ArrayMesh:
	var v := PackedVector3Array()
	for p: Vector2 in [area.position, Vector2(area.end.x, area.position.y), area.end, Vector2(area.position.x, area.end.y)]:
		v.append(Vector3(p.x, -p.y if world else p.y, 0))
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


static func heading(points: PackedVector2Array) -> Vector2:
	var far := GlyphShapes.length(points) * 0.06
	var i := points.size() - 2
	while i > 0 and points[i].distance_to(points[-1]) < far:
		i -= 1
	return (points[-1] - points[i]).normalized()


## The points that matter: none is left out that lies further than `loose` from the line without it (Douglas and Peucker).
static func thin(points: PackedVector2Array, loose: float) -> PackedVector2Array:
	var keep := PackedByteArray()
	keep.resize(points.size())
	keep[0] = 1
	keep[-1] = 1
	var todo := [[0, points.size() - 1]]
	while not todo.is_empty():
		var s: Array = todo.pop_back()
		var worst := loose
		var at := -1
		for i in range(s[0] + 1, s[1]):
			var d := points[i].distance_to(Geometry2D.get_closest_point_to_segment(points[i], points[s[0]], points[s[1]]))
			if d > worst:
				worst = d
				at = i
		if at > 0:
			keep[at] = 1
			todo.append([s[0], at])
			todo.append([at, s[1]])
	var out := PackedVector2Array()
	for i in points.size():
		if keep[i]:
			out.append(points[i])
	return out


## Where the line itself says which way the hand goes: on its straighter stretches, clear of corners, ends and crossings.
static func chevrons(parts: Array, width: float, end: int) -> PackedVector4Array:
	var out := PackedVector4Array()
	for i in parts.size():
		var points: PackedVector2Array = parts[i].points
		var long := GlyphShapes.length(points)
		var clear_to := long - width * (2.4 if end == 2 and i == parts.size() - 1 else 1.3)
		var n := clampi(roundi(long / (width * 8.5)), 1, 6)
		for k in n:
			var best := -1.0
			var mark := Vector4.ZERO
			for u: float in [0.0, 0.5, -0.5, 1.0, -1.0, 1.6, -1.6, 2.3, -2.3]:
				var s := long * (k + 0.5) / n + u * width
				if s < width * (2.2 if i == 0 else 1.5) or s > clear_to:
					continue
				var a := at(points, s - width * 0.9)
				var b := at(points, s + width * 0.9)
				var p := at(points, s)
				var fit := a.distance_to(b) / (width * 1.8) - absf(u) * 0.01
				for other in parts.size():          # (not where something else runs over it)
					var cross := 0
					for q: Vector2 in parts[other].points:
						if q.distance_to(p) < width * 1.2:
							cross += 1
					if other != i and cross > 0:
						fit -= 0.4
				if fit > best:
					best = fit
					var d := (b - a).normalized()
					mark = Vector4(p.x, p.y, d.x, d.y)
			if best > 0.90 and out.size() < 24:
				out.append(mark)
	return out


static func at(points: PackedVector2Array, s: float) -> Vector2:
	for i in range(1, points.size()):
		var n := points[i].distance_to(points[i - 1])
		if s <= n and n > 0.0:
			return points[i - 1].lerp(points[i], maxf(s, 0.0) / n)
		s -= n
	return points[-1]
