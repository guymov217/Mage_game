extends "res://tests/clutter_kit.gd"
const ID := "furniture_door"
const ORDER := "animation+space"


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
		t.eq(offer.call(),"wall","ground crossing")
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


func _box(m: DuelMatch,at: Vector3) -> Breakable:
	var b := _bench(m,at)
	b.model = "hub_crate"
	return b


func _furniture(m: DuelMatch,f: Fighter,count: int,open_lane := false) -> Array:
	for b: Breakable in Breakable.all:
		if is_instance_valid(b) and m.court.is_ancestor_of(b) and b.kind in ["wood","straw","bronze","paper","iron"]:
			b.set_meta(&"ord_woken_prop",self)
	var me := m.wizard(0).f
	# The -Z bank crosses the marble column at (3, 3.5) on the trip back.
	var entry := Vector3.RIGHT*0.64+Vector3.BACK*1.12 if open_lane else Vector3.FORWARD*1.1
	var side := Vector3.BACK if open_lane else Vector3.FORWARD
	var boxes := [_box(m,foot_of(me)+entry)]
	if count>=2:
		boxes.append(_box(m,foot_of(f)+side*3.82))
	if count>=3:
		boxes.append(_box(m,foot_of(f)+Vector3.RIGHT*2.48))
	return boxes


func test_the_nearest_chest_charges_and_the_farthest_available_one_ejects() -> void:
	var m := await duel()
	await lane(m,5.97,5.0)
	var f := m.wizard(1).f
	var boxes := _furniture(m,f,3,true)
	await Kit.steps(self,3)
	var entry_id: int = boxes[0].get_instance_id()
	var outlet_id: int = boxes[1].get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.eq(c.prop.id,entry_id,"the nearest real container charged")
		if t.check(await until(HZ*2,func():return notes.has("door")),"an actual second door"):
			t.eq(notes.door,outlet_id,"farthest available chest")
			var q: Dictionary = c.trips[0]
			if t.check(await until(HZ,func():return notes.has("ejected")),"the same body reappeared"):
				t.check(foot_of(f).distance_to(q.to)<0.7 and hits.size()==1 and notes.tumble<0.5,"same victim and one short fall")
				t.check(is_instance_valid(boxes[1]) and is_instance_valid(boxes[2]) and not boxes[1].broken and not boxes[2].broken,"the outlet and other container both survive")
	await Kit.close(self,m)


func test_only_one_chest_still_hits_but_cannot_forge_a_destination() -> void:
	var m := await duel()
	await lane(m,6.13,5.0)
	var f := m.wizard(1).f
	var only := _furniture(m,f,1,true)
	var only_id: int = only[0].get_instance_id()
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var chosen_id: int = c.prop.get("id",0)
		await Kit.steps(self,HZ*2)
		t.check(chosen_id==only_id and notes.has("alone") and hits.size()==1 and not notes.has("ejected") and not notes.has("tumble"),"one ordinary charge remains")
	await Kit.close(self,m)


func test_new_obstruction_or_a_seal_cancels_the_delayed_trip_only() -> void:
	for counter: String in ["seal","remove"]:
		var m := await duel()
		await lane(m,6.23,5.0)
		var f := m.wizard(1).f
		var boxes := _furniture(m,f,2,true)
		var outlet_id: int = boxes[1].get_instance_id()
		await Kit.steps(self,3)
		var hits := gravity_hits(m,f,ORDER)
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ*2,func():return notes.has("door")),"the path opened"):
				if not t.check(notes.door==outlet_id and is_instance_valid(boxes[1]),"the original exit remains live before the counter"):
					await Kit.close(self,m)
					continue
				if counter=="seal":
					pairs_of(m).touch("arcane","blunt",c.trips[0].lip)
				else:
					boxes[1].away()
				await Kit.steps(self,HZ)
				t.check(notes.has("sealed" if counter=="seal" else "lost") and not notes.has("ejected") and hits.size()==1,"a vanished destination cannot eject")
		await Kit.close(self,m)


func test_necromancy_takes_the_actual_charging_crate_before_either_effect() -> void:
	var m := await duel()
	await lane(m,6.74,5.0)
	var f := m.wizard(1).f
	_furniture(m,f,2)
	await Kit.steps(self,3)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("charges")),"the waking charge"):
			var p: SolidPieces.Piece = c.thrown[0]
			pairs_of(m).touch("necromancy","blunt",p.pos)
			await Kit.steps(self,HZ)
			t.check(notes.has("seized") and hits.is_empty() and not notes.has("door"),"no charge or transfer after seizure")
	await Kit.close(self,m)


func test_both_space_animation_orders_need_prop_stock_before_bot_selection() -> void:
	var m := await duel({"foe":"bot","bot_tier":5})
	await lane(m,8.1,5.0)
	if t.check(await until(HZ,func():return m.bot._pairs!=null),"the bot has the book"):
		m.bot.set_physics_process(false)
		var me := BotEyes.self_state(m.wizard(1),m.casters[1])
		var foe := {"pos":me.pos+Vector3.LEFT*8.6,"vel":Vector3.ZERO,"slot":0,"airborne":false,"down":false,"drawing":false,"ward":false}
		var bolt := func(order: String) -> bool:
			for row: Dictionary in m.bot._pairs.reasons(me,foe):
				if row.pair==order and row.form=="bolt":
					return true
			return false
		await _no_chairs(m,me.pos)
		t.check(not bolt.call(ORDER) and not bolt.call("space+animation"),"no plan can deliver an absent item")
		_box(m,foot_of(m.wizard(1).f)+Vector3.BACK*1.16)
		await Kit.steps(self,3)
		t.check(bolt.call(ORDER) and bolt.call("space+animation"),"a real visible crate makes both orders possible")
	await Kit.close(self,m)
