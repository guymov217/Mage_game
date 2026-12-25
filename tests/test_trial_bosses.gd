extends Node
## Regression checks for the seven Academy puzzles. Use the real rigid bodies,
## director and voxel impacts. The board uses drawn symbols through the caster.
var t


func _open(key: String) -> CreatureDirector:
	var d := CreatureDirector.open(self, CreatureDirector.index_of(key), true)
	for i in 3:
		await get_tree().physics_frame
	t.eq(d.active.size(), 1, "one boss in " + key)
	return d


func _impact(d: CreatureDirector, school: String, part := "", payload := "") -> void:
	if d.active.is_empty():
		t.check(false, "puzzle ended before " + school)
		return
	var a: Creature = d.active[0]
	var point := a.pos() if part == "" else a.part_target(part)
	d.impact(a, school, "bolt", 1.0, point, Vector3.RIGHT, payload)


func _win(d: CreatureDirector) -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(d.active.is_empty() and d.finished and d.victory, "the solution awards a trial win")
	d.yard.queue_free()
	Physique.forced = ""


func _windup(a: Creature) -> void:
	a.next_attack = a.age
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(a.telegraph >= 0.3, "an attack starts with a readable warning")


func test_tome_stops_turning_after_the_bookmark_burns() -> void:
	var d := await _open("open_tome")
	var a := d.active[0]
	_impact(d,"fire","left_pages")
	t.eq(a.memory.stage, 0, "burning a page does not burn the bookmark")
	t.check(a.alive and a.lost_fraction() > 0.0, "a failed answer still chips the book")
	await _windup(a)
	t.check(not a.memory.marks.is_empty(), "a bridge appears")
	_impact(d,"water","bookmark")
	t.check(a.active_part("bookmark"), "water cannot erase the bookmark")
	d.impact(a, "fire", "beam", 1.0, a.part_target("bookmark"), Vector3.RIGHT, "", "", 42)
	t.check(not a.active_part("bookmark"), "the actual cloth cells leave the book")
	t.check(a.alive and a.telegraph == 0.0 and a.memory.marks.is_empty(), "the burning bookmark interrupts the page")
	d.impact(a, "fire", "beam", 1.0, a.part_target("left_binding"), Vector3.RIGHT, "", "", 42)
	t.check(a.alive, "one continuous beam cannot solve both steps")
	_impact(d,"earth","right_pages")
	t.check(a.alive, "a page is not the leather cover")
	_impact(d,"earth","left_binding")
	await _win(d)


func test_pages_change_the_floor_and_launch_the_written_spell() -> void:
	var d := await _open("open_tome")
	var a := d.active[0]
	for page in ["earth","fire","water"]:
		await _windup(a)
		t.check(a.memory.symbol.get_child_count() > 1, "a legible glyph on the book")
		a.telegraph = 0.001
		await get_tree().physics_frame
		await get_tree().physics_frame
		t.eq(a.memory.page, page, "the floor takes on the school of the new page")
		t.eq(d.projectiles._shots.back().school, page, "the written spell flies from the book")
		match page:
			"earth":
				t.check(a.memory.marks[0].get_child(0) is StaticBody3D, "the bridge supports a body")
			"fire":
				t.check(a.memory.struck, "standing in lava hurts the wizard")
			"water":
				t.check(d.has_effect("slow"), "standing in the flood slows the wizard")
	_impact(d,"fire","bookmark")
	t.check(a.memory.marks.is_empty(), "burning the bookmark clears the flood")
	d.yard.queue_free()
	Physique.forced = ""


