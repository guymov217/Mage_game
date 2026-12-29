extends "res://tests/dark_floor_kit.gd"
const ID := "lottery_bones"
const ORDER := "necromancy+chaos"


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


const Lots := preload("res://scripts/duel/pairs/grave_lots.gd")


func _serial() -> int:
	var fresh := Pairs.new()
	var value: int = fresh.serial+1
	fresh.free()
	return value


func _choose(id: String,first: bool,form := "bolt",rich := false) -> int:
	var cfg: Dictionary = Tuning.value("lab.lottery_bones")
	var options := Lots.pool(cfg,Pairs.table(),form,first,rich,true)
	var serial := _serial()
	for seed_ in range(1,4001):
		if Lots.draw(options,serial,seed_,first,0,cfg.tell).id==id:
			return seed_
	return -1


func _stock(m: DuelMatch,spot: Vector3) -> SolidPieces.Piece:
	var piece := m.court.solid.spawn({"cls":"bone","mat":"bone_chunk","pos":spot+UP*0.094,"mass_kg":0.46,
		"size_m":0.16,"heat":0.0,"vel":Vector3.ZERO})
	piece.state = SolidPieces.REST
	return piece


func _ticket_check(first: bool) -> void:
	var cfg: Dictionary = Tuning.value("lab.lottery_bones")
	var options := Lots.pool(cfg,Pairs.table(),"bolt",first,true,true)
	var seen := {}
	var truthful := 0
	var split := 0
	for serial in range(1,1801):
		var result := Lots.draw(options,serial,1717,first,0,cfg.tell)
		var next := Lots.draw(options,serial,1717,first,1,cfg.tell)
		if result!=Lots.draw(options,serial,1717,first,0,cfg.tell):
			t.check(false,"one deterministic roll per body index")
			return
		if result.id==result.hint:
			truthful += 1
		if result.id!=next.id:
			split += 1
		seen[result.id] = true
	t.check(truthful>944 and truthful<1217,"a real chance to misread the colour")
	t.check(split>1440 and not seen.has("chaos"),"independent tickets without recursion")
	t.eq(seen.size(),options.size(),"every available order can actually be drawn")
	for id: String in options:
		var row: Dictionary = Pairs.table()[Lots.order(id,first)]
		t.check(id in cfg.generated and row.forms.size()==8 and ResourceLoader.exists(row.script),"a real ordered actor")


func _price(c: Node) -> void:
	var ex := Grammar.extras(c.spec)
	var wanted := 0.0
	for entry: Dictionary in c.ticket.tickets:
		wanted = maxf(wanted,float(Lots.tariff(entry.order).total))
	t.check(c.spec.has_meta(Lots.TICKET) and is_equal_approx(wanted,float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"the most expensive rolled base and tier were paid")
	t.check(is_equal_approx(c.ev.mana_before-c.ev.mana_after+c.ev.blood_debt,c.spec.mana_cost),"the one ledger entry equals the price")
	var total := 0.0
	for child: Node in c.plays:
		t.check(child.cast_id==c.cast_id and child.trial_id==c.trial_id and child.get_meta(&"rolled_receipt")==ORDER,"same paid event and original order")
		total += float(child.budget)
	t.check(is_equal_approx(total,c.budget) and total<=float(c.home.room.limits().max_J)+0.001,"one room budget, no double boost")


func test_every_valid_joint_colour_has_a_repeatable_ticket() -> void:
	_ticket_check(false)


func test_native_clatter_still_has_its_actual_contact_and_price() -> void:
	var seed_ := _choose("sound",false)
	var m := await lab_match(BOOK[ID],{"seed":seed_})
	await lane(m,6.41,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		_price(c)
		var notes: Dictionary = c.told
		t.check(seed_>0 and c.settled=="necromancy+sound" and c.plays.size()==1,"only one spear roll")
		if t.check(await until(HZ*2,func():return notes.has("ring") and not hits.is_empty()),"the rolled Clatter booms"):
			t.check(notes.get("bone_receipt")==f.get_instance_id() and hits[0].h.get_meta(&"pair")==ORDER,"the real wound belongs to this draw")
	await Kit.close(self,m)


func test_time_rewinds_the_live_rolled_spear_but_not_the_price() -> void:
	var seed_ := _choose("sound",false)
	var m := await lab_match(BOOK[ID],{"seed":seed_})
	await lane(m,7.66,5.0)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt") and t.check(c.thrown.size()==1,"one swept spear"):
		var notes: Dictionary = c.told
		var paid: float = m.casters[0].pool.mana
		pairs_of(m).touch("time","bolt",c.thrown[0].pos)
		t.check(notes.has("rewound") and is_equal_approx(paid,m.casters[0].pool.mana),"the spent spell unwinds without a refund")
		await Kit.steps(self,2*HZ)
		t.check(hits.is_empty() and not notes.has("ring") and not notes.has("pressure"),"no ghost strike after cancellation")
	await Kit.close(self,m)


func _two_guards() -> int:
	var cfg: Dictionary = Tuning.value("lab.lottery_bones")
	var options := Lots.pool(cfg,Pairs.table(),"raise",false,true,true)
	var serial := _serial()
	for seed_ in range(1,5001):
		var a := Lots.draw(options,serial,seed_,false,0,cfg.tell)
		var b := Lots.draw(options,serial,seed_,false,1,cfg.tell)
		if a.id in ["illusion","alchemy"] and b.id in ["sound","arcane","light"]:
			return seed_
	return -1


func test_two_paid_guards_get_independent_payloads_under_one_budget() -> void:
	var seed_ := _two_guards()
	var m := await lab_match(BOOK[ID],{"seed":seed_})
	await lane(m,7.02,2.6)
	var at := foot_of(m.wizard(1).f)+Vector3.LEFT*1.28
	var first := _stock(m,at+Vector3.BACK*1.06)
	var second := _stock(m,at+Vector3.FORWARD*1.05)
	var c := await cast_pair(m,BOOK[ID],"raise",at)
	if is_instance_valid(c):
		print("DECK_STOCK ", [seed_,c.ticket.get("sample"),c.ticket.get("stock"),c.roll_ids,at,first.pos,second.pos])
	if windy_paid(c,ID,"raise") and t.check(seed_>0 and c.plays.size()==2,"two independent real remnants"):
		_price(c)
		var notes: Dictionary = c.told
		t.check(c.roll_ids[0]!=c.roll_ids[1],"different native actors")
		if t.check(await until(2*HZ,func():return notes.get("joint_rolls",0)==2),"two individually coloured guards"):
			t.check(first.state==SolidPieces.GONE and second.state==SolidPieces.GONE,"both slots were paid with genuine stock")
			var n := 0
			for body: Node in m.court.get_children():
				if body.get_meta(&"raised_by",-1)==c.source.get_instance_id():
					n += 1
			t.eq(n,2,"no third summon")
	await Kit.close(self,m)
