extends RefCounted
## These pools are projections of interactions.json, intersected with
## actually available eight-form orders. Truth and hint use one ticket.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const TICKET := &"ord_tide"


static func key(id: String,first: bool) -> String:
	return id+"+water" if first else "water+"+id


static func choices(table: Dictionary,form: String,first: bool) -> Dictionary:
	var weights := {}
	if not table.has(key("chaos",first)) or form not in table[key("chaos",first)].forms:
		return weights
	var cfg: Dictionary = Tuning.value(table[key("chaos",first)].tuning)
	var generated: Array = Tuning.arr("combo.chaos.water_pool") if first else cfg.generated
	for id: String in generated:
		if id=="chaos" or weights.has(id):
			continue
		var row: Dictionary = table.get(key(id,first),{})
		if id!="water" and (row.get("script","")=="" or row.forms.size()!=8 or form not in row.forms):
			continue
		if Grammar.matrix_entry(id if first else "water","water" if first else id).is_empty():
			continue
		weights[id] = Tuning.f("combo.chaos.water_bias") if not first and id in cfg.wet else 1.0
	return weights


static func draw(weights: Dictionary,serial: int,seed_value: int,first: bool,form: String) -> Dictionary:
	if weights.is_empty():
		return {}
	var dice := VfxSeed.rng(serial,"water.mirror" if first else "water.affinity",seed_value)
	var total := 0.0
	for amount: float in weights.values():
		total += amount
	var value := dice.randf()*total
	var pick := ""
	for id: String in weights:
		pick = id
		value -= float(weights[id])
		if value<=0.0:
			break
	var reveal := "" if first else pick
	if not first and weights.size()>1 and dice.randf()>=float(Tuning.value("lab.tide_dice").tell):
		reveal = Die.pick(weights.keys(),dice,pick)
	var card := {"id":pick,"hint":reveal,"order":key(pick,first)}
	var price := Price.tariff(card.order)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = price.base*price.tier
	return {"tickets":[card],"price":price,"serial":serial,"form":form,"origin":key("chaos",first),"stock":0,"count":weights.size()}


static func deal(manager: Node,s: SpellSpec,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	return draw(choices(manager.table(),s.form,first),serial,manager.room.seed_of(),first,s.form)


static func quote(manager: Node,s: SpellSpec,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0:
		return
	var origin := s.subject+"+"+s.payload
	if origin not in ["water+chaos","chaos+water"]:
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if ticket.get("origin","")!=origin or ticket.get("form","")!=s.form:
		ticket = deal(manager,s,manager.serial+1)
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	s.mana_cost *= ratio
	s.blood_debt = maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)


static func colour(tr: WandTrace,s: SpellSpec) -> void:
	var draw_: Dictionary = s.get_meta(TICKET,{})
	if draw_.is_empty() or draw_.origin!="water+chaos":
		return
	var tint := Caster.school_color(draw_.tickets[0].hint)
	if tr.part_count()==1:
		tr.set_part_gradient(0,Caster.school_color("water"),tint)
	else:
		for i in range(1,tr.part_count()):
			tr.set_part_color(i,tint)
