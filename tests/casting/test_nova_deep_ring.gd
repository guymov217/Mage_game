extends OrdanTest
## A Nova whose ring begins where no sign shows it (docs/tech/glyph_reading.md A9, second pass), and the strokes most like
## it, which the rule must leave as they were.
const HumanHand := preload("res://tests/casting/human_hand.gd")


func test_most_novas_are_novas_of_their_glyph() -> void:
	var r := Recognizer.new()
	var hand = HumanHand.new(1077)
	var syms := GlyphBank.launch_symbols()
	var right := 0
	for sym: String in syms:
		for k in 6:
			var got := r.recognize(hand.draw({"symbol": sym, "ending": "nova", "level": 0.5 + 0.5 * (k % 2)}), {"symbols": syms})
			if got.ending == "nova" and got.subject() != null and got.subject().symbol == sym:
				right += 1
	report("Novas read with their glyph: %d of %d" % [right, syms.size() * 6])
	at_most(86, right, "at least 86 of the 102 Novas are read with their own glyph")


func test_spirals_and_closed_glyphs_stay_what_they_were() -> void:
	var with_rule := Recognizer.new()
	var without := Recognizer.new()
	without._nova_deep_gain = 99.0
	var syms := GlyphBank.launch_symbols()
	var hand = HumanHand.new(501)
	var turned: Array = []
	for sym: String in ["spiral", "eye", "omega", "square"]:
		for ending: String in ["burst", "bolt", "wall"]:
			for k in 6:
				var stroke: Stroke = hand.draw({"symbol": sym, "ending": ending, "level": 0.5 + 0.5 * (k % 2)})
				if with_rule.recognize(stroke, {"symbols": syms}).ending != without.recognize(stroke, {"symbols": syms}).ending:
					turned.append("%s %s" % [sym, ending])
	at_most(turned.size(), 0, "none of 72 is read another way: %s" % str(turned))
