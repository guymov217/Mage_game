extends "res://tests/volta_draw_kit.gd"
const ID := "prismatic_chain"
const ORDER := "lightning+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await volta_ward(ID,ORDER)


func test_read_the_crossing_and_avoid_a_ward() -> void:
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
		t.eq(offer.call(),"wall","screen a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"nova","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	volta_seed(m,ORDER,"metal")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var ci := m.court.caster
	aim_at(m,f.torso.global_position)
	await draw_until(m.court,m.casters[0],BOOK[ID],"bolt",func(first: int) -> Stroke: return pair_stroke(m,BOOK[ID],"bolt",0.24,first))
	if t.check(ci.charged(),"the ordinary duel has a charged Bolt"):
		for p: VoxelPart in f.parts:
			if is_instance_valid(p) and not p.missing and not p.severed and not p.freeze:
				p.apply_central_impulse(Vector3.LEFT*p.mass*1.48)
		await Kit.steps(self,2)
		t.check(f.torso.linear_velocity.slide(Vector3.UP).length()>0.28,"the rival moved before release")
		aim_at(m,f.torso.global_position)
		await tap(m.court,ci.wand_hand())
		await Kit.steps(self,1)
		var c: Node = pairs_of(m).last
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			t.check(await until(HZ,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	volta_audit(ORDER)


func test_two_paid_conductors_reveal_new_cards_and_time_holds_only_the_first() -> void:
	for mode: String in ["fresh","time","earth"]:
		# Production auto-attachment is two-seat only. This local training
		# fixture isolates the four actual bodies and a real paid hand.
		var m := DuelMatch.start(self,{"arena":"lake","mode":"bot","foe":"bot","training":true,"players":4,"teams":true,"headless":true,"seed":7,"local_slot":0})
		for ci: CasterInput in m.inputs:
			ci.human = false
			ci.frame_clock = true
			if is_instance_valid(ci.cam):
				ci.cam.frame_clock = true
		m.inputs[0].press(m.inputs[0].wand_hand())
		m.inputs[0].unpress(m.inputs[0].wand_hand())
		if t.check(await Kit.wait_phase(self,m,"fight",240),"all four active bows"):
			for bot: DuelBot in m.training_bots:
				bot.set_physics_process(false)
			var fixture := Pairs.Rooms.Duel.new()
			fixture.court = m.court
			fixture.duel = m
			var manager := Pairs._join(m.court,fixture)
			t.check(is_instance_valid(manager) and manager.live(),"explicit local four-body test fixture")
			await Kit.steps(self,48)
			m.casters[0].symbols = BOOK[ID].duplicate()
			m.wizard(0).f.teleport(Vector3(-3.21,0.0,4.25),true)
			var partner := m.wizard(1).f
			var enemy := m.wizard(2).f
			partner.teleport(Vector3(0,0,2.1),true)
			enemy.teleport(Vector3(0.0,0.0,4.25),true)
			var guest := m.wizard(3).f
			guest.teleport(Vector3(0,0,7.34),true)
			guest.set_armor_pieces(["lorica"])
			partner.set_armor_pieces(["lorica"])
			await Kit.steps(self,38)
			volta_seed(m,ORDER,"metal")
			var lead := gravity_hits(m,enemy,ORDER)
			var jumps := gravity_hits(m,guest,ORDER)
			var allied := gravity_hits(m,partner,ORDER)
			var c := await cast_pair(m,BOOK[ID],"bolt",enemy.torso.global_position,0.23,1)
			if windy_paid(c,ID,"bolt"):
				var notes: Dictionary = c.told
				if t.check(await until(HZ/4,func():return lead.size()==1 and not c.turns.is_empty()),"a first body opened a jump"):
					volta_paid(c,ORDER)
					if mode!="fresh":
						pairs_of(m).touch(mode,"bolt",c.turns[0].root.at)
					await Kit.steps(self,HZ/2)
					t.check(allied.is_empty() and notes.orders[0]=="metal","real hostile first contact, no friendly current")
					if mode=="earth":
						t.check(notes.has("grounded") and jumps.is_empty() and notes.orders.size()==1,"a grounded segment draws nothing")
					elif t.check(not jumps.is_empty() and notes.orders.size()>=2,"the second body really joined"):
						t.eq(notes.orders[1]==notes.orders[0],mode=="time","only Time can force the first payload twice")
		await Kit.close(self,m)


func test_false_trace_never_swaps_the_paid_contact_or_pays_twice() -> void:
	var m := await duel()
	await lane(m,6.18,5.0)
	volta_seed(m,ORDER,"water","bolt",true)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		if t.check(await until(HZ,func():return not hits.is_empty()),"native water arc"):
			t.check(hits.front().part.fighter==f,"the quoted arc landed on the original robe wearer")
			volta_paid(c,ORDER)
			t.check(c.ticket.tickets[0].hint!="water" and c.draws.front()=="water","the noisy clue does not swap reality")
			t.check(c.plays.front().told.has("jolts") and notes.has("pressure"),"one native jolt and a real opponent")
			t.check(c.plays.front().get_meta(&"rolled_arrival",false),"direct contact without releasing a second bolt")
	await Kit.close(self,m)


func test_a_held_arc_rerolls_only_for_actual_contacts_under_the_same_budget() -> void:
	var m := await duel()
	await lane(m,5.27,5.0)
	volta_seed(m,ORDER,"metal","beam")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		var cap: float = c.budget
		if t.check(await until(HZ*2,func():return notes.get("orders",[]).size()>1 and hits.size()>1),"held contact changed the actual attack"):
			t.check(notes.orders[0]!=notes.orders[1],"no replacement in an unlocked chain")
			volta_paid(c,ORDER)
		m.court.caster.unpress(m.court.caster.wand_hand())
		await Kit.steps(self,HZ/3)
		var used := 0.0
		for hit: Dictionary in hits:
			used += hit.h.momentum()
		t.check(used>0.0 and used<=cap+0.002,"all actual entries share the same per-body allowance")
	await Kit.close(self,m)


func test_an_untriggered_rune_accepts_time_and_keeps_the_order_visible() -> void:
	var m := await duel()
	await lane(m,5.83,5.0)
	volta_seed(m,ORDER,"air","rune")
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f),0.23,1)
	if windy_paid(c,ID,"rune") and t.check(not c.trap.is_empty(),"a genuine armed trap"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",c.trap.at)
		t.check(c.locked and notes.has("locked") and hits.is_empty(),"the clock fixes the unopened draw")
		if t.check(await until(HZ*2,func():return not hits.is_empty()),"first paid gust reached the ankle"):
			t.check(c.draws.front()=="air" and c.plays.front().told.has("blast"),"native air physically moves the entrant")
	await Kit.close(self,m)


func test_an_armed_rune_never_rolls_a_lost_piece_of_metal() -> void:
	var m := await duel()
	await lane(m,6.14,5.0)
	var me := m.wizard(0).f
	var f := m.wizard(1).f
	var a := me.torso.global_position
	var d := a.direction_to(f.torso.global_position).slide(UP).normalized()
	var box := BoxShape3D.new()
	box.size = Vector3(0.18,0.21,0.21)
	var dish := Breakable.make(m.court,"ac_low_wall","iron",a+d*1.34+d.cross(UP)*0.19,0.0,box,Vector3.ZERO,[],{},false,0.31)
	dish.has_chunk_model = false
	await Kit.steps(self,3)
	volta_seed(m,ORDER,"air","rune")
	var c := await cast_pair(m,BOOK[ID],"rune",foot_of(f),0.23,1)
	if windy_paid(c,ID,"rune"):
		t.check("animation" in c.ticket.deck and "animation" in c._available(d),"real conductor in the quoted hand")
		dish.set_meta(&"ord_tk_held",m.wizard(1))
		t.check("animation" not in c._available(d) and "animation" in c.ticket.deck,"a later claim affects live options only")
		var notes: Dictionary = c.told
		t.check(await until(HZ*2,func():return notes.has("pressure")),"the paid air strike still reaches the entrant")
		t.check(not notes.get("orders",[]).is_empty() and notes.orders.front()=="air" and is_instance_valid(dish) and not dish.is_queued_for_deletion(),"neither a reroll nor a stolen pan")
		dish.remove_meta(&"ord_tk_held")
	await Kit.close(self,m)


func test_legacy_lightning_contacts_reuse_one_physical_entry() -> void:
	for id: String in ["fire","ice","telekinesis","blades","earth"]:
		var m := await duel()
		await lane(m,6.18,5.0)
		var target := m.wizard(1).f
		volta_seed(m,ORDER,id)
		var hits := gravity_hits(m,target,ORDER)
		var count: int = pairs_of(m).serial
		var c := await cast_pair(m,BOOK[ID],"bolt",target.torso.global_position,0.23,1)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			if t.check(await until(HZ,func():return not hits.is_empty()),id+" delivered its real hit"):
				t.eq(pairs_of(m).serial,count+1,"one paid release for "+id)
				t.check(not notes.get("orders",[]).is_empty() and notes.orders.front()==id and notes.get("pressure")==target.get_instance_id(),"the selected payload reached this opponent")
				volta_paid(c,ORDER)
		await Kit.close(self,m)
