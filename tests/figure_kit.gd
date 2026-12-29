extends "res://tests/dark_floor_kit.gd"
## A single freestanding ornament or a wooden bench on an empty lane.
## The collider is tall enough that the release ray strikes the prop.


func figure(m: DuelMatch,stone: bool,at: Vector3) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.89,1.73,0.74)
	var b := Breakable.make(m.court,"env_urn" if stone else "env_bench","clay" if stone else "wood",at,0.0,box,UP*0.865,[],{},false,1.0)
	b.has_chunk_model = false
	return b


func count_woken(m: DuelMatch,seat: int) -> int:
	var n := 0
	for child: Node in m.court.get_children():
		if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",0)==m.wizard(seat).f.get_instance_id():
			n += 1
	return n


func wake_target(m: DuelMatch,id: String,stone: bool,dist: float) -> Dictionary:
	var enemy := m.wizard(1).f
	var at := foot_of(enemy)+Vector3.LEFT*dist
	at.y = enemy.ground_level
	var b := figure(m,stone,at)
	var uid := b.get_instance_id()
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[id],"bolt",at+UP*1.06)
	if not windy_paid(c,id,"bolt"):
		return {}
	var notes: Dictionary = c.told
	if not t.check(await until(2*HZ,func():return notes.get("figure",-1)==uid),"the struck real object is the summon"):
		return {}
	if not t.check(is_instance_valid(c) and c.walkers.size()==1 and count_woken(m,0)==1,"one material actor occupies one slot"):
		return {}
	return {"cast":c,"w":c.walkers[0],"notes":notes,"uid":uid}
