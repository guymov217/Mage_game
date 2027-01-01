extends SceneTree
## The spellbook's cloths as one picture, straight from book_paint.gd (no scene, no light): to look at all of them at once.
##   godot --headless --path . -s tools/book_cloth_sheet.gd -- <out.png> endings <form>[,form..] [size]     every school with these endings
##                                                              <out.png> pairs <size> <scale>                the twelve hard pairs
var Paint: GDScript          # (loaded once the autoloads are there)
const HARD := [["earth", "fire", "wall"], ["air", "blood", "bolt"], ["air", "shadow", "wall"], ["ice", "psychic", "beam"], ["lightning", "light", "raise"],
	["fire", "time", "wall"], ["water", "earth", "rune"], ["psychic", "arcane", "bolt"], ["gravity", "necromancy", "raise"], ["fire", "blades", "imbue"],
	["beasts", "nature", "raise"], ["sound", "chaos", "orbit"]]


func _init() -> void:
	set_meta(&"ordan_logic_tests", true)
	_run.call_deferred()


func _run() -> void:
	var a := OS.get_cmdline_user_args()
	Paint = load("res://scripts/ordan/book/book_paint.gd")
	var some: Array[Image] = []
	var over := 4
	var t := Time.get_ticks_usec()
	var spent := 0
	if a[1] == "pairs":
		for row: Array in HARD:
			t = Time.get_ticks_usec()
			var all: Array = Paint.cloths(row[0], row[1], row[2])
			for i in ([0, 1] if a[2] == "hand" else [-1]):
				var r: RefCounted = Paint.cut(all, a[2], i)
				spent += Time.get_ticks_usec() - t
				some.append(Paint.picture(r, int(a[3])))
				t = Time.get_ticks_usec()
				r.mesh()
				for piece: int in r.pieces():
					r.mesh(Vector3.ZERO, piece)
				print("MESH %.1f ms" % [(Time.get_ticks_usec() - t) / 1000.0])
		print("CUT %.1f ms each" % [spent / 1000.0 / some.size()])
		over = 6 if a[2] == "hand" else 4
	else:
		var size: String = a[3] if a.size() > 3 else "hand"
		for form in a[2].split(","):
			for symbol: String in GlyphShapes.all_symbols():
				var all: Array = Paint.cloths("fire", Grammar.school_for_symbol(symbol), form)
				some.append(Paint.picture(Paint.cut(all, "hand", 1) if size == "hand" else Paint.cut(all.slice(1), size, 0, Vector2i(120, 150)), 1))
		over = 14
	var w := some[0].get_width() + 4
	var h := some[0].get_height() + 4
	var out := Image.create(w * over, h * ceili(some.size() / float(over)), false, Image.FORMAT_RGB8)
	out.fill(Color("f0d7a5"))
	for i in some.size():
		out.blit_rect(some[i], Rect2i(Vector2i.ZERO, some[i].get_size()), Vector2i(w * (i % over) + 2, h * (i / over) + 2))
	out.save_png(a[0])
	quit()
