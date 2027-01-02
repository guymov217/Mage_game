extends Node
## The drawn spell in both books: it is seen on every cloth, no two strokes run into each other, and it stands up whole in time and in
## the order of the hand.
const Paint := preload("res://scripts/ordan/book/book_paint.gd")
const Cloth := preload("res://scripts/ordan/book/spell_cloth.gd")
const Line := Paint.Line
const Book := preload("res://scripts/ordan/book/grimoire.gd")
const FORMS := ["bolt", "beam", "wall", "burst", "nova", "rune", "raise", "imbue", "mark", "tether", "orbit"]
const GAP := 2.0                                   # cells
var t


static func _light(c: Color) -> float:
	var l := c.srgb_to_linear()
	return 0.2126 * l.r + 0.7152 * l.g + 0.0722 * l.b


static func contrast(a: Color, b: Color) -> float:
	var x := _light(a)
	var y := _light(b)
	return (maxf(x, y) + 0.05) / (minf(x, y) + 0.05)


func test_every_sign_is_seen_on_its_cloth() -> void:
	var low := [INF, ""]
	var low_brass := [INF, ""]
	t.eq(Paint.SCHOOLS.size(), 28, "28 schools have a cloth")
	for s: String in Paint.SCHOOLS:
		var a := contrast(Paint.CREAM, Paint.cloth(s))
		var b := contrast(Paint.ARROW, Paint.cloth(s))
		low = [a, s] if a < low[0] else low
		low_brass = [b, s] if b < low_brass[0] else low_brass
		t.check(a >= 5.0, "%s: cream on its cloth %.2f" % [s, a])
		t.check(b >= 3.5, "%s: brass on its cloth %.2f" % [s, b])
	print("CLOTHS least cream %s, least brass %s" % [low, low_brass])


## How near a stroke comes to another (or to itself) without meeting it: the cells left free between the two, INF when they never pass.
static func gap(a: PackedVector2Array, pen_a: float, b: PackedVector2Array, pen_b: float, same: bool) -> float:
	var p := _even(a)
	var q := p if same else _even(b)
	var pen := (pen_a + pen_b) * 0.5
	var least := INF
	for i in range(0, p.size()):
		for j in range(i + ceili(pen * 2.2) if same else 0, q.size()):
			var d := p[i].distance_to(q[j])
			if d >= pen + GAP:
				continue
			# Downhill from here: do the two really meet, or only pass?
			var x := i
			var y := j
			var moved := true
			while moved:
				moved = false
				for step: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
					var u := x + step.x
					var v := y + step.y
					if u < 0 or v < 0 or u >= p.size() or v >= q.size() or (same and v <= u):
						continue
					if p[u].distance_to(q[v]) < d - 0.0001:
						d = p[u].distance_to(q[v])
						x = u
						y = v
						moved = true
			if d > pen * 0.55 and (same or y > 0):          # (at its very beginning it still comes off the sign)
				least = minf(least, d - pen)
	return least


## The ending from where it has left the sign's last point.
static func _after(p: PackedVector2Array, pen: Vector2, far: float) -> PackedVector2Array:
	var q := _even(p)
	for i in q.size() - 2:
		if q[i].distance_to(pen) > far:
			return q.slice(i)
	return q.slice(q.size() - 2)


