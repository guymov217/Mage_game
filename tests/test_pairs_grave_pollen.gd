extends "res://tests/dark_floor_kit.gd"
const ID := "grave_pollen"
const ORDER := "necromancy+nature"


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
		t.check(await until(HZ*2,func():return notes.get("seed",-1)==who and notes.get("pressure",-1)==who),"contact on a live toad")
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
		t.eq(offer.call(),"bolt","far spear")
		foe.ward = true
		t.eq(offer.call(),"","do not spend a spear on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","plant a nearby bloom")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_bare_lane_grips_with_no_pollen_or_summons() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("rooted")),"a clean yard gives the root"):
			t.check(notes.rooted==f.get_instance_id() and c.snares.size()==1 and not notes.has("poisoned") and c.guards.is_empty(),"one grip and no free body")
			var q: Dictionary = c.snares[0]
			pairs_of(m).touch("blades","cut",q.at+UP*0.24)
			t.check(q.g.done and notes.has("pruned"),"the actual vine breaks")
			await Kit.steps(self,HZ)
			t.check(not notes.has("blossom") and f.slow_timer<=0.0,"no lingering vine")
	await Kit.close(self,m)


func test_two_limbs_emit_but_share_one_damage_clock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.87,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		# Use two genuine remains while both wizards retain their wand arm.
		var left := cold_arm(m,foot_of(f)+Vector3.BACK*0.89)
		var donor := m.wizard(0).f
		var right: VoxelPart = donor.by_name.forearmL
		var keep := PackedInt32Array()
		for i: int in right.fx.size():
			if right.alive[i] and right.fy[i]<=3:
				keep.append(i)
		donor.sever(right,{"removed":[],"severed":[]},keep,true)
		right.freeze = true
		right.global_position = foot_of(f)+Vector3.FORWARD*0.89+UP*0.26
		t.check(left!=right and left.severed and right.severed and left.alive_count>0 and right.alive_count>0,"two distinct severed sources")
		if t.check(await until(HZ,func():return notes.get("count",0)>=2 and notes.has("poisoned")),"both real sources bloom, observed "+str(notes.keys())):
			t.check(left.has_meta(&"ossuary_spent") and right.has_meta(&"ossuary_spent") and c.guards.is_empty(),"paid remains and no summon")
			t.check(notes.ticks==1 and not notes.has("rooted"),"the overlap has no second first tick")
			t.check(await until(HZ,func():return notes.ticks>=2 and hits.size()>=3),"later actual damage")
			t.check(notes.ticks<=int(c.cfg.ticks) and float(c._given[f.get_instance_id()])<=c.budget,"all pollen inside one spell budget")
	await Kit.close(self,m)


func test_weather_or_life_breaks_the_actual_cloud_and_its_mask() -> void:
	for school: String in ["air","fire","life"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.87,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			cold_arm(m,foot_of(f)+Vector3.FORWARD*0.93)
			if t.check(await until(HZ,func():return notes.has("dim")),"a short blind on the nearby rival"):
				var q: Dictionary = c.flowers[0]
				var spot: Vector3 = q.at if school!="air" else q.fog.at
				t.check(pairs_of(m).blinded(f) and notes.has("poisoned"),"inside actual pollen")
				var count := int(notes.ticks)
				pairs_of(m).touch(school,"bolt",spot)
				t.check(c.clouds.is_empty() and not pairs_of(m).blinded(f),"pollen removed and vision restored")
				if school!="air":
					t.check(c.flowers.is_empty(),"source removed")
				await Kit.steps(self,HZ)
				t.eq(notes.ticks,count,"no damage after counter")
		await Kit.close(self,m)


func test_departure_ends_the_blind_without_moving_the_cloud() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.89,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		cold_arm(m,foot_of(f)+Vector3.FORWARD*0.94)
		if t.check(await until(HZ,func():return notes.has("dim")),"real blind"):
			var a: Vector3 = c.clouds[0].at
			var count := int(notes.ticks)
			f.teleport(foot_of(f)+Vector3.BACK*3.5,true)
			await Kit.steps(self,9)
			t.check(c.clouds[0].at==a and not pairs_of(m).blinded(f),"escaping leaves the cloud behind")
			await Kit.steps(self,HZ)
			t.eq(notes.ticks,count,"no portable poison")
	await Kit.close(self,m)
