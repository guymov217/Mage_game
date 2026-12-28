extends "res://tests/pair_duel_kit.gd"
## A real creature room, its own creature with its own rules, and the drawn spell (test_pair_beasts, pair_wave_kit).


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


## Aim the same way as the campaign's input player. The Mother hangs
## from a moving lantern. Its rigid root is not the face seen by the
## player. Sample the visible pane again before the ordinary release.
func _sight(d: CreatureDirector, a: Creature, form: String) -> Vector3:
	if a.cid == "moth_mother" and form == "bolt":
		return d.Boss.Mother.aim(a)
	return a.pos()


## Draws and fires at the creature. Null when the drawing did not become a pair.
func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	var ci := d.yard.caster
	d.caster.pool.mana = Tuning.f("mana.max")
	var before: Variant = pairs_in(d).last if is_instance_valid(pairs_in(d).last) else null
	look(d, _sight(d, a, form))
	var sheet := func(first: int) -> Stroke:
		var pen: StrokeSynth = Guide.GuidePen.new(12 + first) if form == "bolt" else StrokeSynth.new(12 + first)
		if form == "bolt":
			pen.direction = Picker.flick(symbols[-1])
		return practised(d.caster, symbols, form, {"symbols": symbols, "ending": form, "noise": 0.0, "size": 0.23, "speed": 1.2, "comma_s": 0.55,
		"events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}, pen, first)
	await draw_until(d.yard, d.caster, symbols, form, sheet)
	if ci.charged():
		await Kit.steps(self, 4)
		if is_instance_valid(a):
			look(d, _sight(d, a, form))
		await tap(d.yard, ci.wand_hand())
	for i in 4:
		await Kit.steps(self, 1)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last != before:
			return pairs_in(d).last
	return null
