extends "res://tests/dark_floor_kit.gd"
const ID := "locked_fold"
const ORDER := "beasts+arcane"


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


func test_scaled_robe_stops_one_real_edge_before_cloth_and_flesh() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.38,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.16)
	if windy_paid(c,ID,"imbue") and t.check(me.has_meta(&"ord_locked_fold"),"a real folded mantle"):
		var before := _open_cells(me)
		var matter := _voxels(me)
		var strike := func() -> Dictionary:
			var h := HitEvent.new()
			h.caster_id = f.slot
			h.school = "blades"
			h.kind = "cut"
			h.mass_kg = 0.73
			h.velocity = f.torso.global_position.direction_to(me.torso.global_position)*16.8
			h.normal = -h.velocity.normalized()
			h.point = me.torso.global_position+h.normal*0.128
			h.can_sever = false
			SpellHits.set_edge(h,UP*0.34)
			return SpellHits.apply(h,me,me.torso)
		var first: Dictionary = strike.call()
		t.check(first.get("deflected",false) and c.told.has("turned"),"an edge actually reached the scale")
		t.check(_open_cells(me)==before and _voxels(me)==matter and not me.has_meta(&"ord_locked_fold"),"cloth and flesh untouched, guard consumed")
		var second: Dictionary = strike.call()
		t.check(not second.get("deflected",false) and (_open_cells(me)>before or _voxels(me)<matter or second.get("dmg",0.0)>0.0),"the next cut passes")
	await Kit.close(self,m)


func test_same_animal_loses_only_its_resistance_on_space() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.17,5.0)
	var c := await cast_pair(m,BOOK[ID],"raise",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"raise") and t.check(not c.pets.is_empty(),"persistent guard"):
		var pet: CharacterBody3D = c.pets[0]
		var hp: float = pet.hp
		for school: String in ["air","blades","fire"]:
			c.take_contact(pet,school,"cut",0.3)
		t.check(is_equal_approx(hp-pet.hp,0.3),"all three paper weaknesses reduced to one third")
		c.take_contact(pet,"earth","blunt",0.3)
		t.check(is_equal_approx(hp-pet.hp,0.6),"measured blunt damage stays whole")
		pairs_of(m).touch("space","bolt",pet.global_position+UP*0.28)
		c.take_contact(pet,"blades","cut",0.3)
		t.check(c.pets[0]==pet and c.told.unbound==pet.get_instance_id() and is_equal_approx(hp-pet.hp,0.9),"same body takes full damage")
		pairs_of(m).touch("psychic","bolt",pet.global_position+UP*0.28)
		t.check(c.pets.is_empty() and not pet.has_meta(&"raised_by"),"psychic still disperses it")
	await Kit.close(self,m)


func test_real_shove_and_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.82,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return not hits.is_empty()),"physical collision against a wizard"):
			t.check(hits[0].h.kind=="blunt" and not hits[0].h.can_sever and notes.ram==hits[0].part,"a ram rather than teeth")
			t.check(float(notes.push)>0.0 and float(notes.push)<=Tuning.f("combo.max_push"),"nonzero bounded shove")
	await Kit.close(self,m)


func test_three_in_a_wave_but_only_two_at_once() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.31,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		var notes: Dictionary = c.told
		var most := 0
		for i: int in HZ*3:
			if not is_instance_valid(c):
				break
			most = maxi(most,c.pets.size())
			await Kit.steps(self,1)
		t.check(notes.get("count",-1)==3 and most<=Tuning.i("duel.max_summons"),"the reserve ram waited for a free slot")
	await Kit.close(self,m)
