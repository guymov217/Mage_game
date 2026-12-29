extends "res://tests/dark_floor_kit.gd"
const ID := "boneyard"
const ORDER := "alchemy+necromancy"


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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("whole") and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"bolt","far bead")
		foe.ward = true
		t.eq(offer.call(),"","no bead into a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","lane of hands")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","runner")
		foe.airborne = true
		t.eq(offer.call(),"","jump clears the grasp")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
	await Kit.close(self,m)


func test_landing_grips_once_and_fractures_without_a_summon() -> void:
	for answer: String in ["blunt","life","alchemy"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.7,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return notes.has("ankle") and notes.has("whole")),"one paid bead, one held ankle"):
				var row: Dictionary = c.clasps[0]
				var a: Vector3 = row.q.at
				t.check(notes.ankle==f.get_instance_id() and row.p.fighter==f and not row.g.done and c.used.size()==1,"real grip on the exact victim")
				t.check(is_equal_approx(float(row.q.r),Tuning.f("alchemy.disc_m")) and c.chalk.coats.size()==1 and c.chalk.coats[0].whole,"whole piece and one disc")
				t.check(not m.court.get_children().any(func(n: Node):return n.has_meta(&"raised_by")),"the hands are floor, not summons")
				match answer:
					"blunt":
						pairs_of(m).touch("earth","blunt",a,12.0)
						t.check(notes.has("stamped"),"fracture")
					"life":
						pairs_of(m).touch("life","bolt",a)
						t.check(notes.has("dust"),"life dusts bone")
					"alchemy":
						pairs_of(m).alchemy_contact(a)
						t.check(notes.has("undone"),"reverse turns the tile back")
				t.check(row.g.done and c.clasps.is_empty() and c.fields.is_empty(),"the attached fingers opened")
				await Kit.steps(self,roundi(HZ*0.64))
				t.check(hits.size()==1 and f.slow_timer<=0.0,"no second blow and no stuck ankle")
		await Kit.close(self,m)


func test_bead_has_a_physical_arc_and_reversal_turns_it_only_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.06,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one gold bead in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(p.g>0.0 and p.has_meta(&"alchemy_bead"),"shallow ballistic arc")
		var original := p.vel
		pairs_of(m).alchemy_contact(p.pos)
		var once := p.vel
		pairs_of(m).alchemy_contact(p.pos)
		t.check(c.told.has("deflected") and once!=original and p.vel==once,"reverse once")
	await Kit.close(self,m)


func test_floor_tile_survives_a_miss_and_only_one_ankle_claim_is_made() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.26,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)
	f.teleport(at+Vector3.FORWARD*4.3,true)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var notes: Dictionary = c.told
		var attempts := []
		pairs_of(m).said.connect(func(which: Node,event: String):
			if which==c and event=="ankle":
				attempts.append(event))
		await Kit.steps(self,HZ)
		t.check(not notes.has("ankle") and not notes.has("bleached"),"empty ground never springs the trap")
		f.teleport(at,true)
		if t.check(await until(HZ,func():return notes.has("ankle")),"a real grounded step"):
			await Kit.steps(self,HZ)
			t.check(attempts.size()==1 and c.clasps.is_empty() and not c.fields.is_empty(),"no repeated control during a live tile")
	await Kit.close(self,m)


func test_retiring_a_grasping_floor_releases_the_exact_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,1.63,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("ankle") and notes.has("whole")),"in a living floor"):
			var row: Dictionary = c.clasps[0]
			var p: VoxelPart = notes.ossified
			c.retire()
			t.check(row.g.done and c.fields.is_empty() and not p.has_meta(&"ord_calcified") and c.chalk.coats.is_empty(),"retirement owns its floor, layer and hand")
			await Kit.steps(self,12)
			t.check(f.slow_timer<=0.0,"no grip timer survives retirement")
	await Kit.close(self,m)
