extends RefCounted
## The sign painter's hand: which paints the spellbook has, and how he puts a spell on cloth. His model is the market's hanging sign
## (relic_models.gd, _sign): a field of cloth in a brass frame and on it ONE bold emblem cut from board. He knows nothing of pages,
## leaves, hands or wizards: whoever has a book asks for a relief and lays it where he wants.
##   cloths(subject, payload, form, backwards) -> Array     what a spell is made of: one cloth for each sign, left is first. Each is
##        {school, symbol, first: bool, last: bool, form: the ending's id ("" if it does not end here), backwards, key: String}
##   cut(all, size, which, dims) -> Relief                  the cloths with their signs, cut from cells
##        size: "page" (246 x 150 cells, two cloths side by side), "list" (110 x 64), "ribbon" (80 x 34), "hand" (130 x 126, one cloth)
##        which: -1 all of `all` side by side; 0 or 1: only that one (the leaves of the hand's book). Always hand over ALL cloths
##        of the spell: a sign's size depends on the other one.        dims: another size in cells (Vector2i.ZERO: the usual one)
##        opts: {"ending": false}   without the ending; {"plain": true}   a ribbon seen from afar: no stitches, no nails, larger signs;
##        {"badge": true}   its ending beside the signs instead of on the last one, as large as they are
##   Relief.pieces(): which pieces it has; Relief.mesh(origin, piece): BASE the cloth with its frame and the signs' dark seats, then
##        SIGN_A, SIGN_B, ENDING as things of their own, lying in their seats at the same origin (-1: all in one mesh, without seats)
##   spell_cloth.gd                                         a Node3D that does all this and lets the signs stand up in the order of the hand
##   cloth(school), paint(school)                           a school's dyed cloth and its paint: one hue each, wherever it stands
const BASE := 0
const SIGN_A := 1
const SIGN_B := 2
const ENDING := 3
const SIZES := {"page": Vector2i(246, 150), "list": Vector2i(110, 64), "ribbon": Vector2i(80, 34), "hand": Vector2i(130, 126)}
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
	if school in ["air", "ice"]:          # (brass has to stand out on every cloth)
		c = c.darkened(0.10)
	elif school in ["levitation", "size"]:
		c = c.darkened(0.03)
	return Color.from_hsv(c.h, c.s * 0.84, c.v)          # (dyed by hand and hung in the sun)


static func paint(school: String) -> Color:
	return Color(SCHOOLS[school][1]) if SCHOOLS.has(school) else CREAM



static func cloths(subject: String, payload: String, form: String, backwards := false) -> Array:
	var out := []
	for id: String in [subject, payload]:
		if id != "" and String(Grammar.school(id).get("symbol", "")) != "":
			out.append({"school": id, "symbol": String(Grammar.school(id).symbol), "first": out.is_empty(), "last": false, "form": "",
				"backwards": backwards and out.is_empty(), "key": ""})
	if not out.is_empty():
		out[-1].last = true
		out[-1].form = form
		out[-1].before = subject if out.size() > 1 and Line.is_moved(subject, payload, form) else ""
	for c: Dictionary in out:
		c.key = "%s %s %s %s %s" % [c.school, c.form, c.first, c.backwards, c.get("before", "")]
	return out


const SPEC := {          # in cells; cap, slim: the stroke as a share of the sign's diagonal; tail: the ending's size; big: the first sign at most so much larger
	"page": {"pen": 12.0, "edge": 2.0, "pad": 8, "cap": 0.11, "slim": 1.0, "tail": 1.0, "big": 1.15, "frame": 2, "mix": 0.05, "sign": 6},
	"list": {"pen": 8.0, "edge": 1.0, "pad": 4, "cap": 0.12, "slim": 1.0, "tail": 1.0, "big": 1.15, "frame": 1, "mix": 0.0, "sign": 4},
	"ribbon": {"pen": 6.0, "edge": 1.0, "pad": 3, "cap": 0.16, "slim": 1.15, "tail": 1.0, "big": 1.3, "frame": 0, "mix": 0.04, "sign": 4},
	"hand": {"pen": 13.0, "edge": 3.0, "pad": 7, "cap": 0.15, "slim": 1.12, "tail": 0.8, "big": 1.3, "frame": 2, "mix": 0.04, "sign": 6}}
