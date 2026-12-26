extends OrdanTest
## A close runner-up can turn a correctly read pair into a different spell.
## Test the lines, then the whole cast with all schools competing on both peers.

const BARS := ["X", "two_bars"]


func _pen(path: PackedVector2Array) -> Dictionary:
	var cloud := QPointRecognizer.make_cloud(path)
	return GlyphStructure.contradictions(GlyphStructure.features(cloud.pts), BARS)


func _tilt(path: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in path.size():
		var p := path[i]
		# A narrow, tilted hand, with low-frequency drift on both axes.
		var q := Vector2(0.96 * p.x + 0.06 * p.y + 0.006 * sin(i * 0.45), p.y + 0.004 * cos(i * 0.4))
		out.append(q.rotated(0.25))
	return out


func test_templates_still_work_backwards_mirrored_and_tilted() -> void:
	for sym: String in BARS:
		var other := "X" if sym == "two_bars" else "two_bars"
		var templates: Array = GlyphBank.info(sym).templates
		check(not templates.is_empty(), sym + " has templates")
		for i in templates.size():
			var src := GlyphBank._unpack(templates[i])
			for path: PackedVector2Array in [src, _tilt(src)]:
				for flip in 2:
					for rev in 2:
						var note := "%s template %d, mirror %d, reverse %d" % [sym, i, flip, rev]
						var pen := _pen(path)
						eq(float(pen.get(sym, 0.0)), 0.0, "no penalty for " + note)
						at_least(float(pen.get(other, 0.0)), 0.4, other + " differs from " + note)
						path.reverse()
					for k in path.size():
						path[k].x *= -1.0


func test_open_strokes_and_closed_outlines_do_not_lend_a_false_second_school() -> void:
	# Fire has opposing outer strokes. The middle claw runs with the others.
	# A closed hourglass has the same crossing as Gravity, but returns to its start.
	for sym: String in ["M", "claws", "hourglass", "star", "infinity", "square", "heart"]:
		var path := GlyphBank.canonical_path(sym)
		for hand: PackedVector2Array in [path, _tilt(path)]:
			var pen := _pen(hand)
			for other: String in BARS:
				at_least(float(pen.get(other, 0.0)), 0.9, sym + " contradicts " + other)


func test_noisy_ordered_pairs_keep_their_water_payload_on_both_peers() -> void:
	var symbols := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var local := Recognizer.new(symbols)
	var host := Recognizer.new(symbols)
	var hand := StrokeSynth.new(101)
	for sym: String in ["M", "claws", "X", "two_bars"]:
		for form: String in ["bolt", "beam"]:
			var stroke := hand.draw({"symbols": [sym, "wave"], "ending": form, "size": 0.2, "speed": 1.1,
					"noise": 0.35, "hz": 125.0, "events": true, "comma_s": 0.55, "hold_as_gap": true})
			var note := sym + " + wave / " + form
			var result := local.recognize(stroke)
			var peer := host.recognize(Stroke.from_net(stroke.to_net(), Recognizer.READ_H))
			eq(peer.to_dict(), result.to_dict(), "shared reading for " + note)
			eq(result.quality, RecognitionResult.Quality.CLEAN, "clear first symbol for " + note)
			var cast := Grammar.compose(peer)
			eq([cast.subject, cast.payload, cast.form], [GlyphBank.school_of(sym), "water", form], "delivered " + note)
