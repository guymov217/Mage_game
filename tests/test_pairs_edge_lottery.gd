extends "res://tests/edge_lottery_kit.gd"
const ID := "edge_lottery"
const ORDER := "blades+chaos"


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
	await blade_offer(ORDER,"wall")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func test_seed_stability_weight_and_all_outcomes() -> void:
	audit_blade(ORDER)


func test_the_ten_wound_reactions() -> void:
	t.eq(Tuning.arr("combo.chaos.wound_pool"),["fire","ice","water","blood","life","necromancy","lightning","nature","time","alchemy"],"the ten wound verbs in the rule")
	t.check("blades" not in BladePool.pool(Pairs.table(),"bolt",false,false),"no second lottery or accidental double")


func test_stone_turns_a_physical_crescent() -> void:
	await blade_counter(ID,ORDER,"fire","blunted")


func test_a_dim_hint_can_be_fixed_by_time() -> void:
	var m := await lab_match(BOOK[ID],{"seed":blade_seed(ORDER,"fire",true)})
	await lane(m,8.1,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.thrown.is_empty(),"visible carrier"):
		paid_blade(c,ORDER)
		var p: SolidPieces.Piece = c.thrown[0]
		t.check(not c.fixed and c.hint!="fire","misleading opening hue")
		pairs_of(m).touch("time","bolt",p.pos)
		t.check(c.fixed and c.told.get("time_fixed")=="fire" and p.in_flight(),"same crescent, true hue")
	await Kit.close(self,m)


func test_the_rim_moves_with_the_struck_limb() -> void:
	var m := await lab_match(BOOK[ID],{"seed":blade_seed(ORDER,"fire")})
	await lane(m,6.7,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("rim")),"a real wounded rim"):
			var p: VoxelPart = notes.rim
			t.check(hits.any(func(row):return row.part==p and row.h.kind=="cut"),"the same part actually took the cut")
			var pin: Variant = c.rims[p.get_instance_id()].pin
			var before: Vector3 = pin.at()
			f.teleport(f.torso.global_position+Vector3.FORWARD*1.4,true)
			await Kit.steps(self,3)
			t.check(pin.holds() and pin.at().distance_to(before)>0.75 and notes.edge_colour=="fire","rim moved with the wound")
	await Kit.close(self,m)


func test_missing_native_form_cannot_appear_in_a_roll() -> void:
	var table := Pairs.table().duplicate(true)
	table["blades+fire"].forms = ["burst"]
	t.check("fire" not in BladePool.pool(table,"bolt",false,false),"no missing Bolt actor")
	t.check("fire" in BladePool.pool(table,"burst",false,false),"native Burst still usable")
