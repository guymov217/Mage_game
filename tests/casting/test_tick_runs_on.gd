extends OrdanTest
## A Mark's tick whose dip runs on from the glyph's last line (docs/tech/glyph_reading.md A8): the glyph is read again
## without the dip. Strokes of the hand with a player's errors, and the flicks that must not turn into Marks.
const HumanHand := preload("res://tests/casting/human_hand.gd")


func _read(symbols: Array, ending: String, each: int) -> Dictionary:
	var r := Recognizer.new()
	var hand = HumanHand.new(1031)
	var got := {}
	for sym: String in symbols:
		for k in each:
			var e := r.recognize(hand.draw({"symbol": sym, "ending": ending, "level": 0.5 + 0.5 * (k % 2)}), {"symbols": GlyphBank.launch_symbols()}).ending
			got[e] = int(got.get(e, 0)) + 1
	return got


func test_a_tick_that_runs_on_is_a_mark() -> void:
	var got := _read(["Z", "omega", "triangle", "star"], "mark", 24)
	report("Marks on Z, omega, triangle and star: %s" % str(got))
	at_most(80, int(got.get("mark", 0)), "at least 80 of the 96 Marks are Marks")


## The rule is asked of every stroke without a tick, so each flick is read with it and without it: it may change none.
func test_the_rule_changes_no_flick() -> void:
	var with_rule := Recognizer.new()
	var without := Recognizer.new()
	without._mark_deep_gain = 99.0
	var syms := GlyphBank.launch_symbols()
	for ending: String in ["bolt", "raise"]:
		var hand = HumanHand.new(1031)
		var turned: Array = []
		for sym: String in syms:
			for k in 6:
				var stroke: Stroke = hand.draw({"symbol": sym, "ending": ending, "level": 0.5 + 0.5 * (k % 2)})
				if with_rule.recognize(stroke, {"symbols": syms}).ending != without.recognize(stroke, {"symbols": syms}).ending:
					turned.append(sym)
		at_most(turned.size(), 0, "no %s of 102 is read another way: %s" % [ending, str(turned)])
