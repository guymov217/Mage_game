extends "res://tests/dark_floor_kit.gd"
const Fixed := preload("res://scripts/duel/pairs/fate_lots.gd")
const ID := "fate"
const ORDER := "time+chaos"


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


func _kiln_seed() -> int:
	var pool := Fixed.choices(Pairs.table())
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for value in range(1,3200):
		if Fixed.draw(pool,serial,value).tickets[0].id=="fire":
			return value
	return -1


func test_all_installed_clocks_lock_the_exact_tell_and_control_tier() -> void:
	var options := Fixed.choices(Pairs.table())
	t.check("chaos" not in options and "fire" in options and "beasts" in options,"no recursive draw or missing native branch")
	var seen := {}
	for i in range(1,1001):
		var draw := Fixed.draw(options,i,2317)
		var card: Dictionary = draw.tickets[0]
		if draw!=Fixed.draw(options,i,2317) or card.hint!=card.id or card.order!="time+"+card.id:
			t.check(false,"the ticket and colour never diverge")
			return
		seen[card.id] = true
	t.eq(seen.size(),options.size(),"every installed clock can occur")


func test_paid_glyph_and_actor_have_one_colour_one_price_and_one_owner() -> void:
	var m := await lab_match(BOOK[ID],{"seed":_kiln_seed()})
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		var charge: float = c.spec.mana_cost
		var trace: WandTrace = m.inputs[0].last_trace
		t.check(c.spec.has_meta(Fixed.TICKET) and marks.tell=="fire" and c.settled=="time+fire" and c.plays.size()==1,"the quoted payload is the native clock")
		t.check(c.actor.get_meta(&"rolled_receipt")==ORDER and c.actor.cast_id==c.cast_id and c.actor.source==c.source,"the outcome cannot mint another cast")
		t.check(is_instance_valid(trace) and trace.part_count()>=2 and trace.part_color(1).is_equal_approx(Caster.school_color("fire")),"the second world-trace segment showed the actual school")
		var bill: Dictionary = Grammar.extras(c.spec).cost_parts
		var high := maxf(float(Grammar.school("time").base_cost),float(Grammar.school("chaos").base_cost))
		t.check(is_equal_approx(bill.base,maxf(high,float(Grammar.school("fire").base_cost))) and is_equal_approx(bill.tier,Tuning.f("combo.tier_cost_control")),"control tier on the costliest school")
		Fixed.quote(c.home,c.spec,null,0.0)
		t.check(is_equal_approx(charge,c.spec.mana_cost) and c.hint=="fire","a reread cannot reroll or buy another payload")
		t.check(await until(2*HZ,func():return marks.get("pressure",0)==f.get_instance_id()),"the predicted contact landed")
	await Kit.close(self,m)


func test_a_time_contact_cannot_cancel_or_redraw_the_locked_roll() -> void:
	var m := await lab_match(BOOK[ID],{"seed":_kiln_seed()})
	await lane(m,7.65,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"one clock in flight"):
		var marks: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(c.settled=="time+fire" and p.in_flight() and not marks.has("rewound"),"Time does not erase the locked card")
		t.check(await until(2*HZ,func():return marks.has("paid_off")),"the original clock still landed")
	await Kit.close(self,m)


func test_chaos_pops_the_real_clock_but_never_gets_another_draw() -> void:
	var m := await lab_match(BOOK[ID],{"seed":_kiln_seed()})
	await lane(m,7.66,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a paid Time body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		pairs_of(m).touch("chaos","bolt",p.pos)
		t.check(marks.has("popped") and not p.in_flight(),"Chaos reached the native bubble")
		await Kit.steps(self,HZ)
		t.check(marks.orders==["time+fire"] and not marks.has("pressure") and hits.is_empty(),"no surprise contact after the pop")
	await Kit.close(self,m)
