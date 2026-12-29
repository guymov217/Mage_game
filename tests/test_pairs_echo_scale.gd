extends "res://tests/time_scale_kit.gd"
const ID := "echo_scale"
const ORDER := "size+time"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt", "burst", "beam", "wall", "nova", "rune", "raise", "imbue"], ORDER + " endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_coat_sender_identity_and_bystander() -> void:
	await windy_sleeve(ID)
	await windy_beast(ID, false)
	await windy_beast(ID, true)


func test_bot_opportunities() -> void:
	await time_scale_bot(ORDER)
	await friendly_lens(ID, ORDER)


func test_motion_while_the_rod_fires() -> void:
	await moving_lens(ID,ORDER)


func test_fixed_second_footprint_has_one_shared_budget() -> void:
	for mode in ["stay","step","chaos","small"]:
		var m := await lab_match(BOOK[ID])
		await lane(m,4.16,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		var aim := f.torso.global_position
		var c := await small_cast(m,ID,aim) if mode=="small" else await cast_pair(m,BOOK[ID],"bolt",aim)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			var cap: float = c.budget
			if t.check(await until(HZ,func():return notes.has("recorded")),"one real lens contact"):
				var centre: Vector3 = notes.recorded
				t.eq(float(notes.future)>float(notes.scale_hit),mode!="small","recorded flight grows or contracts according to winding")
				await Kit.steps(self,HZ/4)
				t.check(hits.size()==1 and not notes.has("rang"),"full warning before the second impulse")
				var place := Vector3(centre.x,0.0,centre.z)
				if mode=="step":
					place += Vector3.FORWARD*3.5
				elif mode=="chaos":
					pairs_of(m).touch("chaos","bolt",centre)
				f.teleport(place,true)
				await Kit.steps(self,HZ)
				var twice: bool = mode in ["stay","small"]
				t.eq(hits.size(),2 if twice else 1,"an occupied spot alone replays")
				var total := 0.0
				for row: Dictionary in hits:
					total += row.h.momentum()
				t.check(total<=cap+0.01 and notes.has("replay")==twice,"no duplicated damage budget")
				t.eq(notes.has("scrambled"),mode=="chaos","only Chaos deletes the warning")
		await Kit.close(self,m)


func test_recall_uses_the_paid_floor_contact_not_a_new_aim_or_a_repeated_payment() -> void:
	var m := await lab_match(BOOK[ID], {"foe":"still"})
	await lane(m, 8.6, 5.0)
	var cs: Caster = m.casters[0]
	var first := await cast_pair(m, BOOK[ID], "bolt", Vector3(0.0, 0.0, 5.0))
	if not windy_paid(first, ID, "bolt") or not t.check(cs.has_meta(&"ord_previous_place"), "remember a real paid contact"):
		await Kit.close(self, m)
		return
	var saved: Dictionary = cs.get_meta(&"ord_previous_place")
	var pos: Vector3 = first.ev.lock_point
	t.check((saved.point as Vector3).is_equal_approx(pos), "remember only the point under the crosshair at fire")
	t.check(first.ev.fired_at >= first.ev.time and is_equal_approx(first.ev.out_time, first.ev.fired_at), "bolt really left the wand after the draw")
	t.check(is_equal_approx(float(saved.time), first.ev.fired_at), "use the actual fire clock, not the draw completion")
	print("ECHO RECALL draw=",first.ev.time," fired=",first.ev.fired_at," saved=",saved.time)
	await Kit.steps(self, 2 * HZ)
	var paid_at := cs.events.size()
	var c := await cast_pair(m, BOOK[ID], "imbue", m.wizard(1).f.torso.global_position, 0.16)
	if windy_paid(c, ID, "imbue") and t.check(c.ev.has_meta(&"ord_previous_place") and c.told.has("recall"), "the hook remembers the first point"):
		var record: Dictionary = c.told
		var expected: Vector3 = record.recall
		t.check(expected.slide(Vector3.UP).distance_to(pos.slide(Vector3.UP)) < 0.08 and expected.distance_to(m.wizard(1).f.torso.global_position) > 1.8, "no automatic retargeting")
		t.check(await until(2 * HZ, func(): return record.has("rang")), "one visible and delayed new footprint")
		var paid := cs.events.slice(paid_at).filter(func(e: CastEvent): return e.mana_before > e.mana_after or e.blood_debt > 0.0)
		t.check(paid.size() == 1 and paid.front().spec.form == "imbue" and not record.has("replay"), "no extra paid release and no hit across the room")
	await Kit.close(self, m)
