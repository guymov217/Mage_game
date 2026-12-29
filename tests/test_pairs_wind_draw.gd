extends "res://tests/gust_roll_kit.gd"
const ID := "wind_draw"
const ORDER := "air+chaos"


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
		t.eq(offer.call(),"wall","a noisy runner")
		foe.airborne = true
		t.eq(offer.call(),"","no trap on airborne feet")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no response into a guard")
	await Kit.close(self,m)


func test_design_cone_pool_and_matter() -> void:
	gust_pool(false)


func test_time_clears_the_colour_but_honest_ice_survives() -> void:
	var m := await lab_match(BOOK[ID],{"seed":gust_seed(false,"ice",true)})
	await lane(m,6.51,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var tr: WandTrace = m.inputs[0].last_trace
		var marks: Dictionary = c.told
		gust_receipt(c,ORDER)
		t.check(c.showing and c.hint!="ice" and marks.leading_edge=="frost" and c.thrown.is_empty(),"readable frost before any blow")
		t.check(is_instance_valid(tr) and tr.part_count()>1 and tr.part_color(1).is_equal_approx(Caster.school_color(c.hint)),"the trace carries the uncertain tint")
		pairs_of(m).touch("time","bolt",c.ev.tip)
		t.check(marks.get("fixed")=="ice" and c.hint=="ice","one fixed outcome")
		t.check(await until(2*HZ,func():return marks.get("rolled")=="air+ice" and marks.has("pressure")),"the same blizzard reached a rival")
	await Kit.close(self,m)


func test_grounding_before_delivery_stops_the_entire_pressure_wave() -> void:
	var m := await lab_match(BOOK[ID],{"seed":gust_seed(false,"sound")})
	await lane(m,6.67,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",c.ev.tip)
		await Kit.steps(self,HZ)
		t.check(marks.has("grounded") and not marks.has("pressure") and hits.is_empty(),"no native attack after cover catches the gust")
	await Kit.close(self,m)


func test_the_real_installed_order_delivers_the_paid_hit() -> void:
	var m := await lab_match(BOOK[ID],{"seed":gust_seed(false,"sound")})
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		gust_receipt(c,ORDER)
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(c) and is_instance_valid(c.actor)),"rolled actor reached release"):
			t.check(c.settled=="air+sound" and c.actor.get_script().resource_path==Pairs.table()[c.settled].script,"native sonic order")
			t.check(c.actor.source==c.source and c.actor.trial_id==c.trial_id and c.actor.cast_id==c.cast_id,"one source and one trial")
			t.check(await until(HZ,func():return marks.has("pressure") and not hits.is_empty()),"one paid pressure and wound")
	await Kit.close(self,m)


func test_earth_reaches_the_launched_edge_before_the_native_charge() -> void:
	var m := await lab_match(BOOK[ID],{"seed":gust_seed(false,"sound")})
	await lane(m,6.82,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return is_instance_valid(c) and c.showing and c.ev.tip.distance_to(c._lip())>0.83),"the visible edge leaves the hand"):
			var at: Vector3 = c._lip()
			c.felt("earth",at,0.053,1.0,at)
			t.check(marks.get("grounded")==at and c.retired,"the actual front, beyond the wand, can be grounded")
			await Kit.steps(self,HZ)
			t.check(not marks.has("rolled") and hits.is_empty(),"no late pressure")
	await Kit.close(self,m)
