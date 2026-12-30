extends "res://tests/root_floor_kit.gd"
const ID := "light_pipe"
const ORDER := "space+light"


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


func _fixture(m: DuelMatch, at: Vector3, power: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = "ReadingLantern"
	light.light_energy = power
	m.court.add_child(light)
	light.global_position = at
	return light


func _lit(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.57,5.0)
	var f := m.wizard(1).f
	var source := m.wizard(0).f
	var a := source.torso.global_position+Vector3.RIGHT*1.16
	var lamp := _fixture(m,a,9.0)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(notes.has("exit") and notes.has("intake") and hits.is_empty(),"a bright intake and a silent warning before impact"):
			var gate: Vector3 = notes.exit
			var across := (gate-f.torso.global_position).slide(Vector3.UP)
			t.check(across.length()>1.96 and across.length()<3.1 and notes.intake.distance_to(a)<0.03,"the mouth and its source are different")
			if case_=="seal":
				c.arcane(gate,0.46)
				await Kit.steps(self,HZ)
				t.check(notes.has("sealed") and not notes.has("opened") and hits.is_empty(),"closing the exit prevents its impact")
			else:
				if case_=="short":
					lamp.visible = false
				if t.check(await until(HZ,func():return not hits.is_empty()),"exit actually struck"):
					t.check(hits.size()==1 and hits[0].h.get_meta(&"exit_point")==gate and hits[0].h.velocity.dot(across)<0.0,"one wound from the mouth")
					if case_=="short":
						t.check(notes.has("snuffed") and not notes.has("fed"),"no steady pipe after snuffing")
					else:
						t.check(notes.has("fed") and notes.has("lit") and f.has_meta(&"paired_light_reveal"),"illumination reveals the real opponent")
						if case_=="move":
							lamp.global_position += Vector3.BACK*7.0
						elif case_=="dark":
							c.shade(gate,0.31)
						elif case_=="turn":
							t.check(notes.has("flash"),"looking into the mouth gives glare")
							# Move the live camera too. Its yaw owns the next physics step.
							aim_at(m,f.torso.global_position-across.normalized()*5.0,1)
						elif case_=="retire":
							c.retire()
					await Kit.steps(self,HZ/3)
					if case_=="turn":
						t.check(not pairs_of(m).blinded(f) and f.has_meta(&"paired_light_reveal"),"looking away clears glare while remaining visible")
					else:
						t.check(not f.has_meta(&"paired_light_reveal"),"the source, shadow, short flash or owner ended reveal")
					if case_ in ["dark","move"]:
						t.check(notes.has("dimmed" if case_=="dark" else "snuffed"),"the right counter cut the beam")
					t.check(hits.size()==1,"continued light never buys a second injury")
	await Kit.close(self,m)


func test_arcane_prevents_the_opening() -> void:
	await _lit("seal")


func test_snuff_during_warning_gives_only_a_flash() -> void:
	await _lit("short")


func test_kick_the_source_out_of_reach() -> void:
	await _lit("move")


func test_shadow_dims_the_active_mouth() -> void:
	await _lit("dark")


func test_face_away_but_remain_visible() -> void:
	await _lit("turn")


func test_retirement_releases_the_reveal() -> void:
	await _lit("retire")
