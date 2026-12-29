extends "res://tests/fire_lottery_kit.gd"
const ID := "prism_fire"
const ORDER := "fire+chaos"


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
	await fire_offer(ORDER,"wall")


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
		t.check(is_equal_approx(c.boost,maxf(Tuning.f("chaos.power_ranked"),Tuning.f("combo.double_power"))),"the larger gain only")
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.has("white_heat")),"a native physical contact")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and marks.get("pressure",-1)==f.get_instance_id(),"one receipt on that actual target")
	await Kit.close(self,m)


func test_water_meets_the_ball_before_the_robe() -> void:
	await fire_answer(ID,ORDER,"water","doused")


func test_time_corrects_the_false_colour_without_another_draw() -> void:
	var m := await lab_match(BOOK[ID],{"seed":fire_seed(ORDER,"fire",true)})
	await lane(m,8.02,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"flying flame"):
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(c.hint!="fire" and not c.fixed,"a deliberately uncertain tell")
		var before: Node = c.actor
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(c.actor==before and c.fixed and c.told.get("time_fixed")=="fire" and p.in_flight(),"the real hue comes through on the same shot")
		var marks: Dictionary = c.told
		t.check(await until(2*HZ,func():return marks.has("white_heat")),"the corrected shot still lands")
	await Kit.close(self,m)


func test_family_comes_from_the_matrix_and_form_filter() -> void:
	var cfg: Dictionary = Tuning.value("lab.prism_fire")
	var family := []
	for row: Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://data/interactions.json")).matrix:
		if row.subject=="fire" and row.payload!="chaos":
			family.append(row.payload)
	t.eq(cfg.generated,family,"no hand omissions or recursive ticket")
	t.eq(cfg.family,["water","earth","air","ice","lightning"],"fire's five neighbours")
	var incomplete := Pairs.table().duplicate(true)
	incomplete["fire+water"].forms = ["nova"]
	t.check("water" not in FirePool.pool(incomplete,"bolt",false,false),"a missing Bolt never changes form")
	t.check("water" in FirePool.pool(incomplete,"nova",false,false),"a valid Nova remains")


func test_tariff_uses_the_maximum_and_tier() -> void:
	for school: String in ["air","lightning","time","fire","life"]:
		var price := FirePool.tariff("fire+"+school,false)
		var base := maxf(float(Grammar.school(school).base_cost),float(Grammar.school("chaos").base_cost))
		var expected := Tuning.f("combo.tier_cost_control") if Grammar.matrix_entry("fire",school).tier=="control" else 1.0
		t.check(is_equal_approx(price.total,base*expected),"rolled total for "+school)
