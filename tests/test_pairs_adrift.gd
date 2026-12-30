extends "res://tests/root_floor_kit.gd"
const ID := "adrift"
const ORDER := "arcane+levitation"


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


func _glide_trial(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,5.26,5.0)
	var f := m.wizard(1).f
	var start := foot_of(f)
	var normal_gravity := f.torso.gravity_scale
	var post: Breakable
	if case_ in ["wall","removed"]:
		var box := BoxShape3D.new()
		box.size = Vector3(0.34,2.94,2.47)
		post = Breakable.make(m.court,"ac_column","stone",start+Vector3.RIGHT*1.91,0.0,box,Vector3.UP*1.47,[],{},false,3.0)
		await Kit.steps(self,4)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("drift") and not hits.is_empty()),"a real paid hit starts the drift"):
			t.check(hits.size()==1 and hits[0].h.school=="arcane" and not notes.has("slam"),"contact is not a collision with scenery")
			match case_:
				"removed":
					post.queue_free()
				"space","gravity":
					c.felt(case_,f.torso.global_position,0.57,1.0,c.ev.tip)
				"close":
					c.retire()
			if case_=="wall":
				if t.check(await until(2*HZ,func():return notes.has("stopped") and hits.size()==2),"the solver found an actual contact"):
					t.check(notes.slam.fighter==f and hits[1].h.velocity.x<0.0,"the wall gives one counter-impulse to the touching limb")
			else:
				await Kit.steps(self,2*HZ)
				t.check(hits.size()==1 and not notes.has("slam"),"the open glide cannot invent a wall")
				if case_ in ["space","gravity"]:
					t.check(notes.has("swallowed" if case_=="space" else "dropped"),"the actual control was released")
				elif case_!="close":
					t.check(notes.has("settled") and float(notes.get("travel",0.0))>0.66 and float(notes.travel)<=Tuning.f("levitation.max_drift_m")+0.09,"paid motion is real and bounded")
			t.eq(f.torso.gravity_scale,normal_gravity,"the ordinary gravity setting was untouched")
	await Kit.close(self,m)


func test_bounded_drift_in_an_open_lane() -> void:
	await _glide_trial("lane")


func test_real_wall_converts_speed_to_one_slam() -> void:
	await _glide_trial("wall")


func test_remove_cover_before_contact() -> void:
	await _glide_trial("removed")


func test_space_absorbs_the_drift() -> void:
	await _glide_trial("space")


func test_gravity_ends_support() -> void:
	await _glide_trial("gravity")


func test_retirement_does_not_leak_gravity() -> void:
	await _glide_trial("close")
