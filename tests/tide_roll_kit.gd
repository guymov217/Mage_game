extends "res://tests/dark_floor_kit.gd"
const Tide := preload("res://scripts/duel/pairs/tide_lots.gd")


func tide_seed(first: bool,id: String,lie := false) -> int:
	var weights := Tide.choices(Pairs.table(),"bolt",first)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_ in range(1,5000):
		var card: Dictionary = Tide.draw(weights,serial,seed_,first,"bolt").tickets[0]
		if card.id==id and (not lie or card.hint!=id):
			return seed_
	t.check(false,"no seed reaches "+id)
	return -1


func tide_pool(first: bool) -> void:
	var weights := Tide.choices(Pairs.table(),"bolt",first)
	var seen := {}
	var exact := 0
	for serial in range(1,1841):
		var roll := Tide.draw(weights,serial,2673,first,"bolt")
		var card: Dictionary = roll.tickets[0]
		if roll!=Tide.draw(weights,serial,2673,first,"bolt") or card.order!=Tide.key(card.id,first):
			t.check(false,"identical cast, different school or price")
			return
		seen[card.id] = true
		if card.hint==card.id:
			exact += 1
		if first and card.hint!="":
			t.check(false,"a body leaked its colour")
			return
	t.check(seen.size()==weights.size() and weights.has("water") and not weights.has("chaos"),"only viable orders plus the double, no recursion")
	if first:
		for id: String in weights:
			t.check(id in Tuning.arr("combo.chaos.water_pool"),"one of the water-bearing bodies")
	else:
		t.check(exact>995 and exact<1210,"roughly three truthful hints in five")
		for key: String in ["fire","ice","lightning","earth","nature","sound"]:
			if Pairs.table().has("water+"+key):
				t.check(weights[key]==Tuning.f("combo.chaos.water_bias") and weights[key]>weights.metal,"wet reactions weigh more")


func tide_check(c: Node,order: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	var price: Dictionary = c.ticket.price
	var old: float = c.spec.mana_cost
	Tide.quote(c.home,c.spec,c.ev.stroke,0.0)
	t.check(c.spec.has_meta(Tide.TICKET) and c.plays.size()==1 and c.ticket.tickets.size()==1,"one real ticket")
	t.check(is_equal_approx(parts.base,price.base) and is_equal_approx(parts.tier,price.tier) and is_equal_approx(c.spec.mana_cost,old),"the paid tariff survives another read")
	if order=="water+chaos":
		t.check(price.base>=float(Grammar.school("chaos").base_cost),"the original school is included")
	else:
		t.check(price==Tide.Price.tariff(c.settled),"native carrier tariff")
	t.check(c.actor.get_meta(&"rolled_receipt")==order and c.actor.cast_id==c.cast_id and c.actor.trial_id==c.trial_id and c.actor.source==c.source,"one actor and one shooter")
	t.check(is_equal_approx(c.budget,c.actor.budget) and c.actor.budget<=float(c.home.room.limits().max_J)+0.001,"one bounded physical budget")
