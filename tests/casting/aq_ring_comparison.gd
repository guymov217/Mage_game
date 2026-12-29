extends SceneTree
## Deterministic comparison across revisions. Count every first reading,
## including misses. Keep the input stream independent of the result.
const Human := preload("res://tests/casting/human_hand.gd")
const FORMS := ["burst", "nova", "bolt", "beam", "wall", "rune"]
var reader := Recognizer.new()
var opts := {"symbols": GlyphBank.launch_symbols() + GlyphBank.academy_symbols(), "forms": Tuning.arr("duel.forms")}
var counts := {}


func _read(group: String, symbols: Array, form: String, stroke: Stroke) -> void:
	var result := reader.recognize(stroke, opts)
	var ids := result.glyphs.map(func(g): return g.symbol)
	var same := ids == symbols and result.ending == form
	var tally: Array = counts.get(group, [0, 0, 0])
	tally[0] += int(same)
	tally[1] += int(same and result.quality == RecognitionResult.Quality.CLEAN)
	tally[2] += 1
	counts[group] = tally
	if OS.get_cmdline_user_args().has("--rows"):
		print(group, " ", tally[2], " ", symbols, " ", form, " -> ", ids, " ", result.ending, " ", result.quality,
			" ", result.glyphs.map(func(g): return g.polarity))


func _init() -> void:
	var hand := Human.new(1077)
	for symbol: String in opts.symbols:
		for form: String in FORMS:
			for i in 6:
				_read("hand", [symbol], form, hand.draw({"symbol":symbol, "ending":form, "level":0.5 + 0.5 * (i % 3)}))
	for prefix: String in ["crescent", "wave", "M", "two_bars", "less_than", "spiral"]:
		for suffix: String in ["less_than", "spiral", "C", "omega", "barb", "triangle", "M", "two_bars", "crescent"]:
			for form: String in FORMS:
				for direction: String in ["normal", "reversed"]:
					for i in 3:
						var pair := [prefix, suffix]
						var stroke := StrokeSynth.new(12 + 12 * i).draw({"symbols":pair, "ending":form,
							"size":0.21 + 0.02 * i, "noise":0.16 + 0.12 * i, "speed":1.12 + 0.12 * i,
							"polarity":direction, "polarity_all":true, "comma_s":0.55, "events":true,
							"hz":120, "screen":Vector2(1600,1600)})
						_read(direction, pair, form, stroke)
	print("Label + ending, also clean, total ", counts)
	quit()
