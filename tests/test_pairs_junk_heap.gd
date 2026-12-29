extends "res://tests/clutter_kit.gd"
const ID := "junk_heap"
const ORDER := "telekinesis+animation"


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
		t.eq(offer.call(),"wall","moving lane")
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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


func test_one_slot_and_live_shedding_leave_reusable_debris() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.45,5.0)
	var at := foot_of(m.wizard(0).f)
	_bench(m,at+Vector3.FORWARD*1.03)
	_bench(m,at+Vector3.RIGHT*1.55+Vector3.BACK*0.91)
	var c := await cast_pair(m,BOOK[ID],"bolt",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1 and c.walkers[0].items.size()>1,"several objects form one heap"):
		var body: Node = c.walkers[0]
		var before: int = body.items.size()
		var kg: float = body.kg
		var reach: float = body.reach
		var uid: int = body.items[-1].id
		t.eq(_slots(m,0),1,"one summon slot regardless of piece count")
		var shard := SolidPieces.Piece.new()
		shard.caster = m.wizard(1).f
		shard.cast = c.cast_id+41
		shard.id = 4471
		shard.school = "blades"
		var witness := {"collider":body,"first":true,"J":0.81,"speed":0.4}
		body._hit(shard,witness)
		body._hit(shard,witness)
		t.check(body.items.size()==before-1 and body.kg<kg and body.reach<reach,"one distinct impact removes one real contribution")
		var piece: Breakable.Piece = c.told.loose
		t.check(piece.is_in_group(&"ammo") and piece.get_meta(&"origin_piece")==uid and piece.mass>0.0,"shed piece has its own physical identity")
		for j: int in before-1:
			shard.id += 1
			body._hit(shard,witness)
		t.check(c.told.has("collapsed") and body.dead and _slots(m,0)==0,"last piece falls, slot released")
	await Kit.close(self,m)


func test_necromancy_captures_the_one_body_without_duplication() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.94,5.0)
	var enemy := m.wizard(1).f
	var caster := m.wizard(0).f
	var hits := gravity_hits(m,caster,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",enemy.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1,"one material actor"):
		var body: Node = c.walkers[0]
		var shard := SolidPieces.Piece.new()
		shard.cast = c.cast_id+33
		shard.id = 1854
		shard.school = "necromancy"
		shard.caster = enemy
		body._hit(shard,{"first":true,"collider":body,"J":0.35})
		t.check(body.pilot==enemy and _slots(m,0)==0 and _slots(m,1)==1 and c.source==caster,"one switched slot and original payer preserved")
		if t.check(await until(3*HZ,func():return not hits.is_empty()),"turncoat reaches the former owner"):
			t.eq(hits[0].h.caster_id,enemy.slot,"new controller receives the blow credit")
	await Kit.close(self,m)


func test_arcane_opens_the_lift_and_drops_all_pieces() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,7.61,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.walkers.size()==1,"live rising heap"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("arcane","bolt",c.walkers[0].global_position)
		t.check(notes.has("broken") and notes.has("loose") and _slots(m,0)==0,"the material falls and frees its slot")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty(),"no impact after the hand opens")
	await Kit.close(self,m)
