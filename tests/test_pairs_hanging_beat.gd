extends "res://tests/root_floor_kit.gd"
const ID := "hanging_beat"
const ORDER := "levitation+time"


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


func _beat(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.61,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if task=="fall":
			if t.check(not c.gates.is_empty(),"travelling body"):
				c.felt("gravity",c.gates[0].at,0.17,1.0,c.ev.tip)
				await Kit.steps(self,2*HZ)
				t.check(notes.has("dropped") and hits.is_empty() and not notes.has("recorded"),"a dropped carrier cannot write a replay")
		elif t.check(await until(2*HZ,func():return notes.has("recorded") and not hits.is_empty()),"first tangible thump"):
			var at: Vector3 = notes.recorded
			var old := foot_of(f)
			var q: Dictionary = c.pending[0]
			t.check(absf(float(q.due)-c.age-Tuning.f("combo.time.replay_s"))<0.11,"one fixed delay")
			match task:
				"walk":
					f.teleport(old+Vector3.RIGHT*3.35,true)
				"cancel":
					c.felt("chaos",at,0.31,1.0,c.ev.tip)
					t.check(notes.has("broken") and c.pending.is_empty(),"erase one receipt")
				"cleanup":
					c.retire()
					t.check(c.gates.is_empty() and c.pending.is_empty(),"no orphan")
				"rune":
					f.teleport(old+Vector3.RIGHT*3.35,true)
					var mark: Vector3 = c.gates[0].at
					var rune := RuneTrap.carve(m.court,"earth",Vector3(mark.x,0.0,mark.z),1,1.0,m.wizard(0).f)
					c._link()
					t.check(notes.has("linked") and rune.burst.is_connected(c._rune_burst),"a real waiting rune links to an occupied orb")
					rune.put_out()
				_:
					f.teleport(old,true)
			await Kit.steps(self,2*HZ)
			if task in ["walk","rune"]:
				t.check(notes.get("echo",Vector3.INF)==at and hits.size()==1,"the second beat stays behind")
			elif task=="hold":
				if t.check(notes.has("answered") and hits.size()==2,"one replay on the occupied point"):
					var second: HitEvent = hits[1].h
					t.check(second.has_meta(&"replayed") and second.momentum()<hits[0].h.momentum(),"smaller second receipt")
					t.check(second.momentum()+hits[0].h.momentum()<=cap+0.001,"one budget")
			else:
				t.check(hits.size()==1 and not notes.has("echo"),"no delayed blow")
	await Kit.close(self,m)


func test_waiting_for_the_tick() -> void:
	await _beat("hold")


func test_leave_the_coordinate() -> void:
	await _beat("walk")


func test_chaos_erases_echo() -> void:
	await _beat("cancel")


func test_gravity_drops_carrier() -> void:
	await _beat("fall")


func test_rune_connection() -> void:
	await _beat("rune")


func test_retire_pending() -> void:
	await _beat("cleanup")
