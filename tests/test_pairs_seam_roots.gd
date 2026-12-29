extends "res://tests/root_floor_kit.gd"
const ID := "seam_roots"
const ORDER := "earth+nature"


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


func test_wind_bends_the_actual_heavy_bolt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.3,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"physical stone"):
		var p: SolidPieces.Piece = c.thrown[0]
		var before := p.vel
		c.gust(p.pos,0.87)
		t.check(c.told.has("deflected") and not before.is_equal_approx(p.vel),"the trajectory really changed")
		var shifted := p.vel
		c.gust(p.pos,0.87)
		t.check(shifted.is_equal_approx(p.vel),"no repeated push from the same gust")
	await Kit.close(self,m)


func test_old_cracks_extend_only_intersecting_routes() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.2,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var at: Vector3 = c.feet_point()
		var d: Vector3 = c.flat_aim()
		var cross: Vector3 = d.cross(UP)
		c.old_marks = [{"a":at-cross,"b":at+cross,"d":cross}]
		t.check(c._old(at,d),"a crossing split can conduct")
		t.check(not c._old(at,cross) and not c._old(at+d*2.0,d),"parallel and distant routes cannot extend")
	await Kit.close(self,m)


func test_real_root_grip_burns_free() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.67,5.0)
	var f := m.wizard(1).f
	var at := f.torso.global_position
	at.y = 0.0
	var c := await cast_pair(m,BOOK[ID],"rune",at)
	if windy_paid(c,ID,"rune"):
		var marks: Dictionary = c.told
		if t.check(await until(2*HZ,func():return marks.has("ankles")),"the crack reaches actual shins"):
			var g: Node = marks.ankles
			t.check(g.f==f and not g.done,"an attached grip")
			pairs_of(m).touch("fire","burn",g.anchor)
			t.check(marks.has("burnt") and (g.done or g.burning),"the grip burns")
			t.check(await until(HZ,func():return not is_instance_valid(g) or g.done),"the rival is free")
	await Kit.close(self,m)
