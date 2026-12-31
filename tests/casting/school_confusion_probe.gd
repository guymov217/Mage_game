extends SceneTree
## Every school against every school, on the same sloppy hands (Guy: "I drew Fire and Space came out").
##   godot --headless --path . --script res://tests/casting/school_confusion_probe.gd -- <out.json> [n] [seed]
## Each stroke has a seed of its own made from the school, the form and its number, never from the symbol: two dictionaries
## (two checkouts) are asked to read the same hands. Read as the Caster reads: the network form, all 28 schools allowed.
##   levels 0.5 careful, 1.0 typical, 1.5 sloppy, 2.0 very sloppy (HumanHand), and "lost": a sloppy (1.5) stroke whose
##   first or last 8..28% was never drawn (the button pressed late or let go early: a leg of an M is a quarter of it).
## Not a pass/fail test: it writes the numbers. PROBE_LEVELS=1.5,lost reads only those levels,
## PROBE_SCHOOLS=fire,space only those schools.
const HumanHand := preload("res://tests/casting/human_hand.gd")
const LostLeg := preload("res://tests/casting/lost_leg_hand.gd")
const FORMS := ["burst", "bolt", "beam"]
const LEVELS := [0.5, 1.0, 1.5, 2.0, "lost"]


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var n := int(a[1]) if a.size() > 1 else 20
	var sd := int(a[2]) if a.size() > 2 else 1
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/schools.json")).schools
	var symbols: Array = GlyphBank.launch_symbols() + GlyphBank.academy_symbols()
	var school_of := {}
	for r: Dictionary in rows:
		school_of[String(r.symbol)] = String(r.id)
	var rec := Recognizer.new(symbols)
	var out := {}
	var only := OS.get_environment("PROBE_LEVELS").split(",", false)
	for level: Variant in LEVELS:
		if not only.is_empty() and not str(level) in only:
			continue
		var got := {}
		for r: Dictionary in rows:
			if OS.get_environment("PROBE_SCHOOLS") != "" and not String(r.id) in OS.get_environment("PROBE_SCHOOLS").split(","):
				continue
			for form: String in FORMS:
				for i in n:
					var seed_v := hash("%s %s %s %d %d" % [r.id, form, str(level), i, sd])
					var hand: HumanHand = LostLeg.new(seed_v) if level is String else HumanHand.new(seed_v)
					var spec := {"symbol": String(r.symbol), "ending": form, "level": 1.5 if level is String else level, "beam_cue": true}
					if level is String:
						var pick := RandomNumberGenerator.new()
						pick.seed = seed_v + 1
						spec["lost"] = pick.randf_range(0.08, 0.28)
						spec["lost_start"] = pick.randf() < 0.5
					var read := rec.recognize(hand.draw(spec), {"symbols": symbols})
					var g := read.subject()
					var said := "echo" if read.echo else ("nothing" if g == null else String(school_of.get(g.symbol, g.symbol)))
					var key := "%s>%s" % [r.id, said]
					var cell: Dictionary = got.get(key, {"n": 0, "clean": 0, "form": 0})
					cell.n += 1
					cell.clean += int(read.quality == RecognitionResult.Quality.CLEAN)
					cell.form += int(read.ending == form)
					for f2: String in [form + ">" + ("echo" if read.echo else read.ending)]:
						cell[f2] = int(cell.get(f2, 0)) + 1
					got[key] = cell
		out[str(level)] = got
		print("level ", level, " done")
	out["per_school"] = n * FORMS.size()
	FileAccess.open(a[0], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