const TAIL := 11                                   # how deep a ribbon is cut at its end
const SEAT := 1
const CLOTH := 2


static func cut(all: Array, size: String, which := -1, dims := Vector2i.ZERO, opts := {}) -> Relief:
	var spec: Dictionary = SPEC[size]
	var d: Vector2i = SIZES[size] if dims == Vector2i.ZERO else dims
	var r := Relief.new(d.x, d.y)
	if all.is_empty():
		r.weave(0, 0, d.x, d.y, CLOTH, PLUM, spec.mix)
		_frame(r, [Rect2i(0, 0, d.x, d.y)] as Array[Rect2i], spec.frame)
		if size == "ribbon":
			_hem(r, [Rect2i(0, 0, d.x, d.y)] as Array[Rect2i])
		return r
	var show: bool = opts.get("ending", true)
	var pad: int = spec.pad
	var plain: bool = opts.get("plain", false)
	var rim := 2 if plain else 5
	var seen: int = d.x - int(opts.get("hidden", 0))          # (a ribbon's signs stay out from under the board that holds it)
	var badge: bool = opts.get("badge", false) and all[-1].form != ""
	if badge:
		seen -= BADGE
	var laid_ := []
	var rooms: Array[Rect2i] = []
	if size == "hand" or which >= 0 or all.size() == 1:
		var i := maxi(which, 0)
		var room := Rect2(pad, pad, d.x - pad * 2, d.y - pad * 2) if size != "ribbon" else Rect2(TAIL, rim, seen - TAIL - 4, d.y - rim * 2)
		var mine := lay(all[i], spec, room, show)
		if i == 0 and all.size() > 1:
			mine = lay(all[0], spec, room, show, lay(all[1], spec, room, show).k * spec.big)
		laid_ = [mine]
		rooms = [Rect2i(0, 0, d.x, d.y)]
	elif size == "ribbon":          # (its tail and its stitches keep their place)
		var x := (seen + TAIL - 4) / 2
		var two := lay(all[1], spec, Rect2(x + 2, rim, seen - x - 5, d.y - rim * 2), show)
		laid_ = [lay(all[0], spec, Rect2(TAIL, rim, x - TAIL - 2, d.y - rim * 2), show, two.k * spec.big), two]
		rooms = [Rect2i(0, 0, x, d.y), Rect2i(x, 0, d.x - x, d.y)]
	else:          # (the seam stands where both signs become largest)
		var best := -1.0
		for share: float in [0.38, 0.42, 0.46, 0.50, 0.54]:
			var x := roundi(d.x * share)
			var two := lay(all[1], spec, Rect2(x + pad - 1, pad, d.x - x - pad * 2 + 1, d.y - pad * 2), show)
			var one := lay(all[0], spec, Rect2(pad, pad, x - pad * 2, d.y - pad * 2), show, two.k * spec.big)
			var worth := minf(one.k, two.k) + 0.3 * maxf(one.k, two.k)
			if worth > best:
				best = worth
				laid_ = [one, two]
				rooms = [Rect2i(0, 0, x, d.y), Rect2i(x, 0, d.x - x, d.y)]
	for i in rooms.size():
		var c: Dictionary = laid_[i].cloth
		r.weave(rooms[i].position.x, 0, rooms[i].size.x, d.y, CLOTH, cloth(c.school), spec.mix)
	r.laid = laid_
	r.seam = rooms[-1].position.x
	_frame(r, rooms, spec.frame)
	if size == "ribbon":
		_hem(r, rooms, not plain)
		if plain:
			_edge(r, rooms, laid_)
	for l: Dictionary in laid_:
		_sign(r, l, spec, not plain)
	if badge:
		_badge(r, Rect2(seen - 1, rim + 1, BADGE - 1, d.y - rim * 2 - 2), all[-1].form, spec)
	for piece: int in r.over:          # (a dark seat under every board)
		var on: Relief = r.over[piece]
		for i in d.x * d.y:
			if on.high[i] > 0 and r.high[i] <= CLOTH:
				r.high[i] = SEAT
	for i in rooms.size():
		var dark := cloth(laid_[i].cloth.school) * 0.42
		dark.a = 1.0
		for y in d.y:
			for x in range(rooms[i].position.x, rooms[i].end.x):
				if r.high[x + d.x * y] == SEAT:
					r.put(x, y, SEAT, dark, 0.03)
	return r


