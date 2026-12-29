extends "res://tests/dark_floor_kit.gd"
const ID := "herder"
const ORDER := "beasts+animation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await _moving(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.12)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func _moving(id: String, order: String) -> void:
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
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
			t.check(await until(HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			t.check(notes.has("pressure") and hits.size()==1,"bounded contacts on this moving body")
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


func test_no_material_means_no_summons_or_hits() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.73,5.0)
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("no_prop") and c.struck.is_empty() and c.pets.is_empty() and _slots(m,0)==0,"can't make a free attack from thin air")
	await Kit.close(self,m)


func test_herder_bites_the_chair_and_only_the_chair_strikes_the_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.51,5.0)
	var f := m.wizard(1).f
	var item := _bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.06)
	var uid := item.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ,func():return notes.has("nipped")),"the dog bites real furniture"):
			t.check(notes.woke==uid and notes.nipped==uid and c.chair.origin_id==uid and c.chair.kg>0.0,"real material and weight")
			t.check(_slots(m,0)==2 and c.pets.size()==1 and c.chair.keeper==c.pets[0],"two separate summons")
			if t.check(await until(2*HZ,func():return not hits.is_empty()),"a chair hit the rival"):
				t.check(notes.get("rammed")==f.get_instance_id() and not notes.has("bite"),"the dog never bites a wizard")
				t.check(hits[0].h.school=="animation" and hits[0].h.momentum()<=budget+0.001,"one bounded material strike")
				await Kit.steps(self,HZ/2)
				t.check(hits.size()==1 and _slots(m,0)==0,"seat and shepherd spent")
	await Kit.close(self,m)


func test_one_spare_slot_is_not_enough_and_the_stool_is_preserved() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.22,5.0)
	for i: int in Tuning.i("duel.max_summons")-1:
		var node := Node.new()
		m.court.add_child(node)
		node.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var before := _slots(m,0)
	var stool := _bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*0.91)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("full") and not c.told.has("woke") and _slots(m,0)==before,"dog refunded the unpaired slot")
		t.check(is_instance_valid(stool) and not stool.broken and not stool.is_queued_for_deletion(),"no material spent")
	await Kit.close(self,m)


func test_a_frightened_dog_leaves_a_moving_chair_without_a_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.28,5.0)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.07)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("nipped")),"shepherd started the charge"):
			var start: Vector3 = c.chair.global_position
			var old_axis: Vector3 = c.chair.axis
			pairs_of(m).touch("psychic","bolt",c.pets[0].global_position+UP*0.26)
			if t.check(notes.has("wander") and notes.has("scared") and _slots(m,0)==1,"only furniture survives"):
				await Kit.steps(self,HZ/6)
				t.check(c.chair.foe==null and c.chair.global_position.distance_to(start)>0.17 and old_axis.dot(c.chair.axis)<0.88,"body still moves but veers off the attack line")
				await Kit.steps(self,2*HZ)
				t.check(_slots(m,0)==0 and not notes.has("pressure"),"aimless motion ends without retargeting")
	await Kit.close(self,m)


func test_necromancy_can_remove_the_chair_before_the_ram() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.27,5.0)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.07)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("nipped")),"a chair is on its way"):
			pairs_of(m).touch("necromancy","bolt",c.chair.global_position)
			await Kit.steps(self,HZ)
			t.check(notes.has("seized") and _slots(m,0)==0 and not notes.has("pressure"),"no invisible bite after seizure")
	await Kit.close(self,m)


func test_bot_requires_both_free_summons_even_with_a_visible_bench() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	var f := m.wizard(1).f
	_bench(m,foot_of(f)+Vector3.BACK*1.12)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"bot book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> bool:
			return m.bot._pairs.reasons(me,foe,["bolt"]).any(func(row):return row.pair==ORDER)
		t.check(offer.call(),"the court has space for a dog and a chair")
		var occupied := Node.new()
		occupied.set_meta(&"raised_by",f.get_instance_id())
		m.court.add_child(occupied)
		t.check(not offer.call(),"the remaining single slot is insufficient")
		occupied.remove_meta(&"raised_by")
		t.check(offer.call(),"the released slot is usable immediately")
	await Kit.close(self,m)
