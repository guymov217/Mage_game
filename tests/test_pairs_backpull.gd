extends "res://tests/root_floor_kit.gd"
const ID := "backpull"
const ORDER := "arcane+time"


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


func _anchor(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.72,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not hits.is_empty() and notes.has("anchor")),"a paid violet anchor"):
			var at: Vector3 = notes.anchor
			var foot := Vector3(at.x,0.0,at.z)
			f.teleport(foot+Vector3.BACK*1.56,true)
			await Kit.steps(self,HZ/4)
			t.check(not notes.has("yanked"),"time to react")
			match task:
				"chaos":
					c.felt("chaos",at,0.23,1.0,c.ev.tip)
					t.check(notes.has("scrambled"),"Chaos removes the anchor")
				"space","hold":
					c.felt("space",at,0.21,1.0,c.ev.tip)
					t.check(notes.has("unbound"),"the pull is now a local pulse")
					if task=="hold":
						f.teleport(foot,true)
				"retire":
					c.retire()
					t.check(c.pulling.is_empty() and c.seals.is_empty(),"no residual anchor")
				"range":
					f.teleport(foot+Vector3.FORWARD*7.1,true)
			if task=="pull":
				if t.check(await until(HZ,func():return notes.has("yanked")),"the clock releases its pull"):
					t.check(notes.yanked.z<0.0 and notes.yanked.length()<=Tuning.f("combo.max_push"),"towards the old impact")
					t.check(foot_of(f).distance_to(foot)>0.93,"physical travel, never a warp")
					await Kit.steps(self,3)
					t.check(f.torso.linear_velocity.z< -0.1,"the pulled rig moves")
			await Kit.steps(self,2*HZ)
			if task!="pull":
				t.check(not notes.has("yanked"),"no reverse impulse")
			if task in ["space","hold"]:
				t.check(notes.has("forward"),"unbound replay")
				t.eq(hits.size(),2 if task=="hold" else 1,"only occupancy earns the local hit")
			elif task!="pull":
				t.eq(hits.size(),1,"only the initial wound")
	await Kit.close(self,m)


func test_return_is_a_physical_impulse() -> void:
	await _anchor("pull")


func test_chaos_cuts_the_link() -> void:
	await _anchor("chaos")


func test_space_replays_an_empty_point() -> void:
	await _anchor("space")


func test_space_replays_on_an_occupied_point() -> void:
	await _anchor("hold")


func test_link_has_a_limit() -> void:
	await _anchor("range")


func test_retirement_erases_the_anchor() -> void:
	await _anchor("retire")
