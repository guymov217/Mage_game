extends "res://tests/clutter_kit.gd"
const ID := "steered_prop"
const ORDER := "animation+telekinesis"


func cast_at(d: CreatureDirector, a: Creature, symbols: Array, form := "bolt") -> Node:
	if form in ["bolt","burst","nova","rune","raise"]:
		var axis := (a.pos()-d.player()).slide(UP).normalized()
		_approach_stock(d.yard,d.player(),axis)
		await Kit.steps(self,2)
	return await super(d,a,symbols,form)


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
	await _moving(ID,ORDER)


func test_bot_opportunities() -> void:
	await friendly_flue(ID,ORDER)
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	_bench(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.12)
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
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","no close response into Ward")
	await Kit.close(self,m)


func test_body_reaches_a_real_creature() -> void:
	var d := await room("alchemy_toad")
	var a: Creature = d.active[0]
	var who := a.get_instance_id()
	var c := await cast_at(d,a,BOOK[ID],"bolt")
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ*4,func():return notes.get("pressure",-1)==who),"actual carrier touched a live toad")
	await shut(d)


func test_full_slots_leave_the_offered_wood_intact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.53,5.0)
	for i: int in Tuning.i("duel.max_summons"):
		var slot := Node.new()
		slot.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
		m.court.add_child(slot)
	var stool := _bench(m,foot_of(m.wizard(0).f)+Vector3.BACK*0.91)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		t.check(c.told.has("full") and c.walkers.is_empty() and not c.told.has("woke"),"capacity is checked before taking the prop")
		t.check(is_instance_valid(stool) and not stool.broken and not stool.is_queued_for_deletion(),"reserved stock stays available")
	await Kit.close(self,m)


func test_empty_arena_has_no_invented_carrier() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,m.wizard(0).f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(notes.has("no_prop") and c.walkers.is_empty() and _slots(m,0)==0,"nothing to wake")
		await Kit.steps(self,HZ)
		t.check(hits.is_empty(),"no late replacement hit")
	await Kit.close(self,m)


func test_rate_limited_turns_and_a_real_mass_at_the_contact() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.47,5.93)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var item := _approach_stock(m.court,foot_of(m.wizard(0).f),Vector3.RIGHT)
	var uid := item.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1,"one charged chair"):
		var b: Node = c.walkers[0]
		var axis: Vector3 = b.axis
		var dt := 1.0/60.0
		b._steer(b.global_position+axis.cross(UP)*2.6,dt)
		var turn := axis.angle_to(b.axis)
		t.check(turn>0.001 and turn<=deg_to_rad(Tuning.f("combo.steered_prop.turn_dps"))*dt+0.0001,"a late sidestep cannot be tracked instantly")
		t.check(b.origin_id==uid and b.items.size()==1 and _slots(m,0)==1,"the nearest offered prop and a single slot")
		var kg: float = b.kg
		var notes: Dictionary = c.told
		if t.check(await until(3*HZ,func():return not hits.is_empty()),"moving prop reaches the foe"):
			t.check(hits[0].h.kind=="blunt" and is_equal_approx(hits[0].h.mass_kg,kg) and hits[0].h.momentum()>0.0,"physical strike retains the item's mass")
			t.check(notes.get("ram")==uid and hits[0].part.fighter==f,"correct owner and actual prop")
	await Kit.close(self,m)


func test_arcane_breaks_a_pin_at_the_prop_and_releases_its_slot() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.5,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(3*HZ,func():return notes.has("pin")),"the live carrier pins at impact"):
			var b: Node = c.walkers[0]
			t.check(b.pressed==f and b.origin_id==notes.brace and b.pressed_at-c.age<=float(c.cfg.hold_s)+0.001,"the actual object braces the target briefly")
			pairs_of(m).touch("arcane","bolt",b.global_position)
			t.check(notes.has("released") and b.pressed==null and _slots(m,0)==0,"no invisible pin or slot remains")
	await Kit.close(self,m)
