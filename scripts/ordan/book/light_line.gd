extends RefCounted
## A spell's line (spell_line.gd) written in light, as the wand writes it in the air and as a rune burns in the floor: one mesh and one
## material for the big page (light_page.gdshader) and for the leaf in the hand (light_world.gdshader).
##   build(parts, hues, wide, opts) -> {"mesh", "matter"}        parts already in the page's units (laid)
## Nothing on it needs a legend: a gold star where the wand touches down; a pale core that flies the way the hand goes; a gold diamond
## where the hand rests and the next sign begins (the same diamond stands between the words); and an ending that does what its form does:
##   Bolt: a spear of light, its sparks ahead of it      Ray: it is held, an hourglass in a ring       Burst: it breaks into rays
##   Wall: the line runs into stones that stand          Rune: a spear into a seal on the floor        Raise: a spear that lifts stones
##   Nova: the ring closes and throws light outward      Mark: brackets close on its point             others: a spear
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const WAND := Color("ffdc8c")          # the wand's own light: the ending belongs to no school
const STONE := Color("ffe2a6")
const MOST := 120                       # legs of one line
const STAR := 2.15                      # the star's points, in line widths
const SPEAR := 3.0


## opts: rests (the hand rests at its end), star (a number: how large; 0: none), end (the ending does something, on), cells (how many stray cells), seal (Rect2: the two arcs of
## script at its sides), flat (y goes down, a page; else up), still, breath
static func build(parts: Array, hues: Array, wide: float, opts := {}) -> Dictionary:
	var legs := []          # [a, b, way, part, half width at a, at b]
	var at := 0.0
	for part: Dictionary in parts:
		var k := ["first", "second", "ending"].find(part.role)
		var points := _bends(part.points, wide * 0.045)
		var all := long(points)
		var here := 0.0
		for i in range(1, points.size()):
			var n := points[i].distance_to(points[i - 1])
			var thick := func(u: float) -> float: return wide * 0.5 * (lerpf(0.62, 1.0, u) if k == 2 else 1.0)
			legs.append([points[i - 1], points[i], at, k, thick.call(here / all), thick.call((here + n) / all)])
			here += n
			at += n
	legs = legs.slice(0, MOST)
	var im := Image.create(maxi(legs.size(), 1), 2, false, Image.FORMAT_RGBAF)
	for i in legs.size():
		var l: Array = legs[i]
		im.set_pixel(i, 0, Color(l[0].x, l[0].y, l[1].x, l[1].y))
		im.set_pixel(i, 1, Color(l[2], l[3], l[4], l[5]))
	var flat: bool = opts.get("flat", true)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/shaders/book/light_%s.gdshader" % ("page" if flat else "world"))
	mat.set_shader_parameter("legs", ImageTexture.create_from_image(im))
	mat.set_shader_parameter("count", legs.size())
	mat.set_shader_parameter("hue", PackedVector3Array(hues.map(func(c: Color) -> Vector3: return Vector3(c.r, c.g, c.b))))
	mat.set_shader_parameter("wide", wide)
	mat.set_shader_parameter("trail", maxf(wide * 3.0, at * 0.20))
	mat.set_shader_parameter("flow", 0.0 if opts.get("still", false) else 1.0)
	mat.set_shader_parameter("breath", opts.get("breath", 1.0))
	var p0: Vector2 = parts[0].points[0]
	var big: float = opts.get("star", 1.0)
	mat.set_shader_parameter("start", Vector3(p0.x, p0.y, wide * STAR * big))
	var cells := Cells.new(flat, wide)
	var last: Dictionary = parts[-1]
	var end: Vector2 = last.points[-1]
	var way := heading(last.points)
	if opts.get("end", true):
		mat.set_shader_parameter("tip", Vector4(end.x, end.y, way.x, way.y))
		mat.set_shader_parameter("act", {"": 3, "burst": 3, "beam": 2, "wall": 4}.get(last.form, 1))
		cells.act(last, end, way)
	if parts.size() > 1 and parts[1].role == "second":
		var a: Vector2 = parts[0].points[-1]
		var b: Vector2 = parts[1].points[0]
		mat.set_shader_parameter("joint", Vector3(a.x, a.y, wide * 0.98))
		cells.link(a, b, hues[1])
	elif opts.get("rests", false):          # (the next sign stands on the other leaf)
		mat.set_shader_parameter("joint", Vector3(end.x, end.y, wide * 0.98))
	cells.stray(parts, hues, opts.get("cells", 14))
	if opts.has("seal"):
		cells.seal(opts.seal, hues[0], hues[1] if parts.size() > 1 and parts[1].role == "second" else hues[0])
	return {"mesh": cells.mesh(reach(parts, 1.0, wide).grow(wide * 4.0)), "matter": mat, "long": at}


