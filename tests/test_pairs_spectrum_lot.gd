extends "res://tests/spectrum_draw_kit.gd"
const ID := "spectrum_lot"
const ORDER := "light+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await spectrum_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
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
		t.eq(offer.call(),"wall","screen a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	spectrum_seed(m,ORDER,"alchemy")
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
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	spectrum_audit(ORDER)


func test_the_true_glance_colour_becomes_an_actual_banked_impact() -> void:
	var m := await duel()
	await lane(m,5.29,5.0)
	spectrum_seed(m,ORDER,"alchemy")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		spectrum_paid(c,ORDER)
		t.check(c.hint=="alchemy" and c.roll_ids==["light+alchemy"] and c.told.has("bank"),"one announced native bank")
		t.check(await until(HZ,func():return not hits.is_empty()),"the ray physically struck the target")
		t.check(hits.size()==1 and hits[0].h.heat>0.0,"one hot pinpoint")
	await Kit.close(self,m)


func test_a_real_pane_opens_three_native_contacts_at_the_same_total_budget() -> void:
	var m := await duel()
	await lane(m,6.4,5.0)
	spectrum_seed(m,ORDER,"alchemy")
	var f := m.wizard(1).f
	var pane := StaticBody3D.new()
	pane.collision_layer = VoxelPart.LAYER_WORLD
	pane.set_meta(&"pair_ice",true)
	var box := BoxShape3D.new()
	box.size = Vector3(0.11,2.7,1.81)
	var shape := CollisionShape3D.new()
	shape.shape = box
	pane.add_child(shape)
	m.court.add_child(pane)
	pane.global_position = m.wizard(0).f.torso.global_position.lerp(f.torso.global_position,0.47)
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	# The crosshair stops on the pane. Aim through the point where the
	# charged wand-to-torso line crosses its near face, not from the camera.
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,first))
	if not t.check(ci.charged(),"the hand paid for a charged Bolt before aiming through the pane"):
		await Kit.close(self,m)
		return
	await Kit.steps(self,6)
	var tip := m.wizard(0).tip()
	var target := f.torso.global_position
	var face := pane.global_position.x-signf(target.x-tip.x)*box.size.x*0.5
	var sight := tip.lerp(target,(face-tip.x)/(target.x-tip.x))
	aim_at(m,sight)
	await tap(m.court,ci.wand_hand())
	await Kit.steps(self,1)
	var c: Node = pairs_of(m).last
	if windy_paid(c,ID,"bolt"):
		spectrum_paid(c,ORDER)
		t.check(c.told.has("split") and c.chosen.size()==3,"the physical pane split the hand")
		var seen := {}
		var used := 0.0
		for child: Node in c.plays:
			seen[child.spec.payload] = true
			used += child.budget
			t.check(child.spec.subject=="light" and child.spec.payload in c.ticket.deck,"native contact from the allowed row")
		t.check(seen.size()==3 and is_equal_approx(used,c.budget),"one parent budget across three different contacts")
		if t.check(not c.plays.is_empty(),"the split still has its central play"):
			var middle: Node = c.plays.front()
			t.check(middle.spec.payload=="alchemy" and middle.told.get("pressure")==f.get_instance_id(),"the central alchemy ray touched the rival, saw "+str(middle.told.keys()))
		t.check(await until(HZ,func():return not hits.is_empty()),"the real centre ray reached the rival behind the ice")
	await Kit.close(self,m)


func test_unavailable_rows_and_overpriced_prism_children_are_rejected() -> void:
	var table: Dictionary = Pairs.table().duplicate(true)
	table.erase("light+alchemy")
	table["light+gravity"].forms.erase("bolt")
	var options := SpectrumCards.pool(table,"bolt",false,false)
	t.check("alchemy" not in options and "gravity" not in options,"only real installed forms")
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var base := SpectrumCards.draw(options,cfg,73,123,false)
	t.check(SpectrumCards.prism(options,base,cfg,73,123,0.0).is_empty(),"no extra cost to fill a missing colour")


func test_time_locks_the_live_paid_rune_instead_of_erasing_it() -> void:
	var m := await duel()
	await lane(m,5.87,5.0)
	spectrum_seed(m,ORDER,"alchemy","rune")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f),0.23,1)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a real native rune"):
		pairs_of(m).touch("time","bolt",c.trap.at)
		t.check(c.locked and c.told.locked==["alchemy"] and hits.is_empty(),"the school is fixed before the footfall")
		t.check(await until(HZ*2,func():return not hits.is_empty()),"the rune still paid its actual contact")
	await Kit.close(self,m)


func test_the_real_prism_quote_cannot_be_replaced_at_release() -> void:
	var m := await duel()
	await lane(m,6.24,5.0)
	spectrum_seed(m,ORDER,"alchemy")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(SpectrumCards.valid(c,c.ticket,false),"the paid ticket authorizes this ray")
		var edited: Dictionary = c.ticket.duplicate(true)
		edited.price.total = float(edited.price.total)+1.0
		t.check(not SpectrumCards.valid(c,edited,false),"a wider colour budget cannot ride an earlier payment")
		edited = c.ticket.duplicate(true)
		edited.blood = true
		t.check(not SpectrumCards.valid(c,edited,false),"a mana draw cannot be recast as a blood order")
		t.check(c.plays.size()==1 and c.roll_ids==["light+alchemy"],"checking the receipt launches nothing")
	await Kit.close(self,m)
