extends OrdanTest
## A hook that turns back toward the caster is an Imbue, not the stab down of a Rune (docs/tech/glyph_reading.md A7);
## and a Rune stays a Rune after a glyph whose last line runs up into it.

const HumanHand := preload("res://tests/casting/human_hand.gd")


func _count(ending: String, want: String, level: float) -> Array:
	var reader := Recognizer.new()
	var hand = HumanHand.new(59)
	var got := {}
	var all := 0
	for symbol: String in GlyphBank.launch_symbols():
		for i in 6:
			all += 1
			var e := reader.recognize(hand.draw({"symbol": symbol, "ending": ending, "level": level})).ending
			got[e] = int(got.get(e, 0)) + 1
	return [float(got.get(want, 0)) / float(all), got]


func test_hooks_are_imbues() -> void:
	var r := _count("imbue", "imbue", 0.5)
	at_least(r[0], 0.72, "careful hooks: %s" % r[1])


func test_stabs_are_runes() -> void:
	var r := _count("rune", "rune", 0.5)
	at_least(r[0], 0.93, "careful stabs: %s" % r[1])
