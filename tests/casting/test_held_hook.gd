extends OrdanTest
## The velocity window can put identical samples at the start of a quick
## hook after a hold. A valid turn must still come back to the caster.


func test_quick_return_after_holding_keeps_one_symbol_on_the_wire() -> void:
	var reader := Recognizer.new()
	var server := Recognizer.new()
	var ctx := CastContext.new()
	ctx.mana = 100.0
	ctx.focus = 100.0
	for symbol: String in ["M", "wave", "C"]:
		for events in [true, false]:
			var st := StrokeSynth.new(94023).draw({"symbol": symbol, "ending": "imbue",
					"charge_s": 0.65, "noise": 0.0, "events": events})
			var got := reader.recognize(st)
			var note := "%s events=%s" % [symbol, events]
			eq(got.glyphs.size(), 1, "the hook is not a second glyph " + note)
			eq(got.subject().symbol, symbol, note)
			eq(got.ending, "imbue", note)
			near(got.charge_s, 0.65, 0.09, note)
			var spell := Grammar.compose(got, ctx)
			eq(spell.form, "imbue", note)
			check(not ChargeRules.is_fired_form(spell.form), "binds on release " + note)
			var wire := server.recognize(Stroke.from_net(st.to_net(), Recognizer.READ_H))
			eq(wire.to_dict(), got.to_dict(), "identical remote reading " + note)


func _finish(out: Vector2, back: Vector2, caster_dir: Vector2) -> String:
	var reader := Recognizer.new()
	var glyph := PackedVector2Array([Vector2(-80, 60), Vector2(-70, -60), Vector2(0, 0),
			Vector2(70, -60), Vector2(80, 60)])
	var box := Recognizer._bbox(glyph)
	var start := glyph[-1]
	var apex := start + out * box.size.length()
	var tail := PackedVector2Array([start, start, start])
	for i in range(1, 5):
		tail.append(start.lerp(apex, i / 4.0))
	for i in range(1, 7):
		tail.append(apex + back * box.size.length() * (i / 6.0))
	var body := apex + caster_dir * box.size.length() * 2.0
	return str(reader._classify_tail(tail, glyph, box, body).get("ending", ""))


func test_hook_follows_the_projected_caster_and_requires_both_legs() -> void:
	for back: Vector2 in [Vector2.DOWN, Vector2.RIGHT, Vector2.LEFT]:
		eq(_finish(-back * 0.30, back * 0.55, back), "imbue", "towards the projected torso")
		check(_finish(-back * 0.30, back * 0.55, back.rotated(deg_to_rad(55))) != "imbue",
				"outside the caster aim cone")
		check(_finish(back.rotated(deg_to_rad(110)) * 0.30, back * 0.55, back) != "imbue",
				"the existing minimum turn still applies")
		check(_finish(-back * 0.04, back * 0.55, back) != "imbue", "an initial twitch is too short")
		check(_finish(-back * 0.30, back * 0.12, back) != "imbue", "the return is too short")
		check(_finish(-back * 0.30, back * 0.93, back) != "imbue", "the mark cannot be as large as a second glyph")
	eq(_finish(Vector2.DOWN * 0.20, Vector2.DOWN * 0.35, Vector2.DOWN), "rune",
			"an uninterrupted downward flick still places a Rune")
