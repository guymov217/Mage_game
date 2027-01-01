extends RefCounted
## The sign painter's hand: which paints the spellbook has, and how he puts a spell on a page. His model is the market's hanging sign
## (relic_models.gd, _sign): a field of cloth in a brass frame, short cream lines at its head and foot, and on it ONE bold emblem cut from
## board. A spell is such an emblem: the first sign cream, like the bell; the second in its own school's paint; the ending a brass arrow,
## as on a signpost; a brass nail where the wand begins.
##   field(parts, subject, payload, w, h)     the whole panel as a Relief, parts as Line.parts gives them
##   cloth(school), paint(school)             a school's dyed cloth and its paint: one hue each, wherever it stands
const Relief := preload("res://scripts/ordan/book/book_relief.gd")
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")
const CREAM := Color("ffe9b8")
const TRIM := Color("f0c788")                      # (the sign's GOLD and BRASS: both are paint)
const FRAME := Color("c49156")
const DARK := Color("473742")
const ARROW := Color("f2b13c")
const NAIL := Color("ffcf5e")
const INK := Color("35202c")
const PLUM := Color("6b2a48")
## [cloth, paint]
const SCHOOLS := {
	"fire": ["8f3a28", "f59a58"], "water": ["274f7e", "8cc4f0"], "earth": ["5d4030", "dca878"], "air": ["3c6a66", "bfe6d4"],
	"ice": ["21627a", "a4e6f2"], "lightning": ["846820", "f8ec94"], "telekinesis": ["6a3480", "dca4f2"], "levitation": ["5a5080", "d8ccf4"],
	"metal": ["46566a", "b9c9da"], "psychic": ["84305f", "f6a2cc"], "shadow": ["34303f", "a79fc0"], "necromancy": ["22594a", "8fe4ae"],
	"life": ["33632f", "a6e08a"], "blood": ["741f32", "ee6a68"], "arcane": ["3a3f66", "c9cef2"], "time": ["6e4e26", "f0cf8c"],
	"blades": ["5c5638", "e4dca0"], "gravity": ["43286a", "b498ec"], "space": ["1c5e58", "86e6cc"], "alchemy": ["7a4c1c", "eeb95c"],
	"size": ["86452c", "f4ae80"], "illusion": ["54407e", "ccb2f4"], "sound": ["1f6262", "9ceade"], "nature": ["3d5c2e", "b4d886"],
	"light": ["5e5a4a", "fff4cc"], "animation": ["764530", "eab088"], "beasts": ["6a3722", "e2a276"], "chaos": ["7c1f5c", "f88cc8"]}


static func cloth(school: String) -> Color:
	var c := Color(SCHOOLS[school][0]) if SCHOOLS.has(school) else PLUM
	return Color.from_hsv(c.h, c.s * 0.84, c.v)          # (dyed by hand and hung in the sun)


static func paint(school: String) -> Color:
	return Color(SCHOOLS[school][1]) if SCHOOLS.has(school) else CREAM


static func tones(payload: String) -> Dictionary:
	return {"first": CREAM, "second": paint(payload), "ending": ARROW}


## The frame and the cloth in it. Level 1: the cloth, 2: what is nailed round it.
static func panel(w: int, h: int, dye: Color, small := false) -> Relief:
	var r := Relief.new(w, h)
	r.rect(0, 0, w, h, 2, FRAME, 0.07, Vector2i(9, 2))
	r.rect(2, 2, w - 4, h - 4, 1, dye, 0.06, Vector2i(3, 5))
	if small:
		return r
	var inset := maxi(6, w / 14)
	for y in [6, h - 8]:
		r.rect(inset, y, w - inset * 2, 2, 2, TRIM, 0.05)
	for x in [1, w - 5]:
		for y in [1, h - 5]:
			r.rect(x, y, 4, 4, 3, TRIM, 0.03)
	return r


## The emblem of a spell (or of the part of it that lies on this leaf), its points already in the relief's cells. wide: of the stroke.
## opts: start, end (both on), big: cells high.
static func emblem(r: Relief, parts: Array, tone: Dictionary, wide: float, opts := {}) -> void:
	var up: int = opts.get("high", 5)
	for i in range(parts.size() - 1, -1, -1):
		var part: Dictionary = parts[i]
		var c: Color = tone[part.role]
		var points: PackedVector2Array = part.points
		if part.role == "ending":          # (a slimmer bar nailed over the sign: where it runs along it, one sees both)
			continue
		r.stroke(points, wide, up + (1 if part.role == "first" else 0), c, 0.035, c.darkened(0.16))
	if parts.is_empty():
		return
	var last: Dictionary = parts[-1]
	if opts.get("end", true):
		if last.role == "ending":
			var c: Color = tone.ending
			r.stroke(last.points, maxf(wide * 0.74, 3.0), up + 2, c, 0.035, c.darkened(0.2))
			var way: Vector2 = Ink._heading(last.points)
			var base: Vector2 = last.points[-1] - way * wide * 0.3
			var tip := base + way * wide * 2.4
			var out := way.orthogonal() * wide * 1.35
			r.triangle(tip, base + out, base - out, up + 1, c.darkened(0.2))
			var k := 1.0 - 2.6 / wide
			var mid := (tip + base * 2.0) / 3.0
			r.triangle(mid + (tip - mid) * k, mid + (base + out - mid) * k, mid + (base - out - mid) * k, up + 2, c)
			if last.form == "beam" and opts.get("hold", true):
				_hourglass(r, last.points[-1] + way * wide * 3.6, wide, up, c)
		elif last.form == "":          # (a Burst: let go here; the target's rings)
			r.disc(last.points[-1], wide * 1.75, up, ARROW.darkened(0.16), 0.04, wide * 1.05)
			r.disc(last.points[-1], wide * 1.75 - 1.0, up + 1, ARROW, 0.04, wide * 1.05 + 1.0)
	if opts.get("start", true):
		_nail(r, parts[0].points[0], wide * 0.74, up + 3)


static func _nail(r: Relief, at: Vector2, radius: float, level: int) -> void:
	r.disc(at, radius + 1.5, level - 1, DARK, 0.04)
	r.disc(at, radius, level, NAIL.darkened(0.22), 0.04)
	r.disc(at, radius * 0.74, level + 1, NAIL, 0.03)
	r.disc(at - Vector2(0.2, 0.2) * radius, radius * 0.30, level + 2, NAIL.lightened(0.45), 0.0)


static func _hourglass(r: Relief, at: Vector2, wide: float, up: int, c: Color) -> void:
	var a := Vector2(wide * 0.78, 0)
	var b := Vector2(0, wide * 1.05)
	r.triangle(at - b * 0.12, at + b - a, at + b + a, up, CREAM)
	r.triangle(at + b * 0.12, at - b - a, at - b + a, up, CREAM)
	for s: float in [-1.0, 1.0]:
		r.stroke(PackedVector2Array([at + b * s - a * 1.05, at + b * s + a * 1.05]), wide * 0.36, up + 1, c, 0.03)


## Two signs as they lie in a room of the relief (x right, y down, in cells).
static func laid(parts: Array, room: Rect2, wide: float, most := INF) -> Array:
	return Ink.laid(parts, room, wide * 1.12, most)
