extends "res://tests/figure_kit.gd"
const ID := "gargoyle"
const ORDER := "earth+animation"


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


func test_keeps_its_plinth_then_leaps_once_at_a_real_intruder() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.33,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var q := await wake_target(m,ID,true,6.31)
	if not q.is_empty():
		var guard: Node = q.w
		var plinth: Vector3 = guard.global_position
		await Kit.steps(self,HZ/2)
		t.check(guard.global_position.distance_to(plinth)<0.03 and not q.notes.has("crouch"),"no chasing a distant opponent")
		var step := plinth+Vector3.RIGHT*2.31
		step.y = f.ground_level
		f.teleport(step,true)
		if t.check(await until(2*HZ,func():return q.notes.has("stood") and not hits.is_empty()),"one pounce reaches the intruder"):
			var landing: Vector3 = q.notes.stood
			t.check(q.notes.pounced==f.get_instance_id() and hits[0].h.mass_kg==guard.kg and hits[0].h.momentum()>0.0,"real stone mass against the right fighter")
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and guard.global_position.distance_to(landing)<0.061,"one leap, stays at landing")
	await Kit.close(self,m)


func test_support_graph_protects_a_load_bearing_figure() -> void:
	const Figures := preload("res://scripts/duel/pairs/figure_stock.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m,8.46,5.0)
	var at := foot_of(m.wizard(0).f)+Vector3.RIGHT*3.22
	var b := figure(m,true,at)
	var roof := figure(m,true,at+UP*1.73)
	var structure := Structure.new()
	m.court.add_child(structure)
	var base := structure.register(b,PackedInt32Array(),0,-1,true)
	structure.register(roof,PackedInt32Array([base]),1)
	structure.finalize()
	t.check(not Figures.free_figure(b),"the real graph names a dependent")
	var c := await cast_pair(m,BOOK[ID],"bolt",at+UP*0.96)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not notes.has("figure") and count_woken(m,0)==0,"no support conversion")
	await Kit.close(self,m)


func test_ordinary_body_takes_a_crater_and_never_becomes_a_statue() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not hits.is_empty()),"actual rock landed"):
			t.check(hits[0].h.school=="earth" and hits[0].h.kind=="blunt" and hits[0].part.fighter==f,"earth blow on a real body")
			t.check(not notes.has("figure") and count_woken(m,0)==0,"no free material")
	await Kit.close(self,m)


func test_air_deflects_the_rock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.82,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"rock in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("air","bolt",p.pos)
		t.check(c.told.get("deflected")==p.id and before.angle_to(p.vel)>0.42,"the rock turns")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"the old line carries no ghost strike")
	await Kit.close(self,m)
