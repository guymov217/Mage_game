extends SceneTree
## Every sign with every ending, alone and as the second of two signs, read as the Caster reads (docs/tech/glyph_reading.md A16):
## a sign drawn anew must not lose the hooks, ticks and rings that end it. Two checkouts are asked to read the same hands.
##   godot --headless --path . --script res://tests/casting/sign_endings_probe.gd -- <out.json> [n]
## Not a pass/fail test. Cells: "<alone|second> <school> <ending>": n, right (sign, order and ending), said.
const HumanHand := preload("res://tests/casting/human_hand.gd")
const FORMS := ["burst", "bolt", "beam", "wall", "rune", "raise", "nova", "imbue", "mark", "tether", "orbit"]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[1]) if a.size() > 1 else 8
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json")).schools
	var symbols: Array = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var rec := Recognizer.new(symbols)
	var out := {}
	for r: Dictionary in rows:
		for form: String in FORMS:
			for mode: String in ["alone", "second"]:
				var cell := {"n": 0, "right": 0, "said": []}
				for i in n:
					var seed_v := hash("%s %s %s %d" % [r.id, form, mode, i])
					var want: Array = [r.symbol]
					var st: Stroke
					if mode == "alone":
						st = HumanHand.new(seed_v).draw({"symbol": r.symbol, "ending": form, "level": 0.75, "beam_cue": true})
					else:
						var lead: Dictionary = rows[absi(seed_v) % rows.size()]
						if lead.id == r.id:
							lead = rows[(rows.find(lead) + 1) % rows.size()]
						want = [lead.symbol, r.symbol]
						st = StrokeSynth.new(seed_v).draw({"symbols": want, "ending": form, "noise": 0.4, "events": true})
					var read := rec.recognize(st, {"symbols": symbols})
					var said: Array = read.glyphs.map(func(g: Variant) -> String: return g.symbol)
					cell.n += 1
					if said == want and read.ending == form:
						cell.right += 1
					else:
						cell.said.append("%s: %s %s" % ["+".join(PackedStringArray(want)), "+".join(PackedStringArray(said)), read.ending])
				out["%s %s %s" % [mode, r.id, form]] = cell
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify(out))
	print("ENDINGS done")
	quit()
