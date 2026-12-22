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
		await _close(d.yard)


func test_both_pairs_clear_through_live_hands() -> void:
	var early := Early.new()
	var late := Late.new()
	for beat: int in [14,17]:
		var room := _open(beat)
		var d := room.trial
		var before := casts
		for n in 18:
			if d.finished:
				break
			var plan := early.next(beat,d,n,d.clock) if beat==14 else late.next(beat,d,n,d.clock)
			await act(d,plan)
		t.check(walks>0 and casts>before,"%d used movement and ordinary recognized spells"%beat)
		t.check(d.finished and d.victory,"cleared the live pair at %d"%beat)
		await _close(room)
