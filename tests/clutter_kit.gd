extends "res://tests/root_floor_kit.gd"
## Supply real court matter before the sweep. Empty-room and quota
## cases clear or reserve their own material explicitly.


func lane(m: DuelMatch,gap := 10.0,z := 2.6) -> void:
	await super(m,gap,z)
	for seat in 2:
		_bench(m,foot_of(m.wizard(seat).f)+Vector3.BACK*1.17)
	await Kit.steps(self,2)


var _separate_stools := false


func _room_for_ending(id: String,form: String) -> CreatureDirector:
	_separate_stools = id=="unwatched" and form in ["beam","wall"]
	var d := await room("alchemy_toad")
	_separate_stools = false
	return d


func room(key: String) -> CreatureDirector:
	var d := await super(key)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var at: Vector3 = d.active[0].pos()
	var to: Vector3 = (d.player()-at).slide(UP).normalized()
	for step: float in [1.31,2.63,4.83]:
		# Three available stools at their original range. The middle
		# one stood directly across the long launch and blocked it.
		# Wall sends two real hulls, each with a separate approach.
		var side := -1.12 if _separate_stools and is_equal_approx(step,2.63) else 1.12
		var site := at+to*step+to.cross(UP)*side
		var b := Breakable.make(d.yard,"ac_low_wall","wood",site,0.0,shape,UP*0.36,[],{},false,0.31)
		b.has_chunk_model = false
	await Kit.steps(self,2)
	return d


func _moving(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.93 if id in ["steered_prop","ceiling_drop"] else 5.0)
	if id in ["steered_prop","ceiling_drop"]:
		_approach_stock(m.court,foot_of(m.wizard(0).f),Vector3.RIGHT)
	else:
		_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.07)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,order)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[id],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[id],"bolt",0.24,first))
	if t.check(ci.charged(),"a real Bolt is waiting"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.53)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"actual motion at release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,id,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(3*HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			t.check(notes.has("pressure") and hits.size()>=1 and hits.size()<=3,"bounded contacts on this moving body")
	await Kit.close(self,m)


func _bench(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var b := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	b.has_chunk_model = false
	return b


func _no_chairs(m: DuelMatch,at: Vector3) -> void:
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	for i in 120:
		var item := Stock.nearest(m.court,at,false)
		if item.is_empty():
			break
		Stock.take(item)
	await Kit.steps(self,3)


func _slots(m: DuelMatch,seat: int) -> int:
	var n := 0
	for child: Node in m.court.get_children():
		if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",0)==m.wizard(seat).f.get_instance_id():
			n += 1
	return n
