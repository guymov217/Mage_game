extends "res://tests/root_floor_kit.gd"
const ID := "false_gate"
const ORDER := "space+illusion"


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


func _opening(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.6,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one telegraphed exit"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks[0]
		var gap: float = (q.exit-q.at).slide(UP).length()
		t.check(gap>=2.0 and gap<=3.0 and float(q.due)-q.born>=Tuning.f("combo.space_exit_telegraph_s")-0.0001,"the exit has a real warning")
		t.check(hits.is_empty() and c.masks.is_empty(),"no contact during warning")
		if task=="seal":
			c.arcane(q.exit,0.26)
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and notes.has("sealed") and not notes.has("phantom"),"arcane closes the way")
		elif t.check(await until(HZ,func():return notes.has("phantom") and not hits.is_empty()),"one opening blow and one picture"):
			var image: Node3D = c.masks[0]
			var h: HitEvent = hits[0].h
			t.eq(h.get_meta(&"exit_point"),q.exit,"actual force starts at this exit")
			t.check(h.velocity.normalized().dot((h.point-q.exit).normalized())>0.78,"exit-side motion")
			t.check(image.get("_caster")==m.wizard(0).f and image.get("_caster")!=f,"the real summoner supplies the skin")
			t.check(image.find_children("*","CollisionObject3D",true,false).is_empty() and image.find_children("*","AudioStreamPlayer3D",true,false).is_empty(),"no contact or sound on the decoy")
			if task=="reveal":
				c.felt("light",q.step,0.27,2.1,f.torso.global_position)
				t.check(notes.has("revealed") and c.masks.is_empty(),"light reveals the close copy")
			elif task=="retire":
				c.retire()
				await Kit.steps(self,2)
				t.check(not is_instance_valid(image),"retire removes the copy")
			elif task=="walk":
				var first := image.global_position
				await Kit.steps(self,HZ/3)
				t.check(first.distance_to(image.global_position)>0.1,"the figure steps out")
			await Kit.steps(self,HZ*2)
			t.eq(hits.size(),1,"the image cannot replay the hit")
	await Kit.close(self,m)


func test_a_visible_exit_precedes_the_motion() -> void:
	await _opening("walk")


func test_a_static_image_does_not_make_a_second_caster() -> void:
	await _opening("single")


func test_light_finds_the_silent_duplicate() -> void:
	await _opening("reveal")


func test_arcane_seals_the_pending_opening() -> void:
	await _opening("seal")


func test_retire_releases_the_cloned_mesh() -> void:
	await _opening("retire")


func test_two_flanking_pictures_share_one_hit() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.05,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position)
	if windy_paid(c,ID,"burst"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ*2)
		t.check(notes.get("phantom",0)==2 and hits.size()==1,"two visible flanks but one real pulse")
	await Kit.close(self,m)
