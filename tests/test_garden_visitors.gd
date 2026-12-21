extends Node
## The bonus greenhouse room is independent from the campaign's root lurker.
var t


func _steps(count: int) -> void:
	for i in count:
		await get_tree().physics_frame


func _room() -> CreatureDirector:
	var idx := CreatureDirector.index_of("root_lurker")
	return CreatureDirector.open(self, idx, true, false, {"name": "Student"}, "visitors")


func _bolt(d: CreatureDirector, at: Vector3, school: String) -> void:
	var ev := CastEvent.new()
	ev.caster = d.wizard
	ev.tip = d.hand()
	ev.lock_point = at
	ev.aim_dir = ev.tip.direction_to(at)
	ev.spec = SpellSpec.new()
	ev.spec.form = "bolt"
	ev.spec.subject = school
	ev.spec.speed_mps = 28.0
	ev.spec.power = 1.1
	d.caster.cast.emit(ev)


func test_bolts_interrupt_both_tells_and_complete_only_after_two() -> void:
	var d := _room()
	await _steps(20)
	var g = d.visitors
	var pea = g.actors[0]
	var kite = g.actors[1]
	t.check(d.active.is_empty() and g.alive_count() == 2 and not d.finished, "the two visitors replace the ordinary spawn")
	t.check(d.projectiles.raycast(d.hand(), pea.pos).get("visitor") == pea, "camera and wand can acquire the pea")
	pea.left = 0.01
	await _steps(4)
	t.eq(pea.phase, "tell", "the pea crouches before attacking")
	_bolt(d, pea.pos, "water")
	await _steps(36)
	t.eq(pea.phase, "stunned", "a real flying Water Bolt cancels the spring")
	_bolt(d, pea.pos, "fire")
	await _steps(36)
	t.check(g.alive_count() == 1 and not d.finished, "one visitor left to catch")
	t.check(g.raycast(d.hand(), pea.pos).is_empty(), "the spent pea no longer blocks aim")
	kite.left = 0.01
	await _steps(4)
	_bolt(d, kite.pos, "air")
	await _steps(48)
	t.eq(kite.phase, "stunned", "Air interrupts the inhale and grounds the kite")
	_bolt(d, kite.pos, "earth")
	await _steps(48)
	_bolt(d, kite.pos, "water")
	await _steps(48)
	t.check(d.finished and d.victory and g.alive_count() == 0, "victory on the final visitor")
	d.yard.queue_free()
	await _steps(2)


func test_locked_leap_and_single_punt() -> void:
	var d := _room()
	await _steps(20)
	var pea = d.visitors.actors[0]
	pea.left = 0.01
	await _steps(6)
	var target: Vector3 = pea.goal
	await _steps(90)
	t.check(target.is_equal_approx(pea.goal), "the tell commits to the old position")
	var max_jump := 0.0
	for i in 119:
		await get_tree().physics_frame
		max_jump = maxf(max_jump, d.wizard.f.jump_t)
	t.check(pea.struck and max_jump > 0.15, "a committed leap releases the wizard's feet")
	t.eq(pea.phase, "recover", "recovery leaves time to respond")
	d.yard.queue_free()
	await _steps(2)


func test_spores_have_a_fixed_path_and_a_directional_block() -> void:
	var d := _room()
	await _steps(20)
	var g = d.visitors
	var kite = g.actors[1]
	g.actors[0].left = 60.0
	kite.left = 0.0
	await _steps(2)
	# An exhale aimed to the player's side misses. It must not home.
	kite.goal += Vector3.BACK * 3.0
	kite.left = 0.01
	await _steps(98)
	t.check(not kite.struck, "a sidestep avoids the committed plume")
	var strength := d.ward_strength
	d.guard_button = MOUSE_BUTTON_RIGHT
	kite.phase = "rest"
	kite.left = 0.0
	await _steps(2)
	kite.left = 0.01
	await _steps(98)
	t.check(kite.struck and d.ward_strength < strength and g._safe <= 0, "a front Ward pays for the block and cancels the tug")
	d.guard_button = 0
	kite.phase = "rest"
	kite.left = 0.0
	await _steps(2)
	kite.left = 0.01
	await _steps(98)
	t.check(kite.struck and g._safe > 0.0, "unblocked spores catch the wizard and give brief protection from a second launch")
	d.yard.queue_free()
	await _steps(2)


func test_art_and_telegraph_follow_the_combat_clock() -> void:
	var guest := preload("res://scripts/creatures/garden_visitors.gd")
	for pea in [true, false]:
		var art := preload("res://scripts/creatures/garden_visitor_art.gd").new()
		add_child(art)
		var a := guest.Visitor.new(pea, Vector3.RIGHT * 4)
		a.goal = Vector3.UP
		art.build(pea)
		art.pose(a, 0.0, 0.0)
		t.check(art.body.count > 60 and art.crown.count > 20 and not art.tell.visible, "distinct voxel body, animated crown and quiet rest")
		for phase in ["tell", "attack", "stunned"]:
			a.phase = phase
			art.pose(a, 0.7, 0.5)
			t.check(art.tell.visible and art.tell.light_count > 0, "a bright silhouette for " + phase)
		art.queue_free()
	await _steps(2)
