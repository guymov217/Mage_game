extends "res://tests/dark_floor_kit.gd"
const ID := "hanging_drum"
const ORDER := "levitation+sound"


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


func _piece(m: DuelMatch,at: Vector3) -> Breakable.Piece:
	var p := Breakable.Piece.new()
	p.mass = 0.76
	p.collision_layer = Breakable.LAYER_RUBBLE
	p.collision_mask = VoxelPart.LAYER_WORLD
	var box := BoxShape3D.new()
	box.size = Vector3(0.13,0.13,0.13)
	var shape := CollisionShape3D.new()
	shape.shape = box
	p.add_child(shape)
	p.position = m.court.to_local(at)
	m.court.add_child(p)
	p.still = 1.1
	p.freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	p.freeze = true
	p.set_physics_process(false)
	p.set_meta(&"kind","wood")
	Debris.count(p)
	return p


func test_the_first_touch_staggers_only_once_while_parked_beats_rattle_free_chips() -> void:
	var m := await duel()
	await lane(m,5.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("parked") and notes.has("staggered")),"first contact"):
			var expiry: float = RuneTrap._cc_until[f.get_instance_id()]
			t.check(f.stagger>0.0 and not RuneTrap.has_status(f,"silenced"),"real stagger without silence")
			var p := _piece(m,c.ground(notes.parked)+Vector3.UP*0.084+Vector3.BACK*0.82)
			var claimed := _piece(m,p.global_position+Vector3.FORWARD*1.42)
			claimed.set_meta(&"ord_woken_prop",true)
			var start_at := p.global_position
			if t.check(await until(HZ*2,func():return notes.has("beat")),"first scheduled pulse"):
				await Kit.steps(self,9)
				t.check(c.rattled.has(p.get_instance_id()) and p.global_position.distance_to(start_at)>0.055 and not p.freeze,"one free chip takes a physical impulse")
				t.check(claimed.freeze and not c.rattled.has(claimed.get_instance_id()),"a claimed chip stays put")
				t.check(hits.size()==1 and RuneTrap._cc_until[f.get_instance_id()]==expiry and f.stagger<=0.0,"no extra damage or renewed control")
	await Kit.close(self,m)


func test_a_passer_at_the_edge_is_staggered_only_on_the_scheduled_beat() -> void:
	var m := await duel()
	await lane(m,7.37,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return c.gates.size()==3 and c.gates[2].has("next")),"three settled drums"):
			var first: Dictionary = c.gates[0]
			var middle: Dictionary = c.gates[1]
			var last: Dictionary = c.gates[2]
			t.check(float(first.next)<float(middle.next)-0.14 and float(middle.next)<float(last.next)-0.14,"phases stay distinct")
			f.teleport(c.ground(last.at)+Vector3.BACK*1.48,true)
			await Kit.steps(self,8)
			t.check(not notes.has("staggered") and hits.is_empty(),"passing outside the skin leaves a warning window")
			t.check(await until(HZ,func():return notes.has("staggered")),"outer pulse caught the walker")
			t.check(hits.is_empty() and f.stagger>0.0 and notes.span<float(c.cfg.stagger_s)*Tuning.f("combo.payload_share"),"reduced pulse rather than full impact")
	await Kit.close(self,m)


func test_air_quiets_a_parked_drum_and_gravity_removes_the_body() -> void:
	var m := await duel()
	await lane(m,5.29,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("parked")),"live skin"):
			var q: Dictionary = c.gates[0]
			var y: float = q.at.y
			pairs_of(m).touch("air","blunt",q.at)
			await Kit.steps(self,HZ+9)
			t.check(q.quiet and q.mode=="park" and notes.has("smothered") and not notes.has("beat"),"a drum still hangs but cannot beat")
			pairs_of(m).touch("gravity","blunt",q.at)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("dropped") and q.at.y<y-0.21,"Gravity really drops the quiet skin")
	await Kit.close(self,m)


func test_an_immune_body_keeps_its_original_control_and_takes_just_one_drumbump() -> void:
	var m := await duel()
	await lane(m,5.13,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	t.check(RuneTrap.claim_control(f,3.72),"an existing claim")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(hits.size()==1 and notes.has("pressure") and not notes.has("staggered") and not notes.has("silenced"),"no second control")
	await Kit.close(self,m)
