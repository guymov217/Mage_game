extends "res://tests/dark_floor_kit.gd"
const ID := "false_wells"
const ORDER := "illusion+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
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
	await moving_aperture(ID,ORDER)


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _open_one(m: DuelMatch) -> Node:
	await lane(m,6.54,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1 and c.told.get("images")==3,"one swept body and three drawn copies"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("well") and marks.get("pressure")==f.get_instance_id()),"a paid body opened a well"):
			return c
	return null


func test_four_swirls_only_one_live_pit() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _open_one(m)
	if is_instance_valid(c) and t.check(c.fields.size()==1,"one live zone"):
		var q: Dictionary = c.fields[0]
		var copies: Array = c._copies(q)
		if t.check(copies.size()==3,"three false wells"):
			var first: Vector3 = copies[0]
			var gap := first.distance_to(q.at)
			t.check(is_equal_approx(float(q.merge)-float(q.t),Tuning.f("combo.illusion_gravity.merge_s")),"the authored bluff window")
			await Kit.steps(self,HZ/2)
			t.check(c._copies(q).size()==3 and c._copies(q)[0].distance_to(q.at)<gap*0.67,"the bluff gives away the centre")
			t.check(await until(HZ,func():return c.told.has("merged")) and c._copies(q).is_empty() and c.fields.size()==1,"only the real pull survives the merge")
	await Kit.close(self,m)


func test_levitation_releases_a_real_inward_pull() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _open_one(m)
	if is_instance_valid(c):
		var f := m.wizard(1).f
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("pull")),"a real well moved the victim"):
			var drag: Vector3 = marks.pull
			t.check(drag.length()>0.0 and drag.length()<=Tuning.f("combo.max_push")+0.001 and marks.get("caught")==f,"one bounded pull on the contacted fighter")
			c.felt("levitation",f.torso.global_position,0.69,0.0,f.torso.global_position)
			t.check(c.pulls.is_empty() and marks.get("free")==f.get_instance_id(),"the victim is released")
			await Kit.steps(self,HZ/3)
			t.check(not is_instance_valid(c) or c.pulls.is_empty(),"the same cast cannot pay for a second pull")
	await Kit.close(self,m)


func test_light_on_a_copy_exposes_the_real_zone() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _open_one(m)
	if is_instance_valid(c) and t.check(c.fields.size()==1,"one landing"):
		var q: Dictionary = c.fields[0]
		var copies: Array = c._copies(q)
		if t.check(not copies.is_empty(),"copies have not yet collapsed"):
			var spot: Vector3 = copies[0]+UP*0.19
			c.felt("light",spot,0.16,1.0,spot)
			t.check(c.told.has("revealed") and c._copies(q).is_empty(),"the visible light strips every phantom")
			t.check(c.fields.size()==1 and is_same(c.fields[0],q),"the actual gravity zone was not dispelled")
	await Kit.close(self,m)


func test_one_body_impact_and_physical_rubble() -> void:
	var m := await lab_match(BOOK[ID])
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _open_one(m)
	if is_instance_valid(c):
		var budget_: float = c.budget
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and hits[0].h.momentum()<=budget_+0.001 and hits[0].h.momentum()>=minf(budget_,Tuning.f("combo.min_body_impact"))-0.001,"a single paid body within the floor and ceiling")
	await Kit.close(self,m)
	await well_ammo(ID)


func test_light_reveals_the_spiral_away_from_its_centre() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _open_one(m)
	if is_instance_valid(c) and t.check(c.fields.size()==1,"a real well"):
		var q: Dictionary = c.fields[0]
		var edge: Vector3 = q.at+Vector3.RIGHT*float(q.radius)*0.62
		t.check(edge.distance_to(q.at)>0.67 and c._copies(q).size()==3,"the beam will miss the hub")
		c.lit_segment(edge+UP*0.11,edge+UP*0.44,0.051,m.wizard(1).f)
		t.check(c.told.has("revealed") and c._copies(q).is_empty() and c.fields.size()==1,"a narrow beam pierced the spiral without cancelling the gravity")
	await Kit.close(self,m)
