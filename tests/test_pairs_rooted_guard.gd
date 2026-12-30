extends "res://tests/clutter_kit.gd"
const ID := "rooted_guard"
const ORDER := "nature+animation"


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
	await _live_clasp(ID,true)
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


func _drop_on(m: DuelMatch,body: Node3D,school: String,kind: String) -> void:
	m.court.solid.spawn({"mat":"stone_pebble","cast":914998,"school":school,"kind":kind,"form":"bolt","caster":m.wizard(1).f,
		"pos":body.global_position+Vector3.UP*0.83,"vel":Vector3.DOWN*28.3,"mass_kg":0.71,"size_m":0.09,"g":0.0,"draw":false})


func test_a_rooted_bench_actually_swings_on_the_wizard_without_pursuit() -> void:
	var m := await duel()
	await lane(m,5.91,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ,func():return notes.has("rooted")),"the root found a bench at the contact"):
			var tool: Node3D = c.walkers.front()
			var planted := tool.global_position
			t.check(_slots(m,0)==1 and c.walkers.size()==1 and tool.material=="wood","one real guard in one summon slot")
			t.check(not is_instance_id_valid(tool.origin_id) or instance_from_id(tool.origin_id).broken,"no second wooden source")
			t.check(await until(HZ*2,func():return notes.has("swat") and hits.size()>=2),"real shin hit followed by a physical board")
			var j := 0.0
			for row: Dictionary in hits:
				j += row.h.momentum()
			t.check(hits.front().h.school=="nature" and hits.back().h.school=="animation" and j<=cap+0.001,"root and returning board share receipt")
			var n := hits.size()
			f.teleport(planted+Vector3.FORWARD*4.19-UP*planted.y,true)
			await Kit.steps(self,HZ)
			t.check(hits.size()==n and tool.global_position.is_equal_approx(planted),"it cannot chase a retreat")
	await Kit.close(self,m)


func test_dodge_the_readable_windup_and_burn_both_seat_and_root() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ*2,func():return notes.has("windup")),"visible warning before swing"):
			var tool: Node3D = c.walkers.front()
			var base := tool.global_position
			var axis: Vector3 = tool.axis
			var out := []
			c.paint(out)
			t.check(out.size()>30 and not notes.has("swat"),"visible planted guard before the paid impact")
			f.teleport(base-axis*1.27-UP*base.y,true)
			await Kit.steps(self,HZ/2)
			t.check(notes.has("ducked") and not notes.has("swat") and axis.is_equal_approx(tool.axis),"no retarget during the swing")
			_drop_on(m,tool,"fire","burn")
			t.check(await until(HZ/2,func():return notes.has("burned")),"real flame took the post")
			t.eq(_slots(m,0),0,"the spent guard gave up the slot")
	await Kit.close(self,m)


func test_capture_transfers_targeting_without_tearing_up_the_post() -> void:
	var m := await duel()
	await lane(m,8.57,5.0)
	var c := await cast_pair(m,BOOK[ID],"nova",m.wizard(1).f.torso.global_position)
	if windy_paid(c,ID,"nova") and t.check(c.walkers.size()==1,"one home post"):
		var tool: Node3D = c.walkers.front()
		var planted := tool.global_position
		var notes: Dictionary = c.told
		var hits := gravity_hits(m,m.wizard(0).f,ORDER)
		_drop_on(m,tool,"necromancy","blunt")
		if t.check(await until(HZ/2,func():return notes.has("seized")),"an opposing necromancer took the stool"):
			t.check(_slots(m,0)==0 and _slots(m,1)==1 and not tool._enemy(m.wizard(1).f),"owner and allegiance moved together")
			t.check(await until(HZ*2,func():return not hits.is_empty()),"former owner now faces the swing")
			t.check(hits.front().h.caster_id==1 and tool.global_position.is_equal_approx(planted),"real captured contact with no movement")
	await Kit.close(self,m)


func test_an_empty_lane_still_has_a_cuttable_root_but_no_invented_wood() -> void:
	var m := await duel()
	await lane(m,6.42,5.0)
	var f := m.wizard(1).f
	await _no_chairs(m,f.torso.global_position)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(await until(HZ,func():return not hits.is_empty()),"root reaches the real shin")
		t.check(notes.has("thorn") and not notes.has("rooted") and _slots(m,0)==0,"empty lane gets no free summon")
	await Kit.close(self,m)


func test_neither_root_direction_steals_a_piece_from_another_hand() -> void:
	var m := await duel()
	await lane(m,7.28,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	await _no_chairs(m,me.torso.global_position)
	var chair := _bench(m,foot_of(me)+Vector3.FORWARD*1.12)
	chair.set_meta(&"ord_tk_held",f.get_instance_id())
	await Kit.steps(self,3)
	var supply := preload("res://scripts/duel/pairs/hedge_charge.gd")
	t.check(supply.supply(m.court,me.torso.global_position).is_empty(),"the other order cannot take the held chair")
	var c := await cast_pair(m,BOOK[ID],"nova",f.torso.global_position)
	if windy_paid(c,ID,"nova"):
		t.check(is_instance_valid(chair) and not chair.broken and c.walkers.is_empty() and _slots(m,0)==0,"no stolen post or spare seat")
		chair.remove_meta(&"ord_tk_held")
		t.check(supply.supply(m.court,me.torso.global_position).get("body")==chair,"a physically released seat becomes eligible")
	await Kit.close(self,m)
