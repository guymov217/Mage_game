extends "res://tests/dark_floor_kit.gd"
const ID := "fire_front"
const ORDER := "sound+fire"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_actual_moving_target() -> void:
	await moving_aperture(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"book ready"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> String:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==ORDER:
					return row.form
			return ""
		t.eq(offer.call(),"bolt","far choice")
		foe.ward = true
		t.eq(offer.call(),"","no shot into a live Ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func _furniture(m: DuelMatch,point: Vector3,kind := "wood") -> Breakable:
	var box := BoxShape3D.new()
	box.size = Vector3(0.23,0.89,0.27)
	var b := Breakable.make(m.court,"ac_low_wall",kind,point,0.0,box,UP*0.51,[],{},false,0.62)
	b.has_chunk_model = false
	return b


func _screen(m: DuelMatch,width: float) -> StaticBody3D:
	var body := StaticBody3D.new()
	var shell := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.24,2.77,width)
	shell.shape = box
	body.add_child(shell)
	body.collision_layer = VoxelPart.LAYER_WORLD
	var point := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.51)
	body.position = point+UP*1.41
	m.court.add_child(body)
	return body


func test_one_travelling_front_hits_the_near_face_and_lights_visible_fuel() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.46,5.0)
	var f := m.wizard(1).f
	var origin := m.wizard(0).f.torso.global_position
	var at := foot_of(m.wizard(0).f).lerp(foot_of(f),0.59)+Vector3.BACK*0.84
	var wood := _furniture(m,at)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.fronts.size()==1 and c.thrown.is_empty() and not notes.has("pressure"),"a travelling front without a projectile")
		if t.check(await until(HZ,func():return notes.has("lit")),"heat reached a real enemy"):
			var toward := f.torso.global_position.direction_to(origin)
			var pt: Vector3 = notes.facing
			t.check((pt-f.torso.global_position).dot(toward)>0.0,"first facing side")
			t.check(notes.has("fuel") and m.court.matter.prop_state(wood).burning,"wood in the passing sheet caught")
			await Kit.steps(self,HZ/3)
			t.check(hits.size()==1 and notes.has("staggered") and not notes.has("silenced"),"one concussion and one short control")
	await Kit.close(self,m)


func test_a_narrow_screen_passes_only_half_pressure_around_its_edge() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	_screen(m,0.76)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var expected: float = c.budget*float(c.cfg.hit_k)*0.5
		if t.check(await until(HZ,func():return not hits.is_empty()),"pressure turned an open corner"):
			t.check(notes.has("bent") and notes.has("climbed") and notes.has("staggered"),"the hidden target stumbled")
			t.check(not notes.has("burned") and hits.size()==1 and is_equal_approx(hits[0].h.momentum(),expected),"half pressure with no flame")
	await Kit.close(self,m)


func test_a_closed_lane_passes_neither_pressure_nor_heat() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	_screen(m,5.29)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("climbed") and not notes.has("pressure") and not notes.has("burned") and hits.is_empty(),"no route around a wide wall")
	await Kit.close(self,m)


func test_water_douses_only_the_flame_riding_the_front() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.fronts.size()==1,"one outgoing front"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("water","bolt",c.fronts[0].at)
		if t.check(await until(HZ,func():return not hits.is_empty()),"the pressure still arrives"):
			t.check(notes.has("cooled") and notes.has("staggered") and not notes.has("burned"),"a wet front cannot light the victim")
	await Kit.close(self,m)


func test_air_breaks_the_front_before_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.fronts.size()==1,"one outgoing front"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("air","bolt",c.fronts[0].at)
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and notes.has("dispersed") and not notes.has("burned"),"a broken front reaches no one")
	await Kit.close(self,m)
