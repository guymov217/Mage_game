extends "res://tests/dark_floor_kit.gd"
const ID := "scaled_awake"
const ORDER := "alchemy+beasts"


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



func _bench(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.27,0.78,0.61)
	var b := Breakable.make(m.court,"bench","wood",at,0.0,shape,UP*0.39,[],{},false)
	b.has_chunk_model = false
	b.local_box = AABB(UP*0.39-shape.size*0.5,shape.size)
	return b


func test_paid_bead_wakes_the_exact_bench_and_reverse_restores_its_pid() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.6,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var at := foot_of(me).lerp(foot_of(f),0.52)
	var b := _bench(m,at)
	var layer := b.collision_layer
	var serial := b.pid
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",at+UP*0.39)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("vacated")==b),"contact takes only the paid bench"):
			var pet: Node = c.pets[0]
			t.check(b.broken and b.collision_layer==0 and not b.visible and b in Breakable.all,"map identity survives a vacant footprint")
			t.check(pet.hull.shape.size.is_equal_approx(b.local_box.size) and pet.mass_kg>float(c.cfg.beast_kg),"actual long swept hull with greater mass")
			pairs_of(m).alchemy_contact(at+UP*0.39)
			t.check(notes.get("restored",false) and b.pid==serial and not b.broken and b.collision_layer==layer and c.pets.is_empty(),"same body back in its place")
	await Kit.close(self,m)


func test_floor_beast_has_a_separate_paid_cut_after_the_bead() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,5.31,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("bite")),"bite follows the gold contact"):
			t.check(notes.bite.fighter==f and notes.get("awake",0)>0,"summon took a real part")
			t.check(c.left_for(f)>=-0.001 and c.left_for(f)<float(c.budget)*0.6,"shared ceiling")
	await Kit.close(self,m)


func test_paid_coat_slips_an_attempted_hold_and_releases_ownership() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,4.9,5.0)
	var me := m.wizard(0).f
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue"):
		t.check(me.get_meta(&"ord_scale_coat",0)==c.get_instance_id(),"real coat")
		var g: Node = c.hold(me,foot_of(me),0.46)
		t.check(g==null,"no control spent on slick scales")
		c.retire()
		t.check(not me.has_meta(&"ord_scale_coat"),"no persistent immunity")
	await Kit.close(self,m)


func test_tall_section_is_a_real_psychic_target() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.31,5.0)
	var at := foot_of(m.wizard(0).f).lerp(foot_of(m.wizard(1).f),0.48)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("awake")),"real pillar"):
			var pet: Node = c.pets[0]
			t.check(pet.hull.shape.size.y>1.2 and pet.has_meta(&"raised_by"),"standing form takes a slot")
			c.felt("psychic",pet.global_position+pet.hull.position,0.41,1.0,at)
			t.check(pet.dead and c.pets.is_empty() and not pet.has_meta(&"raised_by"),"mind breaks the living section")
	await Kit.close(self,m)


func test_paid_animal_on_a_real_toad() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who and notes.has("awake")),"bead and summon reach the moving creature")
	await shut(d)


func test_stolen_cover_no_longer_answers_the_original_bead() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.67,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var at := foot_of(me).lerp(foot_of(f),0.52)
	var b := _bench(m,at)
	await Kit.steps(self,3)
	var c := await cast_pair(m,BOOK[ID],"bolt",at+UP*0.39)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.get("vacated")==b),"real cover became an animal"):
			var pet: Node = c.pets[0]
			c.yield_cover(pet)
			c.pets.erase(pet)
			pet.set_meta(&"raised_by",f.get_instance_id())
			c.unmake(pet.global_position+pet.hull.position,1.31)
			t.check(not pet.dead and b.broken and c.leases.is_empty() and not b.has_meta(&"ord_scale_lease"),"old reversal cannot erase a transferred pet")
			pet.retire()
	await Kit.close(self,m)
