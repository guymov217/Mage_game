extends "res://tests/dark_floor_kit.gd"
const ID := "false_frost"
const ORDER := "illusion+ice"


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


func test_paid_contact_on_an_actual_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.get("pressure",-1)==who and marks.has("paid_off")),"one paid strike reached the toad")
	await shut(d)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"paid book ready"):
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
		t.eq(offer.call(),"","no direct shot into a guard")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","a planted rival")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_one_real_joint_and_three_phantom_sleeves() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("lock")),"one accepted joint"):
			var actual: VoxelPart = marks.lock
			var q: Dictionary = c.cuffs[f.get_instance_id()]
			t.check(q.shells.size()==4 and hits.size()==1 and actual!=f.torso and actual!=f.head,"four possible joints and one wound")
			for p: VoxelPart in q.shells:
				t.eq(p.frozen_until>VoxelPart.clock(),p==actual,"only the breathing sleeve is real")
			var before := []
			c._frost(before,q,0.0)
			pairs_of(m).touch("light","bolt",actual.global_position)
			var after := []
			c._frost(after,q,0.0)
			t.check(after.size()>0 and before.size()>after.size() and actual.frozen_until>VoxelPart.clock(),"light strips the decoys but not the lock")
			pairs_of(m).touch("fire","bolt",actual.global_position)
			t.check(c.cuffs.is_empty() and actual.frozen_until<=VoxelPart.clock(),"fire releases the true joint")
	await Kit.close(self,m)


func test_a_preexisting_control_window_allows_damage_without_another_lock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.77,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.71),"earlier control")
		t.check(await until(HZ,func():return marks.has("immune")),"the lock was denied")
		t.check(marks.has("pressure") and not marks.has("lock"),"the physical sting remains")
	await Kit.close(self,m)


func test_a_burst_of_four_has_one_solid_projectile_and_one_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.72,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var marks: Dictionary = c.told
		t.eq(c.thrown.size(),1,"only one shard has a hull")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and hits[0].h.kind=="stab" and marks.has("pressure"),"the other three never hit")
	await Kit.close(self,m)


func test_imbued_images_are_silent_and_light_removes_their_skins() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.12,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(c.shells.size()==3,"three worn copies"):
		var copy: Node3D = c.shells[0]
		t.check(copy.find_children("*","CollisionObject3D",true,false).is_empty(),"no copied collision")
		pairs_of(m).touch("light","bolt",copy.global_position)
		t.check(c.shells.is_empty() and c.coat>0.0,"the original response remains available")
	await Kit.close(self,m)


func test_a_protected_secondary_blow_cannot_upgrade_a_real_lock() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.62,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("lock")),"a paid limb lock"):
			var part: VoxelPart = marks.lock
			await Kit.steps(self,ceili(float(c.threshold.show_s)*HZ)+2)
			var h := HitEvent.new()
			h.caster_id = m.wizard(0).f.slot
			h.school = "earth"
			h.spell_name = "Rolling stone"
			h.kind = "blunt"
			h.can_sever = true
			h.mass_kg = 1.0
			h.velocity = Vector3.LEFT*(float(c.threshold.medium_J)+1.0)
			h.set_meta(&"bone_safe",true)
			c._landed(h,f,part,{"dmg":1.0})
			t.check(not c.snapped and not part.severed and c.cuffs.has(f.get_instance_id()),"protected debris cannot shatter a frozen limb")
	await Kit.close(self,m)
