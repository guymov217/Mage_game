extends RefCounted
## The sign painter's hand: which paints the spellbook has, and how he puts a spell on cloth. His model is the market's hanging sign
## (relic_models.gd, _sign): a field of cloth in a brass frame and on it ONE bold emblem cut from board. He knows nothing of pages,
## leaves, hands or wizards: whoever has a book asks for a relief and lays it where he wants.
##   cloths(subject, payload, form, backwards) -> Array     what a spell is made of: one cloth for each sign, left is first. Each is
##        {school, symbol, first: bool, last: bool, form: the ending's id ("" if it does not end here), backwards, key: String}
##   cut(all, size, which, dims) -> Relief                  the cloths with their signs, cut from cells
##        size: "page" (246 x 150 cells, two cloths side by side), "list" (110 x 64), "ribbon" (74 x 30), "hand" (130 x 126, one cloth)
##        which: -1 all of `all` side by side; 0 or 1: only that one (the leaves of the hand's book). Always hand over ALL cloths
##        of the spell: a sign's size depends on the other one.        dims: another size in cells (Vector2i.ZERO: the usual one)
##        opts: {"ending": false}   without the ending (ribbons seen from afar)
##   Relief.pieces(): which pieces it has; Relief.mesh(origin, piece): BASE the cloth with its frame and the signs' dark seats, then
##        SIGN_A, SIGN_B, ENDING as things of their own, lying in their seats at the same origin (-1: all in one mesh, without seats)
##   spell_cloth.gd                                         a Node3D that does all this and lets the signs stand up in the order of the hand
##   cloth(school), paint(school)                           a school's dyed cloth and its paint: one hue each, wherever it stands
const BASE := 0
const SIGN_A := 1
const SIGN_B := 2
const ENDING := 3
const SIZES := {"page": Vector2i(246, 150), "list": Vector2i(110, 64), "ribbon": Vector2i(74, 30), "hand": Vector2i(130, 126)}
const Relief := preload("res://scripts/ordan/book/book_relief.gd")
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")
const CREAM := Color("ffedc4")
const TRIM := Color("f0c788")                      # (the sign's GOLD and BRASS: both are paint)
const FRAME := Color("c49156")
const DARK := Color("473742")
const ARROW := Color("f2b13c")
const NAIL := Color("ffcf5e")
const INK := Color("35202c")
const PLUM := Color("6b2a48")
## [cloth, paint]
const SCHOOLS := {
	"fire": ["85362a", "f7a060"], "water": ["274f7e", "8cc4f0"], "earth": ["5d4030", "dca878"], "air": ["3c6a66", "bfe6d4"],
	"ice": ["21627a", "a4e6f2"], "lightning": ["6e5418", "f8ec94"], "telekinesis": ["6a3480", "dca4f2"], "levitation": ["5a5080", "d8ccf4"],
	"metal": ["46566a", "b9c9da"], "psychic": ["84305f", "f6a2cc"], "shadow": ["34303f", "a79fc0"], "necromancy": ["22594a", "8fe4ae"],
	"life": ["33632f", "a6e08a"], "blood": ["741f32", "ee6a68"], "arcane": ["3a3f66", "c9cef2"], "time": ["5e3f22", "f0cf8c"],
	"blades": ["5c5638", "e4dca0"], "gravity": ["43286a", "b498ec"], "space": ["1c5e58", "86e6cc"], "alchemy": ["6a4018", "eeb95c"],
	"size": ["86452c", "f4ae80"], "illusion": ["54407e", "ccb2f4"], "sound": ["1f6262", "9ceade"], "nature": ["3d5c2e", "b4d886"],
	"light": ["4c4840", "fff4cc"], "animation": ["764530", "eab088"], "beasts": ["6a3722", "e2a276"], "chaos": ["7c1f5c", "f88cc8"]}


static func cloth(school: String) -> Color:
	var c := Color(SCHOOLS[school][0]) if SCHOOLS.has(school) else PLUM
	return Color.from_hsv(c.h, c.s * 0.84, c.v)          # (dyed by hand and hung in the sun)


static func paint(school: String) -> Color:
	return Color(SCHOOLS[school][1]) if SCHOOLS.has(school) else CREAM


