extends SceneTree
## What the academy's schools in a friends' room cost the reading of the seven. The same sloppy hands are read twice:
## with the seven, and with the seven and every school of `party.magic` (or of FB_SCHOOLS). A hand that the seven read
## clean and right and the wider book reads as an academy school is that school's fault.
##   godot --headless --path . --script res://tests/casting/friends_book_probe.gd -- [n] [seed]
const HumanHand := preload("res://tests/casting/human_hand.gd")
const FORMS := ["burst", "bolt", "beam", "rune"]
const LEVELS := [1.0, 1.5]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[0]) if a.size() > 0 else 20
	var sd := int(a[1]) if a.size() > 1 else 1
	var seven: Array = Caster.mvp_symbols()
	var extra: Array = []
	var asked := OS.get_environment("FB_SCHOOLS").split(",", false)
	var ids: Array = Array(asked) if not asked.is_empty() else load("res://scripts/duel/friends_magic.gd").schools(false)
	for id: String in ids:
		extra.append(String(Grammar.school(id).symbol))
	var wide: Array = seven + extra
	var one := Recognizer.new(seven)
	var two := Recognizer.new(wide)
	for level: float in LEVELS:
		var total := 0
		var right := [0, 0]
		var stolen := {}
		var other := 0
		for symbol: String in seven:
			for form: String in FORMS:
				for i in n:
					var hand := HumanHand.new(hash("%s %s %s %d %d" % [symbol, form, str(level), i, sd]))
					var st: Stroke = hand.draw({"symbol": symbol, "ending": form, "level": level, "beam_cue": true})
					var r := [one.recognize(st, {"symbols": seven}), two.recognize(st, {"symbols": wide})]
					total += 1
					var good := []
					for k in 2:
						var g: RecognitionResult.Glyph = r[k].subject()
						good.append(g != null and g.symbol == symbol and r[k].glyphs.size() == 1 and r[k].quality == RecognitionResult.Quality.CLEAN)
						right[k] += int(good[k])
					if good[0] and not good[1]:
						var g: RecognitionResult.Glyph = r[1].subject()
						if g != null and g.symbol in extra:
							var key := symbol + ">" + g.symbol
							stolen[key] = int(stolen.get(key, 0)) + 1
						else:
							other += 1
		print("BOOK level=", level, " hands=", total, " right with seven=", right[0], " with the book=", right[1], " stolen=", stolen, " other=", other)
		var own := {}
		for symbol: String in extra:
			var ok := 0
			var wrong := {}
			for form: String in ["bolt"]:
				for i in n:
					var hand := HumanHand.new(hash("%s %s %s %d %d" % [symbol, form, str(level), i, sd]))
					var g: RecognitionResult.Glyph = two.recognize(hand.draw({"symbol": symbol, "ending": form, "level": level}), {"symbols": wide}).subject()
					if g != null and g.symbol == symbol:
						ok += 1
					else:
						var said: String = "nothing" if g == null else g.symbol
						wrong[said] = int(wrong.get(said, 0)) + 1
			own[symbol] = [ok, n, wrong]
		print("OWN level=", level, " ", own)
	quit()
