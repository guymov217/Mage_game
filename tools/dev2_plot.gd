extends SceneTree
## DEV SET picture (builder, round 2b): draws given drawings of the verifier-2 hand on the builder's own people.
##   godot --headless --path . --script res://tools/dev2_plot.gd -- <out.png> <people_seed> <sym[+sym]:ending:person:seed[:charge]> ...
const Hand := preload("res://tests/casting/verify2_hand.gd")


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var people := Hand.make_people(20, int(a[1]))
	var specs := a.slice(2)
	var cell := 200
	var cols := mini(5, specs.size())
	var img := Image.create(cell * cols, cell * int(ceil(specs.size() / float(cols))), false, Image.FORMAT_RGB8)
	img.fill(Color.WHITE)
	var rec := Recognizer.new()
	rec.debug = true
	for i in specs.size():
		var f: Array = String(specs[i]).split(":")
		var spec := {"syms": String(f[0]).split("+"), "ending": f[1]}
		if f.size() > 4:
			spec["charge"] = float(f[4])
		var d: Dictionary = Hand.draw(people[int(f[2])], spec, int(f[3]))
		Hand.plot(img, Rect2i((i % cols) * cell, (i / cols) * cell, cell, cell), d["stroke"])
		var r := rec.recognize(d["stroke"])
		var read: Array = []
		for g in r.glyphs:
			read.append("%s %.2f d%d" % [g.symbol, g.confidence, g.dots])
		print(i, " ", specs[i], " -> ", read, " ", r.ending, " charge ", snappedf(r.charge_s, 0.01), " ", rec.last_debug.get("cut", ""))
	img.save_png(a[0])
	quit()
