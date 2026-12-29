extends "res://tests/dark_floor_kit.gd"
const ID := "sawtooth"
const ORDER := "sound+blades"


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
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func _pole(m: DuelMatch,thick: float,off: float) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(thick,2.24,thick)
	var pt := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.51)+Vector3.BACK*off
	var pole := Breakable.make(m.court,"ac_low_wall","wood",pt,0.0,box,UP*1.12,[],{},false,0.72)
	pole.has_chunk_model = false
	return pole


func test_a_real_exposed_wand_loses_one_tip_and_the_body_only_a_scratch() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.47,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var before := Wizard.wand_run(w)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",w.tip_world())
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("notched")),"the live sweep crossed the wand"):
			t.check(marks.notched==w and w.holder==f and Wizard.wand_run(w)==before-1,"the equipped shaft is one voxel shorter")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()==1 and hits[0].h.kind=="cut" and not hits[0].h.can_sever and hits[0].h.get_meta(&"bone_safe",false),"one shallow cut on flesh")
			t.check(Wizard.wand_run(w)==before-1,"the trailing edge cannot saw the same shaft again")
	await Kit.close(self,m)


func test_an_already_chipped_tip_snaps_but_the_grip_survives() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	var w := m.wizard(1).held_wand()
	t.check(m.casters[1]._chip_wand()>0,"the real backfire path shortened the shaft")
	var before := Wizard.wand_run(w)
	var c := await cast_pair(m,BOOK[ID],"bolt",w.tip_world())
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("snapped")),"an existing notch opened"):
			t.check(Wizard.wand_run(w)<before and Wizard.wand_run(w)>=Tuning.i("wand.min_voxels"),"the actual tip broke at a safe length")
	await Kit.close(self,m)


func test_the_real_thickness_decides_which_post_parts() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.13,5.0)
	var f := m.wizard(1).f
	var pole := _pole(m,0.099,0.68)
	var beam_ := _pole(m,0.35,-0.68)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ,func():return marks.has("parted")),"a thin stem was cut")
		await Kit.steps(self,3)
		t.check(not is_instance_valid(pole) and is_instance_valid(beam_) and not beam_.broken,"the stout support survived")
	await Kit.close(self,m)


func test_a_blunted_front_keeps_pressure_without_a_notch() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.19,5.0)
	var f := m.wizard(1).f
	var w := m.wizard(1).held_wand()
	var before := Wizard.wand_run(w)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.fronts.size()==1,"a moving front"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",c.fronts[0].at)
		if t.check(await until(HZ,func():return hits.size()==1),"the blunt concussion arrived"):
			t.check(marks.has("dull") and not marks.has("scratch") and hits[0].h.kind=="blunt" and Wizard.wand_run(w)==before,"earth saved the weapon and dulled the cut")
	await Kit.close(self,m)


func test_turning_a_square_pole_does_not_change_its_real_thickness() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.32,5.0)
	var f := m.wizard(1).f
	var post := _pole(m,0.143,0.72)
	post.rotation.y = PI/4.0
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var size := preload("res://scripts/duel/pairs/growth.gd").box_of(post).size
		t.check(size.x>Tuning.f("combo.saw_front.max_thickness"),"the outer box would reject it")
		t.check(await until(HZ,func():return notes.has("parted")),"the actual narrow support was cut")
		await Kit.steps(self,3)
		t.check(not is_instance_valid(post),"physical support gone")
	await Kit.close(self,m)
