extends "res://tests/conductor_kit.gd"
const ID := "ion_channel"
const ORDER := "light+lightning"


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


func _screen(m: DuelMatch,pos: Vector3) -> void:
	var stop := StaticBody3D.new()
	stop.collision_layer = VoxelPart.LAYER_WORLD
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16,3.46,2.4)
	shape.shape = box
	stop.add_child(shape)
	m.court.add_child(stop)
	stop.global_position = pos+Vector3.UP*1.42


func _line(case_: String) -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var first := m.wizard(2).f
	var other := m.wizard(3).f
	var friend := m.wizard(1).f
	var behind := Vector3(0.71,0.0,4.25)
	if case_ in ["dry","wet","cover"]:
		other.teleport(behind,true)
	elif case_=="ally":
		# Turn with the actual attacker in front of a settled allied seat.
		_arc_stance(friend,behind)
	if case_=="cover":
		_screen(m,Vector3(-0.04,0.0,4.25))
	await Kit.steps(self,17)
	if case_=="ally":
		var lead := first.torso.global_position
		var stand := friend.torso.global_position
		var line := m.wizard(0).f.torso.global_position.direction_to(lead).slide(UP).normalized()
		var beyond := (stand-lead).slide(UP)
		t.check(line.dot(beyond)>0.5 and line.cross(beyond).length()<0.41,"real ally in line behind the enemy")
	if case_ in ["wet","off_axis"]:
		Matter.current.wet_part(other.torso,0.93)
	var one := gravity_hits(m,first,ORDER)
	var two := gravity_hits(m,other,ORDER)
	var team := gravity_hits(m,friend,ORDER)
	var c: Node
	if case_=="ally":
		# cast_pair normally sights seat one while drawing. Here it is an
		# ally, so acquire the nearer hostile torso before and after the draw.
		var ci: CasterInput = m.inputs[0]
		m.casters[0].pool.mana = Tuning.f("mana.max")
		aim_at(m,first.torso.global_position)
		await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(hand: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,hand))
		if ci.charged():
			await Kit.steps(self,1)
			aim_at(m,first.torso.global_position)
			await tap(m.court,ci.wand_hand())
			await Kit.steps(self,1)
			c = pairs_of(m).last
	else:
		c = await cast_pair(m,BOOK[ID],"bolt",first.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,8)
		if case_=="ally":
			print("ION_AXIS strikes=",one.size()," other=",two.size()," ally=",team.size()," notes=",notes.keys())
			t.check(notes.get("charged")==first,"the visible enemy took the charge")
		t.check(one.size()==1 and notes.has("charged"),"a real optical entry conducts")
		t.check(team.is_empty(),"the allied body takes no link")
		if case_ in ["dry","wet"]:
			if t.check(two.size()==1 and notes.has("linked"),"a body behind the entry takes one real link"):
				var h: HitEvent = two[0].h
				t.check(h.get_meta(&"current_link",false) and h.momentum()<one[0].h.momentum(),"the secondary entry has a reduced budget")
				t.check(h.kind=="burn" and two[0].part.fighter==other,"a real burn on that second body")
		else:
			t.check(two.is_empty() and not notes.has("linked"),"the arc cannot seek or ignore stone")
	await Kit.close(self,m)


func test_line_runs_through_a_dry_target() -> void:
	await _line("dry")


func test_a_wet_target_gets_one_reduced_hit() -> void:
	await _line("wet")


func test_a_wet_flanker_cannot_bend_the_ray() -> void:
	await _line("off_axis")


func test_a_second_wall_protects_the_next_body() -> void:
	await _line("cover")


func test_friendly_seat_on_the_axis() -> void:
	await _line("ally")


func test_off_axis_dry_body() -> void:
	await _line("empty")


func test_the_pane_behind_a_paid_entry_pays_once_and_cuts_the_link() -> void:
	var m := await conductors(ID)
	if m==null:
		return
	var first := m.wizard(2).f
	var second := m.wizard(3).f
	second.teleport(Vector3(0.71,0.0,4.25),true)
	await Kit.steps(self,17)
	var ci: CasterInput = m.inputs[3]
	var guard := DuelWard.of_fighter(second)
	var dir := m.wizard(0).f.torso.global_position.direction_to(second.torso.global_position)
	m.wizard(3).face_yaw = atan2(-dir.x,-dir.z)
	if is_instance_valid(ci.cam):
		ci.cam.yaw = m.wizard(3).face_yaw
	var hand := 1-ci.wand_hand()
	ci.press(hand)
	await Kit.steps(self,22)
	var hits := gravity_hits(m,first,ORDER)
	var behind := gravity_hits(m,second,ORDER)
	if t.check(is_instance_valid(guard) and DuelWard.covers(second,dir),"the second opponent raised a real pane facing the shot"):
		var start := guard.strikes.size()
		var c: Node
	if case_=="ally":
		# cast_pair normally sights seat one while drawing. Here it is an
		# ally, so acquire the nearer hostile torso before and after the draw.
		var ci: CasterInput = m.inputs[0]
		m.casters[0].pool.mana = Tuning.f("mana.max")
		aim_at(m,first.torso.global_position)
		await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(hand: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.23,hand))
		if ci.charged():
			await Kit.steps(self,1)
			aim_at(m,first.torso.global_position)
			await tap(m.court,ci.wand_hand())
			await Kit.steps(self,1)
			c = pairs_of(m).last
	else:
		c = await cast_pair(m,BOOK[ID],"bolt",first.torso.global_position,0.23,1)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,8)
			t.check(hits.size()==1 and notes.has("charged") and notes.has("ward"),"the real entry was upstream of the pane")
			t.check(behind.is_empty() and not notes.has("linked"),"the other body escaped")
			t.check(guard.strikes.size()==start+1 and guard.strikes.back().school=="lightning" and guard.strikes.back().cost>0.0,"the secondary lightning paid this Ward exactly once")
	ci.unpress(hand)
	await Kit.close(self,m)
