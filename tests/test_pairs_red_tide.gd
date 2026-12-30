extends "res://tests/root_floor_kit.gd"
const ID := "red_tide"
const ORDER := "sound+blood"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await windy_ward(ID)


func test_read_the_crossing_and_avoid_a_ward() -> void:
	await friendly_flue(ID,ORDER)
	await terrain_offer(ORDER,"rune")


func test_a_moving_rival() -> void:
	await moving_aperture(ID,ORDER)


func _spill(f: Fighter,pt: Vector3) -> void:
	f.teleport(pt,true)
	await Kit.steps(self,11)
	var before := f.blood
	f.torso.bleed = 0.89
	await Kit.steps(self,HZ/3)
	f.torso.bleed = 0.0
	await Kit.steps(self,HZ/5)
	t.check(f.blood<before,"a measured loss before the cast")


func _tide(case_: String) -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.56,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var a := foot_of(m.wizard(0).f)
	var b := foot_of(f)
	var mid := a.lerp(b,0.51)
	if case_=="behind":
		await _spill(f,b+a.direction_to(b)*1.56)
	elif case_=="cap":
		for u: float in [0.32,0.47,0.62,0.77]:
			await _spill(f,a.lerp(b,u))
	elif case_!="dry":
		await _spill(f,mid)
	f.teleport(b,true)
	await Kit.steps(self,11)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var ledger: Node = c.ledger
		var notes: Dictionary = c.told
		var old: Array = ledger.pool_marks.duplicate()
		if case_!="dry":
			t.check(not old.is_empty(),"the room watched before the first front")
		if case_=="air":
			if t.check(not c.fronts.is_empty(),"a paid pressure front"):
				c.gust(c.fronts.front().at,0.51)
			await Kit.steps(self,HZ)
			t.check(notes.has("dispersed") and hits.is_empty() and not notes.has("lifted"),"air stops the front before the blood")
			t.check(old.all(func(row):return ledger.pool_marks.has(row)),"everything stays down")
		elif t.check(await until(HZ,func():return notes.has("pressure")),"the paid front reaches the torso"):
			var id := f.get_instance_id()
			if case_ in ["dry","behind"]:
				t.check(notes.has("mist") and not notes.has("washed") and not c.stains.has(id),"no retroactive stain")
				t.check(float(Matter.current.read(f.torso).wet)>0.0,"even the first thin mist wets a facing side")
			else:
				if t.check(notes.has("washed") and c.stains.has(id),"one facing stain"):
					var q: Dictionary = c.stains[id]
					t.check(q.p.fighter==f and float(Matter.current.read(q.p).wet)>float(c.cfg.mist_wet),"carried fluid really conducts")
					var count := old.filter(func(row):return not ledger.pool_marks.has(row)).size()
					t.eq(count,int(c.scooped),"only real patches were spent")
					t.check(count>0 and count<=Tuning.i("combo.red_tide.max_pools"),"one finite supply")
					if case_=="cap":
						t.eq(count,Tuning.i("combo.red_tide.max_pools"),"surplus stays on the floor")
					if case_=="rinse":
						c.water(q.p.global_position,0.44)
						t.check(not c.stains.has(id) and float(Matter.current.read(q.p).wet)>0.0,"water washes colour without drying the target")
			await Kit.steps(self,4)
			t.eq(hits.size(),1,"one pressure blow without a separate blood attack")
	await Kit.close(self,m)


func test_carry_an_actual_floor_patch() -> void:
	await _tide("carry")


func test_a_first_mist_on_clean_stone() -> void:
	await _tide("dry")


func test_old_pool_beyond_the_victim_cannot_colour_the_first_hit() -> void:
	await _tide("behind")


func test_each_patch_is_spent_only_once_and_with_a_cap() -> void:
	await _tide("cap")


func test_air_prevents_any_pickup() -> void:
	await _tide("air")


func test_rinse_removes_the_trace_only() -> void:
	await _tide("rinse")


func test_air_after_pickup_drops_red_rain_without_a_second_bill() -> void:
	var m := await lab_match(BOOK[ID],{"foe":"still"})
	await lane(m,6.77,5.0)
	var f := m.wizard(1).f
	var a := foot_of(m.wizard(0).f)
	var b := foot_of(f)
	await _spill(f,a.lerp(b,0.42))
	f.teleport(b,true)
	await Kit.steps(self,11)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var ledger: Node = c.ledger
		var notes: Dictionary = c.told
		var old: Array = ledger.pool_marks.duplicate()
		if t.check(await until(HZ,func():return notes.has("lifted") and not c.fronts.is_empty()),"one paid spill in flight"):
			var at: Vector3 = c.fronts.front().at
			var spent := old.filter(func(row):return not ledger.pool_marks.has(row))
			t.check(not spent.is_empty() and not notes.has("pressure"),"pool gone before the victim")
			c.gust(at,0.51)
			c.gust(at,0.51)
			var falling: Array = c.splashes.filter(func(row):return row.get("fall",false))
			if t.check(notes.has("dispersed") and notes.get("rain")==at and falling.size()==1,"one broken carrier drops one curtain of blood"):
				t.check(falling[0].at==at and falling[0].to.y<at.y,"rain falls below the interrupted wave")
				var shapes := []
				c.paint(shapes)
				t.check(not shapes.is_empty(),"visible droplets remain after the wave")
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("mist") and not notes.has("washed"),"no phantom wetting or body hit")
			t.check(spent.all(func(row):return not ledger.pool_marks.has(row)),"the same blood cannot be spent again")
	await Kit.close(self,m)
