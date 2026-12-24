extends OrdanTest
## Bolt or Beam (Ray) by the hold at the end of a flick (docs/tech/glyph_reading.md A1, A2): a release before the hold
## ring is full is a Bolt, one after it a Beam, and the hand that holds may tremble, drift and slip.

const HumanHand := preload("res://tests/casting/human_hand.gd")

var _reader: Recognizer


func _read(seed_: int, spec: Dictionary) -> Dictionary:
	if _reader == null:
		_reader = Recognizer.new()
	var hand = HumanHand.new(seed_)
	var out := {}
	for symbol: String in GlyphBank.launch_symbols():
		for left: bool in [false, true]:
			var s := {"symbol": symbol, "ending": "beam", "level": 0.0, "gain": 1.0, "slip_px": 0.0, "drift_px_s": 0.0,
				"blend": false, "end_curl": false, "flick_deg": 135.0 if left else 45.0}
			s.merge(spec, true)
			var got := _reader.recognize(hand.draw(s)).ending
			out[got] = int(out.get(got, 0)) + 1
	return out


func test_a_release_before_the_ring_is_full_is_a_bolt() -> void:
	for dwell: float in [0.05, 0.2, 0.35, 0.45]:
		var got := _read(5, {"dwell_s": dwell})
		eq(int(got.get("beam", 0)), 0, "released after %.2f s: %s" % [dwell, got])
		at_least(float(got.get("bolt", 0)), 33.0, "released after %.2f s: %s" % [dwell, got])


func test_a_release_after_it_is_a_beam() -> void:
	for dwell: float in [0.1, 0.3]:
		var got := _read(6, {"dwell_s": Tuning.f("casting.beam_hold_s") + dwell})
		at_least(float(got.get("beam", 0)), 33.0, "held %.1f s past the ring: %s" % [dwell, got])


func test_a_slip_or_a_drift_does_not_end_the_hold() -> void:
	for gain: float in [0.5, 1.0, 2.0]:
		for px: float in [6.0, 8.0]:
			for at: float in [0.2, 0.6]:
				var got := _read(7, {"dwell_s": 0.8, "slip_px": px, "slip_at_s": at, "gain": gain})
				at_least(float(got.get("beam", 0)), 32.0, "%.0f px slip at %.1f s, sensitivity %.0f%%: %s" % [px, at, gain * 100.0, got])
		var drift := _read(8, {"dwell_s": 0.8, "drift_px_s": 30.0, "gain": gain})
		at_least(float(drift.get("beam", 0)), 32.0, "a drift of 30 px/s, sensitivity %.0f%%: %s" % [gain * 100.0, drift])
	var stick := _read(9, {"dwell_s": 0.8, "gamepad": true})
	at_least(float(stick.get("beam", 0)), 33.0, "a gamepad's still stick: %s" % stick)


## The ring the player watches is the recognizer's own clock: at every moment of a hold, full means Beam.
func test_the_ring_and_the_reader_agree() -> void:
	var hand = HumanHand.new(10)
	var reader := Recognizer.new()
	var need := Tuning.f("casting.beam_hold_s")
	var wrong := 0
	for symbol: String in ["Z", "wave", "eye", "square", "drop"]:
		var st: Stroke = hand.draw({"symbol": symbol, "ending": "beam", "level": 0.5, "dwell_s": 1.0, "slip_px": 7.0, "slip_at_s": 0.4})
		var last: float = st.duration()
		for back: float in [0.7, 0.5, 0.45, 0.3, 0.1, 0.0]:
			var cut := Stroke.from_dict(st.to_dict())
			while cut.size() > 4 and cut.times[cut.size() - 1] > last - back:
				cut.times.remove_at(cut.size() - 1)
				cut.points.remove_at(cut.size() - 1)
			cut.released_at = last - back
			var r := reader.recognize(cut)
			if r.ending not in ["bolt", "beam"]:
				continue
			var f := StrokeFeatures.new(Stroke.from_net(cut.to_net(), Recognizer.READ_H))
			if (f.final_hold >= need) != (r.ending == "beam"):
				wrong += 1
	eq(wrong, 0, "the ring and the reading differ")
