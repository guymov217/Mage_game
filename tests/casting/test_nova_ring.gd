extends OrdanTest
## A ring drawn round the glyph is a Nova (docs/tech/glyph_reading.md A9): also round a short, flat or open glyph, off its
## centre, a little oval, or not quite closed. A glyph with turns of its own and no ring is never one.


func _ringed(symbol: String, radius: float, aspect: float, sweep_deg: float, off: Vector2) -> Stroke:
	var st := StrokeSynth.new(12).draw({"symbol": symbol, "ending": "burst", "noise": 0.0, "charge_s": 0.0})
	var box := Rect2(st.points[0], Vector2.ZERO)
	for p in st.points:
		box = box.expand(p)
	var half := box.size.length() * 0.5
	var c := box.get_center() + off * half
	var pen := st.points[st.size() - 1]
	var t := st.duration()
	var a0 := (pen - c).angle()
	var r0 := (pen - c).length()
	for k in range(1, 73):
		var u := float(k) / 72.0
		var a := a0 + deg_to_rad(sweep_deg) * u
		var w := minf(1.0, u * 5.0)
		st.add(c + Vector2(cos(a) * lerpf(r0, half * radius, w), sin(a) * lerpf(r0, half * radius * aspect, w)), t + 0.009 * float(k))
	st.released_at = st.times[st.size() - 1]
	return st


func _novas(radius: float, aspect: float, sweep_deg: float, off := Vector2.ZERO) -> Array:
	var reader := Recognizer.new()
	var missed := []
	for symbol: String in GlyphBank.launch_symbols():
		if reader.recognize(_ringed(symbol, radius, aspect, sweep_deg, off)).ending != "nova":
			missed.append(symbol)
	return missed


func test_rings_round_every_glyph() -> void:
	var all := 0
	var missed := []
	for radius: float in [1.1, 1.3, 1.6]:
		for aspect: float in [1.0, 1.25]:
			var out := _novas(radius, aspect, 370.0)
			all += GlyphBank.launch_symbols().size()
			missed.append_array(out)
	at_most(float(missed.size()), 7.0, "round rings missed, of %d: %s" % [all, missed])


func test_open_and_off_centre_rings() -> void:
	at_most(float(_novas(1.3, 1.0, 345.0).size()), 3.0, "not quite closed, of 17")
	at_most(float(_novas(1.4, 1.0, 370.0, Vector2(0.2, 0.1)).size()), 3.0, "off centre, of 17")


func test_a_glyph_alone_is_never_a_nova() -> void:
	var reader := Recognizer.new()
	var synth := StrokeSynth.new(3)
	for symbol: String in GlyphBank.launch_symbols():
		for i in 6:
			for ending: String in ["burst", "bolt"]:
				var e := reader.recognize(synth.draw({"symbol": symbol, "ending": ending, "noise": 0.5, "charge_s": 0.0})).ending
				check(e != "nova", "%s, %s: read as %s" % [symbol, ending, e])
