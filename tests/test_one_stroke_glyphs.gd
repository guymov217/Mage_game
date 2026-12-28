extends Node
## Check each drawing the pupil actually follows. Crossing an earlier stroke at
## one point is fine. Following its line for a second time in either direction
## is not. Geometry is relative to the longer side of the drawing's bounds.
const EPS := 0.00001
const NEAR := 0.006
const RUN := 0.028
const PARALLEL := 0.978 # Within twelve degrees, allowing polygonal arcs.
var t


func _issue(path: PackedVector2Array) -> String:
	if path.size() < 2:
		return "no stroke"
	var bounds := Rect2(path[0], Vector2.ZERO)
	for point: Vector2 in path:
		if not point.is_finite():
			return "pen lift or non-finite coordinate"
		bounds = bounds.expand(point)
	var side := maxf(bounds.size.x, bounds.size.y)
	if side <= EPS:
		return "no extent"
	var p := PackedVector2Array()
	for point: Vector2 in path:
		var pos := (point - bounds.position) / side
		if p.is_empty() or pos.distance_to(p[-1]) > EPS:
			p.append(pos)
	var near_run := 0.0
	for i in range(1, p.size()):
		var origin := p[i-1]
		var length := origin.distance_to(p[i])
		var axis := origin.direction_to(p[i])
		var spans: Array[Vector2] = []
		for j in range(1, i):
			var a := p[j-1] - origin
			var b := p[j] - origin
			if absf(axis.dot(a.direction_to(b))) < PARALLEL:
				continue
			# Clip the old segment's projection to this edge. Shared endpoints
			# and the two tips of a properly closed circle have no shared length.
			var x := axis.dot(a)
			var y := axis.dot(b)
			var lo := maxf(0.0, minf(x, y))
			var hi := minf(length, maxf(x, y))
			if hi-lo <= EPS:
				continue
			var offset := axis.cross(a)
			var slope := axis.cross(b-a) / (y-x)
			var away := maxf(absf(offset + slope * (lo-x)), absf(offset + slope * (hi-x)))
			if away <= EPS:
				return "repeated line at edges %d and %d" % [j,i]
			if away <= NEAR:
				spans.append(Vector2(lo,hi))
		# Merge spans before counting them. A stroke that crossed multiple
		# earlier edges must never count the same stretch of ink twice.
		spans.sort()
		var cursor := 0.0
		for interval: Vector2 in spans:
			if interval.x > cursor + NEAR:
				near_run = 0.0
			near_run += maxf(0.0, interval.y - maxf(cursor,interval.x))
			cursor = maxf(cursor,interval.y)
			if near_run >= RUN:
				return "follows an earlier stroke at edge %d" % i
		if length-cursor > NEAR:
			near_run = 0.0
	return ""


func test_retracing_check_accepts_crossings_and_closed_loops() -> void:
	var cross := PackedVector2Array([Vector2.ZERO,Vector2.ONE,Vector2.RIGHT,Vector2.DOWN])
	var loop := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN,Vector2.ZERO])
	var back := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2(0.71,0.0),Vector2(0.2,0.0)])
	var again := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2(0.6,0.0)])
	var close := PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2(1,0.004),Vector2(0.35,0.004)])
	t.check(_issue(cross).is_empty(), "crossing at a point")
	t.check(_issue(loop).is_empty(), "closed outline")
	t.check(not _issue(back).is_empty(), "return over part of a line")
	t.check(not _issue(again).is_empty(), "a second pass in the original direction")
	t.check(not _issue(close).is_empty(), "near retrace with unequal sampling")
	t.check(not _issue(PackedVector2Array([Vector2.ZERO,Vector2.INF,Vector2.ONE])).is_empty(), "no pen lift")


func test_every_school_uses_a_single_unrepeated_path() -> void:
	var seen := {}
	for symbol: String in GlyphShapes.all_symbols():
		var school := GlyphBank.school_of(symbol)
		t.check(not school.is_empty() and not seen.has(school), "one glyph per school " + school)
		seen[school] = true
		var dense := GlyphShapes.build(symbol)
		var compact := GlyphBank.canonical_path(symbol)
		var old := GlyphBank.legacy_path(symbol)
		if symbol in ["Y","plus","T","eye"]:
			t.check(old.size() > 1 and old != compact, "old drawing remains available " + symbol)
			t.check(not _issue(old).is_empty(), "negative control catches old overdraw " + symbol)
		var paths := {"example":dense, "normalized":compact, "stencil":QPointRecognizer.resample(compact,48)}
		for mode: String in paths:
			var issue := _issue(paths[mode])
			t.check(issue.is_empty(), "%s %s %s %s" % [school,symbol,mode,issue])
	t.eq(seen.size(), 28, "all schools")
