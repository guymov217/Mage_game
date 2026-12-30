extends "res://tests/dark_floor_kit.gd"
const ID := "burrow"
const ORDER := "nature+arcane"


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


func _block(m: DuelMatch,at: Vector3,size: Vector3,kind := "stone") -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = size
	var b := Breakable.make(m.court,"ac_low_wall",kind,at,0.0,shape,UP*size.y*0.5,[],{},false)
	b.has_chunk_model = false
	return b


func test_paid_crack_travels_under_a_real_wall_then_heaves_the_hidden_shin_once() -> void:
	var m := await duel()
	await lane(m,7.29,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var wall := _block(m,Vector3(0,0,5.0),Vector3(1.25,3.2,3.19))
	var hits := gravity_hits(m,f,ORDER)
	var point := f.torso.global_position
	var c := await cast_pair(m,BOOK[ID],"bolt",point)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(not c.sees(me.torso.global_position,point),"direct sight is blocked")
		t.check(await until(HZ*2,func():return notes.has("emerged") and hits.size()==1),"the running crack emerged past the far face")
		await Kit.steps(self,7)
		t.check(notes.has("thorn") and notes.thorn==hits[0].part and hits[0].part in RuneTrap.shins_of(f),"a shin on the far side, not a hand")
		t.check(notes.has("heave") and notes.heave.y>0.48 and f.torso.global_position.distance_to(point)>0.023,"actual displaced body")
		t.check(not wall.broken and not notes.has("tripped") and RuneTrap.claim_control(f,0.08),"wall survives, no telekinetic grip")
	await Kit.close(self,m)


func test_the_same_straight_route_cannot_cross_an_open_gap_or_wooden_bridge() -> void:
	for timber: bool in [false,true]:
		var m := await duel()
		await lane(m,7.09,5.0)
		var f := m.wizard(1).f
		for seat in 2:
			var d := -1.0 if seat==0 else 1.0
			_block(m,Vector3(2.78*d,0.52,5.0),Vector3(4.36,0.25,2.86))
			m.wizard(seat).f.teleport(Vector3(3.52*d,0.77,5.0),true)
		if timber:
			_block(m,Vector3(0,0.52,5.0),Vector3(1.2,0.25,2.86),"wood")
		await Kit.steps(self,33)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,HZ)
			t.check(notes.has("gap") and notes.has("timber")==timber,"floor discontinuity or actual wood")
			t.check(hits.is_empty() and not notes.has("heave"),"no invented path to the other side")
		await Kit.close(self,m)


func test_burning_an_exposed_crack_or_swallowing_its_force_stops_the_heave() -> void:
	for school: String in ["fire","space"]:
		var m := await duel()
		await lane(m,7.13,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ/3,func():return not c.races.is_empty() and c.races[0].road.size()>=5),"floor cracked before contact"):
				var a: Vector3 = c.races[0].road[-1]
				pairs_of(m).touch(school,"blunt",a+UP*0.069)
				await Kit.steps(self,HZ)
				t.check(notes.has("burnt" if school=="fire" else "swallowed") and hits.is_empty(),"exposed counter consumed the paid runner")
		await Kit.close(self,m)


func test_the_coat_opposes_a_real_push_without_a_frozen_body_or_aim_lock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.29,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue"):
		var notes: Dictionary = c.told
		var a := f.torso.global_position
		var aim: Vector3 = m.inputs[0].cam.look_dir()
		Knockback.push_only(f,Knockback.body_mass(f)*1.76,Vector3.BACK,a,"air")
		await Kit.steps(self,8)
		t.check(notes.has("braced") and notes.braced.dot(Vector3.BACK)>0.0,"actual push transferred into the ground")
		t.check(not f.torso.freeze and f.torso.global_position.distance_to(a)<0.3 and aim.is_equal_approx(m.inputs[0].cam.look_dir()),"movement and aiming remain live")
		pairs_of(m).touch("space","blunt",f.torso.global_position)
		t.check(notes.has("unbraced") and c.coat<=0.0,"Space removes the brace")
	await Kit.close(self,m)
