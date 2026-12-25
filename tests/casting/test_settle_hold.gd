extends OrdanTest
## A slip after a long rest belongs to what was drawn before it (docs/tech/glyph_reading.md A2, A3): after a flick it is
## the flick's hold (a Bolt or a Beam), after a bare glyph its charge. Never a charged Burst out of a held flick.

const HumanHand := preload("res://tests/casting/human_hand.gd")


func test_a_held_flick_that_slips_is_never_a_burst() -> void:
	var reader := Recognizer.new()
	var hand = HumanHand.new(21)
	for at: float in [0.45, 0.6, 0.8]:
		for px: float in [6.0, 10.0, 14.0]:
			var got := {}
			for symbol: String in GlyphBank.launch_symbols():
				for left: bool in [false, true]:
					var st: Stroke = hand.draw({"symbol": symbol, "ending": "beam", "level": 0.0, "gain": 1.0, "dwell_s": at + 0.15,
						"slip_px": px, "slip_at_s": at, "drift_px_s": 0.0, "blend": false, "end_curl": false,
						"flick_deg": 135.0 if left else 45.0})
					var e := reader.recognize(st).ending
					got[e] = int(got.get(e, 0)) + 1
			var note := "%.0f px slip after %.2f s: %s" % [px, at, got]
			at_most(float(got.get("burst", 0)), 1.0, note)
			at_least(float(got.get("bolt", 0)) + float(got.get("beam", 0)), 32.0, note)


func test_a_held_glyph_that_slips_is_still_a_charged_burst() -> void:
	var reader := Recognizer.new()
	var synth := StrokeSynth.new(33)
	var right := 0
	var charged := 0
	for symbol: String in GlyphBank.launch_symbols():
		var st := synth.draw({"symbol": symbol, "ending": "burst", "noise": 0.2, "charge_s": 0.7})
		# the hand settles as the button goes up
		var t := st.duration()
		var at := st.points[st.size() - 1]
		for k in 5:
			st.add(at + Vector2(1.6, 0.9) * float(k + 1), t + 0.01 * float(k + 1))
		st.released_at = t + 0.06
		var r := reader.recognize(st)
		right += int(r.ending == "burst" and r.subject().symbol == symbol)
		charged += int(r.charge_s >= 0.6)
	at_least(float(right), 16.0, "a glyph held and slipped stays its Burst")
	at_least(float(charged), 16.0, "and keeps its charge")
