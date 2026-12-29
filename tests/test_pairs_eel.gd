extends "res://tests/dark_floor_kit.gd"
const ID := "eel"
const ORDER := "water+beasts"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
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


func test_paid_beast_specific_contact() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("bite") and notes.bite.fighter==a and notes.get("pressure",-1)==who),"contact on a live toad")
	await shut(d)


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
		t.eq(offer.call(),"bolt","far pool")
		foe.ward = true
		t.eq(offer.call(),"","do not spend a water shot on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","lay a hunting lane")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"rune","hidden step")
		foe.airborne = true
		t.eq(offer.call(),"","no rune under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_first_bite_drags_a_leg_and_the_next_does_not_refresh() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var pushes := []
		c.body_affected.connect(func(who: Fighter):pushes.append(who.get_instance_id()))
		if t.check(await until(HZ,func():return not hits.is_empty() and notes.has("drag")),"a paid ankle cut takes the first drag"):
			var limb: VoxelPart = notes.drag
			var pet: Node3D = c.pets[0]
			t.check(limb==hits[0].part and limb.fighter==f and limb!=f.head and limb!=f.torso,"control on the real bitten leg")
			t.check(hits[0].h.kind=="cut" and hits[0].h.wet>0.0 and pairs_of(m).soaked(notes.toward),"wet cut and wet pull destination")
			t.check(is_equal_approx(pet.hp,float(c.cfg.hp)*Tuning.f("combo.payload_share")),"payload health")
			f.teleport(notes.toward+Vector3.RIGHT*0.74,true)
			t.check(await until(HZ*2,func():return hits.size()>=2),"another actual bite in the pool")
			t.check(pushes==[f.get_instance_id()] and notes.cuts>=2,"one drag for the whole summon")
	await Kit.close(self,m)


func test_dry_eel_cannot_cross_the_lane_and_loses_its_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.4,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f))
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		if t.check(c.pets.size()==1,"one eel at its caster"):
			var pet: Node3D = c.pets[0]
			var a := pet.global_position
			var id := pet.get_instance_id()
			t.check(pet.has_meta(&"raised_by") and pairs_of(m).soaked(a),"live water owner")
			# RoomWater tests visibility 14 cm above the supplied point.
			# Strike the water at the eel's feet, below its collision hull.
			pairs_of(m).touch("fire","burn",a)
			t.check(not pairs_of(m).soaked(a),"the exposed surface dried before the target arrived")
			f.teleport(a+Vector3.RIGHT*0.93,true)
			await Kit.steps(self,HZ/3)
			t.check(not pairs_of(m).soaked(a) and pet.global_position.distance_to(a)<0.01 and pet.dry>0.0,"dry flop without chasing")
			t.check(await until(HZ*2,func():return notes.get("dried",-1)==id),"the stranded animal dies")
			await Kit.steps(self,2)
			t.check(not is_instance_valid(pet) and not notes.has("bite"),"no dry bite or leaked slot")
	await Kit.close(self,m)


func test_a_blunt_hit_only_shatters_the_frozen_animal() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,9.2,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"raise",foot_of(f))
	if windy_paid(c,ID,"raise") and t.check(c.pets.size()==1,"a real water guard"):
		var pet: Node3D = c.pets[0]
		var a := pet.global_position+UP*0.24
		pairs_of(m).touch("earth","blunt",a,11.0)
		t.check(not pet.dead and not pet.frozen,"warm water does not shatter")
		pairs_of(m).touch("ice","cold",a)
		f.teleport(pet.global_position+Vector3.RIGHT*0.75,true)
		await Kit.steps(self,HZ/3)
		t.check(pet.frozen and not c.told.has("pressure"),"ice prevents the lunge")
		pairs_of(m).touch("earth","blunt",a,11.0)
		t.check(c.told.has("shattered") and c.pets.is_empty() and not pet.has_meta(&"raised_by"),"a second real counter takes the slot")
	await Kit.close(self,m)


func test_a_wet_lane_can_be_banished_without_removing_water() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.6,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		if t.check(await until(HZ/2,func():return is_instance_valid(c) and c.pets.size()==1),"a single animal from the stream"):
			var pet: Node3D = c.pets[0]
			var a := pet.global_position
			t.check(c.lane.size()>=3 and pairs_of(m).soaked(a),"linked real pools")
			pairs_of(m).touch("psychic","bolt",a+UP*0.24)
			t.check(c.pets.is_empty() and c.told.has("scared") and pairs_of(m).soaked(a),"psychic removes the swimmer alone")
	m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_a_frozen_rune_cannot_claim_the_next_footfall() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.56,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f)+Vector3.LEFT*2.14)
	if windy_paid(c,ID,"rune") and t.check(c.pets.size()==1 and not c.trap.is_empty(),"a live rune with a real eel"):
		var pet: Node3D = c.pets[0]
		var notes: Dictionary = c.told
		var spot: Vector3 = c.trap.at
		pairs_of(m).touch("ice","cold",pet.global_position+UP*0.23)
		if t.check(pet.frozen,"a real frost contact stopped the animal"):
			f.teleport(spot+Vector3.BACK*0.66,true)
			await Kit.steps(self,ceili(float(c.trap.arm)*HZ)+HZ/4)
			t.check(is_instance_valid(c) and not c.trap.is_empty() and not c.trap.has("landing") and pet.prey==0,"neither a footfall nor a target was consumed")
			t.check(not notes.has("sprung") and not notes.has("bite"),"no false trigger on frozen water")
	await Kit.close(self,m)
