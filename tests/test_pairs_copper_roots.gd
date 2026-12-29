extends "res://tests/root_floor_kit.gd"
const ID := "copper_roots"
const ORDER := "lightning+nature"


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


func _grow(m: DuelMatch,with_pool: bool) -> Node:
	var f := m.wizard(1).f
	var edge := foot_of(f)+Vector3.BACK*1.98
	if with_pool:
		var pool: Dictionary = pairs_of(m).water_floor.lay(edge,0.41,3.4)
		t.check(not pool.is_empty(),"real wet ground supplied")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if not t.check(await until(HZ,func():return notes.has("routes")),"root search after a real contact"):
		return null
	return c


func test_dry_target_gets_one_grip_without_another_arc() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.16,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _grow(m,false)
	if is_instance_valid(c):
		t.check(c.told.get("rooted",0)==f.get_instance_id() and c.knots.size()==1,"real ankle coil at the strike")
		t.check(c.claimed.size()==1 and not c.told.has("limp"),"no second electrical stun")
		await Kit.steps(self,HZ/2)
		t.check(hits.size()==1,"roots never carry another burn")
	await Kit.close(self,m)


func test_conductor_path_grows_on_exposed_soil() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.09,5.0)
	var c := await _grow(m,true)
	if is_instance_valid(c) and t.check(not c.lines.is_empty(),"the charged pool offers a destination"):
		var q: Dictionary = c.lines[0]
		var before: int = c.quota
		t.check(q.road[0].distance_to(q.to)<=Tuning.f("lightning.chain_range_m"),"bounded reach")
		if t.check(await until(HZ,func():return q.done),"physical growth to the pool"):
			t.check(q.road.size()>3 and q.road.back().distance_to(q.to)<0.18 and before==c.quota,"no extra electricity")
			for i in range(1,q.road.size()):
				t.check(q.road[i-1].distance_to(q.road[i])<0.37,"continuous step")
	await Kit.close(self,m)


func test_cutting_the_line_prevents_arrival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.29,5.0)
	var c := await _grow(m,true)
	if is_instance_valid(c) and t.check(not c.lines.is_empty(),"charged line"):
		var q: Dictionary = c.lines[0]
		if t.check(await until(HZ/3,func():return q.road.size()>2),"live wood segment"):
			var pt: Vector3 = q.road[1]+UP*0.08
			c.blade(pt+Vector3.LEFT,pt+Vector3.RIGHT,0.14)
			t.check(c.told.has("cut") and not c.lines.has(q),"severed root removed")
			await Kit.steps(self,HZ/2)
			t.check(not q.done,"no hidden arrival")
	await Kit.close(self,m)


func test_a_flame_frees_a_gripped_ankle() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.29,5.0)
	var c := await _grow(m,false)
	if is_instance_valid(c) and t.check(not c.knots.is_empty(),"attached grip"):
		var g: Node = c.knots.front()
		c.flame(g.anchor+UP*0.16,0.22)
		t.check(g.burning and g.left<=float(c.cfg.grip_burn_s),"shortened by fire")
	await Kit.close(self,m)


func test_earth_closes_unfired_contacts() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f))
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"unfired root trap"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("earth","bolt",c.trap.at)
		await Kit.steps(self,HZ)
		t.check(notes.has("grounded") and not notes.has("pressure") and not notes.has("ankle"),"no lingering trap")
	await Kit.close(self,m)


func test_only_the_true_attacker_can_trigger_the_coat() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)
