extends "res://tests/root_floor_kit.gd"
const ID := "ash_newt"
const ORDER := "beasts+fire"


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



func _run_case(case_: String) -> void:
	var m := await duel()
	await lane(m,9.31,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.pets.size()==1,"one real occupied summon slot"):
		var notes: Dictionary = c.told
		var pet: Variant = c.pets.front()
		var kg := float(pet.mass_kg)
		var width := float(pet.hull.shape.size.x)
		var hp := float(pet.hp)
		t.check(pet.get_meta(&"raised_by")==m.wizard(0).f.get_instance_id(),"the caster owns the lizard")
		if t.check(await until(HZ,func():return notes.has("smaller") and notes.has("trail")),"a physical path spent health and paper"):
			t.check(pet.path>0.0 and pet.hp<hp and pet.mass_kg<kg and pet.hull.shape.size.x<width,"health, mass and hull shrink together")
			var at: Vector3 = pet.global_position+pet.hull.position
			match case_:
				"water":
					c.water(at,0.73)
					t.check(notes.has("doused") and c.pets.is_empty(),"water extinguishes the actual animal")
					await Kit.steps(self,HZ)
					t.check(hits.is_empty(),"no delayed bite")
				"turn":
					var was: Vector3 = pet.face
					c.felt("psychic",at,0.46,1.0,c.ev.tip)
					t.check(pet.fleeing and was.dot(pet.face)<0.0,"the paper animal actually turns")
					await Kit.steps(self,HZ)
					t.check(hits.is_empty(),"no redirected friendly bite")
				"trail":
					var foot: Vector3 = c.scraps.front().at
					c.water(foot+UP*0.085,0.28)
					t.check(notes.has("damped") and not c.scraps.any(func(q):return q.at==foot),"a break in the live fuse")
				"lost":
					pet.set_meta(&"raised_by",f.get_instance_id())
					await Kit.steps(self,3)
					t.check(notes.has("lost") and hits.is_empty(),"ownership change cannot fire a stored bite")
				_:
					t.check(await until(2*HZ,func():return not hits.is_empty()),"long range still permits a real weaker bite")
					t.check(notes.has("bite") and notes.has("pressure") and hits.size()==1,"one actual mouth, one hit")
	await Kit.close(self,m)


func test_distance_reduces_mass_health_and_size() -> void:
	await _run_case("length")


func test_water_stops_a_live_runner() -> void:
	await _run_case("water")


func test_reversal_turns_the_body_around() -> void:
	await _run_case("turn")


func test_wash_a_crossing_in_the_fuse() -> void:
	await _run_case("trail")


func test_no_bite_after_lost_ownership() -> void:
	await _run_case("lost")


func test_nova_does_not_evict_a_live_summon() -> void:
	var m := await duel()
	await lane(m,6.12,5.0)
	var owned := Node3D.new()
	m.court.add_child(owned)
	owned.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"nova"):
		t.check(c.pets.size()==1 and owned.is_inside_tree() and not owned.is_queued_for_deletion(),"one available slot, one new lizard")
	await Kit.close(self,m)


func test_a_lost_shoulder_pet_cannot_wait_for_a_later_imbue_return() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.12,5.0)
	var rival := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",rival.torso.global_position,0.16,1)
	if windy_paid(c,ID,"imbue") and t.check(c.pets.size()==1 and c.coat>0.0,"a paid live coat and occupied shoulder"):
		var pet: Variant = c.pets.front()
		var notes: Dictionary = c.told
		t.check(pet.waiting and pet.get_meta(&"raised_by")==m.wizard(0).f.get_instance_id(),"the waiting creature has a real owner")
		pet.set_meta(&"raised_by",rival.get_instance_id())
		await Kit.steps(self,4)
		t.check(notes.has("lost") and (not is_instance_valid(c) or (c.coat<=0.0 and c.pets.is_empty())),"the lease is surrendered immediately")
		t.check(not notes.has("bite") and not notes.has("burned"),"no transferred attack")
	await Kit.close(self,m)
