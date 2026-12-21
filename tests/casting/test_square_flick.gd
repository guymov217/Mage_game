extends OrdanTest
## The Lecture Hall striker needs an Earth Bolt. The last short section
## of a square started midway along a side used to turn it into a Mark.


func _stroke(seed_value: int, ending: String, extra: Dictionary = {}) -> Stroke:
	var spec := {"symbols": ["square"], "ending": ending, "events": true,
		"noise": 0.15, "size": 0.31, "hz": 120, "screen": Vector2(1600, 900)}
	spec.merge(extra, true)
	return StrokeSynth.new(seed_value).draw(spec)


func test_square_mid_side_flick() -> void:
	var reader := Recognizer.new(GlyphBank.launch_symbols() + GlyphBank.academy_symbols())
	for ending: String in ["bolt", "beam"]:
		for opts: Dictionary in [{}, {"polarity": "mirrored"}, {"charge_s": 0.25}]:
			var r := reader.recognize(_stroke(7181, ending, opts))
			eq(r.subject().school, "earth")
			eq(r.ending, ending, "the closing edge is part of the square")
			eq(r.quality, RecognitionResult.Quality.CLEAN)
			near(r.charge_s, float(opts.get("charge_s", 0.0)), 0.025, "charge at the join")
	var pair := reader.recognize(_stroke(7181, "bolt", {"symbols": ["wave", "square"]}))
	eq(pair.subject().school, "water")
	eq(pair.payload().school, "earth")
	eq(pair.ending, "bolt")


func test_square_keeps_a_real_tick() -> void:
	var reader := Recognizer.new(GlyphBank.launch_symbols() + GlyphBank.academy_symbols())
	# A square ending down needs the pause or a modifier loop. A square
	# ending across can lead straight into its tick.
	for opts: Dictionary in [{"charge_s": 0.25}, {"loops": 1}]:
		var r := reader.recognize(_stroke(7181, "mark", opts))
		eq(r.subject().symbol, "square")
		eq(r.ending, "mark")
		eq(r.subject().loops, int(opts.get("loops", 0)))
		near(r.charge_s, float(opts.get("charge_s", 0.0)), 0.025)
	var direct := reader.recognize(_stroke(7182, "mark", {"tick_pause_s": 0.0}))
	eq(direct.subject().symbol, "square")
	eq(direct.ending, "mark", "an unpaused tick after a complete square")
