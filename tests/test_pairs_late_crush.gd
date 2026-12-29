extends "res://tests/root_floor_kit.gd"
const ID := "late_crush"
const ORDER := "time+gravity"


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


func _well(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("winding") and not hits.is_empty()),"a real body in a paid clock"):
			var id := f.get_instance_id()
			var centre: Vector3 = c.banks[id].q.a
			var where := Vector3(centre.x,0.0,centre.z)
			f.teleport(where+Vector3.BACK*1.24,true)
			await Kit.steps(self,HZ/4)
			if t.check(c.banks.has(id) and not notes.has("collapsed"),"delay before the release"):
				var saved: float = c.banks[id].speed
				t.check(saved>0.0 and saved<=Tuning.f("combo.max_push"),"earned speed")
				match task:
					"centre":
						f.teleport(where,true)
						c.felt("chaos",centre,0.32,1.0,c.ev.tip)
						t.check(notes.has("popped") and c.flying.is_empty(),"no lateral kick at the exact centre")
					"last_step":
						# Move out and pop the clock in the same frame. The
						# previous sample still contains a valid stored bank.
						f.teleport(where+Vector3.RIGHT*3.73,true)
						t.check(c.banks.has(id),"the last clock tick still saw this body")
						c.felt("chaos",centre,0.48,1.0,c.ev.tip)
						t.check(notes.has("popped") and not c.banks.has(id) and c.flying.is_empty() and not notes.has("collapsed"),"release samples actual position again")
					"escape":
						f.teleport(where+Vector3.RIGHT*3.73,true)
					"lift":
						c.felt("levitation",f.torso.global_position,0.45,1.0,c.ev.tip)
						t.check(c.banks.is_empty() and notes.has("freed"),"cancel exactly this rival's load")
					"early":
						c.felt("chaos",centre,0.48,1.0,c.ev.tip)
						t.check(notes.has("popped") and notes.has("collapsed") and notes.collapsed.length()<saved,"smaller early kick")
					"retire":
						c.retire()
						t.check(c.banks.is_empty() and c.flying.is_empty(),"no postponed shove")
				if task=="pull":
					if t.check(await until(2*HZ,func():return notes.has("collapsed")),"clock released"):
						var dv: Vector3 = notes.collapsed
						t.check(dv.z<0.0 and dv.length()<=Tuning.f("combo.max_push")+0.001,"inwards and capped")
						await Kit.steps(self,3)
						t.check(f.torso.linear_velocity.z< -0.05,"real motion toward the clock")
				await Kit.steps(self,2*HZ)
				t.check(not notes.has("collision") and hits.size()==1,"no phantom collision when alone")
				if task in ["retire","lift","escape","centre"]:
					t.check(not notes.has("collapsed"),"nothing stored after leaving")
	await Kit.close(self,m)


func test_earned_pull_toward_the_anchor() -> void:
	await _well("pull")


func test_levitation_frees_the_body() -> void:
	await _well("lift")


func test_leaving_drops_the_load() -> void:
	await _well("escape")


func test_chaos_spends_a_smaller_bank() -> void:
	await _well("early")


func test_retirement_never_pays_a_pending_pull() -> void:
	await _well("retire")


func test_at_the_core_no_fabricated_direction() -> void:
	await _well("centre")


func test_final_step_out_before_a_chaos_pop() -> void:
	await _well("last_step")
