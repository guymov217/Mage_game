extends "res://tests/root_floor_kit.gd"
const Veins := preload("res://scripts/duel/pairs/vein_lots.gd")


func vein_seed(key: String,id: String,form := "bolt",wrong := false,n := 0) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := Veins.pool(Pairs.table(),form,first,false)
	var wood := Veins.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_value in range(1,40001):
		var a := Veins.draw(dry,cfg,serial,seed_value,first,n)
		if a.id!=id or (wrong and a.hint==id):
			continue
		var b := Veins.draw(wood,cfg,serial,seed_value,first,n)
		if b.id==id and (not wrong or b.hint!=id):
			return seed_value
	t.check(false,"a native draw with and without available props")
	return -1


func windy_paid(c: Node,id: String,form: String) -> bool:
	if not is_instance_valid(c) or c.spec.subject+"+"+c.spec.payload not in ["chaos+blood","blood+chaos"]:
		return super(c,id,form)
	if c.spec.subject=="chaos" and form=="imbue":
		return t.check(c.ev.stroke!=null and c.spec.form==form and c.spec.has_meta(Veins.TICKET) and c.ev.mana_after<c.ev.mana_before and float(Grammar.extras(c.spec).get("bid_due",0.0))>0.0,"paid coat, cut reserved for a grab")
	return t.check(c.ev.stroke!=null and c.spec.has_meta(Veins.TICKET) and c.spec.form==form and c.ev.blood_debt>0.0 and c.ev.wound_bleed>0.0 and c.spec.subject==GlyphBank.school_of(BOOK[id][0]) and c.spec.payload==GlyphBank.school_of(BOOK[id][1]),"the exact paid hand and arm")


