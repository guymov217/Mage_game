extends "res://tests/clutter_kit.gd"
const ID := "prop_drop"
const ORDER := "gravity+animation"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await sky_ward(ID)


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


func test_full_warning_levitation_roof_and_step() -> void:
	await gravity_warning(ID,ORDER)


func _case(mode: String) -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var me := m.wizard(0).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one fixed site"):
		var notes: Dictionary = c.told
		var q: Dictionary = c.marks.front()
		var item: Node = q.item.body
		var id := item.get_instance_id()
		t.check(id==q.id and _slots(m,0)==0 and not item.is_queued_for_deletion(),"no stock or slot spent on preview")
		if mode=="full":
			var old := []
			for i: int in Tuning.i("duel.max_summons"):
				var busy := Node.new()
				busy.set_meta(&"raised_by",me.get_instance_id())
				m.court.add_child(busy)
				old.append(busy)
			await Kit.steps(self,HZ)
			t.check(notes.has("full") and not notes.has("awake") and hits.is_empty(),"a new reservation defeats the drop")
			t.check(is_instance_valid(item) and old.all(func(p):return is_instance_valid(p) and not p.is_queued_for_deletion()),"neither the original item nor a prior summon was evicted")
		elif mode=="lost":
			if item is Breakable:
				item.away()
			else:
				item.queue_free()
			await Kit.steps(self,HZ)
			t.check(notes.has("lost") and not notes.has("awake") and _slots(m,0)==0 and hits.is_empty(),"no re-roll to a second bench")
		else:
			if t.check(await until(HZ*2,func():return notes.has("awake")),"landing and awakening"):
				t.check(_slots(m,0)==1 and notes.awake==id and c.walker.origin_id==id,"the original piece kept its identity")
				if mode=="seize":
					c.felt("necromancy",c.walker.global_position,0.59,1.0,c.ev.tip)
					await Kit.steps(self,5)
					t.check(_slots(m,0)==0,"an unowned area contact frees the seat")
				else:
					await Kit.steps(self,HZ)
					if t.check(hits.size()==1,"a dropped prop cannot hit the same occupant twice"):
						t.check(hits[0].h.get_meta(&"origin_piece",0)==id,"the real bench landed")
	await Kit.close(self,m)


func test_a_new_reservation_does_not_evict_anyone() -> void:
	await _case("full")


func test_a_destroyed_chair_cannot_be_replaced_during_the_warning() -> void:
	await _case("lost")


func test_one_item_one_summon_and_one_physical_strike() -> void:
	await _case("land")


func test_necromancy_ends_the_guard_and_frees_one_seat() -> void:
	await _case("seize")


func test_above_beats_floor_and_heavier_beats_nearer() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var mid := foot_of(f)
	var small := _bench(m,mid+Vector3(0.13,2.11,0.71))
	var large := _bench(m,mid+Vector3(0.12,2.16,-0.91))
	small.litres_total = 0.43
	large.litres_total = 16.1
	await Kit.steps(self,2)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.marks.size()==1,"one mark"):
		t.check(c.marks.front().id==large.get_instance_id(),"the heaviest genuine overhead candidate won")
	await Kit.close(self,m)


func test_overhead_winner_survives_through_the_physical_receipt() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.32,5.0)
	var f := m.wizard(1).f
	var mid := foot_of(f)
	var small := _bench(m,mid+Vector3(0.13,2.11,0.71))
	var large := _bench(m,mid+Vector3(0.12,2.16,-0.91))
	small.litres_total = 0.43
	large.litres_total = 16.1
	var uid := large.get_instance_id()
	await Kit.steps(self,2)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("awake") and not hits.is_empty()),"one falling chair and one physical hit"):
			t.check(notes.offered==uid and notes.awake==uid and hits[0].h.get_meta(&"origin_piece",0)==uid,"same heavy candidate, warning, impact and walker")
			t.check(is_instance_valid(small) and not small.broken and (not is_instance_valid(large) or large.broken),"no substitution and the lighter prop remains")
	await Kit.close(self,m)
