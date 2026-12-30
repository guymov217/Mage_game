extends "res://tests/dark_floor_kit.gd"
const Native := preload("res://scripts/duel/school_bolt.gd")
const ID := "amber_wave"
const ORDER := "time+sound"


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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


func test_time_wound_then_a_real_sound_impact_and_thin_glass_on_a_slow_front() -> void:
	var m := await duel()
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.21,1.47,0.26)
	var panel := Breakable.make(m.court,"ac_low_wall","glass",foot_of(f)+Vector3.BACK*1.34,0.0,shape,UP*0.77,[],{},false,0.62)
	panel.has_chunk_model = false
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("low_ring") and hits.size()==1),"entry dent and winding sound"):
			var origin: Vector3 = notes.low_ring
			var centre: Vector3 = panel.whole_shape.global_position
			var ray: Dictionary = m.court.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(origin,centre,VoxelPart.LAYER_WORLD | Breakable.LAYER_RUBBLE))
			t.check(not ray.is_empty() and SolidPieces.breakable_of(ray.collider)==panel,"pane is the first solid on the ring path")
			await Kit.steps(self,HZ/8)
			t.check(hits.size()==1 and not panel.broken and not notes.has("rim"),"the ring needs travel time")
			t.check(await until(HZ*2,func():return notes.has("shattered") and notes.has("rim")),"a moving pressure wave reached the glass and rim")
			t.check(not is_instance_valid(panel) or panel.broken,"the pane really broke")
			if t.check(hits.size()==2,"one entry and one physical concussion"):
				t.check(hits[1].h.school=="sound" and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001,"one combined impact budget")
			t.check(not RuneTrap.has_status(f,"silenced") and notes.has("concussion"),"no second control")
	await Kit.close(self,m)


func test_chaos_detonates_the_ring_early_while_air_leaves_just_the_time_wound() -> void:
	for school: String in ["air","chaos"]:
		var m := await duel()
		await lane(m,6.34,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("low_ring") and hits.size()==1),"a warning before crossing"):
				pairs_of(m).touch(school,"blunt",notes.low_ring)
				t.eq(f.has_meta(&"hour_grip"),school=="air","Air leaves the local slow intact")
				await Kit.steps(self,4)
				t.check(notes.has("early" if school=="chaos" else "dispersed"),"the counter changed the travelling wave")
				t.eq(hits.size(),2 if school=="chaos" else 1,"the boom happens immediately or never")
				await Kit.steps(self,HZ*2)
				t.eq(hits.size(),2 if school=="chaos" else 1,"no late third contact")
		await Kit.close(self,m)


func test_an_airborne_body_clears_the_front_and_nova_never_silences() -> void:
	var m := await duel()
	await lane(m,1.67,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("low_ring") and hits.size()==1),"real Nova entry"):
			var at: Vector3 = notes.low_ring
			var dir := (f.torso.global_position-at).slide(UP).normalized()
			var high := Vector3(at.x,foot_of(f).y,at.z)+dir*1.48+UP*1.38
			# Enter the jump just before the leading edge reaches the
			# original 1.48 m crossing, then measure the vertical clearance.
			if t.check(await until(HZ,func():return not c.waves.is_empty() and float(c.waves[0].r)>1.13),"live approaching ring"):
				var front: Dictionary = c.waves[0]
				t.check(float(front.r)+0.22<1.48 and hits.size()==1,"jump starts ahead of the front")
				f.teleport(high,true)
				var cleared := false
				for step in HZ/2:
					await Kit.steps(self,1)
					var gap: float = (f.torso.global_position-at).slide(UP).length()
					if absf(float(front.r)-gap)<0.06:
						cleared = f.torso.global_position.y>at.y+float(c.cfg.rise_wave_m)+minf(0.12,f.torso.half_ext.y)
				t.check(cleared,"front crossed the actual torso radius below the airborne body")
			t.check(hits.size()==1 and not notes.has("concussion") and not RuneTrap.has_status(f,"silenced"),"the low front went underneath")
	await Kit.close(self,m)
