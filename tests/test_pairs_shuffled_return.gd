extends "res://tests/root_floor_kit.gd"
const ID := "shuffled_return"
const ORDER := "illusion+time"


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


func _shuffle(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.1,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("shuffled") and not hits.is_empty()),"one registered contact"):
			var q: Dictionary = c.records[0]
			t.check(q.places.size()==4 and q.pick>0 and q.pick<4,"one of the other three lanes")
			var old := int(q.pick)
			var at: Vector3 = q.places[old]
			t.check(at.distance_to(q.original)>0.23,"displaced follow-up")
			if task=="chaos":
				c.felt("chaos",at,0.17,1.0,q.original)
				var chosen := int(q.pick)
				c.felt("chaos",at,0.17,1.0,q.original)
				t.check(chosen!=old and chosen>0 and q.pick==chosen,"one real reroll")
			elif task=="warning":
				await until(HZ,func():return float(q.due)-c.age<float(c.cfg.tell_s)*0.84)
				c.felt("chaos",at,0.17,1.0,q.original)
				t.eq(q.pick,old,"the final gold tell is binding")
			elif task=="light":
				c.felt("light",at,0.17,1.0,q.original)
				t.check(c.opened and c.records.size()==1,"remove decoys without cancelling the live site")
			elif task=="leave":
				f.teleport(foot_of(f)+Vector3.BACK*3.15,true)
			elif task=="retire":
				c.retire()
			else:
				# Put the body in the new lane. The pulse still tests
				# real reach and Ward at its deadline.
				f.teleport(Vector3(at.x,0.0,at.z),true)
			await Kit.steps(self,HZ*2)
			if task=="retire":
				t.check(not notes.has("returned_at") and hits.size()==1,"no replay after retirement")
			else:
				t.eq(notes.get("returned_at"),q.places[q.pick],"only the announced place fires")
				if task=="leave":
					t.eq(hits.size(),1,"moving away is safe")
				elif task=="stand":
					t.check(hits.size()==2 and hits[1].h.get_meta(&"replay_at",Vector3.INF)==at,"one second impact on the new lane")
				t.check(hits.size()<=2,"at most one original and one replay")
	await Kit.close(self,m)


func test_a_body_at_the_announced_place_is_hit_once() -> void:
	await _shuffle("stand")


func test_escape_breaks_the_second_hit() -> void:
	await _shuffle("leave")


func test_light_exposes_a_pending_record() -> void:
	await _shuffle("light")


func test_chaos_rerolls_only_once() -> void:
	await _shuffle("chaos")


func test_the_gold_warning_cannot_move() -> void:
	await _shuffle("warning")


func test_retirement_removes_pending_replays() -> void:
	await _shuffle("retire")