static func _frame(r: Relief, rooms: Array[Rect2i], thick: int) -> void:
	if thick == 0:
		return
	for i in rooms.size():
		var q := rooms[i]
		var x := q.position.x - (thick / 2 if i > 0 else 0)
		r.rect(q.position.x, 0, q.size.x, thick, CLOTH + 1, FRAME, 0.05, Vector2i(9, 2))
		r.rect(q.position.x, r.h - thick, q.size.x, thick, CLOTH + 1, FRAME, 0.05, Vector2i(9, 2))
		r.rect(x, 0, thick, r.h, CLOTH + 1, FRAME, 0.05, Vector2i(2, 9))
	r.rect(r.w - thick, 0, thick, r.h, CLOTH + 1, FRAME, 0.05, Vector2i(2, 9))
	if thick < 2:
		return
	var edges := [0, r.w - 4] + ([rooms[1].position.x - 2] if rooms.size() > 1 else [])
	for x: int in edges:
		for y: int in [0, r.h - 4]:
			r.rect(x, y, 4, 4, CLOTH + 2, TRIM, 0.02)


## A ribbon is cloth too: a row of stitches along both edges and down the seam, and a swallow tail.
static func _hem(r: Relief, rooms: Array[Rect2i], sewn := true) -> void:
	for x in r.w:
		if sewn and x % 7 < 4:
			r.rect(x, 1, 1, 2, CLOTH + 1, TRIM, 0.04)
			r.rect(x, r.h - 3, 1, 2, CLOTH + 1, TRIM, 0.04)
	for y in r.h:
		if rooms.size() > 1 and y % 5 < 3:
			r.put(rooms[1].position.x, y, CLOTH + 1, TRIM.darkened(0.25), 0.04)
		for x in maxi(TAIL - absi(y * 2 - (r.h - 1)) * TAIL / r.h, 0):
			r.high[x + r.w * y] = 0


## An edge of one cell all round: dark, as the signs have it, and cream on brown and black cloth (wood and night are brown and black too).
const DULL := ["earth", "shadow", "time", "alchemy", "light", "beasts", "animation"]
static func _edge(r: Relief, rooms: Array[Rect2i], laid_: Array) -> void:
	var out := PackedInt32Array()
	for y in r.h:
		for x in r.w:
			if r.high[x + r.w * y] == 0:
				continue
			if x == 0 or y == 0 or x == r.w - 1 or y == r.h - 1 or r.high[x - 1 + r.w * y] == 0 or r.high[x + r.w * (y - 1)] == 0 or r.high[x + r.w * (y + 1)] == 0:
				out.append(x + r.w * y)
	for i in out:
		var on: String = laid_[-1 if i % r.w >= rooms[-1].position.x else 0].cloth.school
		r.put(i % r.w, i / r.w, CLOTH + 1, TRIM.lerp(CREAM, 0.5) if on in DULL else EDGE, 0.03)


# ------------------------------------------------------------------------------------------------ where everything lies

## A sign with its ending, as large as `room` allows (or as `most`: cells a unit of the line). {cloth, sign, tail, pen, k}
static func lay(c: Dictionary, spec: Dictionary, room: Rect2, ending := true, most := INF) -> Dictionary:
	var parts := Line.parts(c.school, "", c.form if c.last else "", c.backwards)
	var sign: PackedVector2Array = parts[0].points
	var tail := PackedVector2Array()
	if ending and parts.size() > 1:
		tail = parts[1].points
		if c.get("before", "") != "":          # (after some first signs the same ending has to leave another way)
			tail = Line.ending_of(c.school, c.form, c.before)
			for i in tail.size():
				tail[i] += sign[-1]
		if spec.cap == 0.15:
			var out := PackedVector2Array()
			for p in tail:
				out.append(p - sign[-1])
			tail = Line.short(out, c.school, c.form)
			for i in tail.size():
				tail[i] += sign[-1]
	var burst: bool = ending and c.last and c.form == "burst"
	var lo := 1.0
	var hi := 600.0
	for i in 16:
		var k := (lo + hi) * 0.5
		var box := _reach(c, sign, tail, burst, k, spec)
		if box.size.x > room.size.x or box.size.y > room.size.y:
			hi = k
		else:
			lo = k
	var k := minf(lo, most)
	var by := room.get_center() - _reach(c, sign, tail, burst, k, spec).get_center()
	return {"cloth": c, "sign": _put(sign, k, by), "tail": _put(tail, k, by), "pen": _pen(c.school, k, spec), "k": k, "burst": burst}


