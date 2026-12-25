extends "res://tests/pair_kit.gd"
## Creatures answer the unique pairs: a beast in the lane takes the drawn Bolt as a wizard does, pushed, chipped and held.


func _beast(m: DuelMatch, cid: String, at: Vector3) -> Creature:
	CreatureDirector.encounters()   # (loads the bestiary)
	var d := CreatureDirector.new()
	d.name = "OpenCreatures"
	d.yard = m.court
	d.wizard = m.wizard(0)
	d.caster = m.court.casting
	m.court.add_child(d)
	return d.spawn(cid, at)


func test_a_beast_answers_every_attacking_pair() -> void:
	for row: Array in [[["Y", "M"], "gripped"], [["plus", "triangle"], "locked"], [["triangle", "plus"], "blinded"], [["M", "Y"], ""],
			[["heart", "C"], "held"], [["C", "heart"], "gripped"], [["horseshoe", "M"], "lodged"], [["three_arcs", "triangle"], ""]]:
		var m := await lab_match(row[0])
		await lane(m)
		m.wizard(1).f.teleport(Vector3(5.0, 0.0, -4.0), true)
		var a := _beast(m, "alchemy_toad", Vector3(1.6, 0.7, 2.6))
		if not t.check(a != null, "a toad in the lane"):
			return
		await Kit.steps(self, 40)
		var from := a.pos()
		var cells: int = a.visual.cell_count()
		var c := await cast_pair(m, row[0], "bolt", a.pos())
		if t.check(c != null, "%s Bolt is cast" % [row[0]]):
			var told: Dictionary = c.told
			var fast := 0.0
			for i in 2 * HZ:
				await get_tree().physics_frame
				if not is_instance_valid(a) or not a.alive:
					break
				fast = maxf(fast, a.torso.linear_velocity.length())
			if row[1] != "":
				t.check(told.has(row[1]), "%s: the beast is %s: %s" % [row[0], row[1], told.keys()])
			if is_instance_valid(a):
				t.check(a.visual.cell_count() < cells or not a.alive, "%s takes matter off it: %d to %d" % [row[0], cells, a.visual.cell_count()])
				t.check(fast > 0.15 or a.pos().distance_to(from) > 0.05, "%s moves it: %.2f m/s" % [row[0], fast])
		await Kit.close(self, m)
