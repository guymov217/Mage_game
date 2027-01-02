extends SceneTree
## After pick_book_endings.gd: every pair of schools with every ending goes through the recognizer. Where the second sign's ending is read
## as something else after this first sign, the next clearest way that is read right is noted in data/book_endings.json:
## "first+second form": the name of another way ("second form~n"), or a number, one of spell_line.gd's ways_of().
##   godot --headless --path . -s tools/pick_pair_endings.gd -- <ways.json>
const T := preload("res://tests/test_spell_line.gd")
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const KEPT := "res://data/book_endings.json"
var reader: Recognizer


func _init() -> void:
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred()


func reads(signs: Array, want: Array, form: String, tail: PackedVector2Array) -> bool:
	var r := reader.recognize(T.drawn(signs + ([{"role": "ending", "school": "", "form": form, "points": tail}] if tail.size() > 1 else [])), {"symbols": GlyphShapes.all_symbols()})
	return r.ending == form and r.glyphs.map(func(g: RecognitionResult.Glyph) -> String: return g.symbol) == want


## As it will be kept: thousandths, from the pen.
static func rounded(p: PackedVector2Array, pen: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in p:
		out.append((q - pen).snappedf(0.001) + pen)
	return out


static func by(p: PackedVector2Array, d: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in p:
		out.append(q + d)
	return out


## The last resort: of many rings (or ticks) of other sizes, the smallest and nearest that is read.
func _search(kept: Dictionary, a: String, b: String, form: String, signs: Array, want: Array, pen: Vector2) -> bool:
	if form not in ["orbit", "mark"]:
		return false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var box := Line.bounds(signs[-1].points)
	var best := INF
	var chosen := PackedVector2Array()
	for i in 900:
		var way: PackedVector2Array
		var cost := 0.0
		if form == "orbit":
			var half := Vector2(rng.randf_range(0.34, 1.1), 0)
			half.y = half.x * rng.randf_range(0.22, 0.48)
			var gap := rng.randf_range(0.02, 0.5)
			var aside := rng.randf_range(-0.5, 0.5)
			way = Line._ring_under(pen, Rect2(box.get_center().x + aside, box.position.y, 0, box.size.y), half, gap, [1.0, -1.0][rng.randi() % 2])
			cost = half.x + gap * 1.5 + absf(aside)
		else:
			var side: float = [1.0, -1.0][rng.randi() % 2]
			var down := rng.randf_range(0.10, 0.34)
			var up := rng.randf_range(0.28, 0.75)
			var foot := pen + Vector2(side, 0).rotated(side * rng.randf_range(0.5, 1.3)) * down
			way = Line._straight([pen, foot, foot + Vector2(side, 0).rotated(-side * rng.randf_range(0.6, 1.25)) * up])
			cost = absf(down - 0.2) + absf(up - 0.42)
		way = rounded(way, pen)
		if cost < best and reads(signs, want, form, way):
			best = cost
			chosen = way
	if chosen.is_empty():
		return false
	var path := []
	for p in chosen:
		path.append([snappedf(p.x - pen.x, 0.001), snappedf(p.y - pen.y, 0.001)])
	kept["%s+%s %s" % [a, b, form]] = path
	print("PAIR found by search: %s + %s / %s  %.2f" % [a, b, form, best])
	return true


func _run() -> void:
	reader = Recognizer.new(GlyphShapes.all_symbols())
	var ways: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KEPT))
	for key: String in kept.keys():
		if "+" in key or "~" in key:
			kept.erase(key)
	var ids := GlyphShapes.all_symbols().map(Grammar.school_for_symbol)
	var n := {"all": 0, "first": 0, "other": 0, "present": 0, "none": 0, "hand": 0}
	for a: String in ids:
		for b: String in ids:
			for form: String in (Grammar.ending_ids() if a != b else []):
				if form == "echo":
					continue
				n.all += 1
				Line._known.clear()
				var signs := Line.parts(a, b, form).filter(func(part: Dictionary) -> bool: return part.role != "ending")
				var want := [String(Grammar.school(a).symbol), String(Grammar.school(b).symbol)]
				var pen: Vector2 = signs[-1].points[-1]
				var way := PackedVector2Array() if form == "burst" else Line.ending_of(b, form)
				if reads(signs, want, form, by(way, pen)):
					if form != "burst" and not reads(signs, want, form, by(Line.short(way, b, form), pen)):
						n.hand += 1
					n.first += 1
					continue
				var found := false
				var some: Array = ways.get(b + " " + form, [])
				for i in some.size():
					var path := PackedVector2Array()
					for p: Array in some[i].path:
						path.append(Vector2(p[0], p[1]).snappedf(0.001))
					if path.size() < 5:
						path = Line._straight(path)
					if reads(signs, want, form, by(path, pen)) and reads(signs, want, form, by(Line.short(path, b, form), pen)):
						var name_ := "%s %s~%d" % [b, form, i]
						kept[name_] = (some[i].path as Array).map(func(p: Array) -> Array: return [snappedf(p[0], 0.001), snappedf(p[1], 0.001)])
						kept["%s+%s %s" % [a, b, form]] = name_
						found = true
						break
				if found:
					n.other += 1
					continue
				var old := Line.ways_of(form, signs[-1].points)
				var order := range(old.size())
				var whole := Line.whole(signs)
				var worth := old.map(func(w: PackedVector2Array) -> float: return Line._crowding(w, whole))
				order.sort_custom(func(x: int, y: int) -> bool: return worth[x] < worth[y])
				for i: int in order:
					if reads(signs, want, form, old[i]):
						kept["%s+%s %s" % [a, b, form]] = i
						found = true
						break
				# (a ring is measured against both signs as one drawing: one that is wide or hangs lower is read after any first sign)
				if not found and form == "orbit":
					var best := INF
					var chosen := PackedVector2Array()
					for box: Rect2 in [Line.bounds(signs[-1].points), Line.bounds(whole)]:
						for half: Vector2 in [Vector2(0.43, 0.14), Vector2(0.49, 0.165), Vector2(0.56, 0.17), Vector2(0.64, 0.19), Vector2(0.75, 0.21), Vector2(0.9, 0.25)]:
							for gap: float in [0.04, 0.09, 0.15, 0.22, 0.3, 0.4]:
								for side: float in [1.0, -1.0]:
									var middle: float = Line.bounds(signs[-1].points).get_center().x
									var ring := rounded(Line._ring_under(pen, Rect2(middle, box.position.y, 0, box.size.y), half, gap, side), pen)
									var cost := half.x + gap * 1.5 + maxf(0.0, box.end.y - Line.bounds(signs[-1].points).end.y) * 1.5
									if cost < best and reads(signs, want, form, ring):
										best = cost
										chosen = ring
					if not chosen.is_empty():
						found = true
						var path := []
						for p in chosen:
							path.append([snappedf(p.x - pen.x, 0.001), snappedf(p.y - pen.y, 0.001)])
						kept["%s+%s %s" % [a, b, form]] = path
						n.ring = n.get("ring", 0) + 1
						continue
				if not found:
					found = _search(kept, a, b, form, signs, want, pen)
					if found:
						n.searched = n.get("searched", 0) + 1
						continue
				n["present" if found else "none"] += 1
				if not found:
					print("PAIR none reads: %s + %s / %s" % [a, b, form])
	print("PAIRS ", n)
	var lines := []
	var keys := kept.keys()
	keys.sort()
	for key: String in keys:
		lines.append("%s: %s" % [JSON.stringify(key), JSON.stringify(kept[key])])
	FileAccess.open(KEPT, FileAccess.WRITE).store_string("{\n" + ",\n".join(lines) + "\n}\n")
	quit()
