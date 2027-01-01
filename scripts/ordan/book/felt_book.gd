extends RefCounted
## The spellbook's recipes, in fine cells (felt.gd): a soft thick book bound in the cloth of its wizard's own robe, trimmed as his
## sleeves are, its leaves of creamy felt, a spell's line cut out of dyed felt and sewn on. tools/bake_felt_book.gd makes the meshes
## of art/book/felt_*.res from the parts that never change; symbols and ribbons are made when a page is opened.
const Felt := preload("res://scripts/ordan/book/felt.gd")
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const Ink := preload("res://scripts/ordan/book/ink_line.gd")
const CELL := 0.005                                # metres, before the hand's zoom
const COVER := Vector2i(85, 112)                   # one board, from the spine's middle out, and its height
const LEAF := Rect2i(2, -46, 72, 92)
const HEM := 1.15                                  # how far the darker backing looks out under a cut piece, in cells
const PAGE := 14                                   # the open page's height over the back of the cover
const PAGE_TONE := Color("ecdcb6")
const PAGE_DARK := Color("c9ac7c")
const THREAD := Color("f4e6c4")
const BRASS := Color("dca53c")
const BRASS_DARK := Color("7c5220")
const BRICK := Color("a9322c")                     # the red of the market's target board


static func _wobble(a: int, b := 0) -> float:
	return fposmod(sin(a * 12.9898 + b * 78.233) * 43758.5453, 1.0)


## How deep a point lies inside a slab with round corners; only the outer corners (x to the right) are round.
static func _inside(x: float, y: float, r: Rect2, round_by: float) -> float:
	var dx := r.end.x - x
	var dy := minf(y - r.position.y, r.end.y - y)
	if dx < round_by and dy < round_by:
		return round_by - Vector2(round_by - dx, round_by - dy).length()
	return minf(dx, dy)


## One board with its leaves, x away from the spine; side -1: the left one.
static func half(side: int) -> Felt:
	var f := Felt.new()
	var put := func(x: int, y: int, z: int, c: Color) -> void:
		f.put(Vector3i(x if side > 0 else -1 - x, y, z), c)
	var board := Rect2(0, -COVER.y / 2.0, COVER.x, COVER.y)
	for x in COVER.x:
		for y in range(-COVER.y / 2, COVER.y / 2):
			var d := _inside(x + 0.5, y + 0.5, board, 13.0)
			if d <= 0.0:
				continue
			# (A padded board: round at its rim; the trim is a band laid round it with a cut, not a straight, inner edge.)
			var jag := 1.6 * absf(fposmod((x + y * (1.0 if absf(y) < 44 else 0.0)) / 3.0, 2.0) - 1.0)
			var band := d < 3.4 + jag
			var low := 0 if d > 3.0 else (1 if d > 1.2 else 2)
			var high := 4 if d > 1.2 else 3
			if band and d > 1.2:
				high = 5
				low = maxi(0, low - 1) if d > 1.2 else low
			for z in range(low, high + 1):
				put.call(x, y, z, Felt.of(0.96 + 0.08 * _wobble(x / 3, y / 3), Felt.TRIM if band else Felt.ROBE))
	_emblem(put)
	# The leaves: soft sheets, each a little in or out of the next, sunk towards the spine.
	for x in range(LEAF.position.x - 2, LEAF.end.x):
		var rise := 9.0 * smoothstep(-6.0, 12.0, float(x)) - 1.0 * smoothstep(40.0, 72.0, float(x))
		for y in range(LEAF.position.y, LEAF.end.y):
			var d := _inside(x + 0.5, y + 0.5, Rect2(LEAF), 7.0)
			if d <= 0.0:
				continue
			var top := 5 + int(roundf(rise)) - (1 if d < 1.3 else 0)
			for z in range(5, top):
				var sheet := (z - 5) / 2
				var back: float = 0.0 if z >= top - 2 else [1.0, 0.0, 1.6, 0.4, 1.2][sheet % 5]
				if d <= back:
					continue
				var tone := PAGE_TONE
				if d < 2.6 and z < top - 1:          # (the cut edge: sheet by sheet)
					tone = PAGE_TONE if sheet % 2 == 0 else PAGE_DARK
				var k := 0.985 + 0.03 * _wobble(x / 4, y / 4)
				put.call(x, y, z, Color(tone.r * k, tone.g * k, tone.b * k))
	# A tongue of his sash's cloth with a brass button: what keeps it shut.
	if side > 0:
		for x in range(76, 98):
			for y in range(-7, 7):
				var d := _inside(x + 0.5, y + 0.5, Rect2(76, -7, 22, 14), 6.0)
				if d > 0.0:
					for z in range(2, 7 if d > 1.2 else 6):
						put.call(x, y, z, Felt.of(1.15, Felt.LINING))
		_button(func(q: Vector3i, c: Color) -> void: f.put(q, c), Vector2(90.5, 0), 4.4, 6)
	return f


