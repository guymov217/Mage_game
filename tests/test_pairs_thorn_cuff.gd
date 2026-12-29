extends "res://tests/dark_floor_kit.gd"
const ID := "thorn_cuff"
const ORDER := "blades+nature"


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
	var id := ID
	var order := ORDER
	var m := await lab_match(BOOK[id])
	await lane(m,5.6,5.0)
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
			t.check(await until(4*HZ,func():return not hits.is_empty()),"intercept the advancing rival")
			await Kit.steps(self,HZ/2)
			var own := true
			for entry: Dictionary in hits:
				own = own and entry.part.fighter==f
			t.check(notes.has("pressure") and own and hits.size()>=1 and hits.size()<=5,"only contacts on this runner")
	await Kit.close(self,m)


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
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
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


func test_brisk_strokes_rasp_only_the_original_limb() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.cuffs.is_empty() and not hits.is_empty()),"the edge seated a real cuff"):
		var q: Dictionary = c.cuffs[0]
		var p: VoxelPart = q.p
		t.check(p==hits[0].part and p.fighter==f,"only the wounded limb")
		await Kit.steps(self,HZ/3)
		p.linear_velocity = Vector3.ZERO
		p.angular_velocity = Vector3.ZERO
		c.animate(0.0)
		var before := int(q.hits)
		p.linear_velocity = Vector3.RIGHT*Tuning.f("combo.thorn_cuff.speed_mps")*1.38
		c.animate(0.0)
		c.animate(0.0)
		t.check(q.hits==before+1,"one rising crossing and no duplicate on a held pull")
		await Kit.steps(self,2)
		var found := false
		for hit: Dictionary in hits:
			if hit.h.has_meta(&"cuff_nick"):
				found = true
				t.check(hit.part==p and hit.h.kind=="cut" and not hit.h.can_sever,"a shallow cut on that same limb only")
		t.check(found and c.cuffs.size()==1,"a real scratch cannot grow another cuff")
	await Kit.close(self,m)


func test_counter_cuts_only_the_live_cuff() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.61,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.cuffs.is_empty()),"thorns seated"):
		var q: Dictionary = c.cuffs[0]
		var at: Vector3 = q.p.to_global(q.local)
		c.blade(at+UP*2.0,at+UP*3.0,0.01)
		t.eq(c.cuffs.size(),1,"a high miss")
		c.blade(at-UP*0.25,at+UP*0.25,0.01)
		t.check(c.cuffs.is_empty() and c.told.cut_free==q.p,"blade severs the woody cuff")
	await Kit.close(self,m)


func test_fire_burns_the_live_cuff_off() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.86,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.cuffs.is_empty()),"live wood"):
		var q: Dictionary = c.cuffs[0]
		pairs_of(m).touch("fire","bolt",q.p.to_global(q.local))
		t.check(c.cuffs.is_empty() and c.told.get("burnt")==q.p,"fire destroys the woody object on contact")
	await Kit.close(self,m)


func test_earth_deflects_the_incoming_crescent() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"real flying crescent"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		var notes: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",p.pos)
		t.check(notes.has("blunted") and p.vel.length()<before.length() and p.vel.angle_to(before)>0.15,"actual deflection")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("cuffed"),"an intercepted edge leaves no cuff")
	await Kit.close(self,m)
