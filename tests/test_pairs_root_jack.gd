extends "res://tests/root_floor_kit.gd"
const ID := "root_jack"
const ORDER := "nature+earth"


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
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func test_fire_burns_the_hidden_rune() -> void:
	await root_counter(ID,"fire","sprung")


func test_a_paid_hit_in_a_moving_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(await until(HZ*3,func():return marks.has("paid_off")),"the moving creature received physical recoil")
	await shut(d)


func test_a_single_budget_and_healthy_survivor() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.7,5.0)
	var f := m.wizard(1).f
	var amount := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var budget: float = c.budget
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		var given := 0.0
		for row: Dictionary in amount:
			given += row.h.momentum()
			t.check(not row.h.can_sever,"neither body nor payoff can sever")
		t.check(not amount.is_empty() and given<=budget+0.001 and marks.has("paid_off"),"one contact budget")
		t.check(f.alive and f.blood>50.0,"a healthy rival can answer")
	await Kit.close(self,m)


func test_fire_stops_the_line_before_it_arrives() -> void:
	await root_answer(ID,ORDER,false)


func test_blades_cut_the_line_before_it_arrives() -> void:
	await root_answer(ID,ORDER,true)


func test_slab_is_real_and_air_displaces_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.61,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ,func():return marks.has("slab")),"a raised floor piece"):
			var slab: Breakable.Piece = marks.slab
			t.check(slab.freeze and slab.collision_layer==Breakable.LAYER_RUBBLE,"it is physical low cover")
			t.check(c.rocks.size()<=Tuning.i("combo.upheaval.slabs"),"bounded by the drawing")
			c.gust(slab.global_position,0.8)
			t.check(not slab.freeze and slab not in c.rocks and marks.has("swept"),"the real body separated from its hinge")
	await Kit.close(self,m)
