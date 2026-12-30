extends "res://tests/campaign_hand.gd"
const Pairs := preload("res://scripts/creatures/paired_hunt.gd")
const Early := preload("res://tests/campaign_input_early.gd")
const Late := preload("res://tests/campaign_input_late.gd")
const Course := preload("res://scripts/ordan/hub/academy_course.gd")


func _close(c: Node) -> void:
	release_controls()
	c.queue_free()
	await frames(3)
	Physique.forced = ""


func _open(beat: int) -> Course:
	var course := Course.new()
	add_child(course)
	course.prepare(true,false,-1,"atlas" if beat==14 else "ink")
	course.beat = beat
	course.open_prepared()
	current_beat = beat
	attach(course.trial)
	course.trial.guide.go()   # (the opening line has been read)
	return course


func test_atlas_real_cover_and_independent_suns() -> void:
	var room := _open(14)
	var d := room.trial
	var pair := d.get_node_or_null("PairedHunt") as Pairs
	if not t.check(pair!=null and d.active.size()==2,"the pair belongs to the story"):
		await _close(room)
		return
	for a: Creature in d.active:
		a.stagger = 8.0
	await frames(12)
	var eye: Vector3 = d.yard.spawns[0].position+Vector3.UP*1.4
	for a: Creature in d.active:
		var target := a.pos()
		var front: Dictionary = d.projectiles.raycast(eye,target)
		t.check(front.get("collider")==pair.shelf,"centre lane intercepted by real wood")
		var flank: Vector3 = eye + Vector3.BACK*signf(target.z)*2.8
		var clear: Dictionary = d.projectiles.raycast(flank,target)
		t.check(clear.get("collider")!=pair.shelf,"flank has an open line")
	var first := d.active[0]
	d.impact(first,"arcane","bolt",1.0,first.pos(),Vector3.RIGHT)
	t.check(d.active.size()==1 and not d.finished,"one hit unbinds exactly one sun")
	t.check(not pair.shelf.broken,"a flanking shot leaves the shelf intact")
	t.check(Pairs.open(d)==null,"course cannot keep summoning a partner")
	pair.shelf.struck(pair.shelf.global_position+Vector3.UP,750.0,Vector3.RIGHT)
	t.check(pair.shelf.broken,"a physical blow can open the same lane")
	await _close(room)


func test_star_rounds_damaged_shelf_without_phasing() -> void:
	var room := _open(14)
	var d := room.trial
	var pair := d.get_node("PairedHunt") as Pairs
	var a := d.active[0]
	var centre := pair.shelf.global_position
	for star: Creature in d.active:
		star.stagger = 8.0
		for id in star.moves.list:
			star.moves.ready_at[id] = INF   # isolate steering from recoil
	a.set_pose(Transform3D(a.torso.global_basis,centre+Vector3(1.23,1.65,0.08)))
	await frames(12)
	t.check(not a.memory.has("orbit_path"),"intact shelf still asks for a flank")
	pair.shelf.struck(centre+Vector3(0,2.64,-1.14),8.0,Vector3.UP)
	await frames(6)
	if not t.check(is_instance_valid(pair.shelf) and not pair.shelf.broken and a.memory.has("orbit_path"),"one chipped corner activates the detour"):
		await _close(room)
		return
	t.check(d.projectiles._ray(d.hand(),a.pos()).get("collider")==pair.shelf,"remaining wood still occludes the sun")
	a.stagger = 0.0
	var start := d.clock
	var previous := a.pos()
	var slid := true
	var seen := false
	for i in 4*Engine.physics_ticks_per_second:
		await get_tree().physics_frame
		var p := a.pos()
		if p.distance_to(previous)>0.20 or (absf(p.z-centre.z)<1.25 and p.x<centre.x+0.29):
			slid = false
		previous = p
		if absf(p.z-centre.z)>1.85 and d.projectiles._ray(d.hand(),p).is_empty():
			seen = true
			break
	t.check(seen and slid and d.clock-start>0.55,"glides around the solid end, no teleport or instant exposure")
	t.check(d.active.size()==2 and not d.finished and not pair.shelf.broken,"no free kill and no cover removal")
	await _close(room)


