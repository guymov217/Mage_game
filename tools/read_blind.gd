extends SceneTree
## What the game's recognizer reads in lines somebody drew after the spellbook's covered pages (tests/book_blind.gd).
##   godot --headless --path . -s tools/read_blind.gd -- <lines.json> <folder of the pictures> [answers.json]
##   godot --headless --path . -s tools/read_blind.gd -- answers <out.json>          which spells the pictures show
##   godot --headless --path . -s tools/read_blind.gd -- self <out.json> <folder>    the shown lines themselves, as lines.json for these pictures: all must be read right
## lines.json: {"page_01": [[x, y], [x, y], "rest", [x, y], ..], ..}     x, y from 0 to 1 of the picture's width and height, y down; "rest": here
## the wand stands still a moment (between two signs; at the very end: it is held there). Everything between is one unbroken line.
## "arrow" (may be left out): here the brass ending begins; it is drawn faster, as a hand flicks it out.
## The second sign is drawn from where the first one ended, as the wand does it: where it stands on its own cloth does not matter.
const HZ := 120.0
const SCREEN := Vector2(1600, 900)
const HIGH := 0.27                                 # how large the first sign is drawn, as a share of the screen's height
const PACE := 1.25                                 # the signs, in screen heights a second ..
const FLICK := 2.6                                 # .. the ending ..
static var SLOW := 1.6                             # .. and everything, where nobody says where the ending begins
var Line: GDScript          # (loaded once the autoloads are there)
var Blind: GDScript


func _init() -> void:
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred()


func _run() -> void:
	Line = load("res://scripts/ordan/book/spell_line.gd")
	Blind = load("res://tests/book_blind.gd")
	var a := OS.get_cmdline_user_args()
	if a[0] == "answers":
		_write(a[1], _answers())
	elif a[0] == "self":
		_write(a[1], _self(a[2], a.size() < 4))
	else:
		if OS.get_environment("SLOW") != "":
			SLOW = float(OS.get_environment("SLOW"))
		_read(a)
	quit()


func _write(path: String, what: Variant) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(what, "  "))
	f.close()


func _answers() -> Dictionary:
	var out := {}
	for kind: String in Blind.ORDER:
		for n in Blind.PAIRS.size():
			var r: Array = Blind.of(kind, n)
			out[Blind.name_of(kind, n)] = {"first": r[0], "second": r[1], "ending": r[2], "signs": [_sign(r[0]), _sign(r[1])]}
	return out


static func _sign(school: String) -> String:
	return String(Grammar.school(school).symbol)


static func _size(path: String) -> Vector2:
	return Vector2(Image.load_from_file(path).get_size()) if FileAccess.file_exists(path) else Vector2.ONE


func _self(folder: String, a_mark: bool) -> Dictionary:
	var out := {}
	for kind: String in Blind.ORDER:
		for n in Blind.PAIRS.size():
			var r: Array = Blind.of(kind, n)
			var some: Array = Line.parts(r[0], r[1], r[2])
			var row := []
			var size := _size(folder.path_join(Blind.name_of(kind, n) + ".png"))
			for i in some.size():
				var points: PackedVector2Array = some[i].points
				if some[i].role == "ending" and a_mark:
					row.append("arrow")
				for p in points:
					row.append([p.x * 0.3 + 0.35, (p.y * 0.3 + 0.35) * size.x / size.y])
				if Line.rest_s(some, i) > 0.0:
					row.append("rest")
			out[Blind.name_of(kind, n)] = row
	return out


## The line as a hand would draw it: the signs at an even pace, and out with a flick from the mark "arrow" on (without one: all at the same pace).
func _stroke(row: Array, size: Vector2) -> Stroke:
	var legs: Array[PackedVector2Array] = [PackedVector2Array()]
	var last := [-1, 0]          # (the leg and the point the ending begins at)
	for p: Variant in row:
		if p is Array:
			legs[-1].append(Vector2(p[0], p[1]) * size)
		elif p == "arrow":
			last = [legs.size() - 1, maxi(0, legs[-1].size() - 1)]
		elif not legs[-1].is_empty():
			legs.append(PackedVector2Array())
	var held: bool = legs[-1].is_empty()
	if held:
		legs.pop_back()
	var box := Rect2(legs[0][0], Vector2.ZERO)
	for p in legs[0]:
		box = box.expand(p)
	var k := HIGH * SCREEN.y / maxf(box.size.length(), 0.001)
	var st := Stroke.new()
	st.screen_size = SCREEN
	st.crosshair = SCREEN * 0.5
	st.caster_screen = Vector2(SCREEN.x * 0.5, SCREEN.y * 0.845)
	# (the whole line in the middle of the screen)
	var whole := Rect2(Vector2.ZERO, Vector2.ZERO)
	var at := Vector2.ZERO
	for leg in legs:
		for p in leg:
			whole = whole.expand(at + p - leg[0])
		at += leg[-1] - leg[0]
	var pen := SCREEN * 0.5 - whole.get_center() * k
	var now := 0.0
	st.add(pen, now)
	for i in legs.size():
		var from := pen - legs[i][0] * k
		var t := 0.0          # (how far into the next step of 1/120 s he is)
		for j in range(1, legs[i].size()):
			var one := from + legs[i][j - 1] * k
			var two := from + legs[i][j] * k
			var step := (SLOW if last[0] < 0 else (FLICK if i == last[0] and j > last[1] else PACE)) * SCREEN.y / HZ
			var long := one.distance_to(two) / step
			while t + long >= 1.0 and long > 0.0:
				var n := 1.0 - t
				one = one.move_toward(two, n * step)
				long -= n
				t = 0.0
				now += 1.0 / HZ
				st.add(one, now)
			t += long
		pen = from + legs[i][-1] * k
		now += 1.0 / HZ
		st.add(pen, now)
		var still := 0.0
		if i < legs.size() - 1:
			still = Tuning.f("casting.comma_pause_s") + 0.15
		elif held:
			still = Tuning.f("casting.beam_hold_s") + 0.2
		for n in roundi(still * HZ):
			now += 1.0 / HZ
			st.add(pen, now)
	st.released_at = now + 0.5 / HZ
	return st


func _read(a: PackedStringArray) -> void:
	var lines: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var answers: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[2])) if a.size() > 2 else {}
	var reader := Recognizer.new(GlyphShapes.all_symbols())
	var right := {}
	for key: String in lines:
		var size := _size(a[1].path_join(key + ".png"))
		var r := reader.recognize(_stroke(lines[key], size / size.x), {"symbols": GlyphShapes.all_symbols()})
		var signs := r.glyphs.map(func(g: RecognitionResult.Glyph) -> String: return g.symbol)
		var said := "%s: %s / %s  (next best ending: %s)" % [key, " + ".join(signs.map(func(s: String) -> String: return "%s [%s]" % [Grammar.school_for_symbol(s), s])), r.ending, r.ending_runner_up]
		if answers.has(key):
			var w: Dictionary = answers[key]
			var signs_ok: bool = signs == w.signs
			var ok: bool = signs_ok and r.ending == w.ending
			var kind := key.get_slice("_", 0)
			right[kind] = right.get(kind, [0, 0, 0])
			right[kind][0] += int(ok)
			right[kind][1] += int(signs_ok)
			right[kind][2] += 1
			said = ("RIGHT " if ok else "WRONG ") + said + ("" if ok else "   shown: %s + %s / %s" % [w.first, w.second, w.ending])
		print("READ ", said)
	for kind: String in right:
		print("READ %s: %d of %d whole spells right, both signs right in %d" % [kind, right[kind][0], right[kind][2], right[kind][1]])
