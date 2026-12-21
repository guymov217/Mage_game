extends OrdanTest
## A diagonal flick from the notch of a heart used to steal its last lobe
## as the downstroke of a Mark. Exercise the full academy vocabulary.


func _stroke(hand: StrokeSynth, symbol: String, ending: String, noise: float) -> Stroke:
	return hand.draw({"symbol": symbol, "ending": ending, "noise": noise, "size": 0.31,
			"events": true, "hz": 120, "screen": Vector2(1600, 900)})


func test_notch_preserves_the_flick_and_an_intentional_tick() -> void:
	var reader := Recognizer.new(GlyphBank.launch_symbols() + GlyphBank.academy_symbols())
	for ending: String in ["bolt", "beam", "mark"]:
		var stroke := _stroke(StrokeSynth.new(9277), "heart", ending, 0.0)
		var r := reader.recognize(stroke)
		eq(r.subject().symbol, "heart", "close the heart before reading " + ending)
		eq(r.ending, ending, "read the actual tail of the heart")
		eq(r.quality, RecognitionResult.Quality.CLEAN, "no spurious mixture")
		var limited := reader.recognize(stroke, {"symbols": ["omega", "two_bars"]})
		check(limited.subject().symbol in ["omega", "two_bars"], "closure cannot unlock forbidden symbols")


func test_ink_vault_heart_retries() -> void:
	var reader := Recognizer.new(GlyphBank.launch_symbols() + GlyphBank.academy_symbols())
	var hand := StrokeSynth.new(7181)
	# One continuous deterministic sequence through the bird, leech and sluice.
	for symbol: String in ["star", "heart", "Z", "square", "heart", "heart", "heart", "heart"]:
		var stroke := _stroke(hand, symbol, "raise" if symbol == "square" else "bolt", 0.2)
		if symbol == "heart":
			var r := reader.recognize(stroke)
			check(r.subject().school == "life" and r.ending == "bolt" and r.quality == RecognitionResult.Quality.CLEAN,
					"a Life Bolt should not become an inverted mixed Mark")
