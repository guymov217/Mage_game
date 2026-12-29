extends "res://tests/gust_roll_kit.gd"
const ID := "backdraft_lots"
const ORDER := "chaos+air"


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


func test_cover_bias_and_long_throw_pool() -> void:
	gust_pool(true)


func test_one_real_lift_releases_the_wizard() -> void:
	var m := await lab_match(BOOK[ID],{"seed":gust_seed(true,"air")})
	await lane(m,6.67,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		gust_receipt(c,ORDER)
		var marks: Dictionary = c.told
		t.check(c.settled=="air+air" and not marks.backstop,"the open lane rolled a cyclone")
		t.check(is_equal_approx(c.boost,maxf(Tuning.f("chaos.power"),Tuning.f("combo.double_power"))),"one multiplier")
		if t.check(await until(2*HZ,func():return marks.has("flung")),"actual spinner released"):
			t.check(marks.caught==f.get_instance_id() and marks.flung==marks.caught and hits.size()==1,"one pressure and release on the same fighter")
	await Kit.close(self,m)


func test_stepper_settles_the_held_price() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.79,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var marks: Dictionary = c.told
		var price: Dictionary = c.ticket.price
		t.check(marks.has("waiting") and c.plays.is_empty(),"arming does not preselect a native actor")
		if t.check(await until(2*HZ,func():return marks.has("stepped") and marks.has("rolled")),"the first live foot chose a reaction"):
			t.check(marks.stepped==f.get_instance_id() and marks.has("backstop"),"read behind the actual stepper")
			t.check(is_equal_approx(Gust.Price.tariff(marks.rolled).total,price.total),"the step kept its paid price")
	await Kit.close(self,m)


func test_rewind_cancels_a_travelling_cyclone() -> void:
	var m := await lab_match(BOOK[ID],{"seed":gust_seed(true,"air")})
	await lane(m,7.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"a traveling cyclone"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(marks.has("rewound") and not p.in_flight(),"the moving body was undone")
		await Kit.steps(self,HZ)
		t.check(not marks.has("pressure") and hits.is_empty(),"no payment after a rewind")
	await Kit.close(self,m)


func test_moving_the_caster_after_payment_does_not_reverse_the_step_read() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.86,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune"):
		var marks: Dictionary = c.told
		var origin: Vector3 = c.ev.tip
		var dest := foot_of(f)+Vector3.RIGHT*1.82
		m.wizard(0).f.teleport(dest,true)
		if t.check(await until(2*HZ,func():return marks.has("read_to")),"the first eligible step triggered the rune"):
			var away: Vector3 = (marks.read_from-origin).slide(Vector3.UP).normalized()
			var ray: Vector3 = (marks.read_to-marks.read_from).normalized()
			t.check(ray.dot(away)>0.99 and ray.dot((marks.read_from-dest).slide(Vector3.UP))<0.0,"the ray measures the stepper on the original line of fire")
	await Kit.close(self,m)
