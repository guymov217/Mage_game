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
	var ground_row: bool = form == "wall" and symbols in [BOOK["stone_box"], BOOK["mantis"], BOOK["retriever"], BOOK["iron_beetle"], BOOK["bat"]]
	var aimed_wall: bool = ground_row or (form == "wall" and symbols == BOOK["skater"])
	# Burst leaves on the release even with draw-then-aim enabled.
	var late_fan: bool = form == "burst" and symbols in [BOOK["late_double"],BOOK["green_hour"],BOOK["feather_clock"],BOOK["hanging_drops"],BOOK["arc_cage"],BOOK["lodestone_hour"],BOOK["rust_hour"]]
	if aimed_wall or late_fan:
		# Use the academy's draw-then-aim control. The toad moves during the stroke.
		d.caster.draw_then_aim = true
	look(d, a.pos())
	var sheet := func(first: int) -> Stroke:
		var pen: StrokeSynth = Guide.GuidePen.new(12 + first) if form == "bolt" else StrokeSynth.new(12 + first)
		if form == "bolt":
			pen.direction = Picker.flick(symbols[-1])
		return practised(d.caster, symbols, form, {"symbols": symbols, "ending": form, "noise": 0.0, "size": 0.23, "speed": 1.2, "comma_s": 0.55,
		"events": true, "hz": HZ, "screen": get_viewport().get_visible_rect().size}, pen, first)
	await draw_until(d.yard, d.caster, symbols, form, sheet)
	if late_fan:
		var release: CastEvent = d.caster.last_event
		t.check(d.caster.draw_then_aim and not Caster.is_fired_form(form) and not ci.charged()
			and release!=null and release.spec!=null and release.spec.form==form
			and release.spec.subject=="time" and release.spec.payload==GlyphBank.school_of(symbols[1])
			and release.mana_before>release.mana_after, "time fan fires on the paid release")
	if aimed_wall:
		t.check(ci.charged(), "a real wall charge before the moving target is sighted")
	if ci.charged():
		await Kit.steps(self, 4)
		if aimed_wall:
			# The first hop can start during the release animation. Watch
			# for it while aiming, then take the ground mark on landing.
			var moving := false
			for frame in HZ:
				if not ci.charged() or not is_instance_valid(a):
					break
				var speed := a.torso.linear_velocity.slide(UP).length()
				if speed > 4.0 or a.in_air():
					moving = true
				if (moving or frame >= HZ / 2) and speed < 1.5 and not a.in_air():
					break
				await Kit.steps(self,1)
			t.check(ci.charged(),"the wall is still in hand when the lane opens")
		if is_instance_valid(a):
			if ground_row:
				# Sight exposed floor on the approach. A ray into the toad can
				# meet its skin before it reaches the ground the row needs.
				var toward := (d.player() - a.pos()).slide(UP).normalized()
				var v := a.torso.linear_velocity.slide(UP)
				var mark := a.pos().slide(UP) + toward * clampf(v.dot(toward) * 0.5, 0.92, 1.28)
				look(d, mark)
			else:
				look(d, a.pos())
		await tap(d.yard, ci.wand_hand())
	for i in 4:
		await Kit.steps(self, 1)
		if is_instance_valid(pairs_in(d).last) and pairs_in(d).last != before:
			if aimed_wall and is_instance_valid(a):
				print("WALL_ENTRY lock=", pairs_in(d).last.ev.lock_point, " toad=", a.pos(), " v=", a.torso.linear_velocity)
			return pairs_in(d).last
	return null
