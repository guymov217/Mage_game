extends "res://tests/lost_kit.gd"
const ID := "still_life"
const ORDER := "illusion+animation"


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


func _ambush(m: DuelMatch) -> Node:
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var marks: Dictionary = c.told
	if t.check(await until(HZ,func():return marks.has("hidden")),"a real hit claims a visible loose stool"):
		return c
	return null


func test_a_masked_prop_keeps_its_shape_and_collider() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.39,5.0)
	var c := await _ambush(m)
	if is_instance_valid(c):
		var b: Node3D = c.chair.body
		var start := b.global_position
		var layer: int = b.collision_layer
		await Kit.steps(self,5)
		t.check(b.global_position.is_equal_approx(start) and b.collision_layer==layer and layer!=0,"real furniture, motionless during arming")
		t.check(c.perch.get_meta(&"raised_by",0)==c.source.get_instance_id() and b.get_meta(&"ord_woken_prop")==c,"one summon reservation")
		t.check(c.fooled.size()<=3 and c.dart==null,"no invisible early attack")
	await Kit.close(self,m)


func test_light_marks_the_still_prop_without_firing_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.03,5.0)
	var c := await _ambush(m)
	if is_instance_valid(c):
		var pt: Vector3 = c.chair.at
		c.lit_segment(pt+Vector3.UP*0.14,pt,0.12,null)
		t.check(c.exposed and c.told.has("unmasked") and c.fooled.is_empty() and c._real(),"the real stool is exposed")
		t.check(c.dart==null and c.spring.is_empty(),"no forced activation")
	await Kit.close(self,m)


func test_necromancy_releases_the_claim_before_the_spring() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.38,5.0)
	var c := await _ambush(m)
	if is_instance_valid(c):
		var b: Node = c.chair.body
		var at: Vector3 = c.chair.at
		var notes: Dictionary = c.told
		c.felt("necromancy",at,0.25,1.0,at)
		t.check(c.chair.is_empty() and not b.has_meta(&"ord_woken_prop") and not b.is_queued_for_deletion(),"stock remains in place")
		await Kit.steps(self,HZ)
		t.check(notes.has("seized") and not notes.has("leap"),"no late launch by the old owner")
	await Kit.close(self,m)


func test_a_real_step_launches_only_one_bounded_sweep() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await _ambush(m)
	if is_instance_valid(c):
		var marks: Dictionary = c.told
		var at: Vector3 = c.chair.at
		var before: float = c.budget
		f.teleport(Vector3(at.x,0.0,at.z)+Vector3.FORWARD*0.96,true)
		if t.check(await until(HZ,func():return marks.has("leap")),"approach triggered a real moving prop"):
			t.check(c.dart!=null and c.chair.is_empty() and c.perch==null,"one physical body, slot released")
			await Kit.steps(self,HZ/2)
			var total := 0.0
			for q: Dictionary in hits:
				total += q.h.momentum()
			t.check(hits.size()<=2 and total<=before+0.01 and marks.has("scrape"),"primary and ambush share a limited budget")
	await Kit.close(self,m)


func test_walking_out_of_reach_does_not_fire_the_stool() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var c := await _ambush(m)
	if is_instance_valid(c):
		var b: Node = c.chair.body
		var marks: Dictionary = c.told
		var at: Vector3 = c.chair.at
		f.teleport(Vector3(at.x,0.0,at.z)+Vector3.FORWARD*3.45,true)
		await Kit.steps(self,ceili(HZ*Tuning.f("combo.illusion_animation.s"))+7)
		t.check(not marks.has("leap") and not b.has_meta(&"ord_woken_prop"),"no remote attack or stale claim")
	await Kit.close(self,m)


func test_a_destroyed_prop_cannot_be_animated() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.29,5.0)
	var c := await _ambush(m)
	if is_instance_valid(c):
		var b: Node = c.chair.body
		var marks: Dictionary = c.told
		if b is Breakable:
			b.away()
		else:
			b.queue_free()
		await Kit.steps(self,HZ)
		t.check(not marks.has("leap") and not marks.has("ambush"),"no phantom object on deletion")
	await Kit.close(self,m)
