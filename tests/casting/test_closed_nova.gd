extends OrdanTest
## Drawing a loop in the same direction as a closed glyph must not merge
## both outlines into one spiral. The genuine spiral still winds freely.


class WithoutJoin extends Recognizer:
	func _closed_ring_join(_pts: PackedVector2Array, _cum: PackedFloat32Array, _total: float, _cut: int) -> int:
		return -1


func _lengths(pts: PackedVector2Array) -> PackedFloat32Array:
	var cum := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		cum.append(cum[-1] + pts[i].distance_to(pts[i - 1]))
	return cum


func _around(glyph: PackedVector2Array, turn: float) -> PackedVector2Array:
	var path := glyph.duplicate()
	var box := Recognizer._bbox(glyph)
	var mid := box.get_center()
	var tip := glyph[-1] - mid
	for i in range(1, 61):
		var u := float(i) / 60.0
		var r := lerpf(tip.length(), box.size.length() * 0.60, minf(1.0, u * 5.0))
		path.append(mid + tip.normalized().rotated(turn * TAU * 1.08 * u) * r)
	return path


func test_closed_outlines_can_run_straight_into_the_ring() -> void:
	var reader := Recognizer.new()
	var count := 0
	for sym: String in ["drop", "triangle", "square"]:
		var shape := GlyphBank.canonical_path(sym)
		for turn: float in [-1.0, 1.0]:
			var path := _around(shape, turn)
			var cum := _lengths(path)
			var end := shape.size() - 1
			if not reader._curls_on(path, end):
				continue
			count += 1
			# The grid need not land exactly on the joint.
			var split := reader._closed_ring_join(path, cum, cum[-1], end - 1)
			check(absi(split - end) <= 1, "%s closes before the outer ring" % sym)
	eq(count, 3, "each glyph has one winding that looks like a continuous curl")


func test_no_spiral_template_supplies_a_ring_in_either_direction() -> void:
	var reader := Recognizer.new()
	var limits := Tuning.arr("ending.nova_deep_cuts")
	var accepted := []
	for flat: Array in GlyphBank.info("spiral").templates:
		var pts := GlyphBank._unpack(flat)
		for direction in 2:
			if direction == 1:
				pts.reverse()
			var cum := _lengths(pts)
			var u := float(limits[0])
			while u <= float(limits[1]) + 1e-6:
				var k := Recognizer._index_at(cum, u * cum[-1])
				if k >= 6 and k <= pts.size() - 10 and reader._closed_ring_join(pts, cum, cum[-1], k) >= 0:
					accepted.append([direction, k])
				u += float(limits[2])
	eq(accepted, [], "neither an outward nor an inward spiral is a closed glyph with a larger ring")


func test_the_second_closed_symbol_and_nova_survive_the_wire() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(book)
	var server := Recognizer.new(book)
	var s := StrokeSynth.new(12).draw({"symbols": ["heart", "drop"], "ending": "nova", "size": 0.21,
			"noise": 0.16, "speed": 1.12, "comma_s": 0.55, "events": true, "hz": 120, "screen": Vector2(1600, 900)})
	var read := reader.recognize(s)
	if check(read.glyphs.size() == 2, "the comma starts a second glyph"):
		eq(read.subject().symbol, "heart")
		eq(read.payload().symbol, "drop")
	eq(read.ending, "nova")
	eq(read.quality, RecognitionResult.Quality.CLEAN)
	check(not (reader.last_parts.tail as PackedVector2Array).is_empty(), "the actual loop is kept")
	var wire := server.recognize(Stroke.from_net(s.to_net(), Recognizer.READ_H))
	eq(read.to_dict(), wire.to_dict(), "the server chooses the same two schools and ring")


func test_other_endings_keep_the_previous_verdict() -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(book)
	var prior := WithoutJoin.new(book)
	var hand := StrokeSynth.new(3274)
	for symbol: String in ["spiral", "eye", "drop", "hourglass", "square", "crescent"]:
		for form: String in ["burst", "bolt", "beam", "wall", "rune", "raise", "imbue", "mark", "tether", "orbit"]:
			var st := hand.draw({"symbol": symbol, "ending": form, "noise": 0.32, "size": 0.23, "events": true, "hz": 120})
			eq(reader.recognize(st).to_dict(), prior.recognize(st).to_dict(), "preserve the full reading of %s %s" % [symbol, form])
