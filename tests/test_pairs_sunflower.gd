extends "res://tests/dark_floor_kit.gd"
const ID := "sunflower"
const ORDER := "life+light"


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


func _watch(m: DuelMatch,at: Vector3,toward: bool) -> void:
	var w := m.wizard(1)
	var d := (at-w.f.torso.global_position).slide(UP).normalized()*(1.0 if toward else -1.0)
	w.face_yaw = atan2(d.x,d.z)
	m.inputs[1].cam.yaw = w.face_yaw


func test_turn_away_from_first_flash_then_face_the_next_without_a_second_control() -> void:
	var m := await duel()
	await lane(m,5.92,5.0)
	var f := m.wizard(1).f
	var id := f.get_instance_id()
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not c.flowers.is_empty()),"a real pod grew a stem"):
			var q: Dictionary = c.flowers[0]
			_watch(m,q.tip,false)
			t.check(await until(HZ,func():return int(q.left)==2),"first flash")
			t.check(not pairs_of(m).blinded(f) and not notes.has("dazzled") and notes.get("revealed")==id,"looking away still receives revealing light")
			_watch(m,q.tip,true)
			t.check(await until(HZ*3,func():return int(q.left)==1),"second flash")
			if t.check(pairs_of(m).blinded(f) and notes.get("dazzled")==id,"first faced flash takes the eyes"):
				var deadline: float = RuneTrap._cc_until[id]
				notes.erase("revealed")
				t.check(await until(HZ*3,func():return notes.has("wilt")),"last pulse and wilt")
				t.check(not pairs_of(m).blinded(f) and notes.get("revealed")==id and deadline==RuneTrap._cc_until[id],"later pulses reveal without taking control again")
				t.check(hits.size()==1,"the three flashes never bill a second body hit")
	await Kit.close(self,m)


func test_fire_blade_or_shadow_can_stop_the_delayed_exposure() -> void:
	for school: String in ["fire","blades","shadow"]:
		var m := await duel()
		await lane(m,5.76,5.0)
		var f := m.wizard(1).f
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return not c.flowers.is_empty()),"a visible warning"):
				var q: Dictionary = c.flowers[0]
				pairs_of(m).touch(school,"cut" if school=="blades" else "bolt",q.tip)
				await Kit.steps(self,HZ)
				t.check(notes.has({"fire":"burnt","blades":"snipped","shadow":"smothered"}[school]) and not notes.has("pulsed") and not pairs_of(m).blinded(f),"the intercepted flower cannot flash")
		await Kit.close(self,m)


func test_flower_head_tracks_a_live_rival_and_the_ring_consumes_one_zone() -> void:
	var m := await duel()
	await lane(m,2.6,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		if t.check(await until(HZ,func():return c.flowers.size()>=3),"several physical stalk positions"):
			var active: Array = pairs_of(m)._alive().filter(func(x):return x.source==me and x.lasting and not x.retired)
			t.check(active.size()==1 and active[0]==c,"all stalks share one zone")
			var q: Dictionary = c.flowers[0]
			var start: Vector3 = q.d
			f.teleport(q.at+Vector3.BACK*1.97,true)
			await Kit.steps(self,HZ/4)
			var tip: Vector3 = q.tip
			var face: Vector3 = q.d
			t.check(not face.is_equal_approx(start) and face.dot(tip.direction_to(f.head.global_position))>0.9,"the head swivels to the exposed enemy")
	await Kit.close(self,m)


func test_flower_light_reveals_an_actual_illusion_even_from_behind() -> void:
	var m := await duel()
	await lane(m,5.98,5.0)
	var f := m.wizard(1).f
	var mask := await cast_pair(m,BOOK["borrowed_scars"],"bolt",f.torso.global_position)
	if windy_paid(mask,"borrowed_scars","bolt"):
		var echo: Dictionary = mask.told
		if t.check(await until(HZ,func():return echo.has("swapped")),"a real false wound veil"):
			# A press in the release grace period is consumed, costing a full
			# second drawing while the actual Borrowed Scars clock keeps running.
			if not t.check(await until(HZ/2,func():return not m.casters[0].in_grace()),"the hand is free before drawing"):
				await Kit.close(self,m)
				return
			var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.16,1)
			if windy_paid(c,ID,"bolt"):
				t.check(is_instance_valid(mask) and mask.echoes.has(f.get_instance_id()),"the same rival still carries the live veil")
				var notes: Dictionary = c.told
				if t.check(await until(HZ,func():return not c.flowers.is_empty()),"the delayed seed reached the veiled rival"):
					_watch(m,c.flowers[0].tip,false)
					t.check(await until(HZ,func():return echo.has("revealed")),"an optical contact stripped the other spell")
					t.check(notes.has("pulsed") and not notes.has("dazzled"),"reveal works independently of blindness")
	await Kit.close(self,m)


func _clear_the_crossing(remove: bool) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,8.25,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var start: int = m.casters[0].events.size()
	var c := await cast_pair(m,BOOK[ID],"raise",Vector3(0,0,5))
	var receipts: Array = m.casters[0].events.slice(start).filter(func(ev: CastEvent):return ev.mana_before>ev.mana_after or ev.blood_debt>0.0)
	if windy_paid(c,ID,"raise") and t.check(receipts.size()==1 and receipts[0]==c.ev,"one paid release from this hand"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not c.flowers.is_empty()),"one exposed raised plant"):
			var plant: Dictionary = c.flowers[0]
			var at: Vector3 = plant.at
			t.check(at.is_finite() and not notes.has("pressure"),"no previous contact")
			if remove:
				c.blade(plant.tip-Vector3.RIGHT,plant.tip+Vector3.RIGHT,0.12)
				t.check(notes.has("snipped") and c.flowers.is_empty(),"the physical counter reached the flower")
			f.teleport(at,true)
			await Kit.steps(self,HZ/3)
			t.check(notes.has("pressure")!=remove,"a cleared field cannot grow a new attack on a late entrant")
			t.eq(hits.size(),0 if remove else 1,"one crossing at the same position")
	await Kit.close(self,m)


func test_clear_a_plant_before_a_late_entry() -> void:
	await _clear_the_crossing(false)
	await _clear_the_crossing(true)
