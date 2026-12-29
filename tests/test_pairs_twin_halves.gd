extends "res://tests/twin_kit.gd"
const ID := "twin_halves"
const ORDER := "blades+animation"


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
	await terrain_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_strip(ID,ORDER)


func test_real_wood_occupies_two_places_and_bites() -> void:
	await split_wood(ID,"bite")


func test_one_half_can_turn_against_its_owner() -> void:
	await split_wood(ID,"turn")


func test_retirement_releases_the_children() -> void:
	await split_wood(ID,"stop")


func test_edge_and_strip_share_one_hand() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var budget: float = c.budget
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(marks.has("cut") and not marks.has("split"),"a robe cannot spawn fighters")
		var used := 0.0
		for item: Dictionary in hits:
			used += item.h.mass_kg*item.h.velocity.length()
		t.check(used>0.0 and used<=budget+0.01,"total impulse stays under budget")
		t.check(hits.size()<=2 and (hits.size()==1 or marks.has("cut_strip")),"only a real torn strip can lash")
	await Kit.close(self,m)


func test_earth_blunts_the_live_crescent_only_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,10.4,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"live crescent"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel.length()
		for i in 2:
			c.felt("earth",p.pos,0.6,2.0,c.ev.tip)
		t.check(p.has_meta(&"blunted") and is_equal_approx(p.vel.length(),before*float(c.cfg.blunt_k)),"one deflection")
	await Kit.close(self,m)


func test_a_block_of_stone_never_wakes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.2,5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.45)
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.64,1.2,0.63)
	var b := Breakable.make(m.court,"ac_low_wall","stone",at,0.0,shape,UP*0.6,[],{},false,0.31)
	b.has_chunk_model = false
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",at+UP*0.65)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(marks.has("shattered") and not marks.has("woke"),"stone shatters the crescent")
	await Kit.close(self,m)
