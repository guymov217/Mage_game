extends "res://tests/dark_floor_kit.gd"
const ID := "pop_up"
const ORDER := "animation+beasts"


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
		t.eq(offer.call(),"wall","moving lane")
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
			t.check(notes.has("pressure") and hits.size()>=1 and hits.size()<=2,"bounded contacts on this moving body")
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


func test_a_real_volume_outranks_a_nearer_stool_and_both_hits_share_one_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.49,5.0)
	var f := m.wizard(1).f
	var floor_ := foot_of(m.wizard(0).f)
	var stool := _bench(m,floor_+Vector3.BACK*0.91)
	var paper := _bench(m,floor_+Vector3.FORWARD*1.41)
	paper.model = "book"
	var uid := paper.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var limit: float = c.budget
		t.check(c.prop.get("id")==uid and is_instance_valid(stool) and not stool.broken,"a visible book is preferred")
		if t.check(await until(2*HZ,func():return hits.size()>=2),"the cover and the folding animal both hit"):
			t.check(notes.get("printed")==1 and notes.has("bite") and hits[0].h!=hits[1].h,"two different contacts from one volume")
			t.check(hits[0].h.momentum()+hits[1].h.momentum()<=limit+0.001,"no second full attack budget")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==2 and _slots(m,0)==0,"one bite then the paper is gone")
	await Kit.close(self,m)


func test_a_printed_pup_can_be_sent_away_without_breaking_the_book() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.27,5.0)
	var floor_ := foot_of(m.wizard(0).f)
	_bench(m,floor_+Vector3.BACK*1.07)
	var target := floor_.lerp(foot_of(m.wizard(1).f),0.31)
	var c := await cast_pair(m,BOOK[ID],"raise",target)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(notes.has("open") and await until(2*HZ,func():return notes.has("printed")),"the open book printed a separate physical animal"):
			t.check(_slots(m,0)==2 and c.pets.size()==1,"stand and animal share the cap")
			var pet: CharacterBody3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",pet.global_position+UP*0.23)
			t.check(notes.has("scared") and _slots(m,0)==1 and is_instance_valid(c.press),"Psychic took only the animal")
			if t.check(await until(2*HZ,func():return int(notes.printed)>1),"one new foldling on a later page"):
				var point: Vector3 = c.press.global_position
				pairs_of(m).touch("fire","bolt",point)
				t.check(notes.has("burned") and not is_instance_valid(c.press) and _slots(m,0)==1,"fire destroys the press but leaves the pup")
				await Kit.steps(self,2*HZ)
				t.eq(notes.printed,2,"no more prints after fire")
	await Kit.close(self,m)


func test_a_blade_can_tear_the_cover_before_the_first_print() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.56,5.0)
	var floor_ := foot_of(m.wizard(0).f)
	_bench(m,floor_+Vector3.BACK*1.07)
	var c := await cast_pair(m,BOOK[ID],"raise",floor_.lerp(foot_of(m.wizard(1).f),0.56))
	if windy_paid(c,ID,"raise") and t.check(is_instance_valid(c.press),"printed lectern"):
		var notes: Dictionary = c.told
		var point: Vector3 = c.press.global_position
		c.blade(point-UP*0.57,point+UP*0.57,0.09)
		await Kit.steps(self,2*HZ)
		t.check(notes.has("torn") and not notes.has("printed") and _slots(m,0)==0,"no page survived the cut")
	await Kit.close(self,m)


func test_necromancy_intercepts_the_volume_before_it_can_open() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.29,5.0)
	_bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*1.07)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("charges")),"a physical book left the hand"):
			pairs_of(m).touch("necromancy","bolt",c.thrown[0].pos)
			await Kit.steps(self,HZ)
			t.check(notes.has("seized") and not notes.has("pressure") and not notes.has("printed"),"nothing came out of an intercepted book")
	await Kit.close(self,m)
