extends Node
## What the books show is what the recognizer reads: the shown line of every school with every ending, and of many pairs, drawn at a
## hand's speed without any shake, comes out as exactly that spell.
const Line := preload("res://scripts/ordan/book/spell_line.gd")
const PAIRS := 160
const HZ := 120.0
var t
var _reader: Recognizer


static func drawn(some: Array, high := 0.27) -> Stroke:
	var screen := Vector2(1600, 900)
	var st := Stroke.new()
	st.screen_size = screen
	st.crosshair = screen * 0.5
	st.caster_screen = Vector2(screen.x * 0.5, screen.y * 0.845)
	var box := Line.bounds(Line.whole(some))
	var k := high * screen.y
	var at := screen * 0.5 - box.get_center() * k
	var now := 0.0
	for i in some.size():
		var points: PackedVector2Array = some[i].points
		var flick: bool = some[i].form in ["bolt", "beam", "wall", "rune", "raise", "imbue", "nova"]
		var pace := (2.6 if flick else 1.25) * screen.y / HZ
		if st.size() == 0:
			st.add(at + points[0] * k, 0.0)
		var ahead := pace
		for j in range(1, points.size()):
			var a := at + points[j - 1] * k
			var b := at + points[j] * k
			var long := a.distance_to(b)
			while ahead <= long:
				now += 1.0 / HZ
				st.add(a.lerp(b, ahead / maxf(long, 0.001)), now)
				ahead += pace
			ahead -= long
		now += 1.0 / HZ
		st.add(at + points[-1] * k, now)
		for n in roundi(Line.rest_s(some, i) * HZ):
			now += 1.0 / HZ
			st.add(at + points[-1] * k, now)
	st.released_at = now + 0.5 / HZ
	return st


func _said(some: Array) -> Array:
	if _reader == null:
		_reader = Recognizer.new(GlyphShapes.all_symbols())
	var r := _reader.recognize(drawn(some), {"symbols": GlyphShapes.all_symbols()})
	return [r.glyphs.map(func(g: RecognitionResult.Glyph) -> String: return g.symbol), r.ending, r.ending_runner_up]


func _read(subject: String, payload: String, form: String) -> String:
	var some := Line.parts(subject, payload, form)
	var want := [subject, payload].filter(func(id: String) -> bool: return id != "").map(func(id: String) -> String: return String(Grammar.school(id).symbol))
	var said := _said(some)
	if said[0] == want and said[1] == form:
		return ""
	var also := []          # (which of the other ways would be read right: for whoever mends it)
	var signs := some.filter(func(part: Dictionary) -> bool: return part.role != "ending")
	var ways := Line.ways_of(form, signs[-1].points)
	for i in ways.size():
		var other := _said(signs + [{"role": "ending", "school": "", "form": form, "points": ways[i]}])
		if other[0] == want and other[1] == form:
			also.append(i)
	return "%s / %s (%s), right would be %s of %d" % [" + ".join(said[0]), said[1], said[2], also, ways.size()]


func _forms() -> Array:
	return Grammar.ending_ids().filter(func(id: String) -> bool: return id != "echo")


func _check(cases: Array) -> void:
	var wrong := []
	for c: Array in cases:
		var said := _read(c[0], c[1], c[2])
		if said != "":
			wrong.append(c)
			print("LINE %s + %s / %s was read as %s" % [c[0], c[1], c[2], said])
	t.check(wrong.is_empty(), "%d of %d shown lines are read as another spell" % [wrong.size(), cases.size()])


func test_every_school_with_every_ending() -> void:
	var cases := []
	for symbol: String in GlyphShapes.all_symbols():
		for form: String in _forms():
			cases.append([Grammar.school_for_symbol(symbol), "", form])
	_check(cases)


## ORDAN_EVERY_PAIR=1: each of the 756 pairs with each ending (some minutes), else a good sample. =blades,nova: those with one of these.
func test_many_pairs() -> void:
	if OS.get_environment("ORDAN_EVERY_PAIR") != "":
		await _every_pair()
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 20270101
	var ids := GlyphShapes.all_symbols().map(Grammar.school_for_symbol)
	var forms := _forms()
	var cases := []
	while cases.size() < PAIRS:
		var a: String = ids[rng.randi() % ids.size()]
		var b: String = ids[rng.randi() % ids.size()]
		if a != b:
			cases.append([a, b, forms[cases.size() % forms.size()]])
	_check(cases)


func _every_pair() -> void:
	var wrong := 0
	var read := 0
	var ids := GlyphShapes.all_symbols().map(Grammar.school_for_symbol)
	var only := OS.get_environment("ORDAN_EVERY_PAIR").split(",")
	for a: String in ids:
		for b: String in ids:
			for form: String in (_forms() if a != b else []):
				if only[0] != "1" and a not in only and b not in only and form not in only:
					continue
				read += 1
				var said := _read(a, b, form)
				if said != "":
					wrong += 1
					print("LINE %s + %s / %s was read as %s" % [a, b, form, said])
		await get_tree().process_frame
	t.check(wrong == 0, "%d of %d shown lines are read as another spell" % [wrong, read])


func test_the_shown_sign_is_the_first_template() -> void:
	for symbol: String in GlyphShapes.all_symbols():
		if symbol == "three_loops":          # (shown with wider loops, so that one sees through them; the other tests draw it)
			continue
		var shown := Line.sign_of(Grammar.school_for_symbol(symbol))
		var kept := GlyphBank.canonical_path(symbol)
		var box := Line.bounds(kept)
		var box_shown := Line.bounds(shown)
		var worst := 0.0
		for p in kept:
			var q := (p - box.position) / box.size.length() - Vector2.ZERO
			var near := INF
			for i in range(1, shown.size()):
				near = minf(near, Geometry2D.get_closest_point_to_segment(q + box_shown.position, shown[i - 1], shown[i]).distance_to(q + box_shown.position))
			worst = maxf(worst, near)
		t.check(worst < 0.02, "%s is shown as the recognizer knows it (off by %.3f of its size)" % [symbol, worst])
