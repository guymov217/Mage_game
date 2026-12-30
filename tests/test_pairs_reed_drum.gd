extends "res://tests/root_floor_kit.gd"
const ID := "reed_drum"
const ORDER := "nature+sound"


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


func _stage(m: DuelMatch) -> Node:
	await lane(m,6.28,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if not windy_paid(c,ID,"bolt"):
		return null
	var notes: Dictionary = c.told
	if not t.check(await until(HZ,func():return notes.has("hollow") and notes.has("pressure")),"thorn then real standing reeds"):
		return null
	await Kit.steps(self,ceili((float(c.cfg.rest_s)+0.07)*HZ))
	if not t.check(is_instance_valid(c) and not c.stage.is_empty(),"the ring lives beyond impact"):
		return null
	return c


func test_thorns_and_ambient_rest_do_not_play_the_drum() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _stage(m)
	if is_instance_valid(c):
		t.check(c.stage.stems.size()>=2,"at least two solid reeds")
		t.check(not c.told.has("heard") and not c.told.has("booms"),"no free response")
		for q: Dictionary in c.stage.stems:
			t.check(c._living(q) and q.wood.kind=="wood","a breakable stem")
	await Kit.close(self,m)


func test_a_falling_stone_calls_one_answer() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _stage(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var a: Vector3 = c.stage.a
		f.teleport(a+Vector3.RIGHT*0.32,true)
		await Kit.steps(self,3)
		var landing := []
		m.court.solid.contacted.connect(func(piece: SolidPieces.Piece, info: Dictionary) -> void:
			if piece.cast==7711 and piece.caster==m.wizard(0).f and info.first and info.floor:
				var incoming: Vector3 = info.dir
				landing.append(piece.mass_kg*float(info.speed)*maxf(0.0,-incoming.dot(info.normal))))
		m.court.solid.spawn({"caster":m.wizard(0).f,"school":"earth","form":"bolt","mat":"stone_pebble","cast":7711,"pos":a+Vector3.LEFT*0.66+Vector3.UP*0.64,"vel":Vector3.DOWN*9.0,"g":0.0,"size_m":0.054,"mass_kg":0.52})
		t.check(await until(HZ,func():return notes.has("rang") and not hits.is_empty()),"stone impact paid a second physical wound")
		t.check(landing.size()==1 and float(landing[0])>=float(c.cfg.min_j) and notes.has("heard"),"one audible normal impact on the actual floor")
		await Kit.steps(self,HZ/2)
		t.eq(notes.get("booms",0),1,"no feedback from own concussion")
		t.eq(hits.size(),1,"one response on the waiting rival")
	await Kit.close(self,m)


func test_outside_face_of_reed_can_be_struck_without_self_occlusion() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _stage(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		var q: Dictionary = c.stage.stems[0]
		var axis: Vector3 = c.stage.a.direction_to(q.at).slide(Vector3.UP).normalized()
		var pt: Vector3 = q.at+Vector3.UP*0.56+axis*0.083
		t.check(q.wood.struck(pt,Breakable.J_MIN,-axis),"physical hit on outside of reed")
		t.check(notes.has("heard"),"the impacted reed does not occlude itself")
		t.check(await until(HZ,func():return notes.has("booms")),"the surviving stems reply")
	await Kit.close(self,m)


func test_a_gust_silences_a_pending_answer() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _stage(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		var at: Vector3 = c.stage.a+Vector3.UP*0.39
		c._listen(at,3.1)
		t.check(notes.has("heard"),"pending")
		c.gust(at,0.38)
		await Kit.steps(self,HZ/2)
		t.check(notes.has("scattered") and not notes.has("booms"),"wind broke the answer")
	await Kit.close(self,m)


func test_cutting_a_stem_breaks_the_ring() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _stage(m)
	if is_instance_valid(c):
		var at: Vector3 = c.stage.stems[0].at+Vector3.UP*0.34
		c.blade(at+Vector3.LEFT,at+Vector3.RIGHT,0.12)
		t.check(c.told.has("cut") and c.stage.is_empty(),"no invisible listening zone")
	await Kit.close(self,m)


func test_one_answer_to_a_volley_and_no_wound_after_escape() -> void:
	var m := await lab_match(BOOK[ID])
	var c := await _stage(m)
	if is_instance_valid(c):
		var notes: Dictionary = c.told
		var a: Vector3 = c.stage.a
		c._listen(a+Vector3.UP*0.46,0.01)
		t.check(not notes.has("heard"),"ignore a brush")
		c._listen(a+Vector3.UP*0.42,3.2)
		c._listen(a+Vector3.UP*0.34,4.6)
		m.wizard(1).f.teleport(a+Vector3.RIGHT*3.1,true)
		await Kit.steps(self,HZ/2)
		t.eq(notes.get("booms",0),1,"volley coalesced")
		t.check(not notes.has("rang"),"run out before the sound returns")
	await Kit.close(self,m)
