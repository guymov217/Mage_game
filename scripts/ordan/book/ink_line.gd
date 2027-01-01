extends RefCounted
## Lines of light for the spellbook: a spell's line (spell_line.gd) as one mesh whose edges are measured in the shader, so that they stay
## smooth and sharp at every size, on the big page (MeshInstance2D, line_page.gdshader) and in the hand (line_world.gdshader).
## The book is made of cells; what has to be drawn is not.
##   var ink := Ink.new(13.0, flat)           the line's width, in the units its points come in; flat: y goes down (a page), else up
##   ink.spell(parts, colours)                the whole line: star, signs, ending, what the form does
##   ink.mesh()                               one surface; CUSTOM0: how far outside each of up to three edges, and the way along the line
##   ink.timeline(parts)                      when the hand is where
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const GLEAM := Color("fff2cf")                        # the wand's own light: every ending is drawn in it
const GOLD := Color("ffc65a")
const GROOVE := Color("070713")
const FAR := -1000.0
const UNLIT := -1e6          # the light does not run here
var wide := 13.0
var flat := true
var length := 0.0                                   # the whole way of the pen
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
## A star is lit where the wand touches down; each sign lies in a groove of its own, a small ember where the hand rests between two;
## the ending starts thin, swells and becomes what the form does.   opts: star (how large; 0: none), end (on), rest (on).
func spell(parts: Array, colours: Array, opts := {}) -> void:
	var starts := [0.0]
	for part: Dictionary in parts:
		starts.append(starts[-1] + long(part.points))
	length = starts[-1]
	for i in range(parts.size() - 1, -1, -1):          # (the first sign lies on top: it is where one begins)
		var part: Dictionary = parts[i]
		var last: bool = part.role == "ending"
		var swell := Vector2(0.42, 1.0) if last else Vector2.ONE
		stroke(part.points, _flat(GROOVE), UNLIT, wide * 1.62, swell)
		stroke(part.points, colours[["first", "second", "ending"].find(part.role)], starts[i], 0.0, swell)
	if parts.size() > 1 and parts[1].role == "second":
		_link(parts[0].points[-1], parts[1].points[0])
		if opts.get("rest", true):
			_ember(parts[0].points[-1])
	if opts.get("end", true):
		_finish(parts[-1])
	var big := float(opts.get("star", 1.0))
	if big > 0.0:
		dot(parts[0].points[0], wide * 1.02 * big, _flat(GROOVE), FAR)
		star(parts[0].points[0], wide * 2.05 * big, GOLD)
		star(parts[0].points[0], wide * 1.25 * big, Color.WHITE)


static func _flat(c: Color) -> Color:
	return Color(c, 0.5)


static func _shape(c: Color) -> Color:
	return Color(c, 0.8)


## The hand rests here: a small ember.
func _ember(p: Vector2) -> void:
	gon(p, wide * 0.92, 4, _flat(GROOVE), 0.0)
	gon(p, wide * 0.66, 4, _flat(GOLD), 0.0)
	gon(p, wide * 0.36, 4, _flat(Color.WHITE), 0.0)


## The ending is an act of light: a spear that flies on (Bolt), an ember that is held until its sand has run (Ray), a row of stones
## that stands up (Wall), a seal that lights where it strikes (Rune), sparks that rise (Raise), a ring that closes in a flash (Nova),
## and, with no ending at all, a burst.
func _finish(part: Dictionary) -> void:
	var tip: Vector2 = part.points[-1]
	var way := _heading(part.points)
	var side := way.orthogonal()
	if part.role != "ending":
		for i in 10:
			var to := Vector2.from_angle(TAU * (i + 0.5) / 10.0)
			var from := wide * (1.35 if i % 2 == 0 else 1.5)
			var far := wide * (2.9 if i % 2 == 0 else 2.15)
			triangle([tip + to * far, tip + to * from + to.orthogonal() * wide * 0.30, tip + to * from - to.orthogonal() * wide * 0.30], _shape(GOLD if i % 2 else GLEAM), FAR)
		dot(tip, wide * 0.52, _shape(Color.WHITE), FAR)
		return
	if part.form == "beam":
		var at := tip + way * wide * 1.9
		dot(at, wide * 2.15, _flat(GROOVE), FAR)
		ring(at, wide * 1.85, wide * 0.34, _shape(GOLD), UNLIT)
		hourglass(at, _flat(GLEAM), 1.12)
		return
	if part.form == "rune":          # (the seal it strikes, lying on the floor)
		for i in 16:
			var q := Vector2.from_angle(TAU * i / 16.0) * Vector2(3.3, 1.25) * wide
			if i % 4:
				square(tip + way * wide * 1.9 + q, wide * 0.34, _flat(GOLD.lerp(GROOVE, 0.10 + 0.25 * _dice(i))))
	spear(tip, way)
	match part.form:
		"bolt":
			for i in 3:
				square(tip + way * wide * (3.35 + i * 0.95), wide * (0.30 - i * 0.07), _flat(GOLD.lerp(GROOVE, i * 0.22)))
		"wall":          # (what he sweeps out to stands there in stones)
			for row in 5:
				for col in 2:
					if row == 4 and col == 1 or row == 0 and col == 0:
						continue
					square(tip + way * wide * (3.15 + col * 0.92) + Vector2.UP * wide * (row - 2 + 0.5 * (col % 2)) * 0.92, wide * 0.40, _flat(GOLD.lerp(GROOVE, 0.12 + 0.22 * _dice(row * 2 + col))))
		"raise":
			for i in 3:
				for s: float in [-1.0, 1.0]:
					square(tip - way * wide * (0.4 + i * 1.7 + (0.8 if s > 0.0 else 0.0)) + side * s * wide * (1.5 + 0.2 * i), wide * (0.32 - i * 0.07), _flat(GOLD.lerp(GROOVE, 0.15 + i * 0.2)))
		"nova":
			for i in 8:
				var q := Vector2.from_angle(TAU * i / 8.0)
				square(tip + way * wide * 1.0 + q * wide * 2.3, wide * 0.24, _flat(GOLD))
		"mark":
			star(tip + way * wide * 3.5, wide * 1.1, GOLD)


