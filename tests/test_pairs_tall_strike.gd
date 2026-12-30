extends "res://tests/dark_floor_kit.gd"
const ID := "tall_strike"
const ORDER := "gravity+lightning"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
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
		t.eq(offer.call(),"bolt","a frontal Ward leaves the sky open")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.ward = true
		t.eq(offer.call(),"beam","guarded stationary target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","guarded footfall")
		foe.ward = false
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"burst","same close choice through Ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_fall_obeys_full_warning_dodge_lift_and_inserted_roof() -> void:
	await gravity_warning(ID,ORDER)


func test_highest_metal_rod_spares_the_wearer_even_when_both_are_in_range() -> void:
	var m := await duel()
	# Same unobstructed lane as the rod-removal control.
	await lane(m,6.18,6.85)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"fixed marker"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		t.check(c._highest(q).f==f,"the rival was the exposed receiver before placing the rod")
		var pillar := BoxShape3D.new()
		pillar.size = Vector3(0.34,3.46,0.34)
		var rod := Breakable.make(m.court,"ac_low_wall","iron",q.at+Vector3.FORWARD*0.98,0.0,pillar,UP*1.73,[],{},false)
		await Kit.steps(self,4)
		var peak: Dictionary = c._highest(q)
		t.check(is_instance_valid(rod) and peak.kind=="rod" and peak.at.distance_to(q.at+Vector3.FORWARD*0.98+UP*3.46)<0.05 and peak.at.y>f.head.global_position.y,"the physical rod won the height test")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and notes.has("earthed") and not notes.has("linked") and not notes.has("limp"),"iron grounds the entire charge rather than chaining back")
	await Kit.close(self,m)


func test_contact_burns_the_exposed_part_and_can_never_double_hit_a_single_body() -> void:
	var m := await duel()
	await lane(m,6.04,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.marks.is_empty(),"one pending stroke"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var target: Dictionary = c._highest(q)
		t.check(target.f==f and target.at.y>=f.head.global_position.y,"the rival's own tallest point")
		if is_instance_valid(m.wizard(1).hat) and not m.wizard(1).hat.flown:
			m.wizard(1).hat.fly()
			var bare: Dictionary = c._highest(q)
			t.check(bare.kind!="hat" and bare.at.y<=target.at.y+0.001,"a detached hat is no longer a target")
		if t.check(await until(HZ*2,func():return not hits.is_empty()),"the strike found a body after the change"):
			t.check(notes.peak!="hat" and hits[0].h.kind=="burn" and hits[0].h.velocity.y<0.0,"fresh landing, descending burn")
			t.check(hits[0].part.fighter==f and not hits[0].h.point.is_equal_approx(Vector3.ZERO),"the vertical burn reaches a particular body part")
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not notes.has("linked"),"no second self-hit from a link")
	await Kit.close(self,m)


func test_earth_disarms_a_pending_strike_before_it_can_limp_or_chain() -> void:
	var m := await duel()
	await lane(m,5.86,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.marks.is_empty(),"a real warning"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",c.marks[0].at+UP*0.16)
		await Kit.steps(self,HZ)
		t.check(notes.has("grounded") and hits.is_empty() and not notes.has("pressure") and not notes.has("limp"),"a grounding cast ends this channel")
	await Kit.close(self,m)


func test_a_rod_whose_collision_is_gone_before_the_flash_cannot_ground_a_stroke() -> void:
	var m := await duel()
	await lane(m,6.18,6.85)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one live warning"):
		var q: Dictionary = c.marks[0]
		var notes: Dictionary = c.told
		var pillar := BoxShape3D.new()
		pillar.size = Vector3(0.34,3.46,0.34)
		var rod := Breakable.make(m.court,"ac_low_wall","iron",q.at+Vector3.FORWARD*0.98,0.0,pillar,UP*1.73,[],{},false)
		await Kit.steps(self,3)
		t.check(c._highest(q).kind=="rod","the intact high rod could conduct")
		rod.collision_layer = 0
		await Kit.steps(self,2)
		t.check(c._highest(q).f==f,"no invisible rod after its collision is removed")
		if t.check(await until(HZ*2,func():return not hits.is_empty()),"the exposed body received the one paid bolt"):
			t.check(hits.size()==1 and not notes.has("earthed") and notes.get("peak","")!="rod","no ghost diversion")
	await Kit.close(self,m)
