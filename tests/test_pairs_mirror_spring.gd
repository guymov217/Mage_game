extends "res://tests/dark_floor_kit.gd"
const ID := "mirror_spring"
const ORDER := "illusion+water"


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
		t.eq(offer.call(),"bolt","far approach")
		foe.ward = true
		t.eq(offer.call(),"","do not spend the Bolt on a ward")
		foe.ward = false
		foe.pos = me.pos+Vector3.LEFT*5.0
		t.eq(offer.call(),"beam","near still opportunity")
		foe.vel = Vector3.RIGHT*4.1
		t.eq(offer.call(),"wall","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_real_body_contact_in_a_creature_room() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.get("pressure",-1)==who),"physical contact on a live toad")
	await shut(d)


func test_dry_stone_has_one_reflection_and_one_real_contact() -> void:
	var m := await lab_match(BOOK[ID])
	# A dry lane has no metal within mirror_m either: the court's bronze bells (z=2.45) are real mirrors for this spell.
	await lane(m,6.13,5.5)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(notes.get("orbs")==2 and c.thrown.size()==1 and c.mirrors.size()==1,"one image in a dry lane")
		if t.check(await until(2*HZ,func():return notes.has("pool") and not hits.is_empty()),"the real water splashed"):
			t.check(c.ponds.size()==1 and hits.size()==1 and hits[0].part==notes.washed and notes.washed.fighter==f,"only the paid orb wetted its victim")
			t.check(hits[0].h.momentum()>=Tuning.f("combo.min_body_impact") and float(Matter.current.read(notes.washed).wet)>0.01,"real mass and real soaked cloth")
	await Kit.close(self,m)


func _reflectors(m: DuelMatch) -> Array:
	var origin := foot_of(m.wizard(0).f)
	var target := foot_of(m.wizard(1).f)
	var floor_: Node = pairs_of(m).water_floor
	var first: Dictionary = floor_.lay(origin.lerp(target,0.35),0.52,3.5)
	var second: Dictionary = floor_.lay(origin.lerp(target,0.72),0.52,3.5)
	if not second.is_empty():
		floor_.contact("ice",second.at,0.27)
	return [first,second]


func test_real_water_and_ice_supply_the_two_extra_images() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.34,5.0)
	var f := m.wizard(1).f
	var surfaces := _reflectors(m)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.mirrors.size()==3 and c.thrown.size()==1,"four paths and only one body"):
		var kinds := []
		for q: Dictionary in c.mirrors:
			kinds.append(q.kind)
		t.check("water" in kinds and "ice" in kinds and surfaces[1].chill>0.0,"a reflection rose from each kind")
		var first: Dictionary = c.mirrors[0]
		await Kit.steps(self,3)
		t.check(first.at.y>first.a.y and c.thrown.size()==1 and c.ponds.is_empty(),"a mirrored arc rose without depositing a wet decoy")
	await Kit.close(self,m)


func test_light_can_reveal_the_paid_orb_without_stopping_it() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.63,5.0)
	var f := m.wizard(1).f
	_reflectors(m)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(not c.mirrors.is_empty(),"a moving reflection"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("light","bolt",c.mirrors[0].at)
		t.check(notes.has("revealed") and c.mirrors.is_empty() and c.thrown[0].in_flight(),"Light revealed the live orb")
		t.check(await until(HZ,func():return hits.size()==1 and notes.get("pressure")==f.get_instance_id()),"the sole remaining trajectory still landed")
	await Kit.close(self,m)


func test_three_dripping_copies_release_only_their_own_disguise() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.45,5.0)
	var c := await cast_pair(m,BOOK[ID],"imbue",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"imbue") and t.check(c.doubles.images.size()==3,"three translated poses"):
		var skin: Node3D = c.doubles.images[0]
		t.check(skin.visible and skin._caster==c.source and not skin is CollisionObject3D,"the image has the paid mage's appearance and no hitbox")
		pairs_of(m).touch("light","bolt",skin.global_position)
		t.check(c.doubles.images.is_empty() and c.coat>0.0,"the visible bluff was lost but the physical coat is unspent")
	await Kit.close(self,m)
