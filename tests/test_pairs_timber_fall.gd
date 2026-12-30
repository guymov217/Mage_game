extends "res://tests/root_floor_kit.gd"
const ID := "timber_fall"
const ORDER := "gravity+nature"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_warning_roof_step_and_lift() -> void:
	await gravity_warning(ID,ORDER)



func _line(case_: String) -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"the warning has one axis"):
		var notes: Dictionary = c.told
		var mark: Dictionary = c.marks.front()
		if case_=="across":
			f.teleport(mark.at+mark.axis.cross(UP)*1.56,true)
		elif case_=="along":
			f.teleport(mark.at+mark.axis*1.47,true)
		if t.check(await until(HZ,func():return notes.has("timber")),"wood came down on open support"):
			var spans: Array = c.stand.blocks.duplicate()
			t.check(c.glacier_cover() and not spans.is_empty(),"one active wall ticket")
			for q: Dictionary in spans:
				t.check(q.b.kind=="wood" and q.b.collision_layer!=0 and q.b.pid==q.pid,"real wood with its own material identity")
			if case_=="across":
				await Kit.steps(self,3)
				t.check(hits.is_empty() and not notes.has("pinned"),"step out across the lane")
			elif case_=="along":
				await Kit.steps(self,3)
				t.check(hits.size()==1 and not notes.has("pinned"),"the outer length still hits but cannot pin")
			elif case_=="ticket":
				c.stand.slot.finish_now()
				await Kit.steps(self,3)
				t.check(not f.has_meta(&"ord_fallen_log") and not RuneTrap.has_status(f,"rooted"),"ticket eviction frees the leg")
				for q: Dictionary in spans:
					t.check(not is_instance_valid(q.b) or q.b.broken or q.b.collision_layer==0,"eviction takes the actual barrier away")
			elif t.check(notes.has("pinned") and c.pins.has(f.get_instance_id()) and RuneTrap.has_status(f,"rooted"),"only the centre grips the leg"):
				var hold: Dictionary = c.pins[f.get_instance_id()]
				var at: Vector3 = hold.log.at+UP*0.25
				match case_:
					"cut":
						c.blade(at-UP*0.13,at+UP*0.13,0.08)
					"fire":
						c.flame(at,0.19)
					"lift":
						c.felt("levitation",hold.p.global_position,0.35,1.0,c.ev.tip)
				t.check(notes.has("freed") and c.pins.is_empty() and not RuneTrap.has_status(f,"rooted"),"release only the root belonging to this log")
				t.eq(hold.log in c.stand.blocks,case_=="lift","lifting frees the shin while fire and blades remove wood")
				await Kit.steps(self,3)
				t.eq(hits.size(),1,"one downward hit despite adjacent segments")
	await Kit.close(self,m)


func test_long_axis_is_still_dangerous() -> void:
	await _line("along")


func test_short_axis_is_a_real_escape() -> void:
	await _line("across")


func test_cut_the_attached_segment() -> void:
	await _line("cut")


func test_fire_frees_the_held_leg() -> void:
	await _line("fire")


func test_lift_the_leg_leave_the_cover() -> void:
	await _line("lift")


func test_wall_eviction_releases_all_parts() -> void:
	await _line("ticket")


func test_a_removed_leg_cannot_stay_pinned_to_distant_cover() -> void:
	var m := await duel()
	await lane(m,6.52,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.pins.has(id)),"real centre strike pins a nearby leg"):
		var hold: Dictionary = c.pins[id]
		var trunk: Breakable = hold.log.b
		var out: Vector3 = hold.log.at+hold.log.axis.cross(UP)*2.3
		f.teleport(out,true)
		await Kit.steps(self,4)
		t.check(not c.pins.has(id) and not RuneTrap.has_status(f,"rooted") and not f.has_meta(&"ord_fallen_log"),"moving out of reach releases the original leg immediately")
		t.check(is_instance_valid(trunk) and not trunk.broken and hold.log in c.stand.blocks,"the real barrier stays in place")
	await Kit.close(self,m)