## On the back of each board: a star in the trim's colour, as the market's floor has one.
static func _emblem(put: Callable) -> void:
	for x in range(12, 68):
		for y in range(-28, 28):
			var p := Vector2(x + 0.5 - 40.0, y + 0.5).abs()
			var long := p.x * 0.27 + p.y < 7.0 or p.y * 0.27 + p.x < 7.0
			var turned := (p.rotated(PI * 0.25)).abs()
			var short := turned.x * 0.36 + turned.y < 5.6 or turned.y * 0.36 + turned.x < 5.6
			if long or short:
				put.call(x, y, -1, Felt.of(1.5, Felt.TRIM))


## The roll that holds the boards, with two bands like the one on his hat.
static func spine() -> Felt:
	var f := Felt.new()
	for y in range(-COVER.y / 2 + 1, COVER.y / 2 - 1):
		var band := absi(y) in [32, 33, 34, 35, 36]
		for x in range(-7, 7):
			for z in range(-4, 5):
				var r := Vector2((x + 0.5) / 1.15, z + 0.5 - 1.5).length()
				var end := COVER.y / 2 - 1 - absi(y)
				if r < (5.6 if band else 5.0) - maxf(0.0, 2.0 - end):
					f.put(Vector3i(x, y, z), Felt.of(1.35 if band else 0.9, Felt.TRIM if band else Felt.ROBE))
	return f


## One loose leaf, for turning.
static func leaf() -> Felt:
	var f := Felt.new()
	for x in LEAF.size.x:
		for y in range(LEAF.position.y, LEAF.end.y):
			if _inside(x + 0.5, y + 0.5, Rect2(0, LEAF.position.y, LEAF.size.x, LEAF.size.y), 7.0) > 0.0:
				for z in 2:
					f.put(Vector3i(x, y, z), PAGE_TONE)
	return f


# ------------------------------------------------------------------------------------------------ what is sewn on

## A round button sewn on with a cross of thread. tones: its back, its rim, its middle, the thread.
static func _button(put: Callable, at: Vector2, radius: float, z: int, tones := [BRASS_DARK, BRASS.lightened(0.18), BRASS, Color("6a3b20")]) -> void:
	for x in range(floori(at.x - radius - 1), ceili(at.x + radius + 1)):
		for y in range(floori(at.y - radius - 1), ceili(at.y + radius + 1)):
			var p := Vector2(x + 0.5, y + 0.5) - at
			var r := p.length()
			if r > radius:
				continue
			put.call(Vector3i(x, y, z), tones[0])
			if r < radius - 0.5:
				put.call(Vector3i(x, y, z + 1), tones[1] if r > radius - 2.2 else tones[2])
			if r < radius - 0.9 and r > radius - 2.2:
				put.call(Vector3i(x, y, z + 2), tones[1])
			if r < radius * 0.48 and (absf(p.x) < 0.8 or absf(p.y) < 0.8):
				put.call(Vector3i(x, y, z + 2), tones[3])


