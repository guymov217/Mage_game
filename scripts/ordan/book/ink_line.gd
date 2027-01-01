extends RefCounted
## Crisp lines for the spellbook: a spell's line (spell_line.gd) as one mesh whose edges are measured in the shader, so that they stay
## smooth and sharp at every size, on the big page (MeshInstance2D, line_page.gdshader) and in the hand (line_world.gdshader).
## The book is made of cells; what has to be drawn is not.
##   var ink := Ink.new(13.0, flat)           the line's width, in the units its points come in; flat: y goes down (a page), else up
##   ink.spell(parts, [colour, colour, red])  the whole line: start dot, signs, ending, arrow
##   ink.mesh()                               one surface; CUSTOM0: how far outside each of up to three edges, and the way along the line
##   ink.timeline(parts)                      when the hand is where
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const RED := Color("d3261c")
const PALE := Color("fff6dc")
const FAR := -1000.0
const UNLIT := -1e6          # the light does not run here
const QUIET := Color("9a7b54")
var wide := 13.0
var flat := true
var lip := 0.0                                      # the line's raised edge: how far its darker side is seen below it
var length := 0.0                                   # the whole way of the pen, without the arrow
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


# ------------------------------------------------------------------------------------------------ a spell

## parts: as Line.parts gives them, already in this page's units (laid). colours: of the first sign, the second, the ending.
## opts: dot (the red start, on; a number: how large), signs (arrowheads along the line instead of a running light), end (arrow or ring at the end, on).
func spell(parts: Array, colours: Array, opts := {}) -> void:
	for under: bool in [true, false] if lip > 0.0 else [false]:
		var down := Vector2(0, lip) if under else Vector2.ZERO
		var at := 0.0
		for i in range(parts.size() - 1, -1, -1):          # (the first sign lies on top: it is where one begins)
			at = 0.0
			for k in i:
				at += long(parts[k].points)
			var tone: Color = colours[["first", "second", "ending"].find(parts[i].role)]
			if under:
				tone = tone.darkened(0.55)
			stroke(_moved(parts[i].points, down), tone, UNLIT if under else at)
		at = 0.0
		for part: Dictionary in parts:
			at += long(part.points)
		length = at
		var last: Dictionary = parts[-1]
		var red: Color = colours[2].darkened(0.55) if under else colours[2]
		if opts.get("end", true):
			if last.role == "ending":
				arrow(_moved(last.points, down), red, UNLIT if under else at)
				if last.form == "beam":
					hourglass(last.points[-1] + _heading(last.points) * wide * 3.5 + down, red)
			else:
				ring(last.points[-1] + down, wide * 1.75, wide * 0.42, red, UNLIT if under else at)          # (a Burst: let go here)
		if opts.get("signs", false) and not under:
			at = 0.0
			for part: Dictionary in parts:
				_arrowheads(part.points, at)
				at += long(part.points)
		var big := float(opts.get("dot", 1.0))
		if big > 0.0:
			var start: Vector2 = parts[0].points[0] + down
			if not under:
				dot(start, wide * (0.90 * big + 0.23), PALE, FAR)
			dot(start, wide * 0.90 * big, red, FAR)
	if parts.size() > 1 and parts[1].role == "second":
		_link(parts[0].points[-1], parts[1].points[0])


## Two signs that lie on each other cannot be told apart: then the second is shown beside the first (apart), and a few quiet dots
## lead over to it. The hand draws it wherever it is: it is the stop between them that tells the reader.
func _link(a: Vector2, b: Vector2) -> void:
	for n in range(1, int(a.distance_to(b) / wide)):
		var p := a.move_toward(b, n * wide)
		if p.distance_to(b) > wide * 0.9 and p.distance_to(a) > wide * 0.9:
			dot(p, wide * 0.17, QUIET, FAR)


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


## The parts moved and scaled so that they, with their arrow, lie in the middle of `room`. Returns them with the scale in "k".
static func laid(parts: Array, room: Rect2, width: float, most := INF) -> Array:
	var around := reach(parts, 1.0, 0.0)
	var k := minf(room.size.x / maxf(around.size.x, 0.01), room.size.y / maxf(around.size.y, 0.01))
	for i in 3:          # (the arrow and the line's width do not grow with the sign)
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
	out = out.merge(Rect2(parts[0].points[0] * k, Vector2.ZERO).grow(width))
	var last: Dictionary = parts[-1]
	if last.role == "ending":
		var tip: Vector2 = last.points[-1] * k + _heading(last.points) * width * (4.2 if last.form == "beam" else 2.2)
		out = out.merge(Rect2(tip, Vector2.ZERO).grow(width * (0.9 if last.form == "beam" else 0.2)))
	elif last.form == "":
		out = out.merge(Rect2(last.points[-1] * k, Vector2.ZERO).grow(width * 2.0))
	return out


