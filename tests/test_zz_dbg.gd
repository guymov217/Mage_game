extends Node
const Kit := preload("res://tests/duel_c_kit.gd")
const Room := preload("res://tests/friends_kit.gd")
var t


func test_reading() -> void:
	for full in [true, false]:
		var m := await Room.room(self, {"full_magic":full})
		for id in ["fire", "water", "ice", "earth", "air", "arcane", "telekinesis", "blades"]:
			if not Grammar.school(id).has("symbol"):
				continue
			for size in [0.2, 0.25, 0.35]:
				var d := {"symbols":[String(Grammar.school(id).symbol)], "ending":"bolt", "size":size, "speed":1.2, "noise":0.0, "comma_s":0.55, "events":true}
				var st: Stroke = StrokeSynth.new(643).draw(d)
				var r := m.casters[2].recognizer.recognize(st, m.casters[2].read_opts())
				print("DBG read full=%s %s %.2f -> %s %s q%s" % [full, id, size, r.glyphs.map(func(g): return Grammar.school_of(g)), r.ending, r.quality])
		await Kit.close(self, m)


func test_water() -> void:
	var m := await Room.room(self, {"seed":81})
	var cs: Caster = m.casters[2]
	cs.fizzled.connect(func(a, b, c): print("DBG fizzled ", a, " ", b, " ", c))
	var K := preload("res://tests/test_friends_marks.gd").new()
	K.t = t
	add_child(K)
	await K._put(m)
	print("DBG first ", await Room.cast(self, m, 2, ["water"], "bolt", Vector3(0, 1, 0)))
	await Kit.steps(self, 100)
	print("DBG marks ", await K._write(m, 2, 1))
	for i in 3:
		var st := Room.stroke(m, 2, ["water"], "bolt")
		print("DBG stroke ", st, " can ", m.inputs[2].can_cast, " charged ", m.inputs[2].charged(), " charge ", cs.charge, " mana ", cs.pool.mana)
		if st != null:
			await Room.draw(self, m, 2, st)
			print("DBG drawn charge ", cs.charge, " last ", cs.ctx.last_result, " trace ", m.inputs[2].last_trace)
			if cs.charge != null:
				cs.fire({"point":Vector3(0, 1, 0)})
				print("DBG fired ", cs.last_event)
		await Kit.steps(self, 60)
	K.queue_free()
	await Kit.close(self, m)
