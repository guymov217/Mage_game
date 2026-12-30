extends "res://tests/dark_floor_kit.gd"
const Native := preload("res://scripts/duel/school_bolt.gd")
const ID := "wall_return"
const ORDER := "sound+time"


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
			t.check(hits.size()>=1 and hits.size()<=2 and notes.has("pressure"),"one entry wound and at most one follow-up")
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


func test_one_paid_lab_bolt_uses_only_the_native_resonance_machine() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.23,5.0)
	var lab: Native = m.court.get_node("PartyMagic").lab
	var pairs: Node = pairs_of(m)
	var before: int = pairs.serial
	var start := lab.serial
	var f := m.wizard(1).f
	var cast := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	var ev: CastEvent = m.casters[0].last_event
	if t.check(ev!=null and Native.Resonance.matches(ev) and Native.Wire.paid(m,ev),"paid clean Academy Bolt"):
		t.eq(ev.spec.subject+"+"+ev.spec.payload,ORDER,"the original school order arrived")
		t.check(cast==null and not ev.has_meta(&"unique_pair") and pairs.serial==before,"no parallel carrier")
		var p := lab.last_body
		var mana: float = m.casters[0].pool.mana
		t.check(p!=null and p.cast==start+1 and ev.get_meta(&"resonance",-1)==p.cast,"one original swept body")
		t.check(not pairs.launch(ev) and lab.launch(ev),"a repeated delivery is acknowledged only by the Lab")
		t.check(lab.last_body==p and lab.serial==start+1 and pairs.serial==before,"same body and only one serial after replay")
		t.eq(m.casters[0].pool.mana,mana,"repeated dispatch costs nothing")
		t.check(lab.resonance!=null and lab.resonance.shot==p and lab.resonance.shell==(ev.spec.subject=="time"),"the right native direction")
	await Kit.close(self,m)


func _reflector(m: DuelMatch,f: Fighter,offset: float) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.26,2.84,2.11)
	var b := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.RIGHT*offset,0.0,shape,UP*1.42,[],{},false)
	b.has_chunk_model = false
	return b


func test_a_real_wall_returns_one_delayed_blow_in_the_other_direction() -> void:
	var m := await duel()
	await lane(m,5.96,5.0)
	var f := m.wizard(1).f
	var wall := _reflector(m,f,2.48)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("listening") and hits.size()==1),"real outgoing sound has a reflection"):
			t.check(absf(notes.listening.x-wall.global_position.x)<0.29,"the wall face owns the timer")
			await Kit.steps(self,HZ/2)
			t.check(not notes.has("departed") and hits.size()==1,"no instant double hit")
			if t.check(await until(HZ,func():return hits.size()==2 and notes.has("reversed")),"a moving return reached the foe"):
				t.check(hits[0].h.velocity.dot(hits[1].h.velocity)<0.0 and notes.opposite.x<0.0,"opposed velocity vectors")
				t.check(notes.departed==notes.listening and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.01,"same wall, one shared budget")
				t.check(not notes.has("silenced") and not notes.has("low_ring"),"no second control or Time pocket")
	await Kit.close(self,m)


func test_no_wall_or_no_room_for_the_return_means_one_wound() -> void:
	for offset: float in [0.0,0.64]:
		var m := await duel()
		await lane(m,5.22,5.0)
		var f := m.wizard(1).f
		if offset>0.0:
			_reflector(m,f,offset)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ*2)
			t.check(hits.size()==1 and notes.has("open") and not notes.has("listening"),"wall absent or too near")
		await Kit.close(self,m)


func test_removed_reflector_chaos_and_sidestep_beat_different_parts_of_the_return() -> void:
	for counter: String in ["remove","chaos","sidestep"]:
		var m := await duel()
		await lane(m,5.96,5.0)
		var f := m.wizard(1).f
		var wall := _reflector(m,f,2.48)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("listening")),"the wall was armed"):
				if counter=="remove":
					wall.away()
				elif counter=="chaos":
					pairs_of(m).touch("chaos","blunt",notes.listening)
				else:
					f.teleport(foot_of(f)+Vector3.FORWARD*2.27,true)
				await Kit.steps(self,HZ*2)
				t.check(hits.size()==1 and not notes.has("reversed"),"no remote second wound")
				t.check(notes.has({"remove":"lost_wall","chaos":"scrambled","sidestep":"departed"}[counter]),"the right defense was read")
		await Kit.close(self,m)


func test_air_disperses_the_outgoing_wave_before_a_reflection_can_exist() -> void:
	var m := await duel()
	await lane(m,6.31,5.0)
	var f := m.wizard(1).f
	_reflector(m,f,2.46)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(not c.fronts.is_empty(),"the real outward pressure is in flight"):
			pairs_of(m).touch("air","blunt",c.fronts[0].at)
			await Kit.steps(self,HZ*2)
			t.check(hits.is_empty() and notes.has("dispersed") and not notes.has("listening"),"no first hit means no return")
	await Kit.close(self,m)
