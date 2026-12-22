extends Node
## Identical 79 points from two loopback duels. Batch times are recorded
## host physics ticks at 120 Hz. No clock is accepted from the guest.
const Commands := preload("res://scripts/duel/duel_commands.gd")
const COUNT := [2,4,4,5,4,4,4,4,4,4,4,3,1,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,2,3,5,4,3,4,5,4,1]
const LOCAL := [0,4,8,12,16,20,24,28,32,36,40,44,48,49,56,60,64,68,72,76,80,84,88,92,96,100,104,108,112,116,120,124,128,132,136,140,144,148,152,156]
const LAG := [0,3,8,11,15,19,24,27,32,35,39,44,47,52,57,60,64,69,72,76,81,84,89,93,96,100,105,108,112,117,120,124,129,132,136,141,144,148,153,156]
var t


func _arrival(ticks: Array) -> Stroke:
	var hand := StrokeSynth.new(94023).draw({"symbol":"M", "ending":"nova", "noise":0.0, "events":true, "charge_s":0.65})
	var s := Stroke.new()
	s.screen_size = get_viewport().get_visible_rect().size
	s.crosshair = s.screen_size * 0.5
	s.add(s.crosshair, 0.0)
	for i in COUNT.size():
		for k in range(1, COUNT[i] + 1):
			var j := s.size()
			var rel := (hand.points[j] - hand.points[j-1]) / hand.screen_height()
			s.add(s.points[-1] + rel * s.screen_height(), lerpf(ticks[maxi(0, i-1)] / 120.0, ticks[i] / 120.0, float(k) / COUNT[i]))
	s.released_at = ticks[-1] / 120.0
	return s


func test_one_dispatch_is_not_a_persistent_error_after_float32_storage() -> void:
	var reader := Recognizer.new()
	for ticks: Array in [LOCAL, LAG]:
		var s := _arrival(ticks)
		var times := s.times.duplicate()
		var points := s.points.duplicate()
		var release := s.released_at
		var raw := reader.recognize(s)
		var over := 0
		for i in range(1, 47):
			var drift := absf(times[i] - times[47] * i / 47)
			if drift > Commands.OPENING_LIMIT_S:
				over += 1
			t.check(drift <= Commands.OPENING_LIMIT_S + 0.00000005, "only representation error")
		if ticks == LAG:
			t.check(over > 4 and not Grammar.compose(raw).perfect, "the measured opening crosses the exact boundary repeatedly")
		Commands._spread_held_opening(s, reader)
		var read := reader.recognize(s)
		var spec := Grammar.compose(read)
		print("   dispatch rounding crossed=", over, " accuracy=", raw.accuracy, " -> ", read.accuracy, " hold=", read.charge_s)
		t.check(spec.subject == "fire" and spec.form == "nova" and spec.perfect
				and Grammar.extras(spec).cost_parts.perfect == Tuning.f("quality.perfect_cost"), "ordinary price on the restored glyph")
		t.check(s.points == points and s.released_at == release and times.slice(47) == s.times.slice(47)
				and raw.charge_s == read.charge_s and roundi(read.charge_s * 1000) == (610 if ticks == LAG else 600),
				"preserve the two distinct real holds and their power")
		for i in range(1, 47):
			t.check(s.times[i] > s.times[i-1] and absf(s.times[i] - times[i]) <= Commands.OPENING_LIMIT_S, "actual movement still strictly limited")
	# Even a sustained extra microsecond exceeds the rounding error here.
	var uneven := _arrival(LAG)
	for i in range(15, 24):
		uneven.times[i] -= 0.000001
	var before := uneven.times.duplicate()
	Commands._spread_held_opening(uneven, reader)
	t.check(uneven.times == before, "real excess stays untreated")