static func _dice(n: int) -> float:
	return fposmod(sin(n * 12.9898 + 1.0) * 43758.5453, 1.0)


## A slender head of light, sharp in front, drawn out behind.
func spear(tip: Vector2, way: Vector2) -> void:
	var side := way.orthogonal()
	for g: Array in [[1.0, _flat(GROOVE), 0.42], [1.0, _shape(GOLD), 0.0], [0.60, _flat(Color.WHITE), 0.0]]:
		var k: float = g[0]
		var more: float = g[2]
		var front := tip + way * wide * (2.55 * k + more * 1.6)
		var back := tip - way * wide * (1.5 * k + more)
		var l := tip + side * wide * (1.12 * k + more)
		var r := tip - side * wide * (1.12 * k + more)
		triangle([front, l, r], g[1], FAR)
		triangle([back, l, r], g[1], FAR)


## Four points, the sign of the title and of every panel.
func star(p: Vector2, radius: float, c: Color) -> void:
	for i in 4:
		var to := Vector2.from_angle(i * PI * 0.5) * radius
		var w := to.orthogonal() * 0.27
		triangle([p + to, p + w - to * 0.1, p - w - to * 0.1], _flat(c), FAR)
	gon(p, radius * 0.36, 4, _flat(c), 0.0)


func square(p: Vector2, half: float, c: Color) -> void:
	gon(p, half, 4, c, PI * 0.25)


## Two signs that lie on each other cannot be told apart: then the second is shown beside the first (apart), and a few small embers
## lead over to it. The hand draws it wherever it is: it is the stop between them that tells the reader.
func _link(a: Vector2, b: Vector2) -> void:
	for n in range(1, int(a.distance_to(b) / (wide * 1.1))):
		var p := a.move_toward(b, n * wide * 1.1)
		if p.distance_to(b) > wide * 1.2 and p.distance_to(a) > wide * 1.2:
			square(p, wide * 0.17, _flat(GOLD.darkened(0.25)))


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


