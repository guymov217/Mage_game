extends OrdanTest
## A flick is not swallowed into a Burst (docs/tech/glyph_reading.md A4, A5, D1): not by the small spring back at its
## end, not because a sloppy glyph and its flick look like some other symbol; and a form the reader is not sure of comes
## out crumbled, never as a confident other spell.

const HumanHand := preload("res://tests/casting/human_hand.gd")


func test_a_spring_back_does_not_lose_the_flick() -> void:
	var reader := Recognizer.new()
	for blend: bool in [false, true]:
		var hand = HumanHand.new(41)
		var right := 0
		var got := {}
		for symbol: String in GlyphBank.launch_symbols():
			for deg: float in [45.0, 135.0]:
				var st: Stroke = hand.draw({"symbol": symbol, "ending": "bolt", "level": 0.5, "gain": 1.0, "flick_deg": deg,
					"end_curl": true, "blend": blend})
				var e := reader.recognize(st).ending
				right += int(e == "bolt")
				got[e] = int(got.get(e, 0)) + 1
		at_least(float(right), 30.0 if blend else 32.0, "curled flicks read as Bolts, of 34 (rounded corner %s): %s" % [blend, got])


func test_an_imbue_keeps_its_way_back() -> void:
	# the hook's short way back is no spring back
	var reader := Recognizer.new()
	var synth := StrokeSynth.new(8)
	var right := 0
	for symbol: String in GlyphBank.launch_symbols():
		right += int(reader.recognize(synth.draw({"symbol": symbol, "ending": "imbue", "noise": 0.2})).ending == "imbue")
	at_least(float(right), 13.0, "imbues of 17")


func test_a_glyph_drawn_whole_keeps_its_last_line() -> void:
	# a Z's last bar, a wave's last rise and an hourglass's closing line leave no flick behind them
	var reader := Recognizer.new()
	var hand = HumanHand.new(43)
	var right := 0
	var all := 0
	for symbol: String in GlyphBank.launch_symbols():
		for i in 6:
			all += 1
			right += int(reader.recognize(hand.draw({"symbol": symbol, "ending": "burst", "level": 0.5})).ending == "burst")
	at_least(float(right) / float(all), 0.98, "careful glyphs stay Bursts (%d of %d)" % [right, all])


func test_an_unsure_form_crumbles_and_says_so() -> void:
	var reader := Recognizer.new()
	var hand = HumanHand.new(47)
	var unsure := 0
	for i in 24:
		for symbol: String in GlyphBank.launch_symbols():
			var r := reader.recognize(hand.draw({"symbol": symbol, "ending": ["burst", "rune", "bolt", "wall"][i % 4], "level": 1.5}))
			if r.unclear & RecognitionResult.UNCLEAR_ENDING:
				unsure += 1
				check(r.quality in [RecognitionResult.Quality.CRUMBLE, RecognitionResult.Quality.BACKFIRE], "unsure is never clean")
				check(r.ending_runner_up != "" and r.ending_runner_up != r.ending, "and names the other form")
				check(not ("bolt" in [r.ending, r.ending_runner_up] and "beam" in [r.ending, r.ending_runner_up]),
					"Bolt and Beam are never unsure: the ring told")
				eq(int(r.to_dict()["unclear"]), r.unclear, "the result carries it")
	at_least(float(unsure), 1.0, "the sloppy hand has some")
	at_most(float(unsure), 16.0, "and few, of 408")
