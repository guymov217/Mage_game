extends "res://tests/pair_duel_kit.gd"
## The unique pairs in the campaign's creature rooms: a real room, its own creature with its own rules, the drawn spell.


func room(key: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of(key), true)
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	d.yard.caster.human = false
	d.caster.show_placeholder = false
	d.wizard.f.untouchable = true          # (his foe may do what it likes: this is about what he does to it)
	await Kit.steps(self, 60)
	for i in 400:
		if not d.guide.calm():
			break
		d.guide.go()
		await Kit.steps(self, 1)
	return d


func shut(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await Kit.steps(self, 3)


func look(d: CreatureDirector, at: Vector3) -> void:
	var cam := d.yard.magister
	for i in 7:
		var way := at - cam.global_position
		cam.yaw = atan2(way.x, way.z)
		cam.pitch = atan2(way.y, Vector2(way.x, way.z).length())
		cam.place(0.0)
	d.wizard.face_yaw = cam.yaw


func pairs_in(d: CreatureDirector) -> Node:
	return d.yard.get_node_or_null(Pairs.NAME)


## Draws and fires at the creature. Null when the drawing did not become a pair.
func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	var ci := d.yard.caster
	d.caster.pool.mana = Tuning.f("mana.max")
	var before: Node = pairs_in(d).last
	look(d, a.pos())
	var pen := Guide.GuidePen.new(12)
	pen.direction = Picker.flick(symbols[-1])
	var st: Stroke = (pen if form == "bolt" else StrokeSynth.new(12)).draw({"symbols": symbols, "ending": form, "noise": 0.0, "size": 0.23,
		"speed": 1.2, "comma_s": 0.55, "events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size})
	await draw(d.yard, st, ci.wand_hand())
	if ci.charged():
		await Kit.steps(self, 4)
		if is_instance_valid(a):
			look(d, a.pos())
		await tap(d.yard, ci.wand_hand())
	for i in 4:
		await Kit.steps(self, 1)
		if pairs_in(d).last != before:
			return pairs_in(d).last
	return null


func answers(key: String, forms := ["bolt"], ids := BOOK.keys()) -> void:
	for id: String in ids:
		for form: String in forms:
			var d := await room(key)
			var a: Creature = d.active[0]
			var cells: int = a.visual.cell_count()
			var c := await cast_at(d, a, BOOK[id], form)
			if t.check(c != null, "%s %s in the room of %s" % [id, form, key]):
				var told := {}
				var fast := 0.0
				for i in roundi(2.5 * HZ):
					await get_tree().physics_frame
					if is_instance_valid(c):
						told = c.told
					if not is_instance_valid(a) or not a.alive:
						break
					fast = maxf(fast, float(a.last_knock.get("dv", 0.0)))
				var left: int = a.visual.cell_count() if is_instance_valid(a) and a.alive else 0
				print("BEAST %-14s %-10s %-5s cells %d of %d, push %.2f m/s, cry %s, %s" % [key, id, form, cells - left, cells, fast,
					a.reactor().last_cry if is_instance_valid(a) else "-", told.keys()])
				t.check(left < cells, "%s %s takes matter off %s: %d of %d" % [id, form, key, cells - left, cells])
				t.check(fast > 0.0 or left == 0, "%s %s is felt by %s" % [id, form, key])
			await shut(d)


func test_small() -> void:
	await answers("alchemy_toad")


func test_large() -> void:
	await answers("living_bell")


func test_pot_heart() -> void:
	await answers("pot_heart")


func test_moth_mother() -> void:
	await answers("moth_mother")


func test_a_placed_pair_waits_under_a_great_beast() -> void:
	for row: Array in [["pot_heart", "brand", "rune"], ["pot_heart", "lifeline", "wall"], ["moth_mother", "wildfire", "rune"], ["moth_mother", "prism", "nova"]]:
		var d := await room(row[0])
		var a: Creature = d.active[0]
		var way := (d.player() - a.pos()).slide(UP).normalized()
		d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * (3.0 if row[2] == "nova" else 5.0), true)
		await Kit.steps(self, 20)
		var cells: int = a.visual.cell_count()
		var c := await cast_at(d, a, BOOK[row[1]], row[2])
		if t.check(c != null, "%s %s before %s" % [row[1], row[2], row[0]]):
			t.check(await until(4 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "%s %s reaches %s" % [row[1], row[2], row[0]])
		await shut(d)


func test_the_room_keeps_its_own_spells_and_its_own_silence() -> void:
	var d := await room("pot_heart")
	var a: Creature = d.active[0]
	t.check(await cast_at(d, a, ["M"]) == null and pairs_in(d).casts.is_empty(), "one school alone goes the room's ordinary way")
	var c := await cast_at(d, a, BOOK.wildfire, "wall")
	if t.check(c != null, "a hedge"):
		d.guide.wait = TrialGuide.STORY      # (the world stands still for a reader)
		d.guide.left = 9.0
		await Kit.steps(self, 3)
		var was: float = c.age
		await Kit.steps(self, 30)
		t.check(c.age == was, "while the room waits the hedge waits: %.2f s" % (c.age - was))
		d.guide.go()
		await Kit.steps(self, 5)
		t.check(is_instance_valid(c) and c.age > was, "and goes on with it")
	d.mystery = Node.new()                   # (a puzzle room answers to its own spells only)
	d.add_child(d.mystery)
	t.check(not pairs_in(d).live(), "a puzzle keeps the ordinary mixes")
	d.set_physics_process(false)
	await shut(d)


## Steam, magma and mud: all their forms, on a beast that walks. What is laid on the floor is laid where it stands.
func test_every_form_of_the_first_wave() -> void:
	for id: String in WAVE:
		for form: String in Pairs.forms_of(BOOK[id]):
			if form in ["bolt", "imbue"]:      # (the Bolt has its own tests; a Mantle answers whoever strikes its owner)
				continue
			var d := await room("alchemy_toad")
			var a: Creature = d.active[0]
			var way := (d.player() - a.pos()).slide(UP).normalized()
			d.wizard.f.teleport(Vector3(a.pos().x, d.player().y - d.wizard.f.torso.global_position.y, a.pos().z) + way * (2.4 if form in ["nova", "burst"] else 5.0), true)
			await Kit.steps(self, 20)
			var cells: int = a.visual.cell_count()
			var c := await cast_at(d, a, BOOK[id], form)
			if t.check(c != null, "%s %s in a creature's room" % [id, form]):
				var told: Dictionary = c.told
				t.check(await until(5 * HZ, func(): return not is_instance_valid(a) or not a.alive or a.visual.cell_count() < cells), "%s %s takes matter off the toad: %s" % [id, form, told.keys()])
				print("BEAST-FORM %-12s %-6s cells %d, %s" % [id, form, cells - (a.visual.cell_count() if is_instance_valid(a) and a.alive else 0), told.keys()])
			if form == "beam":
				d.yard.caster.unpress(d.yard.caster.wand_hand())
			await shut(d)
