extends "res://tests/lost_kit.gd"
const ID := "lost_blade"
const ORDER := "animation+blades"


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


func test_prefer_and_return_a_real_sword() -> void:
	await use_edge(ID,"charge")


func test_earth_turns_it_into_a_blunt_knock() -> void:
	await use_edge(ID,"blunt")


func test_necromancy_frees_the_weapon_before_flight() -> void:
	await use_edge(ID,"seize")


func test_a_splinter_does_not_earn_a_finish() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.8,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		t.check(c.borrowed==null and not c._can_end(),"a wooden prop cannot finish")
		await Kit.steps(self,HZ*2)
		t.check(hits.size()==1 and marks.has("cut") and not marks.has("qualified"),"only cut by depth")
		if not hits.is_empty():
			t.check(not hits[0].h.can_sever and hits[0].h.has_meta(&"drop_limit"),"cut guard in place")
	await Kit.close(self,m)


func test_a_broken_edge_cannot_finish() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var w := fresh_edge(m)
	var check := preload("res://scripts/duel/pairs/lost_blade.gd")
	t.check(check.sword(w),"steel longsword")
	for i: int in w.vox.size():
		if w.vox[i][4]=="edge":
			w.alive[i] = 0
	t.check(not check.sword(w),"no edge left")
	await Kit.close(self,m)


func test_the_rune_never_finishes_even_with_steel() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.8,5.0)
	var w := fresh_edge(m)
	await Kit.steps(self,HZ/2)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(m.wizard(1).f))
	if windy_paid(c,ID,"rune"):
		t.check(c.keen and c.borrowed==w and not c._can_end(),"no finishing floor traps")
		c.retire()
		t.check(w in Combat.current.loose_weapons and not w.freeze,"retiring the rune frees the blade")
	await Kit.close(self,m)
