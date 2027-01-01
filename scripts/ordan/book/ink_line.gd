extends RefCounted
## Two things the books need besides the light itself (light_line.gd): how a spell's line lies on its page (laid, apart), when the
## hand is where on it (timeline, light), and crisp thread for the signs on ribbons, which bend with the cloth:
##   var ink := Ink.new(13.0, flat)           the line's width, in the units its points come in; flat: y goes down (a page), else up
##   ink.stroke(points, colour)   ink.mesh()  one surface; CUSTOM0: how far outside each of up to three edges
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const FAR := -1000.0
var wide := 13.0
var flat := true
var box := Rect2()                                  # all that is drawn
var _v := PackedVector3Array()
var _c := PackedColorArray()
var _e := PackedFloat32Array()
var _i := PackedInt32Array()
var _pad := 2.0


func _init(width: float, on_page := true) -> void:
	wide = width
	flat = on_page
	_pad = width * (0.30 if on_page else 0.45)


# ------------------------------------------------------------------------------------------------ a spell laid out on its page

## Two signs that lie on each other cannot be told apart: then the second is shown beside the first. The hand draws it wherever it is: it
## is the stop between them that tells the reader.
static func apart(parts: Array) -> Array:
	if parts.size() < 2 or parts[1].role != "second":
		return parts
	var first := Line.bounds(parts[0].points)
	var second := Line.bounds(parts[1].points)
	if first.intersection(second).get_area() < 0.34 * minf(first.get_area(), second.get_area()):
		return parts
	var rest := parts.slice(1)
	var by := Vector2(first.end.x + 0.20 - Line.bounds(Line.whole(rest)).position.x, first.get_center().y - second.get_center().y)
	return [parts[0]] + moved(rest, 1.0, by)


## The parts moved and scaled so that they, with their star and their ending, lie in the middle of `room`. star: how large the star is;
## end: is the ending's own light drawn (light_line.gdshaderinc)?
static func laid(parts: Array, room: Rect2, width: float, most := INF, star := 1.0, end := true) -> Array:
	var around := reach(parts, 1.0, 0.0, star, end)
	var k := minf(room.size.x / maxf(around.size.x, 0.01), room.size.y / maxf(around.size.y, 0.01))
	for i in 3:          # (the star, the spear and the line's width do not grow with the sign)
		around = reach(parts, k, width, star, end)
		k *= minf(room.size.x / around.size.x, room.size.y / around.size.y)
	k = minf(k, most)
	around = reach(parts, k, width, star, end)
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
static func reach(parts: Array, k: float, width: float, star := 1.0, end := true) -> Rect2:
	var all := Line.bounds(Line.whole(parts))
	var out := Rect2(all.position * k, all.size * k).grow(width * 0.5)
	out = out.merge(Rect2(parts[0].points[0] * k, Vector2.ZERO).grow(width * 1.7 * star))
	var last: Dictionary = parts[-1]
	var tip: Vector2 = last.points[-1] * k
	if not end:
		return out
	if last.role == "ending" and last.form != "beam":
		return out.merge(Rect2(tip + _heading(last.points) * width * 3.3, Vector2.ZERO)).merge(Rect2(tip, Vector2.ZERO).grow(width * 1.2))
	return out.merge(Rect2(tip, Vector2.ZERO).grow(width * (2.1 if last.role == "ending" else 2.5)))


static func long(points: PackedVector2Array) -> float:
	return GlyphShapes.length(points)


static func _heading(points: PackedVector2Array) -> Vector2:
	var far := long(points) * 0.06
	var i := points.size() - 2
	while i > 0 and points[i].distance_to(points[-1]) < far:
		i -= 1
	return (points[-1] - points[i]).normalized()


# ------------------------------------------------------------------------------------------------ shapes

## A line of even width, round at its ends and at hairpins, pointed at every other corner. from: where on the whole way it begins.
func stroke(points: PackedVector2Array, colour: Color, from := 0.0, width := 0.0) -> void:
	var half := (width if width > 0.0 else wide) * 0.5
	var p := PackedVector2Array()
	var way := PackedFloat32Array()
	var at := from
	for i in points.size():          # (only where the line bends, and never two points in one spot)
		if i > 0:
			at += points[i].distance_to(points[i - 1])
		if p.size() > 0 and i < points.size() - 1:
			var a := points[i] - p[-1]
			var b := points[i + 1] - points[i]
			if a.length() < half * 0.16 or absf(a.angle_to(b)) < 0.002:
				continue
		if p.size() > 0 and points[i].distance_to(p[-1]) < half * 0.04:
			continue
		p.append(points[i])
		way.append(at)
	if p.size() < 2:
		return
	dot(p[0], half, colour, way[0])
	var out := half + _pad
	var left := -1
	for i in p.size():
		var to := (p[mini(i + 1, p.size() - 1)] - p[mini(i, p.size() - 2)]).normalized()
		var was := (p[maxi(i, 1)] - p[maxi(i, 1) - 1]).normalized()
		var turn := was.angle_to(to)
		var hairpin := absf(turn) > deg_to_rad(128.0)
		if hairpin:
			left = _pair(p[i], was.orthogonal() * out, half, colour, way[i], left)
			dot(p[i], half, colour, way[i])
			left = _pair(p[i], to.orthogonal() * out, half, colour, way[i], -1)
		else:
			var side := (was + to).normalized().orthogonal()
			left = _pair(p[i], side * out / cos(turn * 0.5), half, colour, way[i], left)
	dot(p[-1], half, colour, way[-1])


## Two corners across the line, joined to the two before them.
func _pair(p: Vector2, side: Vector2, half: float, colour: Color, at: float, before: int) -> int:
	var n := _v.size()
	_corner(p + side, colour, _pad, -half * 2.0 - _pad, FAR, at)
	_corner(p - side, colour, -half * 2.0 - _pad, _pad, FAR, at)
	if before >= 0:
		_i.append_array([before, before + 1, n, n, before + 1, n + 1])
	return n


func dot(p: Vector2, radius: float, colour: Color, at := 0.0) -> void:
	var n := _v.size()
	_corner(p, colour, -radius, FAR, FAR, at)
	for k in 28:
		_corner(p + Vector2.from_angle(TAU * k / 28.0) * (radius + _pad) * 1.006, colour, _pad, FAR, FAR, at)
		_i.append_array([n, n + 1 + k, n + 1 + (k + 1) % 28])


func ring(p: Vector2, radius: float, width: float, colour: Color, at := 0.0) -> void:
	var loop := PackedVector2Array()
	for k in 33:
		loop.append(p + Vector2.from_angle(TAU * k / 32.0) * radius)
	stroke(loop, colour, at, width)


func _corner(p: Vector2, colour: Color, a: float, b: float, c: float, at: float) -> void:
	box = Rect2(p, Vector2.ZERO) if _v.is_empty() else box.expand(p)
	_v.append(Vector3(p.x, p.y if flat else -p.y, 0))
	_c.append(colour)
	_e.append_array([a, b, c, at])


func mesh() -> ArrayMesh:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = _v
	a[Mesh.ARRAY_COLOR] = _c
	a[Mesh.ARRAY_CUSTOM0] = _e
	a[Mesh.ARRAY_INDEX] = _i
	var out := ArrayMesh.new()
	if _v.size() > 2:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	return out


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
