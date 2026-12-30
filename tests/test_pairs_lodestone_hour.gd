extends "res://tests/dark_floor_kit.gd"
const ID := "lodestone_hour"
const ORDER := "time+metal"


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


func _chip(m: DuelMatch,at: Vector3,kind := "iron") -> Breakable.Piece:
	var b := Breakable.Piece.new()
	b.collision_layer = Breakable.LAYER_RUBBLE
	b.collision_mask = VoxelPart.LAYER_WORLD
	b.mass = 0.72
	b.set_meta(&"kind",kind)
	var body := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE*0.126
	body.shape = box
	b.add_child(body)
	m.court.add_child(b)
	b.add_to_group(&"ammo")
	b.global_position = at
	Breakable.pieces.append(b)
	return b


func test_real_metal_creeps_then_strikes_while_wood_and_the_entry_blow_stay_separate() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("magnet") and hits.size()==1),"real Time contact"):
			var a := f.torso.global_position
			var metal := _chip(m,a+Vector3.BACK*1.47)
			var wood := _chip(m,a+Vector3.FORWARD*1.41,"wood")
			if t.check(await until(HZ/3,func():return notes.get("gathered")==metal.get_instance_id()),"only this free iron"):
				await Kit.steps(self,6)
				t.check(metal.linear_velocity.z<0.0 and metal.linear_velocity.length()<2.2 and not metal.is_in_group(&"ammo"),"real slow approach")
				t.check(wood.is_in_group(&"ammo") and not wood.has_meta(&"hour_debris") and hits.size()==1,"wood cannot supply free damage")
				t.check(await until(HZ*3,func():return notes.has("clang") and hits.size()==2),"one contact after the release")
				if hits.size()==2:
					t.check(hits[1].h.kind=="blunt" and hits[0].h.momentum()+hits[1].h.momentum()<=cap+0.001,"one combined momentum budget")
				t.check(metal.is_in_group(&"ammo") and not metal.has_meta(&"hour_debris") and not notes.has("stored"),"the same physical chip is available again")
	await Kit.close(self,m)


func test_a_wall_blocks_the_real_chip_before_it_can_be_claimed() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("magnet")),"a pending receiver"):
			var wall := BoxShape3D.new()
			wall.size = Vector3(2.02,2.31,0.22)
			var panel := Breakable.make(m.court,"ac_low_wall","stone",foot_of(f)+Vector3.BACK*0.67,0.0,wall,UP*1.14,[],{},false)
			panel.has_chunk_model = false
			await Kit.steps(self,3)
			var b := _chip(m,f.torso.global_position+Vector3.BACK*1.34)
			await Kit.steps(self,HZ)
			t.check(not b.has_meta(&"hour_debris") and b.is_in_group(&"ammo") and not notes.has("gathered"),"no attraction through a solid panel")
	await Kit.close(self,m)


func test_lightning_or_chaos_releases_the_original_pickup_without_a_late_hit() -> void:
	for school: String in ["lightning","chaos"]:
		var m := await duel()
		await lane(m,6.07,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("magnet")),"a receiving bubble"):
				var b := _chip(m,f.torso.global_position+Vector3.BACK*1.46)
				if t.check(await until(HZ/3,func():return b.has_meta(&"hour_debris")),"real reservation"):
					pairs_of(m).touch(school,"blunt",f.torso.global_position)
					t.eq(f.has_meta(&"hour_grip"),school=="lightning","Lightning only cancels magnetism")
					t.check(not b.has_meta(&"hour_debris") and b.is_in_group(&"ammo"),"the exact pickup is released")
					await Kit.steps(self,HZ*2)
					t.check(hits.size()==1 and not notes.has("snapped"),"no ghost impact")
		await Kit.close(self,m)


func test_leaving_the_bubble_before_release_beats_the_snap() -> void:
	var m := await duel()
	await lane(m,6.23,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("magnet")),"a real magnetic clock"):
			var b := _chip(m,f.torso.global_position+Vector3.FORWARD*1.31)
			if t.check(await until(HZ/3,func():return notes.has("gathered")),"the chip moved"):
				f.teleport(foot_of(f)+Vector3.RIGHT*3.61,true)
				await Kit.steps(self,HZ*2)
				t.check(not b.has_meta(&"hour_debris") and not notes.has("clang") and hits.size()==1,"no homing outside the amber pocket")
	await Kit.close(self,m)