## Only the points where a line bends.
static func _bends(points: PackedVector2Array, off: float) -> PackedVector2Array:
	var out := PackedVector2Array([points[0]])
	var from := 0
	for i in range(2, points.size()):
		var straight := true
		for k in range(from + 1, i):
			if Geometry2D.get_closest_point_to_segment(points[k], points[from], points[i]).distance_to(points[k]) > off:
				straight = false
				break
		if not straight:
			from = i - 1
			out.append(points[from])
	out.append(points[-1])
	return out


static func long(points: PackedVector2Array) -> float:
	return GlyphShapes.length(points)


static func heading(points: PackedVector2Array) -> Vector2:
	var far := long(points) * 0.06
	var i := points.size() - 2
	while i > 0 and points[i].distance_to(points[-1]) < far:
		i -= 1
	return (points[-1] - points[i]).normalized()


# ------------------------------------------------------------------------------------------------ cells of light

class Cells extends RefCounted:
	var flat := true
	var wide := 14.0
	var _v := PackedVector3Array()
	var _uv := PackedVector2Array()
	var _c := PackedColorArray()
	var _k := PackedFloat32Array()
	var _i := PackedInt32Array()
	var _rng := RandomNumberGenerator.new()

	func _init(on_page: bool, width: float) -> void:
		flat = on_page
		wide = width
		_rng.seed = 7

	## A cell of light, `s` wide, standing square to the page.
	func put(p: Vector2, s: float, c: Color, seed := 0.0, high := 0.0) -> void:
		var half := Vector2(s, high if high > 0.0 else s) * 0.5
		quad(Rect2(p - half, half * 2.0), Rect2(0, 0, 1, 1), c, 1.0, seed)

	func quad(r: Rect2, uv: Rect2, c: Color, kind: float, seed: float) -> void:
		var n := _v.size()
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
			var p := r.position + r.size * q
			_v.append(Vector3(p.x, p.y if flat else -p.y, 0))
			_uv.append(uv.position + uv.size * q)
			_c.append(c)
			_k.append_array([kind, seed])
		_i.append_array([n, n + 1, n + 2, n, n + 2, n + 3])

	## What the ending does to the world, in chunks.
	func act(last: Dictionary, end: Vector2, way: Vector2) -> void:
		var side := way.orthogonal()
		var b := wide * 0.92
		match last.form:
			"bolt":
				for q: Vector3 in [Vector3(3.9, 0.9, 0.5), Vector3(4.6, -0.6, 0.42), Vector3(5.6, 0.35, 0.34), Vector3(2.4, -2.0, 0.42), Vector3(1.3, 2.3, 0.36)]:
					put(end + (way * q.x + side * q.y) * wide, q.z * wide, WAND, q.x * 0.13)
			"wall":
				for k in 4:
					put(end + Vector2(signf(way.x) * (wide * 0.5 + b * 0.62), (k - 1.5) * b * 1.06), b, STONE, 0.3 * k)
				for k in 2:
					put(end + Vector2(signf(way.x) * (wide * 0.5 + b * 1.68), (k * 2 - 1.0) * b * 0.53), b, Color(STONE, 0.72), 0.3 * k)
			"rune", "raise":
				var up: bool = last.form == "raise"
				if up:
					for q: Vector3 in [Vector3(-1.6, 1.1, 0.8), Vector3(1.55, 0.5, 0.66), Vector3(-1.35, 2.9, 0.5), Vector3(1.2, 2.5, 0.42), Vector3(0.1, 4.2, 0.40)]:
						put(end + Vector2(q.x, -q.y) * wide, q.z * wide, STONE, q.y * 0.2)
				else:
					for k in 18:
						var a := TAU * k / 18.0
						var p := end + Vector2(cos(a) * 3.5, 2.55 + sin(a) * 1.05) * wide
						put(p, wide * 0.46, Color(STONE, 0.95 if sin(a) > -0.1 else 0.6), k * 0.07, wide * 0.36)
			"nova":
				var mid := Line.bounds(last.points).get_center()
				for k in 16:
					var a := TAU * (k + 0.5) / 16.0
					var r := (Line.bounds(last.points).size * 0.5).length() * 0.7071 + wide * (2.0 if k % 2 == 0 else 1.6)
					put(mid + Vector2.from_angle(a) * r, wide * (0.5 if k % 2 == 0 else 0.34), WAND, k * 0.09)
			"mark":
				for x: float in [-1.0, 1.0]:
					for y: float in [-1.0, 1.0]:
						var c := end + way * wide * 1.0 + Vector2(x, y) * wide * 2.7
						put(c, wide * 0.44, WAND, 0.2)
						put(c - Vector2(x * wide * 0.44, 0), wide * 0.44, WAND, 0.2)
						put(c - Vector2(0, y * wide * 0.44), wide * 0.44, WAND, 0.2)

	## The second sign is shown beside the first when they would lie on each other: a few cells lead over to it.
	func link(a: Vector2, b: Vector2, c: Color) -> void:
		var n := floori(a.distance_to(b) / (wide * 1.05))
		for k in range(1, n):
			var p := a.lerp(b, float(k) / n)
			if p.distance_to(a) > wide * 1.3:
				put(p, wide * 0.34, c, k * 0.1)

	## Light that fell beside the line, as it does where a rune is cut.
	func stray(parts: Array, hues: Array, n: int) -> void:
		var all := Line.whole(parts)
		for i in n * 4:
			if n <= 0:
				return
			var part: Dictionary = parts[_rng.randi() % parts.size()]
			var k := ["first", "second", "ending"].find(part.role)
			var p: Vector2 = part.points[_rng.randi() % part.points.size()] + Vector2.from_angle(_rng.randf() * TAU) * wide * _rng.randf_range(1.5, 2.9)
			p = p.snappedf(wide * 0.43)
			var near := INF
			for q in all:
				near = minf(near, p.distance_squared_to(q))
			if near < wide * wide * 1.7 or p.distance_to(all[0]) < wide * 2.6 or p.distance_to(all[-1]) < wide * 4.0:
				continue
			n -= 1
			put(p, wide * (0.43 if _rng.randf() < 0.6 else 0.29), Color(hues[k], _rng.randf_range(0.35, 0.85)), _rng.randf())

	## Two arcs of a rune's outer band, opened to make room for the sign: script between two cuts, dim.
	func seal(room: Rect2, left: Color, right: Color) -> void:
		var c := wide * 0.29
		var r := room.size.y * 0.60
		for side: float in [-1.0, 1.0]:
			var hue := left if side < 0.0 else right
			var mid := Vector2(room.position.x + r if side < 0.0 else room.end.x - r, room.get_center().y)
			var seen := {}
			for ring: Array in [[0.0, 0.50], [9.0, 0.40]]:
				var rad: float = r - ring[0] * c
				var n := ceili(rad * 2.0 / c)
				for k in n:
					var a := lerpf(-0.92, 0.92, float(k) / n)
					if fposmod(a * r / c, 17.0) < 2.5:          # (a cut is made in strokes)
						continue
					_cell(mid + Vector2(side * cos(a), sin(a)) * rad, c, Color(hue, ring[1]), seen)
			var letters := floori(1.7 * r / (c * 5.0))
			for k in letters:
				var a := (k - (letters - 1) * 0.5) * 5.0 * c / r
				var bits := 0
				for f in 2:
					for bit: int in FRAGMENTS[_rng.randi() % FRAGMENTS.size()]:
						bits |= 1 << bit
				for bit in 15:
					if bits & (1 << bit):
						var rad := r - (2.0 + bit / 3) * c - c * 0.5
						_cell(mid + Vector2(side * cos(a), sin(a)) * rad + Vector2(-side * sin(a), cos(a)) * (bit % 3 - 1) * c, c, Color(hue, 0.42), seen)

	const FRAGMENTS := [[1, 3, 5], [7, 9, 11], [1, 4, 7, 10, 13], [12, 13, 14], [0, 4, 8], [2, 4, 6], [3, 7, 11], [0, 1, 5, 8], [9, 13, 11], [6, 7, 8]]

	func _cell(p: Vector2, c: float, hue: Color, seen: Dictionary) -> void:
		var q := Vector2i((p / c).round())
		if not seen.has(q):
			seen[q] = true
			put(Vector2(q) * c, c, hue, _rng.randf())

	## The line's own ground first, the cells on it.
	func mesh(ground: Rect2) -> ArrayMesh:
		var cells := _i
		_i = PackedInt32Array()
		quad(ground, ground, Color.WHITE, 0.0, 0.0)
		_i.append_array(cells)
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = _v
		a[Mesh.ARRAY_TEX_UV] = _uv
		a[Mesh.ARRAY_COLOR] = _c
		a[Mesh.ARRAY_CUSTOM0] = _k
		a[Mesh.ARRAY_INDEX] = _i
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		return out


