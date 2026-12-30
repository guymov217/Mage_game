extends "res://tests/dark_floor_kit.gd"
const ID := "seeking_pod"
const ORDER := "levitation+life"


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


func _partners(m: DuelMatch) -> void:
	for f: Fighter in [m.wizard(0).f,m.wizard(1).f]:
		f.set_meta(&"duel_side",0)
		f.set_meta(&"duel_players",4)


func test_real_flight_turns_to_a_wounded_partner_and_closes_only_the_worst_cut() -> void:
	var m := await duel()
	await lane(m,6.78,5.0)
	_partners(m)
	var f := m.wizard(1).f
	var leg: VoxelPart = f.by_name.shinL
	f.torso.bleed = 3.82
	leg.bleed = 1.41
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position+Vector3.FORWARD*2.11)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"a single travelling pod"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.gates[0]
		var start_at: Vector3 = q.at
		t.check(q.get("target")==f and f.torso.bleed>0.0 and leg.bleed>0.0,"the wounds remain during flight")
		if t.check(await until(HZ*2,func():return notes.has("mended")),"the arcing pod arrived"):
			t.check(start_at.distance_to(q.at)>3.1 and notes.mended==f.torso and f.torso.bleed==0.0 and leg.bleed>0.0,"one paid pod, one real worst cut")
			t.check(hits.is_empty() and not notes.has("pressure") and not notes.has("intercepted"),"no friendly fire or snare")
	await Kit.close(self,m)


func test_an_enemy_intercepts_the_first_pod_and_fire_removes_the_physical_snare() -> void:
	# Production auto-attachment is two-seat only. This local training
	# fixture isolates the four actual bodies and a real paid hand.
	var m := DuelMatch.start(self,{"arena":"lake","mode":"bot","foe":"bot","training":true,"players":4,"teams":true,"headless":true,"seed":7,"local_slot":0})
	for ci: CasterInput in m.inputs:
		ci.human = false
		ci.frame_clock = true
		if is_instance_valid(ci.cam):
			ci.cam.frame_clock = true
	m.inputs[0].press(m.inputs[0].wand_hand())
	m.inputs[0].unpress(m.inputs[0].wand_hand())
	if t.check(await Kit.wait_phase(self,m,"fight",240),"all four active bows"):
		for bot: DuelBot in m.training_bots:
			bot.set_physics_process(false)
		var fixture := Pairs.Rooms.Duel.new()
		fixture.court = m.court
		fixture.duel = m
		var manager := Pairs._join(m.court,fixture)
		t.check(is_instance_valid(manager) and manager.live(),"explicit local four-body test fixture")
		await Kit.steps(self,48)
		m.casters[0].symbols = BOOK[ID].duplicate()
		m.wizard(0).f.teleport(Vector3(-3.21,0.0,4.25),true)
		var partner := m.wizard(1).f
		var enemy := m.wizard(2).f
		partner.teleport(Vector3(3.21,0.0,4.25),true)
		enemy.teleport(Vector3(0.0,0.0,4.25),true)
		m.wizard(3).f.teleport(Vector3(3.5,0.0,-3.7),true)
		await Kit.steps(self,38)
		partner.torso.bleed = 3.71
		var hits := gravity_hits(m,enemy,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",partner.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.eq(notes.get("patient"),partner.get_instance_id(),"the pod really sought the wounded ally")
			if t.check(await until(HZ*2,func():return notes.has("intercepted")),"a defender stepped between the two"):
				var q: Dictionary = c.knots[enemy.get_instance_id()]
				await Kit.steps(self,4)
				t.check(enemy.slow_timer>0.0 and hits.size()==1 and c.gates.is_empty() and partner.torso.bleed>0.0 and not notes.has("mended"),"enemy wound and restraint consume the friend shipment")
				pairs_of(m).touch("fire","blunt",q.at+Vector3.UP*0.31)
				t.check(q.knot.done and c.knots.is_empty() and notes.has("burnt"),"fire released the actual ankle knot")
	await Kit.close(self,m)


func test_fire_destroys_and_gravity_drops_a_live_delivery() -> void:
	for school: String in ["fire","gravity"]:
		var m := await duel()
		await lane(m,6.97,5.0)
		_partners(m)
		var f := m.wizard(1).f
		f.torso.bleed = 3.54
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"one visible pod"):
			var notes: Dictionary = c.told
			var q: Dictionary = c.gates[0]
			var y: float = q.at.y
			pairs_of(m).touch(school,"blunt",q.at)
			await Kit.steps(self,HZ)
			t.check(f.torso.bleed>0.0 and not notes.has("mended"),school+" prevented the heal")
			t.check(notes.has("burnt") if school=="fire" else (notes.has("dropped") and q.at.y<y-0.18),"different physical removal")
		await Kit.close(self,m)


func test_orbiting_seed_ignores_a_preexisting_cut_then_stitches_the_new_one() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.6,5.0)
	var me := m.wizard(0).f
	var old: VoxelPart = me.by_name.shinL
	old.bleed = 3.41
	var c := await cast_pair(m,BOOK[ID],"imbue",me.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		t.check(c.coat>0.0 and old.bleed>0.0 and not notes.has("stitched"),"an existing wound was not eligible")
		me.torso.bleed = 1.86
		await Kit.steps(self,4)
		t.check(notes.get("stitched")==me.torso and me.torso.bleed==0.0 and old.bleed>0.0,"only the new wound closed")
		me.by_name.shinR.bleed = 2.1
		await Kit.steps(self,6)
		t.check(me.by_name.shinR.bleed>0.0,"the orbit was spent")
	await Kit.close(self,m)


func test_new_cover_cuts_delivery_to_a_wounded_partner() -> void:
	var m := await duel()
	await lane(m,6.78,5.0)
	_partners(m)
	var f := m.wizard(1).f
	f.torso.bleed = 3.82
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.gates.size()==1,"one travelling pod"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.gates[0]
		t.check(q.get("target")==f and q.at.x<0.0,"the wound was visible on release")
		var box := BoxShape3D.new()
		box.size = Vector3(0.24,2.78,2.17)
		Breakable.make(m.court,"ac_column","stone",Vector3(0.0,0.0,5.0),0.0,box,Vector3.UP*1.39,[],{},false,1.0)
		await Kit.steps(self,4)
		t.check(not c.sees(q.at,f.torso.global_position),"the new slab blocks the patient")
		await Kit.steps(self,HZ)
		t.check(q.at.x<0.0 and f.torso.bleed>0.0 and not notes.has("mended"),"no delivery through the obstruction")
		t.check(hits.is_empty() and not notes.has("intercepted"),"no hostile replacement for a hidden partner")
	await Kit.close(self,m)