static func _pen(school: String, k: float, spec: Dictionary) -> float:
	return minf(spec.pen, minf(Line.PEN_OF.get(school, 9.0) * spec.slim, spec.cap) * k)


static func _put(points: PackedVector2Array, k: float, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in points:
		out.append(p * k + by)
	return out


const HEAD := 1.9                                  # an arrow's head, in strokes: long ..
const HEAD_HALF := 1.22                            # .. and half as wide
const BEYOND := {"wall": [1.25, 2.0], "beam": [2.2, 1.3], "rune": [2.1, 1.3], "raise": [0.9, 1.6]}          # its thing: how far past the tip, and to its sides


static func _reach(c: Dictionary, sign: PackedVector2Array, tail: PackedVector2Array, burst: bool, k: float, spec: Dictionary) -> Rect2:
	var pen_ := _pen(c.school, k, spec)
	var edge: float = spec.edge
	var s := Line.bounds(sign)
	var box := Rect2(s.position * k, s.size * k).grow(pen_ * 0.62 + edge)
	box = box.expand(sign[0] * k - _first_way(sign) * pen_ * 1.25)
	if not tail.is_empty():
		var t := Line.bounds(tail)
		box = box.merge(Rect2(t.position * k, t.size * k).grow(pen_ * spec.tail * 0.45 + edge))
		var way := Ink._heading(tail)
		var pe: float = pen_ * spec.tail
		var far: Array = BEYOND.get(c.form, [0.1, 0.2])
		for side: float in [-1.0, 1.0]:
			box = box.merge(Rect2(tail[-1] * k + way * pe * far[0] + way.orthogonal() * side * pe * far[1], Vector2.ZERO).grow(edge))
	if burst:
		box = box.merge(Rect2(sign[-1] * k, Vector2.ZERO).grow(pen_ * 2.3 + edge))
	return box


static func _first_way(p: PackedVector2Array) -> Vector2:
	return (p[mini(4, p.size() - 1)] - p[0]).normalized()


# ------------------------------------------------------------------------------------------------ the boards

const EDGE := Color("34182a")
## The line returns to its own start: a notch says which way it goes first.
const TWO_WAYS := ["earth", "ice", "psychic", "shadow", "necromancy", "life", "blood", "arcane", "time"]


static func _sign(r: Relief, l: Dictionary, spec: Dictionary, nails: bool) -> void:
	var c: Dictionary = l.cloth
	var on := Relief.new(r.w, r.h)
	var pen_: float = l.pen
	var edge: float = spec.edge
	var up: int = spec.sign
	on.board(l.sign, pen_, edge, up, CREAM, EDGE, CLOTH + 1)
	var tail := Relief.new(r.w, r.h)
	var closed: bool = nails and not l.tail.is_empty() and l.sign[0].distance_to(l.sign[-1]) < pen_ * 0.9
	if closed:          # (the line comes back to the nail: the arrow leaves a gap, or one would take the nail for its tail)
		l.tail = _from(l.tail, (_nail_of(l) + 0.52) * pen_ + edge)
	if l.burst:
		for i in 8:
			var a := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
			var n := a.orthogonal() * pen_ * 0.30
			var at: Vector2 = l.sign[-1]
			tail.shape(PackedVector2Array([at + a * pen_ * 1.25 + n, at + a * pen_ * 2.25, at + a * pen_ * 1.25 - n]), maxf(edge * 0.5, minf(edge, 1.0)), up + 2, ARROW, EDGE)
	elif not l.tail.is_empty():
		_tail(tail, l.tail, c.form, pen_ * spec.tail, edge, up + 3)
	var slid := _start(on, l, edge, up, closed) if nails else 0.0
	if nails and c.school in TWO_WAYS and pen_ > 5.0:
		_notch(on, l.sign, pen_, pen_ * 2.1 if c.first else slid + pen_ * 1.35, up)
	r.over[SIGN_A if c.first else SIGN_B] = on
	_stand(on)
	if l.burst or not l.tail.is_empty():
		r.over[ENDING] = tail
		_stand(tail, Vector2.INF if l.burst else l.tail[0], not l.burst)


## Where a piece stands up from: its edge nearest to where the hand comes from.
static func _stand(on: Relief, from := Vector2.INF, aside := false) -> void:
	var box := Rect2i(on.w, on.h, 0, 0)
	var first := true
	for y in on.h:
		for x in on.w:
			if on.high[x + on.w * y] > 0:
				box = Rect2i(x, y, 0, 0) if first else box.expand(Vector2i(x, y))
				first = false
	var mid := Vector2(box.get_center())
	if from == Vector2.INF:
		from = on.origin if on.origin != Vector2.ZERO else mid
	var way := mid - from
	if not aside:          # (a sign comes up like a lid, from its lower edge: so its face keeps to the light)
		way = Vector2(0, 1)
	# (along the cells' own rows or columns: a board tips over its edge)
	way = Vector2(signf(way.x) if way.x != 0.0 else 1.0, 0) if absf(way.x) >= absf(way.y) else Vector2(0, signf(way.y))
	on.lean = way
	on.origin = Vector2(box.position.x if way.x > 0.0 else box.end.x + 1, mid.y) if way.x != 0.0 else Vector2(mid.x, box.position.y if way.y > 0.0 else box.end.y + 1)


const BADGE := 27                                  # how much of a ribbon the ending has for itself
## The ending alone, from -1 to 1 in both directions: its line, and how broad its stroke is (a share of half the height).
const ALONE := {"bolt": [[[-0.85, 0.85], [0.88, -0.88]], 0.50], "beam": [[[-0.95, 0.95], [0.22, -0.22]], 0.42], "wall": [[[-1.0, 0.0], [0.45, 0.0]], 0.44],
	"rune": [[[0.0, -1.0], [0.0, 0.18]], 0.44], "raise": [[[0.0, 1.0], [0.0, -0.60]], 0.50], "mark": [[[-0.9, 0.0], [-0.3, 0.75], [0.9, -0.95]], 0.38]}


## The ending as a sign of its own (the small ribbons in his hand: on the last sign it would be too small to be told from another).
static func _badge(r: Relief, room: Rect2, form: String, spec: Dictionary) -> void:
	var on := Relief.new(r.w, r.h)
	var mid := room.get_center()
	var by := Vector2(minf(room.size.x, room.size.y * 0.92), room.size.y) * 0.5
	var edge: float = spec.edge
	var path := PackedVector2Array()
	var pe := by.y * 0.38
	var round_ := func(from: float, to: float, at: Vector2, half: Vector2) -> void:
		for i in 41:
			path.append(mid + (at + Vector2.from_angle(lerpf(from, to, i / 40.0)) * half) * by)
	match form:
		"burst":
			for i in 8:
				var a := Vector2.from_angle(TAU * (i + 0.5) / 8.0)
				var n := a.orthogonal() * 0.20
				on.shape(PackedVector2Array([mid + (a * 0.36 + n) * by.y, mid + a * by.y, mid + (a * 0.36 - n) * by.y]), edge, spec.sign + 2, ARROW, EDGE)
		"nova":
			round_.call(-0.9, -0.9 + TAU * 0.86, Vector2.ZERO, Vector2(0.80, 0.80))
			pe = by.y * 0.34
		"orbit":
			round_.call(-2.2, -2.2 + TAU * 0.90, Vector2.ZERO, Vector2(0.92, 0.46))
			pe = by.y * 0.32
		"imbue":
			path.append(mid + Vector2(-0.62, 0.95) * by)
			round_.call(-PI, 0.0, Vector2(-0.07, -0.25), Vector2(0.55, 0.60))
			path.append(mid + Vector2(0.48, 0.85) * by)
		"tether":
			path.append(mid + Vector2(-0.9, 0.95) * by)
			round_.call(2.4, 2.4 + TAU, Vector2(0.28, -0.32), Vector2(0.52, 0.52))
		_:
			for p: Array in ALONE[form][0]:
				path.append(mid + Vector2(p[0], p[1]) * by)
			pe = by.y * ALONE[form][1]
	if form != "burst":
		_tail(on, path, form, pe, edge, spec.sign + 2)
	r.over[ENDING] = on


static func _tail(r: Relief, path: PackedVector2Array, form: String, pe: float, edge: float, up: int) -> void:
	var wide := pe * 0.80
	if form == "tether":
		r.board(path, wide, edge, up, ARROW, EDGE, up - 1)
		return
	var tip := path[-1]
	var shaft := path.duplicate()
	var left := pe * HEAD * 0.9
	while shaft.size() > 2 and shaft[-1].distance_to(shaft[-2]) <= left:
		left -= shaft[-1].distance_to(shaft[-2])
		shaft.remove_at(shaft.size() - 1)
	shaft[-1] = shaft[-1].move_toward(shaft[-2], left)
	r.board(shaft, wide, edge, up, ARROW, EDGE, up - 1)
	var u := (tip - shaft[-1]).normalized()
	var n := Vector2(-u.y, u.x)
	var base := tip - u * pe * HEAD
	r.shape(PackedVector2Array([tip, base - u * pe * 0.15 + n * pe * HEAD_HALF, base - u * pe * 0.15 - n * pe * HEAD_HALF]), edge, up + 1, ARROW, EDGE)
	match form:
		"wall":          # (it runs into bricks)
			var at := tip + u * pe * 0.62
			var a := pe * 0.52
			var b := pe * 1.9
			r.shape(_block(at, a, b), edge, up + 1, ARROW, EDGE)
			if pe > 7.0:
				for i in range(1, 4):
					r.rect(roundi(at.x - a), roundi(at.y - b + b * 0.5 * i - 0.5), roundi(a * 2.0), 1, up, EDGE, 0.02)
				for i in 4:
					r.rect(roundi(at.x + (a * 0.28 if i % 2 else -a * 0.28) - 0.5), roundi(at.y - b + b * 0.5 * i), 1, roundi(b * 0.5), up, EDGE, 0.02)
		"raise":          # (it carries a slab up)
			r.shape(_block(tip + u * pe * 0.42, pe * 1.5, pe * 0.36), edge, up + 1, ARROW, EDGE)
		"beam":          # (hold: a ring that closes)
			var at := tip + u * pe * 1.15
			r.disc(at, pe * 0.98 + edge, up, EDGE, 0.02, pe * 0.5)
			r.disc(at, pe * 0.98, up + 1, ARROW, 0.03, pe * 0.46)
			r.disc(at, pe * 0.46, up - 2, EDGE, 0.02)
		"rune":          # (a mark on the floor)
			var at := tip + u * pe * 0.95
			r.diamond(at, pe * 1.15 + edge * 1.4, up, EDGE, 0.02)
			r.diamond(at, pe * 1.15, up + 1, ARROW, 0.03)
			r.diamond(at, pe * 0.42, up - 1, EDGE, 0.02)


static func _block(at: Vector2, a: float, b: float) -> PackedVector2Array:
	return PackedVector2Array([at + Vector2(-a, -b), at + Vector2(a, -b), at + Vector2(a, b), at + Vector2(-a, b)])


static func _along(p: PackedVector2Array, far: float) -> Vector2:
	for i in range(1, p.size()):
		var n := p[i].distance_to(p[i - 1])
		if far <= n and n > 0.0:
			return p[i - 1].lerp(p[i], far / n)
		far -= n
	return p[-1]


## How large a sign's nail is, in strokes.
static func _nail_of(l: Dictionary) -> float:
	return 0.60 if l.cloth.first else 0.42


## The same line without its first `far`.
static func _from(p: PackedVector2Array, far: float) -> PackedVector2Array:
	var i := 1
	while i < p.size() - 1 and p[i].distance_to(p[i - 1]) <= far:
		far -= p[i].distance_to(p[i - 1])
		i += 1
	return PackedVector2Array([p[i - 1].move_toward(p[i], far)]) + p.slice(i)


static func _clear(at: Vector2, of: PackedVector2Array) -> float:
	var near := INF
	for i in range(1, of.size()):
		near = minf(near, Geometry2D.get_closest_point_to_segment(at, of[i - 1], of[i]).distance_to(at))
	return near


## The nail where the wand goes down: a large one just before the first stroke of the spell, a small one on the second sign's, pushed
## along it until the ending leaves it free. Returns how far it was pushed.
static func _start(r: Relief, l: Dictionary, edge: float, up: int, closed := false) -> float:
	var p: PackedVector2Array = l.sign
	var pen_: float = l.pen
	var u := _first_way(p)
	r.origin = p[0]
	if closed:
		_nail(r, p[0], maxf(pen_ * _nail_of(l), 1.6), edge if l.cloth.first else minf(edge, 1.0), up + 2)
		return pen_ * 0.3
	if l.cloth.first:
		var rest := PackedVector2Array()          # (the sign without its first bit)
		for q in p:
			if q.distance_to(p[0]) > pen_ * 1.3:
				rest.append(q)
		var n := Vector2(-u.y, u.x)
		var best := p[0]
		var most := pen_ * 0.9
		var some := [p[0] - u * pen_ * 0.72]
		var room := minf(_clear(some[0], rest), _clear(some[0], l.tail))
		if room < pen_ * 1.05:
			some += [p[0] + (-u + n) * pen_ * 0.5, p[0] + (-u - n) * pen_ * 0.5, p[0] + n * pen_ * 0.72, p[0] - n * pen_ * 0.72]
		for q: Vector2 in some:
			room = minf(_clear(q, rest), _clear(q, l.tail))
			if room > most:
				most = room
				best = q
		_nail(r, best, maxf(pen_ * 0.60, 1.6), edge, up + 2)
		return 0.0
	var far := 0.0
	while not l.tail.is_empty() and far < pen_ * 3.0 and _clear(_along(p, far), l.tail) < pen_ * 0.95:
		far += pen_ * 0.15
	_nail(r, _along(p, far), pen_ * 0.36, minf(edge, 1.0), up + 2)
	return far


static func _nail(r: Relief, at: Vector2, radius: float, edge: float, up: int) -> void:
	r.disc(at, radius + minf(edge, 1.6), up - 1, EDGE, 0.02)
	r.disc(at, radius, up, NAIL.darkened(0.18), 0.02)
	r.disc(at, radius * 0.74, up + 1, NAIL, 0.02)
	if radius > 2.5:
		r.disc(at - Vector2(0.22, 0.22) * radius, radius * 0.30, up + 2, NAIL.lightened(0.55), 0.0)


## One saw cut across the first board, pointed the way the hand goes.
static func _notch(r: Relief, p: PackedVector2Array, pen_: float, far: float, up: int) -> void:
	var at := _along(p, far)
	var u := (_along(p, far + 1.0) - _along(p, far - 1.0)).normalized()
	var w := maxf(0.8, pen_ * 0.10)
	for y in range(floori(at.y - pen_), ceili(at.y + pen_)):
		for x in range(floori(at.x - pen_), ceili(at.x + pen_)):
			var q := Vector2(x + 0.5, y + 0.5) - at
			var s := absf(u.cross(q))
			if s <= pen_ * 0.5 and absf(q.dot(u) + s * 0.9 - pen_ * 0.3) <= w and r.level_at(x, y) == up:
				r.put(x, y, up - 2, EDGE.lightened(0.06), 0.02)


## A quick look at a relief from the front, without an engine's picture: shadow to the lower right, dark sides (tests, sheets).
static func picture(r: Relief, k := 2) -> Image:
	var all := Relief.new(r.w, r.h)
	all.take(r)
	for piece: int in r.over:
		all.take(r.over[piece])
	var out := Image.create(r.w * k, r.h * k, false, Image.FORMAT_RGB8)
	for y in r.h * k:
		for x in r.w * k:
			var i := x / k + r.w * (y / k)
			var c := Color.hex(all.tint[i])
			var z := all.high[i]
			for n in range(1, 2 * k + 2):
				var a := (x - int(n * 0.55)) / k
				var b := (y - int(n * 0.8)) / k
				if a >= 0 and b >= 0 and all.high[a + r.w * b] - z > float(n) / k * 0.9:
					c = c.darkened(0.42)
					break
			out.set_pixel(x, y, c)
	return out