# ------------------------------------------------------------------------------------------------ where it lies

## Two signs that lie on each other cannot be told apart: then the second is shown beside the first. The hand draws it wherever it is:
## it is the rest between them that tells the reader.
static func apart(parts: Array) -> Array:
	if parts.size() < 2 or parts[1].role != "second":
		return parts
	var first := Line.bounds(parts[0].points)
	var second := Line.bounds(parts[1].points)
	if first.intersection(second).get_area() < 0.22 * minf(first.get_area(), second.get_area()):
		return parts
	var rest := parts.slice(1)
	var by := Vector2(first.end.x + 0.22 - Line.bounds(Line.whole(rest)).position.x, first.get_center().y - second.get_center().y)
	return [parts[0]] + moved(rest, 1.0, by)


## The parts moved and scaled so that they, with star and ending, lie in the middle of `room`.
static func laid(parts: Array, room: Rect2, width: float, most := INF) -> Array:
	var around := reach(parts, 1.0, 0.0)
	var k := minf(room.size.x / maxf(around.size.x, 0.01), room.size.y / maxf(around.size.y, 0.01))
	for i in 4:          # (what the ending does and the line's width do not grow with the sign)
		around = reach(parts, k, width)
		k *= minf(room.size.x / around.size.x, room.size.y / around.size.y)
	k = minf(k, most)
	around = reach(parts, k, width)
	return moved(parts, k, room.get_center() - around.get_center())


