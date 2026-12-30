extends "res://tests/mouth_kit.gd"
const ID := "lift_carry"
const ORDER := "space+levitation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _floor_ward()


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and notes.has("pressure"),"the single instant on the floor owns the wound")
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
		t.eq(offer.call(),"rune","ground crossing")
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


func _floor_ward() -> void:
	var m := await duel()
	await lane(m,5.37,5.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return notes.has("pressure")) and not notes.has("ward"),"a front ward leaves the ground below the shins open")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func test_real_lift_then_crossing_restores_the_ordinary_fall() -> void:
	var m := await duel()
	await lane(m,5.34,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var y := f.torso.global_position.y
	var gravity := f.torso.gravity_scale
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one warning"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		if t.check(await until(HZ,func():return notes.has("lifted") and hits.size()==1),"the floor took a shin then began to lift"):
			t.check(q.gate.passes==1 and hits[0].part!=f.head and hits[0].h.velocity.y>0.0,"first pass from below")
			if t.check(await until(HZ,func():return notes.has("carried")),"a second ring admitted the rising body"):
				t.check(q.gate.passes==2 and notes.rise>=0.66 and f.torso.global_position.y>y+0.46,"real height before the transfer")
				t.check((f.torso.global_position-notes.landing).slide(UP).length()<0.43 and f.has_meta(&"ord_shuttle_cast"),"the advertised destination")
				t.check(await until(HZ*2,func():return notes.has("released")),"one temporary support")
				await Kit.steps(self,HZ)
				t.check(f.torso.global_position.y<y+0.42 and not f.has_meta(&"ord_shuttle_cast") and f.torso.gravity_scale==gravity,"ordinary solver owns the rest of the fall")
	await Kit.close(self,m)


func test_gravity_removes_support_after_the_real_wound_before_crossing() -> void:
	var m := await duel()
	await lane(m,5.34,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("lifted")),"real support"):
			pairs_of(m).touch("gravity","blunt",f.torso.global_position)
			await Kit.steps(self,HZ*2)
			t.check(hits.size()==1 and notes.has("grounded") and not notes.has("carried") and not f.has_meta(&"ord_shuttle_cast"),"the first wound survives the interrupted ferry")
	await Kit.close(self,m)


func test_sidestepping_sealing_and_new_cover_under_a_chiming_exit() -> void:
	await mouth_warning(ID,ORDER)


func test_a_block_placed_at_the_last_moment_stops_the_second_pass() -> void:
	var m := await duel()
	await lane(m,5.34,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"an announced exit"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		if t.check(await until(HZ,func():return notes.has("lifted")),"the body started rising"):
			flue_cover(m.court,q.to+UP*1.46,Vector3(1.12,2.18,1.17))
			await Kit.steps(self,HZ*2)
			t.check(q.gate.passes==1 and notes.has("obstructed") and not notes.has("carried"),"destination tested again on the crossing")
			t.check(not f.has_meta(&"ord_shuttle_cast") and notes.has("released"),"the failed crossing ended the support")
	await Kit.close(self,m)
