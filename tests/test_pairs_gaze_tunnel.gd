extends "res://tests/dark_floor_kit.gd"
const ID := "gaze_tunnel"
const ORDER := "space+psychic"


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


func _panel(m: DuelMatch) -> Breakable:
	var a := foot_of(m.wizard(0).f)
	var b := foot_of(m.wizard(1).f)
	var box := BoxShape3D.new()
	box.size = Vector3(0.29,2.68,2.72)
	var panel := Breakable.make(m.court,"ac_low_wall","stone",a.lerp(b,0.5),0.0,box,UP*1.34,[],{},false)
	panel.has_chunk_model = false
	return panel


func test_an_independently_paid_psychic_bolt_can_use_cover_only_while_linked() -> void:
	for seal: bool in [false,true]:
		var m := await duel()
		await lane(m,6.25,5.0)
		var owner := m.wizard(0).f
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var burns := gravity_hits(m,f,"psychic+fire")
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("connected") and hits.size()==1),"real opening blow"):
				var panel := _panel(m)
				await Kit.steps(self,3)
				t.check(not c.sees(owner.head.global_position,f.head.global_position) and c.joins(owner,f) and c.joins(f,owner),"both see a live tunnel through real cover")
				if seal:
					pairs_of(m).touch("arcane","blunt",f.head.global_position)
				var bolt := await cast_pair(m,BOOK.hat_wick,"bolt",f.torso.global_position)
				if windy_paid(bolt,"hat_wick","bolt"):
					var receipts: Dictionary = bolt.told
					await Kit.steps(self,HZ)
					t.eq(receipts.has("through_tunnel"),not seal,"only the open route can carry this lens")
					t.check(panel.collision_layer!=0 and hits.size()==1,"the panel stays solid and the original blow did not repeat")
					if seal:
						t.check(burns.is_empty(),"no bypass through a sealed ring")
					elif t.check(not burns.is_empty(),"the new paid hit arrived"):
						t.check(burns[0].part==f.head and burns[0].h.school=="psychic" and burns[0].h.caster_id==owner.slot,"the next lens owns its own wound")
		await Kit.close(self,m)


func test_the_recipient_do_not_inherit_the_opener_permission() -> void:
	var m := await duel()
	await lane(m,6.29,5.0)
	var owner := m.wizard(0).f
	var f := m.wizard(1).f
	var hits := gravity_hits(m,owner,"psychic+fire")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("connected")),"both eyes were lit"):
			_panel(m)
			await Kit.steps(self,3)
			var reply := await rival_casts(m,BOOK.hat_wick)
			if windy_paid(reply,"hat_wick","bolt"):
				var receipts: Dictionary = reply.told
				await Kit.steps(self,HZ)
				t.check(hits.is_empty() and not receipts.has("through_tunnel"),"the defender sees the opener but has no right to send")
			await Kit.steps(self,HZ*3)
			t.check(not f.has_meta(&"ord_gaze_tunnel") and not owner.has_meta(&"ord_gaze_tunnel"),"both sides expire")
	await Kit.close(self,m)


func test_stepping_out_and_light_break_both_ends_without_extra_damage() -> void:
	for counter: String in ["light","step","retire"]:
		var m := await duel()
		await lane(m,6.14,5.0)
		var f := m.wizard(1).f
		var owner := m.wizard(0).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("connected") and hits.size()==1),"paired live ring"):
				if counter=="light":
					pairs_of(m).touch("light","blunt",owner.head.global_position)
				elif counter=="step":
					f.teleport(foot_of(f)+Vector3.FORWARD*2.86,true)
				else:
					c.queue_free()
				await Kit.steps(self,4)
				t.check(hits.size()==1 and not f.has_meta(&"ord_gaze_tunnel") and not owner.has_meta(&"ord_gaze_tunnel"),counter+" clears both permissions")
		await Kit.close(self,m)


func test_a_paid_tunnel_reads_the_viewer_at_opening() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one announced exit"):
		var notes: Dictionary = c.told
		aim_at(m,f.torso.global_position+Vector3.RIGHT*5.0,1)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("connected"),"turning away during the chime denies the lens")
	await Kit.close(self,m)


func test_an_open_tunnel_still_obeys_the_bot_view_direction() -> void:
	var m := await duel()
	await lane(m,6.25,5.0)
	var owner := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("connected")),"real paired sight"):
			_panel(m)
			await Kit.steps(self,3)
			var eyes := BotEyes.new(0.0)
			var gaze := func(now: float) -> Dictionary:
				eyes.see(m.court,m.inputs[0],now)
				return eyes.see(m.court,m.inputs[0],now+eyes.reaction_s+0.001)
			t.check(not c.sees(owner.head.global_position,f.head.global_position) and not gaze.call(0.0).foe.is_empty(),"visible through solid cover")
			aim_at(m,owner.torso.global_position+Vector3.LEFT*9.0)
			t.check(c.joins(owner,f) and gaze.call(1.0).foe.is_empty(),"an active route gives no rear vision")
	await Kit.close(self,m)
