extends "res://tests/campaign_hand.gd"
## Two recognized strokes. Walk from the ordinary spawn and give the tile
## the velocity of a real Bolt. No test hands a velocity to the puzzle.
const Puzzle := preload("res://scripts/creatures/atlas_puzzle.gd")


func _room() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("rune_snake"),true,false,AcademySession.saved_look(),"lift")
	d.set_meta("story_beat",11)
	d.set_meta("course_step",12)
	d.caster.draw_then_aim = true
	d.caster.show_placeholder = false
	d.yard.caster.capture_mouse = false
	attach(d)
	var m := d.mystery as Puzzle
	m._art = Puzzle.Instruments.new()
	m.add_child(m._art)
	m._art.build(m.lift,m.targets)
	await _rest(d,0.19)
	return d


func _close(d: CreatureDirector) -> void:
	release_controls()
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame
	Physique.forced = ""


func _shoot(d: CreatureDirector, school: String) -> void:
	var n := d.caster.events.size()
	await act(d,{"school":school,"aim":d.mystery.focus(),"size":0.28,"noise":0.0,
		"speed":1.36,"delay":0.01})
	if t.check(d.caster.events.size()==n+1,"new "+school+" cast"):
		var ev: CastEvent = d.caster.events.back()
		t.check(ev.spec.subject==school and ev.spec.form=="bolt" and ev.mana_before>ev.mana_after
			and ev.spec.quality==RecognitionResult.Quality.CLEAN,"clean paid "+school)


func _raise(d: CreatureDirector) -> void:
	var m := d.mystery as Puzzle
	await _shoot(d,"levitation")
	await _rest(d,1.36)
	t.check(m.phase==1 and m.trick_ready() and m.focus().is_equal_approx(Puzzle.FLOATING)
		and m.lesson().school=="telekinesis","normal lesson and optional mark")


func _walk_to_mark(d: CreatureDirector) -> void:
	await act(d,{"toward":Puzzle.MARK,"timeout":7.5,"stop":0.15})
	var error := (d.player()-Puzzle.MARK).slide(Vector3.UP).length()
	t.check(error<0.55,"walk to the launch mark, off by %.3f m"%error)


func _launch(d: CreatureDirector) -> bool:
	var m := d.mystery as Puzzle
	await _shoot(d,"arcane")
	t.check(m.slide==Puzzle.Slide.REST and m.completed<0.0,"nothing moves on release")
	for i in 100:
		if m.slide!=Puzzle.Slide.REST:
			break
		await get_tree().physics_frame
	if not t.check(m.slide==Puzzle.Slide.OUT and m.phase==1,"lateral impulse on contact"):
		return false
	var ev: CastEvent = d.projectiles.event_for(m.arc_serial)
	t.check(ev!=null and ev==d.caster.events.back() and m.speed.normalized().dot(
		ev.aim_dir.slide(Vector3.UP).normalized())>0.975,"real incident direction")
	print("ORDAN_LETTER ",JSON.stringify({"from":_xyz(d.player()),"velocity":_xyz(m.speed),
		"serial":m.arc_serial,"mass":ev.spec.mass_kg,"charge":ev.mana_before-ev.mana_after}))
	return true


func test_step_to_the_mark_and_drive_the_letter_into_the_frame() -> void:
	var d := await _room()
	var m := d.mystery as Puzzle
	await _raise(d)
	await _walk_to_mark(d)
	if await _launch(d):
		var contact := d.clock
		var dock := false
		var linked := true
		for i in 240:
			if m.completed>=0.0 or m.slide==Puzzle.Slide.REST:
				break
			dock = dock or m.slide==Puzzle.Slide.CLAMP
			linked = linked and m._art._letter.position.is_equal_approx(m._letter.global_position)
			await get_tree().physics_frame
		t.check(dock and linked and m.slide==Puzzle.Slide.SEATED and m.focus().is_equal_approx(Puzzle.SOCKET),
			"the swept letter, visual slab and clamp agree")
		t.check(m.completed>contact and m.progress==[1,1] and m.lesson().is_empty() and not d.finished,
			"credit waits for docking and the fan plays before victory")
		await _rest(d,1.63)
		t.check(d.finished and d.victory and d.clock-contact<Puzzle.PAYOFF,
			"an accurate side shot finishes earlier, at normal mana cost")
	await _close(d)


func test_the_wrong_angle_returns_to_hover_and_telekinesis_still_works() -> void:
	var d := await _room()
	var m := d.mystery as Puzzle
	await _shoot(d,"arcane")
	await _rest(d,0.53)
	t.check(m.phase==0 and m.arc_serial==0 and not m.trick_ready(),"no way around Levitation")
	await _raise(d)
	if await _launch(d):
		await _rest(d,0.19)
		t.check(m.focus().x>Puzzle.FLOATING.x+0.25,"a frontal shot pushes away from the catch")
		await _rest(d,2.5)
		t.check(m.trick_ready() and m.focus().is_equal_approx(Puzzle.FLOATING)
			and m.completed<0.0 and m.progress==[1,0],"miss returns the same letter without losing the lift")
		await _shoot(d,"telekinesis")
		await _rest(d,3.1)
		t.check(d.victory and m.slide==Puzzle.Slide.REST,"original finish after a missed push")
	await _close(d)


func test_a_solid_partition_blocks_the_tile_after_the_bolt_has_landed() -> void:
	var d := await _room()
	var m := d.mystery as Puzzle
	await _raise(d)
	await _walk_to_mark(d)
	var wall := StaticBody3D.new()
	wall.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	shape.shape = Courtyard._box(Vector3(2.3,3.6,0.2))
	wall.add_child(shape)
	d.add_child(wall)
	wall.global_position = Vector3(-0.1,1.8,0.34)
	await _rest(d,0.08)
	if await _launch(d):
		var blocked := false
		var peak := m.focus().z
		for i in 180:
			blocked = blocked or m.stopped
			peak = maxf(peak,m.focus().z)
			if m.trick_ready():
				break
			await get_tree().physics_frame
		t.check(blocked and peak< -0.50 and m.trick_ready() and m.focus().is_equal_approx(Puzzle.FLOATING)
			and m.progress==[1,0],"the leading edge meets cover and the letter floats back")
	await _close(d)