## What is cut out of felt is given by its edge: {"cells", "corners"}: place -> [how far outside the edge (inside: under 0), the way
## along its line, which way is out].
static func _strip(points: PackedVector2Array, half: float) -> Dictionary:
	return {"cells": _along(points, half, 0.5), "corners": _along(points, half, 0.0)}


static func _along(points: PackedVector2Array, half: float, off: float) -> Dictionary:
	var out := {}
	var way := 0.0
	var reach := half + HEM + 0.8
	for i in range(1, points.size()):
		var a := points[i - 1]
		var b := points[i]
		var step := b - a
		var long := step.length()
		if long < 0.0001:
			continue
		for x in range(floori(minf(a.x, b.x) - reach), ceili(maxf(a.x, b.x) + reach) + 1):
			for y in range(floori(minf(a.y, b.y) - reach), ceili(maxf(a.y, b.y) + reach) + 1):
				var p := Vector2(x + off, y + off) - a
				var u := clampf(p.dot(step) / (long * long), 0.0, 1.0)
				var d := (p - step * u).length()
				var q := Vector2i(x, y)
				if d <= reach and (not out.has(q) or out[q][0] > d - half):
					out[q] = [d - half, way + u * long, (p - step * u).normalized()]
		way += long
	return out


static func _patch(shape: PackedVector2Array) -> Dictionary:
	var out := {}
	var closed := shape.duplicate()
	closed.append(shape[0])
	for what: Array in [["cells", 0.5], ["corners", 0.0]]:
		var some := _along(closed, 0.0, what[1])
		var box := Line.bounds(shape)
		for x in range(floori(box.position.x), ceili(box.end.x) + 1):
			for y in range(floori(box.position.y), ceili(box.end.y) + 1):
				var q := Vector2i(x, y)
				if Geometry2D.is_point_in_polygon(Vector2(x + what[1], y + what[1]), shape):
					some[q] = [-some[q][0], 0.0, -some[q][2]] if some.has(q) else [-9.0, 0.0, Vector2.ZERO]
		out[what[0]] = some
	return out


