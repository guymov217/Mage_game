extends "res://tests/clutter_kit.gd"
const ID := "force_guard"
const ORDER := "arcane+animation"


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
	await _moving(ID,ORDER)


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
		t.eq(offer.call(),"rune","ground crossing")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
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


func _launch(m: DuelMatch,a: Vector3,b: Vector3,number: int,school := "earth",force := 3.1) -> SolidPieces.Piece:
	var p := SpellPhysics.bolt({"cast":number,"school":school,"from":a,"to":b,"size":1,"charge":1.0,"caster":m.wizard(1).f,"draw":false,"speed":17.8,"J":force})
	if p!=null:
		p.g = 0.0
	return p


func test_actual_cover_steps_into_the_lane_and_stops_the_return_bolt_without_attacking() -> void:
	var m := await duel()
	await lane(m,6.19,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.entry.has("body"),"a real piece is reserved"):
		var id: int = c.entry.body.get_instance_id()
		var hp: float = c.entry.body.hp
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("planted")),"the guard planted across the lane"):
			t.check(notes.woke==id and notes.reserve==hp and c.port.hp==hp and _slots(m,0)==1,"original piece, full source health, one slot")
			var a := f.torso.global_position
			var b := me.torso.global_position
			var shot := _launch(m,a+a.direction_to(b)*0.82,b,30128)
			t.check(shot!=null and await until(HZ,func():return notes.get("intercepted",0)==30128),"the collision body took an actual incoming missile")
			t.check(hits.size()==1 and float(notes.get("remaining",INF))<hp and not notes.has("ram"),"the guard absorbs damage and never counters")
	await Kit.close(self,m)


func test_a_real_necromancy_shot_retires_the_body_and_releases_its_slot() -> void:
	var m := await duel()
	await lane(m,6.37,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("planted")),"one porter stands"):
			var a := f.torso.global_position
			var b: Vector3 = c.port.global_position
			_launch(m,a+a.direction_to(b)*0.81,b,30129,"necromancy")
			t.check(await until(HZ,func():return notes.has("unbound")),"necromancy touched the moving guard")
			t.check(_slots(m,0)==0,"the seat is immediately available")
	await Kit.close(self,m)


func test_a_full_roster_or_lost_reservation_cannot_wake_a_substitute() -> void:
	for full: bool in [true,false]:
		var m := await duel()
		await lane(m,7.31,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt") and t.check(c.entry.has("body"),"one reserved bench"):
			var notes: Dictionary = c.told
			var b: Breakable = c.entry.body
			if full:
				for i: int in Tuning.i("duel.max_summons"):
					var seat := Node.new()
					seat.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
					m.court.add_child(seat)
			else:
				b.away()
			await Kit.steps(self,HZ)
			t.check(notes.has("pressure") and notes.has("full" if full else "lost") and not notes.has("woke"),"the Arcane body still shoves, but the furniture does not wake")
			if full:
				t.check(not b.broken and b.collision_layer!=0,"no furniture spent on a failed slot")
		await Kit.close(self,m)


func test_a_second_angle_passes_while_the_guard_has_to_walk_around() -> void:
	var m := await duel()
	await lane(m,5.93,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("planted")),"the first angle is covered"):
			var start: Vector3 = c.port.global_position
			var axis := (f.torso.global_position-me.torso.global_position).slide(UP).normalized()
			var flank := foot_of(me)+axis.cross(UP)*3.44
			f.teleport(flank,true)
			var seen := SpellPhysics.beam_contact(flank+UP*1.19,me.torso.global_position,f)
			t.check(seen.get("collider")!=c.port,"the guard covers only one lane")
			await Kit.steps(self,HZ/5)
			t.check(c.port.global_position.distance_to(start)>0.06 and c.port.global_position.distance_to(start)<1.36,"the new lane costs real walking time")
			c.retire()
			t.check(_slots(m,0)==0,"removing the spell removes its guard")
	await Kit.close(self,m)


func test_full_roster_keeps_force_ram_available_and_removes_the_guard_from_bot_plans() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,7.34,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"the bot sees the available furniture"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var offer := func() -> Array:
			var can := []
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair in [ORDER,"animation+arcane"] and row.form=="bolt":
					can.append(row.pair)
			return can
		t.check(ORDER in offer.call() and "animation+arcane" in offer.call(),"both options offered with furniture and slots")
		for i: int in Tuning.i("duel.max_summons"):
			var seat := Node.new()
			seat.set_meta(&"raised_by",m.wizard(1).f.get_instance_id())
			m.court.add_child(seat)
		t.check(ORDER not in offer.call() and "animation+arcane" in offer.call(),"only the moving guard needs a summon slot")
	await Kit.close(self,m)
