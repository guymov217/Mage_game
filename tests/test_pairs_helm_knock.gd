extends "res://tests/dark_floor_kit.gd"
const ID := "helm_knock"
const ORDER := "arcane+sound"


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


func _glass(m: DuelMatch,f: Fighter) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.17,1.84,0.41)
	var b := Breakable.make(m.court,"ac_low_wall","glass",foot_of(f)+Vector3.BACK*0.87,0.0,shape,UP*0.92,[],{},false)
	b.has_chunk_model = false
	return b


func test_real_helm_or_chest_doubles_the_daze_but_greaves_and_nearby_glass_do_not() -> void:
	var spans := []
	for ids: Array in [[],["greaves"],["helmet"],["lorica"]]:
		var m := await duel()
		await lane(m,5.93,5.0)
		var f := m.wizard(1).f
		f.set_armor_pieces(ids)
		var glass := _glass(m,f)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("dazed")),"a physical body rang"):
				t.check(f.stagger>0.0 and hits.size()==1 and hits[0].h.school=="arcane","one impact and a real daze")
				t.check(notes.has("metal")==("helmet" in ids or "lorica" in ids),"live upper metal only")
				spans.append(notes.span)
				await Kit.steps(self,HZ)
				t.check(not glass.broken and hits.size()==1 and not notes.has("silenced"),"nearby glass and voices are untouched")
		await Kit.close(self,m)
	if t.check(spans.size()==4,"all four bodies"):
		t.check(is_equal_approx(spans[0],spans[1]) and is_equal_approx(spans[2],spans[3]) and is_equal_approx(spans[2],spans[0]*Tuning.f("combo.arcane_sound.helm_mult")),"only real helmet or chest metal multiplies the daze")


func test_air_strips_the_sound_but_space_swallows_the_entire_force() -> void:
	for school: String in ["air","space"]:
		var m := await duel()
		await lane(m,6.21,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"live force body"):
			var notes: Dictionary = c.told
			pairs_of(m).touch(school,"blunt",c.thrown[0].pos)
			await Kit.steps(self,HZ)
			t.check(not notes.has("dazed") and not notes.has("metal") and not notes.has("plain"),"no ring after counter")
			if school=="air":
				t.check(notes.has("damped") and hits.size()==1 and notes.has("pressure"),"force still hits")
			else:
				t.check(notes.has("swallowed") and hits.is_empty(),"no force through Space")
		await Kit.close(self,m)


func test_held_beam_keeps_battering_without_a_second_control_or_a_second_budget() -> void:
	var m := await duel()
	await lane(m,6.04,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		var budget: float = c.budget
		if t.check(await until(HZ,func():return notes.has("dazed")),"one shared claim"):
			var deadline: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(await until(HZ,func():return hits.size()>=2 and notes.has("sustained")),"held contact reached the same body")
			await Kit.steps(self,HZ/2)
			var total := 0.0
			for row: Dictionary in hits:
				total += row.h.momentum()
			t.check(RuneTrap._cc_until[f.get_instance_id()]==deadline and total<=budget+0.001 and not notes.has("silenced"),"no renewed daze or excess impact")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_nova_focus_leaves_the_area_intact_and_respects_prior_immunity() -> void:
	var m := await duel()
	await lane(m,2.25,5.0)
	var f := m.wizard(1).f
	var glass := _glass(m,f)
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,2.74),"the existing control")
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("pressure") and not notes.has("dazed"),"one knock, no duplicate control")
		t.check(not RuneTrap.has_status(f,"silenced") and not glass.broken,"no silence or general breakage")
	await Kit.close(self,m)
