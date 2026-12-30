extends Node
## Cover the exact tick between the final breach of one act and the
## new arena, before the following swim can install its ice and islands.
const Whale := preload("res://scripts/creatures/ink_whale_boss.gd")
const Acts := Whale.Acts
var t


func _open() -> CreatureDirector:
	var d := CreatureDirector.open(self,CreatureDirector.index_of("ink_whale"),true,false,AcademySession.saved_look())
	if d.challenge:
		d.challenge.stop()
	for i in 3:
		await get_tree().physics_frame
	var a := d.active[0]
	a.next_attack = a.age+99.0
	a.memory.beat_at = a.age+99.0
	a.memory.beat = 1
	return d


func _close(d: CreatureDirector) -> void:
	d.yard.queue_free()
	await get_tree().process_frame
	await get_tree().physics_frame


func _first_hit(part: int) -> int:
	var order: Array = Acts.cfg().parts
	for i in order.size():
		if int(order[i])==part:
			return i
	return -1


func _cross(d: CreatureDirector, into: int) -> void:
	var a := d.active[0]
	var m := a.memory
	m.hits = _first_hit(into)-1
	Acts.step(a,0.0)
	Acts._beach(a,Vector3.ZERO)
	t.eq(Acts.next(a).id,"belly","the last real opening remains visible")
	a.last_part = "whale"
	Whale.hit(a,"earth","",a.pos())
	m.up_until = a.age
	m.dazed_until = a.age
	Whale.tick(a,0.0)
	t.check(m.mode=="dive" and Acts.act(a)==into and m.part!=into,"score leads the arena by one tick")
	d.clue.advance(0.0)
	var wait: Dictionary = d.clue.step
	t.check(wait.id=="under" and wait.shut and not wait.walk and not d.clue.plan().has("school"),
		"no spell, old ice or new target during the dive")
	t.check(wait.done[0]==m.hits and wait.parts==[0,0],"keep the earned hit without showing a future objective")
	Whale.tick(a,0.0)
	d.clue.advance(0.0)
	t.eq(m.part,into,"the next tick installs the arena")


func test_flood_waits_for_ink_and_allows_fresh_ice_without_stone() -> void:
	var d := await _open()
	var a := d.active[0]
	t.check(not a.memory.has("ices"),"no ice list before the flood")
	_cross(d,Acts.FLOOD)
	t.eq(d.clue.step.id,"freeze","the flood now takes Ice Bolts")
	a.memory.islands.clear()
	var mark := Acts.next(a)
	var at: Vector3 = mark.at
	t.check(mark.id=="freeze" and mark.school=="ice" and at.is_finite()
		and at.distance_to(d.player())<4.0,"make ice nearby when no stone is left")
	var ice := SpellSpec.new()
	ice.subject = "ice"
	(a.memory.sea.get_meta("spell_mark") as Callable).call(ice,at)
	t.eq(Acts.next(a).id,"bait","only real ice is a place to stand")
	await _close(d)


func test_circle_replaces_old_ice_before_showing_the_new_path() -> void:
	var d := await _open()
	var a := d.active[0]
	a.memory.hits = _first_hit(Acts.FLOOD)
	Acts.step(a,0.0)
	Acts.freeze(a,Vector3.ZERO)
	_cross(d,Acts.CIRCLE)
	t.check(a.memory.ices.is_empty() and d.clue.step.id=="ring" and d.clue.step.school=="ice",
		"the old patch does not tell the player to wait")
	var islands: Array = a.memory.islands
	a.memory.islands = []
	t.check(Acts.next(a).shut and Acts.next(a).id=="under","no target on an unplaced circle")
	a.memory.islands = islands
	await _close(d)
