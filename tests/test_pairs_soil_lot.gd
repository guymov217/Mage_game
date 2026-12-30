extends "res://tests/soil_draw_kit.gd"
const ID := "soil_lot"
const ORDER := "nature+chaos"


func test_all_eight_paid_forms_against_a_wizard() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]),["bolt","burst","beam","wall","nova","rune","raise","imbue"],"endings in order")
	await forms_on_a_man([ID])


func test_all_eight_in_a_living_room() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_real_ward_and_other_seat() -> void:
	await from_the_other_seat([ID])
	await soil_ward(ID,ORDER)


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
	soil_seed(m,ORDER,"light")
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
			t.check(await until(HZ*2,func():return not hits.is_empty()),"the paid cast reached the moving rival")
			await Kit.steps(self,HZ/2)
			t.check(hits.size()>=1 and hits.size()<=3 and notes.has("pressure"),"a real moving target took the rolled contact")
	await Kit.close(self,m)


func test_real_shield_and_sleeve_receipts() -> void:
	await _live_clasp(ID,true)
	await windy_beast(ID,false)
	await windy_beast(ID,true)


func test_registered_native_draws_and_their_tell() -> void:
	soil_audit(ORDER)


func test_wet_and_stone_endpoints_tilt_the_same_seed_set_differently() -> void:
	var m := await duel()
	await lane(m,6.21,5.0)
	var at := foot_of(m.wizard(1).f)
	var home := pairs_of(m)
	t.eq(SoilCards.terrain(home,at).tile,"stone","real dry floor")
	t.check(not home.water_floor.lay(at,0.98,12.0).is_empty(),"a real puddle")
	t.eq(SoilCards.terrain(home,at).tile,"water","liquid wins over the floor below it")
	var cfg: Dictionary = Tuning.value(Pairs.table()[ORDER].tuning)
	var options := SoilCards.pool(Pairs.table(),"bolt",false,true)
	var wet := [0,0]
	for i in 2:
		for n in range(1,1201):
			var card := SoilCards.draw(options,cfg,47,n,false,"water" if i else "stone")
			if card.id in ["ice","water","lightning"]:
				wet[i] += 1
	t.check(wet[1]>wet[0]*2 and wet[0]>0 and wet[1]<1200,"bias leaves room for surprise")
	await Kit.close(self,m)


func test_coloured_warning_precedes_a_real_sunstrip_shin_hit() -> void:
	var m := await duel()
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	soil_seed(m,ORDER,"light","bolt",true)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		var out := []
		c.paint(out)
		t.check(c.hint!="light" and notes.soil=="light" and out.size()>10 and hits.is_empty(),"an imperfect trace but exact floor warning")
		if t.check(await until(2*HZ,func():return not hits.is_empty()),"the selected native root hit a living body"):
			soil_paid(c,ORDER)
			t.check(c.roll_ids==["nature+light"] and notes.has("thorn") and notes.has("bloom"),"one real shin contact and flowers")
	await Kit.close(self,m)


func test_fire_or_a_blade_cut_the_real_line_before_the_native_effect() -> void:
	for burn: bool in [false,true]:
		var m := await duel()
		await lane(m,8.31,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,ORDER)
		soil_seed(m,ORDER,"light")
		var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
		if windy_paid(c,ID,"bolt"):
			var notes: Dictionary = c.told
			await Kit.steps(self,7)
			var a: Vector3 = c.road[-1]
			if burn:
				pairs_of(m).touch("fire","bolt",a)
			else:
				c.blade(a+Vector3.BACK,a+Vector3.FORWARD,0.24)
			await Kit.steps(self,HZ)
			t.check(notes.has("burnt" if burn else "snipped") and hits.is_empty() and not notes.has("rolled"),"cut approach cannot spawn a later child")
		await Kit.close(self,m)


func test_time_keeps_the_draw_alive_without_a_second_quote() -> void:
	var m := await duel()
	await lane(m,7.17,5.0)
	soil_seed(m,ORDER,"light")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		pairs_of(m).touch("time","bolt",c.road[-1])
		t.check(c.locked and notes.locked=="light","first floor choice held")
		t.check(await until(HZ*2,func():return notes.has("thorn")),"a held roll still performs its ordinary hit")
		t.check(c.plays.size()==1 and c.ticket.tickets.size()==1,"one charge and one native contact")
	await Kit.close(self,m)


func test_paid_draw_rechecks_owner_and_cost_during_the_ground_warning() -> void:
	var m := await duel()
	await lane(m,7.34,5.0)
	soil_seed(m,ORDER,"light")
	var f := m.wizard(1).f
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		t.check(c.waking and SoilCards.valid(c,c.ticket,false),"original paid line crossing a real floor")
		var foreign: Dictionary = c.ticket.duplicate(true)
		foreign.payer = f.get_instance_id()
		t.check(not SoilCards.valid(c,foreign,false),"another seat cannot use the same quote")
		var cheap: Dictionary = c.ticket.duplicate(true)
		cheap.price.total = 0.0
		t.check(not SoilCards.valid(c,cheap,false),"the paid result has its own tariff")
		t.check(await until(2*HZ,func():return notes.has("bloom")),"the original warning still pays one native line")
		t.check(c.roll_ids==["nature+light"],"no reroll")
	await Kit.close(self,m)
