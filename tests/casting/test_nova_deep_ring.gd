extends OrdanTest
## A Nova, a Tether or an Orbit whose loop begins where no sign shows it (docs/tech/glyph_reading.md A9, second pass), and the strokes most like
## it, which the rule must leave as they were.
const HumanHand := preload("res://tests/casting/human_hand.gd")


func test_forms_that_end_in_a_loop_keep_their_glyph() -> void:
	var r := Recognizer.new()
	var syms := GlyphBank.launch_symbols()
	for form: Array in [["nova", 86], ["tether", 86], ["orbit", 90]]:
		var hand = HumanHand.new(1077)
		var right := 0
		for sym: String in syms:
			for k in 6:
				var got := r.recognize(hand.draw({"symbol": sym, "ending": form[0], "level": 0.5 + 0.5 * (k % 2)}), {"symbols": syms})
				if got.ending == form[0] and got.subject() != null and got.subject().symbol == sym:
					right += 1
		report("%s read with their glyph: %d of 102" % [form[0], right])
		at_most(int(form[1]), right, "at least %d of the 102 %s strokes are read with their own glyph" % [form[1], form[0]])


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