static func tones(payload: String) -> Dictionary:
	return {"first": CREAM, "second": paint(payload), "ending": ARROW}



static func cloths(subject: String, payload: String, form: String, backwards := false) -> Array:
	var out := []
	for id: String in [subject, payload]:
		if id != "" and String(Grammar.school(id).get("symbol", "")) != "":
			out.append({"school": id, "symbol": String(Grammar.school(id).symbol), "first": out.is_empty(), "last": false, "form": "",
				"backwards": backwards and out.is_empty(), "key": ""})
	if not out.is_empty():
		out[-1].last = true
		out[-1].form = form
	for c: Dictionary in out:
		c.key = "%s %s %s %s" % [c.school, c.form, c.first, c.backwards]
	return out


## (the names stand; the drawing of the plan follows)
static func cut(all: Array, size: String, which := -1, dims := Vector2i.ZERO, _opts := {}) -> Relief:
	var d: Vector2i = SIZES[size] if dims == Vector2i.ZERO else dims
	var some := all if which < 0 else [all[which]]
	var r := Relief.new(d.x, d.y)
	for i in some.size():
		var x := d.x * i / some.size()
		var w := d.x / some.size()
		var c: Dictionary = some[i]
		r.rect(x, 0, w, d.y, 2, FRAME, 0.07, Vector2i(9, 2))
		r.rect(x + 2, 2, w - 4, d.y - 4, 1, cloth(c.school), 0.05, Vector2i(3, 5))
		var parts := Line.parts(c.school, "", c.form if c.last else "", c.backwards)
		if not c.last:
			parts = [parts[0].merged({"lone": false}, true)]
		var pen_ := pen(parts, d.y * 0.09)
		emblem(r, laid(parts, Rect2(x + 6, 6, w - 12, d.y - 12), pen_), tones(""), pen_, {"start": c.first, "end": c.last})
	return r


## The frame and the cloth in it. Level 1: the cloth, 2: what is nailed round it.
static func panel(w: int, h: int, dye: Color, small := false) -> Relief:
	var r := Relief.new(w, h)
	r.rect(0, 0, w, h, 2, FRAME, 0.07, Vector2i(9, 2))
	r.rect(2, 2, w - 4, h - 4, 1, dye, 0.06, Vector2i(3, 5))
	if small or h < 110:          # (a low field keeps its room for the emblem)
		return r
	var inset := maxi(6, w / 14)
	for y in [6, h - 8]:
		r.rect(inset, y, w - inset * 2, 2, 2, TRIM, 0.05)
	for x in [1, w - 5]:
		for y in [1, h - 5]:
			r.rect(x, y, 4, 4, 3, TRIM, 0.03)
	return r


## The emblem of a spell (or of the part of it that lies on this leaf), its points already in the relief's cells (laid). wide: of the
## stroke. Boards lie on boards in the order of the hand: what is drawn later lies higher, every board on its own dark under-edge, so
## that one sees at a crossing which goes over which. opts: start, end (both on), high: cells of the first board, step: of each next.
static func emblem(r: Relief, parts: Array, tone: Dictionary, wide: float, opts := {}) -> void:
	if parts.is_empty():
		return
	var up: int = opts.get("high", 5)
	var step: int = opts.get("step", 4)
	var rim := maxf(1.0, wide * 0.14)
	var from := 0.0
	for i in parts.size():
		var part: Dictionary = parts[i]
		var points: PackedVector2Array = part.points
		var c: Color = tone[part.role]
		var level := up + i * step
		r.stroke(points, wide + rim * 2.0, level - 1, EDGE, 0.03, from)
		r.stroke(points, wide, level, c, 0.035, from)
		from += Ink.long(points)
	var last: Dictionary = parts[-1]
	var top := up + (parts.size() - 1) * step
	r.now = from
	if opts.get("end", true) and last.role == "ending":
		var way: Vector2 = Ink._heading(last.points)
		var tip := _arrow(r, last.points[-1], way, wide, rim, top, tone.ending)
		match last.form:          # (each ending has its own thing at its tip)
			"beam": _hourglass(r, tip + way * wide * 1.45, wide * 0.88, rim, top, tone.ending)
			"wall": _palisade(r, tip + way * wide * 0.95, wide * 0.86, rim, top, tone.ending)
			"rune": _seal(r, tip + way * wide * 1.3, wide * 0.86, rim, top, tone.ending)
	elif opts.get("end", true) and last.form == "":          # (a Burst: let go here; the target's rings)
		r.disc(last.points[-1], wide * 1.7 + rim, top + step - 1, EDGE, 0.03, wide * 1.0 - rim)
		r.disc(last.points[-1], wide * 1.7, top + step, ARROW, 0.04, wide * 1.0)
	r.now = 0.0
	if opts.get("start", true):
		_nail(r, parts[0].points[0], wide * 0.64, up + 2)
	r.now = -1.0


