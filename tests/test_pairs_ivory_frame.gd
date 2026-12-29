extends "res://tests/dark_floor_kit.gd"
const ID := "ivory_frame"
const ORDER := "arcane+necromancy"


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
		t.eq(offer.call(),"burst","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_foe_takes_a_real_sideways_spring_on_empty_ground() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.1,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("splint")),"a paid splint on a fresh hit"):
			var hit_part: VoxelPart = notes.splint
			t.check(hit_part.fighter==f and c.spent==0 and notes.has("bare"),"no counterfeit bone")
			var kn := m.court.knock
			var events := kn.record.size()
			if t.check(await until(HZ,func():return notes.has("rebound")),"the spring extends"):
				t.check(notes.rebound==f.get_instance_id() and kn.record.size()>events,"the intended body took another impulse")
				var row: Dictionary = kn.record.back()
				t.check(row.f==f and float(row.dv)>0.0 and absf(row.dir.dot(c.flat_aim()))<0.25,"sideways and nonzero")
	await Kit.close(self,m)


func test_one_bone_rises_and_a_blunt_shot_removes_only_one_leg() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.56
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var stock := cold_arm(m,at+Vector3.BACK*0.93)
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("built")),"assemble from one real limb"):
			var body: Node3D = c.guards[0]
			t.check(stock.has_meta(&"ossuary_spent") and body.has_meta(&"raised_by") and c.spent==1,"one real payment")
			var col: CollisionShape3D = body.lead.sockets[2]
			if t.check(await until(HZ,func():return body.growth>=1.0 and not col.disabled),"load-bearing knee socket appears"):
				var way: Vector3 = -body.face
				var hp: float = body.hp
				var pebble := m.court.solid.spawn({"mat":"stone_pebble","school":"earth","kind":"blunt","form":"bolt",
					"size_m":0.106,"mass_kg":0.48,"g":0.0,"pos":col.global_position-way*0.62,"vel":way*13.1,"caster":m.wizard(1).f})
				if t.check(await until(HZ,func():return notes.has("dropped_limb")),"a swept blunt contact breaks a white strut"):
					t.check(pebble!=null and notes.dropped_limb==2 and is_equal_approx(hp,body.hp),"the socket absorbed the hit instead of the bone core")
					t.check(not c._standing(body,2) and c._standing(body,3),"one leg breaks, the other still works")
					pairs_of(m).touch("space","bolt",body.global_position+UP)
					t.check(c.guards.is_empty() and notes.has("unwoven") and not body.has_meta(&"raised_by"),"space collapses every strut and releases the slot")
	await Kit.close(self,m)


func test_space_intercepts_the_force_core_before_a_bone_can_be_spent() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.7,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical arcane core"):
		var stock := cold_arm(m,foot_of(f)+Vector3.BACK*1.33)
		var notes: Dictionary = c.told
		pairs_of(m).touch("space","bolt",c.thrown[0].pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("deflected") and not notes.has("pressure") and not notes.has("built") and not stock.has_meta(&"ossuary_spent"),"no summon, wound or payment after interception")
	await Kit.close(self,m)


func test_full_quota_cannot_spend_a_real_limb() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.0,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var slot := Node.new()
		m.court.add_child(slot)
		slot.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var stock := cold_arm(m,foot_of(f)+Vector3.FORWARD*1.3)
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("full")),"the quota matters"):
			t.check(not stock.has_meta(&"ossuary_spent") and c.guards.is_empty() and notes.has("splint"),"ordinary spring uses no forced slot")
	await Kit.close(self,m)
