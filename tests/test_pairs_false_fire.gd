extends "res://tests/dark_floor_kit.gd"
const ID := "false_fire"
const ORDER := "illusion+fire"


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


func test_the_real_projectile_can_be_turned_by_water() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.46,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical missile"):
		var notes: Dictionary = c.told
		var p: SolidPieces.Piece = c.thrown[0]
		var old := p.vel.normalized()
		pairs_of(m).touch("water","bolt",p.pos)
		t.check(notes.has("deflected") and old.dot(p.vel.normalized())<0.81,"real trajectory turned")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty() and not notes.has("pressure"),"the original aim cannot still wound him")
	await Kit.close(self,m)


func test_four_flights_only_one_colliding_and_a_single_living_field() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.thrown.size()==1 and c.silhouettes.size()==3 and notes.fronts==4,"one swept shell and three silent fakes")
		if t.check(await until(HZ,func():return notes.has("live_field")),"the fireball landed"):
			t.check(c.beds.size()==1 and c.decoys.size()==3 and c.embers.size()==1,"only one hot landing and one burning victim")
			await Kit.steps(self,HZ/3)
			t.check(hits.size()==1 and hits[0].h.momentum()>=Tuning.f("combo.min_body_impact"),"no extra blow from a false flame or walking across the same fire twice")
	await Kit.close(self,m)


func test_a_fake_fire_patch_does_not_burn_a_boot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.79,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var spot := foot_of(m.wizard(0).f).lerp(foot_of(f),0.51)
	var c := await cast_pair(m,BOOK[ID],"bolt",spot)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("false_fields")),"the missile reached the ground"):
			var real: Vector3 = c.beds[0].at
			var dry: Vector3 = c.decoys[0].at
			f.teleport(dry,true)
			await Kit.steps(self,HZ/4)
			t.check(hits.is_empty() and c.embers.is_empty(),"the false patch is safe")
			f.teleport(real,true)
			t.check(await until(HZ,func():return not hits.is_empty()),"stepping into real embers carries the wound")
			t.check(notes.has("crossed") and notes.has("burned"),"a real crossing lights the boot")
	await Kit.close(self,m)


func test_light_strips_decoys_while_water_cools_the_hot_one() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.24,5.0)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("false_fields")),"silent patches"):
			var real: Vector3 = c.beds[0].at
			pairs_of(m).touch("light","flash",c.decoys[0].at+UP*0.12)
			t.check(notes.has("shown") and c.decoys.is_empty() and c.beds.size()==1,"the real patch remains")
			pairs_of(m).touch("water","bolt",real+UP*0.08)
			t.check(notes.has("quenched") and c.beds.is_empty(),"the heat is gone")
	await Kit.close(self,m)


func test_three_coat_images_have_the_real_wand_and_no_impact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.82,5.0)
	var f := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(c.gear.size()==3,"three visible wearers"):
		for clone: Node3D in c.gear:
			t.check(clone._caster==f and not is_instance_valid(clone._light) and clone.find_children("*","CollisionObject3D",true,false).is_empty(),"worn geometry only")
		pairs_of(m).touch("light","flash",c.gear[0].global_position)
		t.check(c.gear.is_empty() and c.coat>0.0 and c.struck.is_empty(),"Light leaves the actual Imbue")
	await Kit.close(self,m)