static func long(points: PackedVector2Array) -> float:
	return GlyphShapes.length(points)


static func _moved(points: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	if by == Vector2.ZERO:
		return points
	var out := PackedVector2Array()
	for p in points:
		out.append(p + by)
	return out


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


## A full arrowhead from the line's end on.
func arrow(points: PackedVector2Array, colour: Color, at: float) -> void:
	var way := _heading(points)
	var base := points[-1] - way * wide * 0.25
	triangle([base + way * wide * 2.35, base + way.orthogonal() * wide * 1.38, base - way.orthogonal() * wide * 1.38], colour, at)


## A small hourglass: stay here and keep holding.
func hourglass(p: Vector2, colour: Color, size := 1.0) -> void:
	var a := Vector2(0.72, 0) * wide * size
	var b := Vector2(0, 0.88) * wide * size
	for up: float in [-1.0, 1.0]:
		triangle([p - b * up * 0.10, p + b * up - a, p + b * up + a], colour, FAR)
		stroke(PackedVector2Array([p + b * up - a * 1.05, p + b * up + a * 1.05]), colour, FAR, wide * 0.30 * size)


func triangle(corners: Array, colour: Color, at: float) -> void:
	var a: Vector2 = corners[0]
	var b: Vector2 = corners[1]
	var c: Vector2 = corners[2]
	var la := b.distance_to(c)
	var lb := c.distance_to(a)
	var lc := a.distance_to(b)
	var middle := (a * la + b * lb + c * lc) / (la + lb + lc)
	var twice := absf((b - a).cross(c - a))
	var inner := twice / (la + lb + lc)
	var grown := (inner + _pad) / inner
	var n := _v.size()
	for k in 3:
		var high: float = twice / [la, lb, lc][k]
		var e := [_pad, _pad, _pad]
		e[k] = _pad - high * grown
		_corner(middle + ((corners[k] as Vector2) - middle) * grown, colour, e[0], e[1], e[2], at)
	_i.append_array([n, n + 1, n + 2])


## For those who want nothing to move: pale arrowheads along the line, the way the hand goes.
func _arrowheads(points: PackedVector2Array, from: float) -> void:
	var step := wide * 4.6
	var next := step * 0.75
	var at := 0.0
	for i in range(1, points.size()):
		var n := points[i].distance_to(points[i - 1])
		if at + n >= next and next < long(points) - wide * 0.9:
			var p := points[i - 1].lerp(points[i], (next - at) / n)
			var way := (points[mini(i + 2, points.size() - 1)] - points[maxi(i - 3, 0)]).normalized()
			var wing := way.orthogonal() * wide * 0.25
			stroke(PackedVector2Array([p - way * wide * 0.22 + wing, p + way * wide * 0.20, p - way * wide * 0.22 - wing]), PALE, from + at, wide * 0.17)
			next += step
		at += n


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


# ------------------------------------------------------------------------------------------------ colours

## A school's colour as ink on a pale page: whatever the school, dark enough to read at once. deep: the share of light it gives back.
static func ink_of(school: Color, deep := 0.105) -> Color:
	var c := Color.from_hsv(school.h, clampf(school.s * 1.25, 0.0 if school.s < 0.12 else 0.62, 0.95), 1.0)
	var lo := 0.0
	var hi := 1.0
	for i in 12:
		var v := (lo + hi) * 0.5
		if Color.from_hsv(c.h, c.s, v).srgb_to_linear().get_luminance() > deep:
			hi = v
		else:
			lo = v
	return Color.from_hsv(c.h, c.s, lo)


## One tone for each school, wherever it stands: it is how a player learns the school. All of them are dark enough for the page, and
## none comes near the ending's red. A school that is not here gets ink_of its own colour.
const TONES := {
	"fire": "bd4e04", "water": "1049c1", "earth": "5f4220", "air": "4d7a72", "ice": "0a7f9c", "lightning": "8f7500",
	"telekinesis": "8f35c4", "levitation": "7566ab", "metal": "54657a", "psychic": "bf2c92", "shadow": "54428a", "necromancy": "0b8560",
	"life": "2e8b12", "blood": "7c0a3a", "arcane": "3b3f66", "time": "8a5f2e", "blades": "6c673a", "gravity": "2e1f5c",
	"space": "006b52", "alchemy": "a05c00", "size": "a8502c", "illusion": "6f55c0", "sound": "1c8a80", "nature": "4f7020",
	"light": "7a6c38", "animation": "96583a", "beasts": "763614", "chaos": "c2007c"}


## [first sign, second sign, ending].
static func colours(subject: String, payload: String) -> Array:
	return [tone_of(subject), tone_of(payload), RED]


static func tone_of(school: String) -> Color:
	return Color(TONES[school]) if TONES.has(school) else ink_of(Caster.school_color(school) if school != "" else Color.WHITE)
