extends "res://tests/root_floor_kit.gd"
const ID := "slow_chute"
const ORDER := "time+space"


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


func _floor_case(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("sinking") and not hits.is_empty()),"floor mouth under a slowed rival"):
			var q: Dictionary = c.mouths[f.get_instance_id()]
			var high := f.torso.global_position.y
			var where := foot_of(f)
			t.check(c.clockwork.speed(f)<1.0 and not notes.has("passed"),"a visible escape window")
			t.check(not c.consume_clock_seal(f,q.duplicate()),"never consume an unowned seal")
			match task:
				"jump":
					f.jump_t = 0.23
					for p: VoxelPart in f.parts:
						if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
							p.apply_central_impulse(UP*3.37*p.mass)
				"leave":
					f.teleport(where+Vector3.RIGHT*2.14,true)
				"arcane":
					c.arcane(q.at+UP*0.21,0.35)
					t.check(notes.has("sealed") and not c.pockets.is_empty(),"only the door closes")
				"chaos":
					c.felt("chaos",c.pockets[0].a,0.27,1.0,c.ev.tip)
					t.check(notes.has("popped") and c.pockets.is_empty(),"the clock is gone")
				"retire":
					c.retire()
					t.check(c.mouths.is_empty() and c.falls.is_empty(),"no stale passage")
			if task=="fall":
				t.check(await until(2*HZ,func():return notes.has("passed")),"a paid drop without a second control claim")
				t.check(f.torso.global_position.y>high+0.65 and foot_of(f).distance_to(where)<1.31,"the same lane, well above the floor")
				t.check(await until(2*HZ,func():return notes.has("landing") and hits.size()>1),"a physical landing")
				var paid := 0.0
				for row_: Dictionary in hits:
					paid += row_.h.momentum()
				t.check(hits.size()==2 and paid<=cap+0.001 and q.spent,"one entry plus one landing within budget")
			else:
				await Kit.steps(self,2*HZ)
				t.check(not notes.has("passed") and hits.size()==1,"cancelled door, one original hit")
	await Kit.close(self,m)


func test_drop_vertical_only() -> void:
	await _floor_case("fall")


func test_jump_out() -> void:
	await _floor_case("jump")


func test_walk_out() -> void:
	await _floor_case("leave")


func test_arcane_seals_only_exit() -> void:
	await _floor_case("arcane")


func test_chaos_pops_the_clock() -> void:
	await _floor_case("chaos")


func test_retire_releases_pending_door() -> void:
	await _floor_case("retire")