func test_coil_marks_a_landing_once_then_clears_on_interrupt() -> void:
	var room := _open(17)
	var d := room.trial
	var pair := d.get_node_or_null("PairedHunt") as Pairs
	if not t.check(pair!=null and d.active.size()==2,"the leeches approach from opposite banks"):
		await _close(room)
		return
	for i in 280:
		if pair.trails.size()>0:
			break
		await get_tree().physics_frame
	if t.check(pair.trails.size()==1,"one coil, a separate second approach"):
		var trail: Dictionary = pair.trails.values()[0]
		var a: Creature = trail.actor
		var lock: Vector3 = a.memory.aim
		t.eq(trail.aim,lock,"the gleam points to the physical leap")
		await act(d,{"move":Vector2.RIGHT,"wait":0.12})
		t.eq(a.memory.aim,lock,"sidestepping after the tell never moves the target")
		a.moves.interrupt("test")
		t.check(not pair.trails.has(a.serial),"no stale path on an interrupted attack")
	await _close(room)


func test_standalone_keeps_one_opponent() -> void:
	for id in ["star_grain","mana_leech"]:
		var d := CreatureDirector.open(self,CreatureDirector.index_of(id),true,false,AcademySession.saved_look())
		t.check(Pairs.open(d)==null and d.active.size()==1,"the ordinary trial remains a solo lesson")
		t.check(not d.active[0].memory.has("orbit_path"),"the shelf never changes solo movement")
		await _close(d.yard)


# The course keeps fighting once the opening pair has gone. Use the
# campaign movement controller to find dry ground while the pen draws.
func stride(axis: Vector2) -> void:
	_move(axis)


func _play_tides(d: CreatureDirector, late: Late) -> void:
	if not t.check(d.course != null and d.course.part > 0, "the first pair fell within its original turn budget"):
		return
	var legs := preload("res://tests/living_legs.gd").new()
	var before := casts
	var seen := {}
	# Same whole-room deadline as the full campaign input run. The
	# physics bound also catches a stalled room clock.
	var left := ceili(maxf(0.0, 100.0 - d.clock) * Engine.physics_ticks_per_second)
	var deadline := Engine.get_physics_frames() + left
	if not d.finished and not d.active.is_empty():
		legs.begin(self, d, true)
	while not stopped and not d.finished and Engine.get_physics_frames() < deadline:
		seen[d.course.part] = true
		var plan := late.next(17, d, _n, d.clock)
		if plan.has("school"):
			# Aim a bolt at the conducting ink, even when a swimmer is
			# below the crosshair. The real release must hit the pool.
			if not d.course.flooded(d.player()):
				for a: Creature in d.active:
					if a.alive and d.course.flooded(a.pos()) and a.pos().y < d.course.num("swim_m"):
						plan = {"school":"lightning", "form":"bolt", "aim":a.pos().slide(Vector3.UP), "size":0.24}
						break
			else:
				plan.school = "arcane"   # avoid shocking our own feet
		await act(d, plan)
	legs.end()
	_move(Vector2.ZERO)
	t.eq(seen.size(), d.course.row.tides.size(), "played every ink tide")
	t.check(casts > before and d.active.is_empty(), "live spells cleared the brood")


func test_both_pairs_clear_through_live_hands() -> void:
	var early := Early.new()
	var late := Late.new()
	for beat: int in [14,17]:
		var room := _open(beat)
		var d := room.trial
		var before := casts
		for n in 18:
			if d.finished or (beat == 17 and d.course != null and d.course.part > 0):
				break
			var plan := early.next(beat,d,n,d.clock) if beat==14 else late.next(beat,d,n,d.clock)
			await act(d,plan)
		t.check(walks>0 and casts>before,"%d used movement and ordinary recognized spells"%beat)
		if beat == 17:
			await _play_tides(d, late)
		t.check(d.finished and d.victory,"cleared the live pair at %d"%beat)
		await _close(room)
