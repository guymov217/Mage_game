extends "res://tests/fire_lottery_kit.gd"
const ID := "fuel_roll"
const ORDER := "chaos+fire"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await fire_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func test_seed_stability_weight_and_all_outcomes() -> void:
	audit_fire(ORDER)


func test_a_paid_double_rolls_once_and_lands_once() -> void:
	var m := await lab_match(BOOK[ID],{"seed":fire_seed(ORDER,"fire")})
	await lane(m,7.4,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_fire(c,ORDER)
		t.eq(c.settled,"fire+fire","Inferno keeps both glyphs")
		t.check(is_equal_approx(c.boost,maxf(Tuning.f("chaos.power"),Tuning.f("combo.double_power"))),"the larger gain only")
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.has("white_heat")),"a native physical contact")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and marks.get("pressure",-1)==f.get_instance_id(),"one receipt on that actual target")
	await Kit.close(self,m)


func test_time_rewinds_the_real_burning_body() -> void:
	await fire_answer(ID,ORDER,"time","rewound")


func test_soaking_suppresses_the_native_body_and_contact() -> void:
	var m := await lab_match(BOOK[ID],{"seed":fire_seed(ORDER,"fire")})
	await lane(m,6.4,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		Matter.current.add_part(f.torso,"wet",1.0)
		t.check(FirePool.soaked(f),"the robe is wet before impact")
		t.check(await until(2*HZ,func():return marks.has("smothered")),"a real intersection was extinguished")
		await Kit.steps(self,HZ)
		t.check(not marks.has("white_heat") and not marks.has("pressure") and hits.is_empty(),"no hidden push or paid hit")
	await Kit.close(self,m)


func test_fuel_stock_excludes_metal_and_wet_bodies() -> void:
	var pool := Tuning.arr("combo.chaos.fire_pool")
	t.eq(pool,["fire","telekinesis","nature","animation","beasts","necromancy","light"],"seven canonical candidates")
	var bare := FirePool.pool(Pairs.table(),"bolt",true,false)
	var dry := FirePool.pool(Pairs.table(),"bolt",true,true)
	t.check("animation" in dry and "animation" not in bare,"a prop must be available before it is rolled")
	for school: String in dry:
		t.check(school in pool and school not in ["ice","life","water","blood","chaos","metal"],"only fuel")
		var price := FirePool.tariff(school+"+fire",true)
		t.check(is_equal_approx(price.base,maxf(float(Grammar.school("fire").base_cost),float(Grammar.school(school).base_cost))),"paid for the actual body")


func test_the_rune_waits_for_a_foot_and_water_can_cancel_the_warning() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.35,5.0)
	var f := m.wizard(1).f
	var at := f.torso.global_position
	at.y = 0.0
	f.teleport(at+Vector3.FORWARD*4.7,true)
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		if t.check(is_instance_valid(c) and c.ticket.tickets.is_empty() and c.plays.is_empty(),"a banked price and no rolled body"):
			f.teleport(at,true)
			if t.check(await until(HZ,func():return marks.has("stepped")),"the real step triggers a tell"):
				t.check(c.plays.is_empty() and marks.has("tell") and c.ticket.tickets.size()==1,"a short readable warning")
				t.check(c.ticket.price==FirePool.tariff(c.ticket.tickets[0].order,true),"the reserved price matches")
				pairs_of(m).touch("water","bolt",at)
				await Kit.steps(self,HZ)
				t.check(marks.has("smothered") and not marks.has("pressure"),"a doused warning cannot bite later")
	await Kit.close(self,m)
