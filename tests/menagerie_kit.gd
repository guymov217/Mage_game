extends "res://tests/dark_floor_kit.gd"
const Cards := preload("res://scripts/duel/pairs/menagerie_lots.gd")


func card_seed(key: String,animal: String,free := -1,form := "bolt") -> int:
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var first := key.begins_with("chaos+")
	if free<0:
		free = Tuning.i("duel.max_summons")
	var choices := Cards.pool(cfg,Pairs.table(),form,first,free)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for value in range(1,3200):
		if Cards.draw(choices,cfg,serial,value,first,free,0).id==animal:
			return value
	return -1


func paid_book(c: Node,key: String) -> void:
	var ex := Grammar.extras(c.spec)
	t.check(c.spec.has_meta(Cards.TICKET) and c.ticket.tickets.size()==c.plays.size(),"one frozen ticket per delivered actor")
	t.check(is_equal_approx(float(c.ticket.price.total),float(ex.cost_parts.base)*float(ex.cost_parts.tier)),"the drawn tier was paid")
	var initial: float = c.spec.mana_cost
	Cards.quote(c.home,c.spec,c.source,Vector3.ZERO,0.0)
	t.check(is_equal_approx(initial,c.spec.mana_cost),"re-reading cannot buy a second effect")
	var total := 0.0
	for child: Node in c.plays:
		t.check(child.get_meta(&"rolled_receipt")==key and child.cast_id==c.cast_id and child.source==c.source and child.trial_id==c.trial_id,"native actor shares the original owner, trial and event")
		t.check(child.spec.subject!="chaos" and child.spec.payload!="chaos","no nested lottery")
		total += float(child.budget)
	t.check(total<=c.budget+0.001 and c.budget<=float(c.home.room.limits().max_J)+0.001,"all actors share the cap")


func verify_pool(key: String) -> void:
	var cfg: Dictionary = Tuning.value(Pairs.table()[key].tuning)
	var first := key.begins_with("chaos+")
	var options := Cards.pool(cfg,Pairs.table(),"bolt",first,2)
	var seen := {}
	var honest := 0
	for serial in range(1,1651):
		var card := Cards.draw(options,cfg,serial,3321,first,2,0)
		if card!=Cards.draw(options,cfg,serial,3321,first,2,0):
			t.check(false,"the same seed and cast always draw the same card")
			return
		if card.id==card.hint:
			honest += 1
		seen[card.id] = true
	t.check(honest>895 and honest<1098,"an imperfect colour tell at the configured probability")
	t.check(not seen.has("chaos") and seen.size()==options.size(),"every native outcome is reachable without recursion")
	for id: String in options:
		var row: Dictionary = Pairs.table()[Cards.order(id,first)]
		t.check(id in cfg.generated and row.forms.size()==8 and ResourceLoader.exists(row.script),"only installed native forms can be drawn")
