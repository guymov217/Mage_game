extends "res://tests/dark_floor_kit.gd"
const ID := "hoist"
const ORDER := "necromancy+levitation"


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
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var id := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("buoyed",-1)==id and notes.get("pressure",-1)==id),"the physical toad received its own effect")
	await shut(d)



func test_hoist_takes_one_remain_and_drops_early() -> void:
	for breaker: String in ["gravity","life"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,6.31,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var marks: Dictionary = c.told
			var limb := cold_arm(m,foot_of(f)+Vector3.FORWARD*1.17)
			var base := f.torso.global_position.y
			if t.check(await until(HZ*2,func():return marks.has("aloft")),"the collar guard actually rises"):
				var body: Node3D = c.guards[0]
				t.check(limb.has_meta(&"ossuary_spent") and body.has_meta(&"raised_by"),"one real bone and summon slot")
				t.check(body.grip_part==f.torso and not RuneTrap.claim_control(f,0.1),"collar on the actual controlled body")
				t.check(await until(HZ/3,func():return f.torso.global_position.y>base+0.26),"boots leave the floor")
				pairs_of(m).touch(breaker,"bolt",body.global_position+UP*0.82)
				t.check(marks.has("dropped") and not body.has_meta(&"raised_by") and c.guards.is_empty(),"the counter releases both frame and captive")
				t.check(float(marks.dropped)<Tuning.f("combo.hoist.height_m"),"the early counter shortens the fall")
		await Kit.close(self,m)


func test_full_court_saves_bones_and_limits_the_point() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.77,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var slot := Node.new()
		m.court.add_child(slot)
		slot.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var limb := cold_arm(m,foot_of(f)+Vector3.FORWARD*1.2)
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("full")),"another summon used the last slot"):
			t.check(marks.has("buoyed") and not limb.has_meta(&"ossuary_spent") and c.guards.is_empty(),"the spear alone cannot spend the bones")
	await Kit.close(self,m)


func test_the_collar_passes_over_tissue_for_the_next_real_bone() -> void:
	const Bones := preload("res://scripts/duel/pairs/bone_hands.gd")
	var m := await lab_match(BOOK[ID])
	await lane(m, 7.43, 5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m, BOOK[ID], "bolt", f.torso.global_position)
	if windy_paid(c, ID, "bolt"):
		var here := foot_of(f)
		var p := cold_arm(m, here + Vector3.FORWARD * 0.82)
		var lost := []
		for i: int in mini(p.alive.size(), p.bone.size()):
			if p.alive[i] and p.bone[i]:
				lost.append(i)
		if not lost.is_empty():
			p.remove_voxels(lost, false)
		var pos := here + Vector3.FORWARD * 2.13 + UP * 0.11
		var chip := m.court.solid.spawn({"mat":"bone_chunk", "school":"necromancy", "cls":"bone", "form":"bolt",
			"size_m":0.19, "mass_kg":0.45, "pos":pos, "vel":Vector3.ZERO, "clash":false})
		chip.state = SolidPieces.REST
		chip.rest_t = -10.0
		chip.ground = true
		var flesh := Bones.nearest(c, f.torso.global_position, float(c.cfg.bone_m))
		t.check(flesh.get("part") == p and not Bones.has_bone(p) and p.alive_count > 0, "only tissue remains in the nearer stump")
		var notes: Dictionary = c.told
		if t.check(await until(HZ, func(): return notes.has("risen")), "one frame rises from real bone"):
			t.check(c.guards.size() == 1 and c.guards[0].from_bone.distance_to(pos) < 0.04
				and chip.state == SolidPieces.GONE and not p.has_meta(&"ossuary_spent"), "only the farther bone supplied the frame")
			t.eq(c.guards[0].get_meta(&"raised_by", -1), c.source.get_instance_id(), "the paid hand owns this slot")
	await Kit.close(self, m)
