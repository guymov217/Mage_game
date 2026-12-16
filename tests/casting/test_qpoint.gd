extends OrdanTest
## $Q itself (QPointRecognizer, docs/DESIGN.md "איך מזהים סמל: החלטה טכנית"): a template matches itself with score 1,
## the score does not depend on where, how big or in which direction the glyph is drawn, and the score mapping is
## monotonic and invertible.


func test_template_matches_itself() -> void:
	var q := GlyphBank.recognizer()
	for sym: String in GlyphBank.launch_symbols():
		var path := GlyphBank.canonical_path(sym)
		var r := q.recognize(path, {"labels": GlyphBank.launch_symbols()})
		eq(r["label"], sym, "canonical %s" % sym)
		at_least(float(r["score"]), 0.98, "canonical %s scores ~1" % sym)


func test_position_size_direction_invariance() -> void:
	var q := GlyphBank.recognizer()
	var syms := GlyphBank.launch_symbols()
	for sym: String in syms:
		var path := GlyphBank.canonical_path(sym)
		var base: float = q.recognize(path, {"labels": syms})["score"]
		var moved := PackedVector2Array()
		for p in path:
			moved.append(p * 237.0 + Vector2(512.0, 301.0))
		var r := q.recognize(moved, {"labels": syms})
		eq(r["label"], sym, "%s moved and scaled" % sym)
		near(float(r["score"]), base, 0.01, "%s score after moving and scaling" % sym)
		var rev := path.duplicate()
		rev.reverse()
		var r2 := q.recognize(rev, {"labels": syms})
		eq(r2["label"], sym, "%s drawn the other way round" % sym)
		at_least(float(r2["score"]), 0.85, "%s reversed still matches" % sym)


func test_score_mapping() -> void:
	var q := GlyphBank.recognizer()
	near(q.score_from_distance(0.0), 1.0, 1e-6, "distance 0 -> score 1")
	var prev := 1.0
	for k in range(1, 20):
		var d := float(k) * 2.0
		var s := q.score_from_distance(d)
		check(s <= prev, "score falls as the distance grows")
		prev = s
		if s > 0.0 and s < 1.0:
			near(q.distance_for_score(s), d, 1e-3, "distance_for_score inverts score_from_distance")
	near(q.score_from_distance(q.distance_for_score(0.0)), 0.0, 1e-6, "zero score")
	# head hit: a stricter reading never scores higher
	check(q.score_from_distance(5.0, 1.25) <= q.score_from_distance(5.0, 1.0), "strictness lowers the score")


func test_mirror_needs_a_margin() -> void:
	# a C drawn as its mirror image is still C (polarity MIRRORED), but a plain C is never called mirrored
	var q := GlyphBank.recognizer()
	var path := GlyphBank.canonical_path("C")
	var r := q.recognize(path, {"labels": GlyphBank.launch_symbols()})
	check(not bool(r["mirrored"]), "a plain C is not mirrored")
	var mir := PackedVector2Array()
	for p in path:
		mir.append(Vector2(1.0 - p.x, p.y))
	var r2 := q.recognize(mir, {"labels": GlyphBank.launch_symbols()})
	eq(r2["label"], "C", "the mirror image of C")
	check(bool(r2["mirrored"]), "is read as mirrored")
