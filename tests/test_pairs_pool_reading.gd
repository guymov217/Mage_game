extends "res://tests/tide_roll_kit.gd"
const ID := "pool_reading"
const ORDER := "chaos+water"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	# A portal drops water behind the ward. Use a real frontal slug
	# to measure interception and still require a paid native roll.
	var m := await duel({"seed":tide_seed(true,"metal")})
	await lane(m,5.0,5.0)
	var ci := m.court.caster
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[ID])
	if windy_paid(c,ID,"bolt"):
		tide_check(c,ORDER)
		t.check(c.settled=="metal+water" and c.actor.get_script().resource_path==Pairs.table()[c.settled].script and c.actor.thrown.size()==1,"frontal metal carrier")
		var marks: Dictionary = c.told
		var hits: Dictionary = c.struck
		await Kit.steps(self,HZ)
		t.check(marks.has("ward") and hits.is_empty() and not marks.has("paid_off") and not marks.has("pressure"),"Ward keeps wind out")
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


func test_the_draw_excludes_non_carriers_and_never_colours_the_trace() -> void:
	tide_pool(true)


func test_a_real_puddle_discloses_the_hidden_earth_actor() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(true,"earth")})
	await lane(m,7.43,5.0)
	var f := m.wizard(1).f
	var here := foot_of(f).lerp(foot_of(m.wizard(0).f),0.49)
	var patch: Dictionary = pairs_of(m).water_floor.lay(here,1.38,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		tide_check(c,ORDER)
		var marks: Dictionary = c.told
		var tr: WandTrace = m.inputs[0].last_trace
		t.check(c.settled=="earth+water" and c.hint=="" and not marks.has("tell"),"only the reflection is informative")
		t.check(is_instance_valid(tr) and tr.part_count()>=2 and tr.part_color(0).is_equal_approx(Caster.school_color("chaos")),"ordinary air trace")
		t.check(not patch.is_empty() and marks.get("reflection")=="earth" and not c.reflections.is_empty(),"actual water revealed the ordered earth actor")
		pairs_of(m).water_floor.contact("fire",here,1.44)
		c.scan()
		t.check(c.reflections.is_empty(),"a dried patch stopped reflecting")
		if t.check(await until(2*HZ,func():return marks.has("pressure")),"a real body contact after the reflection"):
			t.check(marks.get("pressure")==f.get_instance_id() and marks.has("clod_hit") and marks.clod_hit.part.fighter==f and marks.clod_hit.hit.momentum()>0.0,"the actual clod hit this rival")
	await Kit.close(self,m)


func test_ice_does_not_turn_a_chaos_body_into_a_different_lane() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(true,"water")})
	await lane(m,7.55,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one chaos carrier"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		pairs_of(m).touch("ice","cold",p.pos)
		t.check(p.school=="chaos" and p.vel==before and p.in_flight(),"the rolled body cannot be turned")
		t.check(await until(2*HZ,func():return marks.has("pressure")),"the hidden flood kept the paid lane")
	await Kit.close(self,m)


func test_time_rewinds_the_real_body_without_any_late_contact() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(true,"water")})
	await lane(m,7.96,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"an incoming chaos body"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(not p.in_flight() and marks.has("rewound") and c.reflections.is_empty(),"the one real shot and reflection stop")
		await Kit.steps(self,HZ)
		t.check(not marks.has("pressure") and hits.is_empty(),"no delayed payment after the rewind")
	await Kit.close(self,m)


func test_the_hidden_body_bills_the_installed_order_not_an_extra_chaos_school() -> void:
	var m := await lab_match(BOOK[ID],{"seed":tide_seed(true,"water")})
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		tide_check(c,ORDER)
		var price := Tide.Price.tariff("water+water")
		var marks: Dictionary = c.told
		t.check(c.ticket.price==price and c.settled=="water+water","the water double sets the price and control tier")
		t.check(await until(HZ*2,func():return marks.has("pressure") and marks.has("flood")),"the billed actor actually moved the rival")
	await Kit.close(self,m)
