extends "res://tests/rock_lottery_kit.gd"
const ID := "die_rubble"
const ORDER := "earth+chaos"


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
	await rock_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func test_seed_stability_weight_and_all_outcomes() -> void:
	audit_rock(ORDER)


func test_a_paid_double_rolls_once_and_lands_once() -> void:
	var m := await lab_match(BOOK[ID],{"seed":rock_seed(ORDER,"earth")})
	await lane(m,7.4,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		paid_rock(c,ORDER)
		t.eq(c.settled,"earth+earth","Landslide keeps both glyphs")
		# Rooms.of_match excludes ranked play. The ordinary room must
		# choose one full-strength multiplier, without stacking the double.
		var gain := maxf(Tuning.f("chaos.power"),Tuning.f("combo.double_power"))
		t.check(not m.opts.get("ranked",false) and is_equal_approx(c.boost,gain)
				and is_equal_approx(c.actor.spec.power,minf(2.25,c.spec.power*gain)),"the larger unranked gain only")
		var ranked := maxf(Tuning.f("chaos.power_ranked"),Tuning.f("combo.double_power"))
		t.check(is_equal_approx(ranked,Tuning.f("combo.double_power")) and ranked<gain,"one smaller ranked gain")
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.has("shins")),"a native physical contact")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and marks.get("pressure",-1)==f.get_instance_id(),"one receipt on that actual target")
	await Kit.close(self,m)


func test_ice_remnants_melt_under_real_heat_contact() -> void:
	await settle_grain(ID,ORDER,"ice","ice_chunk")


func test_iron_enters_the_live_conductor_search() -> void:
	await settle_grain(ID,ORDER,"metal","metal_ingot")


func test_residue_candidates_and_price_floor() -> void:
	var raw := Tuning.arr("combo.chaos.earth_solid_pool")
	t.eq(raw,["earth","ice","metal","necromancy","nature","alchemy","light","shadow"],"only solids in the row")
	for id: String in RockPool.pool(Pairs.table(),"bolt",false,false):
		t.check(id in raw and id not in ["water","air","chaos"],"a recoverable material")
		var price := RockPool.tariff("earth+"+id,false)
		t.check(price.base>=Grammar.school("chaos").base_cost and price.base>=Grammar.school(id).base_cost,"largest base is paid")


func test_time_fixes_a_false_colour_and_keeps_the_same_body() -> void:
	var m := await lab_match(BOOK[ID],{"seed":rock_seed(ORDER,"earth",true)})
	await lane(m,8.07,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"rock in flight"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before: Node = c.actor
		var marks: Dictionary = c.told
		t.check(not c.fixed and c.hint!="earth","initial uncertainty")
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(c.actor==before and p.in_flight() and marks.get("time_fixed")=="earth","same body, corrected hue")
		t.check(await until(2*HZ,func():return marks.has("shins")),"fixed result survives")
	await Kit.close(self,m)
