extends RefCounted
## The line of a spell as the wand should draw it: the recognizer's own first template of each sign (GlyphShapes), the second sign
## beginning where the first one ends, and then the ending. One line, told apart in up to three parts. Both books, the list and the
## ribbons show this line and no other; tests/test_spell_line.gd draws it at a hand's speed and has the recognizer read it.
## y goes down. Each sign is 1 long from corner to corner of its box, as players draw them: about as big as each other.
##   parts(subject, payload, form, backwards) -> [{"role": "first" | "second" | "ending", "school", "form", "points"}]
## A hand that moves along it stops between the signs (rest_s): that is how the reader knows that a new one begins.
const FLICKS := [42.0, 138.0, -42.0, -138.0]       # a Bolt's or a Ray's ways out, the one that is taught first
const NEAR := 0.075                                # an ending this close to the signs is hard to see
const HAND_SHAFT := 0.16
const HAND_HEAD := 1.52
const WALL_WIDE := 0.70
## The widest stroke a sign bears, as a share of its diagonal: the cloth between two turns is never narrower than the stroke.
const PEN_OF := {"air": 0.072, "psychic": 0.062, "sound": 0.072, "chaos": 0.058, "necromancy": 0.066, "light": 0.085, "nature": 0.08,
	"gravity": 0.072, "beasts": 0.08, "size": 0.085, "arcane": 0.085, "time": 0.085, "shadow": 0.085, "blades": 0.062}
static var _known := {}
static var _chosen := {}
static var _lock := Mutex.new()                    # (cloths are also cut on other threads: spell_cloth.gd)


static func parts(subject: String, payload: String, form: String, backwards := false) -> Array:          # (backwards: an inverse spell)
	var key := "%s %s %s %s" % [subject, payload, form, backwards]
	_lock.lock()
	if not _known.has(key):
		_known[key] = _parts(subject, payload, form, backwards)
	var out: Array = _known[key]
	_lock.unlock()
	return out


static func sign_of(school: String) -> PackedVector2Array:
	var symbol := String(Grammar.school(school).get("symbol", ""))
	if symbol == "":
		return PackedVector2Array()
	var line := GlyphShapes.build(symbol)
	if symbol == "three_loops":          # (the recognizer knows it with wider loops too: their eyes stay open under a broad stroke)
		line.clear()
		for i in 151:
			var t := 6.0 * PI * float(i) / 150.0 - PI * 0.5
			line.append(Vector2((t - 2.9 * sin(t)) * 0.06, 0.5 - 0.34 * cos(t)))
	var box := bounds(line)
	var out := PackedVector2Array()
	for p in line:
		out.append((p - box.position) / box.size.length())
	return out


## The same ending for the book in the hand, where there is little room: a straight one is cut short, its way stays.
static func short(path: PackedVector2Array, school: String, form: String) -> PackedVector2Array:
	if form not in ["bolt", "beam", "wall", "rune", "raise"]:
		return path
	var long := HAND_SHAFT + HAND_HEAD * minf(PEN_OF.get(school, 9.0) * 1.12, 0.15)
	if form == "wall":          # (the reader wants its sweep wider than six tenths of the sign)
		long = maxf(long, WALL_WIDE * bounds(sign_of(school)).size.x)
	var bend := path.size() - 2
	while bend > 0 and absf((path[bend] - path[bend - 1]).angle_to(path[-1] - path[bend])) < 0.5:
		bend -= 1
	return _straight(Array(path.slice(0, bend + 1)) + [path[bend].move_toward(path[-1], long)])


static func bounds(points: PackedVector2Array) -> Rect2:
	var box := Rect2(points[0], Vector2.ZERO)
	for p in points:
		box = box.expand(p)
	return box


