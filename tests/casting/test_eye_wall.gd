extends OrdanTest
## Follow the loop across a pause both ways. A held Orbit has a low
## closing ring. A second eye can end with a separate horizontal flick.
func _check_draw(syms: Array, ending: String, charge: float, seed_value: int) -> void:
	var book := GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var reader := Recognizer.new(book)
	var pen := StrokeSynth.new(seed_value)
	var st := pen.draw({"symbols": syms, "ending": ending, "size": 0.23, "noise": 0.27 if seed_value >= 16 else 0.0,
		"speed": 1.2, "comma_s": 0.55, "charge_s": charge, "events": true, "hz": 120, "screen": Vector2(1600, 900)})
	for wire: Stroke in [st, Stroke.from_net(st.to_net())]:
		var read := reader.recognize(wire, {"symbols": book})
		var label := "%s %s pen %d" % [syms, ending, seed_value]
		eq(read.glyphs.map(func(g): return g.symbol), syms, label + " schools")
		eq(read.ending, ending, label + " ending")
		eq(read.quality, RecognitionResult.Quality.CLEAN, label + " quality")


func test_paused_eye_with_a_horizontal_exit_keeps_both_glyphs() -> void:
	for seed_value in range(12, 20):
		_check_draw(["M", "eye"], "wall", 0.0, seed_value)


func test_a_held_ring_still_orbits() -> void:
	for seed_value in range(12, 20):
		_check_draw(["M"], "orbit", 0.65, seed_value)
