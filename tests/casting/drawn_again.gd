extends RefCounted
## Two signs and an ending drawn at arena resolution by hands of their own, in place of captured strokes of a sign that has since
## been drawn anew (docs/tech/glyph_reading.md A16). Each is read as drawn and from the network packet, and both must agree.
## `least` of the `hands` come out as clean casts.

const HANDS := 10


static func read(t: OrdanTest, symbols: Array, ending: String, opts: Dictionary, what: String, least := HANDS, hands := HANDS) -> void:
	var rec := Recognizer.new(opts.symbols)
	var good := 0
	var wrong := PackedStringArray()
	for i in hands:
		var st := StrokeSynth.new(3100 + 17 * i).draw({"symbols": symbols, "ending": ending, "size": 0.21 + 0.01 * (i % 5),
			"noise": 0.2 + 0.05 * (i % 5), "speed": 1.12 + 0.06 * (i % 4), "comma_s": 0.55, "events": true, "hz": 120, "screen": Vector2(1600, 1600)})
		var local := rec.recognize(st, opts)
		var wire := Stroke.from_net(st.to_net(), Recognizer.READ_H)
		t.eq(rec.recognize(wire, opts).to_dict(), local.to_dict(), "%s %d: client and host agree" % [what, i])
		var said: Array = local.glyphs.map(func(g: Variant) -> String: return g.symbol)
		if said == symbols and local.ending == ending and local.quality == RecognitionResult.Quality.CLEAN:
			good += 1
		else:
			wrong.append("%d %s %s %d" % [i, "+".join(PackedStringArray(said)), local.ending, local.quality])
	t.check(good >= least, "%s: %d of %d clean, %s" % [what, good, hands, "; ".join(wrong)])
