extends SceneTree
## Every ordered pair of schools drawn as one spell, read as the Caster reads it: how often both signs, their order and the
## ending come through (docs/tech/glyph_reading.md A16). Seeds come from the schools, so two dictionaries read the same hands.
##   godot --headless --path . --script res://tests/casting/pair_chain_probe.gd -- <out.json> [n] [noise]
const FORMS := ["bolt", "burst", "rune", "nova"]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[1]) if a.size() > 1 else 1
	var noise := float(a[2]) if a.size() > 2 else 0.6
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json")).schools
	var symbols: Array = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(symbols)
	var out := {}
	var total := {"n": 0, "both": 0, "form": 0, "clean": 0}
	for x: Dictionary in rows:
		for y: Dictionary in rows:
			if x.id == y.id:
				continue
			var cell := {"n": 0, "both": 0, "form": 0, "clean": 0, "said": []}
			for i in n * FORMS.size():
				var form: String = FORMS[i % FORMS.size()]
				var pen := StrokeSynth.new(hash("%s %s %s %d" % [x.id, y.id, form, i]))
				var st := pen.draw({"symbols": [x.symbol, y.symbol], "ending": form, "noise": noise, "events": true})
				var r := rec.recognize(st, {"symbols": symbols})
				var said: Array = r.glyphs.map(func(g: Variant) -> String: return g.symbol)
				var both := said == [x.symbol, y.symbol]
				var form_ok := r.ending == form
				cell.n += 1
				cell.both += int(both)
				cell.form += int(both and form_ok)
				cell.clean += int(both and form_ok and r.quality == RecognitionResult.Quality.CLEAN)
				if not (both and form_ok):
					cell.said.append("%s: %s %s" % [form, "+".join(PackedStringArray(said)), r.ending])
			for k: String in total:
				total[k] += cell[k]
			out["%s+%s" % [x.id, y.id]] = cell
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify({"total": total, "pairs": out}))
	print("PAIRS ", total)
	quit()
