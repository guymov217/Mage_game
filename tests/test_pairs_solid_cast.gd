extends "res://tests/rock_lottery_kit.gd"
const ID := "solid_cast"
const ORDER := "chaos+earth"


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
	await rock_offer(ORDER,"rune")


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
		t.check(is_equal_approx(c.boost,maxf(Tuning.f("chaos.power"),Tuning.f("combo.double_power"))),"the larger gain only")
		var marks: Dictionary = c.told
		t.check(await until(HZ*2,func():return marks.has("shins")),"a native physical contact")
		await Kit.steps(self,HZ)
		t.check(hits.size()==1 and marks.get("pressure",-1)==f.get_instance_id(),"one receipt on that actual target")
	await Kit.close(self,m)


func test_time_removes_the_moving_body() -> void:
	var m := await lab_match(BOOK[ID],{"seed":rock_seed(ORDER,"earth")})
	await lane(m,8.07,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a moving rock"):
		var p: SolidPieces.Piece = c.thrown[0]
		var marks: Dictionary = c.told
		t.check(p.school=="chaos","a chaos body in flight")
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(not p.in_flight() and marks.has("rewound"),"rewind reached the real body")
		await Kit.steps(self,HZ*2)
		t.check(not marks.has("pressure") and not marks.has("residue"),"no delayed hit after rewind")
	await Kit.close(self,m)


func test_air_scatters_debris_after_a_landing() -> void:
	await settle_grain(ID,ORDER,"earth","stone_chunk")


func test_the_paid_aim_line_does_not_bend_to_a_gust() -> void:
	var m := await lab_match(BOOK[ID],{"seed":rock_seed(ORDER,"earth")})
	await lane(m,8.07,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"a moving body"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		c.gust(p.pos,0.78)
		t.check(p.in_flight() and p.vel.is_equal_approx(before),"gust acts only after the impact")
	await Kit.close(self,m)


func test_an_eligible_block_is_needed_to_draw_animation() -> void:
	var bare := RockPool.pool(Pairs.table(),"bolt",true,false)
	var stone := RockPool.pool(Pairs.table(),"bolt",true,true)
	t.check("animation" in stone and "animation" not in bare,"real prop required")
	t.eq(Tuning.arr("combo.chaos.earth_pool"),["earth","ice","metal","telekinesis","arcane","size","animation","necromancy","water","blades"],"the ordered candidates")
	for id: String in stone:
		t.check(id not in ["gravity","space","alchemy","levitation","lightning","light","sound","chaos"],"no arcs, portals or recursion")
