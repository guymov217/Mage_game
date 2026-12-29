extends "res://tests/root_floor_kit.gd"
const MirrorPool := preload("res://scripts/duel/pairs/mirror_lots.gd")


func mirror_seed(key: String,id: String,wrong := false,form := "bolt") -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var dry := MirrorPool.pool(Pairs.table(),form,first,false)
	var wood := MirrorPool.pool(Pairs.table(),form,first,true)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_value in range(1,16001):
		var a := MirrorPool.draw(dry,cfg,serial,seed_value,first)
		if a.id!=id or (wrong and a.hint==id):
			continue
		var b := MirrorPool.draw(wood,cfg,serial,seed_value,first)
		if b.id==id and (not wrong or b.hint!=id):
			return seed_value
	t.check(false,"requested native reaction is reachable with and without prop stock")
	return -1


func paid_mirror(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(MirrorPool.TICKET) and c.ticket.tickets.size()==1 and c.plays.size()==1,"one card and one actor")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"settled base and tier")
	var cost: float = c.spec.mana_cost
	MirrorPool.quote(c.home,c.spec,c.source,c.ev.stroke,0.0)
	t.check(is_equal_approx(c.spec.mana_cost,cost),"preview cannot bill twice")
	var child: Node = c.actor
	t.check(child.source==c.source and child.trial_id==c.trial_id and child.cast_id==c.cast_id and child.get_meta(&"rolled_receipt")==key,"original paid contact")
	t.check(child.spec.subject+"+"+child.spec.payload==c.settled and c.settled.find("chaos")==-1,"real native ordered result")
	t.check(child.budget<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"one room cap")
	t.check(is_equal_approx(float(child.spec.power),minf(2.25,c.spec.power*c.boost)),"one power gain")


func windy_paid(c: Node,id: String,form: String) -> bool:
	if not is_instance_valid(c) or c.spec.subject!="chaos" or c.spec.payload!="illusion" or not c.spec.has_meta(MirrorPool.TICKET) or c.ticket.tickets[0].order!="blood+illusion":
		return super(c,id,form)
	return t.check(c.ev.stroke!=null and c.spec.form==form and c.ev.blood_debt>0.0 and c.ev.wound_bleed>0.0 and is_zero_approx(c.spec.mana_cost) and is_equal_approx(c.ev.mana_after,c.ev.mana_before),"Crimson paid through blood")


func audit_palette(key: String) -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var first := key.begins_with("chaos+")
	var seen := {}
	var honest := 0
	var pool := MirrorPool.pool(Pairs.table(),"bolt",first,true)
	for seed_value in range(1,2201):
		var card := MirrorPool.draw(pool,cfg,17,seed_value,first)
		if not t.check(card==MirrorPool.draw(pool,cfg,17,seed_value,first),"deterministic draw"):
			return
		var colors := {}
		for ink: String in card.inks:
			colors[ink] = true
		if not t.check(colors.size()==4 and card.inks[0]==card.id and card.hint in colors,"four suits without replacement"):
			return
		seen[card.id] = true
		if card.id==card.hint:
			honest += 1
	t.check(pool.size()==27 and seen.size()==pool.size() and not seen.has("chaos"),"all matrix outcomes reachable, no recursion")
	t.check(honest==0 if first else honest>1180 and honest<1450,"truth rate matches orientation")
	for form: String in ["bolt","burst","beam","wall","nova","rune","raise","imbue"]:
		var choices := MirrorPool.pool(Pairs.table(),form,first,true)
		t.check(choices.size()>=4 and "illusion" in choices,"all forms have a complete palette")
		for id: String in choices:
			var row := MirrorPool.row(Pairs.table(),MirrorPool.order(id,first))
			t.check(form in row.forms and ResourceLoader.exists(row.script),"installed native actor "+id+" "+form)