## A spell's line: each part a strip of dyed felt on a darker backing, sewn down its middle; the first lies on top. parts: as
## Ink.laid gives them, in cells, y down. opts: button (where one starts), end (arrow, ring or hourglass).
static func applique(parts: Array, hues: Array, pen: float, opts := {}) -> Felt:
	var f := Felt.new()
	var high := {}
	for i in range(parts.size() - 1, -1, -1):
		var part: Dictionary = parts[i]
		var tone: Color = hues[["first", "second", "ending"].find(part.role)]
		var points := PackedVector2Array()
		for p: Vector2 in part.points:
			points.append(Vector2(p.x, -p.y))
		if part.form == "wall":          # (the sweep is the wall one raises: a low battlement)
			var step := (points[-1] - points[0]).normalized()
			var far := points[0].distance_to(points[-1])
			var n := maxi(2, roundi((far - pen) / (pen * 1.5)))
			for m in n:
				var c := points[0] + step * (pen * 0.75 + (far - pen * 1.0) * m / (n - 1.0) * 0.86) + Vector2(0, pen * 0.72)
				_cut(f, high, _patch(PackedVector2Array([c + Vector2(-0.42, -0.5) * pen, c + Vector2(-0.42, 0.42) * pen, c + Vector2(0.42, 0.42) * pen,
					c + Vector2(0.42, -0.5) * pen])), tone, false)
		_cut(f, high, _strip(points, pen * 0.5), tone, true)
		if opts.get("end", true) and i == parts.size() - 1:
			if part.role == "ending":
				var way := _heading(points)
				var side := way.orthogonal() * pen * 1.22
				var foot := points[-1] - way * pen * 0.15
				_cut(f, high, _patch(PackedVector2Array([foot + way * pen * 2.0, foot + side, foot - side])), tone, false)
				if part.form == "beam":
					var c := points[-1] + way * pen * 3.35
					var w := Vector2(pen * 0.78, 0)
					var h := Vector2(0, pen * 1.02)
					var neck := Vector2(pen * 0.14, 0)
					_cut(f, high, _patch(PackedVector2Array([c + h - w, c + h + w, c + neck, c - h + w, c - h - w, c - neck])), THREAD.darkened(0.12), false)
					for up: float in [-1.0, 1.0]:
						_cut(f, high, _strip(PackedVector2Array([c + h * up - w * 1.1, c + h * up + w * 1.1]), pen * 0.20), BRASS, false)
			else:
				var hoop := PackedVector2Array()
				for k in 33:
					hoop.append(points[-1] + Vector2.from_angle(TAU * k / 32.0) * pen * 1.45)
				_cut(f, high, _strip(hoop, pen * 0.26), hues[2], false)
	if opts.get("button", true):
		var s: Vector2 = parts[0].points[0]
		var at := Vector2(roundf(s.x), roundf(-s.y))
		var top := 0
		for q: Vector2i in high:
			if Vector2(q).distance_to(at) < pen * 0.5:
				top = maxi(top, high[q])
		for q: Vector2i in high:          # (nothing of the cut edge shows through it)
			if Vector2(q).distance_to(at) < pen * 0.72:
				for z in top:
					f.put(Vector3i(q.x, q.y, z), BRASS_DARK)
		_button(func(q: Vector3i, c: Color) -> void: f.put(q, c), at, maxf(4.0, pen * 0.78), top,
			[BRICK.darkened(0.5), THREAD, BRICK, THREAD] if opts.get("red", false) else [BRASS_DARK, BRASS.lightened(0.18), BRASS, BRASS_DARK])
		for q: Vector2i in f.outline.keys():
			if Vector2(q).distance_to(at) < pen * 0.80 + 1.2:
				f.outline.erase(q)
	return f


static func _heading(points: PackedVector2Array) -> Vector2:
	var i := points.size() - 2
	while i > 0 and points[i].distance_to(points[-1]) < 3.0:
		i -= 1
	return (points[-1] - points[i]).normalized()


## Lay one piece down: its backing, two cells of felt and a third in its middle; over what lies there already it climbs. Dyed felt is
## sewn down with its own dark thread, a little inside its edge; his own cloth has the trim of his sleeves round it.
static func _cut(f: Felt, high: Dictionary, piece: Dictionary, tone: Color, sewn: bool, hem := HEM) -> void:
	var his := tone.a < 0.9
	var dark := Color(tone.r * 0.5, tone.g * 0.5, tone.b * 0.5, tone.a)
	var thread := Color(tone.r * 0.74, tone.g * 0.74, tone.b * 0.74, tone.a)
	var new := {}
	for q: Vector2i in piece.cells:
		var d: float = piece.cells[q][0]
		var from: int = high.get(q, 0)
		if d > hem or (d > 0.0 and from > 0):
			continue
		if from > 0:
			from = mini(from, 3) - 1
		if d > 0.0:
			f.put(Vector3i(q.x, q.y, 0), dark)
			new[q] = 1
			continue
		var top := from + (3 if d < -1.1 else 2)
		for z in range(from, top):
			f.put(Vector3i(q.x, q.y, z), tone if z > 0 else dark)
		for z in range(top, high.get(q, 0)):
			f.cells.erase(Vector3i(q.x, q.y, z))
		if his and d > -1.5:
			f.put(Vector3i(q.x, q.y, top - 1), Felt.of(1.25, Felt.TRIM))
		elif sewn and not his and absf(d + 1.7) < 0.5 and fposmod(piece.cells[q][1], 5.0) < 3.0:
			f.put(Vector3i(q.x, q.y, top - 1), thread)
		new[q] = top
	high.merge(new, true)
	for q: Vector2i in piece.corners:
		var d: float = piece.corners[q][0]
		if d > hem + 0.75:
			continue
		if d < -0.75:
			f.outline.erase(q)
			continue
		var to := 0.0 if absf(d) < absf(hem - d) else hem
		if absf(to - d) <= 0.75:
			f.outline[q] = piece.corners[q][2] * (to - d)