func _copy(d: CreatureDirector, symbol: String, ending := "burst") -> void:
	var synth := StrokeSynth.new(hash(symbol + ending) & 0xffff)
	var stroke := synth.draw({"symbol": symbol, "ending": ending, "noise": 0.2, "size": 0.25, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var n := d.caster.events.size()
	d.caster._on_released(stroke, d.active[0].pos())
	t.eq(d.caster.events.size(), n+1, "recognized " + symbol)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_lecturer_reads_the_players_actual_glyph() -> void:
	var d := await _open("forgotten_lecturer")
	var a := d.active[0]
	await _windup(a)
	var mana: float = d.caster.pool.mana
	await _copy(d,"M")
	t.check(d.caster.pool.mana >= mana, "stealing the spell refunds the cost")
	t.eq(a.memory.stage, 1, "copying Fire steals the first spell")
	await _windup(a)
	await _copy(d,"square")
	await _win(d)


func test_wrong_chalk_glyph_returns_the_same_spell() -> void:
	var d := await _open("forgotten_lecturer")
	var a := d.active[0]
	await _windup(a)
	await _copy(d,"square","bolt")
	t.eq(a.memory.stage, 0, "a wrong copy cannot earn a mark")
	t.eq(a.memory.wrong_spell, d.caster.events.back(), "the lecturer saved the actual cast")
	while a.telegraph > 0.0:
		await get_tree().physics_frame
	var reflected := false
	for shot in d.projectiles._shots:
		if shot.enemy and shot.spec == d.caster.events.back().spec:
			reflected = true
	t.check(reflected, "a mistake sends the original spell back at the player")
	d.yard.queue_free()
	Physique.forced = ""


func test_whale_seals_two_pools_before_the_final_blow() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	_impact(d,"ice","whale")
	t.eq(a.memory.pools.size(), 3, "striking the whale leaves the exits open")
	var floor_gate: Area3D = a.memory.current
	var wall_gate: Area3D = a.memory.pools[1]
	d.pool_hit(a, floor_gate, "earth", "", floor_gate.global_position)
	t.eq(a.memory.pools.size(), 3, "earth leaves the ink flowing")
	d.pool_hit(a, floor_gate, "ice", "", floor_gate.global_position)
	var under_floor := false
	var inside_wall := false
	for i in 380:
		await get_tree().physics_frame
		under_floor = under_floor or a.pos().y < 0.0
		inside_wall = inside_wall or a.pos().z > Tuning.f("court.size_z_m")*0.5
	t.check(under_floor and inside_wall, "the body travels inside both walls and floor")
	t.check(a.memory.current == wall_gate and a.memory.mode == "breach", "breaches from the wall")
	d.pool_hit(a, wall_gate, "fire", "", wall_gate.global_position)
	t.eq(a.memory.pools.size(), 1, "one open pool")
	for i in 380:
		await get_tree().physics_frame
	var final_pool: Area3D = a.memory.current
	_impact(d,"earth","whale")
	await _win(d)
	t.check(not is_instance_valid(final_pool), "last ink pool vanishes while the defeated body is still falling")


func test_whale_retargets_if_the_exit_closes_mid_breach() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	var first: Area3D = a.memory.current
	d.pool_hit(a, first, "ice", "", first.global_position)
	for i in 265:
		await get_tree().physics_frame
	t.eq(a.memory.mode, "surface", "the whale is emerging")
	var closing: Area3D = a.memory.current
	d.pool_hit(a, closing, "fire", "", closing.global_position)
	t.eq(a.memory.mode, "dive", "retreat behind the sealed wall")
	for i in 370:
		await get_tree().physics_frame
	t.check(a.memory.mode == "breach" and a.visual.visible, "the last pool remains playable")
	for part: VoxelPart in a.parts:
		if not part.severed:
			t.check(not part.freeze and part.collision_layer != 0, "the articulated whale is solid again")
	_impact(d,"earth","whale")
	await _win(d)


func test_mother_requires_water() -> void:
	var d := await _open("moth_mother")
	_impact(d,"fire","lantern")
	_impact(d,"water","moth_02")
	t.eq(d.active.size(), 1, "dousing a moth leaves the lantern lit")
	_impact(d,"water","lantern")
	await _win(d)


func test_moth_devours_long_lines_but_pauses_protect_a_chain() -> void:
	var d := await _open("moth_mother")
	var pen := d.yard.caster
	pen.frame_clock = true
	pen.begin(pen.wand_hand())
	for i in 80:
		await get_tree().physics_frame
		pen.pen_to(pen.stroke.crosshair + Vector2(i,0))
	for i in 72:
		await get_tree().physics_frame
	if t.check(pen.drawing, "a comma after a short stroke resets the swarm"):
		for i in 160:
			await get_tree().physics_frame
			if not pen.drawing:
				break
			pen.pen_to(pen.stroke.crosshair + Vector2(80,i))
	t.check(not pen.drawing and pen.cancel_reason == "creature", "the moths ate a long line")
	d.yard.queue_free()
	Physique.forced = ""


func test_mirror_demands_a_change_of_school() -> void:
	var d := await _open("mirror_double")
	var a := d.active[0]
	_impact(d,"water")
	_impact(d,"water")
	t.check(a.alive and a.memory.stage == 1, "a repeated school is reflected")
	_impact(d,"ice")
	await _win(d)


func test_mirror_copies_the_last_three_casts_in_order() -> void:
	var d := await _open("mirror_double")
	var a := d.active[0]
	await _copy(d,"M")
	await _copy(d,"square","bolt")
	await _copy(d,"M","beam")
	await _copy(d,"triangle","bolt")
	var recent: Array = d.caster.events.slice(1)
	t.eq(a.memory.pattern, recent, "the fourth cast displaces the first")
	for copy in recent:
		await _windup(a)
		t.eq(a.memory.echo, copy, "original stroke, form, power and payload")
		a.telegraph = 0.001
		await get_tree().physics_frame
		await get_tree().physics_frame
		var replayed := false
		for shot in d.projectiles._shots + d.projectiles._fields:
			if shot.enemy and shot.spec == copy.spec:
				replayed = true
		t.check(replayed, "replayed " + copy.spec.form)
	d.yard.queue_free()
	Physique.forced = ""


func test_tree_grows_cover_and_guards_the_glass() -> void:
	var d := await _open("pot_heart")
	var a := d.active[0]
	await _windup(a)
	var seed: Node3D = a.memory.sprout
	var origin := seed.global_position
	for i in 40:
		await get_tree().physics_frame
	t.check(seed.global_position.distance_to(origin) > 0.5, "the seed travels to the growth site")
	a.telegraph = 0.001
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(not a.memory.seeds.is_empty() and a.memory.seeds[0] is Breakable, "a seed grows breakable cover")
	_impact(d,"earth","glass_pot")
	_impact(d,"telekinesis","canopy")
	t.eq(a.memory.stage, 0, "the glass is guarded by roots")
	_impact(d,"telekinesis","roots")
	_impact(d,"earth","trunk")
	t.eq(a.memory.stage, 1, "the trunk is not the glass")
	_impact(d,"earth","glass_pot")
	t.eq(a.memory.stage, 2, "the heart is exposed")
	_impact(d,"fire","mask")
	t.check(a.alive, "the hit must reach the heart")
	var screen: Breakable = a.memory.seeds[0]
	_impact(d,"fire","heart")
	await _win(d)
	t.check(not is_instance_valid(screen), "the screen leaves with the heart")


func test_storm_must_starve_before_steam_is_possible() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	_impact(d,"water")
	_impact(d,"fire")
	t.eq(a.memory.charges, 2, "the unfed interval must come first")
	var returned := false
	for i in 370:
		await get_tree().physics_frame
		for shot in d.projectiles._shots:
			if shot.enemy and shot.school == "lightning" and shot.power > 1.0:
				returned = true
	t.check(returned, "absorbed spells power a lightning discharge")
	t.check(a.memory.hungry, "a quiet interval starves the cloud")
	_impact(d,"water")
	_impact(d,"fire")
	t.check(a.alive and not a.memory.hungry, "two separate casts feed the storm")
	for i in 370:
		await get_tree().physics_frame
	_impact(d,"water","","fire")
	await _win(d)


## End-to-end. Aim the real crosshair by turning the camera, draw in real
## simulation time, let Jolt choose the lock point and the bolts' first hit.
func _look(cam: MagisterCam, target: Vector3) -> void:
	for i in 5:
		var facing := cam.global_position.direction_to(target)
		cam.yaw = atan2(facing.x, facing.z)
		cam.pitch = clampf(asin(facing.y), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)


func _aim_and_cast(d: CreatureDirector, glyph: String) -> void:
	var a := d.active[0]
	var cam := d.yard.magister
	var pen := d.yard.caster
	var target := a.pos()
	match a.cid:
		"open_tome":
			target = a.part_target("bookmark" if glyph == "M" else "left_binding")
		"moth_mother":
			# Lead the moving lamp by the time to draw and launch the wave.
			target = a.part_target("lantern") + Vector3(0,-0.36,0.92)
		"pot_heart":
			var parts := {"C":"roots","square":"glass_pot","M":"heart"}
			target = a.part_target(parts[glyph])
			if glyph == "square":
				# The jar is open at its center. Strike the lower rim.
				target = a.part_target("heart") - Vector3.UP * 0.92
		"ink_whale":
			if glyph == "triangle":
				target = a.memory.pools.back().global_position
			elif glyph == "M":
				target = a.memory.pools[1].global_position
			else:
				target = a.part_target("eye_near")
	_look(cam, target)
	var s := StrokeSynth.new(hash(glyph + "bolt") & 0xffff)
	var drawn: Stroke
	if glyph != "steam":
		drawn = s.draw({"symbol": glyph, "ending": "bolt", "noise": 0.6, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	else:
		drawn = StrokeSynth.new(17).draw({"symbols":["wave","M"],"ending":"bolt","noise":0.25, "size":0.23,
				"speed":1.2,"comma_s":0.55,"events":true,"hz":120,"screen":get_viewport().get_visible_rect().size})
	var count := d.caster.events.size()
	pen.begin(pen.wand_hand())
	# The first sample of the generated gesture is wherever the hand
	# started. CasterInput begins at the crosshair, so replay the deltas.
	var p := 1
	while pen.drawing and pen.stroke_time() < drawn.released_at:
		await get_tree().physics_frame
		while pen.drawing and p < drawn.size() and pen.stroke_time() >= drawn.times[p]:
			pen.pen_to(drawn.crosshair + drawn.points[p] - drawn.points[0])
			p += 1
	if not t.check(pen.drawing, "%s can complete the %s stroke" % [a.cid, glyph]):
		return
	pen.release()
	if d.caster.draw_then_aim:
		# (the tree sways while he draws: he looks again, as in the game, and lets it go where the heart is now)
		if glyph == "M":
			_look(cam, a.part_target("heart"))
		t.check(d.caster.fire(), "charged " + glyph)
	if t.eq(d.caster.events.size(), count + 1, "one cast on release"):
		var spec: SpellSpec = d.caster.events.back().spec
		t.eq(spec.form, "bolt", "the flick produced a moving spell")
		if glyph == "steam":
			t.eq([spec.subject,spec.payload], ["water","fire"], "one real mixed steam spell")
		else:
			t.eq(d.glyph(spec.subject), glyph, "the recognizer read " + glyph)
		t.check(not spec.backfire, "did not backfire")
	for i in 105:
		await get_tree().physics_frame
		if d.finished:
			break


func test_all_seven_solutions_through_the_wand() -> void:
	var solutions := {
		"moth_mother": ["wave"], "mirror_double": ["wave", "triangle"],
		"pot_heart": ["C", "square", "M"], "devouring_cloud": ["steam"],
		"open_tome": ["M", "square"], "ink_whale": ["triangle", "M", "square"],
		"forgotten_lecturer": ["M", "square"],
	}
	for key: String in solutions:
		var d := await _open(key)
		d.yard.caster.frame_clock = true
		d.yard.magister.frame_clock = true
		d.caster.draw_then_aim = key == "pot_heart"
		d.caster.show_placeholder = false
		for i in 40:
			await get_tree().physics_frame
		for glyph: String in solutions[key]:
			if d.finished or d.active.is_empty():
				t.check(false, key + " ended too soon")
				break
			for i in 640:
				var a := d.active[0]
				if key == "devouring_cloud" and not a.memory.hungry:
					await get_tree().physics_frame
				elif key == "forgotten_lecturer" and a.telegraph <= 0.0:
					await get_tree().physics_frame
				else:
					break
			await _aim_and_cast(d, glyph)
		t.check(d.victory and d.finished, "%s solved by aimed spells (last hint: %s)" % [key, d.status])
		var book: Dictionary = Save.get_value("ordan_bestiary", {})
		t.check(book.has(key) and book[key].core, key + " records its own core")
		d.yard.queue_free()
		await get_tree().process_frame
		await get_tree().physics_frame
	Physique.forced = ""
