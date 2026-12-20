extends SceneTree
## Renders the verifier-2 hand model for eyeballing: one row per symbol (16 launch symbols + circle, ellipse, scribble),
## one column per person, plus a sheet of endings.
##   godot --headless --path . --script res://tests/casting/verify2_preview.gd -- <out_dir>

const Hand := preload("res://tests/casting/verify2_hand.gd")
const PEOPLE_SEED := 730241
const SEED := 5150


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var out_dir: String = args[0] if args.size() > 0 else "user://"
	var people: Array = Hand.make_people(20, PEOPLE_SEED)
	var rows: Array = Hand.LAUNCH_SYMS.duplicate()
	rows.append_array(["circle", "ellipse", "scribble"])
	var cell := 110
	var cols := 10
	var img := Image.create(cell * cols, cell * rows.size(), false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	for r in rows.size():
		for c in cols:
			var p: Dictionary = people[c * 2]
			var d: Dictionary = Hand.draw(p, {"syms": [rows[r]], "ending": "burst"}, SEED + r * 100 + c)
			Hand.plot(img, Rect2i(c * cell, r * cell, cell, cell), d["stroke"])
	img.save_png(out_dir.path_join("v2_preview.png"))
	var ends := ["burst", "bolt", "beam", "wall", "rune", "raise", "nova", "imbue"]
	var img2 := Image.create(cell * cols, cell * ends.size(), false, Image.FORMAT_RGB8)
	img2.fill(Color.WHITE)
	for r in ends.size():
		for c in cols:
			var p: Dictionary = people[c * 2 + 1]
			var sym: String = Hand.MVP[c % 6]
			var d: Dictionary = Hand.draw(p, {"syms": [sym], "ending": ends[r]}, SEED + 9000 + r * 100 + c)
			Hand.plot(img2, Rect2i(c * cell, r * cell, cell, cell), d["stroke"])
	img2.save_png(out_dir.path_join("v2_preview_endings.png"))
	for i in 20:
		var p: Dictionary = people[i]
		print("person %d screen %s rate %d size %.2f tempo %.1f omega %.0f zeta %.2f care %.2f fillet %.3f warp %.3f noise %.3f" % [i, str(p["screen"]), int(p["rate"]), p["size"], p["tempo"], p["omega"], p["zeta"], p["care"], p["fillet"], p["warp"], p["noise"]])
	quit(0)