## A ribbon of dyed felt that hangs out of the left edge, x to the left of its root; its signs are sewn on in light felt.
static func ribbon(schools: Array, long: int, tall: int, tone: Color) -> Felt:
	var f := Felt.new()
	for x in long:
		for y in tall:
			var middle := absf(y + 0.5 - tall * 0.5)
			if x > long - 1 - 7.0 * (1.0 - middle / (tall * 0.5)) and x > long - 8:
				continue
			var hem := mini(y, tall - 1 - y)
			var c := tone.darkened(0.25) if hem < 2 else tone
			for z in 2:
				f.put(Vector3i(-1 - x, y - tall / 2, z), c)
	var signs := schools.filter(func(id: String) -> bool: return id != "").map(func(id: String) -> PackedVector2Array: return Line.sign_of(id))
	var size := tall - 7.5
	var laid := Felt.new()
	var high := {}
	for i in signs.size():
		var box := Line.bounds(signs[i])
		var k := size / maxf(box.size.y, box.size.x * 0.85)
		var c := Vector2(-long + 15.5 + 17.0 * i if signs.size() > 1 else -long * 0.5, 0.5)
		var points := PackedVector2Array()
		for p: Vector2 in signs[i]:
			var q := (p - box.get_center()) * k
			points.append(c + Vector2(q.x, -q.y))
		_cut(laid, high, _strip(points, 1.45), THREAD, false, 0.0)
	for q: Vector3i in laid.cells:
		if q.z < 2:
			f.put(q + Vector3i(0, 0, 2), THREAD)
	f.outline = laid.outline
	return f


## A needle standing on its point, a little aslant.
static func needle() -> Felt:
	var f := Felt.new()
	for k in 26:
		for x in 2:
			for y in 2:
				if k > 2 or x + y == 0:
					f.put(Vector3i(x + k / 4, y + k / 2, 1 + k), Color("f3ead2") if k % 9 < 6 else Color("b9b2a6"))
	return f


# ------------------------------------------------------------------------------------------------ dyes

## A school's dye. They are the cloths of this world (awnings, robes, carpets), one for each school, all far enough from the page.
const DYES := {
	"fire": "b76631", "water": "3b5d99", "earth": "634730", "air": "788b86", "ice": "3a8999", "lightning": "9f8228",
	"telekinesis": "844e9a", "levitation": "8375a1", "metal": "626a76", "psychic": "a14374", "shadow": "4d426b", "necromancy": "33765d",
	"life": "578538", "blood": "661a33", "arcane": "444868", "time": "8d6a3f", "blades": "746e4d", "gravity": "3a2d5a",
	"space": "246755", "alchemy": "9e6c2a", "size": "9e5f3f", "illusion": "7865a3", "sound": "3a7d73", "nature": "5d7336",
	"light": "8f7f4b", "animation": "90644b", "beasts": "70442c", "chaos": "982a68"}


## Every ending is a strip of his robe's own cloth, edged as his sleeves are: the school gives the sign, the hand gives the ending.
const HIS_OWN := Color(0.80, 0.80, 0.80, Felt.ROBE)
const WORD_OF_ENDING := Color("3f4358")


static func dye(school: String) -> Color:
	return Color(DYES[school]) if DYES.has(school) else Ink.tone_of(school)


static func hues(a: String, b: String) -> Array:
	return [dye(a), dye(b), HIS_OWN]
