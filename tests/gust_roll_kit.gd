extends "res://tests/dark_floor_kit.gd"
const Gust := preload("res://scripts/duel/pairs/gust_lots.gd")


func gust_seed(first: bool,id: String,lie := false) -> int:
	var weights := Gust.choices(Pairs.table(),"bolt",first)
	var fresh := Pairs.new()
	var serial: int = fresh.serial+1
	fresh.free()
	for seed_ in range(1,5000):
		var card: Dictionary = Gust.draw(weights,serial,seed_,first,"bolt").tickets[0]
		if card.id==id and (not lie or card.hint!=id):
			return seed_
	t.check(false,"no seed reaches "+id)
	return -1


func gust_pool(first: bool) -> void:
	var weights := Gust.choices(Pairs.table(),"bolt",first)
	var seen := {}
	var exact := 0
	for serial in range(1,1841):
		var roll := Gust.draw(weights,serial,2673,first,"bolt")
		var card: Dictionary = roll.tickets[0]
		if roll!=Gust.draw(weights,serial,2673,first,"bolt") or card.order!=Gust.key(card.id,first):
			t.check(false,"identical cast, different school or price")
			return
		seen[card.id] = true
		if card.hint==card.id:
			exact += 1
	t.check(seen.size()==weights.size() and (weights.has("air")==first) and not weights.has("chaos"),"only viable carriers, no recursion")
	t.check(exact>997 and exact<1212,"roughly three truthful hints in five")
	if first:
		var near := Gust.choices(Pairs.table(),"bolt",true,true)
		t.check(near.earth>weights.earth and near.metal>weights.metal,"walls favour heavy attacks")
		t.check(near.air<weights.air and near.sound<weights.sound,"open lanes favour long throws")
	else:
		var art: Dictionary = Tuning.value("combo.chaos.air_carry_fx")
		for id: String in weights:
			t.check(id in Tuning.arr("combo.chaos.air_pool") and art.has(id),"a real cone carrier with leading matter")


func gust_receipt(c: Node,order: String) -> void:
	var parts: Dictionary = Grammar.extras(c.spec).cost_parts
	var price: Dictionary = c.ticket.price
	var old: float = c.spec.mana_cost
	Gust.quote(c.home,c.spec,c.source,c.ev.lock_point,c.ev.stroke,0.0)
	t.check(c.spec.has_meta(Gust.TICKET) and c.ticket.tickets.size()==1,"one real ticket")
	t.check(is_equal_approx(parts.base,price.base) and is_equal_approx(parts.tier,price.tier) and is_equal_approx(c.spec.mana_cost,old),"the paid price survives another read")
	if order=="air+chaos":
		t.check(price.base>=float(Grammar.school("chaos").base_cost),"chaos cost retained in payload")
	else:
		t.check(price==Gust.Price.tariff(c.ticket.tickets[0].order),"settled body tariff")
