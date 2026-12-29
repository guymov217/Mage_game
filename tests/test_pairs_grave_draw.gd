extends "res://tests/dark_floor_kit.gd"
const ID := "grave_draw"
const ORDER := "chaos+necromancy"


func test_all_eight_endings_in_duel() -> void:
	t.eq(Pairs.forms_of(BOOK[ID]), ["bolt","burst","beam","wall","nova","rune","raise","imbue"], ORDER+" endings")
	await forms_on_a_man([ID])


func test_all_endings_on_a_moving_toad() -> void:
	await forms_on_a_beast([ID])
	await beast_bolt_and_coat(ID)


func test_other_seat_and_real_ward() -> void:
	await from_the_other_seat([ID])
	await _front_ward(ID)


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
		t.eq(offer.call(),"burst","moving lane")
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
	var cfg: Dictionary = Tuning.value("lab.grave_draw")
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
	var cfg: Dictionary = Tuning.value("lab.grave_draw")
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


func test_every_grave_body_has_a_repeatable_ticket() -> void:
	_ticket_check(true)


func _bench(m: DuelMatch) -> Breakable:
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.43,0.62,0.46)
	var at := foot_of(m.wizard(0).f)+Vector3.BACK*1.12
	var b := Breakable.make(m.court,"ac_low_wall","wood",at,0.0,shape,UP*0.36,[],{},false,0.31)
	b.has_chunk_model = false
	return b


func test_clean_floor_chooses_a_paid_real_prop_without_free_guards() -> void:
	var seed_ := _choose("animation",true)
	var m := await lab_match(BOOK[ID],{"seed":seed_})
	await lane(m,6.24,5.0)
	_bench(m)
	var f := m.wizard(1).f
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		_price(c)
		t.check(seed_>0 and c.settled=="animation+necromancy" and notes.has("bare_pool"),"a clean floor still permits furniture")
		if t.check(await until(2*HZ,func():return notes.get("receipt")==f.get_instance_id() and not hits.is_empty()),"a lift really hit the opponent"):
			t.check(notes.has("lifted") and not notes.has("risen") and hits[0].h.get_meta(&"pair")==ORDER,"no skeleton without stock and no second receipt owner")
	await Kit.close(self,m)


func test_empty_floor_cannot_draw_a_body_that_requires_a_grave() -> void:
	var cfg: Dictionary = Tuning.value("lab.grave_draw")
	for form: String in Pairs.forms_of(BOOK[ID]):
		var clean := Lots.pool(cfg,Pairs.table(),form,true,false,true)
		var full := Lots.pool(cfg,Pairs.table(),form,true,true,true)
		t.check(clean.size()>=3 and full.size()>clean.size() and full.has("sound") and not clean.has("sound"),"the grave changes the available approach")
		t.check(clean.has("animation") and not Lots.pool(cfg,Pairs.table(),form,true,false,false).has("animation"),"no prop means no furniture card")
		for id: String in clean:
			t.check(id in Lots.COLD and id in full,"a clean floor gives only self-supplied bodies")


func test_a_visible_remnant_unseals_a_real_rattle_until_a_life_counter() -> void:
	var seed_ := _choose("sound",true,"bolt",true)
	var m := await lab_match(BOOK[ID],{"seed":seed_})
	await lane(m,6.16,5.0)
	_bench(m)
	var f := m.wizard(1).f
	var stock := _stock(m,foot_of(f)+Vector3.BACK*0.94)
	var part: VoxelPart = f.by_name.shinL
	f._fracture(part,Vector3.ZERO,4.0,{},1)
	var hits := gravity_hits(m,f,ORDER)
	var c := await cast_pair(m,BOOK[ID],"bolt",f.torso.global_position)
	if windy_paid(c,ID,"bolt"):
		var notes: Dictionary = c.told
		_price(c)
		t.check(seed_>0 and c.settled=="sound+necromancy" and notes.has("open_pool") and stock.state!=SolidPieces.GONE,"the bone selected the table and was not spent")
		stock.state = SolidPieces.GONE
		if t.check(await until(2*HZ,func():return notes.has("rattled") and not hits.is_empty()),"the original sound card still resolves"):
			pairs_of(m).touch("life","bolt",part.global_position)
			await Kit.steps(self,HZ/2)
			t.check(notes.get("mended")==part and part.fracture==0 and not notes.has("broken_limb"),"Life reached the native actor")
			t.eq(hits[0].h.get_meta(&"pair"),ORDER,"the original drawing earned the contact")
	await Kit.close(self,m)


func test_hot_and_spent_chips_do_not_unlock_the_full_table() -> void:
	var m := await lab_match(BOOK[ID])
	await lane(m,6.03,5.0)
	var f := m.wizard(1).f
	var a := _stock(m,foot_of(f)+Vector3.FORWARD*0.91)
	var b := _stock(m,foot_of(f)+Vector3.BACK*0.86)
	a.heat = 1.0
	b.state = SolidPieces.GONE
	var picks := Lots.available(pairs_of(m),f.torso.global_position,2.34)
	t.check(picks.is_empty(),"heat and spent matter are ineligible")
	a.heat = 0.0
	t.eq(Lots.available(pairs_of(m),f.torso.global_position,2.34).size(),1,"the same cool chip qualifies immediately")
	m.court.solid.pieces.erase(a)
	t.check(Lots.available(pairs_of(m),f.torso.global_position,2.34).is_empty(),"no stale reference")
	await Kit.close(self,m)


func _front_ward(id: String) -> void:
	# The cold deck also contains overhead and side attacks. Test a
	# frontal Ward against an actual incoming ground projectile.
	var seed_value := _choose("earth",true)
	var m := await duel({"seed":seed_value})
	await lane(m, 5.0, 5.0)
	var ci := m.court.caster
	ci.press(1 - ci.wand_hand())
	await Kit.steps(self, 22)
	var c := await rival_casts(m, BOOK[id])
	if windy_paid(c, id, "bolt"):
		t.check(seed_value>0 and c.roll_ids==["earth+necromancy"],"the live deck chose the frontal shot")
		var marks: Dictionary = c.told
		var hits: Dictionary = c.struck
		await Kit.steps(self, HZ)
		t.check(marks.has("ward") and hits.is_empty() and not marks.has("paid_off") and not marks.has("pressure"), "Ward keeps wind out")
	ci.unpress(1 - ci.wand_hand())
	await Kit.close(self, m)
