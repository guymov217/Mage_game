extends "res://tests/dark_floor_kit.gd"
const ID := "bronze_gong"
const ORDER := "metal+sound"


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
	# Let a second, paid shot find the coat. Both hands are still under
	# player input so no bot can raise a Ward or move beyond the return.
	var m := await lab_match(BOOK[ID], {"pairs_both_seats":true,"foe":"still"})
	await lane(m,2.14,5.0)
	var own := m.wizard(0).f
	var foe := m.wizard(1).f
	# Use the first physical stroke on its authored ticks. Never retry the hook.
	aim_at(m,foe.torso.global_position)
	var hand: CasterInput = m.inputs[0]
	var path := pair_stroke(m,BOOK[ID],"imbue",0.16)
	var cursor: int = m.casters[0].events.size()
	await draw_wall_grid([hand],[path])
	var paid := _grid_receipt(hand,path,BOOK[ID],first_hand,cursor,"imbue")
	var hook: CastEvent = m.casters[0].last_event
	await Kit.steps(self,3)
	var c: Node = pairs_of(m).last
	if t.check(paid and is_instance_valid(c) and c.ev==hook and c.coat>0.0,"seat one paid the original Bronze Gong Imbue") and windy_paid(c,ID,"imbue"):
		print("GONG_HOOK ",own.slot," ",hook.spec.form," mana ",hook.mana_before," -> ",hook.mana_after)
		var notes: Dictionary = c.told
		var applied := []
		var contacts := []
		var source_id := c.get_instance_id()
		var attacker := foe.get_instance_id()
		c.body_affected.connect(func(who: Fighter): applied.append(who.get_instance_id()))
		m.court.hits.landed.connect(func(h: HitEvent, f: Fighter, part: VoxelPart, _res: Dictionary) -> void:
			if h.get_meta(&"pair","")!=ORDER or h.momentum()<=0.0:
				return
			if f==own and h.caster_id==foe.slot:
				contacts.append("incoming")
			elif f==foe and h.caster_id==own.slot and h.get_meta(&"measured_cast",0)==source_id:
				contacts.append("return")
			t.check(part.fighter==f and h.point.is_finite(),"contact on the actual struck body"))
		# At this range a projectile can land and retire before the last
		# pen-up frame. Use the new paid event from this seat as the receipt.
		var before: CastEvent = m.casters[1].last_event
		var start: int = m.casters[1].events.size()
		await rival_casts(m,BOOK[ID])
		var shot: CastEvent = m.casters[1].last_event
		print("GONG_BOLT ",m.casters[1].events.size()-start," ",shot.spec.form if shot!=null and shot.spec!=null else "none"," ",contacts)
		if t.check(shot!=null and shot!=before and shot!=hook and shot.stroke!=null and shot.spec!=null
				and shot.caster==m.casters[1].wizard and m.casters[1].events.size()==start+1
				and shot.mana_after<shot.mana_before and shot.spec.form=="bolt"
				and shot.spec.subject+"+"+shot.spec.payload==ORDER,"paid Bronze Gong Bolt from seat two"):
			var reached := await until(2*HZ,func():return notes.get("returned",-1)==attacker)
			await Kit.steps(self,12)
			print("GONG_REPLY ",contacts," ",notes.keys()," ",applied)
			t.check(reached and notes.has("shed") and applied==[attacker],"one return to the original shooter")
			t.check(contacts==["incoming","return"],"the incoming Bolt and one physical counter landed in order")
	await Kit.close(self,m)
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


func test_the_same_listener_temporarily_loses_world_cues_only() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("gong")),"the armoured boot rang"):
			var plate := instance_from_id(notes.plate_drop) as RigidBody3D
			if t.check(is_instance_valid(plate) and plate.is_in_group(&"unlaced_plates"),"one real physical plate is free"):
				t.check(plate.get("wearer")==f and plate.get("gear").alive==0,"the same original cells left the wearer")
			var lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
			var ear := f.head.global_position
			var from := m.wizard(0).f.torso.global_position
			if t.check(await until(HZ/3,func():return c.deafens(f)),"a short hearing gap after the clang"):
				t.check(lens.mix(m.court,from,ear,ear,"world.step","",f).muted,"the victim loses the cue")
				t.check(not lens.mix(m.court,from,ear,ear,"world.step","",m.wizard(0).f).muted,"another listener at the same point still hears")
				pairs_of(m).touch("air","blunt",f.head.global_position)
				t.check(notes.has("heard") and not lens.mix(m.court,from,ear,ear,"world.step","",f).muted,"air gives the actual listener their cues back")
	await Kit.close(self,m)


func test_bare_cloth_has_no_false_plate_or_mute() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.22,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return hits.size()==1),"a bare opponent still gets the metal wound")
		await Kit.steps(self,HZ/4)
		t.check(not notes.has("gong") and not notes.has("plate_drop") and not notes.has("deafened"),"no phantom plate")
	await Kit.close(self,m)


func test_an_air_contact_can_swallow_the_moving_wave() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("gong")),"one real gong wave"):
			var q: Dictionary = c.waves[0]
			pairs_of(m).touch("air","blunt",q.at)
			t.check(notes.has("smothered") and c.waves.is_empty() and notes.has("plate_drop"),"Air stops the wave without duplicating the lost armour")
	await Kit.close(self,m)


func test_lightning_deflects_the_incoming_gong_slug() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.39,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a real metal carrier"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var d := p.vel
		pairs_of(m).touch("lightning","bolt",p.pos)
		t.check(d.angle_to(p.vel)>0.77 and notes.has("bent"),"Lightning changes its real direction")
		await Kit.steps(self,HZ)
		t.check(not notes.has("gong") and not notes.has("deafened"),"no phantom sound at the old destination")
	await Kit.close(self,m)


func test_world_cue_routing_follows_the_actual_camera_and_leaves_music_alone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["greaves"])
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		if t.check(await until(HZ*2,func():return is_instance_valid(c) and c.deafens(f)),"one paid gong deafened the armoured wearer"):
			var lens := preload("res://scripts/duel/pairs/acoustic_lens.gd")
			var voice := AudioStreamPlayer3D.new()
			m.court.add_child(voice)
			var at := f.head.global_position+Vector3.BACK*0.66
			var before := voice.get_viewport().get_camera_3d()
			m.inputs[1].cam.make_current()
			lens.route(voice,at,-7.0,"world.step")
			t.check(voice.volume_db<=-99.0,"the struck camera loses a world cue")
			voice.bus = &"Music"
			lens.route(voice,at,-7.0,"world.step")
			t.check(is_equal_approx(voice.volume_db,-7.0),"Music bypasses the listener filter")
			voice.bus = &"Master"
			m.inputs[0].cam.make_current()
			lens.route(voice,at,-7.0,"world.step")
			t.check(is_equal_approx(voice.volume_db,-7.0) and voice.global_position.is_equal_approx(at),"the same world emitter is audible to the other camera")
			if is_instance_valid(before):
				before.make_current()
	await Kit.close(self,m)
