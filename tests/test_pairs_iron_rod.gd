extends "res://tests/root_floor_kit.gd"
const ID := "iron_rod"
const ORDER := "metal+lightning"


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


func _rod(m: DuelMatch) -> Node:
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,4)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var marks: Dictionary = c.told
	if t.check(await until(HZ*2,func():return marks.has("rod")),"slug was actually lodged"):
		return c
	return null


func test_lodged_steel_draws_one_nearby_arc_and_then_falls() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.91,5.0)
	var f := m.wizard(1).f
	var c := await _rod(m)
	if is_instance_valid(c):
		var q: Dictionary = c.changes.values()[0]
		var load_before: float = q.p.mass
		var shot: SolidPieces.Piece = q.piece
		var notes: Dictionary = c.told
		var point: Vector3 = q.at+Vector3.UP*1.18
		var hits := gravity_hits(m,f,ORDER)
		t.check(shot in m.court.solid.lodged_on(f) and shot.part==q.p,"one actual metal attachment")
		pairs_of(m).touch("lightning","bolt",point)
		pairs_of(m).touch("lightning","bolt",point)
		t.check(notes.has("discharged") and c.changes.is_empty() and shot.state!=SolidPieces.LODGED,"single discharge and release")
		t.check(is_equal_approx(load_before-q.p.mass,q.weight),"one load refunded")
		await Kit.steps(self,4)
		t.check(hits.size()==1 and hits.front().part==q.p,"one local burn")
	await Kit.close(self,m)


func test_earth_grounds_a_worn_rod() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.91,5.0)
	var c := await _rod(m)
	if is_instance_valid(c):
		var q: Dictionary = c.changes.values()[0]
		pairs_of(m).touch("earth","bolt",q.at)
		pairs_of(m).touch("lightning","bolt",q.at+Vector3.UP*1.22)
		t.check(c.told.has("grounded") and not q.charged and not c.told.has("discharged"),"grounded before the next arc")
	await Kit.close(self,m)


func test_arcs_beyond_the_link_range_are_not_stolen() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.91,5.0)
	var c := await _rod(m)
	if is_instance_valid(c):
		var q: Dictionary = c.changes.values()[0]
		var point: Vector3 = q.at+Vector3.UP*(Tuning.f("lightning.chain_range_m")+0.3)
		pairs_of(m).touch("lightning","bolt",point)
		t.check(c._attached(q) and not c.told.has("discharged"),"range is finite")
	await Kit.close(self,m)


func test_a_flying_slug_can_be_deflected() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.17,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"physical slug"):
		var p: SolidPieces.Piece = c.thrown.front()
		var axis := p.vel.normalized()
		c.spark(p.pos,0.28)
		t.check(c.told.has("bent") and axis.dot(p.vel.normalized())<0.77,"lightning bends free steel")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"no guaranteed homing impact")
	await Kit.close(self,m)


func test_taking_off_the_rod_does_not_leave_the_part_heavy() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.91,5.0)
	var c := await _rod(m)
	if is_instance_valid(c):
		var q: Dictionary = c.changes.values()[0]
		var before: float = q.p.mass
		c.retire()
		c.retire()
		t.check(is_equal_approx(before-q.p.mass,q.weight) and c.changes.is_empty(),"cleanup once")
	await Kit.close(self,m)


func test_the_charge_respects_sender_identity() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
