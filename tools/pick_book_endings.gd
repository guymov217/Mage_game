extends SceneTree
## Which way each ending leaves each sign in the spellbook (data/book_endings.json): of a list of ways, clearest to the eye first, the
## first one the recognizer reads as that very spell, drawn whole (the page) and short (the hand's book).
##   godot --headless --path . -s tools/pick_book_endings.gd -- <ways.json> <out.json>      ways: {"school form": [{"path": [[x, y], ..]}, ..]}
const T := preload("res://tests/test_spell_line.gd")
const Line := preload("res://scripts/ordan/book/spell_line.gd")
var reader: Recognizer


func _init() -> void:
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred()


func reads(school: String, form: String, path: PackedVector2Array) -> bool:
	var sign := Line.sign_of(school)
	var tail := PackedVector2Array()
	for p in path:
		tail.append(p + sign[-1])
	var some := [{"role": "first", "school": school, "form": "", "points": sign}, {"role": "ending", "school": "", "form": form, "points": tail}]
	var r := reader.recognize(T.drawn(some), {"symbols": GlyphShapes.all_symbols()})
	return r.glyphs.size() == 1 and r.glyphs[0].symbol == String(Grammar.school(school).symbol) and r.ending == form


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	reader = Recognizer.new(GlyphShapes.all_symbols())
	var ways: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[0]))
	var out := {}
	for key: String in ways:
		var school := key.get_slice(" ", 0)
		var form := key.get_slice(" ", 1)
		out[key] = {"n": -1}
		var some := ways[key] as Array
		for i in some.size():
			var path := PackedVector2Array()
			for p: Array in some[i].path:
				path.append(Vector2(p[0], p[1]))
			if path.size() < 5:
				path = Line._straight(path)
			if reads(school, form, path) and reads(school, form, Line.short(path, school, form)):
				out[key] = {"n": i, "path": some[i].path, "cost": some[i].get("cost", 0), "on": some[i].get("on", 0)}
				break
		print("WAY %s: %d of %d %s" % [key, out[key].n, some.size(), out[key].get("cost", "")])
	FileAccess.open(a[1], FileAccess.WRITE).store_string(JSON.stringify(out))
	quit()