const EDGE := Color("34182a")
const HEAD_LONG := 2.0
const HEAD_WIDE := 1.25
## How far beyond the line's end the ending's own thing reaches, and how far to its sides (in strokes).
const REACH := {"beam": [4.5, 1.15], "wall": [3.5, 2.0], "rune": [4.2, 1.2]}
## Signs whose strokes run close beside each other are sawn slimmer, so that the cloth is seen between them.
const SLIM := {"air": 0.62, "psychic": 0.66, "lightning": 0.82, "light": 0.85, "ice": 0.9, "time": 0.85, "shadow": 0.9}


static func _arrow(r: Relief, at: Vector2, way: Vector2, wide: float, rim: float, level: int, c: Color) -> Vector2:
	var tip := at + way * wide * HEAD_LONG
	var out := way.orthogonal() * wide * HEAD_WIDE
	var base := at - way * wide * 0.2
	r.triangle(tip + way * rim * 2.4, base + out + (out.normalized() * 1.8 - way) * rim, base - out - (out.normalized() * 1.8 + way) * rim, level - 1, EDGE, 0.03)
	r.triangle(tip, base + out, base - out, level, c)
	return tip


static func _nail(r: Relief, at: Vector2, radius: float, level: int) -> void:
	r.disc(at, radius + 1.0, level - 1, EDGE, 0.03)
	r.disc(at, radius, level, NAIL.darkened(0.16), 0.04)
	r.disc(at, radius * 0.72, level + 1, NAIL, 0.03)
	r.disc(at - Vector2(0.2, 0.2) * radius, radius * 0.28, level + 2, NAIL.lightened(0.45), 0.0)


## A Ray: stay here and keep holding.
static func _hourglass(r: Relief, at: Vector2, wide: float, rim: float, up: int, c: Color) -> void:
	var a := Vector2(wide * 0.95, 0)
	var b := Vector2(0, wide * 1.15)
	for under: bool in [true, false]:
		var g := rim if under else 0.0
		var k := 1.0 + g * 2.0 / wide
		var tone := EDGE if under else CREAM
		var z := up - int(under)
		r.triangle(at - b * 0.14 - Vector2(0, g * 2.0), at + b - a * k, at + b + a * k, z, tone, 0.03)
		r.triangle(at + b * 0.14 + Vector2(0, g * 2.0), at - b - a * k, at - b + a * k, z, tone, 0.03)
		for s: float in [-1.0, 1.0]:
			r.rect(roundi(at.x - a.x * 1.1 - g), roundi(at.y + b.y * s - wide * 0.22 - g), roundi(a.x * 2.2 + g * 2.0), roundi(wide * 0.44 + g * 2.0), z + 1 - int(under), EDGE if under else c, 0.03)


## A Wall: a few stakes stand up at its end.
static func _palisade(r: Relief, at: Vector2, wide: float, rim: float, up: int, c: Color) -> void:
	var a := wide * 0.62
	var b := wide * 2.0
	r.rect(roundi(at.x - a - rim), roundi(at.y - b - rim), roundi((a + rim) * 2.0), roundi((b + rim) * 2.0), up - 1, EDGE, 0.03)
	var rows := 5
	for k in rows:          # (bricks, course by course)
		var y0 := roundi(at.y - b + b * 2.0 * k / rows)
		var y1 := roundi(at.y - b + b * 2.0 * (k + 1) / rows)
		r.rect(roundi(at.x - a), y0, roundi(a * 2.0), maxi(1, y1 - y0 - (1 if wide > 5.0 else 0)), up, c if k % 2 == 0 or wide > 5.0 else c.darkened(0.3), 0.05)


