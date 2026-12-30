extends "res://tests/root_floor_kit.gd"
const ID := "stride_fold"
const ORDER := "sound+space"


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


func _step_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("step_to") and not hits.is_empty()),"a real front announces a fixed landing"):
			var a: Vector3 = notes.step_at
			var b: Vector3 = notes.step_to
			var axis := f.torso.global_basis.z
			t.check(is_equal_approx((b-a).slide(Vector3.UP).length(),Tuning.f("combo.displace.m")) and b.x>a.x,"the sound front sets the displacement")
			t.check(hits.size()==1 and hits[0].h.school=="sound" and not notes.has("folded"),"one concussion before the fold")
			match case_:
				"wall","mid":
					var box := BoxShape3D.new()
					box.size = Vector3(0.21,2.72,2.56)
					var p := b if case_=="wall" else a.lerp(b,0.5)
					Breakable.make(m.court,"ac_column","stone",p,0.0,box,Vector3.UP*1.36,[],{},false,1.0)
				"move":
					f.teleport(a+Vector3.FORWARD*1.95,true)
				"wind":
					c.gust(a+Vector3.UP*0.23,0.35)
				"arcane":
					c.arcane(b+Vector3.UP*0.23,0.37)
			if case_=="pass":
				if t.check(await until(HZ/2,func():return notes.has("folded")),"the real enemy enters the fold"):
					t.check((foot_of(f)-b).slide(Vector3.UP).length()<0.31 and axis.dot(f.torso.global_basis.z)>0.84 and f.state=="stand","same heading and standing pose at the second footprint")
			else:
				await Kit.steps(self,HZ/2)
				t.check(notes.has({"wall":"blocked_step","mid":"blocked_step","move":"escaped","arcane":"sealed","wind":"broken"}[case_]),"the specific landing check rejected the route")
				t.check(not notes.has("folded") and (foot_of(f)-b).slide(Vector3.UP).length()>0.89,"blocked bodies never snap through a wall")
			t.eq(hits.size(),1,"the fold itself makes no second wound")
	await Kit.close(self,m)


func test_keep_heading_and_real_landing() -> void:
	await _step_case("pass")


func test_wall_at_landing() -> void:
	await _step_case("wall")


func test_wall_between_the_footprints() -> void:
	await _step_case("mid")


func test_sidestepping_the_fold() -> void:
	await _step_case("move")


func test_air_at_the_entry() -> void:
	await _step_case("wind")


func test_arcane_at_the_landing() -> void:
	await _step_case("arcane")
