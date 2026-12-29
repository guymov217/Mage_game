extends "res://tests/mouth_kit.gd"
const ID := "undertow_gate"
const ORDER := "space+gravity"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await mouth_ward(ID,ORDER)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_announced_fixed_exit_with_real_cover() -> void:
	await mouth_warning(ID,ORDER)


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


func test_levitation_ends_the_real_pull_without_moving_the_fixed_exit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one exit"):
		var marks: Dictionary = c.told
		var mouth: Vector3 = c.marks[0].exit
		var key := f.get_instance_id()
		if t.check(await until(HZ,func():return marks.has("pull_dir")),"the first pull cleared control"):
			var way := f.torso.global_position.direction_to(mouth)
			t.check(way.dot(marks.pull_dir)>0.82 and c.pulls.has(key),"pull toward the side entrance")
			pairs_of(m).touch("levitation","bolt",f.torso.global_position)
			t.check(marks.get("released",0)==key and c.pulls.is_empty(),"lift let this body go")
			await Kit.steps(self,10)
			t.check(c.fields[0].exit==mouth and c.pulls.is_empty(),"the same well cannot seize it again")
	await Kit.close(self,m)


func test_an_existing_control_window_permits_the_pit_but_denies_drag() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(RuneTrap.claim_control(f,0.93),"the rival has existing protection")
		if t.check(await until(HZ,func():return marks.has("opening_hit")),"the physical rim still landed"):
			t.check(marks.opening_hit.fighter==f and marks.has("paid_off") and c.pulls.is_empty(),"no control stack")
	await Kit.close(self,m)


func test_a_well_can_open_across_a_low_barrier_and_pull_into_view() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.58,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var d := foot_of(me).direction_to(foot_of(f))
	var foot := foot_of(f)-d*1.22
	flue_cover(m.court,foot+UP*0.86,Vector3(0.48,1.72,0.48))
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",foot+UP*1.04)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1 and c.told.has("cover"),"real hard cover"):
		var marks: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		t.check((q.at-foot).dot(d)>0.35 and c.sees(c.ev.tip,q.exit),"the aperture stands beyond the obstacle and in the caster's view")
		if t.check(await until(HZ,func():return marks.has("pull_dir")),"the concealed rival was pulled"):
			t.check(absf((marks.pull_dir as Vector3).dot(d.cross(UP)))>0.68,"around the side rather than through the obstacle")
	await Kit.close(self,m)


func test_loose_stone_travels_and_returns_to_the_world_when_sealed() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.9,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one mouth"):
		var marks: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		var point: Vector3 = q.at+UP*0.27+q.axis*0.91
		var stone := hour_stone(m,point)
		if t.check(await until(HZ,func():return marks.has("rubble")),"the same loose stone was caught"):
			await Kit.steps(self,3)
			t.check(marks.rubble==stone.get_instance_id() and stone.global_position.distance_to(q.exit)<point.distance_to(q.exit),"it slid toward the well")
			pairs_of(m).touch("arcane","bolt",q.exit)
			t.check(c.fields.is_empty() and c.pulls.is_empty() and stone.is_in_group(&"ammo") and not stone.freeze,"sealing returned the real piece and every tether")
	await Kit.close(self,m)
