extends "res://tests/root_floor_kit.gd"
const ID := "iron_exit"
const ORDER := "metal+space"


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


func _post(m: DuelMatch,at: Vector3,width: float) -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(width,2.39,0.38)
	return Breakable.make(m.court,"ac_column","iron",at,0.0,box,Vector3.UP*1.195,[],{},false,2.0)


func _route_case(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.26,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces(["lorica"])
	var start := foot_of(f)
	var post := _post(m,start+Vector3.FORWARD*3.52,1.98)
	var small := _post(m,start+Vector3.BACK*2.52,0.79)
	await Kit.steps(self,6)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("mouth") and not hits.is_empty()),"a real metal contact reserves a visible exit"):
			var at: Vector3 = notes.mouth
			t.check(notes.anchor==post and at.z<start.z-1.3 and small.global_position.distance_to(start)<post.global_position.distance_to(start),"a larger plate beats a nearer one")
			t.check(hits.size()==1 and hits[0].h.school=="metal" and not notes.has("pass"),"the slug strikes before the crossing")
			match case_:
				"arcane":
					c.arcane(at+Vector3.UP*0.67,0.44)
				"spark":
					c.spark(at+Vector3.UP*0.67,0.44)
				"break":
					post.queue_free()
				"step":
					f.teleport(start+Vector3.LEFT*1.92,true)
				"close":
					c.retire()
			if case_!="pass":
				await Kit.steps(self,HZ)
				t.check(hits.size()==1 and not notes.has("pass") and not notes.has("crash"),"no silent reroute after a counter")
				if case_!="close":
					t.check(notes.has({"arcane":"sealed","spark":"sealed","step":"escaped","break":"lost_iron"}[case_]),"the specific route was released")
			elif t.check(await until(HZ,func():return notes.has("pass")),"the enemy rig passes once"):
				t.check((foot_of(f)-at).slide(Vector3.UP).length()<0.34,"a real body at the announced threshold")
				if t.check(await until(HZ,func():return notes.has("crash") and hits.size()==2),"second wound requires reaching the actual face"):
					t.check(notes.crash.fighter==f and hits[1].h.school=="metal" and hits[1].h.velocity.z>0.0,"iron kicks back at the limb which hit it")
					await Kit.steps(self,HZ/2)
					t.eq(hits.size(),2,"no repeating wall pain")
	await Kit.close(self,m)


func test_heaviest_clear_iron_then_real_collision() -> void:
	await _route_case("pass")


func test_arcane_at_the_reserved_exit() -> void:
	await _route_case("arcane")


func test_lightning_at_the_reserved_exit() -> void:
	await _route_case("spark")


func test_no_switch_to_the_next_plate_when_the_first_breaks() -> void:
	await _route_case("break")


func test_walk_out_of_the_first_footprint() -> void:
	await _route_case("step")


func test_retirement_cancels_the_crossing() -> void:
	await _route_case("close")
