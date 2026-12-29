extends "res://tests/dark_floor_kit.gd"
const ID := "false_muster"
const ORDER := "illusion+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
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
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_ward_blocks_one_bone_while_three_silent_trajectories_continue() -> void:
	var m := await duel()
	await lane(m,5.12,5.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(c.thrown.size()==1 and c.flights.size()==3 and marks.fronts==4,"one physical bolt beside three pictures")
		if t.check(await until(HZ,func():return marks.has("ward")),"the Ward takes the physical bone"):
			t.check(c.flights.size()==3 and c.guards.is_empty() and c.struck.is_empty(),"no second payment, contact or summon")
			var a: Vector3 = c.flights[0].at
			await Kit.steps(self,3)
			t.check(c.flights[0].at.distance_to(a)>0.1,"the silent traces pass through")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func _pile_chip(m: DuelMatch,at: Vector3) -> SolidPieces.Piece:
	var chip := m.court.solid.spawn({"cls":"bone","mat":"bone_chunk","pos":at+UP*0.106,"mass_kg":0.52,
		"size_m":0.16,"vel":Vector3.ZERO,"heat":0.0})
	chip.state = SolidPieces.REST
	return chip


func test_many_real_graves_make_one_solid_rattling_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.16,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.78
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var first := _pile_chip(m,at+Vector3.BACK*0.29)
		var other := _pile_chip(m,at+Vector3.FORWARD*1.13)
		var limb := cold_arm(m,at+Vector3.BACK*1.77)
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("rattle")),"the real frame has an audible tell"):
			var body: Node3D = c.guards[0]
			t.check(c.spent==1 and c.guards.size()==1 and marks.rattle==body.get_instance_id(),"one striking body and one rattle")
			t.check(first.state==SolidPieces.GONE and other.state!=SolidPieces.GONE and not limb.has_meta(&"ossuary_spent"),"the phantoms never consume their graves")
			var recognized := 0
			for a: Node3D in c.shades:
				if a.slot<0:
					recognized += 1
				t.check(not a.has_meta(&"raised_by") and a.find_children("*","CollisionObject3D",true,false).is_empty(),"each false dead is outside the physical cap")
			t.eq(recognized,2,"the untouched bone and severed arm both stand as images")
			if t.check(not c.shades.is_empty(),"visible false dead"):
				var pt: Vector3 = c.shades[0].global_position
				pairs_of(m).touch("light","flash",pt+UP)
				t.check(c.shades.is_empty() and c.guards.size()==1 and marks.has("revealed") and not c.source.has_meta(&"ord_shadow_echo"),"Light leaves the real target standing")
				pairs_of(m).touch("life","bolt",body.global_position+UP)
				t.check(c.guards.is_empty() and marks.has("dust"),"Life clears the real one")
	await Kit.close(self,m)


func test_spent_quota_leaves_shadows_but_cannot_reserve_a_corpse() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.05,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var slot := Node.new()
		m.court.add_child(slot)
		slot.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.29
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var arm := cold_arm(m,at+Vector3.FORWARD)
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("phantoms")),"the crowd can still be projected"):
			t.check(marks.has("full") and not marks.has("rattle") and c.guards.is_empty() and not arm.has_meta(&"ossuary_spent"),"no real summon or spent remnant over quota")
	await Kit.close(self,m)


func test_one_false_body_pops_at_contact_without_a_paid_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.1,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.shades.size()==3,"three silent bony copies"):
		var actor: Node3D = c.shades[0]
		var at := actor.global_position+UP
		var before := m.court.hits.landed_n
		pairs_of(m).touch("earth","bolt",at)
		t.check(actor not in c.shades and c.told.has("touched") and m.court.hits.landed_n==before,"touch collapses an image with no blow")
		t.check(c.struck.is_empty() and c.coat>0.0,"the unstruck mantle remains live")
		c.retire()
		t.check(c.shades.is_empty() and not m.wizard(0).f.has_meta(&"ord_shadow_echo"),"no phantom remains after retirement")
	await Kit.close(self,m)


func test_eviction_retires_only_the_image_of_that_grave() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.16,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.78
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var first := _pile_chip(m,at+Vector3.BACK*0.29)
		var other := _pile_chip(m,at+Vector3.FORWARD*1.13)
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("cemetery")),"an unspent grave has a moving image"):
			var phantom: Node3D
			for a: Node3D in c.shades:
				if a.grave.get("piece")==other:
					phantom = a
			if t.check(is_instance_valid(phantom) and first.state==SolidPieces.GONE,"correct image and real body"):
				var before: int = c.shades.size()
				m.court.solid.pieces.erase(other)
				var replacement := _pile_chip(m,at+Vector3.FORWARD*1.13)
				await Kit.steps(self,3)
				t.check(c.shades.size()==before-1 and not is_instance_valid(phantom),"only the orphan image collapses")
				t.check(c.guards.size()==1 and c.spent==1 and replacement.state!=SolidPieces.GONE,"the replacement stays free and the real summon stays alive")
	await Kit.close(self,m)
