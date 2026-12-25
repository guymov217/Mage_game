extends "res://tests/duel_a_kit.gd"
## Chapter four's loose leaf, in the actual hall. The setup isolates the
## first crack. The ice and failed Earth shots travel from the real wand.
const Boss := preload("res://scripts/creatures/boss_ai.gd")
const Atlas := Boss.Atlas
const Leaf := Atlas.Leaf


func _room(story := true) -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("open_tome"),true,false,AcademySession.saved_look())
	d.caster.draw_then_aim = true
	d.yard.caster.frame_clock = true
	d.yard.magister.frame_clock = true
	if story:
		d.set_meta("story_beat",Leaf.STORY)
		d.set_meta("course_step",16)
	for i in 15:
		await get_tree().physics_frame
	d.active[0].memory.ribbon_until = INF   # (a page has turned: the ribbon hangs out)
	Atlas._ribbon_visible(d.active[0],true)
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await frames(2)
	Physique.forced = ""


func _hit(a: Creature, school: String, piece: String, serial: int) -> void:
	a.director.impact(a,school,"bolt",1.0,a.part_target(piece),Vector3.RIGHT,"",piece,serial)


func _crack(a: Creature) -> void:
	_hit(a,"blades","bookmark",91)
	_hit(a,"earth","left_binding",92)
	_hit(a,"earth","left_binding",94)


func _cast(d: CreatureDirector, at: Vector3, symbol: String) -> void:
	var cam := d.yard.magister
	for i in 5:
		var way := cam.global_position.direction_to(at)
		cam.yaw = atan2(way.x,way.z)
		cam.pitch = asin(way.y)
		cam.place(0.0)
	d.caster._on_released(stroke(symbol,"bolt",0.26,0.13,7181),at)
	t.check(d.yard.caster.charged() and d.caster.fire(d.caster.aim_at()),"ordinary aimed "+symbol)
	for i in 52:
		await get_tree().physics_frame


func test_fold_replaces_committed_spikes_and_never_adds_health() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	_hit(a,"blades","bookmark",91)
	m.next = "floor_page"
	a.next_attack = a.age
	Boss.tick(a,0.0)
	a.telegraph = 0.0
	Boss.fire(a)
	t.check(m.has("bridge") and m.floor_until>a.age,"a committed bridge")
	_hit(a,"earth","left_binding",92)
	_hit(a,"earth","left_binding",94)
	if t.check(Atlas.folded(a),"the first crack lifts the leaf"):
		var leaf: Leaf = m.fold
		t.check(not m.has("bridge") and m.floor_until==0.0,"no conflicting spike strip")
		t.check(m.hits==2 and m.goal==3,"unchanged binding count")
		var seam := leaf.seam()
		var given: float = m.jam_until
		leaf.set_motion_preference("off")
		var first := []
		var second := []
		Atlas.Art._crease(first,leaf,a.age)
		Atlas.Art._crease(second,leaf,a.age+0.01)
		t.check(first.size()>100 and first.size()<300 and first==second,"static marks, no idle jitter")
		d.wizard.f.teleport(leaf.side(-1.0))
		await frames(6)
		t.check(not Atlas.folded(a) and leaf.collision_layer==0,"the left step clears the lane")
		t.check(seam.is_equal_approx(leaf.seam()) and m.jam_until==given,"room anchor and jam do not follow the student")
		_hit(a,"earth","spine",93)
		await frames(4)
		t.check(d.finished and d.victory,"the very next stone can finish")
	await _close(d)


func test_real_stone_stops_at_page_and_ice_opens_it_without_a_free_hit() -> void:
	var d := await _room()
	var a := d.active[0]
	var m := a.memory
	_crack(a)
	await frames(5)
	if t.check(Atlas.folded(a),"story only"):
		var leaf: Leaf = m.fold
		var at := leaf.seam()
		var hit: Dictionary = d.projectiles.raycast(d.hand(),a.pos())
		t.check(hit.get("collider")==leaf,"the sheet intercepts the old aim line")
		await _cast(d,at,"square")
		t.check(Atlas.folded(a) and m.hits==2,"another Earth Bolt hits the physical page")
		await _cast(d,at,"triangle")
		t.check(not Atlas.folded(a) and leaf.icy and leaf.collision_layer==0,"a real Ice Bolt quenches it")
		t.check(a.alive and m.hits==2 and not d.finished,"the ice is consumed by the page")
		for i in 70:
			await get_tree().physics_frame
		t.check(not m.has("fold"),"no hidden collider after the pages fall")
	await _close(d)


func test_both_sides_stay_available_after_a_slow_response() -> void:
	var d := await _room()
	var a := d.active[0]
	_crack(a)
	if t.check(Atlas.folded(a),"starts with the crease raised"):
		var leaf: Leaf = a.memory.fold
		var at := leaf.pulse_at
		a.age = at-0.02
		leaf.tick()
		t.eq(leaf.pulse_at,at,"full warning before a floor strike")
		a.age = at+0.001
		leaf.tick()
		t.check(leaf.pulse_at>a.age and Atlas.folded(a),"the strip pulses without opening itself")
		d.wizard.f.teleport(leaf.side(1.0))
		await frames(6)
		t.check(not Atlas.folded(a) and not leaf.icy,"the right step also opens it")
	await _close(d)


func test_practice_retains_the_original_book() -> void:
	var d := await _room(false)
	var a := d.active[0]
	_crack(a)
	t.check(a.memory.hits==2 and a.memory.unbound and not a.memory.has("fold"),"unbound in practice without the story leaf")
	await _close(d)