static func whole(some: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for part: Dictionary in some:
		out.append_array(part.points if out.is_empty() else part.points.slice(1))
	return out


static func _parts(subject: String, payload: String, form: String, backwards: bool) -> Array:
	var out := []
	var pen := Vector2.ZERO
	for id: String in [subject, payload]:
		var line := sign_of(id) if id != "" else PackedVector2Array()
		if line.is_empty():
			continue
		if backwards and out.is_empty():
			line.reverse()
		var by := pen - line[0]
		for i in line.size():
			line[i] += by
		pen = line[-1]
		out.append({"role": "first" if out.is_empty() else "second", "school": id, "form": "", "points": line})
	if out.is_empty():
		return out
	var tail := ending_of(out[-1].school, form, subject if out.size() > 1 else "") if not (backwards and out.size() == 1) else PackedVector2Array()
	if tail.is_empty():
		tail = _ending(form, out[-1].points, whole(out))
	else:
		for i in tail.size():
			tail[i] += pen
	if tail.size() > 1:
		out.append({"role": "ending", "school": "", "form": form, "points": tail})
	return out


# ------------------------------------------------------------------------------------------------ endings

## How this ending leaves this sign, from the sign's last point to the arrow's tip: of all that the recognizer reads as this very spell, the
## way that lies clearest of the sign (data/book_endings.json, chosen by tools/pick_book_endings.gd; a number: that one of ways_of). Some signs
## before it make the reader take it for something else: for those pairs another way is kept (tools/pick_pair_endings.gd),
## or {"of": a way, "by": [x, y]}, the same one a little longer, shorter or flatter (tools/steady_endings.gd: read at any size of hand).
static func ending_of(school: String, form: String, before := "") -> PackedVector2Array:
	_lock.lock()
	if _chosen.is_empty():
		_chosen = JSON.parse_string(FileAccess.get_file_as_string("res://data/book_endings.json"))
	_lock.unlock()
	var out := PackedVector2Array()
	var way: Variant = _chosen.get(school + " " + form)
	if before != "" and _chosen.has("%s+%s %s" % [before, school, form]):
		way = _chosen["%s+%s %s" % [before, school, form]]
	var by := Vector2.ONE
	if way is Dictionary:
		by = Vector2(way.by[0], way.by[1])
		way = way.of
	if way is String:
		way = _chosen[way]
	if way is float or way is int:
		var sign := sign_of(school)
		var some := ways_of(form, sign)
		for p in some[mini(int(way), some.size() - 1)]:
			out.append(p - sign[-1])
	elif way is Array:
		for p: Array in way:
			out.append(Vector2(p[0], p[1]))
		if out.size() < 5:
			out = _straight(out)
	for i in out.size() if by != Vector2.ONE else 0:
		out[i] *= by
	return out


## After this first sign the second one's ending goes another way than it usually does.
static func is_moved(first: String, second: String, form: String) -> bool:
	ending_of(second, form)
	return _chosen.has("%s+%s %s" % [first, second, form])


## Of the ways an ending may be drawn, the one that keeps clear of what is there already.
static func _ending(form: String, sign: PackedVector2Array, all: PackedVector2Array) -> PackedVector2Array:
	var best := PackedVector2Array()
	var least := INF
	for way in ways_of(form, sign):
		var n := _crowding(way, all)
		if n < least - 0.04:
			least = n
			best = way
	return best


## Every way this ending may leave a sign, the best known first.
static func ways_of(form: String, sign: PackedVector2Array) -> Array[PackedVector2Array]:
	var pen := sign[-1]
	var box := bounds(sign)
	var last := (sign[-1] - sign[maxi(0, sign.size() - 5)]).normalized()
	var ways: Array[PackedVector2Array] = []
	match form:
		"bolt", "beam":
			for deg: float in FLICKS:
				ways.append(_straight([pen, pen + Vector2.from_angle(-deg_to_rad(deg)) * 0.52]))
		"wall":
			for side: float in [1.0, -1.0]:
				if absf(last.x) <= 0.3 or signf(last.x) != side:
					ways.append(_straight([pen, pen + Vector2(side * maxf(0.50, box.size.x * 0.9), 0)]))
		"rune", "raise":
			for lean: float in [0.0, 9.0, -9.0]:
				ways.append(_straight([pen, pen + Vector2(0, 0.50 if form == "rune" else -0.50).rotated(deg_to_rad(lean))]))
		"nova":
			for side: float in [1.0, -1.0]:
				ways.append(_round(pen, box.get_center(), side))
		"imbue":
			for lean: float in [0.0, 0.35, -0.35]:
				for side: float in [1.0, -1.0]:
					ways.append(_hook(pen, Vector2.UP.rotated(lean), side))
		"mark":
			for side: float in [1.0, -1.0]:
				var foot := pen + Vector2(side, 1.0).normalized() * 0.20
				ways.append(_straight([pen, foot, foot + Vector2(side * cos(deg_to_rad(50)), -sin(deg_to_rad(50))) * 0.42]))
		"tether":
			for deg: float in [0, 180, 140, 40, -40, -140, 90, -90, 65, 115, -65, -115]:
				for side: float in [1.0, -1.0]:
					ways.append(_lasso(pen, Vector2.from_angle(-deg_to_rad(deg)), side))
		"orbit":
			for half: Vector2 in [Vector2(0.49, 0.165), Vector2(0.43, 0.14), Vector2(0.53, 0.20), Vector2(0.46, 0.19)]:
				for gap: float in [0.09, 0.04, 0.15]:
					for side: float in [1.0, -1.0]:
						ways.append(_ring_under(pen, box, half, gap, side))
	return ways


## How much of `way` runs along or over the signs (0 .. 1), its first bit aside.
static func _crowding(way: PackedVector2Array, all: PackedVector2Array) -> float:
	var bad := 0
	var n := 0
	for i in way.size():
		if way[i].distance_to(way[0]) < 0.14:
			continue
		n += 1
		for k in range(0, all.size(), 2):
			if all[k].distance_squared_to(way[i]) < NEAR * NEAR:
				bad += 1
				break
	return float(bad) / maxi(n, 1)


static func _straight(corners: Variant) -> PackedVector2Array:
	var out := PackedVector2Array([corners[0]])
	for i in range(1, corners.size()):
		var n := ceili((corners[i] as Vector2).distance_to(corners[i - 1]) / 0.02)
		for k in range(1, n + 1):
			out.append((corners[i - 1] as Vector2).lerp(corners[i], float(k) / n))
	return out


static func _round(pen: Vector2, centre: Vector2, side: float) -> PackedVector2Array:
	var out := PackedVector2Array([pen])
	var from := (pen - centre).angle()
	for k in range(1, 91):
		var u := k / 90.0
		out.append(centre + Vector2.from_angle(from + side * TAU * 1.05 * u) * lerpf((pen - centre).length(), 0.62, smoothstep(0.0, 1.0, minf(1.0, u * 5.0))))
	return out


static func _hook(pen: Vector2, way: Vector2, side: float) -> PackedVector2Array:
	var tip := pen + way * 0.33
	var out := _straight([pen, tip])
	var across := way.orthogonal() * side
	for k in range(1, 15):
		var u := k / 14.0
		out.append(tip + way * 0.07 * sin(PI * u) + across * 0.07 * (1.0 - cos(PI * u)))
	out.append_array(_straight([out[-1], out[-1] + Vector2.DOWN.rotated(-0.12 * signf(across.x)) * 0.58]).slice(1))
	return out


static func _lasso(pen: Vector2, way: Vector2, side: float) -> PackedVector2Array:
	var tip := pen + way * 0.5
	var out := _straight([pen, tip])
	var across := way.orthogonal() * side
	for k in range(1, 41):
		var t := -PI * 0.5 + TAU * k / 40.0
		out.append(tip + across * 0.085 + way * cos(t) * 0.115 + across * sin(t) * 0.085 + way * 0.02 * k / 40.0)
	return out


static func _ring_under(pen: Vector2, box: Rect2, half: Vector2, gap: float, side: float) -> PackedVector2Array:
	var centre := Vector2(box.get_center().x, box.end.y + gap + half.y)
	var u := clampf((pen.x - centre.x) / half.x, -0.6, 0.6)
	var from := atan2(-sqrt(1.0 - u * u), u)
	var out := _straight([pen, centre + Vector2.from_angle(from) * half])
	for k in range(1, 61):
		out.append(centre + Vector2.from_angle(from + side * TAU * 1.03 * k / 60.0) * half)
	return out


# ------------------------------------------------------------------------------------------------ a hand that draws it

## How long the wand stands still after this part before it goes on (or, at a Ray's tip, before it lets go).
static func rest_s(some: Array, i: int) -> float:
	var part: Dictionary = some[i]
	if i == some.size() - 1:
		return Tuning.f("casting.beam_hold_s") + 0.2 if part.form == "beam" else 0.0
	if some[i + 1].role == "second":
		return Tuning.f("casting.comma_pause_s") + 0.15
	if some[i + 1].form == "mark" and Recognizer.ends_going_down(part.points):
		return 0.22          # (stop, then tick: as the academy's card teaches it)
	return 0.0
