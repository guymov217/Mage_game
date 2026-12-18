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


func _impact(d: CreatureDirector, school: String) -> void:
	if d.active.is_empty():
		t.check(false, "puzzle ended before " + school)
		return
	var a: Creature = d.active[0]
	d.impact(a, school, "bolt", 1.0, a.pos(), Vector3.RIGHT)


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
	_impact(d,"water")
	t.check(a.alive and a.lost_fraction() > 0.0, "a failed answer still chips the book")
	await _windup(a)
	t.check(not a.memory.marks.is_empty(), "a bridge appears")
	_impact(d,"fire")
	t.check(a.alive and a.telegraph == 0.0 and a.memory.marks.is_empty(), "the burning bookmark interrupts the page")
	_impact(d,"earth")
	await _win(d)


func _copy(d: CreatureDirector, symbol: String) -> void:
	var synth := StrokeSynth.new(hash(symbol + "burst") & 0xffff)
	var stroke := synth.draw({"symbol": symbol, "ending": "burst", "noise": 0.2, "size": 0.25, "events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
	var n := d.caster.events.size()
	d.caster._on_released(stroke, d.active[0].pos())
	t.eq(d.caster.events.size(), n+1, "recognized " + symbol)
	await get_tree().physics_frame
	await get_tree().physics_frame


func test_lecturer_reads_the_players_actual_glyph() -> void:
	var d := await _open("forgotten_lecturer")
	var a := d.active[0]
	await _windup(a)
	await _copy(d,"M")
	t.eq(a.memory.stage, 1, "copying Fire steals the first spell")
	await _windup(a)
	await _copy(d,"square")
	await _win(d)


func test_whale_seals_two_pools_before_the_final_blow() -> void:
	var d := await _open("ink_whale")
	var a := d.active[0]
	_impact(d,"earth")
	t.eq(a.memory.pools.size(), 3, "physical damage leaves ink pools open")
	_impact(d,"ice")
	_impact(d,"fire")
	t.eq(a.memory.pools.size(), 1, "one open pool")
	_impact(d,"earth")
	await _win(d)


func test_mother_requires_water() -> void:
	var d := await _open("moth_mother")
	_impact(d,"fire")
	t.eq(d.active.size(), 1, "the lantern stays lit")
	_impact(d,"water")
	await _win(d)


func test_mirror_demands_a_change_of_school() -> void:
	var d := await _open("mirror_double")
	var a := d.active[0]
	_impact(d,"water")
	_impact(d,"water")
	t.check(a.alive and a.memory.stage == 1, "a repeated school is reflected")
	_impact(d,"ice")
	await _win(d)


func test_tree_grows_cover_and_guards_the_glass() -> void:
	var d := await _open("pot_heart")
	var a := d.active[0]
	await _windup(a)
	a.telegraph = 0.001
	await get_tree().physics_frame
	await get_tree().physics_frame
	t.check(not a.memory.seeds.is_empty() and a.memory.seeds[0] is Breakable, "a seed grows breakable cover")
	_impact(d,"earth")
	t.eq(a.memory.stage, 0, "the glass is guarded by roots")
	_impact(d,"telekinesis")
	_impact(d,"earth")
	t.eq(a.memory.stage, 2, "the heart is exposed")
	_impact(d,"fire")
	await _win(d)


func test_storm_must_starve_before_steam_is_possible() -> void:
	var d := await _open("devouring_cloud")
	var a := d.active[0]
	_impact(d,"water")
	_impact(d,"fire")
	t.eq(a.memory.charges, 2, "the unfed interval must come first")
	for i in 370:
		await get_tree().physics_frame
	t.check(a.memory.hungry, "a quiet interval starves the cloud")
	_impact(d,"water")
	_impact(d,"fire")
	await _win(d)


## End-to-end. Aim the real crosshair by turning the camera, draw in real
## simulation time, let Jolt choose the lock point and the bolts' first hit.
func _aim_and_cast(d: CreatureDirector, glyph: String) -> void:
	var a := d.active[0]
	var cam := d.yard.magister
	var pen := d.yard.caster
	var target := a.pos()
	for i in 5:
		var facing := cam.global_position.direction_to(target)
		cam.yaw = atan2(facing.x, facing.z)
		cam.pitch = clampf(asin(facing.y), deg_to_rad(Tuning.f("camera.pitch_min_deg")), deg_to_rad(Tuning.f("camera.pitch_max_deg")))
		cam.place(0.0)
	var s := StrokeSynth.new(hash(glyph + "bolt") & 0xffff)
	var drawn := s.draw({"symbol": glyph, "ending": "bolt", "noise": 0.6, "size": 0.25,
			"events": true, "hz": 120, "screen": get_viewport().get_visible_rect().size})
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
	if t.eq(d.caster.events.size(), count + 1, "one cast on release"):
		var spec: SpellSpec = d.caster.events.back().spec
		t.eq(spec.form, "bolt", "the flick produced a moving spell")
		t.eq(d.glyph(spec.subject), glyph, "the recognizer read " + glyph)
		t.check(not spec.backfire, "did not backfire")
	for i in 105:
		await get_tree().physics_frame
		if d.finished:
			break


func test_all_seven_solutions_through_the_wand() -> void:
	var solutions := {
		"moth_mother": ["wave"], "mirror_double": ["wave", "triangle"],
		"pot_heart": ["C", "square", "M"], "devouring_cloud": ["wave", "M"],
		"open_tome": ["M", "square"], "ink_whale": ["triangle", "M", "square"],
		"forgotten_lecturer": ["M", "square"],
	}
	for key: String in solutions:
		var d := await _open(key)
		d.yard.caster.frame_clock = true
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
