extends OrdanTest
## A long pause between a glyph and its enclosing ring used to earn a charge
## yet lose the ring. Exercise the real sampled stroke and network reader.


func _draw(ending: String, n := 94023, symbol := "M") -> Stroke:
	return StrokeSynth.new(n).draw({"symbol": symbol, "ending": ending, "noise": 0.0, "charge_s": 0.65})


func test_charged_fire_ring_keeps_the_glyph_charge_and_size() -> void:
	var reader := Recognizer.new()
	var server := Recognizer.new()
	var ctx := CastContext.new()
	ctx.mana = 100.0
	ctx.focus = 100.0
	for n in [94023, 94028, 94034]:
		var st := _draw("nova", n)
		var got := reader.recognize(st)
		eq(got.glyphs.size(), 1, "the hold does not start a second symbol")
		eq(got.subject().symbol, "M")
		eq(got.ending, "nova", "a loop around Fire survives the hold")
		eq(got.quality, RecognitionResult.Quality.CLEAN)
		near(got.charge_s, 0.65, 0.09, "the hold survives wire sampling")
		var ring: PackedVector2Array = reader.last_parts.tail
		if check(ring.size() >= 6, "the reader kept the ring"):
			var extent := Recognizer._bbox(ring).merge(got.subject().bbox)
			near(got.size_ratio, extent.size.length() / st.screen_height(), 0.002, "the ring counts towards size")
			check(got.size_ratio * st.screen_height() > got.subject().bbox.size.length(), "larger than the bare glyph")
		var spell := Grammar.compose(got, ctx)
		eq(spell.form, "nova")
		eq(spell.subject, "fire")
		var wire := server.recognize(Stroke.from_net(st.to_net(), Recognizer.READ_H))
		eq(wire.to_dict(), got.to_dict(), "same cast on the wire")


func test_charged_ring_does_not_replace_other_finishes() -> void:
	var reader := Recognizer.new()
	for ending: String in ["burst", "orbit"]:
		var got := reader.recognize(_draw(ending))
		eq(got.ending, ending, ending + " keeps its own finish after a hold")
		eq(got.subject().symbol, "M")
	# Draw the hook towards the actual caster, with two straight legs.
	var hook := _draw("burst")
	var start := hook.points[-1]
	var towards := start.direction_to(hook.caster_screen)
	var reach := Recognizer._bbox(hook.points).size.length() * 0.30
	var release := hook.duration()
	for k in 37:
		hook.add(start + towards * reach * (absf(k - 12.0) / 12.0 - 1.0), release + k / 120.0)
	hook.released_at = hook.times[-1]
	eq(reader.recognize(hook).ending, "imbue", "a straight return hook still binds to the caster")
	# The generated hook in this seed can read as Rune. Keep that separate issue visible
	# without enshrining an incorrect ending as the expected result.
	var ambiguous := reader.recognize(_draw("imbue"))
	report("Ambiguous held Imbue 94023 read as " + ambiguous.ending)
	check(ambiguous.ending != "nova", "a short ambiguous Imbue cannot become a ring")
	var spiral := reader.recognize(_draw("burst", 94023, "spiral"))
	eq(spiral.subject().symbol, "spiral", "a spiral's own turns are part of the glyph")
	eq(spiral.ending, "burst")
	var settle := _draw("burst")
	var p := settle.points[-1]
	var end := settle.duration()
	settle.add(p, end)
	settle.add(p + Vector2(6, 0), end + 0.02)
	settle.released_at = end + 0.02
	var short_read := reader.recognize(settle)
	eq(short_read.ending, "burst", "a slight movement after the hold stays a Burst")
	near(short_read.charge_s, 0.65, 0.09)


func test_held_ring_lead_and_circular_second_symbols() -> void:
	var reader := Recognizer.new()
	# The hand moves out from the C to the ring after the pause. Looking only at
	# the midpoint of overlapping candidate cuts missed the first valid cut.
	var circle := reader.recognize(_draw("nova", 94023, "C"))
	eq(circle.glyphs.size(), 1)
	eq(circle.subject().symbol, "C")
	eq(circle.ending, "nova")
	near(circle.charge_s, 0.65, 0.09)
	for symbol: String in ["C", "spiral", "square"]:
		var pair := StrokeSynth.new(94023).draw({"symbols": ["M", symbol], "ending": "burst",
				"comma_s": 0.65, "noise": 0.0, "events": true})
		var got := reader.recognize(pair)
		eq(got.ending, "burst", "a comma followed by " + symbol)
		if check(got.glyphs.size() == 2, "the circular second symbol is separate"):
			eq(got.subject().symbol, "M")
			eq(got.payload().symbol, symbol)
		check(got.charge_s < 0.09, "the comma did not become a charge")