func vein_paid(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	var total := 1.0
	for k: float in ex.cost_parts.values():
		total *= float(k)
	var slice := total*float(c.ticket.base_cut)/float(c.ticket.price.base)
	t.check(is_equal_approx(c.spec.mana_cost,total-slice) and is_equal_approx(c.ev.blood_debt,slice*Tuning.f("blood.debt_rate")),"actual blood plus the mana remainder")
	t.check(c.fore.fighter==c.source and c.ev.open_cut>0.0 and not c.ev.has_meta(&"paid_from_bowl"),"the wand arm paid, never a bowl")
	t.check(c.plays.size()==1 and c.actor.source==c.source and c.actor.cast_id==c.cast_id and c.actor.trial_id==c.trial_id and c.actor.ev.spec==c.actor.spec,"one real native actor and trial")
	t.check(c.actor.budget<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one room cap")
	t.check(c.settled==c.ticket.tickets[0].order and c.actor.get_meta(&"rolled_receipt")==key,"no replacement result")
	var price: float = c.spec.blood_debt
	Veins.quote(c.home,c.spec,c.source,Vector3.INF,c.ev.stroke,0.0)
	t.check(is_equal_approx(c.spec.blood_debt,price),"the clue and the wager never bill twice")


func vein_audit(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var blocked := Veins.pool(Pairs.table(),"bolt",first,true,false)
	t.check("beasts" not in blocked and ("animation" in blocked)==first and "animation" not in Veins.pool(Pairs.table(),"bolt",first,false),"only the non-summoning pool can use stock on a full roster")
	for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
		var options := Veins.pool(Pairs.table(),form,first,true)
		t.check(options.size()>12 and "chaos" not in options and "blood" not in options and "space" in options,"correct body and contact restrictions")
		for id: String in options:
			var row: Dictionary = Pairs.table()[Veins.order(id,first)]
			t.check(form in row.forms and ResourceLoader.exists(row.script),"native actor for "+id+" "+form)
	var options := Veins.pool(Pairs.table(),"bolt",first,true)
	var seen := {}
	var correct := 0
	for i in range(1,3001):
		var card := Veins.draw(options,cfg,97,i,first)
		if not t.check(card==Veins.draw(options,cfg,97,i,first),"repeatable serial and seed"):
			return
		seen[card.id] = true
		if card.id==card.hint:
			correct += 1
	t.check(seen.size()==options.size() and correct>=1620 and correct<=1980,"all legal schools and a fallible hint")


func vein_stop(id: String,key: String) -> void:
	for kind: String in (["time"] if key.begins_with("chaos+") else ["time","life"]):
		var m := await lab_match(BOOK[id],{"seed":vein_seed(key,"metal")})
		await lane(m,7.91,5.0)
		var f := m.wizard(1).f
		var hits := gravity_hits(m,f,key)
		var c := await cast_pair(m,BOOK[id],"bolt",f.torso.global_position,0.23,1)
		if windy_paid(c,id,"bolt") and t.check(c.settled==Veins.order("metal",key.begins_with("chaos+")) and c.thrown.size()==1,"one launched piece"):
			var p: SolidPieces.Piece = c.thrown[0]
			var notes: Dictionary = c.told
			pairs_of(m).touch(kind,"blunt",p.pos+UP*2.5)
			t.check(p.in_flight(),"a counter too far away cannot reach it")
			pairs_of(m).touch(kind,"blunt",c.fore.global_position if kind=="life" else p.pos)
			t.check(not p.in_flight() and notes.has("sealed" if kind=="life" else "rewound"),"counter intersected the actual paid flight")
			await Kit.steps(self,HZ)
			t.check(hits.is_empty() and not notes.has("pressure"),"no phantom contact after the counter")
		await Kit.close(self,m)


func vein_ward(id: String,key: String) -> void:
	var m := await duel({"seed":vein_seed(key,"metal")})
	await lane(m,5.8,5.0)
	var ci := m.court.caster
	var hits := gravity_hits(m,m.wizard(0).f,key)
	ci.press(1-ci.wand_hand())
	await Kit.steps(self,22)
	var c := await rival_casts(m,BOOK[id])
	if windy_paid(c,id,"bolt"):
		var notes: Dictionary = c.told
		await Kit.steps(self,HZ)
		t.check(notes.has("ward") and hits.is_empty() and not notes.has("pressure"),"a real facing Ward stops this ordered child")
	ci.unpress(1-ci.wand_hand())
	await Kit.close(self,m)


func _story_receipt(c: Node,id: String,form: String) -> bool:
	if id not in ["wound_draw","blood_bid"]:
		return super(c,id,form)
	if not is_instance_valid(c) or c.ev.stroke==null or c.spec.form!=form or not c.home.room.spent(c.ev):
		return false
	if c.spec.subject!=GlyphBank.school_of(BOOK[id][0]) or c.spec.payload!=GlyphBank.school_of(BOOK[id][1]):
		return false
	var ticket: Dictionary = c.spec.get_meta(Veins.TICKET,{})
	if ticket.get("payer",-1)!=c.source.get_instance_id() or ticket.get("origin","")!=c.spec.subject+"+"+c.spec.payload or ticket.get("form","")!=form or ticket.get("tickets",[]).size()!=1:
		return false
	var card: Dictionary = ticket.tickets[0]
	if c.settled!=card.order or card.order!=Veins.order(card.id,id=="blood_bid"):
		return false
	var price := Veins.Price.tariff(card.order)
	var ex := Grammar.extras(c.spec)
	if not is_equal_approx(float(ex.cost_parts.base),float(price.base)) or not is_equal_approx(float(ex.cost_parts.tier),float(price.tier)):
		return false
	var total := 1.0
	for factor: Variant in ex.cost_parts.values():
		total *= float(factor)
	var slice := total*minf(1.0,float(card.base_cut)/float(price.base))
	var due := slice*Tuning.f("blood.debt_rate")
	if due<=0.0 or not is_equal_approx(total-slice,float(c.spec.mana_cost)) or not is_equal_approx(float(c.ev.mana_before)-float(c.ev.mana_after),total-slice):
		return false
	if id=="blood_bid" and form=="imbue":
		return is_equal_approx(float(ex.get("bid_due",0.0)),due) and is_zero_approx(float(c.ev.blood_debt)) and is_zero_approx(float(c.ev.wound_bleed)) and c.ev.mana_before>c.ev.mana_after
	return is_equal_approx(float(c.ev.blood_debt),due) and is_equal_approx(float(c.spec.blood_debt),due) and is_equal_approx(float(c.ev.wound_bleed),due*Tuning.f("blood.debt_bleed_per_mana"))