## The parts moved and scaled so that they, with star and spear, lie in the middle of `room`. Returns them with the scale in "k".
static func laid(parts: Array, room: Rect2, width: float, most := INF) -> Array:
	var around := reach(parts, 1.0, 0.0)
	var k := minf(room.size.x / maxf(around.size.x, 0.01), room.size.y / maxf(around.size.y, 0.01))
	for i in 3:          # (the star, the spear and the line's width do not grow with the sign)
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
	var out := Rect2(all.position * k, all.size * k).grow(width * 0.6)
	if parts[0].role == "first":
		out = out.merge(Rect2(parts[0].points[0] * k, Vector2.ZERO).grow(width * 1.7))
	var last: Dictionary = parts[-1]
	var far: float = {"bolt": 5.2, "beam": 2.0, "mark": 4.2, "wall": 4.5}.get(last.form, 2.5)
	if last.role == "ending":
		var tip: Vector2 = last.points[-1] * k + _heading(last.points) * width * far
		out = out.merge(Rect2(tip, Vector2.ZERO).grow(width * (2.1 if last.form == "beam" else 0.4)))
		if last.form == "rune":
			out = out.merge(Rect2(last.points[-1] * k, Vector2.ZERO).grow_individual(width * 3.6, 0, width * 3.6, width * 3.4))
	elif last.form == "burst":
		out = out.merge(Rect2(last.points[-1] * k, Vector2.ZERO).grow(width * 2.8))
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
## swell: how wide it is at its beginning and at its end, of its width.
func stroke(points: PackedVector2Array, colour: Color, from := 0.0, width := 0.0, swell := Vector2.ONE) -> void:
	var whole := (width if width > 0.0 else wide) * 0.5
	var half := whole * minf(swell.x, swell.y)
	var p := PackedVector2Array()
	var way := PackedFloat32Array()
	var at := from
	for i in points.size():          # (only where the line bends, and never two points in one spot)
		if i > 0:
			at += points[i].distance_to(points[i - 1])
		if p.size() > 0 and i < points.size() - 1:
			var a := points[i] - p[-1]
			var b := points[i + 1] - points[i]
			if a.length() < half * 0.16 or absf(a.angle_to(b)) < 0.002 and (swell == Vector2.ONE or a.length() < whole * 3.0):
				continue
		if p.size() > 0 and points[i].distance_to(p[-1]) < half * 0.04:
			continue
		p.append(points[i])
		way.append(at)
	if p.size() < 2:
		return
	var all := maxf(at - from, 0.001)
	var halves := PackedFloat32Array()
	for w in way:
		halves.append(whole * lerpf(swell.x, swell.y, smoothstep(0.0, 1.0, (w - from) / all)))
	dot(p[0], halves[0], colour, way[0])
	var left := -1
	for i in p.size():
		half = halves[i]
		var out := half + _pad
		var to := (p[mini(i + 1, p.size() - 1)] - p[mini(i, p.size() - 2)]).normalized()
		var was := (p[maxi(i, 1)] - p[maxi(i, 1) - 1]).normalized()
		var turn := was.angle_to(to)
		if absf(turn) > deg_to_rad(128.0):          # (a hairpin)
			left = _pair(p[i], was.orthogonal() * out, half, colour, way[i], left)
			dot(p[i], half, colour, way[i])
			left = _pair(p[i], to.orthogonal() * out, half, colour, way[i], -1)
		else:
			var side := (was + to).normalized().orthogonal()
			left = _pair(p[i], side * out / cos(turn * 0.5), half, colour, way[i], left)
	dot(p[-1], halves[-1], colour, way[-1])


## Two corners across the line, joined to the two before them.
func _pair(p: Vector2, side: Vector2, half: float, colour: Color, at: float, before: int) -> int:
	var n := _v.size()
	_corner(p + side, colour, _pad, -half * 2.0 - _pad, FAR, at)
	_corner(p - side, colour, -half * 2.0 - _pad, _pad, FAR, at)
	if before >= 0:
		_i.append_array([before, before + 1, n, n, before + 1, n + 1])
	return n


func dot(p: Vector2, radius: float, colour: Color, at := 0.0) -> void:
	gon(p, radius, 28, colour, 0.0, at)


## A disc (many sides), a diamond or a cell (4). radius: from its middle to its sides.
func gon(p: Vector2, radius: float, sides: int, colour: Color, turned := 0.0, at := FAR) -> void:
	var n := _v.size()
	_corner(p, colour, -radius, FAR, FAR, at)
	for i in sides:
		_corner(p + Vector2.from_angle(turned + TAU * i / sides) * (radius + _pad) / cos(PI / sides), colour, _pad, FAR, FAR, at)
		_i.append_array([n, n + 1 + i, n + 1 + (i + 1) % sides])


func ring(p: Vector2, radius: float, width: float, colour: Color, at := 0.0) -> void:
	var loop := PackedVector2Array()
	for k in 33:
		loop.append(p + Vector2.from_angle(TAU * k / 32.0) * radius)
	stroke(loop, colour, at, width)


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

## One light for each school, wherever it stands: the colour its spells have in battle (data/schools.json, data/vfx.json), the dark ones
## lifted until they shine on the night of the ground. A school that is not here gets its own colour, lifted.
const TONES := {
	"fire": "ff7d1f", "water": "3d78ff", "earth": "b98450", "air": "cdeee2", "ice": "4fdcfa", "lightning": "ffe62e",
	"telekinesis": "c765f7", "levitation": "d8c8ff", "metal": "9fb3c8", "psychic": "ff6fd2", "shadow": "7a68c4", "necromancy": "5cf58a",
	"life": "55e83c", "blood": "ec2340", "arcane": "c3ccff", "time": "e0a04a", "blades": "efe58c", "gravity": "7d4df0",
	"space": "33f0cc", "alchemy": "e0a030", "size": "ff9a5c", "illusion": "b596ff", "sound": "8ff5e6", "nature": "58c25c",
	"light": "fff3a6", "animation": "d98a58", "beasts": "c8662f", "chaos": "ff2bb0"}


## [first sign, second sign, ending].
static func colours(subject: String, payload: String) -> Array:
	return [tone_of(subject), tone_of(payload), GLEAM]


static func tone_of(school: String) -> Color:
	if TONES.has(school):
		return Color(TONES[school])
	var c: Color = Caster.school_color(school) if school != "" else GLEAM
	return Color.from_hsv(c.h, c.s, maxf(c.v, 0.85))
