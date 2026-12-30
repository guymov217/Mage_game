extends "res://tests/conductor_kit.gd"
const ID := "mirror_slug"
const ORDER := "metal+light"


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


func _face(m: DuelMatch,seat: int,at: Vector3,away := false) -> void:
	var w := m.wizard(seat)
	var d := w.f.torso.global_position.direction_to(at)
	if away:
		d = -d
	w.face_yaw = atan2(d.x,d.z)
	if is_instance_valid(m.inputs[seat].cam):
		m.inputs[seat].cam.yaw = w.face_yaw


const Fixtures := preload("res://scripts/duel/pairs/snuffer_lamps.gd")


func _glint(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	await Kit.steps(self,4)
	for lamp: Light3D in Fixtures.fixtures(m.court):
		lamp.hide()
	var bulb := OmniLight3D.new()
	bulb.name = "ReadingLantern"
	bulb.light_energy = 8.6
	m.court.add_child(bulb)
	bulb.global_position = f.torso.global_position+UP*0.72+Vector3.LEFT*1.57
	bulb.hide()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var manager := pairs_of(m)
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("silver")),"a real mirror stud lodged"):
			var q: Dictionary = c.changes.values().front()
			t.check(q.piece in m.court.solid.lodged_on(f) and q.piece.part==q.p,"the moving stud sits on the struck part")
			t.check(not manager.blinded(f),"an entry glint does not consume the control")
			_face(m,1,bulb.global_position,case_=="away")
			if case_=="dim":
				bulb.light_energy = Tuning.f("combo.mirror_slug.min_light")*0.43
			if case_=="shade":
				c.shade(bulb.global_position,0.59)
			if case_=="spark":
				c.spark(q.at,0.45)
			bulb.show()
			if case_ in ["hold","reenter"]:
				if t.check(await until(HZ/2,func():return manager.blinded(f)),"a real light is reflected"):
					var first := float(f.get_meta(&"pair_blind"))
					if case_=="reenter":
						bulb.hide()
					await Kit.steps(self,HZ/2)
					t.check(not manager.blinded(f) and not notes.has("sting"),"holding the same pose cannot chain stings")
					if case_=="reenter":
						_face(m,1,bulb.global_position)
						bulb.show()
						t.check(await until(HZ/2,func():return notes.has("sting")),"another light entry after a dark gap")
						await Kit.steps(self,3)
						t.check(hits.size()==2 and hits.back().h.get_meta(&"mirror_sting",false),"a small actual sting and no third blow")
					else:
						t.eq(hits.size(),1,"the same light has no repeating damage")
					t.check(not manager.blinded(f) and float(f.get_meta(&"pair_blind",0.0))<=first,"no refresh on another exposure")
			else:
				await Kit.steps(self,HZ/3)
				t.check(not notes.has("flash") and not notes.has("sting") and hits.size()==1,"no light, no reflected attack")
				if case_=="spark":
					t.check(not f.has_meta(&"ord_mirror_slug") and q.piece not in m.court.solid.lodged_on(f),"a detached stud cannot shine")
	await Kit.close(self,m)


func test_no_tick_damage_from_a_held_view() -> void:
	await _glint("hold")


func test_a_new_exposure_can_only_sting() -> void:
	await _glint("reenter")


func test_face_away_from_the_only_lamp() -> void:
	await _glint("away")


func test_a_dim_lamp_never_triggers_glare() -> void:
	await _glint("dim")


func test_shadow_over_the_lamp() -> void:
	await _glint("shade")


func test_lightning_extracts_the_stud_first() -> void:
	await _glint("spark")
