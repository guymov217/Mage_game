extends "res://tests/dark_floor_kit.gd"
const ID := "wielded"
const ORDER := "necromancy+animation"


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


func _bench(m: DuelMatch,at: Vector3) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var b := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	b.has_chunk_model = false
	return b


func _no_chairs(m: DuelMatch,at: Vector3) -> void:
	const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
	for i in 120:
		var item := Stock.nearest(m.court,at,false)
		if item.is_empty():
			break
		Stock.take(item)
	await Kit.steps(self,3)


func _slots(m: DuelMatch,seat: int) -> int:
	var n := 0
	for child: Node in m.court.get_children():
		if not child.is_queued_for_deletion() and child.get_meta(&"raised_by",0)==m.wizard(seat).f.get_instance_id():
			n += 1
	return n


func test_one_armed_swing_spends_both_slots_and_strikes_the_real_body() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.2,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)+Vector3.LEFT*3.37
	var prop := _bench(m,at+Vector3.BACK*1.13)
	var uid := prop.get_instance_id()
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		var bone := cold_arm(m,at+Vector3.FORWARD*0.97)
		if t.check(await until(2*HZ,func():return notes.has("armed")),"a real chair crawls into the wrist"):
			t.check(notes.armed==uid and bone.has_meta(&"ossuary_spent") and _slots(m,0)==2,"one bone and one paid prop")
			t.check(c.weapon.collision_layer!=0 and c.weapon.kg>0.0 and c.weapon.keeper==c.guards[0],"independent solid in a real hand")
			t.check(await until(2*HZ,func():return notes.get("swing")==f.get_instance_id()),"a swept mass-weighted blow")
			t.check(not notes.has("raked") and notes.has("windup"),"a visible windup and no free claw")
			c.retire()
			t.eq(_slots(m,0),0,"the two slots return")
	await Kit.close(self,m)


func test_life_frees_the_guard_but_the_chair_runs_a_last_straight_lane() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.23,5.0)
	var f := m.wizard(1).f
	var at := foot_of(f)+Vector3.LEFT*3.89
	_bench(m,at+Vector3.BACK*1.21)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		cold_arm(m,at+Vector3.FORWARD*0.94)
		if t.check(await until(2*HZ,func():return notes.has("armed")),"a loaded guard"):
			var tool: Node3D = c.weapon
			pairs_of(m).touch("life","bolt",c.guards[0].global_position+UP)
			t.check(notes.has("dust") and notes.has("solo") and c.guards.is_empty() and _slots(m,0)==1,"a loose weapon survives")
			if t.check(await until(HZ,func():return notes.has("heading")),"the chair commits"):
				var axis: Vector3 = tool.axis
				f.teleport(foot_of(f)+Vector3.BACK*2.53,true)
				await Kit.steps(self,5)
				t.check(is_instance_valid(tool) and axis.is_equal_approx(tool.axis),"a sidestep cannot bend a committed run")
				await Kit.steps(self,ceili(HZ*Tuning.f("combo.wielded.solo_s")))
				t.check(not notes.has("charged") and _slots(m,0)==0,"the dodge worked and the chair expired")
	await Kit.close(self,m)


func test_counter_unbinds_only_the_prop_and_leaves_the_skeleton() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.02,5.0)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.43
	_bench(m,at+Vector3.BACK*1.21)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		cold_arm(m,at+Vector3.FORWARD*0.92)
		if t.check(await until(2*HZ,func():return notes.has("armed")),"weapon in a hand"):
			pairs_of(m).touch("necromancy","bolt",c.weapon.global_position)
			t.check(notes.has("unbound") and _slots(m,0)==1 and not c.guards[0].has_meta(&"armed_club"),"only the weapon was unbound")
			t.check(await until(2*HZ,func():return notes.has("raked")),"the empty hand attacks at its shorter reach")
	await Kit.close(self,m)


func test_only_one_free_slot_leaves_the_real_prop_available() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,8.18,5.0)
	for i: int in Tuning.i("duel.max_summons")-1:
		var node := Node.new()
		m.court.add_child(node)
		node.set_meta(&"raised_by",m.wizard(0).f.get_instance_id())
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*3.53
	var prop := _bench(m,at+Vector3.BACK*1.19)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if windy_paid(c,ID,"raise"):
		var notes: Dictionary = c.told
		cold_arm(m,at+Vector3.FORWARD*0.92)
		if t.check(await until(HZ*2,func():return notes.has("risen")),"only the skeleton fits"):
			t.check(notes.has("full") and not notes.has("woke") and is_instance_valid(prop) and not prop.broken,"no silent prop consumption")
	await Kit.close(self,m)


func test_no_furniture_still_leaves_a_real_paid_bone() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.12,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,f.torso.global_position)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(2*HZ,func():return notes.get("bone_receipt")==f.get_instance_id()),"ordinary bone point")
		t.check(not notes.has("woke") and _slots(m,0)==0,"no free weapon")
	await Kit.close(self,m)


func test_coat_club_cannot_hunt_a_second_enemy_after_losing_the_sender() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,2.17,5.0)
	var f := m.wizard(1).f
	var prop := _bench(m,foot_of(f)+Vector3.BACK*1.07)
	var c := await cast_pair(m,BOOK[ID],"imbue",f.torso.global_position,0.17)
	if windy_paid(c,ID,"imbue") and t.check(is_instance_valid(prop) and c.coat>0.0,"a paid sleeve and real material"):
		var me := m.wizard(0).f
		var h := HitEvent.new()
		h.caster_id = f.slot
		h.school = "earth"
		h.kind = "blunt"
		h.velocity = Vector3.LEFT*9.0
		h.mass_kg = 1.0
		HitQueue.current.push(h,me,me.torso,9.0,me.torso.global_position+Vector3.RIGHT*0.1,701,Vector3.LEFT)
		m.court.hits.drain()
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return notes.has("glove")),"the sender has a live furniture reply"):
			var tool: Node3D = c.weapon
			t.check(tool.only_id==f.get_instance_id() and tool._enemy(f),"the actual sender is eligible")
			var original := f.get_instance_id()
			tool.foe = null
			t.check(tool.only_id==original,"losing the tracking pointer keeps the receipt")
			# Even if the combat registry considers the nearby wizard hostile,
			# a different receipt must make it ineligible at contact time.
			tool.only_id = original+1
			t.check(not tool._enemy(f) and tool._find()==null,"a different enemy cannot inherit a paid Imbue")
	await Kit.close(self,m)
