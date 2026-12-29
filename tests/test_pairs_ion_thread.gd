extends "res://tests/thread_kit.gd"
const ID := "ion_thread"
const ORDER := "lightning+shadow"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await thread_bot(ORDER)
	await friendly_lens(ID, ORDER)



func test_advancing_rival() -> void:
	await moving_lens(ID, ORDER)


func test_standing_conducts_and_only_another_crossing_spends_again() -> void:
	var m := await duel()
	await lane(m,8.5,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var origin := m.wizard(0).f.torso.global_position
	var target := f.torso.global_position
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",target)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("live_wire") and notes.has("pressure")),"a paid arc laid the actual path"):
			var path: PackedVector3Array = c.threads.front().points
			var at := path[path.size()/2]
			var foot := foot_of(f)
			var middle := Vector3(at.x,foot.y,at.z)
			var off := origin.direction_to(target).cross(UP).normalized()*2.83
			f.teleport(middle+off,true)
			await Kit.steps(self,66)
			t.check(hits.size()==1 and not notes.has("tripped"),"the initial impact does not pay twice")
			f.teleport(middle,true)
			if t.check(await until(HZ/2,func():return notes.has("tripped")),"a new physical crossing jolts"):
				t.check(c.iron_wet(f),"the next arc sees a conductor")
				t.check(not c.obscures(origin,target),"the smoke has no blind")
				await Kit.steps(self,12)
				t.eq(notes.tripped,1,"standing on the line does not repeat the jolt")
				t.check(hits.size()==2 and float(c._given[f.get_instance_id()])<=float(c.budget),"two entries within the original cap")
				c.felt("air",at,0.61,1.0,at)
				t.check(not c.iron_wet(f) and c.threads.is_empty(),"scattered smoke stops conducting immediately")
	await Kit.close(self,m)


func test_light_cuts_the_energised_segment_before_a_second_body_can_use_it() -> void:
	var m := await duel()
	await lane(m,7.0,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("live_wire")),"arc committed"):
			var path: PackedVector3Array = c.threads.front().points
			var at := path[path.size()/2]
			c.lit_segment(at-UP,at+UP,0.1,null)
			t.check(notes.has("scattered") and c.threads.is_empty(),"only the crossed wire clears")
	await Kit.close(self,m)


func test_short_crossing_reaches_a_real_current_cell_but_warps_do_not() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.2,5.0)
	var f := m.wizard(1).f
	var point := foot_of(f).lerp(foot_of(m.wizard(0).f),0.5)
	var c := await cast_pair(m,BOOK[ID],"wall",point)
	if windy_paid(c,ID,"wall"):
		var center := f.torso.global_position
		var width := Tuning.f("combo.lt_shadow.width_m")
		var checked := false
		for side: Vector3 in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var line := center+side*0.48
			if c.brushes(f,line,width)!=null:
				continue
			var sample := {"points":PackedVector3Array([line-UP*0.09,line+UP*0.09])}
			var contact: Dictionary = c._closest(sample,f,center+side*0.89)
			t.check(not contact.is_empty() and contact.p.fighter==f and contact.at.distance_to(center)<0.01,"the moving body carries its contact onto the current skin")
			t.check(c._closest(sample,f,center).is_empty(),"standing clear is safe")
			t.check(c._closest(sample,f,center+side*1.38).is_empty(),"a discontinuous warp leaves no false trail")
			checked = true
			break
		t.check(checked,"a short strand lies beyond the current surface")
	await Kit.close(self,m)
