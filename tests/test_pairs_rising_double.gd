extends "res://tests/root_floor_kit.gd"
const ID := "rising_double"
const ORDER := "levitation+illusion"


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


func _rising(task: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.2,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var marks: Dictionary = c.told
		if t.check(await until(HZ*2,func():return marks.has("rising") and not hits.is_empty()),"a paid physical touch"):
			var q: Dictionary = c.echoes[f.get_instance_id()]
			var image: Node3D = q.image
			t.check(image.get("_caster")==f and image.get("still"),"frozen pose of the actual toucher")
			await Kit.steps(self,HZ/2)
			t.check(q.at.y>q.base.y+0.3 and (q.at-q.base).slide(UP).length()<0.006,"vertical rise only")
			t.check(q.at.y<=q.cap.y and q.cap.y-q.base.y<=Tuning.f("combo.rising_double.max_h_m")+0.001,"respect height cap")
			if task=="aim":
				const Hook := preload("res://scripts/duel/pairs/shadow_twin.gd")
				var eye := m.wizard(0).f.torso.global_position
				var actual := f.torso.global_position
				t.eq(Hook.offer(null,f,eye,actual,2),q.at,"alternating seeker aims upward")
				t.eq(Hook.offer(null,f,eye,actual,3),actual,"another seeker follows reality")
			elif task=="light":
				c.felt("light",q.at,0.25,1.0,q.base)
				t.check(c.echoes.is_empty() and not f.has_meta(&"ord_shadow_echo"),"light releases the aim slot")
			elif task=="upright":
				await Kit.steps(self,HZ)
				t.check(image.global_basis.y.dot(UP)<-0.9 and f.alive,"only the decoy hangs upside down")
			elif task=="clear":
				c.retire()
				await Kit.steps(self,2)
				t.check(not is_instance_valid(image) and not f.has_meta(&"ord_shadow_echo"),"retirement frees the copy")
			t.eq(hits.size(),1,"nothing damaging in the downward traces")
	await Kit.close(self,m)


func test_vertical_motion_and_ceiling_cap() -> void:
	await _rising("lift")


func test_only_the_copy_is_inverted() -> void:
	await _rising("upright")


func test_half_of_homing_choices_track_the_copy() -> void:
	await _rising("aim")


func test_light_releases_the_real_target() -> void:
	await _rising("light")


func test_early_retirement_cleans_the_slot() -> void:
	await _rising("clear")


func test_gravity_drops_the_real_orb_before_arrival() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.3,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.gates.is_empty(),"travelling orb"):
		var marks: Dictionary = c.told
		c.felt("gravity",c.gates[0].at,0.15,1.0,c.ev.tip)
		await Kit.steps(self,2*HZ)
		t.check(marks.has("dropped") and hits.is_empty() and not marks.has("double"),"nothing rises from a dropped orb")
	await Kit.close(self,m)
