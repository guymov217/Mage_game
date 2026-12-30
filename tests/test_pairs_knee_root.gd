extends "res://tests/root_floor_kit.gd"
const ID := "knee_root"
const ORDER := "nature+gravity"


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



func _knee(case_: String) -> void:
	var m := await duel()
	await lane(m,6.36,5.0)
	var f := m.wizard(1).f
	var original := m.wizard(1).held_wand()
	var hits := gravity_hits(m,f,ORDER)
	if case_=="brace":
		f.set_meta(&"ord_braced_knee",self)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if case_=="brace":
			await Kit.steps(self,HZ)
			t.check(hits.size()==1 and not notes.has("knelt") and f.get_meta(&"ord_braced_knee")==self,"a real brace beats the knee grip")
			f.remove_meta(&"ord_braced_knee")
		elif t.check(await until(HZ,func():return notes.has("knelt")),"the ground root catches a planted shin"):
			var q: Dictionary = c.knees.get(f.get_instance_id(),{})
			if t.check(not q.is_empty(),"the planted reaction is attached"):
				var at: Vector3 = q.p.global_position
				t.check(hits.size()==1 and hits.front().part==q.p and RuneTrap.has_status(f,"rooted"),"one paid shin hit and root")
				match case_:
					"lift":
						c.felt("levitation",at+UP*0.03,0.52,1.0,c.ev.tip)
					"cut":
						c.blade(at+Vector3.LEFT*0.32,at+Vector3.RIGHT*0.32,0.12)
					"fire":
						c.flame(at,0.34)
					"retire":
						c.retire()
					_:
						await Kit.steps(self,HZ/5)
						t.check(c.knee_depth(f)>0.74 and not f.kneeling and f.state=="stand","stance bends without surrendering")
						t.check(original==m.wizard(1).held_wand() and original.holder==f and not m.wizard(1).jump(),"hand stays free to cast while boots stay down")
						await Kit.steps(self,HZ)
				t.check(notes.has("released") and not f.has_meta(&"ord_root_knee") and not RuneTrap.has_status(f,"rooted"),"no orphaned status")
				t.eq(hits.size(),1,"the weight never pays a second blow")
	await Kit.close(self,m)


func test_knee_bends_and_releases_its_own_stance() -> void:
	await _knee("stand")


func test_levitation_frees_the_leg() -> void:
	await _knee("lift")


func test_sharp_blade_severs_living_roots() -> void:
	await _knee("cut")


func test_flame_releases_the_joint() -> void:
	await _knee("fire")


func test_a_braced_knee_is_not_forced() -> void:
	await _knee("brace")


func test_retiring_mid_kneel_cleans_up() -> void:
	await _knee("retire")


func test_the_released_leg_does_not_clear_a_later_root() -> void:
	var m := await duel()
	await lane(m,6.36,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(await until(HZ,func():return c.knees.has(id)),"the paid shin really carried the weight"):
		var q: Dictionary = c.knees[id]
		var later := float(q.until)+0.24
		RuneTrap._status[id]["rooted"] = later
		c.retire()
		t.check(not f.has_meta(&"ord_root_knee") and RuneTrap._status.get(id,{}).get("rooted")==later,"a second root keeps its own timer")
		t.check(RuneTrap.has_status(f,"rooted") and is_zero_approx(c.knee_depth(f)),"the remaining spell no longer bends the knee")
		await Kit.steps(self,2*HZ)
		t.check(not RuneTrap.has_status(f,"rooted"),"no permanent root after the remaining spell ends")
	await Kit.close(self,m)
