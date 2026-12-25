extends OrdanTest
## An Imbue's hook whose way out runs on from the glyph's last line (docs/tech/glyph_reading.md A7): the glyph is read
## again without that line, so the hook is an Imbue and a real stab stays a Rune.


func _share(ending: String) -> float:
	var r := Recognizer.new()
	var right := 0
	var n := 0
	for sym: String in GlyphBank.launch_symbols():
		var synth := StrokeSynth.new(hash(sym + ending) % 100000)
		for k in 8:
			n += 1
			if r.recognize(synth.draw({"symbol": sym, "ending": ending, "noise": 0.5 + 0.5 * (k % 2)})).ending == ending:
				right += 1
	return 100.0 * float(right) / float(n)


func test_a_hook_that_runs_on_from_the_glyph_is_an_imbue() -> void:
	var got := _share("imbue")
	report("Imbues read right: %.1f%%" % got)
	at_most(90.0, got, "at least 90% of the Imbues are Imbues")


func test_a_stab_after_a_rising_line_stays_a_rune() -> void:
	var got := _share("rune")
	report("Runes read right: %.1f%%" % got)
	at_most(96.0, got, "at least 96% of the Runes are Runes")
