extends "res://tests/dark_floor_kit.gd"
const ID := "ground_wave"
const ORDER := "sound+earth"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	var m := await duel()
	await lane(m,5.0,5.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ,func():return marks.has("ward") and marks.has("jolt")),"the guard intercepted the air path but not the stone jolt")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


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


func _block(m: DuelMatch,depth: float,name_: String) -> StaticBody3D:
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.51)
	var body := flue_cover(m.court,at+UP*1.401,Vector3(depth,2.79,5.44))
	body.name = name_
	return body


func test_a_sealed_air_lane_still_conducts_one_stone_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.62,5.0)
	var f := m.wizard(1).f
	_block(m,0.27,"Slate")
	await Kit.steps(self,2)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("jolt") and not hits.is_empty()),"a pulse crossed the thin stone base"):
			t.check(hits.size()==1 and hits[0].h.school=="earth" and marks.has("staggered"),"only the floor reached the legs")
			t.check(not marks.has("lit") and not marks.has("silenced"),"no secondary control")
	await Kit.close(self,m)


func test_a_thick_foundation_stops_the_stone_path() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.76,5.0)
	var f := m.wizard(1).f
	_block(m,1.97,"DeepPlinth")
	await Kit.steps(self,2)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(marks.has("stone") and not marks.has("jolt") and hits.is_empty(),"a deep plinth absorbed both paths")
	await Kit.close(self,m)


func test_an_air_counter_strips_only_the_visible_arc() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.tracks.size()==1 and c.fronts.size()==1,"two moving signals"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.fronts[0].at)
		t.check(c.tracks.size()==1 and c.fronts.is_empty(),"the ground remains live")
		t.check(await until(HZ,func():return marks.has("jolt") and hits.size()==1),"a later paid ground hit")
	await Kit.close(self,m)


func test_a_timber_base_does_not_conduct_the_stone_jolt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.83,5.0)
	var f := m.wizard(1).f
	var b := _block(m,0.29,"Screen")
	b.set_meta(&"surface","wood")
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(not marks.has("jolt") and not marks.has("pressure"),"the material of a thin support matters")
	await Kit.close(self,m)


func test_local_air_cannot_disperse_a_paid_arc_through_cover() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.85,5.0)
	var f := m.wizard(1).f
	var from := m.wizard(0).f.torso.global_position
	flue_cover(m.court,from+Vector3.FORWARD*0.67,Vector3(3.68,2.43,0.17))
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.fronts.size()==1,"a paid front"):
		var at: Vector3 = c.fronts[0].at
		var gust_at := Vector3(at.x,at.y,from.z-1.27)
		t.check(not c.sees(gust_at,at),"a real wall separates the spells")
		c.gust(gust_at,1.41)
		t.check(not c.muted and c.fronts.size()==1,"an obstructed gust cannot connect")
		c.gust(at,0.29)
		t.check(c.muted and c.fronts.is_empty() and not c.tracks.is_empty(),"the exposed arc alone was dispersed")
	await Kit.close(self,m)
