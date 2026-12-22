extends Node
## One 120 ms loopback arrival trace. The wire carried motion only. These
## host tick counts are fixture data, never trusted input to DuelCommands.
const Commands := preload("res://scripts/duel/duel_commands.gd")
const COUNT := [2,4,4,5,4,4,4,4,4,4,4,3,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,3,5,4,3,4,5,4,1]
const TICKS := [0,4,7,12,15,19,24,27,31,36,39,43,50,51,58,61,65,68,73,76,80,84,88,92,97,101,104,109,113,118,121,125,130,133,137,142,145,149,153,157]
var t


func _arrival() -> Stroke:
	var hand := StrokeSynth.new(94023).draw({"symbol":"M", "ending":"nova", "noise":0.0, "events":true, "charge_s":0.65})
	var s := Stroke.new()
	s.screen_size = get_viewport().get_visible_rect().size
	s.crosshair = s.screen_size * 0.5
	s.add(s.crosshair, 0.0)
	for i in COUNT.size():
		for k in range(1, COUNT[i] + 1):
			var j := s.size()
			var rel := (hand.points[j] - hand.points[j-1]) / hand.screen_height()
			s.add(s.points[-1] + rel * s.screen_height(), lerpf(TICKS[maxi(0, i-1)] / 120.0, TICKS[i] / 120.0, float(k) / COUNT[i]))
	s.released_at = TICKS[-1] / 120.0
	return s


func test_late_ring_turn_preserves_one_held_fire_nova() -> void:
	var s := _arrival()
	var reader := Recognizer.new()
	var before := reader.recognize(s)
	var raw := StrokeFeatures.new(Stroke.from_net(s.to_net(), Recognizer.READ_H))
	if not t.check(s.size() == 79 and raw.stops.size() == 1 and is_equal_approx(raw.stops[0].dur, 0.59),
			"all movements arrived with a real 590 ms stop"):
		return
	var points := s.points.duplicate()
	var times := s.times.duplicate()
	var up := s.released_at
	Commands._spread_held_opening(s, reader)
	var after := reader.recognize(s)
	var spec := Grammar.compose(after)
	var fixed := StrokeFeatures.new(Stroke.from_net(s.to_net(), Recognizer.READ_H))
	print("RING_REPLAY ", before.ending, " -> ", after.ending, " glyphs=", after.glyphs.size(),
			" hold=", after.charge_s, " accuracy=", before.accuracy, "/", after.accuracy)
	t.check(after.glyphs.size() == 1 and spec.subject == "fire" and spec.form == "nova" and spec.payload.is_empty(),
			"the enclosing ring is not a second glyph")
	t.check(s.points == points and s.released_at == up and s.times.slice(0,50) == times.slice(0,50)
			and s.times[-1] == times[-1] and fixed.stops == raw.stops and fixed.final_hold == raw.final_hold,
			"same coordinates, complete glyph, pause, exit direction and release")
	t.check(is_equal_approx(after.charge_s, raw.stops[0].dur) and is_equal_approx(after.accuracy, before.accuracy),
			"measured hold and original glyph confidence")
	for i in range(50, s.size()):
		t.check(s.times[i] > s.times[i-1] and absf(s.times[i] - times[i]) <= Commands.OPENING_LIMIT_S,
				"ordered ring, no movement over one input interval")


func test_a_real_second_symbol_remains_a_second_symbol() -> void:
	var reader := Recognizer.new()
	for symbol: String in ["C","spiral","square","wave"]:
		var s := StrokeSynth.new(94023).draw({"symbols":["M",symbol], "ending":"burst",
				"comma_s":0.65, "noise":0.0, "events":true})
		s.times[1] = 0.0
		s.times[2] = 0.0
		var times := s.times.duplicate()
		var before := reader.recognize(s)
		Commands._spread_held_opening(s, reader)
		var after := reader.recognize(s)
		t.check(before.glyphs.size() == 2 and before.ending == "burst", "real comma before " + symbol)
		t.check(s.times == times and before.to_dict() == after.to_dict(), "unchanged combination " + symbol)


func test_no_invented_ring_after_a_discontinuity_or_missing_enclosure() -> void:
	var reader := Recognizer.new()
	for mode in ["gap","flat","irregular","uneven_glyph"]:
		var s := _arrival()
		if mode == "gap":
			for i in range(61, s.size()):
				s.times[i] += 0.18
			s.released_at += 0.18
		elif mode == "flat":
			for i in range(48, s.size()):
				s.points[i] = s.points[47] + Vector2.RIGHT * (i-47) * 8.0
		elif mode == "uneven_glyph":
			for i in range(1, 24):
				s.times[i] = maxf(0.0, s.times[i] - 0.004 * mini(i, 24 - i))
		else:
			for i in range(50, 61):
				s.times[i] = lerpf(s.times[49],s.times[50],0.1)
		var times := s.times.duplicate()
		Commands._spread_held_opening(s, reader)
		t.check(s.times == times, "preserve " + mode)
