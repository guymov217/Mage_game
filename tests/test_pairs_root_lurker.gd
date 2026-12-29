extends "res://tests/dark_floor_kit.gd"
const ID := "root_lurker"
const ORDER := "beasts+nature"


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
		t.check(await until(HZ*2,func():return notes.has("bite") and notes.get("pressure",-1)==who),"contact on a live toad")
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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_live_ankle_goes_slack_in_the_middle_and_pulls_at_the_edge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.38,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("leash")),"the first real bite planted a live tether"):
			var p: VoxelPart = notes.leash
			var wood: Breakable = notes.wood
			var q: Dictionary = c.stems[0]
			t.check(p==notes.bite and p.fighter==f and wood.kind=="wood" and wood.collision_layer!=0,"only the bitten shin is tied to solid wood")
			t.check(is_zero_approx(q.k),"the centre of the leash is free")
			var radius := Tuning.f("combo.lurker.leash_m")
			f.teleport(wood.global_position+Vector3.RIGHT*(radius+0.56),true)
			if t.check(await until(20,func():return notes.has("taut")),"outward travel tensions the real strand"):
				t.check(notes.taut==p and q.k>0.0 and p.linear_velocity.x<0.0,"the force points back to the stem")
			pairs_of(m).touch("blades","cut",q.anchor+UP*0.31)
			t.check(c.stems.is_empty() and notes.get("loose")=="cut","a single cut frees the shin")
	await Kit.close(self,m)


func test_an_occupied_control_window_keeps_the_bite_but_denies_the_leash() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(RuneTrap.claim_control(f,1.6),"prior live control claim")
		var notes: Dictionary = c.told
		t.check(await until(2*HZ,func():return notes.has("immune")),"the second control is denied")
		await Kit.steps(self,4)
		t.check(not notes.has("leash") and hits.size()==1 and hits[0].part==notes.bite,"the cut is real but no second control was acquired")
	await Kit.close(self,m)


func test_the_stem_times_out_even_when_the_wizard_stays_close() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.17,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",f.torso.global_position)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("leash")),"guard lunged along the floor"):
			t.check(notes.has("lunge"),"the planted guard gave fair warning")
			var span := Tuning.f("combo.lurker.hold_s")
			await Kit.steps(self,ceili(span*HZ)+5)
			t.check(notes.get("loose")=="time" and c.stems.is_empty() and c.stalks.is_empty(),"one timed release even at slack")
			t.check(not is_instance_valid(notes.wood) or notes.wood.broken or notes.wood.is_queued_for_deletion(),"no invisible collision left behind")
	await Kit.close(self,m)


func test_psychic_and_fire_end_the_lease_on_the_first_contact() -> void:
	for school: String in ["psychic","fire"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.57,5.0)
		var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(2*HZ,func():return notes.has("leash")),"live stalk"):
				var at: Vector3 = c.stems[0].anchor+UP*0.34
				pairs_of(m).touch(school,"bolt",at)
				t.check(c.stems.is_empty() and c.stalks.is_empty(),"both countermoves release the lease")
				if school=="psychic":
					t.check(c.pets.is_empty() and notes.has("scared"),"the guard actually leaves")
				else:
					t.check(notes.get("loose")=="burned","the woody strand burned clean through")
		await Kit.close(self,m)
