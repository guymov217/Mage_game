extends "res://tests/dark_floor_kit.gd"
const ID := "mooring"
const ORDER := "life+levitation"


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


func test_a_real_body_lifts_but_remains_restrained_before_the_one_lease_expires() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var y := f.torso.global_position.y
	var gravity := f.torso.gravity_scale
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("tethered")),"a real live mooring"):
			var q: Dictionary = c.lines[id]
			var deadline: float = RuneTrap._cc_until[id]
			if t.check(await until(HZ,func():return f.torso.global_position.y>y+0.43),"actual lift against gravity"):
				for p: VoxelPart in f.parts:
					if is_instance_valid(p) and not p.freeze and not p.missing and not p.severed:
						p.apply_central_impulse(Vector3.BACK*p.mass*2.24)
				await Kit.steps(self,HZ/3)
				t.check(q.tied and f.torso.global_position.distance_to(q.at)<=Tuning.f("combo.tether.length_m")+0.36,"the vine limits an outward impulse")
				t.check(hits.size()==1 and RuneTrap._cc_until[id]==deadline,"one contact and one control")
			t.check(await until(HZ*2,func():return not f.has_meta(&"ord_mooring")),"the vine expires")
			await Kit.steps(self,HZ)
			t.check(f.torso.global_position.y<y+0.44 and is_equal_approx(f.torso.gravity_scale,gravity),"ordinary weight and landing")
	await Kit.close(self,m)


func test_burn_or_cut_gives_free_drift_until_gravity_ends_the_lift() -> void:
	for school: String in ["fire","blades"]:
		var m := await duel()
		await lane(m,5.72,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("tethered")),"the anchor is present"):
				var q: Dictionary = c.lines[f.get_instance_id()]
				pairs_of(m).touch(school,"cut" if school=="blades" else "blunt",q.at.lerp(f.torso.global_position,0.41))
				await Kit.steps(self,7)
				t.check(not q.tied and f.has_meta(&"ord_mooring") and notes.has("cut" if school=="blades" else "burnt"),"only the leash is gone")
				pairs_of(m).touch("gravity","blunt",f.torso.global_position)
				t.check(notes.has("grounded") and c.lines.is_empty() and not f.has_meta(&"ord_mooring"),"the separate counter ends the weightless state")
		await Kit.close(self,m)


func test_a_friendly_pod_can_lift_without_spending_the_friend_control_or_wounding() -> void:
	var m := await duel()
	await lane(m,5.79,5.0)
	var f := m.wizard(1).f
	for body: Fighter in [m.wizard(0).f,f]:
		body.set_meta(&"duel_side",0)
		body.set_meta(&"duel_players",4)
	var y := f.torso.global_position.y
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("ally") and f.torso.global_position.y>y+0.29),"a friendly lift")
		t.check(hits.is_empty() and not notes.has("pressure") and RuneTrap.claim_control(f,0.12),"no friendly wound or hidden immunity")
	await Kit.close(self,m)


func test_existing_immunity_allows_the_pod_but_prevents_a_new_lift() -> void:
	var m := await duel()
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,2.44),"previous control")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and notes.has("pressure") and not notes.has("tethered") and not f.has_meta(&"ord_mooring"),"one clean seed, no lift")
	await Kit.close(self,m)


func test_gravity_must_reach_the_body_or_the_actual_root() -> void:
	var m := await duel()
	await lane(m,5.94,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var id := f.get_instance_id()
		if t.check(await until(HZ,func():return notes.has("tethered")),"a real lift owns this root"):
			var root_at: Vector3 = c.lines[id].at
			var shape := BoxShape3D.new()
			shape.size = Vector3(0.16,1.36,1.74)
			Breakable.make(m.court,"ac_column","stone",root_at+Vector3.FORWARD*0.61,PI/2.0,shape,Vector3.UP*0.68,[],{},false,1.0)
			await Kit.steps(self,4)
			var behind := root_at+Vector3.FORWARD*1.01+Vector3.UP*0.16
			t.check(not c.sees(behind,root_at+Vector3.UP*0.16),"counter and knot on opposite sides")
			c.felt("gravity",behind,0.86,1.0,c.ev.tip)
			t.check(not notes.has("grounded") and c.lines.has(id) and f.has_meta(&"ord_mooring"),"no release through a real slab")
			c.felt("gravity",root_at+Vector3.UP*0.16,0.21,1.0,c.ev.tip)
			t.check(notes.has("grounded") and not c.lines.has(id) and not f.has_meta(&"ord_mooring"),"a visible root releases only its own lift")
	await Kit.close(self,m)
