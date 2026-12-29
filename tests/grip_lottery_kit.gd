extends "res://tests/dark_floor_kit.gd"
const Cards := preload("res://scripts/duel/pairs/grip_lots.gd")


func grip_seed(key: String,id: String,mislead := false) -> int:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var options := Cards.pool(Pairs.table(),"bolt",first)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for value in range(1,4001):
		var card := Cards.draw(options,serial,value,first,float(cfg.tell))
		if card.id==id and (not mislead or card.hint!=id):
			return value
	t.check(false,"installed actor reachable "+id)
	return -1


func verify_grip_pool(key: String) -> void:
	var first := key.begins_with("chaos+")
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var sets: Dictionary = Tuning.value("combo.chaos.tk_pool")
	var raw: Array = sets.bodies if first else sets.payloads
	var options := Cards.pool(Pairs.table(),"bolt",first)
	var seen := {}
	var correct := 0
	for serial in range(1,1651):
		var card := Cards.draw(options,serial,3212,first,float(cfg.tell))
		if card!=Cards.draw(options,serial,3212,first,float(cfg.tell)):
			t.check(false,"same seed and cast must repeat")
			return
		seen[card.id] = true
		if card.hint==card.id:
			correct += 1
	if first:
		t.check(correct>895 and correct<1098,"roughly three honest hints in five")
	else:
		t.eq(correct,1650,"every lifted object shows its true payload")
	t.check(not seen.has("chaos") and seen.size()==options.size() and seen.size()>=8,"installed reactions reachable, no recursion")
	for id: String in options:
		var row: Dictionary = Pairs.table()[Cards.order(id,first)]
		t.check(id in raw and row.forms.size()==8 and ResourceLoader.exists(row.script),"native spell has all endings")


func paid_grip(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(Cards.TICKET) and c.ticket.tickets.size()==1,"one receipt, one body")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"rolled cost and tier")
	var before: float = c.spec.mana_cost
	Cards.quote(c.home,c.spec,c.ev.stroke,0.0)
	t.check(is_equal_approx(before,c.spec.mana_cost),"a second read never compounds the charge")
	t.check(c.budget<=float(c.home.room.limits().max_J)+0.001,"one capped budget")
	if key=="chaos+telekinesis":
		t.eq(c.settled,c.ticket.tickets[0].order,"paid carrier")
	else:
		t.eq(c.true_colour,c.ticket.tickets[0].id,"paid contact")
