extends "res://tests/dark_floor_kit.gd"
const ID := "pull_chain"
const ORDER := "lightning+gravity"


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
	await _live_clasp(ID,true)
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


func test_plates_are_pulled_into_chain_range_and_allied_plate_is_ignored() -> void:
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
		partner.teleport(Vector3(0,0,2.1),true)
		enemy.teleport(Vector3(0.0,0.0,4.25),true)
		var guest := m.wizard(3).f
		guest.teleport(Vector3(0,0,8.64),true)
		guest.set_armor_pieces(["lorica"])
		partner.set_armor_pieces(["lorica"])
		await Kit.steps(self,38)
		var hits := gravity_hits(m,guest,ORDER)
		var first := gravity_hits(m,enemy,ORDER)
		var allies := gravity_hits(m,partner,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",enemy.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ/4,func():return notes.has("gather") and first.size()==1),"the first burn opens the well"):
				var gap: float = guest.torso.global_position.distance_to(notes.gather)
				t.check(gap>Tuning.f("lightning.chain_range_m") and gap<float(c.cfg.radius_m),"outside normal link range but inside the actual pull")
				await Kit.steps(self,HZ/5)
				t.check(hits.is_empty() and not notes.has("discharge") and not c.claimed.has(partner.get_instance_id()),"no early links and no friendly drag")
				if t.check(await until(HZ,func():return not hits.is_empty()),"a previously distant plate was gathered"):
					t.check(notes.has("discharge") and allies.is_empty() and guest.torso.global_position.distance_to(notes.gather)<gap,"new geometry wins")
					t.check((hits[0].h.point as Vector3).distance_to(notes.gather)<=Tuning.f("lightning.chain_range_m")+0.16,"the new impact is physically inside link range")
					t.check(hits.size()==1 and hits[0].h.get_meta(&"current_link",false) and first.size()==1,"one delayed burn, no repeat on entry")
	await Kit.close(self,m)


func test_the_pull_moves_loose_rubble_and_preserves_its_identity() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	var rock := hour_stone(m,foot_of(f)+Vector3.LEFT*1.39+UP*0.3)
	var at := rock.global_position
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		rock.freeze = false
		if t.check(await until(HZ/3,func():return notes.get("rubble",-1)==rock.get_instance_id()),"the loose stone took a real impulse"):
			await Kit.steps(self,HZ/5)
			var dx := (rock.global_position-at).slide(UP)
			t.check(dx.dot(at.direction_to(notes.gather))>0.023 and rock.is_in_group(&"ammo"),"movement toward the fixed spark, no pickup theft")
	await Kit.close(self,m)


func test_earth_grounds_the_second_flash_levitation_only_releases_the_pull() -> void:
	for school: String in ["earth","levitation"]:
		var m := await duel()
		await lane(m,5.98,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ/4,func():return notes.has("gather")),"actual impact"):
				pairs_of(m).touch(school,"bolt",notes.gather)
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and notes.has("grounded" if school=="earth" else "freed"),school+" interrupted the well")
				t.eq(notes.has("discharge"),school=="levitation","a lifted target can still conduct")
		await Kit.close(self,m)


func test_the_charge_tugs_the_first_body_without_a_repeat_or_stun() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ/4,func():return notes.has("gather")),"the well is anchored"):
			var out := []
			c.paint(out)
			t.check(out.size()>=60 and c.wells.size()==1,"four inward braids")
			t.check(hits.size()==1 and hits[0].part.fighter==f,"a direct unarmoured entry opened the well")
			f.teleport(foot_of(f)+Vector3.RIGHT*1.31,true)
			t.check(await until(HZ/3,func():return notes.has("tug")),"the body is actually drawn back")
			await Kit.steps(self,HZ)
			t.check(notes.has("discharge") and hits.size()==1 and not notes.has("limp"),"one direct hit, one pull, no shock lock")
	await Kit.close(self,m)


func test_another_carriers_piece_stays_out_until_the_live_receiver_releases_it() -> void:
	var m := await duel()
	await lane(m,6.08,5.0)
	var f := m.wizard(1).f
	var rock := hour_stone(m,foot_of(f)+Vector3.LEFT*1.39+UP*0.30)
	rock.set_meta(&"ord_tk_held",f.get_instance_id())
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		rock.freeze = false
		if t.check(await until(HZ/4,func():return notes.has("gather")),"actual well"):
			await Kit.steps(self,6)
			t.check(notes.get("rubble",-1)!=rock.get_instance_id() and rock.has_meta(&"ord_tk_held"),"foreign claim remains in force")
			rock.remove_meta(&"ord_tk_held")
			t.check(await until(HZ/4,func():return notes.get("rubble",-1)==rock.get_instance_id()),"the original fragment is drawn only once free")
	await Kit.close(self,m)