## The same line with a point a cell.
static func _even(p: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array([p[0]])
	var ahead := 1.0
	for i in range(1, p.size()):
		var long := p[i - 1].distance_to(p[i])
		while ahead <= long:
			out.append(p[i - 1].lerp(p[i], ahead / long))
			ahead += 1.0
		ahead -= long
	return out


func test_no_two_strokes_run_together() -> void:
	for size: String in ["page", "hand"]:
		var close := []
		for s: String in Paint.SCHOOLS:
			for which in 2:
				var all := Paint.cloths("fire" if which == 1 else s, s if which == 1 else "", "burst")
				var r := Paint.cut(all, size, which if size == "hand" else -1)
				for l: Dictionary in r.laid:
					if l.cloth.school != s:
						continue
					var free := gap(l.sign, l.pen, l.sign, l.pen, true)
					if free < GAP:
						close.append("%s %.1f" % [s, free])
		t.check(close.is_empty(), "%s: free cells between strokes that do not meet: %s" % [size, close])


func test_every_ending_leaves_its_sign_clear() -> void:
	var close := []
	for s: String in Paint.SCHOOLS:
		for form: String in FORMS:
			if form == "burst":
				continue
			t.check(not Line.ending_of(s, form).is_empty(), "%s %s has its way" % [s, form])
			var r := Paint.cut(Paint.cloths(s, "", form), "page")
			var l: Dictionary = r.laid[0]
			var free := gap(l.sign, l.pen, _after(l.tail, l.sign[-1], l.pen * 2.4), l.pen * 0.8, false)
			if free < GAP:
				close.append("%s %s %.1f" % [s, form, free])
	print("CLOTHS endings that pass nearer than %d cells by their own sign: %d of 280: %s" % [GAP, close.size(), close])
	t.check(close.size() <= 12, "endings that run along their own sign: %s" % [close])


func test_it_stands_up_whole_in_time_and_in_order() -> void:
	for row: Array in [[Paint.cloths("earth", "fire", "wall"), [Paint.SIGN_A, Paint.SIGN_B, Paint.ENDING]], [Paint.cloths("ice", "", "burst"), [Paint.SIGN_A, Paint.ENDING]]]:
		for whole: float in [Cloth.WHOLE_S, Cloth.FIGHT_S]:
			var c := Cloth.new()
			add_child(c)
			c.dress(row[0], "page")
			c.begin(whole)
			var landed := []
			var clock := 0.0
			while c.moving() and clock < 2.0:
				clock += 1.0 / 120.0
				landed += c.tick(1.0 / 120.0)
			t.check(clock <= whole + 1.5 / 120.0, "whole after %.3f s of %.2f" % [clock, whole])
			t.eq(landed, row[1], "the signs come in the order of the hand")
			t.check(c.find_children("*", "MeshInstance3D", true, false).all(func(n: Node3D) -> bool: return n.visible and n.transform.is_equal_approx(Transform3D.IDENTITY)), "and lie in their places")
			c.free()


func test_the_sentence_is_of_this_ending_or_absent() -> void:
	var line := func(form: String) -> String: return Book.sentence({"subject": "earth", "payload": "fire", "outcome": "known", "form": form, "state": "known", "inverse": false, "effect": "", "surface": "stone"})
	t.check(line.call("wall") != "" and line.call("wall") != line.call("bolt"), "the Wall does not tell of the Bolt: " + line.call("wall"))
	t.eq(line.call("rune"), "", "what is not known is not said")


func test_the_name_on_the_page_is_where_one_writes_his_own() -> void:
	Book.record({"subject": "fire", "payload": "water", "form": "bolt", "outcome": "known", "surface": "wood", "effect": "", "trace": PackedVector2Array([Vector2.ZERO, Vector2.ONE])})
	var page := preload("res://scripts/ordan/book/page_view.gd").new()
	add_child(page)
	await get_tree().process_frame
	t.check(page.edit == null, "no open field on the calm page")
	var shown := page.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.visible)
	t.check(shown.all(func(b: Button) -> bool: return not b.disabled and b.text not in ["Rename", "Previous", "Next"]), "only what can be pressed is there")
	(page.find_child("Title", true, false) as Button).pressed.emit()
	if t.check(page.edit != null, "pressing the name opens it for writing"):
		page.edit.text = "Brass ember"
		page.edit.text_submitted.emit(page.edit.text)
		await get_tree().process_frame
		t.eq(Book.title(Book.entries()[0]), "Brass ember", "and it is kept")
		t.eq((page.find_child("Title", true, false) as Button).text, "Brass ember", "and shown")
	page.queue_free()
	await get_tree().process_frame


func test_the_book_shows_the_line_the_recognizer_was_asked_about() -> void:
	var moved := 0
	var ids: Array = Paint.SCHOOLS.keys()
	for a: String in ids:
		for b: String in ids:
			for form: String in FORMS:
				if a == b or form == "burst" or not Line.is_moved(a, b, form):
					continue
				moved += 1
				if moved % 7 != 0:
					continue
				var all := Paint.cloths(a, b, form)
				var l := Paint.lay(all[1], Paint.SPEC.page, Rect2(0, 0, 130, 130))
				var asked: PackedVector2Array = Line.parts(a, b, form)[-1].points
				var off: float = ((l.tail[-1] - l.sign[-1]) / l.k).distance_to(asked[-1] - asked[0])
				t.check(off < 0.01, "%s + %s / %s is drawn another way than it was read (%.2f)" % [a, b, form, off])
	t.check(moved > 300, "%d pairs have a way of their own" % moved)


func test_a_cloth_cut_beforehand_is_the_same_cloth() -> void:
	var all := Paint.cloths("ice", "water", "rune")
	Cloth.warm(all, "page")
	Cloth.warm(all, "list")
	var made := Cloth.prepare(all, "page")
	t.check(made.base is ArrayMesh and made.pieces.size() == 3, "all its pieces are there")
	t.check(Cloth.prepare(all, "page") == made and Cloth.prepare(all, "list").pieces.is_empty(), "and it is cut once")


func test_the_longest_name_is_whole_in_every_language() -> void:
	var was: String = Loc.code()
	var face_of := preload("res://scripts/ordan/hub/hub_fonts.gd")
	for lang: Variant in Loc.LANGS:
		var code: String = lang.code if lang is Dictionary else (lang[0] if lang is Array else lang)
		Loc.apply(code)
		var long := ["", 0.0]
		for a: String in Paint.SCHOOLS:
			for b: String in [""] + Paint.SCHOOLS.keys():
				for form: String in FORMS:
					var line := Book.title({"state": "known", "subject": a, "payload": b if b != a else "", "form": form})
					var w: float = face_of.face(true).get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
					if w > long[1]:
						long = [line, w]
		print("CLOTHS longest name %s: %s, %d of 560 at 20 px" % [code, long[0], long[1]])
		t.check(long[1] <= 560.0, "%s: %s is wider than the leaf" % [code, long[0]])
	Loc.apply(was)
