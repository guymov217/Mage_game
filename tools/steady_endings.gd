extends SceneTree
## After pick_pair_endings.gd, which draws every pair at one size: here with a small and a large hand too. Where the shown line is not read at every size,
## the same ending a little longer, shorter or flatter that is, or else another of the ways kept already. None that covers more of the sign.
##   godot --headless --path . -s tools/steady_endings.gd -- <part> <of> <out.json>          (by first sign: several at once)
##   godot --headless --path . -s tools/steady_endings.gd -- join <out.json> ..              into data/book_endings.json
const KEPT := "res://data/book_endings.json"
const SIZES := [0.27, 0.20, 0.235, 0.305, 0.34]          # the first is that of pick_pair_endings.gd and of test_spell_line.gd
const ALONG := [1.0, 0.85, 1.15, 0.75, 1.3, 1.45]
const UP := [1.0, 0.85, 1.15, 0.7, 0.55, 1.3, 1.45]
var T: GDScript
var Line: GDScript
var reader: Recognizer


func _init() -> void:
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred()


func _run() -> void:
	T = load("res://tests/test_spell_line.gd")
	Line = load("res://scripts/ordan/book/spell_line.gd")
	reader = Recognizer.new(GlyphShapes.all_symbols())
	var a := OS.get_cmdline_user_args()
	if a[0] == "join":
		_join(a.slice(1))
	else:
		FileAccess.open(a[2], FileAccess.WRITE).store_string(JSON.stringify(_steady(int(a[0]), int(a[1]))))
	quit()


## At how many of the sizes it is read; 0 if not at the usual one.
func _reads(signs: Array, want: Array, form: String, tail: PackedVector2Array, sizes := SIZES) -> int:
	var n := 0
	for high: float in sizes:
		var r := reader.recognize(T.drawn(signs + [{"role": "ending", "school": "", "form": form, "points": tail}], high), {"symbols": GlyphShapes.all_symbols()})
		if r.ending == form and r.glyphs.map(func(g: RecognitionResult.Glyph) -> String: return g.symbol) == want:
			n += 1
		elif high == SIZES[0]:
			return 0
	return n


func _steady(part: int, of: int) -> Dictionary:
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KEPT))
	var ids := GlyphShapes.all_symbols().map(Grammar.school_for_symbol)
	var out := {}
	var n := [0, 0]
	for i in range(part, ids.size(), of):
		for b: String in ids:
			for form: String in (Grammar.ending_ids() if ids[i] != b else []):
				if form in ["echo", "burst"]:
					continue
				var key := "%s+%s %s" % [ids[i], b, form]
				var some: Array = Line.parts(ids[i], b, form)
				var shown: PackedVector2Array = some.pop_back().points
				var want := [String(Grammar.school(ids[i]).symbol), String(Grammar.school(b).symbol)]
				if _reads(some, want, form, shown, [SIZES[1], SIZES[-1]]) == 2:
					continue
				n[0] += 1
				var sign: PackedVector2Array = some[-1].points
				var pen := sign[-1]
				var ways := []          # [what is kept, its line, how far from what is shown now]
				var now: Variant = kept.get(key, "%s %s" % [b, form])
				if now is Dictionary:
					now = now.of
				Line._chosen[key] = now
				var plain: PackedVector2Array = Line.ending_of(b, form, ids[i])
				for x: float in ALONG:
					for y: float in UP:
						var p := PackedVector2Array()
						for q in plain:
							p.append(pen + q * Vector2(x, y))
						ways.append([{"of": now, "by": [x, y]}, p, absf(log(x)) + absf(log(y))])
				for name_: String in kept:
					if name_.begins_with("%s %s~" % [b, form]):
						Line._chosen[key] = name_
						var p := PackedVector2Array()
						for q: Vector2 in Line.ending_of(b, form, ids[i]):
							p.append(pen + q)
						ways.append([name_, p, 0.35])
				var other: Array = Line.ways_of(form, sign)
				for w in other.size():
					ways.append([w, other[w], 0.5])
				var best := _reads(some, want, form, shown)
				var near := INF
				for w: Array in ways:
					if w[2] >= near and best == SIZES.size() or Line._crowding(w[1], sign) > Line._crowding(shown, sign) + 0.03:
						continue
					var k := _reads(some, want, form, w[1])
					var cut := PackedVector2Array()          # (as the hand's book has it)
					for q: Vector2 in w[1]:
						cut.append(q - pen)
					cut = Line.short(cut, b, form)
					for j in cut.size():
						cut[j] += pen
					if (k > best or k == best and near < INF and w[2] < near) and _reads(some, want, form, cut, [SIZES[0]]) == 1:
						best = k
						near = w[2]
						out[key] = w[0]
				n[1] += int(best < SIZES.size())
	print("STEADY not at every size: %d, now: %d" % n)
	return out


func _join(from: PackedStringArray) -> void:
	var kept: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(KEPT))
	for path in from:
		kept.merge(JSON.parse_string(FileAccess.get_file_as_string(path)), true)
	var keys := kept.keys()
	keys.sort()
	FileAccess.open(KEPT, FileAccess.WRITE).store_string("{\n" + ",\n".join(keys.map(func(k: String) -> String: return "%s: %s" % [JSON.stringify(k), JSON.stringify(kept[k])])) + "\n}\n")