static func moved(parts: Array, k: float, by: Vector2) -> Array:
	return parts.map(func(part: Dictionary) -> Dictionary:
		var out := part.duplicate()
		var points := PackedVector2Array()
		for p: Vector2 in part.points:
			points.append(p * k + by)
		out.points = points
		return out)


## How far the drawing reaches at scale k with a line `width` wide.
static func reach(parts: Array, k: float, width: float) -> Rect2:
	var all := Line.bounds(Line.whole(parts))
	var out := Rect2(all.position * k, all.size * k).grow(width * 0.5)
	out = out.merge(Rect2(parts[0].points[0] * k, Vector2.ZERO).grow(width * STAR * 0.9))
	var last: Dictionary = parts[-1]
	var end: Vector2 = last.points[-1] * k
	var way := heading(last.points)
	match last.form:
		"beam":
			return out.merge(Rect2(end + way * width * 2.15, Vector2.ZERO).grow(width * 2.3))
		"wall":
			return out.merge(Rect2(end + way * width * 1.4, Vector2.ZERO).grow(width * 1.5))
		"rune":
			return out.merge(Rect2(end.x - width * 3.7, end.y, width * 7.4, width * 3.8))
		"nova":
			return out.merge(Rect2(Line.bounds(last.points).position * k, Line.bounds(last.points).size * k).grow(width * 2.0))
		"mark":
			return out.merge(Rect2(end + way * width, Vector2.ZERO).grow(width * 2.9))
		"":
			if last.role != "ending":
				return out.merge(Rect2(end, Vector2.ZERO).grow(width * 2.9))
	return out.merge(Rect2(end + way * width * SPEAR, Vector2.ZERO).grow(width * 0.3))


