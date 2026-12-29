extends "res://tests/dark_floor_kit.gd"
const ID := "rider"
const ORDER := "gravity+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_the_drop_warns_before_the_landing() -> void:
	await gravity_warning(ID,ORDER)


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
		t.eq(offer.call(),"beam","long strip")
		foe.ward = true
		t.eq(offer.call(),"beam","the front shield leaves the sky open")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"bolt","planted target")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"nova","an overhead drop is still legal")
	await Kit.close(self,m)


func test_one_occupied_back_loads_the_body_but_leaves_a_roll() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.22,5.0)
	var wiz := m.wizard(1)
	var f := wiz.f
	var before := f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(2*HZ,func():return notes.has("riding")),"a paid shoulder wound supports a rider"):
			var q: Dictionary = f.get_meta(&"ord_back_rider")
			t.check(q.pet.has_meta(&"raised_by") and is_equal_approx(f.torso.mass,before*Tuning.f("combo.rider.mass")),"one real animal adds only its share")
			t.check(not wiz.jump(),"the loaded wizard cannot jump")
			t.check(DuelDodge.of(wiz).dodge(Vector3.BACK),"the victim can still roll")
			await Kit.steps(self,3)
			t.check(notes.has("rolled") and not f.has_meta(&"ord_back_rider") and is_equal_approx(f.torso.mass,before),"the roll releases exactly the load")
			t.check(is_instance_valid(q.pet) and q.pet.mode=="ground" and q.pet.has_meta(&"raised_by"),"the same beast remains to fight on foot")
	await Kit.close(self,m)


func test_back_wall_scrapes_off_without_a_second_control() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.64,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("riding")),"rider is clinging"):
			var body: CharacterBody3D = c.pets[0]
			var wall := StaticBody3D.new()
			var hull := CollisionShape3D.new()
			var block := BoxShape3D.new()
			block.size = Vector3(0.15,0.73,0.15)
			hull.shape = block
			wall.add_child(hull)
			wall.collision_layer = VoxelPart.LAYER_WORLD
			m.court.add_child(wall)
			wall.global_position = f.torso.global_position+UP*0.21+c._rear(f)*0.44
			t.check(await until(HZ/3,func():return notes.has("scraped")),"a real obstruction behind the shoulders scrapes off the beast")
			wall.queue_free()
			t.check(not f.has_meta(&"ord_back_rider") and body.mode=="ground","the same body has no second grip")
	await Kit.close(self,m)


func test_claws_follow_the_impact_and_respect_the_momentum_budget() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var cap: float = c.budget
		var notes: Dictionary = c.told
		if t.check(await until(HZ*3,func():return notes.has("raked")),"a later claw reaches the head or shoulder"):
			await Kit.steps(self,4)
			var used := 0.0
			for row: Dictionary in hits:
				var h: HitEvent = row.h
				used += h.momentum()
				if h.kind=="cut":
					t.check(not h.can_sever and h.get_meta(&"bone_safe",false) and float(h.get_meta(&"depth_k",1.0))<=0.4,"claws are shallow")
			t.check(hits.size()>=2 and used<=cap+0.001,"gravity and claw use a single budget")
	await Kit.close(self,m)


func test_psychic_releases_weight_and_slot_in_one_step() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	var initial := f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("riding")),"a live rider"):
			var pet: CharacterBody3D = c.pets[0]
			pairs_of(m).touch("psychic","bolt",pet.global_position+UP*0.34)
			t.check(not pet.has_meta(&"raised_by") and not f.has_meta(&"ord_back_rider") and is_equal_approx(f.torso.mass,initial),"one scare resolves both leases")
	await Kit.close(self,m)


func test_living_creature_wound_precedes_a_rider() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var before: int = a.visual.cell_count()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("summon")),"a rider can emerge on a living animal")
		t.check(a.last_spell_id==c.trial_id and a.visual.cell_count()<before,"an actual paid section lost cells first")
	await shut(d)

func test_removing_the_actor_mid_ride_frees_its_passenger() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.3,5.0)
	var f := m.wizard(1).f
	var before := f.torso.mass
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("riding")),"a real carried creature"):
			var pet: CharacterBody3D = c.pets[0]
			pet.get_parent().remove_child(pet)
			t.check(c.riders.is_empty() and c.pets.is_empty() and not pet.has_meta(&"raised_by"),"external actor eviction frees the place")
			t.check(not f.has_meta(&"ord_back_rider") and is_equal_approx(f.torso.mass,before),"no orphaned mass or jump lock")
			pet.free()
			await Kit.steps(self,3)
			t.check(is_equal_approx(f.torso.mass,before),"later cleanup cannot subtract mass twice")
	await Kit.close(self,m)
