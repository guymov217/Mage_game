extends OrdanTest
## The wire form of a stroke (Stroke.net_samples) keeps the motion a resting hand would otherwise push out of it: a
## mouse reports every tremble of a hand that holds still, and the flick just before the rest must survive them.

const HumanHand := preload("res://tests/casting/human_hand.gd")


func test_a_wire_form_is_its_own_wire_form() -> void:
	var hand = HumanHand.new(41)
	var reader := Recognizer.new()
	var host := Recognizer.new()
	for ending: String in ["burst", "bolt", "beam", "nova", "imbue", "tether"]:
		for symbol: String in ["M", "wave", "eye"]:
			var st: Stroke = hand.draw({"symbol": symbol, "ending": ending, "level": 1.0, "poll_hz": 1000.0})
			var net := st.to_net()
			var note := "%s %s" % [symbol, ending]
			at_most(net.q.size(), 64 * 3, "64 points at most: " + note)
			var back := Stroke.from_net(net, Recognizer.READ_H)
			eq(back.to_net(), net, "nothing is dropped twice: " + note)
			eq(host.recognize(back).to_dict(), reader.recognize(st).to_dict(), "the host reads what the caster read: " + note)


func test_the_rest_after_a_flick_keeps_its_length_whatever_the_mouse_reports() -> void:
	# (raw samples at 1000 Hz; the rest is shaken by the hand's tremor)
	var worst := 0.0
	for hz: float in [125.0, 500.0, 1000.0]:
		for dwell: float in [0.19, 0.35, 0.6]:
			for tremor: float in [0.0, 0.3, 0.6]:
				var hand = HumanHand.new(77)
				var st: Stroke = hand.draw({"symbol": "eye", "ending": "bolt", "level": 0.0, "gain": 1.0, "flick_deg": 45.0,
						"dwell_s": dwell, "tremor_px": tremor, "poll_hz": hz})
				var f := StrokeFeatures.new(Stroke.from_net(st.to_net(), Recognizer.READ_H))
				var off := absf(f.final_hold - dwell)
				worst = maxf(worst, off)
				at_most(off, 0.06, "rest of %.2f s at %d Hz, tremor %.1f px" % [dwell, int(hz), tremor])
	report("a flick's rest on the wire: off by at most %.0f ms" % (worst * 1000.0))


func test_every_pause_of_the_line_survives() -> void:
	# a comma, a dot and a charge, each shaken: their two ends are on the wire
	var st := Stroke.new()
	var t := 0.0
	var at := Vector2(500, 450)
	for leg: Array in [[Vector2(120, 0), 0.45], [Vector2(0, 90), 0.2], [Vector2(-120, 30), 0.7], [Vector2(80, -80), 0.0]]:
		for k in 160:
			t += 0.001
			at += (leg[0] as Vector2) / 160.0
			st.add(at, t)
		for k in int(float(leg[1]) * 1000.0):
			t += 0.001
			st.add(at + Vector2(sin(t * 60.0), cos(t * 55.0)) * 0.8, t)
	st.released_at = t
	var f := StrokeFeatures.new(Stroke.from_net(st.to_net(), Recognizer.READ_H))
	eq(f.stops.size(), 3, "three pauses")
	for k in mini(3, f.stops.size()):
		near(float(f.stops[k]["dur"]), [0.45, 0.2, 0.7][k], 0.06, "pause %d" % k)
