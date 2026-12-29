extends RefCounted
## Only registered reactions of this form enter either die. A false tell still points to
## a playable school. No target, ward or wetness influences the die.
const Die := preload("res://scripts/duel/pairs/reprise_roll.gd")
const Price := preload("res://scripts/duel/pairs/grave_lots.gd")
const Stock := preload("res://scripts/duel/pairs/prop_stock.gd")
const TICKET := &"ord_blades_roll"


static func order(id: String,first: bool) -> String:
	return id+"+blades" if first else "blades+"+id


static func row(table: Dictionary,key: String) -> Dictionary:
	if key=="blades+blades" and not table.has(key):
		return {"forms":["bolt","burst","beam","nova","wall","rune","raise","imbue"],
			"script":"res://scripts/duel/pairs/rolled_orbit.gd","tuning":"lab.rolled_orbit"}
	return table.get(key,{})


static func pool(table: Dictionary,form: String,first: bool,stock: bool) -> Array:
	var key := order("chaos",first)
	var options := []
	if not table.has(key) or form not in table[key].forms:
		return options
	var choices: Array = Tuning.arr("combo.chaos.blades_pool") if first else Tuning.arr("combo.chaos.wound_pool")
	for id: String in choices:
		if id=="chaos" or id in options or (first and id=="animation" and not stock):
			continue
		var native := row(table,order(id,first))
		if native.get("script","")=="" or form not in native.forms:
			continue
		if Grammar.matrix_entry(id if first else "blades","blades" if first else id).is_empty():
			continue
		options.append(id)
	return options


static func available(manager: Node,f: Fighter,form: String,first: bool) -> Array:
	var stock := first and is_instance_valid(f) and is_instance_valid(f.torso) and not Stock.nearest(manager.court,f.torso.global_position,false).is_empty()
	return pool(manager.table(),form,first,stock)


static func draw(options: Array,cfg: Dictionary,serial: int,seed_value: int,first: bool,index := 0) -> Dictionary:
	if options.is_empty():
		return {}
	var dice := VfxSeed.rng(serial,("blade.mass." if first else "blade.rim.")+str(index),seed_value)
	var id := Die.pick(options,dice)
	var hint := id if options.size()==1 or dice.randf()<float(cfg.tell) else Die.pick(options,dice,id)
	return {"id":id,"hint":hint,"order":order(id,first)}


static func tariff(key: String,first: bool) -> Dictionary:
	var price := Price.tariff(key)
	if not first:
		price.base = maxf(float(price.base),float(Grammar.school("chaos").base_cost))
		price.total = float(price.base)*float(price.tier)
	return price


static func deal(manager: Node,s: SpellSpec,f: Fighter,serial: int) -> Dictionary:
	var first := s.subject=="chaos"
	var key := s.subject+"+"+s.payload
	if key not in ["blades+chaos","chaos+blades"]:
		return {}
	var options := available(manager,f,s.form,first)
	if options.is_empty():
		return {}
	var cfg: Dictionary = Tuning.value(manager.table()[key].tuning)
	var seed_value: int = manager.room.seed_of()
	var card := draw(options,cfg,serial,seed_value,first)
	var price := tariff(card.order,first)
	return {"origin":key,"form":s.form,"serial":serial,"tickets":[card],"price":price,
		"stock":int("animation" in options),"count":options.size()}


static func quote(manager: Node,s: SpellSpec,f: Fighter,stroke: Stroke,mana: float) -> void:
	if s.has_meta(TICKET) or s.mana_cost<=0.0 or s.power<=0.0:
		return
	var extra := Grammar.extras(s)
	var parts: Dictionary = extra.get("cost_parts",{})
	if not parts.has("base") or not parts.has("tier"):
		return
	var ticket: Dictionary = stroke.get_meta(TICKET,{}) if stroke!=null else {}
	if ticket.get("origin","")!=s.subject+"+"+s.payload or ticket.get("form","")!=s.form:
		ticket = deal(manager,s,f,manager.serial+1)
		if ticket.is_empty():
			return
		if stroke!=null:
			stroke.set_meta(TICKET,ticket)
	var price: Dictionary = ticket.price
	var ratio := float(price.total)/maxf(0.01,float(parts.base)*float(parts.tier))
	parts.base = price.base
	parts.tier = price.tier
	var total := s.mana_cost*ratio
	var blood := 0.0
	if ticket.tickets[0].order=="blood+blades":
		blood = total*minf(1.0,float(Grammar.school("blood").base_cost)/maxf(1.0,float(price.base)))
		extra["paid_in_blood"] = true
		extra["hound_price"] = true
		extra["blood_price"] = blood*Tuning.f("blood.debt_rate")
		if s.form=="beam":
			extra["beam_blood_per_s"] = float(extra.blood_price)*Tuning.f("beam.drain_cost_per_s")
	s.mana_cost = maxf(0.0,total-blood)
	s.blood_debt = float(extra.get("blood_price",0.0))+maxf(0.0,s.mana_cost-maxf(0.0,mana))
	if s.form=="beam":
		extra["beam_mana_per_s"] = s.mana_cost*Tuning.f("beam.drain_cost_per_s")
	s.set_meta(TICKET,ticket)
