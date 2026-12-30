extends "res://tests/volta_draw_kit.gd"
const ID := "charged_lots"
const ORDER := "chaos+lightning"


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
		t.eq(offer.call(),"rune","catch a runner")
		foe.airborne = true
		t.eq(offer.call(),"","no low crossing under a jumper")
		foe.airborne = false
		foe.pos = me.pos+Vector3.LEFT*2.13
		t.eq(offer.call(),"burst","close rush")
		foe.ward = true
		t.eq(offer.call(),"","skip close ward")
	await Kit.close(self,m)


func test_actual_moving_target() -> void:
	var m := await duel()
	await lane(m,5.7,5.0)
	volta_seed(m,ORDER,"alchemy")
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


func test_real_armor_changes_the_weights_without_removing_either_exit() -> void:
	var m := await duel()
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var home := pairs_of(m)
	f.set_armor_pieces([])
	t.check(not Volta.loaded(home,f),"bare and dry")
	f.set_armor_pieces(["lorica"])
	t.check(Volta.loaded(home,f),"the actual armour changes the deal")
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var options := Volta.pool(Pairs.table(),"bolt",true,false)
	var count := [0,0]
	for i in 2:
		var fast: Array = Tuning.value("combo.chaos.lt_wet")
		for seed_value in range(1,1001):
			if Volta.draw(options,cfg,63,seed_value,true,0,bool(i)).id in fast:
				count[i] += 1
	t.check(count[0]>0 and count[1]<1000 and count[1]>count[0]*2,"charged favours fast bodies while leaving slow rolls possible")
	volta_seed(m,ORDER,"alchemy","bolt",true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		volta_paid(c,ORDER)
		var notes: Dictionary = c.told
		t.check(c.reading==[true] and c.chosen==["alchemy"] and c.hint!="alchemy","real plate, honest weight, imperfect hint")
		t.check(await until(HZ*2,func():return notes.has("pinch")),"the rolled gold bead squeezed an actual plate")
	await Kit.close(self,m)


func test_burst_spends_one_quote_on_three_independent_lines() -> void:
	var m := await duel()
	await lane(m,3.12,5.0)
	var f := m.wizard(1).f
	volta_seed(m,ORDER,"alchemy","burst")
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"burst",f.torso.global_position,0.23,1)
	if t.check(is_instance_valid(c) and c.spec.form=="burst" and c.ticket.tickets.size()==3,"one hand and three outcomes"):
		volta_paid(c,ORDER)
		var spent := 0.0
		var seen := {}
		for child: Variant in c.plays:
			if is_instance_valid(child):
				spent += float(child.budget)
				t.check(child.spec.form=="bolt","a single line instead of a nested fan")
				seen[child.spec.subject] = true
		t.check(seen.size()==3 and spent<=c.budget+0.001,"one share per distinct line")
		t.check(await until(HZ*2,func():return not hits.is_empty()),"the middle line connected")
	await Kit.close(self,m)


func test_held_beam_rechecks_real_gear_then_earth_stops_the_channel() -> void:
	var m := await duel()
	await lane(m,5.64,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	volta_seed(m,ORDER,"light","beam")
	var c := await cast_pair(m,BOOK[ID],"beam",f.torso.global_position)
	if windy_paid(c,ID,"beam"):
		var notes: Dictionary = c.told
		t.check(c.reading==[false],"dry first beat")
		f.set_armor_pieces(["lorica"])
		if t.check(await until(HZ,func():return notes.get("charge_history",[]).size()>=2),"the same held hand read another beat"):
			t.check(notes.charge_history[1],"new armour entered the second roll")
			var tip := m.wizard(0).tip()
			pairs_of(m).touch("earth","bolt",tip+c._axis(0)*0.45)
			await Kit.steps(self,HZ)
			t.check(notes.has("grounded") and notes.charge_history.size()==2,"Earth stops the remaining beat")
		m.court.caster.unpress(m.court.caster.wand_hand())
	await Kit.close(self,m)


func test_time_rewinds_the_actual_charged_body_before_contact() -> void:
	var m := await duel()
	await lane(m,8.71,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	volta_seed(m,ORDER,"alchemy")
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one physical live bead"):
		var p: SolidPieces.Piece = c.thrown[0]
		var notes: Dictionary = c.told
		t.check(p.school=="chaos" and p.caster==m.wizard(0).f,"the true shooter and Chaos identity")
		pairs_of(m).touch("time","bolt",p.pos)
		await Kit.steps(self,HZ)
		t.check(notes.has("rewound") and not p.in_flight() and hits.is_empty() and not notes.has("fitting"),"the cancelled bead never pays a gold squeeze")
	await Kit.close(self,m)


func test_blood_body_spends_the_native_health_share_only_once() -> void:
	var m := await duel()
	await lane(m,6.27,5.0)
	var f := m.wizard(1).f
	f.set_armor_pieces([])
	t.check(is_zero_approx(f.armor_weight()),"ordinary robe, no equipped armour")
	volta_seed(m,ORDER,"blood")
	var pen: Caster = m.casters[0]
	var before := pen.pool.blood_debt_total
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position,0.23,1)
	if windy_paid(c,ID,"bolt"):
		var ex := Grammar.extras(c.spec)
		var price := 1.0
		for factor: float in ex.cost_parts.values():
			price *= float(factor)
		var health := price*12.0/13.0*Tuning.f("blood.debt_rate")
		t.check(c.ticket.blood and c.chosen==["blood"] and ex.get("vein_spark_price",false),"blood was quoted and actually released")
		t.check(is_equal_approx(c.ev.blood_debt,health) and is_equal_approx(c.spec.mana_cost,price/13.0),"only the lightning premium is mana")
		volta_paid(c,ORDER)
		t.check(await until(HZ*2,func():return not hits.is_empty()),"the real blood body reached this target")
		t.check(not hits.is_empty() and hits.front().part.fighter==f and not c.told.has("fitting"),"the quoted blood body reaches a real robe wearer")
		t.check(is_equal_approx(pen.pool.blood_debt_total-before,health),"neither preview nor impact charges another injury")
	await Kit.close(self,m)