# ------------------------------------------------------------------------------------------------ the hand that shows it

const TRAVEL_S := 1.75                              # as a hand draws it, all stops aside
const LOOK_S := 1.1                                 # and then time to look

## [[from second, to second, from way, to way], ..]: the light goes as the hand does, with the hand's stops between the signs.
static func timeline(parts: Array) -> Array:
	var all := 0.0
	for part: Dictionary in parts:
		all += long(part.points)
	var out := []
	var t := 0.0
	var at := 0.0
	for i in parts.size():
		var n := long(parts[i].points)
		var s := TRAVEL_S * n / maxf(all, 0.001)
		out.append([t, t + s, at, at + n])
		t += s + Line.rest_s(parts, i) * 0.65
		at += n
	out.append([t, t + LOOK_S, at, at])
	return out


## Where the light is at `t`: the way along the line, and how bright it is.
static func light(times: Array, t: float) -> Vector2:
	var u := fmod(t, times[-1][1])
	for leg: Array in times:
		if u <= leg[1]:
			if leg == times[-1]:
				return Vector2(leg[2], maxf(0.0, 1.0 - (u - leg[0]) / 0.5)) if u >= leg[0] else Vector2(leg[2], 1.0)
			return Vector2(lerpf(leg[2], leg[3], clampf((u - leg[0]) / maxf(0.001, leg[1] - leg[0]), 0.0, 1.0)), 1.0)
	return Vector2.ZERO


static func spot(parts: Array, at: float) -> Vector2:
	for part: Dictionary in parts:
		var points: PackedVector2Array = part.points
		for i in range(1, points.size()):
			var n := points[i].distance_to(points[i - 1])
			if at <= n and n > 0.0:
				return points[i - 1].lerp(points[i], at / n)
			at -= n
	return parts[-1].points[-1]


# ------------------------------------------------------------------------------------------------ colours

## Every school has the one colour its spell has in battle (data/schools.json). Six of them are too dark to shine in the dark: they shine as
## their light does in data/vfx.json and in the floor's seals.
const SHINE := {"water": "3f8bff", "earth": "cf9450", "gravity": "8f52ff", "shadow": "8580c9", "blood": "f02a48", "beasts": "c9703c", "fire": "ff8a22"}


static func tone_of(school: String) -> Color:
	if school == "":
		return Color.WHITE
	return Color(SHINE[school]) if SHINE.has(school) else Caster.school_color(school)


## [first sign, second sign, ending].
static func hues(subject: String, payload: String) -> Array:
	return [tone_of(subject), tone_of(payload), WAND]