## A Rune: the mark it leaves on the floor.
static func _seal(r: Relief, at: Vector2, wide: float, rim: float, up: int, c: Color) -> void:
	r.diamond(at, wide * 1.35 + rim * 1.4, up - 1, EDGE, 0.03)
	r.diamond(at, wide * 1.35, up, c)
	r.diamond(at, wide * 0.55, up - 1, EDGE, 0.03)


## The parts moved and scaled so that all that is cut of them fills the middle of `room` (x right, y down, in cells). An ending that
## would run along the sign it leaves lies beside it, so that both are seen.
static func laid(parts: Array, room: Rect2, wide: float, most := INF) -> Array:
	if parts.is_empty():
		return []
	var lo := 1.0
	var hi := minf(most, 600.0)
	for i in 14:
		var k := (lo + hi) * 0.5
		var box := reach(beside(Ink.moved(parts, k, Vector2.ZERO), wide), wide)
		if box.size.x > room.size.x or box.size.y > room.size.y:
			hi = k
		else:
			lo = k
	var there := beside(Ink.moved(parts, lo, Vector2.ZERO), wide)
	return Ink.moved(there, 1.0, room.get_center() - reach(there, wide).get_center())


static func pen(parts: Array, wide: float) -> float:
	var k := 1.0
	for part: Dictionary in parts:
		k = minf(k, SLIM.get(part.school, 1.0))
	return maxf(wide * k, 3.2)


## In the hand there is little room and the distance is long: a straight ending is cut short there (its direction stays), and the sign
## before it grows.
static func cut_short(parts: Array) -> Array:
	if parts.size() < 2 or parts[-1].role != "ending":
		return parts
	var p: PackedVector2Array = parts[-1].points
	if p[0].distance_to(p[-1]) < Ink.long(p) * 0.98:
		return parts
	var box := Line.bounds(Line.whole(parts.slice(0, -1)))
	var long := p[0].distance_to(p[-1])
	var most := maxf(box.size.x, box.size.y) * 0.34
	if long <= most:
		return parts
	var last: Dictionary = parts[-1].duplicate()
	last.points = PackedVector2Array([p[0], p[0].move_toward(p[-1], most)])
	return parts.slice(0, -1) + [last]


static func beside(parts: Array, wide: float) -> Array:
	if parts.size() < 2 or parts[-1].role != "ending":
		return parts
	var tail: PackedVector2Array = parts[-1].points
	var all := Line.whole(parts.slice(0, -1))
	var along := 0
	var n := 0
	for p in tail:
		if p.distance_to(tail[0]) < wide * 1.5:
			continue
		n += 1
		for q in all:
			if p.distance_squared_to(q) < wide * wide * 0.5:
				along += 1
				break
	if n == 0 or along < n * 0.5:
		return parts
	var way := (tail[-1] - tail[0]).normalized()
	var out := way.orthogonal()
	if out.dot(Line.bounds(all).get_center() - tail[0]) > 0.0:
		out = -out
	return parts.slice(0, -1) + Ink.moved([parts[-1]], 1.0, out * wide * 1.3)


static func reach(parts: Array, wide: float) -> Rect2:
	var box := Line.bounds(Line.whole(parts)).grow(wide * 0.64)
	box = box.expand(parts[0].points[0] - Vector2.ONE * wide * 0.8).expand(parts[0].points[0] + Vector2.ONE * wide * 0.8)
	var last: Dictionary = parts[-1]
	if last.role == "ending":
		var way: Vector2 = Ink._heading(last.points)
		var far: Array = REACH.get(last.form, [HEAD_LONG + 0.3, HEAD_WIDE + 0.25])
		for s: float in [-1.0, 1.0]:
			box = box.expand(last.points[-1] + way * wide * far[0] + way.orthogonal() * s * wide * far[1])
			box = box.expand(last.points[-1] + way.orthogonal() * s * wide * (HEAD_WIDE + 0.25))
	elif last.form == "" and last.get("lone", true):
		box = box.merge(Rect2(last.points[-1], Vector2.ZERO).grow(wide * 1.9))
	return box
