extends "res://tests/dark_floor_kit.gd"
const ID := "springpost"
const ORDER := "nature+air"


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


func test_bent_root_launches_one_real_shin_then_leaves_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.63,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var way: Vector3 = c.flat_aim()
		if t.check(await until(2*HZ,func():return marks.has("launched") and marks.has("wood") and not hits.is_empty()),"the sapling sprang and stayed"):
			t.check(marks.thorn.fighter==f and marks.launched==f.get_instance_id() and hits.size()==1,"one struck shin, one launch")
			t.check(marks.speed<=Tuning.f("combo.max_push") and marks.spring_dir.y>0.59 and marks.spring_dir.dot(way)>0.25,"up and away with the room cap")
			t.check(c.stand.trees[0].body.kind=="wood" and c.controlled.size()==1,"a thin physical post behind it")
	await Kit.close(self,m)


func test_a_cut_short_line_cannot_launch_late() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.02,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return is_instance_valid(c) and not c.races.is_empty() and c.races[0].road.size()>4),"visible root"):
		var marks: Dictionary = c.told
		var here: Vector3 = c.races[0].road[2]+Vector3.UP*0.064
		var edge: Vector3 = c.flat_aim().cross(Vector3.UP)
		c.blade(here-edge,here+edge,0.039)
		await Kit.steps(self,HZ)
		t.check(marks.has("cut") and hits.is_empty() and not marks.has("launched"),"no spring beyond a severed root")
	await Kit.close(self,m)


func test_earth_keeps_the_impact_but_denies_lift() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.36,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",foot_of(f))
		if t.check(await until(HZ,func():return marks.has("anchored") and not hits.is_empty()),"earth stopped the release"):
			t.check(marks.has("thorn") and not marks.has("launched") and c.controlled.is_empty(),"the pressure is still real")
	await Kit.close(self,m)


func test_raise_launches_the_caster_without_self_damage() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.06,5.0)
	var f := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var point := foot_of(f)+Vector3.RIGHT*2.44
	var c := await cast_pair(m,BOOK[ID],"raise",point)
	if windy_paid(c,ID,"raise") and t.check(not c.posts.is_empty(),"a placed spring"):
		var marks: Dictionary = c.told
		f.teleport(c.posts[0],true)
		if t.check(await until(HZ*2,func():return marks.has("boosted")),"owner stepped on their spring"):
			t.check(marks.boosted==f.get_instance_id() and hits.is_empty() and not marks.has("thorn"),"only mobility, no wound")
	await Kit.close(self,m)


func test_a_paid_bent_trap_can_be_snipped_before_it_springs() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.81,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a real unarmed sapling"):
		var marks: Dictionary = c.told
		var at: Vector3 = c.trap.at-c.flat_aim()*0.19+Vector3.UP*0.234
		var side: Vector3 = c.flat_aim().cross(Vector3.UP)
		c.blade(at-side,at+side,0.03)
		t.check(c.trap.is_empty() and marks.has("snipped"),"the visible sapling was cut")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not marks.has("launched"),"no remote launch after the cut")
	await Kit.close(self,m)
